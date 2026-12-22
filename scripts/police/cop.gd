class_name Cop
extends Node3D
## Un policier à pied : en patrouille sur le trottoir, descendu de sa voiture
## pour courir après l'héroïne, ou posté derrière un barrage.
##
## - Il la poursuit en courant (un peu plus vite qu'elle quand elle trottine :
##   il faut sprinter pour le semer) et lui passe les menottes s'il reste
##   collé à elle (voir PoliceUnits).
## - À partir de deux étoiles, il s'arrête pour tirer quand elle est à portée
##   et en vue (au revolver, pas très précis).
## - C'est une cible (groupe Combat.TARGET_GROUP) qui se défend : is_threat()
##   est vrai. Le frapper, c'est un délit vu par la police elle-même.
## - Une voiture peut le renverser, comme un passant.
##
## Aucune physique pour lui (comme les passants) : PoliceUnits l'appelle à
## chaque image de physique.

enum State { PATROL, CROSS, CHASE, SHOOT, GUARD, RETURN, FLYING, DOWN, DEAD }

const WALK_SPEED := 1.35
## Un peu moins vite que sa course (5,5 m/s) : en courant droit, elle le tient à
## distance ; en sprint (8,5 m/s), elle le sème. Adouci après la 1.9 (6,2 avant).
const RUN_SPEED := 5.3
const HEALTH := 90.0
## Il tire jusqu'à cette distance, s'il la voit.
const SHOOT_RANGE := 34.0
## De plus près, il court la menotter plutôt que de tirer.
const CLOSE_RANGE := 4.5
const SHOOT_INTERVAL := Vector2(0.75, 1.35)
## Il tire quelques balles, puis se rapproche un peu (pas de tir sans fin).
const BURST := 4
const GUN := &"pistolet"
## Il n'entre pas dans l'eau plus profonde que ça (m) : il attend au bord.
const WADE_DEPTH := 0.8

var units: PoliceUnits
var visual: CharacterVisual
var body: AnimatableBody3D
var gun: MeshInstance3D
var state := State.CHASE
var alive := true
var health := HEALTH
## Sa voiture (il y retourne quand l'héroïne repart en voiture), ou null.
var car: PoliceCar
## Il la voit en ce moment (mis à jour par PoliceUnits).
var sees := false
## Où il va (poursuite, retour à la voiture, barrage).
var goal := Vector3.ZERO
## Sur le trottoir (patrouille) : tronçon, côté, abscisse, sens.
var road := -1
var side := 1.0
var s := 0.0
var dir := 1.0
var timer := 0.0
## Prochain tir possible (s), balles tirées dans la rafale en cours.
var shot_cd := 0.0
var shots := 0

var _heading := 0.0
var _speed := 0.0
var _velocity := Vector3.ZERO
var _spin := Vector3.ZERO
var _bounces := 0
var _next := {}
## Direction de course choisie (on contourne les murs), recalculée souvent.
var _run_dir := Vector3.ZERO
var _steer_cd := 0.0


func _init() -> void:
	visual = CharacterVisual.new()
	visual.name = "Policier"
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
	gun.name = "Revolver"
	gun.mesh = WeaponModel.mesh(GUN)
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(gun)


func setup(new_units: PoliceUnits, look: CharacterLook, at: Vector3, heading: float) -> void:
	units = new_units
	visual.setup(look)
	visual.visibility_range_end = 160.0
	visual.blend_speed = 6.0
	_heading = heading
	shot_cd = randf_range(0.6, 1.4)
	add_to_group(Combat.TARGET_GROUP)
	_place(at)


# --- Cible (voir Combat) ----------------------------------------------------------

func is_target_valid() -> bool:
	return alive and visible and state != State.FLYING and state != State.DOWN and state != State.DEAD


func can_take_hit() -> bool:
	return alive and visible and state != State.FLYING and state != State.DEAD


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (1.25 * visual.scale.y)


func hit_capsule() -> Array:
	return [global_position + Vector3.UP * 0.25, global_position + Vector3.UP * 1.6, 0.32]


## Un policier se défend : il passe avant les passants dans la visée.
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
		units.on_cop_hit(self, from, true)
		return true
	if state != State.DOWN and weapon and weapon.melee and randf() < weapon.knockdown * 0.6:
		_fall(push + Vector3.UP * 2.0, 4.0)
	visual.flinch()
	units.on_cop_hit(self, from, false)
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
	health -= speed * 6.0
	if speed > 9.0 or health <= 0.0:
		alive = false


func is_hittable() -> bool:
	return state != State.FLYING and state != State.DEAD


# --- Ordres (PoliceUnits) ----------------------------------------------------------

