class_name TrafficCar
extends Node
## Le conducteur d'une voiture de la circulation (c'est lui le `driver` du
## Vehicle). Le gestionnaire (Traffic) l'appelle à chaque image.
##
## Sur rails : il suit sa voie, garde ses distances (modèle IDM), ralentit
## avant de tourner, attend son tour aux carrefours, s'arrête devant un
## passant ou l'héroïne... et klaxonne si on le bloque.
## En physique (après un choc) : il pile, râle, puis conduit pour rejoindre
## sa voie ; une fois réaligné, il remonte sur ses rails. Si la voiture est
## trop abîmée ou coincée, il l'abandonne et s'enfuit à pied.

enum Mode { RAIL, PHYSICS, GONE }

## Distances de sécurité et réactions (modèle IDM).
const MIN_GAP := 2.0
const TIME_GAP := 1.2
const ACCEL := 2.2
const COMFORT_BRAKE := 3.0
const MAX_BRAKE := 9.0
## Vitesse en physique pour rejoindre sa voie (m/s).
const RECOVER_SPEED := 7.0
## On peut ouvrir la portière d'une voiture qui roule encore au pas (m/s).
const CARJACK_SPEED := 4.0
## L'héroïne à pied, à cette distance de la carrosserie (m) : le conducteur
## pile (elle va peut-être le braquer)...
const STOP_DISTANCE := 1.2
## ... ou à cette distance si elle vient vers la voiture...
const APPROACH_DISTANCE := 2.8
## ... et il reste arrêté tant qu'elle traîne à moins de ça.
const LINGER_DISTANCE := 4.0
const HOLD_TIME := 1.5
## Au bout de ce temps arrêté pour rien, il klaxonne et repart (sauf si on le
## braque avec une arme), sans plus s'occuper d'elle pendant IGNORE_TIME.
const PATIENCE := 10.0
const IGNORE_TIME := 6.0
## Changement de voie : délai avant le suivant (s). Rangée pour une sirène :
## allure (m/s) et décalage vers le trottoir (m).
const LANE_COOLDOWN := 5.0
const YIELD_SPEED := 2.5
const YIELD_SHIFT := 1.7

var traffic: Traffic
var vehicle: Vehicle
var look: CharacterLook
## Le conducteur visible (null une fois sorti).
var visual: CharacterVisual
var mode := Mode.RAIL

# --- Où il roule ------------------------------------------------------------------
## Tronçon (index dans map.roads), sens (+1 : du début vers la fin), voie.
var road := -1
var dir := 1
var lane := 0
## Abscisse le long du tronçon (coordonnée de la route, pas du trajet).
var s := 0.0
## Mouvement prévu au bout du tronçon.
var next_road := -1
var next_dir := 1
var next_lane := 0
## Dans un carrefour : courbe suivie et distance parcourue dessus.
var in_junction := false
var junction_node: StringName
var curve := PackedVector3Array()
var curve_dist := PackedFloat32Array()
var curve_s := 0.0

# --- Conduite ---------------------------------------------------------------------
var speed := 0.0
var cruise := 12.0
## Caractère du conducteur : multiplie sa vitesse de croisière.
var temper := 1.0
## Heure de pointe : là où elle va (centre du quartier de travail ou de maison),
## préféré aux carrefours (Traffic.choose_next).
var commute_to := Vector3.ZERO
var commuting := false
## Longueur approximative du carrefour à venir (m), pour les distances, et
## angle du virage (rad).
var junction_length := 0.0
var turn_angle := 0.0
## Écart au véhicule de devant (m) et sa vitesse : calculés par Traffic.
var leader_gap := INF
var leader_speed := 0.0
## Obstacle (héroïne, passant, épave) devant : distance libre, mise à jour
## de temps en temps par Traffic.
var obstacle_gap := INF
var obstacle_is_player := false
var wait_time := 0.0
var blocked_time := 0.0
var honk_cooldown := 0.0
## Après un retour sur rails : écart à la voie qui se résorbe.
var offset := Vector3.ZERO
var yaw_offset := 0.0
## Arrêté à cause de l'héroïne (secondes restantes), et depuis combien de temps.
var held := 0.0
## Arrêt voulu à cette distance devant (camion poubelle, ambulance : voir
## GarbageCar) ; INF sinon.
var stop_gap := INF
var held_total := 0.0
var ignore_time := 0.0
## Une arme braquée sur lui (secondes restantes) : il lève les mains.
var threat_time := 0.0
## Des coups de feu tout près (secondes restantes) : il fonce sans s'arrêter.
var panic_time := 0.0

