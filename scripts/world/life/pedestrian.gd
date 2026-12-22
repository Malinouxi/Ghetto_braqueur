class_name Pedestrian
extends Node3D
## Un passant : il marche sur les trottoirs, traverse aux carrefours, s'assoit
## sur un banc, bronze, fuit, esquive les voitures... ou se fait renverser.
## C'est aussi une cible (groupe Combat.TARGET_GROUP) : il encaisse des coups
## et des balles, lève les mains quand on le braque et finit par lâcher son
## portefeuille (racket).
## Témoin d'un délit, il peut courir jusqu'à une cabine pour appeler la police
## (voir Police) : on l'en empêche en le rattrapant.
##
## Aucune physique pour lui : sa position est calculée (le long du trottoir, en
## ligne droite vers un but, ou en vol plané quand une voiture l'a percuté).
## Un corps « animable » invisible empêche seulement l'héroïne de lui passer à
## travers. C'est le gestionnaire (Pedestrians) qui appelle `step()` : pas de
## traitement par passant dans l'arbre de scène.

enum State { WALK, CROSS, GO_TO, USE, LEAVE, IDLE, WANDER, SWIM, FLEE, COWER, DODGE, FLYING, DOWN, DEAD, EXIT, SURRENDER, CALL_RUN, CALL, BACK_OFF, WATCH }

const GRAVITY := 9.8
const RUN_SPEED := 4.6
## Coque du témoin dans sa cabine (voir aim_hull) : la cabine fait 0,5 m de rayon.
const BOOTH_HULL := 1.0
const DODGE_SPEED := 4.2
## Il recule devant le souffle d'un hélicoptère à cette allure (m/s).
const BACK_OFF_SPEED := 3.4
## Occupations qu'un appareil peut interrompre.
const CALM: Array[State] = [State.WALK, State.CROSS, State.GO_TO, State.USE, State.LEAVE, State.IDLE, State.WANDER,
		State.BACK_OFF, State.WATCH]
## Ce que font les curieux en regardant.
const WATCH_POSES: Array[CharacterVisual.Pose] = [CharacterVisual.Pose.NONE, CharacterVisual.Pose.NONE,
		CharacterVisual.Pose.IDLE_HIPS, CharacterVisual.Pose.TALK, CharacterVisual.Pose.WAVE]
const LAYER := 1 << 3
## Le décalage hors trottoir (esquive, bousculade) revient à zéro à ce rythme.
const OFFSET_RETURN := 0.8
## Braqué ce temps-là (s), il tend son portefeuille.
const RACKET_TIME := 1.5
## Il garde les mains en l'air ce temps-là (s) après qu'on a baissé l'arme.
const SURRENDER_HOLD := 0.8
## Chance de s'enfuir au lieu de lever les mains quand on le braque.
const BRAVE_CHANCE := 0.2

var manager: Pedestrians
var visual: CharacterVisual
var body: AnimatableBody3D

var state := State.WALK
var alive := true
var zone_index := 0
## Sur le trottoir : tronçon (index dans map.roads), côté (+1 / -1),
## abscisse le long de la route, sens de marche (+1 / -1).
var road := -1
var side := 1.0
var s := 0.0
var dir := 1.0
## Décalage latéral personnel (on ne marche pas tous sur la même ligne).
var lane := 0.0
var walk_speed := 1.3
## Point de scénario occupé (index dans map.scenario_points), ou -1.
var point := -1
## Un de ses gars (Les Affaires 4/6 : en rose dans ses secteurs, recrutable).
var her_crew := false
## La cible d'un défi des cabines (Cabines 1/6), remis à faux au recyclage.
var marked := false
## Ce qu'on fait en arrivant au but d'un déplacement libre.
var target := Vector3.ZERO
var timer := 0.0
var danger := Vector3.ZERO
## Points de vie (35 à 60 : deux balles de pistolet suffisent souvent).
var health := 50.0

var _next := {}
var _offset := Vector3.ZERO
var _velocity := Vector3.ZERO
var _spin := Vector3.ZERO
var _heading := 0.0
var _speed := 0.0
var _think := 0.0
var _haste := 1.5
var _bounces := 0
## Assommé (rouleau à pâtisserie) : temps à terre une fois tombé (s), 0 sinon.
var _knock := 0.0
var _hit_speed := 0.0
## Braqué depuis (s), portefeuille déjà donné, et par qui.
var _threat_time := 0.0
var _racketed := false
var _aggressor_id := 0
## Appel à la police en cours (numéro donné par Police), 0 sinon.
var call_id := 0
## L'appel est passé : Police le lit puis remet tout à zéro.
var call_made := false
## Cabine visée (index dans map.scenario_points) et durée de l'appel (s).
var _booth := -1
## Curieux : une fois écarté, il s'arrête et regarde (AircraftWatch).
var curious := false
var _call_time := 6.0


