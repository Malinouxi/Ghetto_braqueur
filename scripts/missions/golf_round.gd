class_name GolfRound
extends Node3D
## La partie avec Don Fortuna (Acte 4, 3/6) : il roule de trou en trou dans sa
## voiturette rose (sur rails : le parcours n'est pas une route), son garde du
## corps à côté. À chaque green il descend et joue (trop court : le garde du
## corps arrange ça), puis attend qu'elle joue la sienne (balle rose) : une
## jauge, un bouton, la balle roule. Au dernier trou il ne joue pas, il
## téléphone. Après `leave()`, il file et disparaît.
## Avancée par StepGolf ; les répliques et le bouton viennent de l'étape.

signal ball_done(holed: bool)

enum State { RIDE, WALK, HIS_SHOT, HIS_BALL, HER_TURN, HER_SWING, HER_BALL, TALK, BACK, CALL, OVER, LEAVING }

const DATA := preload("res://data/vehicles/birdie_royal.tres")
const PINK := Color(1.0, 0.5, 0.72)
const SPEED := 7.0
const LEAVE_SPEED := 9.0
## Il l'attend si elle est plus loin que ça derrière lui (m).
const LEASH := 45.0
const WALK_SPEED := 1.7
const SWING_TIME := 0.55
const ROLL_TIME := 1.7
## Le putt : puissance 1 = tant de mètres ; rentre de `SHORT` avant le trou à
## `LONG` derrière (elle tape un peu fort : ça rentre quand même).
const MAX_ROLL := 12.0
const SHORT := 0.35
const LONG := 1.5
## Allers simples de la jauge par seconde.
const GAUGE_SPEED := 0.7
## Assez près de sa balle pour jouer (m).
const REACH := 2.4
## La partie est finie : retiré loin d'elle (m), ou au bout de tant de secondes.
const GONE := 90.0
const LEAVE_TIME := 40.0

var map: IslandMap
var player: Player
var holes: Array = []
## Trou joué (0 pour le n° 1).
var hole := 0
var state := State.RIDE
var cart: Vehicle
var don: GolfDon
var guard: CharacterVisual
var score := 0
## Il a pris un coup (de fer, de pare-chocs, de feu).
var offended := false
## La partie s'arrête (elle est recherchée).
var paused := false

## Où est sa voiturette (la physique peut annuler un déplacement fait entre
## deux de ses images : on ne relit pas le corps).
var _at := Vector2.ZERO
var _path := PackedVector2Array()
var _index := 0
var _speed := 0.0
var _timer := 0.0
var _gauge := 0.0
var _heading := 0.0
var _park := Vector3.ZERO
var _his_ball: MeshInstance3D
var _her_ball: MeshInstance3D
var _roll_from := Vector3.ZERO
var _roll_to := Vector3.ZERO
var _holed := false
var _club: MeshInstance3D

static var _balls := {}


static func create(on: IslandMap, who: Player, count: int, from: Vector3) -> GolfRound:
	var r := GolfRound.new()
	r.name = "PartieDeGolf"
	r.map = on
	r.player = who
	r.holes = (on.golf["holes"] as Array).slice(0, count)
	r._park = from
	return r


func _ready() -> void:
	cart = Vehicle.create(DATA)
	cart.name = "VoituretteDuDon"
	cart.paint = PINK
	cart.set_meta(&"mission_locked", true)
	add_child(cart)
	don = GolfDon.new()
	don.name = "DonFortuna"
	add_child(don)
	don.game = self
	guard = CharacterVisual.new()
	guard.visibility_range_end = 140.0
	cart.seat_parent().add_child(guard)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1985
	guard.setup(SiteGuards.guard_look(rng, &"securite"))
	guard.set_pose(CharacterVisual.Pose.DRIVE, true)
	var seat := TrafficCar.seat_position(DATA, guard.look.height)
	guard.position = Vector3(absf(seat.x), seat.y, seat.z)
	_club = MeshInstance3D.new()
	_club.mesh = WeaponModel.mesh(&"fer_7")
	_club.visible = false
	don.visual.add_child(_club)
	_his_ball = _ball(Color(0.97, 0.97, 0.95))
	_her_ball = _ball(PINK)
	cart.set_driver(self)
	cart.set_on_rails(true)
	_sit()
	_plan()
	_place_cart(_path[0], _path[1] - _path[0], 0.0)