## Le conducteur une fois sorti (un passant qui fuit), ou null.
var escaped: Node3D
## Jalon « Monde » : temps avant de pouvoir changer encore de voie, et à se
## ranger à droite (une sirène arrive derrière).
var lane_cooldown := 0.0
var yield_time := 0.0
var _shock := 0.0
var _stuck := 0.0
var _reverse := 0.0
var _previous_yaw := NAN


func setup(new_traffic: Traffic, new_vehicle: Vehicle, new_look: CharacterLook) -> void:
	traffic = new_traffic
	vehicle = new_vehicle
	look = new_look
	name = "Conducteur"
	vehicle.add_child(self)
	visual = CharacterVisual.new()
	visual.name = "Chauffeur"
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = 70.0
	vehicle.seat_parent().add_child(visual)
	visual.setup(look)
	visual.set_pose(seated_pose(vehicle.data), true)
	visual.position = seat_position(vehicle.data, look.height)
	vehicle.set_driver(self)
	vehicle.set_on_rails(true)


## Haut de la tête au-dessus des pieds, assis au volant (pose DRIVE du
## shader : bassin descendu de 0,5 m), pour une taille de 1.
const SEATED_HEAD := 1.25


## Bas du bassin (pose RIDE du shader : bassin descendu de 0,3 m), pour une
## taille de 1.
const RIDE_HIPS := 0.53
## Bas du bassin au volant (pose DRIVE : bassin descendu de 0,5 m), pour une
## taille de 1 : le haut du siège d'un engin ouvert est à cette hauteur.
const SEATED_HIPS := 0.33


## Place du conducteur (à gauche, comme partout) : la tête juste sous le toit,
## un peu en arrière du pare-brise. À califourchon (deux-roues, quad) : au
## milieu de la selle. Engins ouverts : sur leur siège (VehicleModel).
static func seat_position(data: VehicleData, height := 1.0) -> Vector3:
	if data.is_aircraft():
		var cockpit := PlaneModel.seat(data) if data.is_plane() else HeliModel.seat(data)
		return Vector3(cockpit.x, cockpit.y - SEATED_HIPS * height, cockpit.z)
	if data.straddled():
		var seat := VehicleModel.straddle_seat(data)
		return Vector3(0.0, seat.y + 0.03 - RIDE_HIPS * height, seat.z)
	if data.is_open():
		var bench := VehicleModel.open_seat(data)
		return Vector3(bench.x, bench.y - SEATED_HIPS * height, bench.z)
	var roof := data.ground_clearance + data.body_size.y + data.cabin_size.y
	return Vector3(-data.track_width * 0.22, roof - 0.1 - SEATED_HEAD * height,
			data.cabin_offset_z - data.cabin_size.z * 0.5 + 0.75)


## Au volant, ou à califourchon sur une moto ou un quad.
static func seated_pose(data: VehicleData) -> CharacterVisual.Pose:
	return CharacterVisual.Pose.RIDE if data.straddled() else CharacterVisual.Pose.DRIVE


## Peut-on le sortir de sa voiture (assez lent, encore au volant) ?
func can_be_carjacked() -> bool:
	return mode != Mode.GONE and visual != null and absf(vehicle.speed) < CARJACK_SPEED


## L'héroïne ouvre la portière : le conducteur est jeté dehors et s'enfuit
## (braqué avec une arme, il sort de lui-même, les mains en l'air).
func carjacked(by: Node3D) -> void:
	var threatened := threat_time > 0.0
	if mode == Mode.RAIL:
		vehicle.set_on_rails(false, Vector3.ZERO)
	_leave_car(by.global_position, not threatened)
	EventBus.crime_committed.emit(&"braquage_voiture", vehicle.global_position, 2, by)
	EventBus.stimulus_emitted.emit(&"agression", vehicle.global_position, 18.0, by)


## Gros choc à deux-roues : le pilote est projeté et s'enfuit (Vehicle.throw_rider).
func thrown_off(_from: Vehicle, velocity: Vector3, _impact: float) -> void:
	if mode == Mode.GONE:
		return
	_leave_car(vehicle.global_position - velocity, true)