func _init() -> void:
	visual = CharacterVisual.new()
	add_child(visual)
	body = AnimatableBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	body.add_child(shape)
	add_child(body)


## Remise à neuf avant réutilisation (le gestionnaire recycle les passants).
func reset(look: CharacterLook, at: Vector3, heading: float) -> void:
	visual.setup(look)
	visual.rotation = Vector3.ZERO
	visual.position = Vector3.ZERO
	visual.set_pose(CharacterVisual.Pose.NONE, true)
	visual.blend_speed = 4.0
	alive = true
	point = -1
	her_crew = false
	curious = false
	marked = false
	_knock = 0.0
	road = -1
	_offset = Vector3.ZERO
	_velocity = Vector3.ZERO
	_think = randf() * 2.0
	_heading = heading
	walk_speed = randf_range(1.1, 1.55)
	lane = randf_range(-0.3, 0.3)
	health = randf_range(35.0, 60.0)
	_threat_time = 0.0
	_racketed = false
	_aggressor_id = 0
	call_id = 0
	call_made = false
	_booth = -1
	_set_body_enabled(true)
	_place(at)


func is_hittable() -> bool:
	return state != State.FLYING and state != State.DEAD


# --- Cible (voir Combat) ----------------------------------------------------------

## On peut le viser : vivant, debout, hors de l'eau.
func is_target_valid() -> bool:
	return alive and visible and state != State.FLYING and state != State.DOWN \
			and state != State.DEAD and state != State.SWIM


## Une balle ou un coup peut le toucher (même à terre).
func can_take_hit() -> bool:
	return alive and visible and state != State.FLYING and state != State.DEAD and state != State.SWIM


## Point visé : la poitrine (plus bas s'il est assis ou accroupi).
func aim_point() -> Vector3:
	return global_position + Vector3.UP * (_body_height() * 0.75)


## Capsule touchée par les balles : [bas, haut, rayon].
func hit_capsule() -> Array:
	return [global_position + Vector3.UP * 0.25, global_position + Vector3.UP * (_body_height() - 0.1), 0.3]


func is_threat() -> bool:
	return false


## Au téléphone, il est au fond de la cabine : les parois tout près de lui ne le
## cachent pas (Combat._hull), on le vise et on le touche à travers la vitre.
func aim_hull() -> float:
	return BOOTH_HULL if state == State.CALL else 0.0


func _body_height() -> float:
	var low := visual.pose == CharacterVisual.Pose.SIT or visual.pose == CharacterVisual.Pose.COWER
	return (1.05 if low and visual.pose_weight() > 0.5 else 1.65) * visual.scale.y


## Touché par une balle ou un coup : `amount` points de vie en moins, venant
## de `from`, dans la direction `direction`. Renvoie vrai si ça le tue.
func take_hit(amount: float, from: Vector3, direction: Vector3, weapon: WeaponData) -> bool:
	if not can_take_hit() or amount <= 0.0:
		return false
	_leave_point()
	health -= amount
	danger = from
	var push := direction
	push.y = 0.0
	push = push.normalized() * (weapon.knockback if weapon else 2.0)
	if weapon and weapon.stun > 0.0:
		# Assommé, jamais tué : il lui reste toujours un point de vie.
		health = maxf(health, 1.0)
		knock_out(weapon.stun, push)
		return false
	if health <= 0.0:
		alive = false
		_fall(push * randf_range(0.8, 1.2) + Vector3.UP * 1.6, 3.0)
		return true
	if state == State.DOWN:
		# Déjà à terre : il y reste un peu plus.
		timer = maxf(timer, 2.0)
	elif weapon and (weapon.melee or weapon.underwater) and randf() < weapon.knockdown:
		_fall(push + Vector3.UP * 2.0, 4.0)
	else:
		_flee()
	return false


