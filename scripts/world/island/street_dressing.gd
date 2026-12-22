class_name StreetDressing
extends StreetClutter
## Rues vivantes : le mobilier ajouté à la demande du joueur. Au bord du
## trottoir, parcmètres, bornes, boîtes aux lettres, plaques de rue, horloges ;
## derrière, distributeurs, journaux, bacs à fleurs, haies, cactus, petits
## arbres ; contre les façades, bougainvilliers et rebuts du ghetto et du port ;
## sur la plage, cabines rayées, douches, longues-vues, transats, glacières,
## vélos. Dernière passe du générateur (sel 193, tirages locaux) : rien d'autre
## ne bouge. Chaque quartier n'a que quelques types : autant d'appels de dessin.

const DRESS_SALT := 193
## Au bord de la chaussée : type → poids.
const CURB := {
	&"centre": {&"parcmetre": 5.0, &"borne": 3.0, &"boite_lettres": 1.0, &"panneau_rue": 1.5, &"horloge": 0.5},
	&"moyen": {&"parcmetre": 2.0, &"boite_lettres": 1.5, &"panneau_rue": 1.5},
	&"riche": {&"borne": 3.0, &"panneau_rue": 1.0, &"horloge": 0.4},
	&"plage": {&"parcmetre": 4.0, &"panneau_rue": 1.0, &"boite_lettres": 0.6},
	&"marina": {&"borne": 4.0, &"horloge": 0.6},
	&"ghetto": {&"parcmetre": 1.5, &"panneau_rue": 1.5, &"boite_lettres": 0.7},
	&"port": {&"borne": 3.0, &"panneau_rue": 1.0},
}
## Derrière le trottoir.
const BACK := {
	&"centre": {&"distributeur": 1.5, &"journaux": 2.0, &"arbre": 3.0, &"bac_fleurs": 2.5},
	&"moyen": {&"arbre": 3.0, &"haie": 3.0, &"bac_fleurs": 1.5, &"journaux": 0.8},
	&"riche": {&"haie": 4.0, &"bac_fleurs": 3.0, &"cactus": 2.0},
	&"plage": {&"bac_fleurs": 2.5, &"velos": 1.5, &"distributeur": 1.2, &"cactus": 1.5},
	&"marina": {&"bac_fleurs": 4.0, &"velos": 1.0},
	&"ghetto": {&"canape": 1.2, &"caddie": 1.5, &"poubelle_renversee": 1.5, &"distributeur": 0.8},
	&"port": {&"fut": 3.0, &"bobine": 2.5, &"brasero": 1.0},
}
## Contre les façades : [type, chance par façade].
const WALL := {
	&"moyen": {&"bougainvillier": 0.3}, &"riche": {&"bougainvillier": 0.55}, &"plage": {&"bougainvillier": 0.4}, &"centre": {&"distributeur": 0.12},
	&"ghetto": {&"brasero": 0.14, &"poubelle_renversee": 0.22, &"fut": 0.16, &"caddie": 0.12, &"canape": 0.1},
	&"port": {&"fut": 0.5, &"bobine": 0.35, &"brasero": 0.15},
}
const DRESS_KINDS: Array[StringName] = [&"parcmetre", &"journaux", &"distributeur", &"boite_lettres", &"borne", &"horloge", &"panneau_rue",
		&"bac_fleurs", &"haie", &"bougainvillier", &"cactus", &"arbre", &"douche", &"longue_vue", &"cabine_bain", &"transat", &"glaciere",
		&"velos", &"poubelle_renversee", &"brasero", &"canape", &"caddie", &"fut", &"bobine"]
const CURB_AT := 0.32
const BACK_AT := 2.8
const CURB_EVERY := Vector2(24.0, 46.0)
const BACK_EVERY := Vector2(14.0, 28.0)
## Personne ne pose de parcmètre là où un donneur de missions attend (m).
const LANDMARK_ROOM := 11.0


func place(gen: IslandGenerator) -> void:
	_gen = gen
	map = gen.map
	_index_blockers()
	_block_more()
	for road in map.roads:
		if not road.bare and not road.elevated and not road.bridge and road.points.size() >= 3:
			_dress_road(road)
	_dress_walls()
	_dress_beach()


