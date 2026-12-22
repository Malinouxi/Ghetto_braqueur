class_name Airplane
extends Aircraft
## Avion léger (J7) : arcade, mais il vole comme un avion.
##
## Au sol, il roule sur trois roues (ressorts amortis au bout de rayons) : la
## roulette avant tourne (moins en vitesse), les roues tiennent de côté, on
## freine gaz coupés. Il ne quitte le sol que si on tire (« Monter ») et qu'il
## va plus vite que son décrochage (`stall_speed_kmh`).
##
## En l'air, l'aile porte selon la vitesse au carré : assez vite, elle tient
## la montée voulue (`input_climb` ; lâcher = garder son altitude : trim
## automatique) ; trop lent, elle ne porte plus son poids : il décroche
## (`stalled`), le nez tombe, il reprend de la vitesse en piquant. Monter
## coûte de la vitesse, descendre en donne. Il tourne en s'inclinant : vers
## `input_move` (un joystick, `auto_yaw`) ou au manche (`input_roll`, deux
## joysticks) ; la gouverne de direction (`input_yaw`) aide un peu. Le nez suit
## la trajectoire, la dérive empêche de glisser de côté. Au bord de la carte,
## les turbulences le font virer vers l'île.
##
## Gaz (`input_power`, −1 à 1) : 0 = croisière en l'air (frein au sol), 1 =
## plein gaz, −1 = ralenti. Atterrissage simplifié : en descendant près du sol,
## la descente ralentit (arrondi) et, au joystick, les gaz se coupent seuls.
## Toucher trop fort abîme l'avion, beaucoup trop fort en fait une épave.

## Train : course des jambes (m, du haut de la jambe au sol), fréquence (Hz)
## et amortissement (la part du poids de chaque roue : PlaneModel.SPECS).
const GEAR_TRAVEL := 0.7
const GEAR_FREQUENCY := 2.5
const GEAR_DAMPING := 0.5
## Roues : vitesse de côté annulée (1/s), adhérence, roulement (part de la
## charge de chaque roue).
const GRIP := 10.0
const GRIP_MU := 0.9
const ROLL_RESIST := 0.02
## Roulette avant : braquage à l'arrêt et en vitesse (rad), vitesse (m/s) où
## il est au plus petit.
const STEER_MAX := 0.7
const STEER_AT_SPEED := 0.06
const STEER_FADE_SPEED := 25.0
const STEER_DAMP := 0.9
## Gaz : croisière (quand on ne pousse pas, en l'air), vitesse de la manette (1/s).
const CRUISE_POWER := 0.55
const THROTTLE_RATE := 0.8
## Montée : retour vers la vitesse verticale voulue (1/s), descente au plus
## (× climb_rate), portance au plus (en g), ce qui reste sous le décrochage.
const CLIMB_GAIN := 1.6
const DIVE_RATE := 1.4
const MAX_LOAD := 2.5
const STALL_LIFT := 0.6
## Monter ralentit, descendre accélère (part de g le long de la trajectoire).
const ENERGY := 0.6
## Un joystick : lancé plein gaz au sol, il décolle tout seul passé ce
## multiple de son décrochage, et grimpe ainsi jusqu'à AUTO_CLIMB_TO m du sol
## (sauf si on monte ou descend soi-même).
const AUTO_ROTATE_AT := 1.1
const AUTO_ROTATE_CLIMB := 0.7
const AUTO_CLIMB_TO := 20.0
## Dérive : glissade annulée (1/s).
const KEEL := 2.5
## Assiette : raideur (1/s²), amortissement (1/s) ; un joystick : virage par
## radian d'écart avec la direction voulue.
const ATTITUDE_GAIN := 9.0
const ATTITUDE_DAMP := 4.5
const HEADING_GAIN := 1.6
## Nez levé (rad) : un peu toujours (l'aile porte), plus en montée ; nez
## baissé quand il décroche ; jamais plus piqué ni plus cabré que ça.
const CRUISE_ATTITUDE := 0.04
const CLIMB_ATTITUDE := 0.14
const STALL_NOSE := 0.5
const MAX_DIVE := 1.0
const MAX_CLIMB := 0.6
## Arrondi : descente au plus près du sol, FLARE_MIN + FLARE_RATE × hauteur
## (m/s) ; au joystick, gaz coupés en descendant sous LANDING_IDLE_BELOW m.
const FLARE_MIN := 1.2
const FLARE_RATE := 0.9
const LANDING_IDLE_BELOW := 25.0
## Toucher le sol en descendant à plus de ça (m/s) : dégâts ; à plus de ça : crash.
const HARD_LANDING := 5.0
const HARD_LANDING_DAMAGE := 0.25
const CRASH_LANDING := 9.0
## Hélice : rotation affichée à plein régime (rad/s), disque au-delà de cette
## part du régime.
const PROP_SPIN := 110.0
const PROP_DISC_FROM := 0.45
const STALL_MESSAGE := "Décrochage ! Pique du nez pour reprendre de la vitesse."