func patrol(road_index: int, road_side: float, at_s: float, direction: float) -> void:
	road = road_index
	side = road_side
	s = at_s
	dir = direction
	state = State.PATROL


func chase() -> void:
	if alive and state not in [State.FLYING, State.DOWN, State.DEAD]:
		state = State.CHASE


func guard(at: Vector3) -> void:
	goal = at
	state = State.GUARD


func return_to_car() -> void:
	if alive and car and state in [State.CHASE, State.SHOOT]:
		state = State.RETURN


func is_busy() -> bool:
	return state in [State.FLYING, State.DOWN, State.DEAD]


# --- Pas de simulation ---------------------------------------------------------------

func step(delta: float, heroine: Vector3, may_shoot: bool) -> void:
	var before := global_position
	shot_cd -= delta
	match state:
		State.PATROL:
			_step_patrol(delta)
		State.CROSS:
			if _move_to(goal, WALK_SPEED, delta, false):
				road = _next["road"]
				side = _next["side"]
				s = _next["s"]
				dir = _next["dir"]
				state = State.PATROL
		State.CHASE:
			_step_chase(delta, heroine, may_shoot)
		State.SHOOT:
			_step_shoot(delta, heroine, may_shoot)
		State.GUARD:
			_step_guard(delta, heroine, may_shoot)
		State.RETURN:
			if car == null or car.mode == TrafficCar.Mode.GONE:
				car = null
				state = State.CHASE
			else:
				goal = car.door_position()
				if _move_to(goal, RUN_SPEED, delta, true):
					units.board(self)
					return
		State.FLYING:
			_step_flying(delta)
		State.DOWN:
			timer -= delta
			if timer <= 0.0:
				visual.set_pose(CharacterVisual.Pose.NONE)
				visual.blend_speed = 3.0
				body.collision_layer = Pedestrian.LAYER
				state = State.CHASE
		State.DEAD:
			pass
	var moved := global_position - before
	moved.y = 0.0
	_speed = lerpf(_speed, moved.length() / maxf(delta, 0.0001), 1.0 - exp(-10.0 * delta))
	if state in [State.FLYING, State.DOWN, State.DEAD]:
		_speed = 0.0
	visual.animate(delta, _speed)
	_hold_gun()


func _step_patrol(delta: float) -> void:
	s += dir * WALK_SPEED * delta
	var limits := units.pedestrians.sidewalk_range(road)
	if s >= limits.y or s <= limits.x:
		s = clampf(s, limits.x, limits.y)
		_next = units.pedestrians.next_sidewalk(road, dir > 0.0, global_position)
		if _next.is_empty():
			dir = -dir
		else:
			goal = units.pedestrians.sidewalk_position(_next["road"], _next["side"], _next["s"], 0.0)
			state = State.CROSS
			return
	var p := units.pedestrians.sidewalk_position(road, side, s, 0.25 * dir * side)
	var moved := p - global_position
	moved.y = 0.0
	if moved.length_squared() > 1e-6:
		_heading = lerp_angle(_heading, atan2(-moved.x, -moved.z), 0.25)
	_place(p)


func _step_chase(delta: float, heroine: Vector3, may_shoot: bool) -> void:
	visual.set_pose(CharacterVisual.Pose.NONE)
	var d := _flat_distance(heroine)
	if may_shoot and sees and d < SHOOT_RANGE and d > CLOSE_RANGE and shot_cd <= 0.0:
		state = State.SHOOT
		shots = 0
		return
	# Tout près : il marche (il va la saisir), sinon il court. En voiture, il
	# va jusqu'à la carrosserie (sa portière).
	var in_car := units.heroine_in_vehicle()
	_move_to(units.chase_point(global_position), RUN_SPEED if d > 2.0 else 3.0, delta, true, 0.15 if in_car else 0.9)


func _step_shoot(delta: float, heroine: Vector3, may_shoot: bool) -> void:
	var d := _flat_distance(heroine)
	_face(heroine)
	visual.set_pose(CharacterVisual.Pose.AIM_ONE)
	if not may_shoot or not sees or d > SHOOT_RANGE * 1.1 or d < CLOSE_RANGE * 0.8 or shots >= BURST:
		state = State.CHASE
		shot_cd = randf_range(1.2, 2.2) if shots >= BURST else 0.3
		return
	if shot_cd <= 0.0:
		shot_cd = randf_range(SHOOT_INTERVAL.x, SHOOT_INTERVAL.y)
		shots += 1
		units.cop_fire(self, heroine)