## Distance horizontale de `p` à la carrosserie (m).
func body_distance(p: Vector3) -> float:
	var local := vehicle.global_transform.affine_inverse() * p
	if absf(local.y) > 3.0:
		return INF
	var half := vehicle.data.body_size * 0.5
	return Vector2(local.x - clampf(local.x, -half.x, half.x), local.z - clampf(local.z, -half.z, half.z)).length()


## L'héroïne à pied en `pos`, à la vitesse `vel` (appelé à chaque image par
## Traffic). Si elle vient vers la voiture, ou se colle à elle, le conducteur
## pile et attend qu'elle s'éloigne : elle a le temps d'ouvrir la portière.
func watch_heroine(pos: Vector3, vel: Vector3, delta: float) -> void:
	held = maxf(held - delta, 0.0)
	ignore_time = maxf(ignore_time - delta, 0.0)
	var gap := body_distance(pos)
	if gap > LINGER_DISTANCE:
		held_total = 0.0
		return
	if (ignore_time > 0.0 or panic_time > 0.0) and threat_time <= 0.0:
		return
	var to_car := vehicle.global_position - pos
	to_car.y = 0.0
	var toward := Vector3(vel.x, 0.0, vel.z).dot(to_car.normalized()) if to_car.length_squared() > 0.01 else 0.0
	if held > 0.0 or gap < STOP_DISTANCE or (gap < APPROACH_DISTANCE and toward > 1.0):
		held = HOLD_TIME
	if held > 0.0:
		held_total += delta
		if held_total > PATIENCE and threat_time <= 0.0:
			# « Bon, elle veut quoi, celle-là ? » Coup de klaxon et il repart.
			held = 0.0
			held_total = 0.0
			ignore_time = IGNORE_TIME
			honk()


## Une arme est braquée sur lui : il pile et lève les mains (Combat l'appelle
## tant qu'elle le vise).
func threaten(seconds := 2.5) -> void:
	if mode == Mode.GONE or visual == null:
		return
	if threat_time <= 0.0:
		visual.set_pose(CharacterVisual.Pose.HANDS_UP_SEATED)
	threat_time = maxf(threat_time, seconds)
	held = maxf(held, HOLD_TIME)
	ignore_time = 0.0


## Des coups de feu tout près (ou sur sa voiture). Presque arrêté, il a une
## chance sur deux d'abandonner la voiture et de s'enfuir à pied ; sinon il
## fonce. Braqué, il n'ose pas bouger.
func panic(from: Vector3) -> void:
	if mode == Mode.GONE or visual == null or threat_time > 0.0:
		return
	if absf(vehicle.speed) < CARJACK_SPEED and randf() < 0.5:
		if mode == Mode.RAIL:
			vehicle.set_on_rails(false, Vector3.ZERO)
		_leave_car(from, false)
		return
	if panic_time <= 0.0 and honk_cooldown <= 0.0:
		honk()
	panic_time = 8.0
	held = 0.0
	held_total = 0.0
	ignore_time = IGNORE_TIME


func _update_threat(delta: float) -> void:
	if threat_time <= 0.0:
		return
	threat_time -= delta
	held = maxf(held, HOLD_TIME)
	if threat_time <= 0.0 and visual:
		visual.set_pose(seated_pose(vehicle.data))


## Passe en physique : un choc arrive.
func to_physics() -> void:
	if mode != Mode.RAIL:
		return
	mode = Mode.PHYSICS
	traffic.release_junction(self)
	in_junction = false
	vehicle.set_on_rails(false, -vehicle.global_basis.z * speed)
	_shock = randf_range(1.2, 2.2)
	_stuck = 0.0
	_reverse = 0.0


# --- Sur rails --------------------------------------------------------------------

