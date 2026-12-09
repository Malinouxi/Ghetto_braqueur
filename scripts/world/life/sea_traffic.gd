class_name SeaTraffic
extends Node3D
## Bateaux au large (J7) : chalutiers, vedettes et un hors-bord font le tour
## de l'île sur la boucle `SEA_ROUTE` (lissée), chacun dans sa voie (à droite
## de la route dans son sens de marche : on ne se croise jamais de front).
##
## Sur rails (SeaSkipper), presque gratuits : posés sur la houle seulement près
## de la caméra, cachés ailleurs. Un bateau braqué devient un bateau comme un
## autre (abandonné loin d'elle, il disparaît) ; sa place dans la flotte est
## reprise plus tard par un nouveau, loin d'elle.

const L := preload("res://scripts/world/island/island_layout.gd")

## Flotte : modèle, croisière (m/s), sens sur la boucle, voie (m à droite de
## la route), départ (fraction de la boucle), tenue du patron.
const FLEET := [
	{"file": "pescadora", "speed": 4.5, "dir": 1, "lane": 8.0, "start": 0.0, "style": &"marin"},
	{"file": "pescadora", "speed": 4.5, "dir": 1, "lane": 8.0, "start": 0.5, "style": &"marin"},
	{"file": "pescadora", "speed": 4.0, "dir": -1, "lane": 8.0, "start": 0.27, "style": &"marin"},
	{"file": "bling_bling_32", "speed": 10.0, "dir": -1, "lane": 20.0, "start": 0.72, "style": &"riche"},
	{"file": "bling_bling_32", "speed": 9.0, "dir": 1, "lane": 20.0, "start": 0.86, "style": &"riche"},
	{"file": "cigarro_veloz", "speed": 22.0, "dir": 1, "lane": 32.0, "start": 0.15, "style": &"riche"},
]
## Pas de la boucle lissée (m).
const STEP := 10.0
## Posés et visibles à moins de ça de la caméra (m).
const POSE_RANGE := 1100.0
## Un bateau braqué puis abandonné disparaît au-delà (m).
const DESPAWN_RADIUS := 320.0
## Une place perdue de la flotte est reprise après ce temps (s), à plus de
## RESPAWN_FAR m d'elle.
const RESPAWN_TIME := 90.0
const RESPAWN_FAR := 700.0

## Boucle (points x, z) et flotte ; vides : SEA_ROUTE et FLEET (les tests en
## donnent d'autres avant l'entrée dans la scène).
var route: Array = []
var fleet: Array = []
## Distance minimale à l'héroïne d'un bateau remis dans la flotte (m).
var respawn_far := RESPAWN_FAR
## Boucle lissée et abscisses de ses points.
var path := PackedVector2Array()
var path_s := PackedFloat32Array()
var length := 0.0
var skippers: Array[SeaSkipper] = []
## Bateaux pris par l'héroïne (plus sur la boucle).
var loose: Array[Boat] = []
## Place de la flotte → temps avant d'en remettre un.
var _respawn := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if route.is_empty():
		route = L.SEA_ROUTE
	if fleet.is_empty():
		fleet = FLEET
	build_path(route)
	for slot in fleet.size():
		spawn(slot, float(fleet[slot]["start"]) * length)


## Lisse la boucle (Catmull-Rom fermée) et mesure ses abscisses.
func build_path(route: Array) -> void:
	path = PackedVector2Array()
	path_s = PackedFloat32Array()
	var n := route.size()
	for i in n:
		var p0: Vector2 = route[(i - 1 + n) % n]
		var p1: Vector2 = route[i]
		var p2: Vector2 = route[(i + 1) % n]
		var p3: Vector2 = route[(i + 2) % n]
		var steps := maxi(int(p1.distance_to(p2) / STEP), 1)
		for k in steps:
			var t := float(k) / steps
			path.append(0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
					+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	length = 0.0
	for i in path.size():
		path_s.append(length)
		length += path[i].distance_to(path[(i + 1) % path.size()])


## Indice du point de la boucle juste avant l'abscisse `at`.
func _index_at(at: float) -> int:
	var i := path_s.bsearch(wrapf(at, 0.0, length), false) - 1
	return clampi(i, 0, path.size() - 1)


## Point de la boucle à l'abscisse `at` (x, z).
func point_at(at: float) -> Vector2:
	at = wrapf(at, 0.0, length)
	var i := _index_at(at)
	var a := path[i]
	var b := path[(i + 1) % path.size()]
	var span := (path_s[i + 1] if i + 1 < path_s.size() else length) - path_s[i]
	return a.lerp(b, clampf((at - path_s[i]) / maxf(span, 0.001), 0.0, 1.0))


## Direction de la boucle (sens croissant) à l'abscisse `at`, lissée.
func tangent_at(at: float) -> Vector2:
	var d := point_at(at + STEP) - point_at(at - STEP)
	return d.normalized() if d.length_squared() > 0.0001 else Vector2(0, -1)


## Point d'une voie : `lane` m à droite de la boucle, dans le sens `dir`.
func lane_point(at: float, dir: int, lane: float) -> Vector2:
	var t := tangent_at(at) * dir
	return point_at(at) + Vector2(-t.y, t.x) * lane


## Met un bateau de la flotte (place `slot`) à l'abscisse `at`.
func spawn(slot: int, at: float) -> SeaSkipper:
	var entry: Dictionary = fleet[slot]
	var data := VehicleCatalog.boat(entry["file"])
	if data == null:
		return null
	var boat := Boat.create_boat(data)
	var paints: Array = Moorings.PAINTS.get(entry["file"], [data.body_color])
	boat.paint = paints[_rng.randi() % paints.size()]
	var skipper := SeaSkipper.new()
	skipper.slot = slot
	skipper.s = wrapf(at, 0.0, length)
	skipper.dir = entry["dir"]
	skipper.lane = entry["lane"]
	skipper.cruise = entry["speed"]
	skipper.speed = skipper.cruise
	skipper.sea_traffic = self
	var p := lane_point(skipper.s, skipper.dir, skipper.lane)
	boat.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 0.0, p.y))
	add_child(boat)
	skipper.setup(self, boat, CharacterLook.random(entry["style"], _rng))
	boat.rail_move(skipper.pose_transform(0.0), skipper.speed, 0.0)
	skippers.append(skipper)
	return skipper