## Assommé (Cabines 4/6) : il tombe, reste à terre `seconds` s, puis se
## relève et s'enfuit. Déjà à terre : il y reste plus longtemps.
func knock_out(seconds: float, push := Vector3.ZERO) -> void:
	if not alive:
		return
	_leave_point()
	if state == State.DOWN:
		timer = maxf(timer, seconds)
		return
	_knock = seconds
	if state != State.FLYING:
		_fall(push + Vector3.UP * 1.6, 2.5)


func is_knocked_out() -> bool:
	return alive and _knock > 0.0 and (state == State.FLYING or state == State.DOWN)


## Une arme est braquée sur lui (Combat l'appelle tant qu'on le vise) : il lève
## les mains (ou s'enfuit, s'il est courageux... ou idiot).
func aimed_at(from: Vector3, by: Node3D) -> void:
	if not alive or state in [State.FLYING, State.DOWN, State.DEAD, State.SWIM, State.FLEE, State.DODGE]:
		return
	if state != State.SURRENDER:
		_leave_point()
		danger = from
		if randf() < BRAVE_CHANCE:
			_flee()
			return
		state = State.SURRENDER
		_threat_time = 0.0
		visual.set_pose(CharacterVisual.Pose.HANDS_UP)
		visual.blend_speed = 6.0
	timer = SURRENDER_HOLD
	danger = from
	_aggressor_id = by.get_instance_id() if by else 0
	var to := from - global_position
	if to.length_squared() > 0.01:
		_heading = atan2(-to.x, -to.z)
		rotation.y = _heading


func is_surrendering() -> bool:
	return state == State.SURRENDER


func was_racketed() -> bool:
	return _racketed


## Peut voir un délit (et aller le dénoncer) : vivant, debout, pas braqué.
func can_witness() -> bool:
	return alive and visible and state not in [State.FLYING, State.DOWN, State.DEAD, State.SWIM, State.SURRENDER]


# --- Témoin qui appelle la police -------------------------------------------------

## Court jusqu'à la cabine `booth` (index dans map.scenario_points) pour
## appeler la police pendant `duration` secondes. `id` : numéro de l'appel.
func go_call(booth: int, duration: float, id: int) -> void:
	_leave_point()
	call_id = id
	call_made = false
	_booth = booth
	_call_time = duration
	# Il reviendra sur le trottoir le plus proche après l'appel.
	road = -1
	_run_to_booth()


func _run_to_booth() -> void:
	state = State.CALL_RUN
	# On vise l'entrée de la cabine (côté rue), puis on se met au fond.
	target = Police.booth_front(manager.map.scenario_points[_booth])
	visual.set_pose(CharacterVisual.Pose.NONE)
	visual.blend_speed = 6.0


## En route pour appeler, ou au téléphone (une esquive en chemin compte).
func is_calling() -> bool:
	return call_id != 0 and not call_made and state in [State.CALL_RUN, State.CALL, State.DODGE]


## 0 en route, puis de 0 à 1 pendant l'appel.
func call_progress() -> float:
	if state != State.CALL:
		return 0.0
	return clampf(1.0 - timer / maxf(_call_time, 0.01), 0.0, 1.0)


## Secondes avant que l'appel soit passé (s'il n'est pas dérangé).
func call_eta() -> float:
	if state == State.CALL:
		return maxf(timer, 0.0)
	if _booth < 0:
		return _call_time
	return global_position.distance_to(manager.map.scenario_points[_booth].position) / RUN_SPEED + _call_time


## L'appel n'aura pas lieu (cabine démolie) : il laisse tomber.
func stop_call() -> void:
	call_id = 0
	call_made = false
	_booth = -1
	if point >= 0:
		_stand_up()
	else:
		_resume_walk()


func _step_call(delta: float) -> void:
	timer -= delta
	if timer <= 0.0:
		call_made = true
		_booth = -1
		_stand_up()


## Peut répondre à un salut : vivant, tranquille, en promenade.
func can_greet() -> bool:
	return alive and state in [State.WALK, State.WANDER, State.IDLE] and visual.pose == CharacterVisual.Pose.NONE \
			and not _racketed


## L'héroïne lui fait signe : il s'arrête, se tourne vers elle et répond de
## la main (jalon « Vie »), puis reprend son chemin.
func greet(from: Vector3) -> void:
	if not can_greet():
		return
	var to := from - global_position
	_heading = atan2(-to.x, -to.z)
	rotation.y = _heading
	visual.set_pose(CharacterVisual.Pose.WAVE)
	timer = PlayerIdle.GREET_TIME
	state = State.IDLE


