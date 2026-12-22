class_name HitCart
extends Node3D
## Deux hommes de main de Don Fortuna dans une voiturette de golf gonflée
## (Acte 4, 3/6) : elle lui court après sur les greens, le passager tire. Une
## cible du combat (l'équipage, `HEALTH`) ; morts, ils restent sur le gazon.
## Voiturette en épave ou renversée : ils abandonnent. Ce nœud suit la
## voiturette (`cart`).

const DATA := preload("res://data/vehicles/birdie_royal.tres")
const BLACK := Color(0.09, 0.08, 0.1)
const HEALTH := 90.0
## Moteur gonflé (km/h) ; elle va juste un peu plus vite que la sienne.
const TOP_KMH := 36.0
## Il ne lui roule pas dessus à pied : il tourne autour (m).
const CIRCLE := 9.0
const SHOOT_RANGE := 45.0
const SHOOT_EVERY := Vector2(1.3, 2.4)
const AIM := 0.5
const DAMAGE := 4.0
const KILL_TEXT := "Abattue au fer 9 millimètres"
const STUCK_TIME := 1.5
const REVERSE_TIME := 1.3
## Sortie d'elle à plus de ça : ils font demi-tour (m).
const GIVE_UP := 260.0

var cart: Vehicle
var player: Player
var map: IslandMap
var pilot: CharacterVisual
var gunner: CharacterVisual
var health := HEALTH
var alive := true
## Ils rompent (la partie est finie).
var calm := false

var _fx: CombatFx
var _rng := RandomNumberGenerator.new()
var _shoot_cd := 3.0
var _stuck := 0.0
var _reverse := 0.0
var _side := 1.0


static func spawn(parent: Node, who: Player, on: IslandMap, xform: Transform3D, seed_value := 0) -> HitCart:
	var h := HitCart.new()
	h.name = "TueursEnVoiturette"
	h.player = who
	h.map = on
	h._rng.seed = seed_value if seed_value != 0 else randi()
	h._side = -1.0 if h._rng.randf() < 0.5 else 1.0
	parent.add_child(h)
	var tuned := DATA.duplicate() as VehicleData
	tuned.top_speed_kmh = TOP_KMH
	tuned.power_kw *= 2.0
	h.cart = Vehicle.create(tuned)
	h.cart.paint = BLACK
	h.cart.transform = xform
	h.cart.set_meta(&"mission_locked", true)
	parent.add_child(h.cart)
	h.cart.set_driver(h)
	h.global_position = xform.origin
	h.pilot = h._crew(-1.0)
	h.gunner = h._crew(1.0)
	h.add_to_group(Combat.TARGET_GROUP)
	h._fx = CombatFx.new()
	h._fx.name = "Tirs"
	h.add_child(h._fx)
	return h


func _crew(side: float) -> CharacterVisual:
	var visual := CharacterVisual.new()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = 120.0
	cart.seat_parent().add_child(visual)
	visual.setup(SiteGuards.guard_look(_rng, &"securite"))
	visual.set_pose(CharacterVisual.Pose.DRIVE, true)
	var seat := TrafficCar.seat_position(cart.data, visual.look.height)
	visual.position = Vector3(absf(seat.x) * side, seat.y, seat.z)
	return visual


func is_active() -> bool:
	return alive and not calm and is_instance_valid(cart) and not cart.is_wrecked()


func _exit_tree() -> void:
	if is_instance_valid(cart):
		cart.queue_free()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(cart):
		return
	global_position = cart.global_position
	if alive and cart.is_wrecked():
		_die(cart.linear_velocity * 0.3 + Vector3.UP)
	if not is_active() or player == null:
		cart.input_throttle = 0.0
		cart.input_brake = 1.0 if absf(cart.speed) > 0.5 else 0.0
		cart.input_steer = 0.0
		return
	var her := player.vehicle.global_position if player.vehicle else player.global_position
	var gap := Vector2(her.x - global_position.x, her.z - global_position.z).length()
	if gap > GIVE_UP:
		calm = true
		return
	_steer(her, delta)
	_shoot(her, delta)


