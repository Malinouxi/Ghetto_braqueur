class_name GolfCourse
extends RefCounted
## Golf du Flamant Rose (J6) : six trous dessinés dans le plan
## (L.GOLF_HOLES : départ, green), au sud de l'Avenue du Flamant Rose.
## - reserve() (avant les immeubles) : aplanit greens, départs et club-house,
##   tire drapeaux et bunkers, réserve les allées sur la grille d'occupation ;
## - place() (en dernier) : golfeurs, voiturettes garées au club-house,
##   palmiers entre les trous.
## IslandMap.golf : {"holes": [trou], "clubhouse": {...}} ; un trou =
## {number, par, length, tee, tee_yaw, green, flag, fairway: [a, b] (Vector2),
## bunkers: [{position, size (demi-axes), yaw}]}.
## Le fairway est peint dans les couleurs du sol (fairway_weight) ; greens,
## départs et bunkers sont construits par GolfBuilder.

const L := preload("res://scripts/world/island/island_layout.gd")
const G := preload("res://scripts/world/island/island_generator.gd")

## Sel des tirages locaux du golf.
const SALT := 109
const GREEN_RADIUS := 11.0
## Avant-green, un peu plus long, autour du green (m).
const FRINGE := 2.0
## Aire de départ : en travers, le long du trou (m).
const TEE_SIZE := Vector2(7.0, 5.0)
const FAIRWAY_HALF := 13.0
## Le fairway commence à tant de mètres du départ (avant : le rough).
const FAIRWAY_FROM := 22.0
## Raccord du terrain aplani avec le reste (m).
const FLATTEN_FADE := 10.0
## Au-delà de cette longueur, c'est un par 4 (m).
const PAR_4_FROM := 125.0
const CLUBHOUSE_SIZE := Vector3(22.0, 7.0, 14.0)
## Voiturettes garées sur le côté du club-house.
const CART_SPOTS := 4
const POINT_KINDS: Array[StringName] = [&"golfeur"]

var gen: IslandGenerator
var map: IslandMap
var rng := RandomNumberGenerator.new()


# --- Réservation (avant les immeubles) ----------------------------------------------

func reserve(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	# D'abord le relief : greens, départs et club-house à plat.
	for spec: Array in L.GOLF_HOLES:
		_flatten(spec[0], TEE_SIZE.x * 0.7)
		_flatten(spec[1], GREEN_RADIUS + FRINGE)
	_flatten(L.GOLF_CLUBHOUSE, CLUBHOUSE_SIZE.x * 0.5 + 2.0, 6.0)
	var holes: Array[Dictionary] = []
	for idx in L.GOLF_HOLES.size():
		var spec: Array = L.GOLF_HOLES[idx]
		var tee: Vector2 = spec[0]
		var green: Vector2 = spec[1]
		var dir := (green - tee).normalized()
		var length := tee.distance_to(green)
		rng.seed = G.local_seed(SALT, idx)
		var flag := green + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, GREEN_RADIUS * 0.55)
		var hole := {"number": idx + 1, "par": 4 if length > PAR_4_FROM else 3, "length": length,
				"tee": _ground(tee), "tee_yaw": atan2(-dir.x, -dir.y), "green": _ground(green),
				"flag": _ground(flag), "fairway": [tee + dir * FAIRWAY_FROM, green - dir * GREEN_RADIUS],
				"bunkers": _bunkers(tee, green, dir)}
		holes.append(hole)
		_reserve_hole(hole)
	map.golf["holes"] = holes
	var house := L.GOLF_CLUBHOUSE
	map.golf["clubhouse"] = {"position": _ground(house), "yaw": 0.0, "size": CLUBHOUSE_SIZE,
			"carts": _cart_spots()}
	var half := Vector2(CLUBHOUSE_SIZE.x, CLUBHOUSE_SIZE.z) * 0.5 + Vector2(2.0, 3.0)
	_reserve_rect(Rect2(house - half, half * 2.0))
	for spot: Array in map.golf["clubhouse"]["carts"]:
		_reserve_disc(Vector2((spot[0] as Vector3).x, (spot[0] as Vector3).z), 2.0)


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, map.height_at(p.x, p.y), p.y)


