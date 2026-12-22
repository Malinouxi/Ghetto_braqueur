class_name PromoterHeli
extends Node3D
## L'hélicoptère du promoteur de « Le contrat Béton » (Cabines 6/6, le
## Notaire) : Don Ladrillo, le roi du béton, attend sur l'hélistation du toit
## de l'hôpital (il se fait poser des facettes). Quand elle approche à moins
## de `TAKEOFF_RANGE` m, ou au bout de `WAIT_TIME` s, il décolle : il monte
## de `CRUISE` m en `CLIMB_TIME` s puis file vers `goal` à `SPEED` m/s. Une
## cible du combat en l'air (`is_airborne` : visée plus haut et plus loin) :
## `HEALTH` points ; abattu, il tombe en tournant et explose au sol ou dans
## l'eau (`shot_down`). À plus de `ESCAPE` m de l'hôpital : envolé (`escaped`).
## Un décor animé, pas un vrai Helicopter (pas de physique). Avancé par
## StepHeliHit.

signal shot_down

enum State { WAIT, CLIMB, FLEE, FALL, WRECK }

const TAKEOFF_RANGE := 45.0
const WAIT_TIME := 75.0
const CLIMB_TIME := 7.0
const CRUISE := 60.0
const SPEED := 22.0
const ESCAPE := 650.0
const HEALTH := 160.0
const GRAVITY := 12.0
const GOLD := Color(1.0, 0.78, 0.2)

var data: VehicleData
var map: IslandMap
var home := Transform3D.IDENTITY
var goal := Vector3.ZERO
var state := State.WAIT
var health := HEALTH
var timer := WAIT_TIME
var velocity := Vector3.ZERO
var paint := GOLD

var _rotor: MeshInstance3D
var _sound: AudioStreamPlayer3D
var _spin := 0.0


static func create(file: String, on: IslandMap, at: Transform3D, to: Vector3) -> PromoterHeli:
	var h := PromoterHeli.new()
	h.name = "HelicoPromoteur"
	h.data = VehicleCatalog.aircraft(file)
	h.map = on
	h.home = at
	h.goal = to
	h.transform = at
	return h


func _ready() -> void:
	add_to_group(Combat.TARGET_GROUP)
	var body := MeshInstance3D.new()
	body.name = "Carrosserie"
	body.mesh = VehicleModel.body_mesh(data, paint)
	body.visibility_range_end = 900.0
	add_child(body)
	_rotor = MeshInstance3D.new()
	_rotor.name = "Rotor"
	_rotor.mesh = HeliModel.rotor_mesh(data)
	_rotor.position = HeliModel.hub(data)
	_rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rotor)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = PoliceSounds.get_sound(&"rotor")
	_sound.unit_size = 14.0
	_sound.max_distance = 400.0
	add_child(_sound)


func is_flying() -> bool:
	return state == State.CLIMB or state == State.FLEE


func is_down() -> bool:
	return state == State.FALL or state == State.WRECK


## Parti trop loin : le promoteur s'en est tiré.
func escaped() -> bool:
	return not is_down() and Vector2(position.x - home.origin.x, position.z - home.origin.z).length() > ESCAPE


## Un pas : elle est en `her`.
func advance(delta: float, her: Vector3) -> void:
	match state:
		State.WAIT:
			_spin = move_toward(_spin, 4.0, delta)
			timer -= delta
			var flat := Vector2(position.x - her.x, position.z - her.z).length()
			if timer <= 0.0 or flat < TAKEOFF_RANGE:
				take_off()
		State.CLIMB:
			_spin = move_toward(_spin, 30.0, delta * 12.0)
			position.y += CRUISE / CLIMB_TIME * delta
			if position.y >= home.origin.y + CRUISE:
				state = State.FLEE
		State.FLEE:
			var to := Vector3(goal.x - position.x, 0.0, goal.z - position.z)
			if to.length() > 1.0:
				var dir := to.normalized()
				position += dir * SPEED * delta
				# Le nez vers où il va, piqué en avant.
				rotation = Vector3(-0.18, lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-2.0 * delta)), 0.0)
		State.FALL:
			velocity.y -= GRAVITY * delta
			position += velocity * delta
			rotation.y += 4.0 * delta
			rotation.z = minf(rotation.z + delta * 0.6, 0.7)
			_spin = move_toward(_spin, 6.0, delta * 8.0)
			if position.y <= _floor_under():
				_crash()
	if _rotor:
		_rotor.rotation.y += _spin * delta


func take_off() -> void:
	if state != State.WAIT:
		return
	state = State.CLIMB
	_spin = maxf(_spin, 10.0)
	if _sound and is_inside_tree():
		_sound.play()
	EventBus.toast_requested.emit("Don Ladrillo met les gaz : l'hélicoptère décolle !")


func _floor_under() -> float:
	var ground := map.ground_at(position.x, position.z) if map else 0.0
	return maxf(ground, Sea.height_at(position.x, position.z))


func _crash() -> void:
	state = State.WRECK
	position.y = _floor_under()
	velocity = Vector3.ZERO
	_spin = 0.0
	if _sound:
		_sound.stop()
	if is_inside_tree():
		Explosion.spawn(get_parent(), global_position, null, 7.0)
	visible = false


# --- Cible du combat ----------------------------------------------------------------

func is_target_valid() -> bool:
	return is_inside_tree() and not is_down()


func can_take_hit() -> bool:
	return not is_down()


func is_airborne() -> bool:
	return state != State.WAIT


func aim_point() -> Vector3:
	return global_transform * Vector3(0.0, 1.2, 0.0)


func hit_capsule() -> Array:
	return [global_transform * Vector3(0.0, 1.2, -2.0), global_transform * Vector3(0.0, 1.2, 2.2), 1.4]


## Les balles l'abîment ; une explosion (arme nulle) compte double.
func take_hit(amount: float, _from: Vector3, _direction: Vector3, weapon: WeaponData) -> bool:
	if is_down():
		return false
	health -= amount * (2.0 if weapon == null else 1.0) if amount > 0.0 else 80.0
	if state == State.WAIT and health < HEALTH:
		take_off()
	if health > 0.0:
		return false
	state = State.FALL
	velocity = Vector3(-sin(rotation.y), 0.0, -cos(rotation.y)) * (SPEED * 0.5 if position.y > home.origin.y + 2.0 else 0.0)
	EventBus.toast_requested.emit("Touché ! L'hélicoptère de Don Ladrillo part en vrille.")
	shot_down.emit()
	return true


func is_threat() -> bool:
	return false
