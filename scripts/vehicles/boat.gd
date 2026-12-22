class_name Boat
extends Vehicle
## Bateau (J7) : il flotte sur la houle de Sea, l'hélice le pousse, la barre
## le fait tourner.
##
## L'origine est à la ligne de flottaison, au milieu de la coque (proue vers
## −Z). Six points sous la coque comparent leur profondeur à `Sea.height_at` :
## chacun pousse comme un ressort (enfoncés du tirant d'eau, ils portent tout
## le poids) amorti en hauteur ; la houle qu'on voit est donc celle qui le
## porte, et il saute sur les crêtes quand il va vite. Dans l'eau : traînée
## (faible vers l'avant, forte de côté : la quille ; ce qui est gommé de côté
## repart en partie vers l'avant, il « carve »), hélice à la poupe (seulement
## si elle trempe), lacet arcade vers celui que demande la barre, gîte dans
## les virages, nez qui se lève en vitesse. En l'air, on le bascule
## (accélérateur, frein, barre) : les figures du jet-ski, comptées à
## l'arrivée. Retourné, le pilote tombe à l'eau et le bateau se redresse.
## Épave : il prend l'eau et coule, le pilote sort à la nage.
##
## Sans pilote et presque arrêté, il « mouille » (`moor`) : il ne fait plus que
## suivre la houle là où il est, sans physique (comme une voiture garée qui
## s'endort), et seulement près de la caméra.

## Raideur du lacet arcade et de la gîte (1/s²) et leur amortissement (1/s).
const YAW_GAIN := 6.0
const BANK_GAIN := 30.0
const BANK_DAMP := 7.0
## Vitesse (m/s) où la barre donne tout son effet (moins en dessous).
const TURN_FULL_SPEED := 7.0
## Part de la vitesse gommée de côté qui repart vers l'avant.
const CARVE := 0.55
## Amortissement vertical des points de coque (fraction du critique).
const HEAVE_DAMPING := 0.35
## Marche arrière : part de la poussée.
const REVERSE_THRUST := 0.45
## Traînée linéaire (par kg) et en plus, gaz coupés (le nez retombe, il freine).
const LINEAR_DRAG := 0.12
const COAST_DRAG := 1.5
## Sur la face d'une vague, la coque monte avec l'eau qui défile dessous (1/s) :
## à la crête, elle continue de monter, il saute.
const RIDE_RATE := 10.0
const RIDE_FROM := 6.0
## Une coque qui déjauge rebondit plus que la vague ne monte (arcade).
const RIDE_KICK := 1.7
## En l'air : accélération angulaire des figures (rad/s²), retour à plat
## sans commande (1/s²) et son amortissement (1/s).
const AIR_SPIN := 14.0
const AIR_LEVEL := 18.0
const AIR_DAMP := 6.0
## Retourné (dans l'eau) plus longtemps que ça : le pilote tombe à l'eau.
const CAPSIZE_TIME := 0.5
## Sans pilote, presque arrêté pendant ce temps : il mouille.
const MOOR_DELAY := 2.0
## Au mouillage, il ne suit la houle qu'à cette distance de la caméra.
const BOB_RANGE := 220.0
## Figures : un tour complet à 15 % près ; prime par figure.
const TRICK_TURN := TAU * 0.85
const TRICK_REWARD := 50
const ROLL_NAMES: Array[String] = ["Tonneau !", "Double tonneau !", "Triple tonneau !"]
const FLIP_NAMES: Array[String] = ["Salto !", "Double salto !", "Triple salto !"]
## Épave : elle coule en autant de secondes (la coque perd sa poussée).
const WRECK_SINK_TIME := 14.0

## Part des points de coque dans l'eau (0 à 1) : 0 en l'air ou à terre.
var wet := 0.0
## Au mouillage (sans physique, il suit la houle).
var moored := false
## Figures réussies depuis qu'on est monté (tests, HUD).
var tricks_done := 0

