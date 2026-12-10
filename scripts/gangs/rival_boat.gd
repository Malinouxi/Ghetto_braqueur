class_name RivalBoat
extends Node3D
## Un hors-bord des Barracudas (acte 2, la bande rivale de la mer) : un pilote
## et un tireur à bord. Il fuit (`Mode.FLEE` : il emporte la marchandise de
## Morue ; éperonné assez fort, son moteur cale et elle peut l'aborder) ou il
## la chasse (`Mode.CHASE` : il l'éperonne et son tireur l'arrose). Pilotage :
## les sondes du fond de la vedette des garde-côtes (`CoastGuard`).

enum Mode { FLEE, CHASE }

const DATA := preload("res://data/boats/delfin_900.tres")
## Turquoise et blanc : les couleurs de la bande.
const PAINT := Color(0.1, 0.68, 0.64)
const SHIRT := Color(0.1, 0.68, 0.64)
## En fuite, il va un peu moins vite qu'elle (elle peut le rattraper)...
const FLEE_SPEED := 0.8
## ... et l'attend quand elle est loin (il nargue).
const TAUNT_FROM := 110.0
const TAUNT_SPEED := 0.45
## Il ne s'éloigne pas de plus de tant de son point de départ (m).
const LEASH := 380.0
const CHASE_SPEED := 0.92
## Sous cet état, son moteur cale : il s'arrête, on peut l'aborder.
const STALL_HEALTH := 0.5
## Éperonnage : à moins de tant (m, entre les centres), en se rapprochant à
## plus de RAM_SPEED m/s, il perd RAM_DAMAGE (une fois par RAM_COOLDOWN s).
const RAM_REACH := 5.5
const RAM_SPEED := 3.0
const RAM_DAMAGE := 0.14
const RAM_COOLDOWN := 0.8
## Le tireur : portée (m), cadence (s), dégâts.
const SHOOT_RANGE := 55.0
const SHOOT_EVERY := Vector2(1.1, 2.0)
const ACCURACY := Vector2(0.4, 0.1)
const SHOT_DAMAGE := 6.0
const KILL_TEXT := "Coulée par les Barracudas"
const STALL_TOAST := "Le moteur des Barracudas cale : aborde-les !"
const DIVE_LINES: Array[String] = [
	"Les Barracudas sautent à l'eau en jurant en trois langues.",
	"« On se reverra, la Chispa ! » Plouf.",
]

var mode := Mode.FLEE
var boat: Boat
var player: Player
var pilot: CharacterVisual
var gunner: CharacterVisual
## Moteur calé (en fuite, assez abîmé).
var stalled := false
## Elle est montée à bord : l'équipage a sauté, le bateau est à elle.
var boarded := false
var anchor := Vector3.ZERO

var _rng := RandomNumberGenerator.new()
var _shoot_cd := 2.0
var _ram_cd := 0.0
var _heading := Vector3.ZERO
var _heading_timer := 0.0
var _side := 0.0
var _stuck := 0.0
var _reverse := 0.0
var _fx: CombatFx
var _shot_ray := PhysicsRayQueryParameters3D.new()


## Un hors-bord des Barracudas à flot en `xform`, ajouté sous `parent`.
static func spawn(parent: Node, who: Player, new_mode: Mode, xform: Transform3D, seed_value := 0) -> RivalBoat:
	var r := RivalBoat.new()
	r.name = "Barracudas"
	r.mode = new_mode
	r.player = who
	r.anchor = xform.origin
	r._rng.seed = seed_value if seed_value != 0 else randi()
	parent.add_child(r)
	r.boat = Boat.create_boat(DATA)
	r.boat.paint = PAINT
	r.boat.transform = xform
	r.boat.set_meta(&"rival", true)
	parent.add_child(r.boat)
	r.boat.set_driver(r)
	r.pilot = r._crew(TrafficCar.seat_position(DATA, 1.0), TrafficCar.seated_pose(DATA))
	r.gunner = r._crew(BoatModel.gunner_spot(DATA), CharacterVisual.Pose.NONE)
	r._fx = CombatFx.new()
	r._fx.name = "Tirs"
	r.add_child(r._fx)
	r._shot_ray.collision_mask = Combat.SHOT_MASK
	return r


## Tenue des Barracudas : chemise à fleurs turquoise, short blanc, lunettes.
static func look(rng: RandomNumberGenerator) -> CharacterLook:
	var l := CharacterLook.random(&"default", rng)
	var S := CharacterLook.Slot
	l.body = &"costaud" if rng.randf() < 0.4 else &"homme"
	l.top = &"hawai"
	l.bottom = &"short"
	l.hat = &"casquette" if rng.randf() < 0.4 else &""
	l.glasses = true
	l.chain = rng.randf() < 0.6
	l.colors[S.TOP] = SHIRT
	l.colors[S.BOTTOM] = Color(0.92, 0.92, 0.88)
	l.colors[S.HAT] = Color(0.92, 0.92, 0.88)
	return l