func is_busy_with_point() -> bool:
	return point >= 0


# --- Mise en route ------------------------------------------------------------

func start_walking(road_index: int, road_side: float, at_s: float, direction: float) -> void:
	road = road_index
	side = road_side
	s = at_s
	dir = direction
	state = State.WALK
	_place(manager.sidewalk_position(road, side, s, _lane_offset()))


func start_using(point_index: int, duration: float) -> void:
	point = point_index
	var p := manager.map.scenario_points[point]
	_heading = p.yaw
	_place(p.position)
	visual.set_pose(p.pose as CharacterVisual.Pose, true)
	timer = duration
	state = State.USE


func start_wandering(at: Vector3) -> void:
	state = State.WANDER
	target = manager.beach_target_near(at)
	_place(at)


func start_swimming(at: Vector3) -> void:
	state = State.SWIM
	target = manager.swim_target_near(at)
	visual.set_pose(CharacterVisual.Pose.SWIM, true)
	_set_body_enabled(false)
	_place(at)


# --- Réactions ----------------------------------------------------------------

## Quelque chose d'inquiétant arrive près d'ici (accident, coup de feu...).
func alarm(origin: Vector3) -> void:
	if not alive or state == State.FLYING or state == State.DOWN or state == State.SWIM:
		return
	# Braqué : il n'ose pas bouger. En route pour appeler : il ne s'arrête pas.
	if state == State.SURRENDER or state == State.CALL_RUN or state == State.CALL:
		return
	danger = origin
	_leave_point()
	if randf() < 0.25:
		state = State.COWER
		timer = randf_range(2.5, 5.0)
		visual.set_pose(CharacterVisual.Pose.COWER)
	else:
		_flee()


## Un appareil le dérange ou l'attire (AircraftWatch) : dehors, tranquille.
func can_notice_aircraft() -> bool:
	if not alive or not visible or state not in CALM:
		return false
	return point < 0 or not manager.map.scenario_points[point].indoor


## Va jusqu'à `to` (en courant si le souffle le pousse, à pied s'il vient
## voir), puis regarde l'appareil en `craft` s'il est curieux.
func make_room(to: Vector3, craft: Vector3, stays: bool, hurried: bool) -> void:
	_leave_point()
	visual.set_pose(CharacterVisual.Pose.NONE)
	visual.panic = false
	danger = craft
	target = to
	curious = stays
	walk_speed = clampf(walk_speed, 1.1, 1.55)
	_haste = BACK_OFF_SPEED if hurried else walk_speed * 1.25
	state = State.BACK_OFF


## Encore là : il continue de regarder, tourné vers l'appareil.
func keep_watching(craft: Vector3, seconds: float) -> void:
	danger = craft
	timer = maxf(timer, seconds)


func _start_watching() -> void:
	state = State.WATCH
	timer = randf_range(4.0, 9.0)
	_think = randf_range(1.5, 4.0)
	visual.set_pose(WATCH_POSES[randi() % WATCH_POSES.size()])


func _step_watch(delta: float) -> void:
	var to := danger - global_position
	if to.x * to.x + to.z * to.z > 0.5:
		_heading = lerp_angle(_heading, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta))
		rotation.y = _heading
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(2.5, 6.0)
		visual.set_pose(WATCH_POSES[randi() % WATCH_POSES.size()])
	timer -= delta
	if timer <= 0.0:
		_go_back()


## Fini de regarder : il revient à pied sur son trottoir (ou sur le sable).
func _go_back() -> void:
	curious = false
	if road >= 0:
		visual.set_pose(CharacterVisual.Pose.NONE)
		state = State.LEAVE
		target = manager.sidewalk_position(road, side, s, _lane_offset())
	else:
		_resume_walk()


## Une voiture fonce droit sur lui : saut de côté (s'il la voit à temps).
func dodge(away: Vector3) -> void:
	if state == State.DODGE or not is_hittable() or state == State.DOWN or state == State.SWIM:
		return
	_leave_point()
	danger = global_position - away
	_velocity = away.normalized() * DODGE_SPEED
	state = State.DODGE
	timer = 0.55
	visual.set_pose(CharacterVisual.Pose.JUMP, false, true)