func _ball(color: Color) -> MeshInstance3D:
	if not _balls.has(color):
		var kit := MeshKit.new()
		# Trois fois trop grosse : sinon on ne la voit pas sur un téléphone.
		kit.add_cylinder(0.05, 0.1, 0.07, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.035, 0)), color)
		kit.add_cylinder(0.1, 0.05, 0.07, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.105, 0)), color)
		_balls[color] = kit.commit(MeshKit.vertex_color_material(0.4))
	var b := MeshInstance3D.new()
	b.mesh = _balls[color]
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.visible = false
	add_child(b)
	return b


func on_ground(p: Vector2) -> Vector3:
	return Vector3(p.x, map.walk_height_at(p.x, p.y), p.y)


# --- Le parcours --------------------------------------------------------------------

static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Où il se gare au bord du green `h` : du côté du départ, hors des bunkers.
static func parking(h: Dictionary) -> Vector2:
	var green := flat(h["green"])
	var back := (flat(h["tee"]) - green).normalized()
	var best := Vector2.ZERO
	var best_gap := -INF
	for turn: float in [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4]:
		var at := green + back.rotated(turn) * (GolfCourse.GREEN_RADIUS + GolfCourse.FRINGE + 1.0)
		var gap := INF
		for bunker: Dictionary in h["bunkers"]:
			gap = minf(gap, at.distance_to(flat(bunker["position"])) - (bunker["size"] as Vector2).x)
		gap = minf(gap, 3.0) - absf(turn)
		if gap > best_gap:
			best_gap = gap
			best = at
	return best


## Itinéraire de `from` au green `h` : par le côté du départ, le fairway.
## Plusieurs détours essayés, on garde celui qui touche le moins de choses
## (`hits(chemin) -> int`).
static func route(from: Vector2, h: Dictionary, hits: Callable) -> PackedVector2Array:
	var tee := flat(h["tee"])
	var fairway: Array = h["fairway"]
	var dir := ((fairway[1] as Vector2) - (fairway[0] as Vector2)).normalized()
	var side := Vector2(-dir.y, dir.x)
	var stop := parking(h)
	var best := PackedVector2Array()
	var best_hits := 1 << 30
	for detour: float in [0.0, 9.0, -9.0, 18.0, -18.0]:
		for hand: float in [1.0, -1.0]:
			var beside := tee + side * hand * 8.0
			var leg := (beside - from)
			var bend := from + leg * 0.5 + Vector2(-leg.y, leg.x).normalized() * detour
			var line := smooth(PackedVector2Array([from, bend, beside, (fairway[0] as Vector2) + side * hand * 2.0,
					(fairway[1] as Vector2) - dir * 10.0, stop]))
			var n: int = hits.call(line)
			if n < best_hits:
				best_hits = n
				best = line
			if best_hits == 0:
				return best
	return best


## Coins arrondis (Chaikin), sans bouger les bouts.
static func smooth(points: PackedVector2Array) -> PackedVector2Array:
	var line := points
	for turn in 3:
		var out := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			out.append(line[i].lerp(line[i + 1], 0.25))
			out.append(line[i].lerp(line[i + 1], 0.75))
		out.append(line[line.size() - 1])
		line = out
	return line