func _crew(at: Vector3, pose: CharacterVisual.Pose) -> CharacterVisual:
	var visual := CharacterVisual.new()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = 90.0
	boat.seat_parent().add_child(visual)
	visual.setup(look(_rng))
	visual.set_pose(pose, true)
	visual.position = at
	return visual


## Encore là, à flot, avec son équipage.
func is_active() -> bool:
	return is_instance_valid(boat) and not boat.is_wrecked() and not boarded


func _exit_tree() -> void:
	# Le bateau part avec l'équipage, sauf s'il est à elle.
	if is_instance_valid(boat) and not boarded:
		boat.queue_free()


func _physics_process(delta: float) -> void:
	if not is_active() or player == null:
		if is_instance_valid(boat) and not boarded:
			boat.input_throttle = 0.0
		return
	var her := player.global_position
	_check_ram(delta)
	if mode == Mode.FLEE and not stalled and boat.health < STALL_HEALTH:
		stalled = true
		EventBus.toast_requested.emit(STALL_TOAST)
	if stalled:
		boat.input_throttle = 0.0
		boat.input_brake = 1.0 if absf(boat.speed) > 0.5 else 0.0
		boat.input_steer = 0.0
	else:
		_steer(_goal(her), delta)
	_aim_and_shoot(her, delta)


## En fuite : à l'opposé d'elle, ramené vers son point de départ s'il s'en
## éloigne ; en chasse : sur elle, un peu devant.
func _goal(her: Vector3) -> Vector3:
	var pos := boat.global_position
	if mode == Mode.CHASE:
		var vel := player.vehicle.linear_velocity if player.vehicle else player.velocity
		return her + vel * 0.6
	var away := Vector3(pos.x - her.x, 0.0, pos.z - her.z)
	away = away.normalized() if away.length_squared() > 1.0 else -boat.global_basis.z
	var home := Vector3(anchor.x - pos.x, 0.0, anchor.z - pos.z)
	if home.length() > LEASH:
		away = (away + home.normalized() * 1.5).normalized()
	return pos + away * 120.0


func _steer(goal: Vector3, delta: float) -> void:
	var xf := boat.global_transform
	var pos := xf.origin
	var forward := Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized()
	var to := Vector3(goal.x - pos.x, 0.0, goal.z - pos.z)
	var dist := to.length()
	if _reverse > 0.0:
		_reverse -= delta
		boat.input_throttle = 0.0
		boat.input_brake = 1.0
		boat.input_steer = 0.0
		return
	_heading_timer -= delta
	if _heading_timer <= 0.0 or _heading == Vector3.ZERO:
		_heading_timer = CoastGuard.HEADING_EVERY
		var wanted := to / dist if dist > 0.5 else forward
		if Sea.depth_at(pos.x, pos.z) < CoastGuard.MIN_DEPTH:
			_heading = CoastGuard.deepest_heading(pos, wanted)
		else:
			_heading = CoastGuard.clear_heading(pos, wanted, dist, INF, _side)
			if _heading == Vector3.ZERO:
				_heading = CoastGuard.clear_heading(pos, wanted, dist, CoastGuard.NEAR_PROBES, _side)
		var offset := wanted.signed_angle_to(_heading, Vector3.UP) if _heading != Vector3.ZERO else 0.0
		_side = signf(offset) if absf(offset) > 0.1 else 0.0
	if _heading == Vector3.ZERO:
		_reverse = CoastGuard.REVERSE_TIME
		return
	var angle := forward.signed_angle_to(_heading, Vector3.UP)
	boat.input_steer = clampf(-angle * 2.0, -1.0, 1.0)
	var top := DATA.top_speed_kmh / 3.6
	var target_speed := top * (CHASE_SPEED if mode == Mode.CHASE else FLEE_SPEED)
	if mode == Mode.FLEE and player.global_position.distance_to(pos) > TAUNT_FROM:
		target_speed = top * TAUNT_SPEED
	target_speed *= clampf(1.0 - absf(angle) / 1.6, 0.3, 1.0)
	var v := boat.linear_velocity.dot(forward)
	var error := target_speed - v
	boat.input_throttle = clampf(error * 0.35, 0.0, 1.0)
	boat.input_brake = clampf(-error * 0.25, 0.0, 1.0) if v > 1.0 else 0.0
	if absf(angle) > 1.2:
		boat.input_throttle = minf(boat.input_throttle, 0.45)
	if boat.input_throttle > 0.3 and absf(v) < 0.6:
		_stuck += delta
		if _stuck > CoastGuard.STUCK_TIME:
			_stuck = 0.0
			_reverse = CoastGuard.REVERSE_TIME
	else:
		_stuck = maxf(_stuck - delta, 0.0)


