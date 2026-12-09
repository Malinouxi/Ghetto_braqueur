class_name Helicopter
extends Vehicle
## Hélicoptère (J7) : arcade, stabilisé tout seul.
##
## Le pilote (joueur ou IA) donne une direction à plat dans le monde
## (`input_move`, longueur ≤ 1 : la vitesse voulue en part de la pointe), une
## montée (`input_climb`, −1 à 1) et, s'il ne laisse pas l'appareil se tourner
## tout seul vers où il va (`auto_yaw`), un lacet (`input_yaw`). Le rotor :
## - porte autant qu'il faut pour tenir la vitesse verticale voulue (lâcher
##   les boutons = rester à cette altitude), en ralentissant tout près du sol
##   (on se pose en douceur) ;
## - pousse à plat vers la vitesse voulue (lâcher le joystick = s'arrêter en
##   vol stationnaire), l'appareil penchant là où il accélère ;
## - ne porte qu'une fois lancé (quelques secondes après qu'on est monté), et
##   moins quand l'appareil est très penché ou abîmé : une épave tombe.
## Posé (patins au sol), il ne glisse ni ne tourne : il faut monter pour
## décoller. Les pales qui touchent un mur l'abîment et le repoussent ; celles
## qui touchent quelqu'un le tuent (et c'est un meurtre si c'est elle qui
## pilote). Un gros choc (crash) en fait une épave et éjecte le pilote.
##
## Repère : origine sous les patins, nez vers −Z (voir HeliModel).

## Temps pour lancer le rotor (s) et pour qu'il s'arrête sans pilote.
const SPIN_UP_TIME := 3.0
const SPIN_DOWN_TIME := 8.0
## Le rotor porte à partir de cette part de son régime.
const LIFT_FROM := 0.55
## Retour vers la vitesse verticale voulue (1/s), et vers la vitesse à plat.
const CLIMB_GAIN := 2.5
const SPEED_GAIN := 0.9
## Assiette : raideur (1/s²) et amortissement (1/s) ; lacet (1/s).
const TILT_GAIN := 20.0
const TILT_DAMP := 7.0
const YAW_GAIN := 4.0
## Un joystick : vitesse de lacet par radian d'écart avec la direction voulue.
const AUTO_YAW_GAIN := 2.2
## Posé : patins à moins de ça du sol (m).
const GROUND_PROBE := 0.35
## Sous lui, on regarde le sol jusque-là (m) pour freiner la descente.
const FLARE_RANGE := 10.0
## Descente au plus près du sol : FLARE_MIN + FLARE_RATE × hauteur (m/s).
const FLARE_MIN := 1.2
const FLARE_RATE := 0.9
## Changement brusque de vitesse (m/s) qui fait un crash : épave, pilote éjecté.
const CRASH_IMPACT := 14.0
## Les chocs abîment plus un hélicoptère qu'une voiture.
const HELI_IMPACT_DAMAGE := 0.04
## Pales contre un mur : dégâts (à plein régime), délai entre deux coups.
const STRIKE_DAMAGE := 0.16
const STRIKE_COOLDOWN := 0.35
const STRIKE_RAYS := 6
## Pales contre quelqu'un : épaisseur de la tranche dangereuse autour du
## disque (m, au-dessus et en dessous) et dégâts.
const BLADE_SLAB := 0.55
const BLADE_DAMAGE := 400.0
## Le rotor coupe à partir de cette part de son régime.
const CUT_FROM := 0.4
## Rotation affichée à plein régime (rad/s) : principal, queue.
const ROTOR_SPIN := 38.0
const TAIL_SPIN := 90.0
## Disque translucide à partir de cette part du régime.
const DISC_FROM := 0.6

## Régime du rotor (0 : arrêté, 1 : lancé).
var rotor := 0.0
## Patins au sol.
var landed := false
## Hauteur des patins au-dessus de ce qu'il y a dessous (FLARE_RANGE au plus).
var ground_gap := FLARE_RANGE
## Commandes (voir l'en-tête).
var input_move := Vector3.ZERO
var input_climb := 0.0
var input_yaw := 0.0
var auto_yaw := true
## Personnes fauchées par les pales (tests, statistiques).
var blade_victims := 0
## Coups de pales contre le décor.
var strikes := 0

var _rotor_node: MeshInstance3D
var _disc_node: MeshInstance3D
var _tail_node: MeshInstance3D
var _blade_angle := 0.0
var _strike_cooldown := 0.0
var _strike_turn := 0.0
var _probe := PhysicsRayQueryParameters3D.new()
var _strike_ray := PhysicsRayQueryParameters3D.new()
var _frame := 0