func _step_guard(delta: float, heroine: Vector3, may_shoot: bool) -> void:
	_move_to(goal, RUN_SPEED * 0.6, delta, true, 0.3)
	var d := _flat_distance(heroine)
	if sees and d < SHOOT_RANGE * 1.3:
		_face(heroine)
		visual.set_pose(CharacterVisual.Pose.AIM_ONE)
		if may_shoot and shot_cd <= 0.0:
			shot_cd = randf_range(SHOOT_INTERVAL.x, SHOOT_INTERVAL.y)
			units.cop_fire(self, heroine)
	else:
		visual.set_pose(CharacterVisual.Pose.NONE)
	# Elle passe à pied tout près, ou reste coincée en voiture : on y va.
	if d < 12.0 and (not units.heroine_in_vehicle() or units.heroine_pinned()):
		state = State.CHASE


func _step_flying(delta: float) -> void:
	_velocity.y -= Pedestrian.GRAVITY * delta
	var from := global_position
	var to := from + _velocity * delta
	var wall := units.pedestrians.ray(from + Vector3.UP * 0.5, to + Vector3.UP * 0.5)
	if not wall.is_empty():
		_velocity = _velocity.bounce(wall["normal"]) * 0.3
		to = from
	var ground := units.surface_height(to)
	visual.rotation += _spin * delta
	if to.y <= ground and _velocity.y < 0.0:
		to.y = ground
		_bounces += 1
		_velocity.y = -_velocity.y * 0.25
		_velocity.x *= 0.45
		_velocity.z *= 0.45
		_spin *= 0.5
		if _bounces == 1:
			units.pedestrians.spawn_blood(to, 0.5 if alive else 1.0)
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
		timer = randf_range(2.5, 4.5)
	else:
		state = State.DEAD
		remove_from_group(Combat.TARGET_GROUP)
		units.pedestrians.spawn_blood(at, 1.5)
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

## Avance vers `p` ; renvoie vrai à l'arrivée (à `stop` m près). En courant,
## il contourne les murs (rayons de temps en temps).
func _move_to(p: Vector3, speed: float, delta: float, avoid: bool, stop := 0.15) -> bool:
	var pos := global_position
	var to := p - pos
	to.y = 0.0
	var d := to.length()
	if d <= stop:
		return true
	var step_len := minf(speed * delta, d - stop * 0.5)
	var direction := to / d
	# Tout près du but (portière, héroïne) : droit dessus.
	if avoid and d > 1.6:
		_steer_cd -= delta
		if _steer_cd <= 0.0 or _run_dir == Vector3.ZERO:
			_steer_cd = 0.25
			_run_dir = _free_direction(pos, direction, minf(d, 3.0))
		direction = _run_dir
	var next := pos + direction * step_len
	_heading = lerp_angle(_heading, atan2(-direction.x, -direction.z), 1.0 - exp(-12.0 * delta))
	# Pas dans l'eau profonde (J7) : il attend au bord (elle nage, lui non).
	if Sea.active() and units and next.y > Interiors.SURFACE_FROM and units.surface_height(next) < Sea.height_at(next.x, next.z) - WADE_DEPTH:
		rotation = Vector3(0.0, _heading, 0.0)
		return false
	_place(next)
	return d - step_len <= stop


## Direction libre la plus proche de `want` (on essaie de côté si un mur ou
## une voiture gêne). Les rayons partent à hauteur de capot.
func _free_direction(pos: Vector3, want: Vector3, reach: float) -> Vector3:
	var eye := pos + Vector3.UP * 0.7
	for angle: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.4, -2.4]:
		var d := want.rotated(Vector3.UP, angle)
		if not units.blocked(eye, eye + d * (reach + 0.4)):
			return d
	return want


func _face(p: Vector3) -> void:
	var to := p - global_position
	to.y = 0.0
	if to.length_squared() > 0.01:
		# Le bras tendu décale le canon : on tourne le corps d'autant.
		_heading = atan2(-to.x, -to.z) - Combat.aim_offset(CharacterVisual.Pose.AIM_ONE)
		rotation.y = _heading


func _flat_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _hold_gun() -> void:
	var shown := alive and visual.hand_known() and state not in [State.FLYING, State.DOWN, State.DEAD]
	gun.visible = shown
	visual.armed = shown
	if shown:
		gun.transform = visual.hand()


## Bout du canon (pour l'éclair et la traînée).
func muzzle() -> Vector3:
	if gun.visible:
		return gun.global_transform * WeaponModel.muzzle(GUN)
	return global_position + Vector3.UP * 1.3 + global_basis * Vector3.FORWARD * 0.5


func _place(p: Vector3) -> void:
	p.y = units.surface_height(p) if units else p.y
	global_position = p
	rotation = Vector3(0.0, _heading, 0.0)
