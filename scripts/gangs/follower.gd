class_name Follower
extends Gangster
## Un de ses gars (Les Affaires 4/6), recruté dans un de ses secteurs : il la
## suit à pied (un pas derrière, de son côté), rattrape au sprint, revient par
## le premier taxi s'il est semé (téléporté hors de vue au-delà de
## `LOST_RANGE`). Il monte dans sa voiture s'il y a une place (`seats`), en
## descend avec elle, et tire sur ce qui l'attaque (bandes hostiles, policiers
## quand elle est recherchée), à pied comme par la fenêtre. Jamais sur un
## passant. « Reste ici » : il garde son coin (`waiting`).
##
## Simulé par `Squad` (sa bande à elle), comme les Requins par `GangCrew`.

const FOLLOW_HEALTH := 140.0
## Derrière elle (m), et de côté selon sa place dans l'équipe.
const BEHIND := 2.2
const SIDE := 1.2
const RUN_FROM := 5.0
const LOST_RANGE := 80.0
## Il monte si la voiture est à moins de tant (m) et presque arrêtée.
const BOARD_RANGE := 30.0
const BOARD_SPEED := 3.0
const DOOR_REACH := 1.8
const FIRE_RANGE := 28.0
const SPOT_EVERY := 0.3

## Son prénom (« Pobre Ramón... »).
var mate_name := ""
## Sa place dans l'équipe (0 : à sa gauche, 1 : à sa droite).
var slot := 0
## « Reste ici » : il garde `post`.
var waiting := false
## L'ennemi qu'il vise (choisi par Squad), ou null.
var target: Node3D
## La voiture où il est assis, et sa place (−1 : à pied).
var car: Vehicle
var seat := -1
## Son talent (Specialists : chauffeuse, pirate, tireur) ; vide : un gars du coin.
var role: StringName
var _car_id := 0
var _spot_cd := 0.0
var _spot_choice := 0


func setup_mate(new_squad: Squad, look: CharacterLook, at: Vector3, heading: float, new_name: String, new_slot: int) -> void:
	setup(new_squad, look, at, heading)
	health = FOLLOW_HEALTH
	mate_name = new_name
	slot = new_slot
	name = "Equipier_%s" % new_name
	visual.name = new_name


## Fusil à lunette (El Mudo) : plus loin, plus lent, plus fort ; à l'affût
## (« Reste ici »), encore plus loin.
const SNIPER_RANGE := 48.0
const SNIPER_WAITING := 75.0
const SNIPER_EVERY := Vector2(2.2, 3.0)


func set_role(new_role: StringName) -> void:
	role = new_role
	mate_name = Specialists.title(role)
	name = "Recrue_%s" % role
	if role == Specialists.TIREUR:
		gun.mesh = WeaponModel.mesh(Marksman.RIFLE)


func fire_range() -> float:
	if role != Specialists.TIREUR:
		return FIRE_RANGE
	return SNIPER_WAITING if waiting else SNIPER_RANGE


func squad() -> Squad:
	return crew as Squad


func seated() -> bool:
	return seat >= 0


## Au volant pour elle (Concha).
func driving() -> bool:
	return car != null and squad().is_chauffeur(self)


# --- Cible -------------------------------------------------------------------------

func is_target_valid() -> bool:
	return super() and not seated()


func can_take_hit() -> bool:
	return super() and not seated()


func is_hittable() -> bool:
	return super() and not seated()


## Un équipier n'est pas une menace pour elle (le combat ne le vise pas d'office).
func is_threat() -> bool:
	return false


func attack() -> void:
	pass


# --- Simulation ----------------------------------------------------------------------

func step(delta: float, heroine: Vector3, may_shoot: bool) -> void:
	if state in [State.FLYING, State.DOWN, State.DEAD]:
		super.step(delta, heroine, may_shoot)
		if state == State.ATTACK:
			state = State.IDLE
		return
	if seated():
		_step_seated(delta)
		return
	var before := global_position
	shot_cd -= delta
	_step_follow(delta, may_shoot)
	var moved := global_position - before
	moved.y = 0.0
	_speed = lerpf(_speed, moved.length() / maxf(delta, 0.0001), 1.0 - exp(-10.0 * delta))
	visual.animate(delta, _speed)
	_hold_gun()


func _step_follow(delta: float, may_shoot: bool) -> void:
	var s := squad()
	var her := s.heroine_position()
	var her_car := s.heroine_vehicle()
	# Elle est en voiture : il monte s'il y a une place, sinon il attend.
	if her_car and not waiting:
		var place := s.free_seat(her_car, self)
		if place >= 0 and her_car.global_position.distance_to(global_position) < BOARD_RANGE \
				and her_car.linear_velocity.length() < BOARD_SPEED:
			var door := Squad.door_position(her_car, place)
			var reach := her_car.data.body_size.z * 0.5 + 0.8
			if _flat_distance(door) < DOOR_REACH or _flat_distance(her_car.global_position) < reach:
				board(her_car, place)
				return
			# Tout près : droit sur la portière (l'évitement buterait sur la voiture).
			_shoot_or_move(door, RUN_SPEED, delta, may_shoot, 0.4, Vector3.INF, _flat_distance(door) > 5.0)
			return
		_shoot_or_move(global_position, 0.0, delta, may_shoot, 0.4)
		return
	if waiting:
		_shoot_or_move(post, WALK_SPEED * 1.5, delta, may_shoot, 0.4)
		return
	var spot := _follow_spot(her, s.heroine_facing(), delta)
	var d := _flat_distance(spot)
	if d > LOST_RANGE and s.out_of_view(spot):
		_place(spot)
		return
	_shoot_or_move(spot, RUN_SPEED if d > RUN_FROM else WALK_SPEED * 1.6, delta, may_shoot, 0.6, her)


