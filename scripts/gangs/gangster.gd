class_name Gangster
extends Node3D
## Un membre de gang à pied (les Requins du Bitume) : il garde son coin de
## rue en roulant des mécaniques, puis attaque l'héroïne quand elle approche,
## tire sur lui ou sur ses copains (GangCrew décide).
##
## - En attaque : il tire par rafales quand il la voit à portée, sinon il
##   court vers elle et s'arrête à quelques mètres (il ne menotte personne).
## - C'est une cible (groupe Combat.TARGET_GROUP) qui se défend : is_threat().
## - Une voiture peut le renverser.
##
## Comme les policiers, aucune physique : GangCrew l'appelle à chaque image.

enum State { IDLE, ATTACK, FLYING, DOWN, DEAD }

const WALK_SPEED := 1.2
const RUN_SPEED := 5.4
const HEALTH := 70.0
const SHOOT_RANGE := 30.0
## Il ne s'approche pas plus près (m) : il tire.
const KEEP_DISTANCE := 8.0
const SHOOT_INTERVAL := Vector2(0.7, 1.3)
const BURST := 4
const GUN := &"pistolet"
## Bande au corps à corps (GangCrew.melee, Cabines 1/6) : une batte, un coup
## à moins de MELEE_REACH m, toutes les MELEE_INTERVAL s.
const BAT := &"batte"
const MELEE_REACH := 1.7
const MELEE_INTERVAL := Vector2(1.1, 1.8)

var crew: GangCrew
var visual: CharacterVisual
var body: AnimatableBody3D
var gun: MeshInstance3D
var state := State.IDLE
var alive := true
var health := HEALTH
## Le chef (le Grand Kévin) : plus solide, tire plus vite.
var boss := false
## Il la voit en ce moment (mis à jour par GangCrew).
var sees := false
## Son coin de rue (il y retourne quand rien ne se passe).
var post := Vector3.ZERO
var timer := 0.0
var shot_cd := 0.0
var shots := 0

var _heading := 0.0
var _speed := 0.0
var _velocity := Vector3.ZERO
var _spin := Vector3.ZERO
var _bounces := 0
var _run_dir := Vector3.ZERO
var _steer_cd := 0.0
## Petit va-et-vient sur place (il fait les cent pas).
var _pace := 0.0
## Il fait les cent pas dans ce rayon autour de son poste (m).
var pace_radius := 1.2


func _init() -> void:
	visual = CharacterVisual.new()
	visual.name = "Requin"
	add_child(visual)
	body = AnimatableBody3D.new()
	body.collision_layer = Pedestrian.LAYER
	body.collision_mask = 0
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.875
	body.add_child(shape)
	add_child(body)
	gun = MeshInstance3D.new()
	gun.name = "Pistolet"
	gun.mesh = WeaponModel.mesh(GUN)
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(gun)


func setup(new_crew: GangCrew, look: CharacterLook, at: Vector3, heading: float, is_boss := false) -> void:
	crew = new_crew
	boss = is_boss
	health = HEALTH * (3.2 if boss else 1.0)
	visual.setup(look)
	visual.visibility_range_end = 160.0
	visual.blend_speed = 6.0
	_heading = heading
	post = at
	_pace = randf() * TAU
	shot_cd = randf_range(0.4, 1.2)
	gun.mesh = WeaponModel.mesh(BAT if crew.melee else GUN)
	add_to_group(Combat.TARGET_GROUP)
	_place(at)


# --- Cible (voir Combat) ----------------------------------------------------------

func is_target_valid() -> bool:
	return alive and state != State.FLYING and state != State.DOWN and state != State.DEAD


func can_take_hit() -> bool:
	return alive and state != State.FLYING and state != State.DEAD


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (1.25 * visual.scale.y)


func hit_capsule() -> Array:
	return [global_position + Vector3.UP * 0.25, global_position + Vector3.UP * 1.6, 0.32]


func is_threat() -> bool:
	return alive


func take_hit(amount: float, from: Vector3, direction: Vector3, weapon: WeaponData) -> bool:
	if not can_take_hit() or amount <= 0.0:
		return false
	health -= amount
	var push := direction
	push.y = 0.0
	push = push.normalized() * (weapon.knockback if weapon else 2.0)
	if health <= 0.0:
		alive = false
		_fall(push * randf_range(0.8, 1.2) + Vector3.UP * 1.6, 3.0)
		if crew:
			crew.on_member_hit(self, true)
		return true
	if state != State.DOWN and weapon and weapon.melee and randf() < weapon.knockdown * (0.3 if boss else 0.6):
		_fall(push + Vector3.UP * 2.0, 4.0)
	if crew:
		crew.on_member_hit(self, false)
	return false


