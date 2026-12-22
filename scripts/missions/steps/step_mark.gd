class_name StepMark
extends MissionStep
## Le type en chemise jaune (Cabines 1/6) : une cible au volant de sa
## voiture, garée à environ `distance` m du lieu. Quand elle approche (ou
## tire à côté), il démarre et file chez sa mère (un lieu nommé à
## `flee_distance` m). Sa voiture trop abîmée, braquée ou coincée, il en sort
## et s'enfuit à pied (un passant marqué) ; il faut l'abattre. Raté s'il
## arrive, s'il se perd dans la foule ou si le temps passe.

enum Phase { WAITING, DRIVING, ON_FOOT, DEAD }

const YELLOW := Color(1.0, 0.86, 0.1)
## Il démarre quand elle est à moins de ça (à pied), ou de `SPOT_DRIVING` au volant.
const SPOT := 40.0
const SPOT_DRIVING := 70.0
## En dessous de cet état, il laisse la voiture.
const BAIL_HEALTH := 0.35

@export var place := ""
@export var distance := Vector2(70.0, 120.0)
## Sa mère : un lieu nommé, le plus proche de cette distance (m).
@export var flee_distance := 650.0
@export var model: VehicleData
@export var time_limit := 0.0
@export var late_text := "Trop tard !"
@export var home_text := "Il est arrivé chez sa mère. Même toi, tu ne tires pas chez une maman."
## Consignes quand il roule, puis quand il court.
@export var flee_text := "Il file chez sa mère : arrête-le !"
@export var foot_text := "Il court ! Ne le laisse pas filer"
@export var lost_text := "Il s'est perdu dans la foule. 40 $ envolés."


static func yellow_look(rng: RandomNumberGenerator) -> CharacterLook:
	var look := CharacterLook.random(&"moyen", rng)
	look.top = &"chemise"
	look.colors[CharacterLook.Slot.TOP] = YELLOW
	return look


func _look(rng: RandomNumberGenerator) -> CharacterLook:
	return yellow_look(rng)


func _key(run: MissionRun, what: String) -> String:
	return "cible_%s_%s" % [what, run.step]


func car(run: MissionRun) -> ResponderCar:
	var c: Variant = run.vars.get(_key(run, "voiture"))
	return c as ResponderCar if c != null and is_instance_valid(c) else null


func phase(run: MissionRun) -> Phase:
	return int(run.vars.get(_key(run, "phase"), Phase.WAITING)) as Phase


func begin(run: MissionRun) -> void:
	run.vars[_key(run, "debut")] = run.elapsed
	if car(run):
		return
	var world := run.world()
	if world == null or world.traffic == null or model == null:
		return
	var center := run.resolve(place)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(run.data.id) + run.step
	var xform := _parking_spot(world, center, rng)
	var c := ResponderCar.new()
	var v := world.traffic.add_free_car(c, model, _look(rng), xform)
	v.set_meta(&"mission", run.data.id)
	c.yields_to_heroine = false
	c.task = ResponderCar.Task.PARKED
	run.vars[_key(run, "voiture")] = c
	var handle := Handle.new()
	handle.car = c
	run.missions.add_child(handle)
	run.add_prop(handle)
	run.vars[_key(run, "maman")] = _home(world.map, xform.origin)
	run.vars[_key(run, "phase")] = Phase.WAITING


## Sur la voie la plus proche d'un point tiré à la bonne distance.
func _parking_spot(world: IslandWorld, center: Vector3, rng: RandomNumberGenerator) -> Transform3D:
	var traffic := world.traffic
	for attempt in 12:
		var a := rng.randf() * TAU
		var p := center + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(distance.x, distance.y)
		var t := traffic.nearest_track(p, Vector3.FORWARD)
		if t.x < 0:
			continue
		var pose: Array = traffic.lane_pose(t.x, t.y, t.z, traffic.project(t.x, p))
		var at: Vector3 = pose[0]
		if at.distance_to(center) < distance.x * 0.6:
			continue
		var d: Vector3 = pose[1]
		return Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), at + Vector3.UP * 0.3)
	return Transform3D(Basis(), center + Vector3(distance.x, 0.5, 0.0))


