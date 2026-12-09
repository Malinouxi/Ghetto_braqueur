class_name CoastGuard
extends Node3D
## Garde-côtes (J7) : une vedette de la police, un pilote et un tireur debout
## à l'arrière. PoliceUnits en met à l'eau quand elle est recherchée en mer (en
## bateau, ou à la nage au large) : la vedette apparaît au large, hors de vue,
## la rejoint et la serre ; à partir de trois étoiles, elle l'éperonne ; à
## partir de deux, son tireur fait feu. Elle ne s'échoue pas : elle sonde le
## fond devant elle et contourne ce qui est trop peu profond. Quand elle est à
## terre, la vedette attend au plus près du rivage ; recherche finie, elle
## repart vers le large (PoliceUnits la retire loin d'elle).

const DATA := preload("res://data/boats/vedette_policia.tres")
## Fond qu'il faut sous la coque (m), sondé à ces distances devant elle (m) :
## loin pour tourner à temps ; dans un bassin étroit, seulement jusqu'à
## NEAR_PROBES m. Le cap est revu toutes les HEADING_EVERY s.
const MIN_DEPTH := 1.8
const PROBES := [8.0, 18.0, 30.0, 45.0, 65.0]
const NEAR_PROBES := 18.0
const HEADING_EVERY := 0.1
## Écarts de cap essayés pour contourner (rad), du plus petit au plus grand ;
## changer de côté en plein contournement coûte SWITCH_COST rad de plus.
const DETOURS := [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.2, -2.2, 2.8, -2.8]
const SWITCH_COST := 1.0
## Elle la serre à cette distance (m) ; à partir de RAM_STARS, elle fonce dessus.
const KEEP_DISTANCE := 12.0
const RAM_STARS := 3
## Elle attend à cette distance du point le plus proche d'elle sur l'eau (m).
const WAIT_DISTANCE := 3.0
## Tir : à partir de SHOOT_STARS, portée (m), entre deux coups (s), précision
## relative (sur un bateau qui tangue).
const SHOOT_STARS := 2
const SHOOT_RANGE := 70.0
const SHOOT_EVERY := Vector2(0.7, 1.3)
const ACCURACY := 0.8
## Elle voit loin sur l'eau (m).
const SIGHT := 110.0
## Bloquée (moteur lancé, presque arrêtée) plus que ça (s) : marche arrière.
const STUCK_TIME := 2.5
const REVERSE_TIME := 1.6

var units: PoliceUnits
var boat: Boat
## Elle la voit (PoliceUnits._update_sight).
var sees := false
## Recherche finie : elle repart au large.
var leaving := false
## Coulée (PoliceUnits l'a comptée).
var downed := false
var pilot: CharacterVisual
var gunner: CharacterVisual

var _rng := RandomNumberGenerator.new()
var _shoot_cd := 1.5
var _shore_goal := Vector3.INF
var _goal_timer := 0.0
var _stuck := 0.0
var _reverse := 0.0
var _heading := Vector3.ZERO
var _heading_timer := 0.0
## Côté du contournement en cours (-1, 1 ; 0 : la voie est libre).
var _side := 0.0


## Met la vedette à l'eau en `xform` (à la flottaison), équipage à bord.
func setup(new_units: PoliceUnits, xform: Transform3D) -> void:
	units = new_units
	name = "GardeCotes"
	_rng.randomize()
	boat = Boat.create_boat(DATA)
	boat.transform = xform
	add_child(boat)
	boat.set_driver(self)
	boat.set_siren(true)
	var look := units.cop_look()
	pilot = _crew(look, TrafficCar.seat_position(DATA, look.height), TrafficCar.seated_pose(DATA))
	gunner = _crew(units.cop_look(), BoatModel.gunner_spot(DATA), CharacterVisual.Pose.NONE)


func _crew(look: CharacterLook, at: Vector3, pose: CharacterVisual.Pose) -> CharacterVisual:
	var visual := CharacterVisual.new()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = 90.0
	boat.seat_parent().add_child(visual)
	visual.setup(look)
	visual.set_pose(pose, true)
	visual.position = at
	return visual


