class_name StuntScore
extends Node
## Score de cascades (Bitume 1/6) : au volant (voiture, moto, quad), les
## figures s'enchaînent en combo et se paient en dollars.
##
## Figures continues (drift, vol plané, deux roues, contresens) : des points
## tant qu'elles durent. Figures d'un coup (frôlé, entre deux flics, barrage
## forcé, tonneau, atterrissage) : des points d'un coup. Chaque nouvelle figure
## fait monter le multiplicateur (×1 à ×5) si elle vient moins de CHAIN_TIME s
## après la précédente ; sinon le combo est encaissé : points × multiplicateur,
## 1 $ pour POINTS_PER_DOLLAR points, au plus MAX_PAYOUT. Un choc casse tout
## (rien n'est payé). En mission, les points comptent (record) sans rien payer.
## Record : GameState.flags["record_cascade"].

signal changed
## Combo encaissé : total (points × multiplicateur), dollars versés, record battu.
signal cashed(total: int, dollars: int, record: bool)
## Combo cassé par un choc : total perdu.
signal broken(total: int)

const DRIFT := &"drift"
const AIR := &"air"
const TWO_WHEELS := &"deux_roues"
const WRONG_WAY := &"contresens"
const NEAR_MISS := &"frole"
const COPS := &"flics"
const ROADBLOCK := &"barrage"
const ROLL := &"tonneau"
const LANDING := &"atterrissage"
const NITRO := &"nitro"
const NAMES := {
	DRIFT: "DRIFT", AIR: "VOL PLANÉ", TWO_WHEELS: "DEUX ROUES", WRONG_WAY: "CONTRESENS",
	NEAR_MISS: "FRÔLÉ !", COPS: "ENTRE DEUX FLICS", ROADBLOCK: "BARRAGE FORCÉ",
	ROLL: "TONNEAU", LANDING: "ATTERRISSAGE PARFAIT", NITRO: "NITRO !",
}

## Encaissé tant de secondes après la dernière figure.
const CHAIN_TIME := 2.5
const MAX_MULTIPLIER := 5
const POINTS_PER_DOLLAR := 10
const MAX_PAYOUT := 1500
## En dessous (points × multiplicateur), le combo s'efface sans rien payer.
const MIN_TOTAL := 100
## Un choc plus fort que ça (variation de vitesse à plat, m/s) casse le combo.
const CRASH_FROM := 5.0
const RECORD_FLAG := "record_cascade"

