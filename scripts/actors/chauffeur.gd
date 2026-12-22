class_name Chauffeur
extends RefCounted
## Concha au volant pendant que Marisol tire (Acte 4, 4/6) : `Player.chauffeur`.
## Elle conduit vers `goal` (une mission) ou, en balade, vers le point du GPS,
## sinon au hasard des rues. Son personnage (`visual`) prend la place du
## conducteur ; Marisol passe à droite. Rendue à sa place par `leave()`.

## Coincée depuis tant de secondes : la voiture est reposée plus loin.
const RESCUE_AFTER := 9.0
const TOP := 25.0
const CRUISE := 17.0
const ARRIVE := 12.0

var vehicle: Vehicle
var visual: CharacterVisual
## Destination imposée (mission) ; INF : le GPS, ou une balade.
var goal := Vector3.INF
## Mission : Marisol ne reprend pas le volant.
var locked := false
## Allure imposée (mission, m/s) ; 0 : la sienne.
var pace := 0.0
var arrived := false
var pilot: RoadPilot

var _stroll := Vector3.INF
var _was_target := Vector2.INF
var _rng := RandomNumberGenerator.new()


func _init(v: Vehicle, who: CharacterVisual, map: IslandMap) -> void:
	vehicle = v
	visual = who
	pilot = RoadPilot.new(map, v)
	_rng.randomize()
	if visual:
		visual.position = TrafficCar.seat_position(v.data, visual.look.height)
		visual.set_pose(TrafficCar.seated_pose(v.data), true)


func step(delta: float) -> void:
	vehicle.assisted = false
	if arrived and goal != Vector3.INF:
		pilot.halt()
		return
	var to := _destination()
	if to == Vector3.INF:
		pilot.halt()
		return
	var strolling := goal == Vector3.INF and to == _stroll
	pilot.stops = not strolling
	pilot.top = minf(CRUISE if strolling and not GameState.wanted.is_wanted() else TOP, vehicle.data.top_speed_kmh / 3.6 * 0.85)
	if pace > 0.0:
		pilot.top = minf(pilot.top, pace)
	if pilot.drive(to, delta, ARRIVE):
		if strolling:
			_stroll = Vector3.INF
		elif goal != Vector3.INF:
			arrived = true
		else:
			# Au point du GPS : elle s'arrête là tant qu'il ne change pas.
			_was_target = Vector2(to.x, to.z)
			EventBus.toast_requested.emit("Concha : « Terminus. Tout le monde descend. »")
	elif pilot.stuck_for > RESCUE_AFTER:
		pilot.skip_ahead(to)


func _destination() -> Vector3:
	if goal != Vector3.INF:
		return goal
	var world := IslandWorld.current
	var gps := world.gps if is_instance_valid(world) else null
	if gps and gps.has_target() and not gps.direct:
		if _was_target != Vector2.INF and gps.target.distance_to(_was_target) < 2.0:
			return Vector3.INF
		_was_target = Vector2.INF
		return Vector3(gps.target.x, 0.0, gps.target.y)
	if _was_target != Vector2.INF:
		# Arrivée, le GPS s'est éteint : elle attend qu'on lui en donne un autre.
		return Vector3.INF
	if _stroll == Vector3.INF:
		_stroll = _pick_stroll()
	return _stroll


## Un carrefour à 250 m ou plus, au hasard.
func _pick_stroll() -> Vector3:
	var junctions := pilot.map.junctions
	var at := vehicle.global_position
	for attempt in 30:
		var j := junctions[_rng.randi() % junctions.size()]
		var d := j.position.distance_to(at)
		if d > 250.0 and d < 900.0:
			return j.position
	return Vector3.INF


func leave() -> void:
	if is_instance_valid(vehicle):
		vehicle.input_throttle = 0.0
		vehicle.input_brake = 0.0
		vehicle.input_steer = 0.0
		vehicle.input_handbrake = false
	if is_instance_valid(visual) and is_instance_valid(vehicle) and visual.get_parent() == vehicle.seat_parent():
		visual.position = Squad.seat_position(vehicle.data, 0, visual.look.height)