## Combien de tronçons du chemin traversent un arbre, un banc, un mur.
func _count_hits(line: PackedVector2Array) -> int:
	if not is_inside_tree():
		return 0
	var space := get_world_3d().direct_space_state
	var n := 0
	for i in line.size() - 1:
		var along := line[i + 1] - line[i]
		if along.length_squared() < 0.0001:
			continue
		var out := Vector2(-along.y, along.x).normalized() * 0.7
		for k: float in [-1.0, 0.0, 1.0]:
			var q := PhysicsRayQueryParameters3D.create(on_ground(line[i] + out * k) + Vector3.UP * 0.7,
					on_ground(line[i + 1] + out * k) + Vector3.UP * 0.7, 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.6:
				n += 1
				break
	return n


func _plan() -> void:
	_path = route(flat(_park), holes[hole], _count_hits)
	_index = 1


func is_last() -> bool:
	return hole >= holes.size() - 1


# --- Les balles ---------------------------------------------------------------------

func _flag() -> Vector2:
	return flat(holes[hole]["flag"])


## De la balle au trou (m) : de plus en plus loin.
func her_distance() -> float:
	return 4.0 + hole * 0.9


## Une balle à `distance` du drapeau, tournée de `turn` par rapport à l'axe du
## trou, ramenée sur le green.
func _on_green(distance: float, turn: float) -> Vector2:
	var green := flat(holes[hole]["green"])
	var inward := green - _flag()
	var dir := inward.normalized() if inward.length() > 0.5 else (flat(holes[hole]["tee"]) - green).normalized()
	return _flag() + dir.rotated(turn) * distance


func her_ball_at() -> Vector3:
	return on_ground(_on_green(her_distance(), 0.5))


## Où elle se tient pour jouer : derrière la balle, face au trou.
func can_putt() -> bool:
	if state != State.HER_TURN or player == null or player.vehicle or player.is_down():
		return false
	return flat(player.global_position).distance_to(flat(_her_ball.global_position)) < REACH


## La jauge va et vient : 0 à 1.
func power() -> float:
	return pingpong(_gauge * GAUGE_SPEED, 1.0)


## Ce qu'il faut viser (bornes de puissance).
static func sweet_spot(distance: float) -> Vector2:
	return Vector2(distance - SHORT, distance + LONG) / MAX_ROLL


static func is_holed(force: float, distance: float) -> bool:
	var zone := sweet_spot(distance)
	return force >= zone.x and force <= zone.y


## Elle joue, avec la puissance de la jauge.
func putt() -> void:
	if not can_putt():
		return
	var d := her_distance()
	_holed = is_holed(power(), d)
	_roll_from = _her_ball.global_position
	var aim := (_flag() - flat(_roll_from)).normalized()
	_roll_to = on_ground(_flag()) if _holed else on_ground(flat(_roll_from) + aim * maxf(power() * MAX_ROLL, 0.4))
	state = State.HER_SWING
	_timer = SWING_TIME * 0.5
	if player.visual:
		player.model.global_rotation.y = atan2(-aim.x, -aim.y)
	if player.combat:
		player.combat.swing()


func _roll(ball: MeshInstance3D, t: float) -> void:
	# Vite puis de plus en plus lentement.
	var k := 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 2.0)
	ball.global_position = on_ground(flat(_roll_from).lerp(flat(_roll_to), k)) + Vector3.UP * 0.03
	ball.rotation.x = k * 30.0


# --- Une image ----------------------------------------------------------------------

func advance(delta: float, talking: bool) -> void:
	_club.visible = don.standing and don.visual.hand_known() and state != State.CALL
	if _club.visible:
		_club.transform = don.visual.hand()
	_check_ram()
	match state:
		State.RIDE:
			var her := player.vehicle.global_position if player.vehicle else player.global_position
			var wait := paused or flat(her).distance_to(flat(cart.global_position)) > LEASH
			if _drive(delta, 0.0 if wait else SPEED):
				_park = cart.global_position
				_stand_up()
				state = State.WALK
				_his_ball.visible = not is_last()
				_her_ball.visible = not is_last()
				_his_ball.global_position = on_ground(_on_green(4.5, -0.6)) + Vector3.UP * 0.03
				_her_ball.global_position = her_ball_at() + Vector3.UP * 0.03
		State.WALK:
			if _walk(_stance(), delta):
				_face(_flag())
				state = State.CALL if is_last() else State.HIS_SHOT
				_timer = 0.9
				if is_last():
					don.visual.set_pose(CharacterVisual.Pose.PHONE)
		State.HIS_SHOT:
			_timer -= delta
			don.visual.animate(delta, 0.0)
			if _timer <= 0.0:
				don.visual.set_pose(CharacterVisual.Pose.SWING)
				don.visual.strike(SWING_TIME)
				_roll_from = _his_ball.global_position
				# Trop court d'un bon mètre, comme toujours.
				_roll_to = on_ground(_flag().lerp(flat(_roll_from), 0.25))
				_timer = 0.0
				state = State.HIS_BALL
		State.HIS_BALL:
			_timer += delta
			don.visual.animate(delta, 0.0)
			_roll(_his_ball, (_timer - SWING_TIME * 0.5) / ROLL_TIME)
			if _timer > ROLL_TIME + 0.4:
				don.visual.set_pose(CharacterVisual.Pose.NONE)
				_gauge = 0.0
				state = State.HER_TURN
		State.HER_TURN:
			don.visual.animate(delta, 0.0)
			_face(flat(player.global_position))
			# La jauge ne bouge que quand elle est prête.
			_gauge = _gauge + delta if can_putt() else 0.0
		State.HER_SWING:
			_timer -= delta
			don.visual.animate(delta, 0.0)
			if _timer <= 0.0:
				_timer = 0.0
				state = State.HER_BALL
				SoundKit.ui(&"crac", -14.0)
		State.HER_BALL:
			_timer += delta
			don.visual.animate(delta, 0.0)
			_roll(_her_ball, _timer / ROLL_TIME)
			if _timer >= ROLL_TIME:
				_her_ball.visible = not _holed
				score += int(_holed)
				state = State.TALK
				don.visual.set_pose(CharacterVisual.Pose.TALK)
				ball_done.emit(_holed)
		State.TALK:
			don.visual.animate(delta, 0.0)
			if not talking:
				don.visual.set_pose(CharacterVisual.Pose.NONE)
				state = State.BACK
		State.BACK:
			if _walk(flat(_park), delta, 1.6):
				_next_hole()
		State.CALL:
			don.visual.animate(delta, 0.0)