## Crée un hélicoptère prêt à être ajouté à la scène.
static func create_heli(heli_data: VehicleData) -> Helicopter:
	var h := Helicopter.new()
	h.data = heli_data
	h.name = heli_data.display_name.validate_node_name()
	return h


func _ready() -> void:
	super._ready()
	# Cabine, poutre de queue : l'inertie compte la queue (il tourne moins vite
	# en lacet et en tangage qu'en roulis).
	var m := data.mass
	inertia = Vector3(m * (2.0 * 2.0 + 6.0 * 6.0) / 12.0, m * (2.0 * 2.0 + 6.0 * 6.0) / 12.0, m * (2.0 * 2.0 + 2.0 * 2.0) / 12.0)
	var hub := HeliModel.hub(data)
	_rotor_node = MeshInstance3D.new()
	_rotor_node.name = "Rotor"
	_rotor_node.mesh = HeliModel.rotor_mesh(data)
	_rotor_node.position = hub + Vector3.UP * 0.12
	_rotor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rotor_node)
	_disc_node = MeshInstance3D.new()
	_disc_node.name = "Disque"
	_disc_node.mesh = HeliModel.disc_mesh(data)
	_disc_node.position = hub + Vector3.UP * 0.12
	_disc_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc_node.visible = false
	add_child(_disc_node)
	_tail_node = MeshInstance3D.new()
	_tail_node.name = "RotorDeQueue"
	_tail_node.mesh = HeliModel.tail_rotor_mesh()
	_tail_node.position = tail_rotor_position(data)
	_tail_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tail_node)
	_probe.collision_mask = WHEEL_RAY_MASK
	_probe.exclude = [get_rid()]
	_strike_ray.collision_mask = 1 | LAYER_VEHICLES | LAYER_TRAFFIC
	_strike_ray.exclude = [get_rid()]


static func tail_rotor_position(d: VehicleData) -> Vector3:
	return Vector3(0.16, d.ground_clearance + 1.75, HeliModel.TAIL_END - 0.2)


func _build_collision() -> void:
	var floor_y := data.ground_clearance
	for spec: Array in [
			["Cabine", Vector3(1.8, 1.65, 3.2), Vector3(0.0, floor_y + 0.85, -0.15)],
			["Queue", Vector3(0.35, 0.4, 4.2), Vector3(0.0, floor_y + 1.2, 3.5)],
			["Patins", Vector3(2.0, 0.12, 2.8), Vector3(0.0, 0.06, -0.08)],
		]:
		var shape := CollisionShape3D.new()
		shape.name = spec[0]
		var box := BoxShape3D.new()
		box.size = spec[1]
		shape.shape = box
		shape.position = spec[2]
		add_child(shape)


## Pas de roues.
func _build_wheels() -> void:
	_max_wheel_y = INF


func set_driver(new_driver: Node) -> void:
	super.set_driver(new_driver)
	input_move = Vector3.ZERO
	input_climb = 0.0
	input_yaw = 0.0
	if new_driver:
		sleeping = false


## Moyeu du rotor dans le monde.
func hub_position() -> Vector3:
	return global_transform * HeliModel.hub(data)


func _physics_process(delta: float) -> void:
	_frame += 1
	if on_rails:
		_spin_rotor(delta)
		_update_headlights()
		return
	if sleeping and driver == null and rotor <= 0.0:
		return
	var xform := global_transform
	var basis := xform.basis
	var v := linear_velocity
	speed = Vector2(v.x, v.z).length()
	_check_heli_impact(delta)
	_spin_rotor(delta)
	_probe_ground(xform)
	var lift_share := clampf((rotor - LIFT_FROM) / (1.0 - LIFT_FROM), 0.0, 1.0)
	if lift_share > 0.0:
		_fly(basis, v, lift_share)
	_update_water(delta, xform)
	if rotor > CUT_FROM:
		_check_strikes(delta, xform)
		if _frame % 2 == 0:
			_check_blades(xform)
	_update_headlights()
	rpm = data.redline_rpm * rotor
	input_throttle = clampf(maxf(input_climb, input_move.length()), 0.0, 1.0)


## Le rotor se lance avec un pilote (et un moteur), ralentit sans.
func _spin_rotor(delta: float) -> void:
	var running := driver != null and not is_wrecked()
	if running:
		rotor = minf(rotor + delta / SPIN_UP_TIME, 1.0)
	else:
		rotor = maxf(rotor - delta / SPIN_DOWN_TIME, 0.0)