## Vers elle ; tout près, en cercle autour d'elle. Coincés, ils reculent.
func _steer(her: Vector3, delta: float) -> void:
	var xf := cart.global_transform
	var to := Vector3(her.x - xf.origin.x, 0.0, her.z - xf.origin.z)
	var goal := her + to.cross(Vector3.UP).normalized() * _side * CIRCLE
	var local := xf.affine_inverse() * Vector3(goal.x, xf.origin.y, goal.z)
	var angle := atan2(local.x, -local.z)
	var max_steer := deg_to_rad(cart.data.max_steer_deg)
	cart.input_handbrake = false
	if _reverse > 0.0:
		_reverse -= delta
		cart.input_throttle = 0.0
		cart.input_brake = 1.0
		cart.input_steer = clampf(-angle / max_steer, -1.0, 1.0)
		return
	cart.input_steer = clampf(angle / max_steer * 1.3, -1.0, 1.0)
	var target := TOP_KMH / 3.6 * clampf(1.0 - absf(angle) / 2.0, 0.35, 1.0)
	if to.length() < CIRCLE * 2.0:
		target *= 0.6
	var error := target - cart.speed
	cart.input_throttle = clampf(error * 0.5, 0.0, 1.0)
	cart.input_brake = clampf(-error * 0.3, 0.0, 1.0) if cart.speed > 1.0 else 0.0
	if absf(cart.speed) < 0.6:
		_stuck += delta
		if _stuck > STUCK_TIME:
			_stuck = 0.0
			_side = -_side
			_reverse = REVERSE_TIME
	else:
		_stuck = maxf(_stuck - delta, 0.0)


func _shoot(her: Vector3, delta: float) -> void:
	_shoot_cd -= delta
	var chest := her + Vector3.UP * (1.1 if player.vehicle else 1.25)
	var muzzle := gunner.global_position + Vector3.UP * 1.2 + cart.global_basis.x * 0.7
	if _shoot_cd > 0.0 or muzzle.distance_to(chest) > SHOOT_RANGE or player.is_down() or Interiors.inside:
		return
	_shoot_cd = _rng.randf_range(SHOOT_EVERY.x, SHOOT_EVERY.y)
	var v := player.vehicle.linear_velocity if player.vehicle else player.velocity
	HitHeli.shot(_fx, self, player, muzzle, chest, v, SHOOT_RANGE, AIM, DAMAGE, KILL_TEXT, [cart.get_rid()], _rng)


## Les deux tombent de la voiturette, qui s'arrête.
func _die(push: Vector3) -> void:
	alive = false
	health = 0.0
	if cart.driver == self:
		cart.set_driver(null)
	for visual: CharacterVisual in [pilot, gunner]:
		var side := signf(visual.position.x)
		var at := cart.global_position + cart.global_basis.x * side * 1.5 + push.normalized() * 0.4
		at.y = map.walk_height_at(at.x, at.z) if map else cart.global_position.y
		visual.reparent(get_parent(), false)
		visual.global_transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at)
		visual.scale = Vector3.ONE * visual.look.height
		visual.set_pose(CharacterVisual.Pose.LIE, true)
		# Ils partent avec le décor de la mission.
		tree_exiting.connect(visual.queue_free)


# --- Cible du combat ----------------------------------------------------------------

func is_target_valid() -> bool:
	return is_active()


func can_take_hit() -> bool:
	return alive


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.25


## La carrosserie autour d'eux ne les cache pas.
func aim_hull() -> float:
	return 1.6


func hit_capsule() -> Array:
	return [global_position + Vector3.UP * 0.7, global_position + Vector3.UP * 1.7, 0.6]


func take_hit(amount: float, _from: Vector3, direction: Vector3, _weapon: WeaponData) -> bool:
	if not alive:
		return false
	health -= amount
	for visual: CharacterVisual in [pilot, gunner]:
		visual.flinch()
	if health > 0.0:
		return false
	_die(direction)
	return true


func is_threat() -> bool:
	return is_active()