## Un patron a sauté à l'eau : son bateau est à l'héroïne, sa place sera reprise.
func skipper_lost(skipper: SeaSkipper) -> void:
	skippers.erase(skipper)
	if is_instance_valid(skipper.boat) and not loose.has(skipper.boat):
		loose.append(skipper.boat)
	_respawn[skipper.slot] = RESPAWN_TIME


func _physics_process(delta: float) -> void:
	if not Sea.active():
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var heroine := Vector3.INF
	var reach := 0.0
	if player:
		heroine = player.vehicle.global_position if player.vehicle else player.global_position
		if player.vehicle:
			var size := player.vehicle.data.body_size
			reach = Vector2(size.x, size.z).length() * 0.5
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else heroine
	for skipper in skippers:
		var p := lane_point(skipper.s, skipper.dir, skipper.lane)
		var pose := eye == Vector3.INF or Vector2(eye.x - p.x, eye.z - p.y).length() < POSE_RANGE
		skipper.advance(delta, _gap_ahead(skipper, heroine, reach), _heroine_gap(skipper, heroine, reach), pose)
	_update_respawn(delta, heroine)
	_clean_loose(heroine)


## Distance libre devant lui (m) : le bateau de devant dans sa voie, ou
## l'héroïne (à la nage ou en bateau) dans son chemin.
func _gap_ahead(skipper: SeaSkipper, heroine: Vector3, reach: float) -> float:
	var gap := INF
	var half := skipper.boat.data.body_size.z * 0.5
	for other in skippers:
		if other == skipper or other.dir != skipper.dir or other.lane != skipper.lane:
			continue
		var ds := wrapf((other.s - skipper.s) * skipper.dir, 0.0, length)
		gap = minf(gap, ds - half - other.boat.data.body_size.z * 0.5)
	if heroine != Vector3.INF and skipper.boat.visible:
		var local := skipper.boat.global_transform.affine_inverse() * heroine
		var ahead := -local.z - half - reach
		if ahead > -half and ahead < SeaSkipper.LOOK_AHEAD \
				and absf(local.x) < skipper.boat.data.body_size.x * 0.5 + 3.0 + reach:
			gap = minf(gap, maxf(ahead, 0.0))
	return gap


## Distance de l'héroïne (ou du bord de son bateau) à sa coque (m).
func _heroine_gap(skipper: SeaSkipper, heroine: Vector3, reach: float) -> float:
	if heroine == Vector3.INF or not skipper.boat.visible:
		return INF
	var local := skipper.boat.global_transform.affine_inverse() * heroine
	if absf(local.y) > 4.0:
		return INF
	var half := skipper.boat.data.body_size * 0.5
	var closest := Vector2(clampf(local.x, -half.x, half.x), clampf(local.z, -half.z, half.z))
	return Vector2(local.x, local.z).distance_to(closest) - reach


func _update_respawn(delta: float, heroine: Vector3) -> void:
	for slot: int in _respawn.keys():
		_respawn[slot] = float(_respawn[slot]) - delta
		if float(_respawn[slot]) > 0.0:
			continue
		var at := far_from(heroine)
		if is_nan(at):
			_respawn[slot] = 5.0
			continue
		_respawn.erase(slot)
		spawn(slot, at)


## Abscisse de la boucle la plus loin de `from` (à plus de `respawn_far` m),
## ou NAN.
func far_from(from: Vector3) -> float:
	var best := NAN
	var best_d := respawn_far
	for k in 24:
		var at := length * k / 24.0
		var p := point_at(at)
		var d := INF if from == Vector3.INF else Vector2(from.x - p.x, from.z - p.y).length()
		if d > best_d:
			best_d = d
			best = at
	return best


func _clean_loose(heroine: Vector3) -> void:
	for i in range(loose.size() - 1, -1, -1):
		var boat := loose[i]
		if not is_instance_valid(boat):
			loose.remove_at(i)
		elif boat.driver == null and heroine != Vector3.INF and boat.global_position.distance_to(heroine) > DESPAWN_RADIUS:
			boat.queue_free()
			loose.remove_at(i)