## Patins au sol ? Et à quelle hauteur de ce qu'il y a dessous.
func _probe_ground(xform: Transform3D) -> void:
	var from := xform.origin + Vector3.UP * 0.3
	_probe.from = from
	_probe.to = from + Vector3.DOWN * (0.3 + FLARE_RANGE)
	var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
	ground_gap = FLARE_RANGE
	if not hit.is_empty():
		ground_gap = maxf(from.y - 0.3 - float((hit["position"] as Vector3).y), 0.0)
	# Sur l'eau : la surface compte comme le sol pour la descente.
	if Sea.active():
		var water := Sea.height_at(xform.origin.x, xform.origin.z)
		if Sea.floor_at(xform.origin.x, xform.origin.z) < water:
			ground_gap = minf(ground_gap, maxf(xform.origin.y - water, 0.0))
	landed = not hit.is_empty() and ground_gap < GROUND_PROBE and xform.basis.y.y > 0.7


func _fly(basis: Basis, v: Vector3, lift_share: float) -> void:
	var g := _gravity_value
	var up := basis.y
	var upright := clampf((up.y - 0.3) / 0.6, 0.0, 1.0)
	var power := lift_share * upright * engine_factor()
	var climb := clampf(input_climb, -1.0, 1.0)
	var parked := landed and climb < 0.1
	# Vertical : la vitesse voulue, freinée tout près du sol.
	var vy_target := climb * data.climb_rate * (1.0 if climb > 0.0 else 0.8)
	vy_target = maxf(vy_target, -(FLARE_MIN + ground_gap * FLARE_RATE))
	if parked:
		vy_target = -2.0
	var ay := clampf((vy_target - v.y) * CLIMB_GAIN, -g * 0.7, g)
	apply_central_force(Vector3.UP * mass * (g + ay) * power)
	# À plat : vers la vitesse voulue (rien posé au sol).
	var flat_v := Vector3(v.x, 0.0, v.z)
	var top := data.top_speed_kmh / 3.6 * engine_factor()
	var want := Vector3(input_move.x, 0.0, input_move.z).limit_length(1.0) * top
	var accel := ((want - flat_v) * SPEED_GAIN).limit_length(data.max_accel)
	if parked:
		accel = Vector3.ZERO
	apply_central_force(accel * mass * power)
	if parked:
		return
	# Assiette : il penche là où il accélère.
	var tilt := (accel / g).limit_length(tan(data.max_tilt))
	var target_up := Vector3(tilt.x, 1.0, tilt.z).normalized()
	var w := angular_velocity
	var w_tilt := w - Vector3.UP * w.y
	var alpha := up.cross(target_up) * TILT_GAIN - w_tilt * TILT_DAMP
	# Lacet : vers où il va (un joystick) ou à la demande (deux joysticks).
	var desired := 0.0
	if auto_yaw:
		var m := Vector2(input_move.x, input_move.z)
		if m.length() > 0.2:
			var forward := -basis.z
			var heading := atan2(-forward.x, -forward.z)
			var err := wrapf(atan2(-m.x, -m.y) - heading, -PI, PI)
			desired = clampf(err * AUTO_YAW_GAIN, -data.turn_rate, data.turn_rate) * smoothstep(0.2, 0.6, m.length())
	else:
		desired = -clampf(input_yaw, -1.0, 1.0) * data.turn_rate
	alpha += Vector3.UP * (desired - w.y) * YAW_GAIN
	apply_torque(_torque_for(alpha) * maxf(power, 0.2))


## Couple qui donne l'accélération angulaire `alpha` (monde), selon l'inertie.
func _torque_for(alpha: Vector3) -> Vector3:
	var b := global_basis.orthonormalized()
	var local := b.transposed() * alpha
	return b * (local * inertia)


## Un choc : dégâts ; un crash : épave, pilote éjecté (il passe par la verrière).
func _check_heli_impact(delta: float) -> void:
	var before := _last_velocity
	var change := linear_velocity - _last_velocity
	_last_velocity = linear_velocity
	_impact_cooldown -= delta
	change.y *= 0.6
	var dv := change.length()
	if dv > IMPACT_FROM and _impact_cooldown <= 0.0:
		_impact_cooldown = 0.15
		damage((dv - IMPACT_FROM) * HELI_IMPACT_DAMAGE)
	if dv > CRASH_IMPACT:
		damage(health)
		if driver != null:
			throw_rider(before, dv)


## Pales contre le décor : quelques rayons le long du disque (qui tournent
## d'une image à l'autre pour balayer tout le tour).
func _check_strikes(delta: float, xform: Transform3D) -> void:
	_strike_cooldown -= delta
	if _strike_cooldown > 0.0:
		return
	var hub := xform * HeliModel.hub(data)
	var space := get_world_3d().direct_space_state
	_strike_turn = wrapf(_strike_turn + 2.39996, 0.0, TAU)
	for i in STRIKE_RAYS:
		var a := _strike_turn + TAU * i / STRIKE_RAYS
		var dir := xform.basis * Vector3(cos(a), 0.0, sin(a))
		_strike_ray.from = hub
		_strike_ray.to = hub + dir * (data.rotor_radius - 0.1)
		var hit := space.intersect_ray(_strike_ray)
		if not hit.is_empty():
			blade_strike(hit["position"], dir)
			return


