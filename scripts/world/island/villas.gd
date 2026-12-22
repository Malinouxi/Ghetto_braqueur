class_name Villas
extends RefCounted
## Villas des Hauts (J6) : dans les jardins clos du quartier riche (relevés par
## StreetInfra dans `map.gardens`), un portail en fer forgé entre deux piliers à
## lanterne, le plus souvent une piscine à côté de l'allée avec ses transats,
## et parfois un vigile de la sécurité privée devant le portail.
## Pavillons des Palmiers (quartier moyen) : une boîte aux lettres devant le
## muret, des flamants roses en plastique sur la pelouse.
## Tirages locaux (sel SALT, graine par maison) : rien ne bouge ailleurs.
## Construction : VillasBuilder ; vigiles : SiteGuards (« Seguridad »).

const G := preload("res://scripts/world/island/island_generator.gd")

const SALT := 113
## Quartiers à villas.
const ZONES: Array[StringName] = [&"riche"]
## Allée du portillon à la porte : rien dessus (demi-largeur, m).
const PATH_HALF := 1.8
## Piscine : distance à la façade, longueurs, largeurs (m), marge le long du
## muret de côté, pente maximale du terrain dessous (m).
const POOL_FROM_HOUSE := 2.0
const POOL_LENGTH := Vector2(4.5, 9.0)
const POOL_WIDTH := Vector2(3.4, 4.4)
const SIDE_MARGIN := 1.2
const POOL_MAX_SLOPE := 0.8
## La margelle dépasse le point le plus haut du terrain d'autant ; l'eau est
## un peu plus bas (m).
const RIM_ABOVE := 0.2
const WATER_BELOW_RIM := 0.12
const POOL_CHANCE := 0.85
const GUARD_CHANCE := 0.28
const TALK_CHANCE := 0.5
## Transat : largeur, longueur (m) ; hauteur du matelas (le corps allongé).
const LOUNGER := Vector2(0.7, 1.9)
const LOUNGER_HEIGHT := 0.38
## Portail : piliers (côté, hauteur au-dessus du muret), battants ouverts vers
## l'intérieur (angle).
const PILLAR := 0.42
const PILLAR_ABOVE_WALL := 0.5
const LEAF_OPEN := 1.2
## Vigile : devant le muret, à côté du portail (m).
const GUARD_OFFSET := Vector2(1.9, 0.85)
## Quartiers à pavillons ; chance d'avoir des flamants (1 à 3).
const PAVILION_ZONES: Array[StringName] = [&"moyen"]
const FLAMINGO_CHANCE := 0.55
## Flamants en plastique un peu plus grands que nature (1,2 m) : on les voit
## par-dessus le muret.
const FLAMINGO_SCALE := 1.35
## Points de scénario des villas : transats (maillot), bord de piscine (riches).
const POINT_KINDS: Array[StringName] = [&"transat", &"piscine"]

var gen: IslandGenerator
var map: IslandMap
var rng := RandomNumberGenerator.new()