func _next_hole() -> void:
	_sit()
	_his_ball.visible = false
	_her_ball.visible = false
	hole += 1
	_plan()
	state = State.RIDE


## La partie est finie : il file (il a un rôti au four), et on ne le revoit plus.
func leave() -> void:
	if state == State.LEAVING:
		return
	state = State.LEAVING
	_timer = 0.0
	_sit()
	_his_ball.visible = false
	_her_ball.visible = false
	_club.visible = false
	var out := (flat(cart.global_position) - flat(player.global_position)).normalized() if player else Vector2.UP
	if out.length_squared() < 0.1:
		out = Vector2.UP
	var here := flat(cart.global_position)
	var best := here + out * 160.0
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var goal := here + out.rotated(turn) * 160.0
		if _count_hits(smooth(PackedVector2Array([here, here.lerp(goal, 0.5), goal]))) == 0 \
				and map.coast_distance_at(goal.x, goal.y) > 5.0:
			best = goal
			break
	_path = smooth(PackedVector2Array([here, here + _forward() * 6.0, here.lerp(best, 0.5), best]))
	_index = 1


func _physics_process(delta: float) -> void:
	if state != State.LEAVING:
		return
	_timer += delta
	var arrived := _drive(delta, LEAVE_SPEED)
	var her := player.global_position if player else Vector3.INF
	if arrived or _timer > LEAVE_TIME or her.distance_to(cart.global_position) > GONE:
		queue_free()


# --- Sa voiturette ------------------------------------------------------------------

func _forward() -> Vector2:
	return Vector2(-sin(_heading), -cos(_heading))


## Avance le long du chemin ; vrai au bout.
func _drive(delta: float, wanted: float) -> bool:
	var at := _at
	var left := at.distance_to(_path[mini(_index, _path.size() - 1)])
	for i in range(_index, _path.size() - 1):
		left += _path[i].distance_to(_path[i + 1])
	# Il freine pour s'arrêter au bout.
	_speed = move_toward(_speed, minf(wanted, sqrt(2.0 * 1.6 * maxf(left, 0.0)) + 0.3), delta * 2.2)
	var step := _speed * delta
	while _index < _path.size():
		var d := at.distance_to(_path[_index])
		if d > step:
			at = at.move_toward(_path[_index], step)
			break
		step -= d
		at = _path[_index]
		_index += 1
	var arrived := _index >= _path.size()
	var ahead := _path[mini(_index, _path.size() - 1)] - at
	if arrived or ahead.length_squared() < 0.0001:
		ahead = _forward()
	var before := _heading
	_heading = lerp_angle(_heading, atan2(-ahead.x, -ahead.y), 1.0 - exp(-5.0 * delta))
	_place_cart(at, _forward(), clampf(angle_difference(before, _heading) * 12.0, -0.5, 0.5))
	if arrived:
		_speed = 0.0
	don.visual.animate(delta, 0.0)
	guard.animate(delta, 0.0)
	return arrived