## Les pales ont tapé quelque chose en `at` (dans la direction `dir` depuis
## le moyeu) : dégâts, il est repoussé et tourne, le rotor ralentit.
func blade_strike(at: Vector3, dir: Vector3) -> void:
	_strike_cooldown = STRIKE_COOLDOWN
	strikes += 1
	damage(STRIKE_DAMAGE * rotor)
	rotor *= 0.85
	apply_central_impulse(-dir.normalized() * mass * 3.0)
	apply_torque_impulse(Vector3.UP * inertia.y * randf_range(-1.2, 1.2))
	_strike_fx(at)
	EventBus.stimulus_emitted.emit(&"accident", at, 25.0, self)


func _strike_fx(at: Vector3) -> void:
	if not is_inside_tree():
		return
	var p := VehicleModel.build_wheel_particles()
	p.name = "Eclats"
	p.one_shot = true
	p.amount = 12
	p.lifetime = 0.8
	p.explosiveness = 0.9
	p.local_coords = false
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	p.spread = 70.0
	p.color = Color(0.35, 0.33, 0.3)
	get_parent().add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## Pales contre quelqu'un : la tranche autour du disque (penché avec
## l'appareil) fauche ceux qu'elle traverse.
func _check_blades(xform: Transform3D) -> void:
	var hub := xform * HeliModel.hub(data)
	var reach := data.rotor_radius + 2.0
	var to_hub := Transform3D(xform.basis.orthonormalized(), hub).affine_inverse()
	for node in get_tree().get_nodes_in_group(Combat.TARGET_GROUP):
		var t := node as Node3D
		if t == null or t == driver or t.global_position.distance_squared_to(hub) > reach * reach:
			continue
		if not t.call(&"can_take_hit"):
			continue
		var capsule: Array = t.call(&"hit_capsule")
		if blade_crosses(to_hub * (capsule[0] as Vector3), to_hub * (capsule[1] as Vector3), float(capsule[2]), data.rotor_radius):
			_blade_hit(t, hub)


## Le segment a-b (repère du moyeu, disque dans le plan y = 0), de rayon
## `thick`, traverse-t-il la tranche dangereuse d'un rotor de rayon `radius` ?
static func blade_crosses(a: Vector3, b: Vector3, thick: float, radius: float) -> bool:
	var slab := BLADE_SLAB + thick
	var lo := minf(a.y, b.y)
	var hi := maxf(a.y, b.y)
	if hi < -slab or lo > slab:
		return false
	# Point du segment le plus proche du plan du disque.
	var t := 0.0 if absf(b.y - a.y) < 0.001 else clampf(-a.y / (b.y - a.y), 0.0, 1.0)
	var p := a.lerp(b, t)
	return Vector2(p.x, p.z).length() < radius + thick


func _blade_hit(target: Node3D, hub: Vector3) -> void:
	var out := target.global_position - hub
	out.y = 0.0
	var tangent := out.cross(Vector3.UP).normalized()
	var killed: bool = target.call(&"take_hit", BLADE_DAMAGE, hub, tangent + out.normalized() * 0.6, null)
	blade_victims += 1
	rotor *= 0.97
	var at := target.global_position
	EventBus.stimulus_emitted.emit(&"mort" if killed else &"agression", at, 30.0, self)
	if is_player_driven():
		EventBus.crime_committed.emit(&"meurtre" if killed else &"agression", at, 3 if killed else 1, driver)


func _process(delta: float) -> void:
	if rotor <= 0.0:
		if _disc_node.visible:
			_disc_node.visible = false
		return
	_blade_angle = wrapf(_blade_angle + rotor * ROTOR_SPIN * delta, 0.0, TAU)
	_rotor_node.rotation.y = _blade_angle
	_tail_node.rotation.x = wrapf(_tail_node.rotation.x + rotor * TAIL_SPIN * delta, 0.0, TAU)
	_disc_node.visible = rotor > DISC_FROM


## Le phare de l'hélicoptère éclaire le sol devant lui.
func _update_headlights() -> void:
	super._update_headlights()
	if _headlights and _headlights.spot_range < 70.0:
		_headlights.spot_range = 80.0
		_headlights.spot_angle = 26.0
		_headlights.light_energy = 8.0
		_headlights.rotation.x = deg_to_rad(-32.0)
