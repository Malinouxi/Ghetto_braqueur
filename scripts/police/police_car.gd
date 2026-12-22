class_name PoliceCar
extends TrafficCar
## Une voiture de police et son équipage (deux policiers).
##
## En patrouille, elle roule sur rails comme la circulation. En poursuite
## (PoliceUnits), elle passe en physique, sirène hurlante : par les routes
## (itinéraire du GPS) tant que l'héroïne est loin, droit sur elle de près —
## et elle la tamponne. Près de l'héroïne à pied (ou coincée en voiture), elle
## pile et l'équipage descend. Au barrage, elle reste garée en travers de la route.
## Les policiers ne paniquent pas et ne lèvent pas les mains.

enum Task { PATROL, PURSUIT, PARKED, BLOCK }

## Vitesse de poursuite selon les étoiles (m/s).
const PURSUIT_SPEED := [15.0, 22.0, 25.0, 28.5, 32.0, 35.0]
## De plus près (et en vue), elle fonce droit sur l'héroïne.
const DIRECT_RANGE := 45.0
const ROUTE_EVERY := 1.5
## L'héroïne à pied à moins de ça : on s'arrête pour descendre.
const DISMOUNT_RANGE := 11.0
## Elle est à pied : on pile à côté d'elle (m de côté), en freinant à temps
## (décélération prévue, m/s²) pour ne pas l'écraser.
const SIDE_STOP := 3.2
const BRAKE_DECEL := 6.0
## En voiture, on ne la tamponne que si elle roule (m/s) : arrêtée, on se gare
## à côté d'elle comme quand elle est à pied.
const RAM_MIN_SPEED := 3.0
## Tamponnage (adouci après la 1.9) : à partir de tant d'étoiles, tant de m/s de
## plus qu'elle ; ensuite, la voiture lui laisse RAM_REST secondes de répit.
const RAM_STARS := 2
const RAM_EXTRA := 3.5
const RAM_CONTACT := 5.5
const RAM_REST := 3.0
## Bouchée par un autre véhicule (à moins de BLOCKED_GAP m devant) alors
## qu'elle est à moins de BLOCKED_DISMOUNT m : l'équipage descend quand même.
const BLOCKED_GAP := 2.5
const BLOCKED_DISMOUNT := 24.0
## Après la descente, l'équipage ne remonte pas avant ce temps (s).
const DISMOUNT_HOLD := 4.0

var units: PoliceUnits
var task := Task.PATROL
## Policiers à bord.
var crew := 2
var passenger: CharacterVisual
## Elle voit l'héroïne en ce moment (mis à jour par PoliceUnits).
var sees := false
## Où elle va quand elle ne voit pas l'héroïne (zone de recherche).
var search_goal := Vector3.INF
var dismounted_time := 0.0

var _route := PackedVector2Array()
var _route_index := 0
var _route_timer := 0.0
var _route_goal := Vector2.INF
var _pursuit_stuck := 0.0
var _pursuit_reverse := 0.0
var _flipped := 0.0
## Répit après un coup de pare-chocs (s) : elle suit sans taper.
var ram_rest := 0.0


func setup(new_traffic: Traffic, new_vehicle: Vehicle, new_look: CharacterLook) -> void:
	super.setup(new_traffic, new_vehicle, new_look)
	name = "Policiers"
	passenger = CharacterVisual.new()
	passenger.name = "Equipier"
	passenger.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	passenger.visibility_range_end = 70.0
	vehicle.seat_parent().add_child(passenger)
	passenger.setup(units.cop_look() if units else new_look)
	passenger.set_pose(CharacterVisual.Pose.DRIVE, true)
	var seat := seat_position(vehicle.data, new_look.height)
	seat.x = -seat.x
	passenger.position = seat


## Les policiers ne paniquent pas (ils viennent pour ça)...
func panic(_from: Vector3) -> void:
	pass


## ... et ne lèvent pas les mains.
func threaten(_seconds := 2.5) -> void:
	pass


func is_pursuing() -> bool:
	return task == Task.PURSUIT and mode != Mode.GONE


## Passe en poursuite : physique, sirène.
func start_pursuit() -> void:
	if mode == Mode.GONE:
		return
	task = Task.PURSUIT
	if mode == Mode.RAIL:
		to_physics()
	_shock = 0.0
	_route = PackedVector2Array()
	_route_timer = 0.0
	vehicle.input_handbrake = false
	vehicle.set_siren(true)


