class_name ChaseCar
extends HitCart
## Des tueurs de Don Fortuna en berline noire (Acte 4, 4/6) : ils rattrapent
## sa voiture par les rues (RoadPilot), se mettent à sa hauteur et le passager
## tire. Même équipage et mêmes règles que `HitCart`.

const CARS: Array[String] = ["res://data/vehicles/grosso_familia.tres", "res://data/vehicles/golfo_gti.tres"]
const CREW_HEALTH := 120.0
const TOP := 34.0
## À moins de ça, ils foncent droit sur elle (m) ; et se tiennent à cet écart.
const CLOSE := 32.0
const GAP := 9.0
const LOST := 95.0

var pilot_ai: RoadPilot
## Semés ou coincés : où les reposer derrière elle ([position, sens] ou []).
var respot := Callable()


static func launch(parent: Node, who: Player, on: IslandMap, xform: Transform3D, model := 0) -> ChaseCar:
	var h := ChaseCar.new()
	h.name = "Berline"
	h.player = who
	h.map = on
	h.health = CREW_HEALTH
	h._rng.randomize()
	h._side = -1.0 if h._rng.randf() < 0.5 else 1.0
	h._shoot_cd = 2.0
	parent.add_child(h)
	h.cart = Vehicle.create(load(CARS[model % CARS.size()]) as VehicleData)
	h.cart.paint = BLACK
	h.cart.transform = xform
	h.cart.set_meta(&"mission_locked", true)
	parent.add_child(h.cart)
	h.cart.set_driver(h)
	h.global_position = xform.origin
	h.pilot = h._crew(-1.0)
	h.gunner = h._crew(1.0)
	h.pilot_ai = RoadPilot.new(on, h.cart)
	h.pilot_ai.stops = false
	h.pilot_ai.bend = 12.0
	h.add_to_group(Combat.TARGET_GROUP)
	h._fx = CombatFx.new()
	h._fx.name = "Tirs"
	h.add_child(h._fx)
	return h


## Épaves et carcasses freinent ; les autres la poursuivent sans fin.
func _physics_process(delta: float) -> void:
	if is_active() and player:
		var her := player.global_position
		if global_position.distance_to(her) > LOST or pilot_ai.stuck_for > 7.0:
			_catch_up()
	super(delta)


func _catch_up() -> void:
	var spot: Array = respot.call() if respot.is_valid() else []
	if spot.is_empty():
		return
	pilot_ai.put(spot[0], spot[1])
	cart.linear_velocity = Vector3((spot[1] as Vector2).x, 0.0, (spot[1] as Vector2).y) * 14.0
	global_position = cart.global_position


func _steer(her: Vector3, delta: float) -> void:
	var prey := player.vehicle
	var gap := Vector2(her.x - global_position.x, her.z - global_position.z).length()
	var pace := prey.speed if prey else 0.0
	pilot_ai.top = clampf(pace + (gap - GAP) * 0.45, 3.0, TOP)
	if gap > CLOSE or prey == null:
		pilot_ai.drive(her, delta, GAP, prey)
		return
	# À sa hauteur, d'un côté : un point à côté de son coffre.
	var back := prey.global_basis.z
	var spot := her + back * 3.0 + prey.global_basis.x * _side * 3.4
	var local := cart.global_transform.affine_inverse() * Vector3(spot.x, cart.global_position.y, spot.z)
	if local.z > -2.0:
		# Déjà devant : il lève le pied et tient sa ligne.
		cart.input_throttle = 0.0
		cart.input_brake = 0.4 if cart.speed > pace else 0.0
		cart.input_steer = 0.0
		return
	var angle := atan2(local.x, -local.z)
	cart.input_handbrake = false
	cart.input_steer = clampf(angle / deg_to_rad(cart.data.max_steer_deg) * 1.2, -1.0, 1.0)
	var error := minf(pilot_ai.top, lerpf(TOP, 7.0, clampf(absf(angle) / 0.9, 0.0, 1.0))) - cart.speed
	cart.input_throttle = clampf(error * 0.5, 0.0, 1.0)
	cart.input_brake = clampf(-error * 0.3, 0.0, 1.0) if cart.speed > 1.0 else 0.0
	pilot_ai.stuck_for = pilot_ai.stuck_for + delta if absf(cart.speed) < 1.5 and pace > 4.0 else 0.0


func aim_hull() -> float:
	return 2.4