## Percuté par un véhicule roulant à `vehicle_velocity`.
func hit_by_vehicle(vehicle_velocity: Vector3, from: Vector3) -> void:
	if not can_take_hit():
		return
	var speed := vehicle_velocity.length()
	var push := vehicle_velocity * randf_range(0.7, 0.9)
	var lateral := global_position - from
	lateral.y = 0.0
	push += lateral.normalized() * speed * 0.15
	push.y = 1.8 + speed * 0.18
	_fall(push, randf_range(5.0, 11.0))
	health -= speed * (2.5 if boss else 6.0)
	if speed > (14.0 if boss else 9.0) or health <= 0.0:
		alive = false
	if crew:
		crew.on_member_hit(self, not alive)


func is_hittable() -> bool:
	return state != State.FLYING and state != State.DEAD


# --- Ordres (GangCrew) --------------------------------------------------------------

func attack() -> void:
	if alive and state == State.IDLE:
		state = State.ATTACK


## Retour au calme (vigiles) : il rengaine et regagne son poste en marchant.
func calm() -> void:
	if alive and state == State.ATTACK:
		state = State.IDLE
		shots = 0


# --- Pas de simulation ---------------------------------------------------------------

func step(delta: float, heroine: Vector3, may_shoot: bool) -> void:
	var before := global_position
	shot_cd -= delta
	match state:
		State.IDLE:
			_step_idle(delta, heroine)
		State.ATTACK:
			_step_attack(delta, heroine, may_shoot)
		State.FLYING:
			_step_flying(delta)
		State.DOWN:
			timer -= delta
			if timer <= 0.0:
				visual.set_pose(CharacterVisual.Pose.NONE)
				visual.blend_speed = 3.0
				body.collision_layer = Pedestrian.LAYER
				state = State.ATTACK
		State.DEAD:
			pass
	var moved := global_position - before
	moved.y = 0.0
	_speed = lerpf(_speed, moved.length() / maxf(delta, 0.0001), 1.0 - exp(-10.0 * delta))
	if state in [State.FLYING, State.DOWN, State.DEAD]:
		_speed = 0.0
	visual.animate(delta, _speed)
	_hold_gun()


## Il fait les cent pas autour de son coin de rue et la toise si elle passe.
func _step_idle(delta: float, heroine: Vector3) -> void:
	visual.set_pose(CharacterVisual.Pose.NONE)
	if _flat_distance(heroine) < 14.0:
		if _flat_distance(post) > 0.3:
			_move_to(post, WALK_SPEED, delta, false)
		else:
			_turn_to(heroine, delta)
		return
	_pace += delta * 0.35
	var spot := post + Vector3(cos(_pace), 0.0, sin(_pace * 0.7)) * pace_radius
	_move_to(spot, WALK_SPEED * 0.6, delta, false, 0.3)


func _step_attack(delta: float, heroine: Vector3, may_shoot: bool) -> void:
	var d := _flat_distance(heroine)
	if crew.melee:
		_step_melee(delta, heroine, d)
		return
	if sees and d < SHOOT_RANGE:
		_face(heroine)
		visual.set_pose(CharacterVisual.Pose.AIM_ONE)
		if may_shoot and shot_cd <= 0.0 and crew.may_fire(self):
			shots += 1
			crew.fire(self, heroine)
			# Pistolet-mitrailleur (crew.rapid) : rafales deux fois plus longues et serrées.
			var rapid := crew.rapid
			if shots >= BURST * (2 if rapid else 1):
				shots = 0
				shot_cd = randf_range(1.0, 1.8) * (0.6 if boss else 1.0)
			else:
				shot_cd = randf_range(SHOOT_INTERVAL.x, SHOOT_INTERVAL.y) * (0.6 if boss else 1.0) * (0.35 if rapid else 1.0)
		# Trop loin pour être précis : il avance quand même un peu.
		if d > KEEP_DISTANCE * 2.0 and shot_cd > 0.4:
			_move_to(heroine, RUN_SPEED * 0.5, delta, true, KEEP_DISTANCE)
		return
	visual.set_pose(CharacterVisual.Pose.NONE)
	if d > KEEP_DISTANCE:
		_move_to(heroine, RUN_SPEED, delta, true, KEEP_DISTANCE)
	else:
		_turn_to(heroine, delta)


## À la batte : il fonce sur elle et frappe quand il est assez près.
func _step_melee(delta: float, heroine: Vector3, d: float) -> void:
	if d > MELEE_REACH:
		if shot_cd < MELEE_INTERVAL.x - 0.5:
			visual.set_pose(CharacterVisual.Pose.NONE)
		_move_to(heroine, RUN_SPEED * 0.9, delta, true, MELEE_REACH * 0.8)
		return
	_face(heroine)
	if shot_cd <= 0.0 and crew.may_fire(self):
		shot_cd = randf_range(MELEE_INTERVAL.x, MELEE_INTERVAL.y)
		visual.set_pose(CharacterVisual.Pose.SWING, true)
		crew.strike(self)