## Fin de la poursuite : sirène coupée, on rejoint la circulation.
func end_pursuit() -> void:
	if mode == Mode.GONE:
		return
	task = Task.PATROL
	vehicle.set_siren(false)
	var track := traffic.nearest_track(vehicle.global_position, -vehicle.global_basis.z)
	if track.x >= 0:
		road = track.x
		dir = track.y
		lane = track.z
	_shock = 0.0
	_stuck = 0.0


## Garée en travers de la route (barrage) ou arrêtée pour descendre.
func park(block: bool) -> void:
	task = Task.BLOCK if block else Task.PARKED
	if mode == Mode.RAIL:
		to_physics()
	_shock = 0.0
	vehicle.set_siren(true)


## Les policiers descendent : leurs silhouettes quittent la voiture.
func unload() -> void:
	crew = 0
	if visual:
		visual.visible = false
	if passenger:
		passenger.visible = false
	dismounted_time = DISMOUNT_HOLD


## Un policier remonte.
func load_one() -> void:
	crew += 1
	if crew >= 1 and visual:
		visual.visible = true
	if crew >= 2 and passenger:
		passenger.visible = true


## Côté conducteur, à côté de la portière.
func door_position(right := false) -> Vector3:
	var x := vehicle.data.body_size.x * 0.5 + 0.6
	return vehicle.global_transform * Vector3(x if right else -x, 0.0, -0.2)


## Volée : l'équipage descend (armé) au lieu de s'enfuir.
func _leave_car(danger: Vector3, _thrown: bool) -> void:
	traffic.release_junction(self)
	mode = Mode.GONE
	task = Task.PARKED
	if units and crew > 0:
		units.dismount(self, danger)
	if visual:
		visual.queue_free()
		visual = null
	if passenger:
		passenger.queue_free()
		passenger = null
	crew = 0
	vehicle.set_siren(false)
	if vehicle.driver == self:
		vehicle.set_driver(null)


func step_physics(delta: float) -> void:
	dismounted_time = maxf(dismounted_time - delta, 0.0)
	match task:
		Task.PATROL:
			super.step_physics(delta)
		Task.PARKED, Task.BLOCK:
			_stop()
		Task.PURSUIT:
			_pursue(delta)


# --- Poursuite -----------------------------------------------------------------------