## Percuté par un véhicule roulant à `vehicle_velocity`.
func hit(vehicle_velocity: Vector3, from: Vector3) -> void:
	if not is_hittable():
		return
	_leave_point()
	var speed := vehicle_velocity.length()
	_hit_speed = speed
	var push := vehicle_velocity * randf_range(0.7, 0.9)
	# Écarté sur le côté selon où la voiture l'a pris.
	var lateral := global_position - from
	lateral.y = 0.0
	push += lateral.normalized() * speed * 0.15
	push.y = 1.8 + speed * 0.18
	_fall(push, randf_range(5.0, 11.0))
	if speed > 9.0:
		alive = false


## Part en vol plané (renversé, abattu), puis retombe : à terre ou mort.
func _fall(push: Vector3, spin: float) -> void:
	visual.panic = false
	_velocity = push
	_spin = Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)).normalized() * spin
	_bounces = 0
	state = State.FLYING
	visual.set_pose(CharacterVisual.Pose.FLAIL, false, true)
	visual.blend_speed = 12.0
	_set_body_enabled(false)


## Bousculé doucement (voiture au pas, héroïne qui passe).
func nudge(push: Vector3) -> void:
	if state == State.WALK or state == State.CROSS or state == State.IDLE or state == State.WANDER:
		_offset += push


# --- Pas de simulation ----------------------------------------------------------

func step(delta: float) -> void:
	var before := global_position
	match state:
		State.WALK:
			_step_walk(delta)
		State.CROSS, State.LEAVE:
			if _move_toward(target, walk_speed, delta):
				if state == State.CROSS:
					road = _next["road"]
					side = _next["side"]
					s = _next["s"]
					dir = _next["dir"]
				state = State.WALK
		State.GO_TO:
			if _move_toward(target, walk_speed, delta):
				start_using(point, manager.use_duration(point))
		State.EXIT:
			# On sort du magasin par la porte avant de rejoindre le trottoir.
			if _move_toward(target, walk_speed, delta):
				_resume_walk()
		State.USE:
			timer -= delta
			if timer <= 0.0:
				_stand_up()
		State.IDLE:
			timer -= delta
			if timer <= 0.0:
				visual.set_pose(CharacterVisual.Pose.NONE)
				state = State.WALK if road >= 0 else State.WANDER
		State.WANDER:
			if _move_toward(target, walk_speed * 0.8, delta):
				# Petite pause, puis on repart ailleurs sur le sable.
				timer = randf_range(2.0, 6.0)
				state = State.IDLE
				target = manager.beach_target_near(global_position)
		State.SWIM:
			if _move_toward(target, 0.7, delta, true):
				target = manager.swim_target_near(global_position)
		State.FLEE:
			_step_flee(delta)
		State.BACK_OFF:
			if _move_toward(target, _haste, delta):
				if curious:
					_start_watching()
				else:
					_go_back()
		State.WATCH:
			_step_watch(delta)
		State.COWER:
			timer -= delta
			if timer <= 0.0:
				_flee()
		State.DODGE:
			timer -= delta
			if road >= 0:
				_offset += _velocity * delta
				_place_on_path()
			else:
				_place(global_position + _velocity * delta)
			if timer <= 0.0:
				visual.set_pose(CharacterVisual.Pose.NONE)
				if call_id != 0 and _booth >= 0:
					# Il a sauté de côté : il repart vers la cabine.
					_run_to_booth()
				elif randf() < 0.5:
					_flee()
				else:
					_resume_walk()
		State.FLYING:
			_step_flying(delta)
		State.DOWN:
			timer -= delta
			if timer <= 0.0:
				_knock = 0.0
				visual.set_pose(CharacterVisual.Pose.NONE)
				visual.blend_speed = 2.5
				_set_body_enabled(true)
				_flee()
		State.DEAD:
			pass
		State.SURRENDER:
			_step_surrender(delta)
		State.CALL_RUN:
			if _move_toward(target, RUN_SPEED, delta):
				var booth := manager.map.scenario_points[_booth]
				manager.claim_point(_booth, self)
				point = _booth
				_heading = booth.yaw
				_place(booth.position)
				visual.set_pose(CharacterVisual.Pose.PHONE)
				timer = _call_time
				state = State.CALL
		State.CALL:
			_step_call(delta)
	var moved := global_position - before
	moved.y = 0.0
	_speed = lerpf(_speed, moved.length() / maxf(delta, 0.0001), 1.0 - exp(-10.0 * delta))
	if state in [State.FLYING, State.DOWN, State.DEAD, State.USE, State.SURRENDER, State.CALL, State.WATCH]:
		_speed = 0.0
	visual.animate(delta, _speed)


