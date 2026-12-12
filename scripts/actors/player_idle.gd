class_name PlayerIdle
extends RefCounted
## Marisol plus vivante (jalon « Vie », étape 1) : ce que fait son corps
## quand le joueur ne la pilote pas, ou mal.
## - Attentes : immobile `IDLE_DELAY` secondes, elle s'occupe (mains sur les
##   hanches, s'évente s'il fait chaud, regarde autour, ajuste son haut),
##   une chose à la fois, avec des pauses.
## - Salut : un passant tranquille passe tout près pendant qu'elle attend ;
##   elle lui fait signe, il s'arrête et répond (`Pedestrian.greet`).
## - Inclinaison : elle penche dans les virages, d'autant plus qu'elle court.
## - Foule : des passants tout près, elle rentre les épaules.
## Calculé par Player (`update`), sans état dans le shader.

const IDLE_DELAY := 5.0
## Durée d'une attente, et de la pause entre deux.
const ACTION_TIME := Vector2(3.0, 5.0)
const PAUSE_TIME := Vector2(1.5, 3.5)
const GREET_RANGE := 7.0
const GREET_TIME := 2.2
const GREET_COOLDOWN := 25.0
## Inclinaison : radians par (rad/s × m/s), plafond, lissage.
const LEAN_GAIN := 0.022
const MAX_LEAN := 0.22
const LEAN_SMOOTH := 6.0
## Foule : passants à moins de ce rayon (m) ; deux = épaules rentrées.
const CROWD_RADIUS := 1.8
const ACTIONS: Array[CharacterVisual.Pose] = [CharacterVisual.Pose.IDLE_HIPS, CharacterVisual.Pose.IDLE_FAN,
		CharacterVisual.Pose.IDLE_LOOK, CharacterVisual.Pose.IDLE_ADJUST]

var still := 0.0
var pose := CharacterVisual.Pose.NONE
var lean := 0.0
var tuck := 0.0
## Le passant salué (instance_id), et vers où elle se tourne pour lui.
var greeted := 0
var face_yaw := NAN
var _timer := 0.0
var _last := CharacterVisual.Pose.NONE
var _greet_cooldown := 0.0
var _crowd_check := 0.0
var _crowd := 0
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 0) -> void:
	_rng.seed = seed_value if seed_value != 0 else randi()


## Une image. `busy` : elle vise, mange, saute... (pas d'attente).
## Renvoie la pose d'attente à jouer (ou NONE).
func update(delta: float, at: Vector3, speed: float, yaw_rate: float, busy: bool, walkers: Array) -> CharacterVisual.Pose:
	_greet_cooldown = maxf(_greet_cooldown - delta, 0.0)
	# Inclinaison : vers l'intérieur du virage, seulement en mouvement.
	var target_lean := clampf(yaw_rate * speed * LEAN_GAIN, -MAX_LEAN, MAX_LEAN) if speed > 1.0 else 0.0
	lean = lerpf(lean, target_lean, 1.0 - exp(-LEAN_SMOOTH * delta))
	# Foule : compté quatre fois par seconde.
	_crowd_check -= delta
	if _crowd_check <= 0.0:
		_crowd_check = 0.25
		_crowd = crowd_count(at, walkers)
	var target_tuck := clampf((_crowd - 1) * 0.6, 0.0, 1.0) if speed > 0.3 else 0.0
	tuck = move_toward(tuck, target_tuck, delta * 2.5)
	if busy or speed > 0.25:
		reset()
		return CharacterVisual.Pose.NONE
	still += delta
	if still < IDLE_DELAY:
		return CharacterVisual.Pose.NONE
	_timer -= delta
	if _timer > 0.0:
		return pose
	# L'attente ou la pause est finie : on passe à la suite.
	face_yaw = NAN
	greeted = 0
	if pose != CharacterVisual.Pose.NONE:
		pose = CharacterVisual.Pose.NONE
		_timer = _rng.randf_range(PAUSE_TIME.x, PAUSE_TIME.y)
		return pose
	var friend := _greet_candidate(at, walkers) if _greet_cooldown <= 0.0 else null
	if friend:
		pose = CharacterVisual.Pose.WAVE
		_timer = GREET_TIME
		_greet_cooldown = GREET_COOLDOWN
		greeted = friend.get_instance_id()
		var to: Vector3 = (friend as Node3D).global_position - at
		face_yaw = atan2(-to.x, -to.z)
		friend.call(&"greet", at)
		return pose
	pose = pick_action(_last, hot())
	_last = pose
	_timer = _rng.randf_range(ACTION_TIME.x, ACTION_TIME.y)
	return pose


func reset() -> void:
	still = 0.0
	_timer = 0.0
	pose = CharacterVisual.Pose.NONE
	face_yaw = NAN
	greeted = 0


## Une attente au hasard, pas deux fois la même ; s'éventer seulement au chaud.
func pick_action(previous: CharacterVisual.Pose, is_hot: bool) -> CharacterVisual.Pose:
	var choices: Array[CharacterVisual.Pose] = []
	for a in ACTIONS:
		if a == previous or (a == CharacterVisual.Pose.IDLE_FAN and not is_hot):
			continue
		choices.append(a)
	return choices[_rng.randi() % choices.size()]


## Il fait chaud : le jour, sans pluie.
static func hot() -> bool:
	return DayNight.night < 0.5 and Weather.rain < 0.1


## Passants à moins de CROWD_RADIUS (debout et vivants).
static func crowd_count(at: Vector3, walkers: Array) -> int:
	var n := 0
	for w in walkers:
		var node := w as Node3D
		if node and node.visible and node.global_position.distance_squared_to(at) < CROWD_RADIUS * CROWD_RADIUS:
			n += 1
	return n


## Le passant tranquille le plus proche, à portée de salut.
static func _greet_candidate(at: Vector3, walkers: Array) -> Node3D:
	var best: Node3D = null
	var best_d := GREET_RANGE * GREET_RANGE
	for w in walkers:
		var node := w as Node3D
		if node == null or not node.visible or not node.has_method(&"can_greet") or not node.call(&"can_greet"):
			continue
		var d := node.global_position.distance_squared_to(at)
		if d < best_d and d > 0.8:
			best_d = d
			best = node
	return best