## Drift : vitesse (m/s, 40 km/h), angle entre le cap et la vitesse ; points
## par seconde à REF_ANGLE (plus si l'angle est plus grand, jusqu'à ×2).
const DRIFT_SPEED := 11.1
const DRIFT_ANGLE := deg_to_rad(20.0)
const DRIFT_REF_ANGLE := deg_to_rad(30.0)
const DRIFT_RATE := 100.0
## Vol plané : toutes les roues en l'air plus de AIR_MIN s ; atterrissage sur
## ses roues : AIR_BONUS × les points du vol en plus.
const AIR_MIN := 0.6
const AIR_RATE := 50.0
const AIR_BONUS := 0.5
## Deux roues : une voiture sur les deux roues d'un même côté, penchée de plus
## de TWO_WHEELS_TILT, depuis plus de TWO_WHEELS_MIN s.
const TWO_WHEELS_MIN := 1.0
const TWO_WHEELS_TILT := deg_to_rad(12.0)
const TWO_WHEELS_RATE := 40.0
## Contresens : sur la mauvaise moitié d'une avenue, d'une route ou d'une rue,
## à plus de WRONG_WAY_MARGIN de l'axe, au-dessus de 60 km/h, depuis plus de
## WRONG_WAY_MIN s.
const WRONG_WAY_SPEED := 16.7
const WRONG_WAY_MARGIN := 1.0
const WRONG_WAY_MIN := 0.5
const WRONG_WAY_RATE := 15.0
const WRONG_WAY_ROADS: Array[StringName] = [&"avenue", &"route", &"rue"]
## Frôlé : une voiture de la circulation passe à moins de NEAR_GAP (entre les
## flancs), vitesse relative au-dessus de NEAR_SPEED (50 km/h), sans choc.
const NEAR_GAP := 1.2
const NEAR_SPEED := 13.9
const NEAR_POINTS := 100.0
## Même voiture : pas deux fois de suite avant tant de secondes.
const NEAR_COOLDOWN := 3.0
## On ne regarde que les voitures à moins de tant (m).
const NEAR_RANGE := 12.0
## Entre deux flics : deux voitures de police de part et d'autre, centres à
## moins de COPS_SPAN l'un de l'autre, elle au-dessus de 40 km/h.
const COPS_SPAN := 6.5
const COPS_POINTS := 300.0
const MOVING_SPEED := 11.1
## Barrage forcé : passer à moins de tant (m) du centre d'un barrage, vite.
const ROADBLOCK_RADIUS := 5.0
const ROADBLOCK_POINTS := 500.0
## Caméra de saut (Bitume 2/6) : à partir de tant de secondes en l'air, la
## caméra passe de côté jusqu'à STUNT_CAM_AFTER s après l'atterrissage.
const STUNT_CAM_AIR := 1.0
const STUNT_CAM_AFTER := 0.5
## Barrage forcé : ralenti (vitesse du temps, secondes réelles).
const ROADBLOCK_SLOW := 0.4
const ROADBLOCK_SLOW_TIME := 0.8
## Tonneau : un tour sur le côté (presque) et retombée sur ses roues.
const ROLL_TURN := TAU * 0.85
const ROLL_POINTS := 400.0
## Une figure faite sous nitro (Bitume 4/6) : bonus, une fois par charge.
const NITRO_POINTS := 200.0

var traffic: Traffic
var police: Police
var missions: Missions
## Caméra de l'héroïne (caméra de saut), ou null.
var camera: CameraRig

## Combo en cours : points (sans le multiplicateur) et multiplicateur (0 : pas
## de combo).
var points := 0.0
var multiplier := 0
## Secondes avant l'encaissement (compte à rebours quand plus rien ne dure).
var chain_left := 0.0
## Dernière figure qui a fait monter le combo (affichage).
var last_figure: StringName = &""
## Figures continues en cours.
var live: Array[StringName] = []

var _vehicle: Vehicle
var _air_time := 0.0
var _air_points := 0.0
var _two_wheels_time := 0.0
var _wrong_way_time := 0.0
## Charge du nitro qui a déjà donné son bonus (`Nitro.shots`).
var _nitro_shot := -1
var _roll := 0.0
## Frôlés en attente (id de la voiture → numéro du choc au début du passage)
## et dates des derniers frôlés.
var _passes := {}
var _near_done := {}
## Paires de policiers et barrages déjà comptés (clé → date).
var _seen := {}
## Augmente à chaque choc : un frôlé commencé avant ne compte pas.
var _crash_serial := 0
var _clock := 0.0


func _exit_tree() -> void:
	_watch(null)


func _physics_process(delta: float) -> void:
	_clock += delta
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var v: Vehicle = player.vehicle if player else null
	camera = player.camera_rig if player else null
	# Passagère, les cascades sont à Concha.
	if v and (not watches(v) or player.is_passenger()):
		v = null
	if v != _vehicle:
		if _vehicle != null and multiplier > 0:
			cash_in()
		_watch(v)
	if v == null:
		return
	var now: Array[StringName] = []
	_check_drift(v, delta, now)
	_check_air(v, delta, now)
	_check_two_wheels(v, delta, now)
	_check_wrong_way(v, delta, now)
	if traffic:
		_check_traffic(v)
	if police and police.units:
		_check_roadblocks(v)
	set_live(now)
	tick(delta)