func _step_walk(delta: float) -> void:
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(1.5, 3.0)
		if manager.try_scenario(self):
			return
		if randf() < 0.04 * (1.0 - Weather.rain):
			state = State.IDLE
			timer = randf_range(3.0, 8.0)
			var poses := [CharacterVisual.Pose.PHONE, CharacterVisual.Pose.TALK, CharacterVisual.Pose.NONE]
			visual.set_pose(poses[randi() % poses.size()])
			return
	var avoid := manager.avoid_player(self)
	if avoid == 0.0:
		s += dir * walk_speed * Weather.hurry() * delta
	_offset += _side_vector() * avoid * delta * 1.5
	var limits := manager.sidewalk_range(road)
	if s >= limits.y or s <= limits.x:
		s = clampf(s, limits.x, limits.y)
		_next = manager.next_sidewalk(road, dir > 0.0, global_position)
		if _next.is_empty():
			dir = -dir
		else:
			target = manager.sidewalk_position(_next["road"], _next["side"], _next["s"], 0.0)
			state = State.CROSS
			return
	_place_on_path()
	_relax_offset(delta)


func _step_flee(delta: float) -> void:
	timer -= delta
	if road >= 0:
		s += dir * RUN_SPEED * delta
		var limits := manager.sidewalk_range(road)
		if s >= limits.y or s <= limits.x:
			s = clampf(s, limits.x, limits.y)
			_next = manager.next_sidewalk(road, dir > 0.0, global_position)
			if not _next.is_empty():
				road = _next["road"]
				side = _next["side"]
				s = _next["s"]
				dir = _next["dir"]
			else:
				dir = -dir
		_place_on_path()
		_relax_offset(delta)
	else:
		var away := global_position - danger
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		_move_toward(global_position + away.normalized() * 5.0, RUN_SPEED, delta)
	if timer <= 0.0:
		_resume_walk()


## Les mains en l'air : au bout d'un moment, il tend son portefeuille ; quand
## on ne le vise plus, il s'enfuit.
func _step_surrender(delta: float) -> void:
	_threat_time += delta
	timer -= delta
	if _threat_time >= RACKET_TIME and not _racketed:
		_racketed = true
		manager.on_racket(self, instance_from_id(_aggressor_id) as Node)
	if timer <= 0.0:
		visual.set_pose(CharacterVisual.Pose.NONE)
		_flee()


func _step_flying(delta: float) -> void:
	_velocity.y -= GRAVITY * delta
	var from := global_position
	var to := from + _velocity * delta
	# Pas à travers les murs.
	var wall := manager.ray(from + Vector3.UP * 0.5, to + Vector3.UP * 0.5)
	if not wall.is_empty():
		var n: Vector3 = wall["normal"]
		_velocity = _velocity.bounce(n) * 0.3
		to = from
	var ground := manager.surface_height(to)
	visual.rotation += _spin * delta
	if to.y <= ground and _velocity.y < 0.0:
		to.y = ground
		_bounces += 1
		_velocity.y = -_velocity.y * 0.25
		_velocity.x *= 0.45
		_velocity.z *= 0.45
		_spin *= 0.5
		if _bounces == 1:
			manager.spawn_blood(to, 0.5 if alive else 1.0)
		if _velocity.length() < 1.5 or _bounces >= 3:
			_land(to)
			return
	global_position = to


func _land(at: Vector3) -> void:
	global_position = at
	_velocity = Vector3.ZERO
	# Couché à plat, dans le sens du vol.
	_heading = randf() * TAU
	visual.rotation = Vector3.ZERO
	rotation = Vector3(0.0, _heading, 0.0)
	visual.set_pose(CharacterVisual.Pose.LIE, false, true)
	visual.blend_speed = 6.0
	if alive:
		state = State.DOWN
		timer = _knock if _knock > 0.0 else randf_range(3.0, 6.0)
	else:
		state = State.DEAD
		manager.spawn_blood(at, 1.5)
		manager.on_death(self)


# --- Outils -------------------------------------------------------------------

