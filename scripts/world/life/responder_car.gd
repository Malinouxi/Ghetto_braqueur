class_name ResponderCar
extends TrafficCar
## Un véhicule d'urgence (jalon « Vie », étape 4) : camion de pompiers ou
## ambulance. Il roule en physique (pas sur rails) le long de l'itinéraire
## routier jusqu'à `goal`, sirène hurlante, se gare au bord de la route, attend
## que son équipe ait fini (`Incident`), puis repart vers `exit` (la circulation
## le fait disparaître loin d'elle). Volable : son équipe s'enfuit.

enum Task { GOING, PARKED, LEAVING }

const MAX_SPEED := 17.0
## Distance où il se gare (m).
const ARRIVE := 12.0
const ROUTE_EVERY := 1.5

var task := Task.GOING
var goal := Vector3.ZERO
var exit := Vector3.ZERO
## L'équipe est descendue (l'incident la gère) : elle s'enfuit si on vole.
var crew_out := false
## Appelé quand on lui prend son camion (l'incident fait fuir son équipe).
var on_stolen := Callable()
## Pile devant l'héroïne (les pilotes des courses de rue la contournent).
var yields_to_heroine := true
var _route := PackedVector2Array()
var _route_index := 0
var _route_timer := 0.0
var _route_goal := Vector2.INF
var _reverse_time := 0.0
var _stuck_time := 0.0


## Part vers `target` (en physique, sirène).
func go(target: Vector3) -> void:
	goal = target
	task = Task.GOING
	mode = Mode.PHYSICS
	speed = 0.0
	vehicle.set_on_rails(false)
	vehicle.set_siren(true)
	_route = PackedVector2Array()


## Repart vers `target` (sans sirène, sauf ambulance chargée : `siren`).
func leave(target: Vector3, siren := false) -> void:
	exit = target
	task = Task.LEAVING
	vehicle.set_siren(siren)
	_route = PackedVector2Array()


## Vitesse visée en ligne droite (m/s).
func max_speed() -> float:
	return minf(MAX_SPEED, vehicle.data.top_speed_kmh / 3.6 * 0.85)


func arrived() -> bool:
	return task == Task.PARKED


func step_physics(delta: float) -> void:
	if mode == Mode.GONE:
		return
	honk_cooldown -= delta
	match task:
		Task.PARKED:
			_stop()
		Task.GOING:
			if _drive_to(goal, delta, true):
				task = Task.PARKED
				vehicle.set_siren(false)
				_stop()
		Task.LEAVING:
			if _drive_to(exit, delta, false):
				_stop()


## Une image de conduite vers `target` ; vrai une fois arrivé (arrêté).
func _drive_to(target: Vector3, delta: float, park: bool) -> bool:
	var xf := vehicle.global_transform
	var pos := xf.origin
	var to := target - pos
	to.y = 0.0
	var d := to.length()
	if d < ARRIVE:
		_stop()
		return absf(vehicle.speed) < 0.8
	var aim := _route_point(pos, target, delta)
	var local := xf.affine_inverse() * aim
	var angle := atan2(local.x, -local.z)
	var max_steer := deg_to_rad(vehicle.data.max_steer_deg)
	var top := max_speed()
	var target_speed := lerpf(top, 6.0, clampf((absf(angle) - 0.15) / 1.1, 0.0, 1.0))
	target_speed = minf(target_speed, _corner_speed(pos, top))
	if park:
		# Freiner pour s'arrêter juste là.
		target_speed = minf(target_speed, sqrt(2.0 * 5.0 * maxf(d - ARRIVE * 0.6, 0.0)) + 1.0)
	# Quelqu'un devant : l'héroïne, on pile (et on klaxonne) ; une voiture,
	# on la contourne par la gauche.
	if obstacle_gap < 10.0 and obstacle_is_player and yields_to_heroine:
		target_speed = minf(target_speed, maxf(obstacle_gap - 3.0, 0.0) * 1.2)
		if obstacle_gap < 6.0 and honk_cooldown <= 0.0:
			honk()
	elif obstacle_gap < 8.0:
		angle -= 0.35
	if _reverse_time > 0.0:
		_reverse_time -= delta
		vehicle.input_throttle = 0.0
		vehicle.input_brake = 1.0
		vehicle.input_handbrake = false
		vehicle.input_steer = clampf(-angle / max_steer, -1.0, 1.0)
		return false
	vehicle.input_handbrake = false
	vehicle.input_steer = clampf(angle / max_steer * 1.4, -1.0, 1.0)
	if target_speed <= 0.2:
		_stop()
		return false
	var error := target_speed - vehicle.speed
	vehicle.input_throttle = clampf(error * 0.35, 0.0, 1.0)
	vehicle.input_brake = clampf(-error * 0.25, 0.0, 1.0) if vehicle.speed > 1.0 else 0.0
	if absf(angle) > 2.0 and absf(vehicle.speed) < 3.0:
		_reverse_time = 1.4
	if absf(vehicle.speed) < 0.8 and vehicle.input_throttle > 0.3:
		_stuck_time += delta
		if _stuck_time > 1.5:
			_stuck_time = 0.0
			_reverse_time = 1.4
	else:
		_stuck_time = maxf(_stuck_time - delta, 0.0)
	return false


func _route_point(pos: Vector3, target: Vector3, delta: float) -> Vector3:
	_route_timer -= delta
	var g2 := Vector2(target.x, target.z)
	if _route.size() < 2 or _route_timer <= 0.0 or g2.distance_to(_route_goal) > 5.0:
		_route_timer = ROUTE_EVERY
		_route_goal = g2
		_route = traffic.map.graph.route(Vector2(pos.x, pos.z), g2)
		_route.append(g2)
		_route_index = 0
	var p2 := Vector2(pos.x, pos.z)
	var look := 7.0 + absf(vehicle.speed) * 0.45
	while _route_index < _route.size() - 1 and _route[_route_index].distance_to(p2) < look:
		_route_index += 1
	var r := _route[mini(_route_index, _route.size() - 1)]
	return Vector3(r.x, pos.y, r.y)


func _corner_speed(pos: Vector3, top: float) -> float:
	if _route.size() < 3 or _route_index >= _route.size() - 1:
		return top
	var p2 := Vector2(pos.x, pos.z)
	var a := _route[_route_index]
	var b := _route[mini(_route_index + 1, _route.size() - 1)]
	var heading := a - p2
	var next := b - a
	if heading.length_squared() < 1.0 or next.length_squared() < 1.0:
		return top
	var turn := absf(heading.angle_to(next))
	var corner := lerpf(top, 8.0, clampf((turn - 0.2) / 1.2, 0.0, 1.0))
	return sqrt(corner * corner + 2.0 * 6.0 * heading.length())


## Les pompiers et ambulanciers ne se laissent pas « rejoindre la voie ».
func can_be_carjacked() -> bool:
	return mode != Mode.GONE and visual != null and absf(vehicle.speed) < CARJACK_SPEED


func _leave_car(danger: Vector3, thrown: bool) -> void:
	vehicle.set_siren(false)
	if on_stolen.is_valid():
		on_stolen.call(danger)
	super(danger, thrown)