## La vedette est encore là et en état de naviguer.
func is_active() -> bool:
	return is_instance_valid(boat) and not boat.is_wrecked() and not leaving


func _physics_process(delta: float) -> void:
	if units == null or not is_instance_valid(boat):
		return
	if boat.is_wrecked():
		boat.input_throttle = 0.0
		boat.input_brake = 0.0
		sees = false
		return
	var her := units.heroine_position()
	_steer(_goal(her, delta), delta)
	_aim_and_shoot(her, delta)


## Où aller : sur elle en mer (un peu devant, là où elle va), au plus près du
## rivage quand elle est à terre, vers le large quand c'est fini.
func _goal(her: Vector3, delta: float) -> Vector3:
	var pos := boat.global_position
	if leaving:
		var away := Vector3(pos.x - her.x, 0.0, pos.z - her.z)
		if away.length_squared() < 1.0:
			away = -boat.global_basis.z
		return pos + away.normalized() * 120.0
	if units.heroine_at_sea():
		return her + units.heroine_velocity() * 0.8
	_goal_timer -= delta
	if _goal_timer <= 0.0 or _shore_goal == Vector3.INF:
		_goal_timer = 1.0
		_shore_goal = water_near(her, pos)
	return _shore_goal


## Le point d'eau assez profonde le plus proche de `target` en allant vers
## `from` (pas de 4 m) ; `from` s'il n'y en a pas.
static func water_near(target: Vector3, from: Vector3) -> Vector3:
	var flat := Vector3(from.x - target.x, 0.0, from.z - target.z)
	var length := flat.length()
	if length < 0.5:
		return from
	var dir := flat / length
	var s := 0.0
	while s < length:
		var p := target + dir * s
		if Sea.depth_at(p.x, p.z) > MIN_DEPTH + 1.0:
			p.y = Sea.height_at(p.x, p.z)
			return p
		s += 4.0
	return from


## Barre et gaz vers `goal`, en contournant les hauts-fonds.
func _steer(goal: Vector3, delta: float) -> void:
	var xf := boat.global_transform
	var pos := xf.origin
	var forward := Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized()
	var to := Vector3(goal.x - pos.x, 0.0, goal.z - pos.z)
	var dist := to.length()
	var at_sea := units.heroine_at_sea()
	var stop_at := WAIT_DISTANCE
	if leaving:
		stop_at = 0.0
	elif at_sea:
		stop_at = 0.0 if GameState.wanted.stars >= RAM_STARS else KEEP_DISTANCE
	if _reverse > 0.0:
		_reverse -= delta
		boat.input_throttle = 0.0
		boat.input_brake = 1.0
		boat.input_steer = 0.0
		return
	_heading_timer -= delta
	if _heading_timer <= 0.0 or _heading == Vector3.ZERO:
		_heading_timer = HEADING_EVERY
		var wanted := to / dist if dist > 0.5 else forward
		if Sea.depth_at(pos.x, pos.z) < MIN_DEPTH:
			# Déjà sur un haut-fond : vers l'eau la plus profonde.
			_heading = deepest_heading(pos, wanted)
		else:
			_heading = clear_heading(pos, wanted, dist, INF, _side)
			if _heading == Vector3.ZERO:
				_heading = clear_heading(pos, wanted, dist, NEAR_PROBES, _side)
		var offset := wanted.signed_angle_to(_heading, Vector3.UP) if _heading != Vector3.ZERO else 0.0
		_side = signf(offset) if absf(offset) > 0.1 else 0.0
	var dir := _heading
	if dir == Vector3.ZERO:
		_reverse = REVERSE_TIME
		return
	var angle := forward.signed_angle_to(dir, Vector3.UP)
	boat.input_steer = clampf(-angle * 2.0, -1.0, 1.0)
	var top := DATA.top_speed_kmh / 3.6
	var target_speed := clampf((dist - stop_at) * 0.5, 0.0, top)
	if at_sea and not leaving and dist > stop_at:
		# Au moins aussi vite qu'elle, pour ne pas la lâcher.
		target_speed = maxf(target_speed, minf(units.heroine_velocity().length() * 1.1, top))
	# Un grand virage : on ralentit pour le prendre.
	target_speed *= clampf(1.0 - absf(angle) / 1.6, 0.3, 1.0)
	var v := boat.linear_velocity.dot(forward)
	var error := target_speed - v
	boat.input_throttle = clampf(error * 0.35, 0.0, 1.0) if target_speed > 0.3 else 0.0
	boat.input_brake = clampf(-error * 0.25, 0.0, 1.0) if v > 1.0 else 0.0
	if absf(angle) > 1.2:
		boat.input_throttle = minf(boat.input_throttle, 0.45)
	# Le moteur tourne mais elle n'avance pas : coincée contre quelque chose.
	if boat.input_throttle > 0.3 and absf(v) < 0.6:
		_stuck += delta
		if _stuck > STUCK_TIME:
			_stuck = 0.0
			_reverse = REVERSE_TIME
	else:
		_stuck = maxf(_stuck - delta, 0.0)