func _step_flying(delta: float) -> void:
	_velocity.y -= Pedestrian.GRAVITY * delta
	var from := global_position
	var to := from + _velocity * delta
	var wall := crew.wall(from + Vector3.UP * 0.5, to + Vector3.UP * 0.5) if crew else {}
	if not wall.is_empty():
		_velocity = _velocity.bounce(wall["normal"]) * 0.3
		to = from
	var ground := crew.surface_height(to) if crew else to.y
	visual.rotation += _spin * delta
	if to.y <= ground and _velocity.y < 0.0:
		to.y = ground
		_bounces += 1
		_velocity.y = -_velocity.y * 0.25
		_velocity.x *= 0.45
		_velocity.z *= 0.45
		_spin *= 0.5
		if _bounces == 1 and crew:
			crew.blood(to, 0.5 if alive else 1.0)
		if _velocity.length() < 1.5 or _bounces >= 3:
			_land(to)
			return
	global_position = to


func _land(at: Vector3) -> void:
	global_position = at
	_velocity = Vector3.ZERO
	_heading = randf() * TAU
	visual.rotation = Vector3.ZERO
	rotation = Vector3(0.0, _heading, 0.0)
	visual.set_pose(CharacterVisual.Pose.LIE, false, true)
	visual.blend_speed = 6.0
	if alive:
		state = State.DOWN
		timer = randf_range(2.0, 3.5)
	else:
		state = State.DEAD
		remove_from_group(Combat.TARGET_GROUP)
		if crew:
			crew.blood(at, 1.5)
		EventBus.stimulus_emitted.emit(&"mort", at, 25.0, self)


func _fall(push: Vector3, spin: float) -> void:
	_velocity = push
	_spin = Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)).normalized() * spin
	_bounces = 0
	state = State.FLYING
	visual.set_pose(CharacterVisual.Pose.FLAIL, false, true)
	visual.blend_speed = 12.0
	body.collision_layer = 0


# --- Outils -----------------------------------------------------------------------

## Avance vers `p` ; vrai à l'arrivée (à `stop` m près). En courant, il
## contourne les murs et les voitures.
func _move_to(p: Vector3, speed: float, delta: float, avoid: bool, stop := 0.15) -> bool:
	var pos := global_position
	var to := p - pos
	to.y = 0.0
	var d := to.length()
	if d <= stop:
		return true
	var step_len := minf(speed * delta, d - stop * 0.5)
	var direction := to / d
	if avoid and d > 1.6 and crew:
		_steer_cd -= delta
		if _steer_cd <= 0.0 or _run_dir == Vector3.ZERO:
			_steer_cd = 0.25
			_run_dir = _free_direction(pos, direction, minf(d, 3.0))
		direction = _run_dir
	var next := pos + direction * step_len
	_heading = lerp_angle(_heading, atan2(-direction.x, -direction.z), 1.0 - exp(-12.0 * delta))
	# Pas dans l'eau profonde (J7) : il attend au bord.
	if Sea.active() and crew and next.y > Interiors.SURFACE_FROM and crew.surface_height(next) < Sea.height_at(next.x, next.z) - Cop.WADE_DEPTH:
		rotation = Vector3(0.0, _heading, 0.0)
		return false
	_place(next)
	return d - step_len <= stop


func _free_direction(pos: Vector3, want: Vector3, reach: float) -> Vector3:
	var eye := pos + Vector3.UP * 0.7
	for angle: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.4, -2.4]:
		var d := want.rotated(Vector3.UP, angle)
		if not crew.blocked(eye, eye + d * (reach + 0.4)):
			return d
	return want


func _face(p: Vector3) -> void:
	var to := p - global_position
	to.y = 0.0
	if to.length_squared() > 0.01:
		_heading = atan2(-to.x, -to.z) - Combat.aim_offset(CharacterVisual.Pose.AIM_ONE)
		rotation.y = _heading


func _turn_to(p: Vector3, delta: float) -> void:
	var to := p - global_position
	to.y = 0.0
	if to.length_squared() > 0.01:
		_heading = lerp_angle(_heading, atan2(-to.x, -to.z), 1.0 - exp(-5.0 * delta))
		rotation.y = _heading


func _flat_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _hold_gun() -> void:
	var shown := alive and state == State.ATTACK and CharacterPoses.supports(visual.pose)
	gun.visible = shown
	if shown:
		gun.transform = CharacterPoses.right_hand(visual.pose, visual.pose_weight(), visual.phase, visual.gait)


## Bout du canon (pour l'éclair et la traînée).
func muzzle() -> Vector3:
	if gun.visible:
		return gun.global_transform * WeaponModel.muzzle(GUN)
	return global_position + Vector3.UP * 1.3 + global_basis * Vector3.FORWARD * 0.5


func _place(p: Vector3) -> void:
	p.y = crew.surface_height(p) if crew else p.y
	global_position = p
	rotation = Vector3(0.0, _heading, 0.0)