var _points: Array[Vector3] = []
var _point_k := 0.0
var _point_c := 0.0
var _thrust_drag := 0.0
var _linear_drag := 0.0
var _roll_inertia := 1.0
var _still_time := 0.0
var _capsized_time := 0.0
var _airborne := false
var _air_roll := 0.0
var _air_pitch := 0.0
## Gaz (ou frein) et barre tenus au décollage : ignorés en l'air tant qu'on ne
## les a pas lâchés (un saut à fond ne finit pas en salto sans le vouloir).
var _hold_pitch := false
var _hold_roll := false
var _fall_speed := 0.0
var _sink_time := 0.0
var _mooring := Vector3.ZERO
var _mooring_yaw := 0.0
var _wake: CPUParticles3D
var _spray: CPUParticles3D
var _rng := RandomNumberGenerator.new()


## Crée un bateau prêt à être ajouté à la scène.
static func create_boat(boat_data: VehicleData) -> Boat:
	var b := Boat.new()
	b.data = boat_data
	b.name = boat_data.display_name.validate_node_name()
	return b


func _ready() -> void:
	super._ready()
	_rng.randomize()
	var s := data.body_size
	var draft := maxf(-data.ground_clearance, 0.05)
	var half_beam := s.x * 0.5
	var half_length := s.z * 0.5
	# Deux points à la proue (plus serrés), deux au milieu, deux à la poupe.
	for row: Array in [[-0.38, 0.22], [0.0, 0.4], [0.4, 0.4]]:
		for side: float in [-1.0, 1.0]:
			_points.append(Vector3(side * half_beam * float(row[1]) * 2.0, data.ground_clearance, half_length * float(row[0]) * 2.0))
	var weight := data.mass * Vehicle._gravity_value
	_point_k = weight / (_points.size() * draft)
	var omega := sqrt(Vehicle._gravity_value / draft)
	_point_c = 2.0 * HEAVE_DAMPING * data.mass * omega / _points.size()
	# Traînée : linéaire (elle arrête les petites vitesses) plus quadratique,
	# réglées pour que la poussée à fond donne la vitesse de pointe.
	var top := maxf(data.top_speed_kmh / 3.6, 1.0)
	_linear_drag = minf(data.mass * LINEAR_DRAG, data.max_drive_force * 0.6 / top)
	_thrust_drag = (data.max_drive_force - _linear_drag * top) / (top * top)
	_roll_inertia = data.mass * (s.x * s.x + s.y * s.y) / 12.0
	angular_damp = 0.6
	_wake = _foam("Sillage", 26, 1.1)
	_wake.position = Vector3(0.0, 0.1, half_length + 0.2)
	_spray = _foam("Embruns", 14, 0.6)
	_spray.position = Vector3(0.0, 0.2, -half_length * 0.7)


func _foam(node_name: String, amount: int, life: float) -> CPUParticles3D:
	var p := VehicleModel.build_wheel_particles()
	p.name = node_name
	p.amount = amount
	ParticleBuffer.blank(p)
	p.lifetime = life
	p.color = Color(0.95, 0.97, 1.0)
	p.gravity = Vector3(0, -2.0, 0)
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	add_child(p)
	return p


func _build_collision() -> void:
	var s := data.body_size
	var hull := CollisionShape3D.new()
	hull.name = "Coque"
	var box := BoxShape3D.new()
	box.size = Vector3(s.x * 0.9, s.y, s.z * 0.92)
	hull.shape = box
	hull.position = Vector3(0.0, data.ground_clearance + s.y * 0.5, 0.0)
	add_child(hull)
	if data.cabin_size.y > 0.3 and data.body_style != &"jetski":
		var cabin := CollisionShape3D.new()
		cabin.name = "Cabine"
		var cabin_box := BoxShape3D.new()
		cabin_box.size = data.cabin_size
		cabin.shape = cabin_box
		cabin.position = Vector3(0.0, data.ground_clearance + s.y + data.cabin_size.y * 0.5, data.cabin_offset_z)
		add_child(cabin)