## Le lieu nommé le plus proche de `flee_distance` m de `from`.
func _home(map: IslandMap, from: Vector3) -> Vector3:
	var best := from
	var best_error := INF
	if map:
		for l in map.landmarks:
			var p: Vector3 = l["position"]
			var error := absf(Vector2(p.x - from.x, p.z - from.z).length() - flee_distance)
			if error < best_error and map.coast_distance_at(p.x, p.z) > 5.0:
				best_error = error
				best = p
	return best


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get(_key(run, "debut"), run.elapsed)))


## Le passant qu'il est devenu (à pied), ou null.
func runner(run: MissionRun) -> Pedestrian:
	var c := car(run)
	var ped: Variant = run.vars.get(_key(run, "pieton"))
	if ped == null and c != null and c.escaped != null:
		ped = c.escaped
	if ped == null or not is_instance_valid(ped):
		return null
	return ped as Pedestrian


func target(run: MissionRun) -> Vector3:
	match phase(run):
		Phase.ON_FOOT:
			var ped := runner(run)
			return ped.global_position + Vector3.UP * 1.0 if ped else Vector3.INF
		Phase.DEAD:
			return Vector3.INF
	var c := car(run)
	return c.vehicle.global_position + Vector3.UP * 2.4 if c and is_instance_valid(c.vehicle) else Vector3.INF


func objective(run: MissionRun) -> String:
	var line := text
	match phase(run):
		Phase.DRIVING:
			line = flee_text
		Phase.ON_FOOT:
			line = foot_text
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


func tick(run: MissionRun, _delta: float) -> Result:
	var c := car(run)
	if c == null:
		run.fail_reason = "La cible a disparu."
		return Result.FAILED
	var v := c.vehicle
	var her := run.actor_position()
	match phase(run):
		Phase.WAITING, Phase.DRIVING:
			if c.mode == TrafficCar.Mode.GONE or not is_instance_valid(v):
				# Sorti de lui-même (braqué, coincé...).
				_on_foot(run, c)
			elif v.exploded:
				run.vars[_key(run, "phase")] = Phase.DEAD
				return Result.DONE
			elif v.health < BAIL_HEALTH or v.burn > 0.0:
				c._leave_car(her, false)
				_on_foot(run, c)
			elif phase(run) == Phase.WAITING:
				var p := run.player()
				var reach := SPOT_DRIVING if p and p.vehicle else SPOT
				if v.global_position.distance_to(her) < reach or GameState.wanted.stars > 0:
					run.vars[_key(run, "phase")] = Phase.DRIVING
					c.go(run.vars[_key(run, "maman")])
					v.set_siren(false)
					c.honk()
			elif c.arrived():
				run.fail_reason = home_text
				return Result.FAILED
		Phase.ON_FOOT:
			var ped := runner(run)
			if ped == null or not ped.marked:
				run.fail_reason = lost_text
				return Result.FAILED
			if not ped.alive:
				run.vars[_key(run, "phase")] = Phase.DEAD
				return Result.DONE
			if not ped.visible:
				run.fail_reason = lost_text
				return Result.FAILED
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	return Result.RUNNING


func _on_foot(run: MissionRun, c: ResponderCar) -> void:
	run.vars[_key(run, "phase")] = Phase.ON_FOOT
	var ped := c.escaped as Pedestrian
	if ped:
		ped.marked = true
		run.vars[_key(run, "pieton")] = ped


## Retiré avec la mission : sa voiture n'est plus à la mission, la
## circulation la reprend (et la retire quand elle est loin).
class Handle:
	extends Node

	var car: ResponderCar

	func _exit_tree() -> void:
		if car == null or not is_instance_valid(car.vehicle):
			return
		car.vehicle.remove_meta(&"mission")
		car.task = ResponderCar.Task.LEAVING
		car.exit = car.vehicle.global_position