func step_rail(delta: float) -> void:
	honk_cooldown -= delta
	_update_threat(delta)
	panic_time = maxf(panic_time - delta, 0.0)
	var limit := cruise * (1.5 if panic_time > 0.0 else 1.0)
	var gap := leader_gap
	var gap_speed := leader_speed
	if obstacle_gap < gap:
		gap = obstacle_gap
		gap_speed = 0.0
	if stop_gap < gap:
		gap = stop_gap
		gap_speed = 0.0
	lane_cooldown -= delta
	yield_time = maxf(yield_time - delta, 0.0)
	if yield_time > 0.0:
		limit = minf(limit, YIELD_SPEED)
	if not in_junction:
		# Chantier devant : on se rabat, sinon on attend avant les cônes.
		var works := traffic.works_ahead(self)
		if works < Traffic.WORKS_MERGE:
			if not (lane_cooldown <= 0.0 and traffic.try_change_lane(self)):
				var stop := maxf(works - half_length() - 1.0, 0.0)
				if stop < gap:
					gap = stop
					gap_speed = 0.0
		# Une voiture lente devant : on double si l'autre voie est libre.
		elif lane_cooldown <= 0.0 and yield_time <= 0.0 and leader_gap < Traffic.OVERTAKE_GAP \
				and leader_speed < cruise * Traffic.OVERTAKE_RATIO and distance_to_end() > 50.0:
			traffic.try_change_lane(self)
	if not in_junction:
		var to_end := distance_to_end()
		# Ralentir avant de tourner.
		limit = minf(limit, sqrt(pow(traffic.turn_speed(self), 2.0) + 2.0 * COMFORT_BRAKE * maxf(to_end - 2.0, 0.0)))
		# Feu rouge : on s'arrête avant le passage piéton.
		if to_end < 40.0 and traffic.red_light(self, to_end):
			wait_time = 0.0
			var stop := maxf(to_end - half_length() - TrafficSignals.STOP_LINE, 0.0)
			if stop < gap:
				gap = stop
				gap_speed = 0.0
		# Attendre son tour au carrefour (ligne d'arrêt = obstacle immobile).
		elif to_end < 30.0 and not traffic.may_enter(self, to_end):
			wait_time += delta
			if to_end - 1.0 < gap:
				gap = to_end - 1.0
				gap_speed = 0.0
		else:
			wait_time = 0.0
	var accel := _idm(speed, limit, gap, speed - gap_speed)
	if held > 0.0:
		# L'héroïne arrive sur lui : il pile.
		accel = -MAX_BRAKE * 1.3
	speed = maxf(speed + clampf(accel, -MAX_BRAKE * 1.3, ACCEL) * delta, 0.0)
	if gap < 0.3:
		speed = 0.0
	# Bloqué : coup de klaxon (vite si c'est l'héroïne qui gêne ; jamais les
	# mains en l'air).
	if speed < 0.5 and (obstacle_gap < 12.0 or held > 0.0) and threat_time <= 0.0:
		blocked_time += delta
		var patience := 1.5 if obstacle_is_player else (3.0 if held > 0.0 else 5.0)
		if blocked_time > patience and honk_cooldown <= 0.0:
			honk()
	else:
		blocked_time = 0.0
	_advance(speed * delta)
	var aside := Vector3.ZERO
	if yield_time > 0.0 and not in_junction:
		var d: Vector3 = traffic.lane_pose(road, dir, lane, s)[1]
		aside = Vector3(-d.z, 0.0, d.x) * YIELD_SHIFT
	offset = offset.lerp(aside, 1.0 - exp(-1.5 * delta))
	yaw_offset = lerpf(yaw_offset, 0.0, 1.0 - exp(-1.5 * delta))
	_pose_vehicle(delta)


## Passe sur la voie `new_lane` en glissant (le décalage revient à zéro en
## deux ou trois secondes).
func change_lane(new_lane: int) -> void:
	var before := point_ahead(0.0)
	lane = new_lane
	offset += before - point_ahead(0.0)
	offset.y = 0.0
	lane_cooldown = LANE_COOLDOWN


## Distance jusqu'à la ligne d'arrêt du bout de la voie.
func distance_to_end() -> float:
	var range_s := traffic.drive_range(road)
	return range_s.y - s if dir > 0 else s - range_s.x


func honk() -> void:
	honk_cooldown = randf_range(3.0, 6.0)
	Horn.play(vehicle)


func _advance(distance: float) -> void:
	while distance > 0.0:
		if in_junction:
			var left := curve_dist[curve_dist.size() - 1] - curve_s
			if distance < left:
				curve_s += distance
				return
			distance -= left
			_leave_junction()
		else:
			var to_end := distance_to_end()
			if distance < to_end:
				s += distance * dir
				return
			distance -= maxf(to_end, 0.0)
			s = traffic.drive_range(road).y if dir > 0 else traffic.drive_range(road).x
			if not traffic.may_enter(self, 0.0):
				speed = 0.0
				return
			_enter_junction()


func _enter_junction() -> void:
	junction_node = traffic.end_node(road, dir)
	traffic.occupy_junction(self, junction_node)
	var a := traffic.lane_pose(road, dir, lane, s)
	var b_s := traffic.entry_s(next_road, next_dir)
	var b := traffic.lane_pose(next_road, next_dir, next_lane, b_s)
	curve = traffic.junction_path(junction_node, a[0], a[1], b[0], b[1])
	curve_dist = Traffic.cumulative(curve)
	curve_s = 0.0
	in_junction = true
	if curve_dist[curve_dist.size() - 1] < 0.3:
		_leave_junction()