## Les cascades se font avec ce qui roule (pas les bateaux, ni ce qui vole).
static func watches(v: Vehicle) -> bool:
	return v != null and not (v is Boat) and not (v is Aircraft) and v.wheels.size() >= 2


func _watch(v: Vehicle) -> void:
	if is_instance_valid(_vehicle) and _vehicle.impacted.is_connected(_on_impact):
		_vehicle.impacted.disconnect(_on_impact)
	_vehicle = v
	_air_time = 0.0
	_air_points = 0.0
	_two_wheels_time = 0.0
	_wrong_way_time = 0.0
	_roll = 0.0
	_passes.clear()
	if v:
		v.impacted.connect(_on_impact)


func _on_impact(change: Vector3) -> void:
	if Vector2(change.x, change.z).length() >= CRASH_FROM:
		crash()


# --- Le combo -------------------------------------------------------------------

## Une figure continue rapporte `amount` points (cette image).
func add_points(figure: StringName, amount: float) -> void:
	if not live.has(figure):
		_bump(figure)
		live.append(figure)
	points += amount
	chain_left = CHAIN_TIME
	changed.emit()


## Une figure d'un coup.
func trick(figure: StringName, amount: float) -> void:
	_bump(figure)
	points += amount
	chain_left = CHAIN_TIME
	changed.emit()


## Les figures continues de cette image : celles qui s'arrêtent sortent de
## `live` (la prochaine fois, elles referont monter le multiplicateur).
func set_live(figures: Array[StringName]) -> void:
	var gone := false
	for f in live.duplicate():
		if not figures.has(f):
			live.erase(f)
			gone = true
	if gone:
		changed.emit()


## Compte à rebours de l'encaissement (rien ne s'écoule tant qu'une figure dure).
func tick(delta: float) -> void:
	if multiplier == 0 or not live.is_empty():
		return
	chain_left -= delta
	if chain_left <= 0.0:
		cash_in()


func _bump(figure: StringName) -> void:
	last_figure = figure
	if multiplier < MAX_MULTIPLIER:
		multiplier += 1
		if multiplier > 1:
			SoundKit.ui(&"cascade", -10.0)
	if figure != NITRO:
		var n := Nitro.of(_vehicle)
		if n and n.is_burning() and n.shots != _nitro_shot:
			_nitro_shot = n.shots
			trick(NITRO, NITRO_POINTS)


## Total du combo en cours (points × multiplicateur).
func total() -> int:
	return int(points) * multiplier


static func dollars_for(total_points: int) -> int:
	if total_points < MIN_TOTAL:
		return 0
	return mini(total_points / POINTS_PER_DOLLAR, MAX_PAYOUT)


static func record() -> int:
	return int(GameState.flags.get(RECORD_FLAG, 0))


## Encaisse le combo : renvoie les dollars versés.
func cash_in() -> int:
	if multiplier == 0:
		return 0
	var sum := total()
	var pay := dollars_for(sum)
	if _in_mission():
		pay = 0
	var beaten := sum >= MIN_TOTAL and sum > record()
	if beaten:
		GameState.flags[RECORD_FLAG] = sum
	if pay > 0:
		GameState.add_money(pay)
		SoundKit.ui(&"caisse", -8.0)
	_reset()
	if sum >= MIN_TOTAL:
		cashed.emit(sum, pay, beaten)
	changed.emit()
	return pay


## Un choc : le combo est perdu.
func crash() -> void:
	_crash_serial += 1
	_passes.clear()
	if multiplier == 0:
		return
	var lost := total()
	_reset()
	broken.emit(lost)
	changed.emit()


func _reset() -> void:
	points = 0.0
	multiplier = 0
	chain_left = 0.0
	live.clear()
	_air_points = 0.0


func _in_mission() -> bool:
	return missions != null and missions.is_running()


# --- Les figures ----------------------------------------------------------------