func place(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	for gi in map.gardens.size():
		var garden := map.gardens[gi]
		var house := map.buildings[garden.building]
		var zone := map.zones[house.zone_index - 1]
		if PAVILION_ZONES.has(zone.id):
			_place_pavilion(gi, garden, house)
			continue
		if not ZONES.has(zone.id):
			continue
		rng.seed = G.spot_seed(SALT, house.position)
		var frame := garden.frame(house)
		var villa := {
			"garden": gi,
			"frame": frame,
			"gate": Transform3D(frame.basis, garden.gate),
			"loungers": [],
		}
		var hz := house.size.z * 0.5
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		if rng.randf() < POOL_CHANCE:
			_place_pool(villa, garden, hz, side, house.zone_index)
		if rng.randf() < GUARD_CHANCE:
			var at := frame * Vector3(-side * GUARD_OFFSET.x, 0.0, hz + garden.depth + GUARD_OFFSET.y)
			if map.road_clearance_at(at.x, at.z).x > G.SIDEWALK - 0.6:
				at.y = map.height_at(at.x, at.z)
				villa["guard"] = at
				var out := frame.basis.z
				villa["guard_yaw"] = atan2(-out.x, -out.z)
		map.villas.append(villa)


## Boîte aux lettres à côté du portillon (dehors), flamants sur la pelouse,
## près du muret, tournés vers la rue.
func _place_pavilion(gi: int, garden: IslandMap.Garden, house: IslandMap.Building) -> void:
	rng.seed = G.spot_seed(SALT, house.position, 1)
	var frame := garden.frame(house)
	var wall_z := house.size.z * 0.5 + garden.depth
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var pavilion := {"garden": gi, "flamingos": []}
	var box := frame * Vector3(side * (StreetInfra.GATE * 0.5 + 0.9), 0.0, wall_z + 0.55)
	if map.road_clearance_at(box.x, box.z).x > G.SIDEWALK + 0.2:
		box.y = map.height_at(box.x, box.z)
		pavilion["mailbox"] = Transform3D(frame.basis, box)
	if rng.randf() < FLAMINGO_CHANCE and garden.half_width > 3.2:
		var x := -side * rng.randf_range(1.8, garden.half_width - 1.0)
		var step := 0.6 * side
		for k in rng.randi_range(1, 3):
			var lx := x + k * step
			if absf(lx) < 1.4 or absf(lx) > garden.half_width - 0.6:
				break
			# Assez loin du muret pour qu'on les voie dépasser depuis le trottoir.
			var at := frame * Vector3(lx, 0.0, wall_z - rng.randf_range(2.0, 2.8))
			at.y = map.height_at(at.x, at.z)
			# Le bec (−Z) vers la rue (+Z du jardin), un peu de travers.
			var turn := Basis(Vector3.UP, PI + rng.randf_range(-0.6, 0.6))
			pavilion["flamingos"].append(Transform3D(frame.basis * turn, at))
	if pavilion.has("mailbox") or not (pavilion["flamingos"] as Array).is_empty():
		map.pavilions.append(pavilion)


## Piscine à côté de l'allée, transats entre la piscine et le muret.
func _place_pool(villa: Dictionary, garden: IslandMap.Garden, hz: float, side: float, zid: int) -> void:
	var frame: Transform3D = villa["frame"]
	var inner := PATH_HALF + 0.4
	var length := minf(garden.half_width - SIDE_MARGIN - inner, POOL_LENGTH.y)
	if length < POOL_LENGTH.x:
		return
	length = rng.randf_range(POOL_LENGTH.x, length)
	var width := clampf(garden.depth - POOL_FROM_HOUSE - LOUNGER.y - 1.6, POOL_WIDTH.x, POOL_WIDTH.y)
	var center := Vector3(side * (inner + length * 0.5), 0.0, hz + POOL_FROM_HOUSE + width * 0.5)
	var lounge_z := hz + POOL_FROM_HOUSE + width + 0.6 + LOUNGER.y * 0.5
	if lounge_z + LOUNGER.y * 0.5 > hz + garden.depth - 0.5:
		return
	# Terrain dessous : pas trop de pente, ni route, ni objet, ni bâtiment.
	var lowest := INF
	var highest := -INF
	var area_from := center.z - width * 0.5
	var area_to := lounge_z + LOUNGER.y * 0.5
	var x := -length * 0.5
	while x <= length * 0.5 + 0.01:
		var z := area_from
		while z <= area_to + 0.01:
			var w := frame * Vector3(center.x + x, 0.0, z)
			var h := map.height_at(w.x, w.z)
			if z <= center.z + width * 0.5:
				lowest = minf(lowest, h)
				highest = maxf(highest, h)
			if map.road_clearance_at(w.x, w.z).x < G.SIDEWALK + 1.0 or map.coast_distance_at(w.x, w.z) < 4.0:
				return
			var k := gen._occ_index(Vector2(w.x, w.z))
			if k < 0 or gen._occ[k] == G.OCC_FURNITURE or gen._occ[k] == G.OCC_ROAD:
				return
			# Près de la maison, la case est déjà prise par sa marge.
			if gen._occ[k] == G.OCC_SOLID and z > hz + 3.5:
				return
			z += 1.0
		x += 1.0
	if highest - lowest > POOL_MAX_SLOPE:
		return
	var rim := highest + RIM_ABOVE
	villa["pool"] = Transform3D(frame.basis, frame * Vector3(center.x, 0.0, center.z) + Vector3(0, rim, 0))
	villa["pool_size"] = Vector2(length, width)
	villa["pool_bottom"] = lowest - 0.3
	var exit := frame * Vector3(0.0, 0.0, hz + garden.depth - 0.6)
	exit.y = map.height_at(exit.x, exit.z)
	# Transats tête vers la maison (le corps couché a la tête en +Z).
	var count := clampi(int(length / 1.4), 2, 4)
	var head := frame.basis * Basis(Vector3.UP, PI)
	for k in count:
		var lx := center.x + (float(k) - (count - 1) * 0.5) * 1.3
		var at := frame * Vector3(lx, 0.0, lounge_z)
		at.y = map.height_at(at.x, at.z)
		villa["loungers"].append(Transform3D(head, at))
		gen._add_point(&"transat", at + Vector3(0, LOUNGER_HEIGHT, 0), atan2(head.z.x, head.z.z),
				CharacterVisual.Pose.SUNBATHE, zid)
		_indoor(exit)
	# Quelqu'un debout au bord, côté allée, qui regarde l'eau.
	if rng.randf() < TALK_CHANCE:
		var at := frame * Vector3(side * (inner - 0.7), 0.0, center.z)
		at.y = map.height_at(at.x, at.z)
		var look := frame.basis.x * side
		gen._add_point(&"piscine", at, atan2(-look.x, -look.z), CharacterVisual.Pose.TALK, zid)
		_indoor(exit)
	for q in _cells(frame, Vector3(center.x, 0.0, (area_from + area_to) * 0.5), Vector2(length, area_to - area_from)):
		var k := gen._occ_index(q)
		if k >= 0:
			gen._occ[k] = G.OCC_SOLID


## Le dernier point ajouté est dans le jardin : on y est déjà en arrivant, on
## ressort par le portail.
func _indoor(exit: Vector3) -> void:
	var point: IslandMap.ScenarioPoint = map.scenario_points.back()
	point.indoor = true
	point.exit = exit


## Points (à plat) d'un rectangle du repère, tous les mètres.
static func _cells(frame: Transform3D, center: Vector3, size: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var x := -size.x * 0.5
	while x <= size.x * 0.5 + 0.01:
		var z := -size.y * 0.5
		while z <= size.y * 0.5 + 0.01:
			var w := frame * (center + Vector3(x, 0, z))
			out.append(Vector2(w.x, w.z))
			z += 1.0
		x += 1.0
	return out


## Postes des vigiles de la sécurité privée (pour SiteGuards).
## La villa du cambriolage (J8) : celle à piscine la plus proche du lieu
## « Les Hauts » (toujours la même) ; -1 s'il n'y en a pas.
## `rank` : 0 = la villa du juge, 1 = la suivante (les invitations du Don).
static func heist_villa(island: IslandMap, rank := 0) -> int:
	var l := island.landmark("Les Hauts")
	var near: Vector3 = l["position"] if not l.is_empty() else Vector3.ZERO
	var options: Array = []
	for i in island.villas.size():
		var villa: Dictionary = island.villas[i]
		if villa.has("pool"):
			options.append([(villa["gate"] as Transform3D).origin.distance_to(near), i])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return options[rank][1] if rank < options.size() else -1


## Rang d'une villa de mission : « villa:juge », « villa:traiteur ».
static func rank_of(owner: String) -> int:
	return 1 if owner == "traiteur" else 0


## Où tout se passe dans la villa du cambriolage : "gate" (dehors, devant le
## portail), "safe" (coffre sur la terrasse, porte vers le jardin), "posts" et
## "yaws" (vigiles de nuit : près de la piscine, derrière le portail, au coin
## du jardin), "center" (milieu du jardin).
static func heist_spots(island: IslandMap, index: int) -> Dictionary:
	var villa: Dictionary = island.villas[index]
	var garden := island.gardens[villa["garden"]]
	var house := island.buildings[garden.building]
	var frame: Transform3D = villa["frame"]
	var hz := house.size.z * 0.5
	var pool_local := frame.affine_inverse() * (villa["pool"] as Transform3D).origin
	var side := 1.0 if pool_local.x >= 0.0 else -1.0
	var at := func(x: float, z: float) -> Vector3:
		var p := frame * Vector3(x, 0.0, z)
		p.y = island.height_at(p.x, p.z)
		return p
	# Cap d'un vigile qui regarde la rue (+Z du jardin) : avant = −Z tourné du cap.
	var toward_street := atan2(-frame.basis.z.x, -frame.basis.z.z)
	# Au bout de la piscine, dehors devant le portail (il surveille la rue), au
	# coin du jardin côté piscine : le coffre, de l'autre côté, est hors de leur
	# vue de nuit... tant qu'ils ne font pas les cent pas par là.
	var pool_size: Vector2 = villa["pool_size"]
	var posts := [at.call(pool_local.x + side * (pool_size.x * 0.5 + 0.8), pool_local.z),
			at.call(side * GUARD_OFFSET.x, hz + garden.depth + GUARD_OFFSET.y),
			at.call(side * (garden.half_width - 1.4), hz + garden.depth - 1.4)]
	var yaws := [toward_street, toward_street, toward_street + PI]
	# Le coffre, dos à la façade, du côté sans piscine : sa porte (−Z) vers le jardin.
	var safe_at: Vector3 = at.call(-side * minf(3.2, garden.half_width - 1.2), hz + 0.7)
	return {
		"gate": at.call(0.0, hz + garden.depth + 1.6),
		"safe": Transform3D(frame.basis * Basis(Vector3.UP, PI), safe_at),
		"posts": posts,
		"yaws": yaws,
		"center": at.call(0.0, hz + garden.depth * 0.5),
		"cameras": [
			Transform3D(frame.basis * Basis(Vector3.UP, PI + side * 0.45), at.call(side * 2.2, hz + 0.25) + Vector3.UP * 2.9),
			Transform3D(frame.basis * Basis(Vector3.UP, PI), at.call(side * minf(2.6, garden.half_width - 0.8), hz + garden.depth + 0.35) + Vector3.UP * 2.7),
		],
	}


static func guard_posts(island: IslandMap) -> Array:
	var posts := []
	for villa: Dictionary in island.villas:
		if villa.has("guard"):
			posts.append(villa["guard"])
	return posts


static func guard_headings(island: IslandMap) -> Array:
	var headings := []
	for villa: Dictionary in island.villas:
		if villa.has("guard"):
			headings.append(villa["guard_yaw"])
	return headings