func _leave_junction() -> void:
	in_junction = false
	traffic.release_junction(self)
	road = next_road
	dir = next_dir
	lane = next_lane
	s = traffic.entry_s(road, dir)
	traffic.choose_next(self)
	cruise = traffic.cruise_speed(self)


## Pose du véhicule sur sa trajectoire (roues avant et arrière sur la voie).
func _pose_vehicle(delta: float) -> void:
	var half := vehicle.data.wheelbase * 0.5
	var front := point_ahead(half)
	var rear := point_ahead(-half)
	var forward := front - rear
	if forward.length_squared() < 0.0001:
		forward = -vehicle.global_basis.z
	forward = forward.normalized()
	var center := (front + rear) * 0.5 + offset
	center.y -= vehicle.rest_compression()
	var yaw := atan2(-forward.x, -forward.z) + yaw_offset
	var pitch := asin(clampf(forward.y, -1.0, 1.0))
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	# Braquage des roues avant d'après la courbure suivie.
	var steer := 0.0
	if not is_nan(_previous_yaw) and speed > 0.5:
		var yaw_rate := wrapf(yaw - _previous_yaw, -PI, PI) / maxf(delta, 0.0001)
		steer = atan(vehicle.data.wheelbase * yaw_rate / speed)
	_previous_yaw = yaw
	vehicle.rail_move(Transform3D(basis, center), speed, clampf(steer, -0.6, 0.6))


## Point de la trajectoire à `distance` mètres devant (négatif : derrière).
func point_ahead(distance: float) -> Vector3:
	if in_junction:
		return Traffic.sample(curve, curve_dist, curve_s + distance)
	var range_s := traffic.drive_range(road)
	var at := clampf(s + distance * dir, range_s.x - 4.0, range_s.y + 4.0)
	return traffic.lane_pose(road, dir, lane, at)[0]


## Distance parcourue sur la voie actuelle (ou négative dans un carrefour :
## ce qu'il reste avant d'entrer sur la voie suivante).
func progress() -> float:
	if in_junction:
		return curve_s - curve_dist[curve_dist.size() - 1]
	var range_s := traffic.drive_range(road)
	return s - range_s.x if dir > 0 else range_s.y - s


## La voie sur laquelle il compte pour les distances : la suivante s'il est
## dans un carrefour.
func track() -> Vector3i:
	return Vector3i(next_road, next_dir, next_lane) if in_junction else Vector3i(road, dir, lane)


func half_length() -> float:
	return vehicle.data.body_size.z * 0.5


## Du centre au bout de l'arrière (une dépanneuse traîne son bras, et peut-être
## une voiture).
func rear_length() -> float:
	return half_length() + (vehicle.tow.extra_length() if vehicle.tow else 0.0)


static func _idm(v: float, v0: float, gap: float, dv: float) -> float:
	var s_star := MIN_GAP + maxf(0.0, v * TIME_GAP + v * dv / (2.0 * sqrt(ACCEL * COMFORT_BRAKE)))
	var free := 1.0 - pow(v / maxf(v0, 0.1), 4.0)
	var interaction := pow(s_star / maxf(gap, 0.1), 2.0) if gap < 200.0 else 0.0
	return ACCEL * (free - interaction)


# --- En physique ------------------------------------------------------------------