## Sa place à côté d'elle : derrière de son côté, ou à côté, ou devant de
## côté (le premier point sans mur entre elle et lui : dos au mur, elle ne
## l'envoie pas dans le bâtiment). Revue toutes les `SPOT_EVERY` s.
func _follow_spot(her: Vector3, facing: Vector3, delta: float) -> Vector3:
	var side := Vector3(-facing.z, 0.0, facing.x) * (1.0 if slot == 1 else -1.0)
	_spot_cd -= delta
	if _spot_cd <= 0.0:
		_spot_cd = SPOT_EVERY
		_spot_choice = 0
		var eye := her + Vector3.UP * 0.7
		var options := _spot_options(facing, side)
		for i in options.size():
			if not crew.blocked(eye, eye + options[i] * 1.25):
				_spot_choice = i
				break
	return her + _spot_options(facing, side)[_spot_choice]


func _spot_options(facing: Vector3, side: Vector3) -> Array[Vector3]:
	return [-facing * BEHIND + side * SIDE, side * SIDE * 1.4, facing * 1.6 + side * SIDE]


## Il tire s'il a une cible, sinon il va à `spot` (et regarde `look_at`).
func _shoot_or_move(spot: Vector3, speed: float, delta: float, may_shoot: bool, stop: float,
		look_at := Vector3.INF, avoid := true) -> void:
	if is_instance_valid(target) and _flat_distance(target.global_position) < fire_range():
		state = State.ATTACK
		_face(target.global_position)
		visual.set_pose(CharacterVisual.Pose.AIM_TWO if role == Specialists.TIREUR else CharacterVisual.Pose.AIM_ONE)
		_fire(may_shoot)
		# Trop loin d'elle : il la suit quand même, en visant.
		if _flat_distance(spot) > RUN_FROM * 2.0 and speed > 0.0:
			_move_to(spot, speed * 0.6, delta, true, stop)
			_face(target.global_position)
		return
	state = State.IDLE
	visual.set_pose(CharacterVisual.Pose.NONE)
	if speed <= 0.0 or _move_to(spot, speed, delta, avoid, stop):
		if look_at != Vector3.INF:
			_turn_to(look_at, delta)


func _fire(may_shoot: bool) -> void:
	if not may_shoot or shot_cd > 0.0 or not is_instance_valid(target):
		return
	shots += 1
	visual.recoil()
	squad().shoot(self, target)
	if role == Specialists.TIREUR:
		shots = 0
		shot_cd = randf_range(SNIPER_EVERY.x, SNIPER_EVERY.y)
		return
	if shots >= BURST:
		shots = 0
		shot_cd = randf_range(0.9, 1.5)
	else:
		shot_cd = randf_range(SHOOT_INTERVAL.x, SHOOT_INTERVAL.y)


# --- En voiture ------------------------------------------------------------------------

func board(v: Vehicle, place: int) -> void:
	car = v
	_car_id = v.get_instance_id()
	seat = place
	state = State.IDLE
	body.collision_layer = 0
	visual.reparent(v.seat_parent(), false)
	visual.position = Squad.seat_position(v.data, place, visual.look.height)
	visual.rotation = Vector3.ZERO
	visual.set_pose(CharacterVisual.Pose.DRIVE, true)
	gun.visible = false


## Il descend (elle est descendue, ou la voiture n'est plus là).
func get_out() -> void:
	var v := instance_from_id(_car_id) as Vehicle if _car_id != 0 else null
	var at := global_position
	if v and is_instance_valid(v):
		at = Squad.door_position(v, seat)
	visual.reparent(self, false)
	visual.position = Vector3.ZERO
	visual.rotation = Vector3.ZERO
	visual.set_pose(CharacterVisual.Pose.NONE, true)
	car = null
	_car_id = 0
	seat = -1
	body.collision_layer = Pedestrian.LAYER
	_heading = randf() * TAU
	_place(at)


func _step_seated(delta: float) -> void:
	var v := instance_from_id(_car_id) as Vehicle if _car_id != 0 else null
	if v == null or not is_instance_valid(v) or squad().heroine_vehicle() != v:
		get_out()
		return
	global_position = v.global_position
	shot_cd -= delta
	visual.animate(delta, 0.0)
	# Par la fenêtre : il tire sur ce qui les attaque.
	if is_instance_valid(target) and target.global_position.distance_to(global_position) < fire_range() and not driving():
		_fire(true)


func muzzle() -> Vector3:
	if seated():
		return visual.global_position + Vector3.UP * 1.0
	return super()