## Elle l'éperonne avec son bateau : il s'abîme (le sien aussi, par les chocs).
func _check_ram(delta: float) -> void:
	_ram_cd -= delta
	var mine := player.vehicle as Boat
	if mine == null or _ram_cd > 0.0:
		return
	var gap := mine.global_position - boat.global_position
	gap.y = 0.0
	if gap.length() > RAM_REACH or gap.length() < 0.01:
		return
	var closing := (mine.linear_velocity - boat.linear_velocity).dot(-gap.normalized())
	if closing < RAM_SPEED:
		return
	_ram_cd = RAM_COOLDOWN
	boat.damage(RAM_DAMAGE)
	if Sea.active():
		Sea.splash(boat.global_position + gap * 0.5, 0.8)


## Peut-elle monter à bord (moteur calé, presque arrêté) ?
func can_be_carjacked() -> bool:
	return stalled and not boarded and absf(boat.speed) < Player.BOARD_SPEED


## Elle saute à bord : l'équipage plonge, le bateau est à elle.
func carjacked(_by: Node3D) -> void:
	if boarded:
		return
	boarded = true
	for v: CharacterVisual in [pilot, gunner]:
		if is_instance_valid(v):
			var at := v.global_position
			if Sea.active():
				Sea.splash(Vector3(at.x, Sea.height_at(at.x, at.z), at.z), 1.2)
			v.queue_free()
	pilot = null
	gunner = null
	if boat.driver == self:
		boat.set_driver(null)
	EventBus.toast_requested.emit(DIVE_LINES[_rng.randi() % DIVE_LINES.size()])


## Le tireur se tourne vers elle et tire quand elle est à portée.
func _aim_and_shoot(her: Vector3, delta: float) -> void:
	if not is_instance_valid(gunner):
		return
	_shoot_cd -= delta
	var muzzle := gunner.global_position + Vector3.UP * 1.35 + gunner.global_basis * Vector3(0.0, 0.0, -0.6)
	var chest := her + Vector3.UP * (1.1 if player.vehicle else 1.25)
	var d := muzzle.distance_to(chest)
	var aiming := d < SHOOT_RANGE * 1.4 and not player.is_down()
	var pose := CharacterVisual.Pose.AIM_TWO if aiming else CharacterVisual.Pose.NONE
	if gunner.get_target_pose() != pose:
		gunner.set_pose(pose, true)
	var local := boat.global_transform.affine_inverse() * her
	gunner.rotation.y = atan2(-local.x, -local.z)
	if not aiming or d > SHOOT_RANGE or _shoot_cd > 0.0:
		return
	_shoot_cd = _rng.randf_range(SHOOT_EVERY.x, SHOOT_EVERY.y)
	var chance := lerpf(ACCURACY.x, ACCURACY.y, clampf(d / SHOOT_RANGE, 0.0, 1.0))
	if player.vehicle:
		chance *= 0.5
	var dir := (chest - muzzle).normalized()
	var stop := chest
	if _rng.randf() < chance and _clear_shot(muzzle, chest):
		player.hurt(SHOT_DAMAGE, KILL_TEXT)
		_fx.impact(chest, -dir, true)
	else:
		dir = Combat.spread(dir, 4.0, _rng)
		stop = muzzle + dir * (d + 25.0)
		if Sea.active() and stop.y < Sea.height_at(stop.x, stop.z):
			# La gerbe là où la balle touche l'eau.
			var t := (muzzle.y - Sea.height_at(stop.x, stop.z)) / maxf(muzzle.y - stop.y, 0.01)
			stop = muzzle.lerp(stop, clampf(t, 0.0, 1.0))
			Sea.splash(stop, 0.3)
	_fx.muzzle_flash(muzzle, dir, 0.8)
	_fx.tracer(muzzle, stop)
	_fx.play(&"pistolet", muzzle, -2.0)
	EventBus.stimulus_emitted.emit(&"coup_de_feu", muzzle, 40.0, self)


func _clear_shot(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return true
	_shot_ray.from = from
	_shot_ray.to = to
	var exclude: Array[RID] = [boat.get_rid(), player.get_rid()]
	if player.vehicle:
		exclude.append(player.vehicle.get_rid())
	_shot_ray.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(_shot_ray).is_empty()