func _block_more() -> void:
	for mark: Dictionary in map.landmarks:
		_block_wide(mark["position"], LANDMARK_ROOM)
	for service in map.services:
		_block_wide(service.position, 9.0)
	for spot in map.parking:
		_block(spot.position, 1.6)
	for sf in map.storefronts:
		_block(sf.position, 1.8)
	for lot in map.lots:
		_block_wide(lot.position, lot.size.length() * 0.5 + 2.0)
	for garden in map.gardens:
		_block(garden.gate, 2.2)
	for crossing in map.crossings:
		_block_wide(crossing.position, 7.0)
	for craft: Dictionary in map.aircraft_spots + map.helipads:
		_block_wide(craft["position"], 10.0)
	for tape: Dictionary in map.cassettes:
		_block(tape["position"], 1.2)
	for bird: Transform3D in map.fortuna_flamingos:
		_block(bird.origin, 1.5)
	for palm in map.palms:
		_block(palm.origin, 0.8)
	for jump in map.jumps:
		_block_wide(jump.position, 9.0)
	for bar: Dictionary in map.beach.get("paillotes", []):
		_block_wide(bar["position"], 8.0)
	for tower: Dictionary in map.beach.get("towers", []):
		_block_wide(tower["position"], 5.0)
	for p: Vector2 in map.beach.get("patrol", PackedVector2Array()):
		_block(Vector3(p.x, 0, p.y), 2.6)


## Un grand disque, posé sur toutes les cases qu'il couvre (`_free` ne regarde
## que les cases voisines).
func _block_wide(p: Vector3, radius: float) -> void:
	var n := ceili(radius / CELL)
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var q := Vector3((floorf(p.x / CELL) + dx + 0.5) * CELL, 0, (floorf(p.z / CELL) + dz + 0.5) * CELL)
			if Vector2(q.x - p.x, q.z - p.z).length() < radius + CELL * 0.7:
				var c := _cell(q)
				if not _blockers.has(c):
					_blockers[c] = []
				_blockers[c].append([p, radius])