## Pas de roues.
func _build_wheels() -> void:
	_max_wheel_y = INF


func set_driver(new_driver: Node) -> void:
	if new_driver and moored:
		_cast_off()
	super.set_driver(new_driver)
	_still_time = 0.0
	if new_driver:
		tricks_done = 0


## Il mouille là où il est, cap conservé (sans physique, il suit la houle).
func moor() -> void:
	var forward := -global_basis.z
	forward.y = 0.0
	_mooring_yaw = atan2(-forward.x, -forward.z) if forward.length_squared() > 0.01 else 0.0
	_mooring = global_position
	moored = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	speed = 0.0
	_wake.emitting = false
	_spray.emitting = false
	_bob(true)


## Largue les amarres : il repasse en physique.
func _cast_off() -> void:
	moored = false
	freeze = false
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	forget_impacts()


## Au mouillage : posé sur la houle, penché comme elle (une fois sur deux
## loin de la caméra, pas du tout hors de portée).
func _bob(force := false) -> void:
	if not force:
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam and cam.global_position.distance_squared_to(_mooring) > BOB_RANGE * BOB_RANGE:
			return
	var x := _mooring.x
	var z := _mooring.z
	var slope := Sea.slope_at(x, z) * 0.6
	var basis := Basis(Vector3.UP, _mooring_yaw)
	var tilt := Basis.from_euler(Vector3(-slope.y, 0.0, slope.x))
	global_transform = Transform3D(tilt * basis, Vector3(x, Sea.height_at(x, z), z))


## Afloat : au moins un peu de coque dans l'eau.
func afloat() -> bool:
	return moored or wet > 0.05


## En l'air (sauté d'une crête ou d'un tremplin).
func in_air() -> bool:
	return _airborne


func _physics_process(delta: float) -> void:
	if moored:
		_bob()
		_update_headlights()
		return
	if on_rails:
		_update_engine()
		_update_foam()
		_update_headlights()
		return
	var xform := global_transform
	var basis := xform.basis
	var up := basis.y
	var forward := -basis.z
	var right := basis.x
	var com := xform * center_of_mass
	speed = linear_velocity.dot(forward)
	_check_boat_impact(delta)
	var was_airborne := _airborne
	var fall := -linear_velocity.y

	# Poussée d'Archimède et amortissement, point par point.
	var buoyancy := 1.0
	if is_wrecked():
		_sink_time += delta
		buoyancy = lerpf(1.0, 0.15, clampf(_sink_time / WRECK_SINK_TIME, 0.0, 1.0))
	var max_depth := data.body_size.y
	var wet_sum := 0.0
	for local in _points:
		var point := xform * local
		var depth := maxf(Sea.height_at(point.x, point.z), SeaJumps.surface_at(point.x, point.z)) - point.y
		if depth <= 0.0:
			continue
		depth = minf(depth, max_depth)
		wet_sum += minf(depth / maxf(-data.ground_clearance, 0.05), 1.0)
		var vel := linear_velocity + angular_velocity.cross(point - com)
		var lift := _point_k * depth * buoyancy - vel.y * _point_c
		apply_force(Vector3.UP * maxf(lift, -_point_k * depth), point - xform.origin)
	wet = wet_sum / _points.size()
	var on_land := Sea.floor_at(xform.origin.x, xform.origin.z) > Sea.height_at(xform.origin.x, xform.origin.z) - 0.2
	_airborne = wet <= 0.0 and not on_land
	if _airborne and not was_airborne:
		_hold_pitch = absf(input_throttle - input_brake) > 0.1
		_hold_roll = absf(input_steer) > 0.1
	if wet > 0.0:
		_apply_water(xform, forward, right, up)
	elif _airborne:
		_apply_air(delta, forward, right)
	# Retombée : gerbe, figures comptées.
	if was_airborne and not _airborne:
		if wet > 0.0 and fall > 3.0:
			Sea.splash(xform.origin, clampf(fall / 4.0, 1.0, 3.0))
		_land(up)
	if _airborne and not was_airborne:
		_air_roll = 0.0
		_air_pitch = 0.0
	_check_capsize(delta, up)
	_check_sinking()
	_update_engine()
	_update_foam()
	_update_headlights()
	_update_mooring(delta)