func step_physics(delta: float) -> void:
	honk_cooldown -= delta
	var xf := vehicle.global_transform
	var up := xf.basis.y
	# Sur le toit, ou coincé trop longtemps : on abandonne la voiture.
	if up.y < 0.4:
		_stuck += delta * 2.0
	if _shock > 0.0:
		_shock -= delta
		_stop()
		if _shock <= 0.0 and randf() < 0.7:
			honk()
		return
	vehicle.input_handbrake = false
	# Où est sa voie ?
	s = traffic.project(road, xf.origin)
	var lane_point: Array = traffic.lane_pose(road, dir, lane, s)
	var lateral: Vector3 = xf.origin - (lane_point[0] as Vector3)
	lateral.y = 0.0
	if lateral.length() > 10.0:
		_stuck += delta
	var look_ahead := 6.0 + absf(vehicle.speed) * 0.6
	var range_s := traffic.drive_range(road)
	var target: Vector3 = traffic.lane_pose(road, dir, lane, clampf(s + look_ahead * dir, range_s.x, range_s.y))[0]
	var local := xf.affine_inverse() * target
	var angle := atan2(local.x, -local.z)
	var max_steer := deg_to_rad(vehicle.data.max_steer_deg)
	var target_speed := RECOVER_SPEED
	if distance_to_end() < 4.0 or obstacle_gap < 4.0:
		target_speed = 0.0
	if _reverse > 0.0:
		# Marche arrière pour se dégager, volant inversé.
		_reverse -= delta
		vehicle.input_throttle = 0.0
		vehicle.input_brake = 0.8
		vehicle.input_steer = clampf(-angle / max_steer, -1.0, 1.0)
	else:
		vehicle.input_steer = clampf(angle / max_steer * 1.3, -1.0, 1.0)
		var error := target_speed - vehicle.speed
		if target_speed == 0.0:
			_stop()
		else:
			vehicle.input_throttle = clampf(error * 0.4, 0.0, 1.0)
			vehicle.input_brake = clampf(-error * 0.3, 0.0, 1.0) if vehicle.speed > 0.5 else 0.0
		# Le but est derrière : on recule un peu.
		if absf(angle) > 1.8 and absf(vehicle.speed) < 1.0:
			_reverse = 1.5
	if target_speed > 0.0 and absf(vehicle.speed) < 0.6 and _reverse <= 0.0:
		_stuck += delta
	elif up.y > 0.4:
		_stuck = maxf(_stuck - delta * 0.5, 0.0)
	if _stuck > 7.0:
		_leave_car(xf.origin + xf.basis.z * 3.0, false)
		return
	# Réaligné sur sa voie : retour sur rails (l'écart restant se résorbe en
	# roulant). Arrêté au bout de la voie, on est moins exigeant.
	var forward := -xf.basis.z
	forward.y = 0.0
	var heading_error := absf(forward.normalized().signed_angle_to(lane_point[1], Vector3.UP))
	var loose := distance_to_end() < 6.0
	var lat_ok := lateral.length() < (2.0 if loose else 1.0)
	var heading_ok := heading_error < (0.6 if loose else 0.3)
	if lat_ok and heading_ok and up.y > 0.9 and traffic.can_rejoin(self):
		_rejoin(xf, lane_point)


## Arrêté (ou freinant) sans repartir en marche arrière : frein à main à l'arrêt.
func _stop() -> void:
	vehicle.input_throttle = 0.0
	vehicle.input_brake = 0.0
	vehicle.input_steer = 0.0
	vehicle.input_handbrake = false
	if vehicle.speed > 1.0:
		vehicle.input_brake = 1.0
	elif vehicle.speed < -1.0:
		# Poussé en arrière (un choc) : en marche arrière, c'est l'accélérateur
		# qui freine ; le frein, lui, recule (le camion des pompiers garé
		# repartait à reculons sans fin).
		vehicle.input_throttle = 1.0
	else:
		vehicle.input_handbrake = true


func _rejoin(xf: Transform3D, lane_point: Array) -> void:
	mode = Mode.RAIL
	speed = maxf(vehicle.speed, 0.0)
	var lane_pos: Vector3 = lane_point[0]
	offset = xf.origin - lane_pos
	offset.y = 0.0
	var forward := -xf.basis.z
	var lane_yaw := atan2(-(lane_point[1] as Vector3).x, -(lane_point[1] as Vector3).z)
	yaw_offset = wrapf(atan2(-forward.x, -forward.z) - lane_yaw, -PI, PI)
	_previous_yaw = NAN
	traffic.choose_next(self)
	vehicle.input_throttle = 0.0
	vehicle.input_brake = 0.0
	vehicle.input_steer = 0.0
	vehicle.input_handbrake = false
	vehicle.set_on_rails(true)


## Le conducteur sort (braquage ou épave) : il devient un passant qui fuit.
func _leave_car(danger: Vector3, thrown: bool) -> void:
	traffic.release_junction(self)
	mode = Mode.GONE
	if visual:
		var door := vehicle.global_transform * Vector3(-vehicle.data.body_size.x * 0.5 - 0.6, 0.0, 0.0)
		escaped = traffic.driver_left(look, door, vehicle.global_rotation.y + PI * 0.5, danger, thrown)
		visual.queue_free()
		visual = null
	if vehicle.driver == self:
		vehicle.set_driver(null)