## Points de drift par seconde (0 : pas de drift).
static func drift_rate(velocity: Vector3, forward: Vector3) -> float:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var ahead := Vector3(forward.x, 0.0, forward.z)
	if flat.length() < DRIFT_SPEED or ahead.length_squared() < 0.0001:
		return 0.0
	# En marche arrière, ça ne compte pas.
	if flat.dot(ahead) <= 0.0:
		return 0.0
	var angle := flat.angle_to(ahead)
	if angle < DRIFT_ANGLE:
		return 0.0
	return DRIFT_RATE * clampf(angle / DRIFT_REF_ANGLE, 0.66, 2.0)


func _check_drift(v: Vehicle, delta: float, now: Array[StringName]) -> void:
	if v.grounded_wheels < 2:
		return
	var rate := drift_rate(v.linear_velocity, -v.global_basis.z)
	if rate > 0.0:
		add_points(DRIFT, rate * delta)
		now.append(DRIFT)


func _check_air(v: Vehicle, delta: float, now: Array[StringName]) -> void:
	var flying := v.grounded_wheels == 0
	var forward := -v.global_basis.z
	if v.grounded_wheels != v.wheels.size():
		_roll += v.angular_velocity.dot(forward) * delta
	if flying:
		_air_time += delta
		if _air_time >= AIR_MIN:
			# Les premières AIR_MIN s comptent aussi.
			var gained := AIR_RATE * (delta if _air_time - delta >= AIR_MIN else _air_time)
			_air_points += gained
			add_points(AIR, gained)
			now.append(AIR)
		if _air_time >= STUNT_CAM_AIR and camera:
			camera.stunt_cam(STUNT_CAM_AFTER)
		return
	var upright := v.global_basis.y.dot(Vector3.UP) > 0.6
	if _air_time >= AIR_MIN and upright and multiplier > 0:
		trick(LANDING, _air_points * AIR_BONUS)
	_air_time = 0.0
	_air_points = 0.0
	if v.grounded_wheels == v.wheels.size():
		if absf(_roll) >= ROLL_TURN and upright:
			trick(ROLL, ROLL_POINTS)
		_roll = 0.0


## Voiture sur les deux roues d'un même côté, penchée ?
static func on_two_wheels(wheels: Array, tilt: float) -> bool:
	if wheels.size() != 4 or tilt < TWO_WHEELS_TILT:
		return false
	var left := 0
	var right := 0
	for w: Vehicle.Wheel in wheels:
		if w.grounded:
			if w.left:
				left += 1
			else:
				right += 1
	return (left == 2 and right == 0) or (right == 2 and left == 0)


func _check_two_wheels(v: Vehicle, delta: float, now: Array[StringName]) -> void:
	if v.data.two_wheels():
		return
	var tilt := absf(asin(clampf(v.global_basis.x.dot(Vector3.UP), -1.0, 1.0)))
	if not on_two_wheels(v.wheels, tilt):
		_two_wheels_time = 0.0
		return
	_two_wheels_time += delta
	if _two_wheels_time >= TWO_WHEELS_MIN:
		add_points(TWO_WHEELS, TWO_WHEELS_RATE * delta)
		now.append(TWO_WHEELS)


## À contresens ? `side` : ce que rend Traffic.lane_side.
static func wrong_way(side: Array, speed: float) -> bool:
	if side.is_empty() or speed < WRONG_WAY_SPEED:
		return false
	return WRONG_WAY_ROADS.has(side[0]) and float(side[1]) < -WRONG_WAY_MARGIN


func _check_wrong_way(v: Vehicle, delta: float, now: Array[StringName]) -> void:
	if traffic == null or v.grounded_wheels == 0:
		_wrong_way_time = 0.0
		return
	var velocity := v.linear_velocity
	if not wrong_way(traffic.lane_side(v.global_position, velocity), Vector2(velocity.x, velocity.z).length()):
		_wrong_way_time = 0.0
		return
	_wrong_way_time += delta
	if _wrong_way_time >= WRONG_WAY_MIN:
		add_points(WRONG_WAY, WRONG_WAY_RATE * delta)
		now.append(WRONG_WAY)