## Posée sur le terrain, penchée comme lui.
func _place_cart(at: Vector2, dir: Vector2, steer: float) -> void:
	dir = dir.normalized()
	_at = at
	_heading = atan2(-dir.x, -dir.y)
	var half := DATA.wheelbase * 0.5
	var side := Vector2(-dir.y, dir.x) * DATA.track_width * 0.5
	var forward := (on_ground(at + dir * half) - on_ground(at - dir * half)).normalized()
	var right := (on_ground(at + side) - on_ground(at - side)).normalized()
	var up := right.cross(forward).normalized()
	var origin := on_ground(at) - up * cart.rest_compression()
	cart.rail_move(Transform3D(Basis(right, up, -forward).orthonormalized(), origin), _speed, steer)


# --- Le Don à pied ------------------------------------------------------------------

## Où il se tient : à côté de sa balle, loin de la sienne à elle.
func _stance() -> Vector2:
	if is_last():
		return _on_green(3.5, -0.6)
	var ball := _on_green(4.5, -0.6)
	var aim := (_flag() - ball).normalized()
	return ball - aim * 0.55 - Vector2(-aim.y, aim.x) * 0.25


func _sit() -> void:
	don.standing = false
	don.visual.reparent(cart.seat_parent(), false)
	don.visual.rotation = Vector3.ZERO
	don.visual.position = TrafficCar.seat_position(DATA, don.visual.look.height)
	don.visual.set_pose(CharacterVisual.Pose.DRIVE, true)


func _stand_up() -> void:
	don.standing = true
	don.visual.reparent(don, false)
	don.visual.transform = Transform3D(Basis.from_scale(Vector3.ONE * don.visual.look.height), Vector3.ZERO)
	don.visual.set_pose(CharacterVisual.Pose.NONE, true)
	don.global_position = on_ground(flat(cart.global_position - cart.global_basis.x * 1.3))


## Un pas vers `goal` ; vrai une fois arrivé.
func _walk(goal: Vector2, delta: float, near := 0.15) -> bool:
	var at := flat(don.global_position)
	if at.distance_to(goal) <= near:
		don.visual.animate(delta, 0.0)
		return true
	_face(goal)
	don.global_position = on_ground(at.move_toward(goal, WALK_SPEED * delta))
	don.visual.animate(delta, WALK_SPEED)
	return false


func _face(at: Vector2) -> void:
	var to := at - flat(don.global_position)
	if to.length_squared() > 0.01:
		don.rotation.y = lerp_angle(don.rotation.y, atan2(-to.x, -to.y), 0.15)


## Elle lui roule dessus (ou dans sa voiturette, fort).
func _check_ram() -> void:
	if player == null or player.vehicle == null:
		return
	var v := player.vehicle
	var gap := flat(v.global_position).distance_to(flat(don.global_position if don.standing else cart.global_position))
	if don.standing and gap < 1.6 and absf(v.speed) > 2.0:
		offended = true


## Le Don, cible du combat : le toucher, c'est la fin de la partie.
class GolfDon extends Node3D:
	var game: GolfRound
	var visual: CharacterVisual
	var standing := false

	func _init() -> void:
		visual = CharacterVisual.new()
		visual.visibility_range_end = 140.0
		add_child(visual)

	func _ready() -> void:
		visual.setup(MissionCatalog.look(&"fortuna"))
		add_to_group(Combat.TARGET_GROUP)

	func _where() -> Vector3:
		return global_position if standing or game == null else game.cart.global_position

	## Jamais visé d'office.
	func is_target_valid() -> bool:
		return false

	func can_take_hit() -> bool:
		return game != null and game.state != GolfRound.State.LEAVING

	func aim_point() -> Vector3:
		return _where() + Vector3.UP * 1.2

	func hit_capsule() -> Array:
		return [_where() + Vector3.UP * 0.3, _where() + Vector3.UP * 1.6, 0.35]

	func take_hit(_amount: float, _from: Vector3, _direction: Vector3, _weapon: WeaponData) -> bool:
		game.offended = true
		visual.flinch()
		return false

	func is_threat() -> bool:
		return false