## Dans l'eau : traînée, quille, hélice, barre, gîte, déjaugeage.
func _apply_water(xform: Transform3D, forward: Vector3, right: Vector3, up: Vector3) -> void:
	var grip := clampf(wet * 2.5, 0.0, 1.0)
	var v := linear_velocity
	var v_fwd := v.dot(forward)
	var v_side := v.dot(right)
	var flat_forward := Vector3(forward.x, 0.0, forward.z).normalized()
	# Traînée vers l'avant, plus forte gaz coupés.
	var coast := 1.0 + COAST_DRAG * (1.0 - clampf(input_throttle, 0.0, 1.0))
	var drag := (-signf(v_fwd) * v_fwd * v_fwd * _thrust_drag - v_fwd * _linear_drag) * coast
	# Quille : la vitesse de côté est gommée, une part repart vers l'avant.
	var side := -v_side * data.mass * data.side_grip
	var carve := absf(v_side) * data.mass * data.side_grip * CARVE * signf(v_fwd)
	apply_central_force((forward * (drag + carve) + right * side) * grip)
	# Hélice (à la poupe, si elle trempe) : avant, ou arrière au frein.
	var prop := xform * Vector3(0.0, data.ground_clearance + 0.05, data.body_size.z * 0.45)
	var prop_in := prop.y < Sea.height_at(prop.x, prop.z)
	var drive := input_throttle - input_brake * REVERSE_THRUST
	if drive < 0.0 and -v_fwd > data.reverse_speed_kmh / 3.6:
		drive = 0.0
	if prop_in:
		apply_central_force(flat_forward * drive * data.max_drive_force * engine_factor())
	# Barre : vitesse de lacet visée (moins à l'arrêt, sauf si l'hélice pousse ;
	# inversée en marche arrière).
	var turn := clampf(absf(v_fwd) / TURN_FULL_SPEED, 0.0, 1.0)
	if prop_in and absf(drive) > 0.1:
		turn = maxf(turn, 0.4)
	var desired := -clampf(input_steer, -1.0, 1.0) * data.turn_rate * turn * (1.0 if v_fwd >= -0.5 else -1.0)
	var yaw_rate := angular_velocity.y
	apply_torque(Vector3.UP * (desired - yaw_rate) * _yaw_inertia * YAW_GAIN * grip)
	# Gîte vers l'intérieur du virage.
	var lean_target := clampf(yaw_rate * v_fwd / 9.8, -data.bank, data.bank)
	var roll := right.y
	var roll_rate := angular_velocity.dot(forward)
	apply_torque(forward * ((roll - sin(lean_target)) * BANK_GAIN - roll_rate * BANK_DAMP) * _roll_inertia * grip)
	# Déjauge : le nez se lève avec la vitesse (couple pur, avant contre arrière).
	var ratio := clampf(absf(v_fwd) / maxf(data.top_speed_kmh / 3.6, 1.0), 0.0, 1.0)
	var lift := data.mass * 9.8 * data.planing * 0.08 * ratio * grip
	var arm := data.body_size.z * 0.4
	apply_force(up * lift, forward * arm)
	apply_force(-up * lift, -forward * arm)
	_ride_waves(xform.origin, v, grip)
	_ride_ramp(xform.origin, v)