static func _pick(table: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var total := 0.0
	for kind: StringName in table:
		total += float(table[kind])
	var roll := rng.randf() * total
	for kind: StringName in table:
		roll -= float(table[kind])
		if roll < 0.0:
			return kind
	return table.keys()[0]


## Rayon d'encombrement au sol.
static func _room(kind: StringName) -> float:
	var size: Vector3 = StreetMeshes.SOLID[kind]
	return maxf(size.x, size.z) * 0.5


func _dress_road(road: IslandMap.Road) -> void:
	for lane in 4:
		var side := 1.0 if lane % 2 == 0 else -1.0
		var curb := lane < 2
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.local_seed(DRESS_SALT, road.key(), lane)
		var every := CURB_EVERY if curb else BACK_EVERY
		var s := road.trim_start + rng.randf_range(5.0, 12.0)
		var end := road.length() - road.trim_end - 5.0
		var idx := 1
		while s < end:
			while idx < road.points.size() - 2 and road.distances[idx] < s:
				idx += 1
			var a := road.points[idx - 1]
			var b := road.points[idx]
			var t3 := (b - a).normalized()
			var p3 := a + t3 * clampf(s - road.distances[idx - 1], 0.0, a.distance_to(b))
			s += rng.randf_range(every.x, every.y)
			var t := Vector2(t3.x, t3.z).normalized()
			var out := Vector2(-t.y, t.x) * side
			var at := Vector2(p3.x, p3.z) + out * (road.half_width + (CURB_AT if curb else BACK_AT))
			var pick := rng.randf()
			var zid := map.zone_index_at(at.x, at.y)
			if zid == IslandMap.SEA:
				continue
			var zone := map.zones[zid - 1]
			var table: Dictionary = (CURB if curb else BACK).get(zone.id, {})
			if table.is_empty() or _gen._near_junction(at, 3.0):
				continue
			var kind := _pick(table, rng)
			# Une fois sur cinq, rien : la rue respire.
			if pick < 0.2:
				continue
			var room := _room(kind)
			if not curb:
				at += out * maxf(room - 0.5, 0.0)
			var yaw := atan2(out.x, out.y)
			if kind == &"canape" or kind == &"caddie":
				yaw += rng.randf_range(-0.6, 0.6)
			_try_put(kind, at, yaw, zid, room)
			# Bornes et parcmètres : une petite série.
			if kind == &"borne" or kind == &"parcmetre":
				var gap := 2.0 if kind == &"borne" else 6.0
				for k in range(1, rng.randi_range(1, 3) + (1 if kind == &"borne" else 0)):
					_try_put(kind, at + t * gap * k, yaw, zid, room)
			elif kind == &"fut" or kind == &"haie":
				for k in range(1, rng.randi_range(1, 4)):
					_try_put(kind, at + t * (room * 2.0 + 0.05) * k, yaw, zid, room)


func _try_put(kind: StringName, at: Vector2, yaw: float, zid: int, room: float) -> bool:
	var p := Vector3(at.x, 0, at.y)
	if not _free(p, room + 0.35) or _gen._near_junction(at, 1.0) or absf(_slope(at)) > 0.3:
		return false
	# (Une série d'objets collés : la grille de 2 m ne sait pas, `_free` si.)
	var c := map.road_clearance_at(at.x, at.y).x
	# Au bord de la chaussée ou derrière : le milieu du trottoir reste libre.
	if c < 0.2 or (c > 0.7 and c < IslandGenerator.SIDEWALK) or not is_nan(map.deck_above(at.x, at.y)) or map.coast_distance_at(at.x, at.y) < 2.0:
		return false
	var k := _gen._occ_index(at)
	if k < 0 or _gen._occ[k] == IslandGenerator.OCC_SOLID:
		return false
	_add(kind, p, yaw, zid, room * 0.6)
	return true


## Dénivelé du sol sur deux mètres : pas de distributeur sur un talus.
func _slope(at: Vector2) -> float:
	var h := map.height_at(at.x, at.y)
	return maxf(absf(map.height_at(at.x + 1.0, at.y) - h), absf(map.height_at(at.x, at.y + 1.0) - h))


func _dress_walls() -> void:
	for bi in map.buildings.size():
		var b := map.buildings[bi]
		if b.front == 0.0 or b.row != 0 or b.base >= 0:
			continue
		var table: Dictionary = WALL.get(map.zones[b.zone_index - 1].id, {})
		if table.is_empty():
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(DRESS_SALT, b.position)
		var basis := Basis(Vector3.UP, b.yaw)
		var out := basis.z * b.front
		var facade := b.position + out * (b.size.z * 0.5)
		var facing := atan2(out.x, out.z) + PI
		var half := b.size.x * 0.5
		for kind: StringName in table:
			var slide := rng.randf_range(-half + 1.0, half - 1.0)
			var turn := rng.randf_range(-0.4, 0.4)
			if rng.randf() >= float(table[kind]):
				continue
			var room := _room(kind)
			var climbs := kind == &"bougainvillier"
			var at := facade + out * (0.24 if climbs else room + 0.15) + basis.x * slide
			if _in_front_of_shop(bi, at) or not _free(at, room + 0.3) or not _off_walk(at, 0.1 if climbs else room * 0.5) or _slope(Vector2(at.x, at.z)) > 0.35:
				continue
			_add(kind, at, facing + (0.0 if climbs or kind == &"distributeur" else turn), b.zone_index, room)


func _dress_beach() -> void:
	var points: PackedVector3Array = map.beach.get("promenade", PackedVector3Array())
	var outs: PackedVector2Array = map.beach.get("promenade_out", PackedVector2Array())
	var half := Seaside.PROMENADE_WIDTH * 0.5
	for i in range(4, points.size() - 4):
		var p := Vector2(points[i].x, points[i].z)
		var out := outs[i]
		var along := Vector2(out.y, -out.x)
		var sea := atan2(-out.x, -out.y)
		match i % 20:
			3, 13:
				_beach_put(&"longue_vue", p + out * (half - 0.4), sea)
			6:
				_beach_put(&"douche", p + out * (half + 1.6), sea)
			9:
				for k in 4:
					_beach_put(&"cabine_bain", p + out * (half + 3.4) + along * (k * 1.95 - 2.9), sea)
			16:
				_beach_put(&"velos", p - out * (half - 0.9), sea)
	# Un transat, une glacière près des parasols.
	for i in map.props.size():
		var prop := map.props[i]
		if prop.kind != &"parasol":
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(DRESS_SALT, prop.position, 2)
		var turn := rng.randf() * TAU
		var side := Vector2(cos(turn), sin(turn))
		var c := Vector2(prop.position.x, prop.position.z)
		if rng.randf() < 0.75:
			_beach_put(&"transat", c + side * 1.9, turn)
		if rng.randf() < 0.5:
			_beach_put(&"glaciere", c - side * 1.4, turn * 1.7)


func _beach_put(kind: StringName, at: Vector2, yaw: float) -> void:
	var p := Vector3(at.x, 0, at.y)
	var zid := map.zone_index_at(at.x, at.y)
	if zid == IslandMap.SEA or not _free(p, _room(kind) * 0.75 + 0.1) or map.coast_distance_at(at.x, at.y) < 5.0:
		return
	_add(kind, p, yaw, zid, _room(kind) * 0.75)
