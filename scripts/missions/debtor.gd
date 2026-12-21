class_name Debtor
extends Node3D
## Un mauvais payeur du Golf du Flamant Rose (« Le recouvrement », Cabines
## 5/6) : il tape ses balles sur le green ; quand elle approche à moins de
## `NOTICE` m, il s'éloigne en marchant (sans quitter son trou : `LEASH`).
## Chaque coup de corps à corps le met à terre (`DOWN_TIME` s, il glisse
## sur le gazon) ; au `HITS`-ième, il se relève les mains en l'air et paie
## (`convinced`). Une balle, une explosion, le feu : il meurt (`killed`) et
## ne paiera jamais. Une cible du combat (groupe Combat.TARGET_GROUP).

signal convinced
signal killed

enum State { PUTT, WALK, DOWN, PAID, DEAD }

const HITS := 2
const NOTICE := 14.0
const WALK_SPEED := 2.0
const LEASH := 22.0
const DOWN_TIME := 1.6
## Le coup le fait glisser (fraction de `WeaponData.knockback`), freiné.
const SLIDE := 0.5
const SLIDE_DRAG := 4.0
const PLEAS := [
	"« Aïe ! Je vous fais un chèque ! »",
	"« Pas le visage, j'ai un tournoi dimanche ! »",
	"« Mon avocat joue au golf avec le juge ! »",
	"« J'avais oublié, je vous jure ! »",
]
const PAID_LINES := [
	"« D'accord ! D'accord ! Je paie ! En liquide ! »",
	"« Tenez, tout ! Même mes tees en ivoire ! »",
	"« Voilà ! Et dites au Caddie que je change de club ! »",
]

var map: IslandMap
var home := Vector3.ZERO
var state := State.PUTT
var hits := 0
## Il a payé (une seule fois, même s'il reprend un coup après).
var paid := false
var visual: CharacterVisual

var _look: CharacterLook
var _timer := 0.0
var _push := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


static func create(on: IslandMap, at: Vector3, look: CharacterLook, seed_value := 0) -> Debtor:
	var d := Debtor.new()
	d.name = "Debiteur"
	d.map = on
	d.home = at
	d.position = at
	d._look = look
	d._rng.seed = seed_value
	return d


func _ready() -> void:
	add_to_group(Combat.TARGET_GROUP)
	visual = CharacterVisual.new()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = 120.0
	add_child(visual)
	visual.setup(_look if _look else CharacterLook.random(&"golfeur", _rng))
	visual.set_pose(CharacterVisual.Pose.NONE, true)


func is_paid() -> bool:
	return paid


func is_dead() -> bool:
	return state == State.DEAD


## Un pas : elle est en `her`.
func advance(delta: float, her: Vector3) -> void:
	var away := Vector3(position.x - her.x, 0.0, position.z - her.z)
	var speed := 0.0
	match state:
		State.PUTT:
			visual.set_pose(CharacterVisual.Pose.NONE)
			if away.length() < NOTICE:
				state = State.WALK
		State.WALK:
			var dir := away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD
			# Retenu par son trou : il tourne autour plutôt que de partir.
			var back := home - position
			back.y = 0.0
			if back.length() > LEASH * 0.6:
				dir = (dir + back.normalized() * (back.length() / LEASH)).normalized()
			position += dir * WALK_SPEED * delta
			speed = WALK_SPEED
			rotation.y = atan2(-dir.x, -dir.z)
			visual.set_pose(CharacterVisual.Pose.NONE)
			if away.length() > NOTICE * 1.6:
				state = State.PUTT
		State.DOWN:
			_timer -= delta
			position += _push * delta
			_push = _push.move_toward(Vector3.ZERO, SLIDE_DRAG * delta * maxf(_push.length(), 1.0))
			if _timer <= 0.0:
				if paid:
					state = State.PAID
				elif hits >= HITS:
					_pay()
				else:
					state = State.WALK
		State.PAID:
			visual.set_pose(CharacterVisual.Pose.HANDS_UP)
			if away.length_squared() > 0.01:
				rotation.y = atan2(away.x, away.z)
		State.DEAD:
			position += _push * delta
			_push = _push.move_toward(Vector3.ZERO, SLIDE_DRAG * delta * maxf(_push.length(), 1.0))
	if map:
		position.y = map.walk_height_at(position.x, position.z)
	visual.animate(delta, speed)


func _pay() -> void:
	state = State.PAID
	paid = true
	visual.set_pose(CharacterVisual.Pose.HANDS_UP)
	EventBus.toast_requested.emit(PAID_LINES[_rng.randi() % PAID_LINES.size()])
	convinced.emit()


# --- Cible du combat ----------------------------------------------------------------

func is_target_valid() -> bool:
	return is_inside_tree() and state != State.DEAD and state != State.PAID


func can_take_hit() -> bool:
	return state != State.DEAD


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (0.4 if state == State.DOWN else 1.2)


func hit_capsule() -> Array:
	if state == State.DOWN or state == State.DEAD:
		return [global_position + Vector3.UP * 0.2, global_position + Vector3.UP * 0.3, 0.6]
	return [global_position + Vector3.UP * 0.3, global_position + Vector3.UP * 1.5, 0.35]


## Un coup de corps à corps le convainc un peu plus ; tout le reste le tue.
func take_hit(_amount: float, _from: Vector3, direction: Vector3, weapon: WeaponData) -> bool:
	if state == State.DEAD:
		return false
	var push := Vector3(direction.x, 0.0, direction.z).normalized()
	if weapon == null or not weapon.melee:
		state = State.DEAD
		_push = push * 2.0
		visual.set_pose(CharacterVisual.Pose.LIE)
		killed.emit()
		return true
	_push = push * weapon.knockback * SLIDE
	hits += 1
	# Déjà payé : il retombe et se relève les mains en l'air.
	if not paid and hits < HITS:
		EventBus.toast_requested.emit(PLEAS[_rng.randi() % PLEAS.size()])
	state = State.DOWN
	_timer = DOWN_TIME
	visual.set_pose(CharacterVisual.Pose.LIE, true)
	return false


func is_threat() -> bool:
	return false