## Vite sur la houle : la coque suit l'eau qui monte sous elle (pente fois
## vitesse, plus la montée de la vague) ; passé la crête, l'eau retombe et
## elle continue : le saut.
func _ride_waves(at: Vector3, v: Vector3, grip: float) -> void:
	var flat := Vector2(v.x, v.z).length()
	if flat < RIDE_FROM:
		return
	var slope := Sea.slope_at(at.x, at.z)
	var now := Sea.height_at(at.x, at.z)
	var rise := (now - Sea.height_at(at.x, at.z, Sea.time - 0.05)) / 0.05
	var surface_up := (slope.x * v.x + slope.y * v.z + rise) * RIDE_KICK
	if surface_up > v.y:
		var share := clampf((flat - RIDE_FROM) / RIDE_FROM, 0.0, 1.0) * grip
		apply_central_force(Vector3.UP * (surface_up - v.y) * data.mass * RIDE_RATE * share)


## Sur un tremplin flottant (SeaJumps) : la coque monte la pente à la vitesse
## où elle avance ; à la lèvre, le dessous se dérobe : elle décolle.
func _ride_ramp(at: Vector3, v: Vector3) -> void:
	if SeaJumps.ramps.is_empty():
		return
	var ramp := SeaJumps.ramp_under(at.x, at.z)
	if ramp == null:
		return
	var up_speed := v.dot(ramp.forward) * SeaJumps.SLOPE * SeaJumps.KICK
	if up_speed > v.y:
		apply_central_force(Vector3.UP * (up_speed - v.y) * data.mass * RIDE_RATE)


## En l'air : accélérateur et frein basculent le nez, la barre fait tourner
## sur lui-même (le jet-ski) ou un peu de lacet (les autres) ; ce qui était
## tenu au décollage ne compte qu'une fois lâché. Sans commande, il se remet à
## plat tout seul (pour retomber sur la coque).
func _apply_air(delta: float, forward: Vector3, right: Vector3) -> void:
	var pitch_input := input_throttle - input_brake
	var steer := clampf(input_steer, -1.0, 1.0)
	_hold_pitch = _hold_pitch and absf(pitch_input) > 0.1
	_hold_roll = _hold_roll and absf(steer) > 0.1
	if _hold_pitch:
		pitch_input = 0.0
	if _hold_roll:
		steer = 0.0
	var control := data.air_control
	var up := global_basis.y
	var roll_rate := angular_velocity.dot(forward)
	var pitch_rate := angular_velocity.dot(right)
	var torque := Vector3.ZERO
	# Roulis : tonneaux à la barre (jet-ski), sinon retour à plat.
	if data.tricks and absf(steer) > 0.1:
		torque += forward * (steer * AIR_SPIN * control - roll_rate * AIR_DAMP * 0.3) * _roll_inertia
	else:
		var roll := atan2(right.y, up.y)
		torque += forward * (roll * AIR_LEVEL - roll_rate * AIR_DAMP) * _roll_inertia
		if not data.tricks:
			torque += Vector3.UP * (-steer) * _yaw_inertia * 1.5 * control
	# Tangage : saltos à l'accélérateur et au frein, sinon retour à plat.
	if absf(pitch_input) > 0.1:
		var spin := AIR_SPIN if data.tricks else AIR_SPIN * 0.3
		torque += right * (-pitch_input * spin * control - pitch_rate * AIR_DAMP * 0.3) * _pitch_inertia
	else:
		var pitch := atan2(-forward.y, up.y)
		torque += right * (pitch * AIR_LEVEL * 0.5 - pitch_rate * AIR_DAMP) * _pitch_inertia
	apply_torque(torque)
	_air_roll += roll_rate * delta
	_air_pitch += pitch_rate * delta


## Retombée : figures réussies (bien à plat) récompensées.
func _land(up: Vector3) -> void:
	if not data.tricks or not is_player_driven():
		return
	var rolls := int(absf(_air_roll) / TAU + (TAU - TRICK_TURN) / TAU)
	var flips := int(absf(_air_pitch) / TAU + (TAU - TRICK_TURN) / TAU)
	_air_roll = 0.0
	_air_pitch = 0.0
	if rolls + flips <= 0 or up.dot(Vector3.UP) < 0.5:
		return
	var names: Array[String] = []
	if rolls > 0:
		names.append(ROLL_NAMES[mini(rolls, ROLL_NAMES.size()) - 1])
	if flips > 0:
		names.append(FLIP_NAMES[mini(flips, FLIP_NAMES.size()) - 1])
	var count := rolls + flips
	tricks_done += count
	var reward := TRICK_REWARD * count * count
	GameState.add_money(reward)
	EventBus.toast_requested.emit("%s +%d $" % [" ".join(names), reward])