## Gaz (voir l'en-tête), manche (droite positive).
var input_power := 0.0
var input_roll := 0.0
## Manette des gaz réelle (0 à 1), vitesse dans l'axe (m/s).
var throttle := 0.0
var airspeed := 0.0
## L'aile ne porte plus son poids.
var stalled := false
## Roues qui touchent le sol.
var gear_contacts := 0
## Atterrissages trop durs (tests, statistiques).
var hard_landings := 0
## Décollage tout seul en cours (un joystick, plein gaz : AUTO_ROTATE_AT).
var auto_takeoff := false

var _gear_query := PhysicsRayQueryParameters3D.new()
## Cotes de l'appareil (PlaneModel.SPECS), ses roues (ou flotteurs).
var _spec := {}
var _wheels: Array = []
var _props: Array[MeshInstance3D] = []
var _prop_discs: Array[MeshInstance3D] = []
var _prop_angle := 0.0
var _air_time := 0.0
var _sink := 0.0
var _stall_warned := false


## Crée un avion prêt à être ajouté à la scène.
static func create_plane(plane_data: VehicleData) -> Airplane:
	var p := Airplane.new()
	p.data = plane_data
	p.name = plane_data.display_name.validate_node_name()
	return p


func _ready() -> void:
	super._ready()
	_wheels = _spec["wheels"]
	center_of_mass = _spec["com"]
	var m := data.mass
	var span := data.wingspan * 0.6
	var length: float = _spec["length"]
	inertia = Vector3(m * (1.7 + length * length) / 12.0, m * (span * span + length * length) / 12.0,
			m * (span * span + 1.7) / 12.0)
	_push_home = false
	_vertical_impact = 1.0
	_gear_query.collision_mask = WHEEL_RAY_MASK
	_gear_query.exclude = [get_rid()]
	for hub: Vector3 in _spec["props"]:
		_add_prop(hub)


func _add_prop(hub: Vector3) -> void:
	var prop := MeshInstance3D.new()
	prop.name = "Helice%d" % (_props.size() + 1)
	prop.mesh = PlaneModel.prop_mesh(data)
	prop.position = hub
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(prop)
	_props.append(prop)
	var disc := MeshInstance3D.new()
	disc.name = "DisqueHelice%d" % (_prop_discs.size() + 1)
	disc.mesh = PlaneModel.prop_disc_mesh(data)
	disc.position = hub
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.visible = false
	add_child(disc)
	_prop_discs.append(disc)


## Appelé par Vehicle._ready, avant la fin du nôtre : les cotes d'abord.
func _build_collision() -> void:
	_spec = PlaneModel.spec(data)
	for entry: Array in _spec["boxes"]:
		_add_box(entry[0], entry[1], entry[2])
	var n := 0
	for wing: Array in _spec["wings"]:
		_add_box("Aile" if n == 0 else "Aile%d" % (n + 1), Vector3(data.wingspan - n * 1.2, 0.2, float(wing[2])), Vector3(0.0, float(wing[0]), float(wing[1])))
		n += 1