## Aplanit le terrain autour de `center` : à la hauteur moyenne jusqu'à
## `radius`, raccordé sur `fade` mètres.
func _flatten(center: Vector2, radius: float, fade := FLATTEN_FADE) -> void:
	var reach := radius + fade
	var i0 := maxi(floori((center.x - reach - map.origin.x) / map.cell), 0)
	var i1 := mini(ceili((center.x + reach - map.origin.x) / map.cell), map.width - 1)
	var j0 := maxi(floori((center.y - reach - map.origin.y) / map.cell), 0)
	var j1 := mini(ceili((center.y + reach - map.origin.y) / map.cell), map.depth - 1)
	var sum := 0.0
	var count := 0
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			if map.vertex_position(i, j).distance_to(center) <= radius + map.cell * 0.5:
				sum += map.heights[j * map.width + i]
				count += 1
	var target := sum / count if count > 0 else map.height_at(center.x, center.y)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * map.width + i
			if map.zone_ids[k] == IslandMap.SEA:
				continue
			var d := map.vertex_position(i, j).distance_to(center)
			var w := 1.0 - smoothstep(radius, reach, d)
			if w > 0.0:
				map.heights[k] = lerpf(map.heights[k], target, w)


## Bunkers : un ou deux au bord du green (côté départ ou sur les côtés), et
## parfois un le long du fairway.
func _bunkers(tee: Vector2, green: Vector2, dir: Vector2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var count := 1 + rng.randi() % 2
	var first := rng.randf_range(-1.7, 1.7)
	for k in count:
		var angle := first + (2.2 if first < 0.0 else -2.2) * k
		var radial := (-dir).rotated(angle)
		var size := Vector2(rng.randf_range(4.0, 6.0), rng.randf_range(2.0, 3.0))
		var at := green + radial * (GREEN_RADIUS + FRINGE + size.y + 1.0)
		var tangent := Vector2(-radial.y, radial.x)
		out.append(_bunker(at, size, tangent))
	if rng.randf() < 0.6:
		var side := Vector2(-dir.y, dir.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		var size := Vector2(rng.randf_range(6.0, 8.0), rng.randf_range(2.5, 3.5))
		var t := rng.randf_range(0.45, 0.65)
		var at := tee.lerp(green, t) + side * (FAIRWAY_HALF - size.y)
		out.append(_bunker(at, size, dir))
	return out


## Bunker de demi-axes `size`, le grand axe le long de `along`.
func _bunker(at: Vector2, size: Vector2, along: Vector2) -> Dictionary:
	return {"position": _ground(at), "size": size, "yaw": atan2(-along.y, along.x)}


func _cart_spots() -> Array:
	var house := L.GOLF_CLUBHOUSE
	var spots := []
	for k in CART_SPOTS:
		var at := Vector2(house.x + CLUBHOUSE_SIZE.x * 0.5 + 4.0, house.y - 4.5 + k * 3.0)
		spots.append([_ground(at), -PI * 0.5])
	return spots


func _reserve_hole(hole: Dictionary) -> void:
	var tee: Vector3 = hole["tee"]
	var green: Vector3 = hole["green"]
	var a := Vector2(tee.x, tee.z)
	var c := Vector2(green.x, green.z)
	_reserve_disc(a, TEE_SIZE.x * 0.5 + 2.0)
	_reserve_disc(c, GREEN_RADIUS + FRINGE + 1.0)
	var fairway: Array = hole["fairway"]
	var f0: Vector2 = fairway[0]
	var f1: Vector2 = fairway[1]
	var steps := ceili(f0.distance_to(f1) / G.OCC_CELL)
	for k in steps + 1:
		_reserve_disc(f0.lerp(f1, float(k) / steps), FAIRWAY_HALF)
	# Le rough entre le départ et le fairway reste libre aussi (la balle y passe).
	steps = ceili(a.distance_to(f0) / G.OCC_CELL)
	for k in steps + 1:
		_reserve_disc(a.lerp(f0, float(k) / steps), 4.0)
	for bunker: Dictionary in hole["bunkers"]:
		var at: Vector3 = bunker["position"]
		_reserve_disc(Vector2(at.x, at.z), (bunker["size"] as Vector2).x + 1.0)


func _reserve_rect(r: Rect2) -> void:
	var x := r.position.x
	while x <= r.end.x:
		var z := r.position.y
		while z <= r.end.y:
			_reserve_cell(Vector2(x, z))
			z += G.OCC_CELL
		x += G.OCC_CELL


func _reserve_cell(p: Vector2) -> void:
	var k := gen._occ_index(p)
	if k >= 0 and gen._occ[k] == 0:
		gen._occ[k] = G.OCC_SOLID


func _reserve_disc(center: Vector2, radius: float) -> void:
	var r := ceili(radius / G.OCC_CELL)
	for dj in range(-r, r + 1):
		for di in range(-r, r + 1):
			var p := center + Vector2(di, dj) * G.OCC_CELL
			if p.distance_to(center) <= radius:
				_reserve_cell(p)


# --- Pose (en dernier) --------------------------------------------------------------

func place(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	if map.golf.is_empty():
		return
	var talk := CharacterVisual.Pose.TALK
	for hole: Dictionary in map.golf["holes"]:
		var tee: Vector3 = hole["tee"]
		var flag: Vector3 = hole["flag"]
		var green: Vector3 = hole["green"]
		var yaw: float = hole["tee_yaw"]
		var basis := Basis(Vector3.UP, yaw)
		var zid := map.zone_index_at(tee.x, tee.z)
		rng.seed = G.local_seed(SALT, hole["number"], 1)
		# Au départ, face au green ; sur le green, autour du drapeau.
		var at := tee + basis * Vector3(0.9, 0.0, 0.0)
		gen._add_point(&"golfeur", Vector2(at.x, at.z), yaw, CharacterVisual.Pose.NONE, zid)
		var wait := tee + basis * Vector3(-2.4, 0.0, 1.6)
		gen._add_point(&"golfeur", Vector2(wait.x, wait.z), yaw, talk, zid)
		var around := rng.randf() * TAU
		for k in 2:
			var offset := Vector2.from_angle(around + k * 2.3) * rng.randf_range(2.5, 4.5)
			var p := Vector2(flag.x, flag.z) + offset
			if p.distance_to(Vector2(green.x, green.z)) > GREEN_RADIUS - 0.5:
				p = Vector2(flag.x, flag.z) - offset
			var face := -offset
			gen._add_point(&"golfeur", p, atan2(-face.x, -face.y), CharacterVisual.Pose.NONE if k == 0 else talk, zid)
		_palms_along(hole)
	# Devant le club-house, et les voiturettes à côté.
	var house: Dictionary = map.golf["clubhouse"]
	var hp: Vector3 = house["position"]
	var front := hp.z - CLUBHOUSE_SIZE.z * 0.5 - 2.5
	var hz := map.zone_index_at(hp.x, hp.z)
	for k: float in [-1.0, 1.0]:
		gen._add_point(&"golfeur", Vector2(hp.x + 5.0 + k * 0.6, front), PI * 0.5 * k, talk, hz)
	for spot: Array in house["carts"]:
		var parking := IslandMap.ParkingSpot.new()
		parking.position = spot[0]
		parking.yaw = spot[1]
		parking.zone_index = hz
		parking.length = 4.0
		parking.model = &"birdie_royal"
		map.parking.append(parking)


## Palmiers en bordure du fairway (là où rien n'est réservé).
func _palms_along(hole: Dictionary) -> void:
	var fairway: Array = hole["fairway"]
	var f0: Vector2 = fairway[0]
	var f1: Vector2 = fairway[1]
	var dir := (f1 - f0).normalized()
	var side := Vector2(-dir.y, dir.x)
	var s := 6.0
	var k := 0
	while s < f0.distance_to(f1):
		for to_side: float in [-1.0, 1.0]:
			gen._rng.seed = G.local_seed(SALT, hole["number"], k, int(to_side))
			if gen._rng.randf() < 0.55:
				var at := f0 + dir * (s + gen._rng.randf_range(-4.0, 4.0)) \
						+ side * to_side * (FAIRWAY_HALF + gen._rng.randf_range(4.0, 9.0))
				gen._try_palm(at)
		s += 20.0
		k += 1


## Part de fairway en `p` (0 : rough, 1 : en plein fairway), pour la couleur
## du sol (IslandBuilder).
static func fairway_weight(golf: Dictionary, p: Vector2) -> float:
	var best := 0.0
	for hole: Dictionary in golf.get("holes", []):
		var fairway: Array = hole["fairway"]
		var q := Geometry2D.get_closest_point_to_segment(p, fairway[0], fairway[1])
		best = maxf(best, 1.0 - smoothstep(FAIRWAY_HALF - 4.0, FAIRWAY_HALF + 3.0, q.distance_to(p)))
	return best