## Choc contre un quai, un autre bateau : la retombée dans l'eau compte à
## peine (elle est molle).
func _check_boat_impact(delta: float) -> void:
	var change := linear_velocity - _last_velocity
	_last_velocity = linear_velocity
	_impact_cooldown -= delta
	change.y *= 0.1
	var dv := change.length()
	if dv > IMPACT_FROM and _impact_cooldown <= 0.0:
		_impact_cooldown = 0.15
		damage((dv - IMPACT_FROM) * IMPACT_DAMAGE)


## Retourné dans l'eau : le pilote tombe à l'eau ; sans pilote, il se redresse.
func _check_capsize(delta: float, up: Vector3) -> void:
	if up.dot(Vector3.UP) < 0.2 and not _airborne:
		_capsized_time += delta
	else:
		_capsized_time = 0.0
		_flip_timer = 0.0
		return
	if _capsized_time > CAPSIZE_TIME and driver != null and driver.has_method(&"bail_out"):
		driver.call(&"bail_out", self)
	if driver == null:
		_flip_timer += delta
		if _flip_timer > FLIP_DELAY:
			flip_upright()
			_capsized_time = 0.0


## Épave qui coule : le pont passe sous l'eau, le pilote sort à la nage.
func _check_sinking() -> void:
	if not is_wrecked():
		return
	if global_position.y < SUNK_LIMIT:
		freeze = true
	if driver == null:
		return
	var deck := global_transform * Vector3(0.0, data.ground_clearance + data.body_size.y, 0.0)
	if deck.y < Sea.height_at(deck.x, deck.z) and driver.has_method(&"bail_out"):
		driver.call(&"bail_out", self)


## Sans pilote et presque arrêté dans l'eau : il mouille au bout de MOOR_DELAY.
func _update_mooring(delta: float) -> void:
	# Vitesse à plat : au large, la houle le soulève sans cesse.
	var still := Vector2(linear_velocity.x, linear_velocity.z).length() < 0.8 and angular_velocity.length() < 0.5
	if driver == null and towed_by == null and still and wet > 0.2 and not is_wrecked() \
			and global_basis.y.dot(Vector3.UP) > 0.8:
		_still_time += delta
		if _still_time >= MOOR_DELAY:
			_still_time = 0.0
			moor()
	else:
		_still_time = 0.0


func _update_engine() -> void:
	gear = 1
	var top := maxf(data.top_speed_kmh / 3.6, 1.0)
	var drive := maxf(input_throttle, input_brake * 0.6)
	var load := clampf(0.3 * drive + 0.7 * absf(speed) / top, 0.0, 1.0)
	# Hélice hors de l'eau (en l'air) : le moteur s'emballe.
	if _airborne and input_throttle > 0.1:
		load = 0.95
	var target := lerpf(data.idle_rpm, data.redline_rpm, load)
	rpm = lerpf(rpm if rpm > 0.0 else data.idle_rpm, target, 0.12)


## Sillage à la poupe et embruns à la proue en vitesse.
func _update_foam() -> void:
	# Caché (bateau au large loin de la caméra, SeaTraffic) : rien à simuler.
	var shown := visible
	var moving := absf(speed) > 3.0
	_wake.emitting = shown and moving and (on_rails or wet > 0.0)
	_spray.emitting = shown and absf(speed) > 9.0 and (on_rails or wet > 0.0)


## Rien à faire sur rails pour les roues.
func _update_wheel_visuals(_delta: float) -> void:
	pass