## Le cap le plus proche de `wanted` (à plat, longueur 1) où le fond suffit
## sur les sondes devant elle (sans sonder au-delà du but, à `reach` m, ni
## au-delà de `max_probe` m) ; Vector3.ZERO si tout est bouché.
## `side` : le côté du contournement en cours (on y reste tant qu'il passe).
static func clear_heading(pos: Vector3, wanted: Vector3, reach := INF, max_probe := INF, side := 0.0) -> Vector3:
	var best := Vector3.ZERO
	var best_score := INF
	for offset: float in DETOURS:
		var score := absf(offset)
		if side != 0.0 and offset != 0.0 and signf(offset) != side:
			score += SWITCH_COST
		if score >= best_score:
			continue
		var dir := wanted.rotated(Vector3.UP, offset)
		var clear := true
		for d: float in PROBES:
			if d > PROBES[0] and (d > reach + 6.0 or d > max_probe):
				break
			var p := pos + dir * d
			if Sea.depth_at(p.x, p.z) < MIN_DEPTH:
				clear = false
				break
		if clear:
			best = dir
			best_score = score
	return best


## Sur un haut-fond : le cap (parmi douze) où l'eau est la plus profonde à
## 12 m, vers `wanted` à profondeur égale.
static func deepest_heading(pos: Vector3, wanted: Vector3) -> Vector3:
	var best := wanted
	var best_depth := -INF
	for i in 12:
		var dir := wanted.rotated(Vector3.UP, TAU * float(i) / 12.0)
		var p := pos + dir * 12.0
		var depth := Sea.depth_at(p.x, p.z) - 0.05 * float(mini(i, 12 - i))
		if depth > best_depth:
			best_depth = depth
			best = dir
	return best


## Le tireur se tourne vers elle, vise quand il la voit, et tire à partir de
## deux étoiles.
func _aim_and_shoot(her: Vector3, delta: float) -> void:
	_shoot_cd -= delta
	var stars := GameState.wanted.stars
	var aiming := sees and stars >= SHOOT_STARS and not leaving
	var wanted_pose := CharacterVisual.Pose.AIM_TWO if aiming else CharacterVisual.Pose.NONE
	if gunner.get_target_pose() != wanted_pose:
		gunner.set_pose(wanted_pose, true)
	var local := boat.global_transform.affine_inverse() * her
	gunner.rotation.y = atan2(-local.x, -local.z)
	if not aiming or _shoot_cd > 0.0:
		return
	var muzzle := muzzle()
	if muzzle.distance_to(her) > SHOOT_RANGE:
		return
	_shoot_cd = _rng.randf_range(SHOOT_EVERY.x, SHOOT_EVERY.y)
	units.fire_at(muzzle, units.heroine_chest(), self, SHOOT_RANGE, ACCURACY, boat)


## Bout du fusil du tireur.
func muzzle() -> Vector3:
	return gunner.global_position + Vector3.UP * 1.35 + gunner.global_basis * Vector3(0.0, 0.0, -0.6)


## Les yeux de l'équipage (PoliceUnits._update_sight).
func eye() -> Vector3:
	return boat.global_position + Vector3.UP * 2.0
