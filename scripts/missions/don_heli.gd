class_name DonHeli
extends PromoterHeli
## L'hélicoptère noir qui cueille Don Fortuna sur la terrasse de *La Dolce
## Mafia* (Acte 4, 5/6) : il arrive de la mer (`Leg.COME`), attend au-dessus de
## la terrasse (`HOLD`) que le Don ait grimpé (`aboard`), puis file vers
## l'aérodrome (`goal`) et s'y pose (`landed`). Même décor animé et même cible
## que celui du promoteur ; tant que le Don n'est pas à bord, il est blindé.

enum Leg { COME, HOLD, GO, LAND, DOWN }

const HULL := 420.0
## Une explosion compte plus que des balles.
const BLAST := 2.4
const ARMORED := 0.6
const COME_SPEED := 26.0
const GO_SPEED := 21.0
const GO_HEIGHT := 55.0
const LAND_SPEED := 6.0
const BLACK := Color(0.08, 0.07, 0.09)

signal landed

var leg := Leg.COME
var hover := Vector3.ZERO
var aboard := false


## Il arrive en `from`, attend en `at`, repart vers `to` (au sol).
static func fetch(on: IslandMap, from: Vector3, at: Vector3, to: Vector3) -> DonHeli:
	var h := DonHeli.new()
	h.name = "HelicoDuDon"
	h.data = VehicleCatalog.aircraft("mastin_loco")
	h.map = on
	h.paint = BLACK
	h.health = HULL
	h.hover = at
	h.goal = to
	h.state = State.FLEE
	h.position = from
	h.home = Transform3D(Basis(), at)
	h._spin = 30.0
	return h


func _ready() -> void:
	super()
	if _sound.stream:
		_sound.play()


func advance(delta: float, her: Vector3) -> void:
	if state == State.FALL or state == State.WRECK:
		super(delta, her)
		return
	match leg:
		Leg.COME:
			if _fly_to(hover, COME_SPEED, delta) < 0.4:
				leg = Leg.HOLD
		Leg.HOLD:
			_level(delta)
			position.y = hover.y + sin(Time.get_ticks_msec() * 0.0015) * 0.15
			if aboard:
				leg = Leg.GO
		Leg.GO:
			var way := goal
			way.y = maxf(_floor_under(), 0.0) + GO_HEIGHT
			if Vector2(goal.x - position.x, goal.z - position.z).length() < 2.0:
				leg = Leg.LAND
			else:
				_fly_to(way, GO_SPEED, delta)
		Leg.LAND:
			_level(delta)
			position.y = move_toward(position.y, goal.y, LAND_SPEED * delta)
			if position.y <= goal.y + 0.01:
				leg = Leg.DOWN
				state = State.WAIT
				landed.emit()
		Leg.DOWN:
			_spin = move_toward(_spin, 0.0, delta * 4.0)
	if _rotor:
		_rotor.rotation.y += _spin * delta


## Avance vers `to` (ralentit en arrivant, monte à part) ; distance restante.
func _fly_to(to: Vector3, speed: float, delta: float) -> float:
	var flat := Vector3(to.x - position.x, 0.0, to.z - position.z)
	var d := flat.length()
	var v := minf(speed, maxf(d * 0.7, 1.5))
	position.y = move_toward(position.y, to.y, minf(9.0, maxf(absf(to.y - position.y), 0.6)) * delta)
	if d > 0.05:
		var dir := flat / d
		position += dir * minf(v * delta, d)
		if d > 4.0:
			rotation = Vector3(lerpf(rotation.x, -0.2 * v / speed, 1.0 - exp(-2.0 * delta)),
					lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-1.6 * delta)), 0.0)
	velocity = flat.normalized() * v
	return maxf(d, absf(to.y - position.y))


func _level(delta: float) -> void:
	rotation.x = lerpf(rotation.x, 0.0, 1.0 - exp(-2.5 * delta))
	velocity = Vector3.ZERO


func is_flying() -> bool:
	return leg < Leg.DOWN and not is_down()


func is_target_valid() -> bool:
	return super() and leg != Leg.DOWN


func can_take_hit() -> bool:
	return is_target_valid()


## Où en est sa coque (0 à 1).
func hull() -> float:
	return clampf(health / HULL, 0.0, 1.0)


func take_hit(amount: float, _from: Vector3, _direction: Vector3, weapon: WeaponData) -> bool:
	if not is_target_valid():
		return false
	# Deux roquettes bien placées en viennent à bout.
	var blast := weapon == null or weapon == Explosion.blast_weapon()
	health -= amount * (BLAST if blast else 1.0) if amount > 0.0 else 80.0
	if not aboard:
		health = maxf(health, HULL * ARMORED)
	if health > 0.0:
		return false
	state = State.FALL
	velocity = velocity * 0.6
	shot_down.emit()
	return true