func _pursue(delta: float) -> void:
	ram_rest = maxf(ram_rest - delta, 0.0)
	var xf := vehicle.global_transform
	var pos := xf.origin
	var up := xf.basis.y
	# Sur le toit : l'équipage finit par sortir.
	_flipped = _flipped + delta if up.y < 0.4 else 0.0
	if _flipped > 2.5:
		_leave_car(pos, false)
		return
	var heroine := units.heroine_position()
	# À pied, ou coincée en voiture : on pile à côté d'elle et on descend.
	# Presque arrêtée en voiture : on pile aussi (pas de tamponnage).
	var on_foot := not units.heroine_in_vehicle() or units.heroine_pinned()
	var slow := on_foot or units.heroine_velocity().length() < RAM_MIN_SPEED
	var wanted := GameState.wanted
	var goal := heroine if sees or search_goal == Vector3.INF else search_goal
	var to_goal := goal - pos
	to_goal.y = 0.0
	var d := to_goal.length()
	var max_speed := minf(float(PURSUIT_SPEED[clampi(wanted.stars, 0, 5)]), vehicle.data.top_speed_kmh / 3.6 * 0.92)
	if not sees:
		max_speed *= 0.75
	var aim: Vector3
	var direct := sees and d < DIRECT_RANGE
	if direct:
		# Droit sur elle, en visant un peu devant (là où elle sera).
		var lead := clampf(d / maxf(absf(vehicle.speed), 8.0), 0.0, 0.8)
		aim = goal + units.heroine_velocity() * lead
		if slow:
			# On s'arrête à côté d'elle, pas dessus.
			var right := xf.basis.x
			right.y = 0.0
			var side := 1.0 if (xf.affine_inverse() * goal).x >= 0.0 else -1.0
			aim -= right.normalized() * side * SIDE_STOP
		_route = PackedVector2Array()
	else:
		aim = _route_point(pos, goal, delta)
	var local := xf.affine_inverse() * aim
	var angle := atan2(local.x, -local.z)
	var max_steer := deg_to_rad(vehicle.data.max_steer_deg)
	var target_speed := max_speed
	# Ralentir pour tourner (plus le virage est serré, plus on freine).
	target_speed = minf(target_speed, lerpf(max_speed, 7.0, clampf((absf(angle) - 0.15) / 1.1, 0.0, 1.0)))
	if not direct:
		target_speed = minf(target_speed, _corner_speed(pos, max_speed))
	if slow and sees:
		# Freiner à temps pour piler à quelques mètres d'elle.
		var room := maxf(d - DISMOUNT_RANGE * 0.5, 0.0)
		target_speed = minf(target_speed, sqrt(2.0 * BRAKE_DECEL * room) + 1.0)
	# Une autre voiture (pas la sienne) bouche le passage : on finit à pied.
	var blocked := obstacle_gap < BLOCKED_GAP and not obstacle_is_player and d < BLOCKED_DISMOUNT
	if slow and sees and (d < DISMOUNT_RANGE or blocked):
		target_speed = 0.0
		if on_foot and absf(vehicle.speed) < 1.5 and crew > 0:
			units.dismount(self, heroine)
			park(false)
			return
	elif not slow and direct and d < 14.0:
		target_speed = ram_speed(units.heroine_velocity().length(), wanted.stars, ram_rest)
		if d < RAM_CONTACT and ram_rest <= 0.0:
			ram_rest = RAM_REST
	elif not sees and d < 12.0:
		target_speed = 0.0
	# Doubler par la gauche si un véhicule bouche le passage.
	if obstacle_gap < 9.0 and not direct:
		angle -= 0.35
	if _pursuit_reverse > 0.0:
		_pursuit_reverse -= delta
		vehicle.input_throttle = 0.0
		vehicle.input_brake = 1.0
		vehicle.input_handbrake = false
		vehicle.input_steer = clampf(-angle / max_steer, -1.0, 1.0)
		return
	vehicle.input_handbrake = false
	vehicle.input_steer = clampf(angle / max_steer * 1.4, -1.0, 1.0)
	if target_speed <= 0.0:
		_stop()
	else:
		var error := target_speed - vehicle.speed
		vehicle.input_throttle = clampf(error * 0.35, 0.0, 1.0)
		vehicle.input_brake = clampf(-error * 0.25, 0.0, 1.0) if vehicle.speed > 1.0 else 0.0
		# Le but est derrière : demi-tour en marche arrière.
		if absf(angle) > 2.0 and absf(vehicle.speed) < 3.0:
			_pursuit_reverse = 1.2
	# Coincée contre un mur : marche arrière.
	if target_speed > 0.0 and absf(vehicle.speed) < 0.8 and vehicle.input_throttle > 0.3:
		_pursuit_stuck += delta
		if _pursuit_stuck > 1.2:
			_pursuit_stuck = 0.0
			_pursuit_reverse = 1.3
	else:
		_pursuit_stuck = maxf(_pursuit_stuck - delta, 0.0)


## Au contact : un coup de pare-chocs, puis on la colle un moment sans taper.
static func ram_speed(hers: float, stars: int, rest: float) -> float:
	if rest > 0.0 or stars < RAM_STARS:
		return maxf(hers - 1.5, 3.0)
	return maxf(hers + RAM_EXTRA, 9.0)


## Point à suivre sur l'itinéraire routier vers `goal` (recalculé de temps en
## temps) : un peu devant, plus loin quand on va vite.
func _route_point(pos: Vector3, goal: Vector3, delta: float) -> Vector3:
	_route_timer -= delta
	var g2 := Vector2(goal.x, goal.z)
	if _route.size() < 2 or _route_timer <= 0.0 or g2.distance_to(_route_goal) > 25.0:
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


## Vitesse pour le prochain virage de l'itinéraire.
func _corner_speed(pos: Vector3, max_speed: float) -> float:
	if _route.size() < 3 or _route_index >= _route.size() - 1:
		return max_speed
	var p2 := Vector2(pos.x, pos.z)
	var a := _route[_route_index]
	var b := _route[mini(_route_index + 1, _route.size() - 1)]
	var heading := a - p2
	var next := b - a
	if heading.length_squared() < 1.0 or next.length_squared() < 1.0:
		return max_speed
	var turn := absf(heading.angle_to(next))
	var dist := heading.length()
	var corner := lerpf(max_speed, 9.0, clampf((turn - 0.2) / 1.2, 0.0, 1.0))
	# On freine assez tôt pour y arriver à la bonne vitesse.
	return sqrt(corner * corner + 2.0 * 7.0 * dist)