## Passage le long d'une voiture : `alongside` (les deux se recouvrent dans le
## sens de la longueur), `gap` entre les flancs (m), vitesse relative (m/s).
## Le frôlé compte quand le passage finit sans choc.
func track_pass(id: int, alongside: bool, gap: float, relative_speed: float) -> void:
	if alongside:
		if not _passes.has(id) and gap < NEAR_GAP and relative_speed >= NEAR_SPEED:
			if _clock - float(_near_done.get(id, -INF)) >= NEAR_COOLDOWN:
				_passes[id] = _crash_serial
		return
	if _passes.has(id):
		var clean: bool = _passes[id] == _crash_serial
		_passes.erase(id)
		if clean:
			_near_done[id] = _clock
			trick(NEAR_MISS, NEAR_POINTS)


## Entre deux voitures de police (positions relatives à elle, dans son repère :
## x à droite, z vers l'avant) ?
static func between(a: Vector2, b: Vector2) -> bool:
	if signf(a.x) == signf(b.x) or absf(a.y) > 3.0 or absf(b.y) > 3.0:
		return false
	return a.distance_to(b) <= COPS_SPAN


func _check_traffic(v: Vehicle) -> void:
	var p := v.global_position
	var right := v.global_basis.x
	var forward := -v.global_basis.z
	var speed := Vector2(v.linear_velocity.x, v.linear_velocity.z).length()
	var cops: Array[Vector3] = []
	for car in traffic.cars():
		if not is_instance_valid(car.vehicle) or car.vehicle == v:
			continue
		var rel := car.vehicle.global_position - p
		rel.y = 0.0
		var id := car.vehicle.get_instance_id()
		if rel.length() > NEAR_RANGE:
			if _passes.has(id):
				track_pass(id, false, INF, 0.0)
			continue
		var local := Vector2(rel.dot(right), rel.dot(forward))
		var their: VehicleData = car.vehicle.data
		var alongside := absf(local.y) < (v.data.body_size.z + their.body_size.z) * 0.5
		var gap := absf(local.x) - (v.data.body_size.x + their.body_size.x) * 0.5
		var relative := (v.linear_velocity - Traffic.car_velocity(car)).length()
		track_pass(id, alongside, gap, relative)
		if car is PoliceCar and speed >= MOVING_SPEED:
			cops.append(Vector3(local.x, local.y, float(id)))
	for i in cops.size():
		for j in range(i + 1, cops.size()):
			if between(Vector2(cops[i].x, cops[i].y), Vector2(cops[j].x, cops[j].y)):
				var key := "flics_%d_%d" % [mini(int(cops[i].z), int(cops[j].z)), maxi(int(cops[i].z), int(cops[j].z))]
				if _clock - float(_seen.get(key, -INF)) > 5.0:
					_seen[key] = _clock
					trick(COPS, COPS_POINTS)


func _check_roadblocks(v: Vehicle) -> void:
	var speed := Vector2(v.linear_velocity.x, v.linear_velocity.z).length()
	if speed < MOVING_SPEED:
		return
	for block in police.units.roadblocks:
		var at: Vector3 = block["at"]
		var d := Vector2(at.x - v.global_position.x, at.z - v.global_position.z).length()
		var key := "barrage_%d_%d" % [roundi(at.x), roundi(at.z)]
		if d <= ROADBLOCK_RADIUS and _clock - float(_seen.get(key, -INF)) > 60.0:
			_seen[key] = _clock
			trick(ROADBLOCK, ROADBLOCK_POINTS)
			SlowMotion.request(&"barrage", ROADBLOCK_SLOW, ROADBLOCK_SLOW_TIME, 10, true)


## Captures (--combo) : un combo en cours, pour voir l'affichage.
func debug_show() -> void:
	trick(NEAR_MISS, NEAR_POINTS)
	add_points(DRIFT, 380.0)
	trick(COPS, COPS_POINTS)
	chain_left = 60.0