func _add_box(shape_name: String, size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.name = shape_name
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	add_child(shape)


## Les roues sont des rayons (voir _update_gear).
func _build_wheels() -> void:
	_max_wheel_y = INF


func set_driver(new_driver: Node) -> void:
	super.set_driver(new_driver)
	input_power = 0.0
	input_roll = 0.0


func _physics_process(delta: float) -> void:
	if on_rails:
		return
	if sleeping and driver == null:
		return
	var xform := global_transform
	var v := linear_velocity
	speed = v.length()
	_check_air_impact(delta)
	_probe_ground(xform)
	_update_gear(xform)
	landed = gear_contacts > 0
	_check_touchdown(delta)
	_fly(xform.basis, v, delta)
	_apply_turbulence(delta, xform)
	_update_water(delta, xform)
	_update_headlights()
	_settle(delta)
	var running := driver != null and not is_wrecked()
	rpm = lerpf(data.idle_rpm, data.redline_rpm, throttle) if running else 0.0
	input_throttle = throttle


## Garé (sans pilote, immobile sur ses trois roues) : il s'endort, plus rien
## à calculer jusqu'à ce qu'on le touche ou qu'on y monte.
func _settle(delta: float) -> void:
	var still := linear_velocity.length_squared() < 0.02 and angular_velocity.length_squared() < 0.02
	if driver == null and still and gear_contacts == _wheels.size():
		_rest_time += delta
		if _rest_time >= REST_DELAY:
			_rest_time = 0.0
			sleeping = true
	else:
		_rest_time = 0.0


## Les roues : ressort amorti le long de la jambe, adhérence de côté,
## roulement ou freins ; la roulette (devant, ou derrière) braque.
func _update_gear(xform: Transform3D) -> void:
	var com := xform * center_of_mass
	var fwd := -xform.basis.z
	var up := xform.basis.y
	var steer := _nose_wheel_angle()
	var braking := _braking()
	var contacts := 0
	for wheel: Array in _wheels:
		var ground := _ground_under(xform, Vector3(wheel[0], wheel[2], wheel[1]))
		if ground.is_empty():
			continue
		contacts += 1
		var point: Vector3 = ground["point"]
		var n: Vector3 = ground["normal"]
		var m := mass * float(wheel[3])
		var k := m * pow(TAU * GEAR_FREQUENCY, 2.0)
		var c := 2.0 * GEAR_DAMPING * sqrt(k * m)
		var vp := linear_velocity + angular_velocity.cross(point - com)
		var load := maxf(k * float(ground["depth"]) - c * vp.dot(n), 0.0)
		var wheel_fwd := fwd
		if wheel[4]:
			# Devant le centre de gravité, elle tourne vers le virage ; derrière, à l'envers.
			wheel_fwd = fwd.rotated(up, -steer if float(wheel[1]) < center_of_mass.z else steer)
		wheel_fwd = (wheel_fwd - n * wheel_fwd.dot(n)).normalized()
		var side := n.cross(wheel_fwd).normalized()
		var grip := GRIP_MU * load * float(ground.get("grip", 1.0))
		var f_side := clampf(-vp.dot(side) * m * GRIP, -grip, grip)
		var resist: float = (float(_spec["brake"]) if braking else ROLL_RESIST) * load
		var f_roll := -clampf(vp.dot(wheel_fwd) * m * 8.0, -resist, resist)
		apply_force(n * load + side * f_side + wheel_fwd * f_roll, point - xform.origin)
	gear_contacts = contacts


## Ce que touche la roue dont le bas est en `foot` (repère de l'avion) :
## {"point", "normal", "depth" (enfoncement de la jambe), "grip"}, vide en l'air.
func _ground_under(xform: Transform3D, foot: Vector3) -> Dictionary:
	var top := xform * (foot + Vector3.UP * GEAR_TRAVEL)
	_gear_query.from = top
	_gear_query.to = top - xform.basis.y * (GEAR_TRAVEL + 0.1)
	var hit := get_world_3d().direct_space_state.intersect_ray(_gear_query)
	if hit.is_empty():
		return {}
	var depth := GEAR_TRAVEL - top.distance_to(hit["position"])
	return {} if depth <= 0.0 else {"point": hit["position"], "normal": hit["normal"], "depth": depth}


## Freins : au sol, gaz coupés (joystick lâché ou tiré).
func _braking() -> bool:
	return driver == null or input_power <= 0.05


## Braquage de la roulette avant (rad, droite positive).
func _nose_wheel_angle() -> float:
	var limit := lerpf(STEER_MAX, STEER_AT_SPEED, clampf(speed / STEER_FADE_SPEED, 0.0, 1.0))
	if auto_yaw:
		var m := Vector2(input_move.x, input_move.z)
		if m.length() < 0.2:
			return 0.0
		# Elle contrebraque avant d'être dans l'axe (sinon, un avion lourd passe outre).
		return clampf(turn_error(m) * 1.5 + angular_velocity.y * STEER_DAMP, -limit, limit)
	return clampf(input_yaw, -1.0, 1.0) * limit


## Écart (rad, droite positive) entre son cap et la direction `m` (à plat, x/z).
func turn_error(m: Vector2) -> float:
	var forward := -global_basis.z
	var heading := atan2(-forward.x, -forward.z)
	return -wrapf(atan2(-m.x, -m.y) - heading, -PI, PI)


## Atterrissage : retoucher le sol trop vite abîme, beaucoup trop vite casse.
func _check_touchdown(delta: float) -> void:
	if gear_contacts == 0:
		_air_time += delta
		_sink = maxf(-linear_velocity.y, 0.0)
		return
	if _air_time > 0.5:
		if _sink > CRASH_LANDING:
			crash(linear_velocity, _sink)
		elif _sink > HARD_LANDING:
			hard_landings += 1
			damage(HARD_LANDING_DAMAGE)
	_air_time = 0.0


func _fly(basis: Basis, v: Vector3, delta: float) -> void:
	var g := _gravity_value
	var f := -basis.z
	var up := basis.y
	var v_stall := data.stall_speed_kmh / 3.6
	var v_top := data.top_speed_kmh / 3.6
	airspeed = v.dot(f)
	var climb := clampf(input_climb, -1.0, 1.0)
	if auto_yaw and driver != null and absf(climb) < 0.05 and input_power >= 0.9:
		if landed and airspeed >= v_stall * AUTO_ROTATE_AT:
			auto_takeoff = true
	else:
		auto_takeoff = false
	if auto_takeoff:
		if landed or ground_gap < AUTO_CLIMB_TO:
			climb = AUTO_ROTATE_CLIMB
		else:
			auto_takeoff = false
	# Gaz.
	var power := clampf(input_power, -1.0, 1.0) if driver != null else -1.0
	var wanted := maxf(power, 0.0)
	if not landed:
		wanted = CRUISE_POWER + (1.0 - CRUISE_POWER) * power if power >= 0.0 else CRUISE_POWER * (1.0 + power)
		if auto_yaw and climb < -0.1 and ground_gap < LANDING_IDLE_BELOW:
			wanted = 0.0
	throttle = move_toward(throttle, wanted * engine_factor(), THROTTLE_RATE * delta)
	# Poussée, traînée (la vitesse de pointe à plein gaz), monter coûte de la vitesse.
	var vlen := v.length()
	var drag := data.max_accel / (v_top * v_top)
	var force := f * throttle * data.max_accel - v * drag * vlen
	# Portance : la montée voulue, tant que l'aile porte (vitesse au carré).
	var lift_cap := g * pow(maxf(airspeed, 0.0) / v_stall, 2.0)
	if airspeed < v_stall:
		lift_cap *= STALL_LIFT
	lift_cap = minf(lift_cap, g * MAX_LOAD) * (1.0 if health > 0.0 else 0.3)
	var vy_target := climb * data.climb_rate * (1.0 if climb > 0.0 else DIVE_RATE)
	vy_target = maxf(vy_target, -(FLARE_MIN + ground_gap * FLARE_RATE))
	var lift := 0.0
	if not landed or climb > 0.05:
		var ay := clampf((vy_target - v.y) * CLIMB_GAIN, -g, g * 1.5)
		lift = clampf(g + ay, 0.0, lift_cap)
	force += Vector3.UP * lift
	# Ce que l'aile porte, la pente le rend en vitesse (ou le prend) : en chute
	# libre, la gravité s'en charge déjà.
	if vlen > 1.0 and not landed:
		force -= v / vlen * (v.y / vlen) * minf(lift, g) * ENERGY
	_update_stall(airspeed < v_stall and not landed and ground_gap > 2.0)
	# Virage : vers la direction voulue (un joystick) ou au manche.
	var turn := 0.0
	if auto_yaw:
		var m := Vector2(input_move.x, input_move.z)
		if m.length() > 0.2:
			turn = clampf(turn_error(m) * HEADING_GAIN, -1.0, 1.0)
	else:
		turn = clampf(input_roll + input_yaw * 0.4, -1.0, 1.0)
	# Turbulences : il vire vers l'île, d'autant plus qu'elles sont fortes.
	if turbulence > 0.0 and home != Vector2.ZERO:
		turn = lerpf(turn, clampf(turn_error(home) * HEADING_GAIN, -1.0, 1.0), turbulence)
	if landed:
		apply_central_force(force * mass)
		return
	var authority := clampf(lift_cap / g, 0.0, 1.0)
	var yaw_rate := -turn * data.turn_rate * authority
	force += Vector3(yaw_rate * v.z, 0.0, -yaw_rate * v.x)
	# Dérive : pas de glissade de côté.
	var right := Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	force -= right * v.dot(right) * KEEL
	apply_central_force(force * mass)
	# Assiette : le nez suit la trajectoire (un peu levé), les ailes penchent
	# dans le virage.
	var flat_v := Vector3(v.x, 0.0, v.z)
	var flat := flat_v / flat_v.length() if flat_v.length() > 3.0 else Vector3(f.x, 0.0, f.z).normalized()
	var path := atan2(v.y, maxf(flat_v.length(), 1.0))
	var pitch := clampf(path, -MAX_DIVE, -STALL_NOSE) if stalled \
			else clampf(path + CRUISE_ATTITUDE + CLIMB_ATTITUDE * maxf(climb, 0.0), -MAX_DIVE, MAX_CLIMB)
	var fwd_des := flat * cos(pitch) + Vector3.UP * sin(pitch)
	var level_up := (Vector3.UP - fwd_des * fwd_des.y).normalized()
	var level_right := fwd_des.cross(level_up)
	var bank := turn * data.max_tilt
	var up_des := level_up * cos(bank) + level_right * sin(bank)
	var alpha := f.cross(fwd_des) * ATTITUDE_GAIN + up.cross(up_des) * ATTITUDE_GAIN \
			- (angular_velocity - Vector3.UP * yaw_rate) * ATTITUDE_DAMP
	apply_torque(_torque_for(alpha))


func _update_stall(now: bool) -> void:
	stalled = now
	if not now:
		_stall_warned = false
	elif not _stall_warned and is_player_driven():
		_stall_warned = true
		EventBus.toast_requested.emit(STALL_MESSAGE)


func _process(delta: float) -> void:
	if _props.is_empty():
		return
	var share := rpm / data.redline_rpm if data.redline_rpm > 0.0 else 0.0
	if share <= 0.0:
		if _prop_discs[0].visible:
			for disc in _prop_discs:
				disc.visible = false
		return
	_prop_angle = wrapf(_prop_angle + share * PROP_SPIN * delta, 0.0, TAU)
	for i in _props.size():
		_props[i].rotation.z = _prop_angle if i % 2 == 0 else -_prop_angle
		_prop_discs[i].visible = share > PROP_DISC_FROM


## Phare d'atterrissage : loin devant, un peu vers le bas.
func _update_headlights() -> void:
	super._update_headlights()
	if _headlights and _headlights.spot_range < 70.0:
		_headlights.spot_range = 90.0
		_headlights.spot_angle = 22.0
		_headlights.light_energy = 8.0
		_headlights.position = _spec["lamp"]
		_headlights.rotation.x = deg_to_rad(-8.0)