func _stand_up() -> void:
	visual.set_pose(CharacterVisual.Pose.NONE)
	var leaving := point
	_leave_point()
	if leaving >= 0 and manager.map.scenario_points[leaving].indoor:
		var used := manager.map.scenario_points[leaving]
		road = -1
		target = used.exit
		state = State.EXIT
	elif road >= 0:
		state = State.LEAVE
		target = manager.sidewalk_position(road, side, s, _lane_offset())
	elif manager.map.scenario_points[leaving].kind == &"serviette":
		start_wandering(global_position)
	else:
		_resume_walk()


func _leave_point() -> void:
	if point >= 0:
		manager.release_point(point)
		point = -1
		visual.set_pose(CharacterVisual.Pose.NONE)


func _flee() -> void:
	state = State.FLEE
	timer = randf_range(6.0, 10.0)
	# Un sur trois court les bras au ciel.
	visual.panic = randf() < 0.34
	visual.set_pose(CharacterVisual.Pose.NONE)
	if road >= 0:
		# On part dans le sens qui éloigne du danger.
		var ahead := manager.sidewalk_position(road, side, s + 2.0, 0.0)
		var behind := manager.sidewalk_position(road, side, s - 2.0, 0.0)
		dir = 1.0 if ahead.distance_squared_to(danger) > behind.distance_squared_to(danger) else -1.0
		_keep_position()


func _resume_walk() -> void:
	visual.panic = false
	visual.set_pose(CharacterVisual.Pose.NONE)
	visual.blend_speed = 4.0
	if road >= 0:
		_keep_position()
		state = State.WALK
	elif manager.is_beach(global_position):
		start_wandering(global_position)
	else:
		# Perdu hors des trottoirs : on rejoint le plus proche.
		var snap := manager.nearest_sidewalk(global_position)
		if snap.is_empty():
			start_wandering(global_position)
			return
		road = snap["road"]
		side = snap["side"]
		s = snap["s"]
		dir = 1.0 if randf() < 0.5 else -1.0
		target = manager.sidewalk_position(road, side, s, _lane_offset())
		state = State.LEAVE


## Avance vers `p` ; renvoie vrai à l'arrivée.
func _move_toward(p: Vector3, speed: float, delta: float, on_water := false) -> bool:
	var pos := global_position
	var to := p - pos
	to.y = 0.0
	var d := to.length()
	var step_len := speed * delta
	if d <= step_len or d < 0.05:
		pos = Vector3(p.x, pos.y, p.z)
		_place(pos, on_water)
		return true
	pos += to / d * step_len
	_heading = atan2(-to.x, -to.z)
	_place(pos, on_water)
	return false


func _place_on_path() -> void:
	var p := manager.sidewalk_position(road, side, s, _lane_offset()) + _offset
	var previous := global_position
	_place(p)
	var moved := p - previous
	moved.y = 0.0
	if moved.length_squared() > 1e-6:
		_heading = lerp_angle(_heading, atan2(-moved.x, -moved.z), 0.25)
		rotation.y = _heading


## Repart du trottoir sans sauter : l'écart actuel devient un décalage qui
## se résorbe en marchant.
func _keep_position() -> void:
	_offset = global_position - manager.sidewalk_position(road, side, s, _lane_offset())
	_offset.y = 0.0


func _relax_offset(delta: float) -> void:
	_offset = _offset.lerp(Vector3.ZERO, 1.0 - exp(-OFFSET_RETURN * delta))


func _lane_offset() -> float:
	# On tient sa droite : ceux qui se croisent ne se marchent pas dessus.
	return lane + 0.25 * dir * side


func _side_vector() -> Vector3:
	return manager.sidewalk_outward(road, s) * side if road >= 0 else Vector3.ZERO


func _place(p: Vector3, on_water := false) -> void:
	if on_water:
		# Sur la houle (J7).
		p.y = Sea.height_at(p.x, p.z)
	elif point >= 0 and manager.map.scenario_points[point].indoor:
		# Dans la supérette : sur son plancher.
		p.y = manager.map.scenario_points[point].position.y
	elif state == State.WALK or state == State.USE or state == State.WANDER:
		# Sur le trottoir (bordure en pente de la route) ou le sable.
		p.y = manager.ground_height(p)
	else:
		# Peut-être sur la chaussée, un peu plus haute que le terrain dessous.
		p.y = manager.surface_height(p)
	global_position = p
	rotation = Vector3(0.0, _heading, 0.0)


func _set_body_enabled(enabled: bool) -> void:
	body.collision_layer = LAYER if enabled else 0
