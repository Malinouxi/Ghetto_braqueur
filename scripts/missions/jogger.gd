class_name Jogger
extends Node3D
## Le présentateur d'aérobic de « Le contrat Aérobic » (Cabines 6/6, le
## Notaire) : Rick Sueur, survêtement fluo, bandeau, qui court sur la
## promenade du front de mer (`path`, les points de son axe) en comptant
## ses pas. Quand elle approche à moins de `NOTICE` m, il la reconnaît (la
## cassette de 1984 où elle l'insultait) et file à `FLEE_SPEED` m/s le long
## de la promenade, à l'opposé d'elle, pendant `FLEE_TIME` s ; puis il
## s'arrête `PANT_TIME` s, mains sur les genoux, essoufflé. Une cible du
## combat (groupe Combat.TARGET_GROUP) : `HEALTH` points, il tombe et
## `killed`. Avancé par StepJogger.

signal killed

enum State { JOG, FLEE, PANT, DEAD }

const JOG_SPEED := 3.0
const FLEE_SPEED := 7.0
const NOTICE := 22.0
const FLEE_TIME := 6.0
const PANT_TIME := 2.5
const HEALTH := 45.0
const SHOUTS := [
	"« Et un, et deux, et on court ! »",
	"« Pas le visage ! J'ai une émission demain ! »",
	"« Brûlez ces calories, pas moi ! »",
	"« Au secours ! Une téléspectatrice ! »",
]

var map: IslandMap
var path := PackedVector3Array()
## Position le long de `path` (indice et fraction).
var along := 0.0
var state := State.JOG
var health := HEALTH
var visual: CharacterVisual

var _dir := 1.0
var _timer := 0.0
var _shout := 0.0
var _rng := RandomNumberGenerator.new()


static func create(on: IslandMap, points: PackedVector3Array, start: float, seed_value := 0) -> Jogger:
	var j := Jogger.new()
	j.name = "Presentateur"
	j.map = on
	j.path = points
	j.along = clampf(start, 0.0, points.size() - 1.0)
	j._rng.seed = seed_value
	j.position = j.point_at(j.along)
	return j


## Le présentateur : survêtement rose et turquoise, bandeau, chaussettes blanches.
static func look() -> CharacterLook:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1984
	var l := CharacterLook.random(&"moyen", rng)
	l.top = &"tshirt"
	l.bottom = &"pantalon"
	l.hair = &"mulet"
	l.hat = &""
	l.mustache = true
	l.colors[CharacterLook.Slot.SKIN] = Color(0.95, 0.72, 0.58)
	l.colors[CharacterLook.Slot.HAIR] = Color(0.85, 0.65, 0.25)
	l.colors[CharacterLook.Slot.TOP] = Color(1.0, 0.3, 0.7)
	l.colors[CharacterLook.Slot.BOTTOM] = Color(0.15, 0.85, 0.8)
	l.colors[CharacterLook.Slot.SHOES] = Color(0.98, 0.98, 0.98)
	return l


func _ready() -> void:
	add_to_group(Combat.TARGET_GROUP)
	visual = CharacterVisual.new()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = 150.0
	add_child(visual)
	visual.setup(look())


## Le point de la promenade à la position `t` (au sol).
func point_at(t: float) -> Vector3:
	if path.is_empty():
		return position
	var i := clampi(floori(t), 0, path.size() - 1)
	var j := mini(i + 1, path.size() - 1)
	var p := path[i].lerp(path[j], t - i)
	if map:
		p.y = map.walk_height_at(p.x, p.z)
	return p


func is_dead() -> bool:
	return state == State.DEAD


## Un pas : elle est en `her`.
func advance(delta: float, her: Vector3) -> void:
	if state == State.DEAD or path.size() < 2:
		return
	_shout = maxf(_shout - delta, 0.0)
	var flat := Vector2(position.x - her.x, position.z - her.z).length()
	var speed := 0.0
	match state:
		State.JOG:
			speed = JOG_SPEED
			if flat < NOTICE:
				_flee(her)
		State.FLEE:
			speed = FLEE_SPEED
			_timer -= delta
			if _timer <= 0.0:
				state = State.PANT
				_timer = PANT_TIME
		State.PANT:
			_timer -= delta
			if _timer <= 0.0:
				if flat < NOTICE:
					_flee(her)
				else:
					state = State.JOG
	if speed > 0.0:
		_step_along(speed * delta)
	visual.set_pose(CharacterVisual.Pose.COWER if state == State.PANT else CharacterVisual.Pose.NONE)
	visual.animate(delta, speed)


## Il part à l'opposé d'elle le long de la promenade.
func _flee(her: Vector3) -> void:
	state = State.FLEE
	_timer = FLEE_TIME
	var ahead := point_at(along + 1.0) - point_at(along - 1.0)
	var to_her := her - position
	_dir = -1.0 if Vector2(ahead.x, ahead.z).dot(Vector2(to_her.x, to_her.z)) > 0.0 else 1.0
	# Au bout de la promenade : il repart de l'autre côté.
	if along < 2.0:
		_dir = 1.0
	elif along > path.size() - 3.0:
		_dir = -1.0
	if _shout <= 0.0:
		_shout = 8.0
		EventBus.toast_requested.emit(SHOUTS[_rng.randi() % SHOUTS.size()])


func _step_along(distance: float) -> void:
	var t := along
	var left := distance
	# Les points de la promenade sont à peu près régulièrement espacés.
	while left > 0.0:
		var i := clampi(floori(t), 0, path.size() - 2)
		var seg := maxf(path[i].distance_to(path[i + 1]), 0.1)
		var next := t + _dir * left / seg
		if _dir > 0.0 and next > i + 1.0:
			left -= (i + 1.0 - t) * seg
			t = i + 1.0
		elif _dir < 0.0 and next < float(i) and i > 0:
			left -= (t - i) * seg
			t = float(i) - 0.0001
		else:
			t = next
			left = 0.0
		if t >= path.size() - 1.0:
			t = path.size() - 1.0
			_dir = -1.0
			break
		if t <= 0.0:
			t = 0.0
			_dir = 1.0
			break
	var before := position
	along = t
	position = point_at(along)
	var moved := position - before
	if Vector2(moved.x, moved.z).length_squared() > 0.0001:
		rotation.y = atan2(-moved.x, -moved.z)


# --- Cible du combat ----------------------------------------------------------------

func is_target_valid() -> bool:
	return is_inside_tree() and state != State.DEAD


func can_take_hit() -> bool:
	return state != State.DEAD


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (0.3 if state == State.DEAD else 1.2)


func hit_capsule() -> Array:
	if state == State.DEAD:
		return [global_position + Vector3.UP * 0.2, global_position + Vector3.UP * 0.3, 0.5]
	return [global_position + Vector3.UP * 0.3, global_position + Vector3.UP * 1.5, 0.35]


func take_hit(amount: float, from: Vector3, _direction: Vector3, _weapon: WeaponData) -> bool:
	if state == State.DEAD:
		return false
	health -= maxf(amount, 0.0) if amount > 0.0 else 50.0
	if health > 0.0:
		_flee(from)
		return false
	state = State.DEAD
	visual.set_pose(CharacterVisual.Pose.LIE, true)
	killed.emit()
	return true


func is_threat() -> bool:
	return false
