class_name Wilds
extends RefCounted
## Tout-terrain (J6), posé par IslandGenerator en dernier (tirage à part,
## `L.SEED + 83` : le reste de l'île ne bouge pas) :
## - lieux (IslandMap.wild_spots) : cratère, carrière, cascade, cabane de
##   l'ermite, départ du rallye ; trois d'entre eux deviennent des lieux nommés ;
## - portes du Rallye du Volcan, le long des pistes (L.RALLY_ROUTE) ;
## - tremplins des sauts uniques, au bord des routes, avec une piste
##   d'atterrissage dégagée devant ;
## - végétation (jungle, broussailles, brousse) et rochers, autour du reste.
## Construction des maillages : WildsBuilder.

const L := preload("res://scripts/world/island/island_layout.gd")
const G := preload("res://scripts/world/island/island_generator.gd")

## Lieux (clés de IslandMap.wild_spots : {"position", "yaw"}).
const CRATER := &"cratere"
const QUARRY := &"carriere"
const WATERFALL := &"cascade"
const CABIN := &"cabane"
const RALLY := &"rallye"
## Lieux nommés ajoutés (carte, téléportation), posés au bord de la route la
## plus proche, face au lieu.
const LANDMARK_NAMES := {QUARRY: "Carrière", WATERFALL: "Cascade", RALLY: "Rallye du Volcan"}

## Plantes (IslandMap.Plant.kind).
const TREE := &"arbre"
const BUSH := &"buisson"
const FERN := &"fougere"
const SHRUB := &"arbuste"
const GRASS := &"herbes"
const ACACIA := &"acacia"
## Plantes qui ont un tronc (collision).
const TRUNKS := [TREE, ACACIA]

## Sauts uniques : combien, écart minimal entre deux (m), types de route.
const JUMP_COUNT := 10
const JUMP_SPACING := 260.0
const JUMP_ROADS := [&"piste", &"route", &"rue"]
## Piste d'atterrissage dégagée devant la lèvre, piste d'élan derrière le
## tremplin : longueur, demi-largeur (m).
const LANDING := Vector2(34.0, 3.0)
const RUN_UP := Vector2(20.0, 2.5)
## Le tremplin est à cette distance du bord de la chaussée (au-delà des
## palmiers qui bordent les routes) : il faut sortir de la route pour le prendre.
const JUMP_OFFSET := 7.0
## Tremplin : largeur, hauteur de la lèvre, longueur (m).
const RAMP := Vector3(3.6, 1.5, 7.0)
## Écart entre deux portes du rallye (m).
const RALLY_GATE_STEP := 130.0

## Cascade : la falaise (largeur, hauteur) et le bassin à son pied.
const FALL_SIZE := Vector2(9.0, 13.0)
const POOL_RADIUS := 6.0
## Clairière autour de la cabane (m) ; la cabane : largeur, hauteur des murs,
## profondeur (porte sur la face −Z, vers la route).
const CABIN_CLEARING := 8.0
const CABIN_SIZE := Vector3(6.0, 2.6, 4.5)
## Caisse du magot dans la cabane (repère de la cabane), et ce qu'elle contient.
const CABIN_STASH := Vector3(1.5, 0.0, 1.2)
const STASH_MONEY := 750
const STASH_FLAG := "cabane_trouvee"

var gen: IslandGenerator
var map: IslandMap
var rng := RandomNumberGenerator.new()


func place(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	rng.seed = L.SEED + 83
	_place_spots()
	_place_rally()
	_place_jumps()
	_place_vegetation()


# --- Lieux ------------------------------------------------------------------------

func _place_spots() -> void:
	_spot(CRATER, L.VOLCANO_CENTER, 0.0)
	_reserve(L.VOLCANO_CENTER, L.CRATER_RADIUS * 0.95)
	# La carrière regarde la piste par où on arrive.
	var quarry_road := _nearest_road_point(L.QUARRY_CENTER)
	_spot(QUARRY, L.QUARRY_CENTER, _yaw_toward(L.QUARRY_CENTER, quarry_road))
	_reserve(L.QUARRY_CENTER, L.QUARRY_RADIUS * 0.9)
	# La cascade : la falaise s'adosse à la pente, l'eau tombe vers le bas ;
	# le lieu est le milieu du bassin.
	var down := _downhill(L.WATERFALL_AT)
	var pool := L.WATERFALL_AT + down * 2.0
	_spot(WATERFALL, pool, atan2(-down.x, -down.y))
	_reserve(pool - down * 3.0, FALL_SIZE.x * 0.5 + 4.0)
	_reserve(pool, POOL_RADIUS + 2.0)
	# La cabane, porte vers la route la plus proche (elle reste cachée par la jungle).
	var cabin_road := _nearest_road_point(L.CABIN_AT)
	_spot(CABIN, L.CABIN_AT, _yaw_toward(L.CABIN_AT, cabin_road))
	_reserve(L.CABIN_AT, CABIN_CLEARING)
	# La caisse du magot, au fond à droite (repère de la cabane).
	var cabin: Dictionary = map.wild_spots[CABIN]
	var crate := Vector3(L.CABIN_AT.x, 0.0, L.CABIN_AT.y) + Basis(Vector3.UP, cabin["yaw"]) * CABIN_STASH
	crate.y = map.height_at(crate.x, crate.z)
	cabin["stash"] = crate
	for key: StringName in [QUARRY, WATERFALL]:
		_add_landmark(key)


func _spot(key: StringName, at: Vector2, yaw: float) -> void:
	map.wild_spots[key] = {"position": Vector3(at.x, map.height_at(at.x, at.y), at.y), "yaw": yaw}


## Lieu nommé : au bord de la route la plus proche du lieu, face à lui (le
## GPS y mène ; le reste se fait hors piste).
func _add_landmark(key: StringName) -> void:
	var spot: Dictionary = map.wild_spots[key]
	var at: Vector3 = spot["position"]
	var target := Vector2(at.x, at.z)
	var road := _nearest_road_point(target)
	var look := (target - road).normalized()
	if key == RALLY:
		# Le départ est sur la piste : on regarde dans le sens de la course.
		road = target
		look = Vector2(-sin(spot["yaw"]), -cos(spot["yaw"]))
	map.landmarks.append({
		"name": LANDMARK_NAMES[key],
		"position": Vector3(road.x, map.height_at(road.x, road.y) + G.ROAD_SINK + 0.3, road.y),
		"yaw": atan2(-look.x, -look.y),
	})


## Point de route (milieu de chaussée) le plus proche.
func _nearest_road_point(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for road in map.roads:
		if road.type == &"piste_avion":
			continue
		for q in road.points:
			var q2 := Vector2(q.x, q.z)
			if q2.distance_squared_to(p) < best.distance_squared_to(p):
				best = q2
	return best


## Cap (−Z local) d'un objet en `from` qui regarde `to`.
static func _yaw_toward(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return atan2(-d.x, -d.y)


## Direction de la plus forte pente descendante (unitaire).
func _downhill(p: Vector2) -> Vector2:
	var e := 6.0
	var grad := Vector2(map.height_at(p.x + e, p.y) - map.height_at(p.x - e, p.y),
			map.height_at(p.x, p.y + e) - map.height_at(p.x, p.y - e))
	return -grad.normalized() if grad.length() > 0.001 else Vector2(1, 0)


# --- Occupation du sol ---------------------------------------------------------------

func _free(p: Vector2) -> bool:
	var k := gen._occ_index(p)
	return k >= 0 and gen._occ[k] == 0


func _reserve(center: Vector2, radius: float) -> void:
	var r := ceili(radius / G.OCC_CELL)
	for dj in range(-r, r + 1):
		for di in range(-r, r + 1):
			var p := center + Vector2(di, dj) * G.OCC_CELL
			if p.distance_to(center) <= radius:
				var k := gen._occ_index(p)
				if k >= 0:
					gen._occ[k] = G.OCC_SOLID


func _reserve_points(points: PackedVector2Array) -> void:
	for p in points:
		var k := gen._occ_index(p)
		if k >= 0:
			gen._occ[k] = G.OCC_SOLID


# --- Rallye -------------------------------------------------------------------------

func _place_rally() -> void:
	var pts := PackedVector3Array()
	var widths := PackedFloat32Array()
	for leg: Array in L.RALLY_ROUTE:
		var road := _road_between(leg[0], leg[1])
		if road == null:
			push_warning("Rallye : pas de piste de %s à %s" % [leg[0], leg[1]])
			return
		var forward: bool = road.from_node == leg[0]
		var n := road.points.size()
		for idx in n:
			var p := road.points[idx if forward else n - 1 - idx]
			if pts.is_empty() or pts[pts.size() - 1].distance_to(p) > 0.5:
				pts.append(p)
				widths.append(road.half_width)
	var dist := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		dist.append(dist[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length())
	var total := dist[dist.size() - 1]
	var start := L.RALLY_TRIM.x
	var end := total - L.RALLY_TRIM.y
	var count := maxi(ceili((end - start) / RALLY_GATE_STEP), 1)
	var idx := 0
	for g in count + 1:
		var s := lerpf(start, end, float(g) / count)
		while idx < pts.size() - 2 and dist[idx + 1] < s:
			idx += 1
		var t := clampf((s - dist[idx]) / maxf(dist[idx + 1] - dist[idx], 0.001), 0.0, 1.0)
		var gate := IslandMap.RallyGate.new()
		gate.position = pts[idx].lerp(pts[idx + 1], t)
		var along := pts[idx + 1] - pts[idx]
		along.y = 0.0
		gate.along = along.normalized()
		gate.half_width = widths[idx]
		map.rally_gates.append(gate)
	var first := map.rally_gates[0]
	_spot(RALLY, Vector2(first.position.x, first.position.z), atan2(-first.along.x, -first.along.z))
	_add_landmark(RALLY)


func _road_between(a: StringName, b: StringName) -> IslandMap.Road:
	for road in map.roads:
		if (road.from_node == a and road.to_node == b) or (road.from_node == b and road.to_node == a):
			return road
	return null


## Longueur du parcours du rallye (de la première à la dernière porte, m).
static func rally_length(m: IslandMap) -> float:
	var total := 0.0
	for i in range(1, m.rally_gates.size()):
		var a := m.rally_gates[i - 1].position
		var b := m.rally_gates[i].position
		total += Vector2(b.x - a.x, b.z - a.z).length()
	return total


# --- Sauts uniques -------------------------------------------------------------------

func _place_jumps() -> void:
	var candidates: Array[IslandMap.Jump] = []
	for road in map.roads:
		if not road.type in JUMP_ROADS:
			continue
		var s := road.trim_start + 20.0
		var end := road.length() - road.trim_end - LANDING.x - 12.0
		while s < end:
			for side: float in [1.0, -1.0]:
				var jump := _try_jump(road, s, side)
				if jump:
					candidates.append(jump)
			s += 24.0
	# Mélange : chaque candidat est rangé selon une graine tirée de sa place (un
	# tremplin possible en plus ailleurs ne change pas l'ordre des autres), puis
	# un par quartier d'abord, deux ensuite.
	var order := PackedInt64Array()
	for i in candidates.size():
		order.append((G.spot_seed(183, candidates[i].position) & 0xFFFFFFFF) * 65536 + i)
	order.sort()
	var shuffled: Array[IslandMap.Jump] = []
	for key in order:
		shuffled.append(candidates[key & 0xFFFF])
	candidates = shuffled
	var per_zone := {}
	for allowed in 3:
		for jump in candidates:
			if map.jumps.size() >= JUMP_COUNT:
				return
			if per_zone.get(jump.zone_index, 0) > allowed or _near_jump(jump.position, JUMP_SPACING):
				continue
			map.jumps.append(jump)
			per_zone[jump.zone_index] = per_zone.get(jump.zone_index, 0) + 1
			var lip := Vector2(jump.position.x, jump.position.z)
			var f := Vector2(jump.forward.x, jump.forward.z)
			_reserve_points(gen._rect_points(lip - f * RAMP.z * 0.5, f, Vector2(RAMP.z * 0.5 + 1.0, RAMP.x * 0.5 + 0.5), G.OCC_CELL))
			# Points tous les mètres : en biais, un pas de 2 m sautait des cases.
			_reserve_points(gen._rect_points(lip + f * LANDING.x * 0.5, f, Vector2(LANDING.x * 0.5, LANDING.y), G.OCC_CELL * 0.5))
			_reserve_points(gen._rect_points(lip - f * (RAMP.z + RUN_UP.x * 0.5), f, RUN_UP, G.OCC_CELL))


func _near_jump(p: Vector3, spacing: float) -> bool:
	for other in map.jumps:
		if Vector2(other.position.x - p.x, other.position.z - p.z).length() < spacing:
			return true
	return false


## Un tremplin le long de la route, à côté du trottoir, qui décolle dans le
## sens de la route (null si la place ne convient pas).
func _try_jump(road: IslandMap.Road, s: float, side: float) -> IslandMap.Jump:
	var at: Array = IslandBuilder.road_point(road, s)
	var ahead: Array = IslandBuilder.road_point(road, s + LANDING.x)
	var center: Vector3 = at[0]
	var t := Vector2((at[1] as Vector3).x, (at[1] as Vector3).z).normalized()
	var t_ahead := Vector2((ahead[1] as Vector3).x, (ahead[1] as Vector3).z).normalized()
	# Route droite devant : la piste d'atterrissage reste à côté d'elle.
	if t.dot(t_ahead) < 0.97:
		return null
	var right := Vector2(-t.y, t.x)
	var lip := Vector2(center.x, center.z) + right * side * (road.half_width + JUMP_OFFSET)
	if gen._near_junction(lip, 40.0):
		return null
	for q in gen._rect_points(lip - t * RAMP.z * 0.5, t, Vector2(RAMP.z * 0.5 + 1.0, RAMP.x * 0.5 + 0.5), G.OCC_CELL):
		if not _free(q):
			return null
	for q in gen._rect_points(lip - t * (RAMP.z + RUN_UP.x * 0.5), t, RUN_UP, G.OCC_CELL):
		if not _free(q) or map.coast_distance_at(q.x, q.y) < 4.0:
			return null
	for q in gen._rect_points(lip + t * LANDING.x * 0.5, t, Vector2(LANDING.x * 0.5, LANDING.y), G.OCC_CELL):
		if not _free(q) or map.coast_distance_at(q.x, q.y) < 10.0:
			return null
	var hw := RAMP.x * 0.5
	var back := lip - t * RAMP.z
	var ground := PackedFloat32Array([map.height_at(back.x - right.x * hw, back.y - right.y * hw),
			map.height_at(back.x + right.x * hw, back.y + right.y * hw),
			map.height_at(lip.x - right.x * hw, lip.y - right.y * hw),
			map.height_at(lip.x + right.x * hw, lip.y + right.y * hw)])
	var lip_ground := (ground[2] + ground[3]) * 0.5
	if absf((ground[0] + ground[1]) * 0.5 - lip_ground) > 1.2 or absf(ground[2] - ground[3]) > 0.8 \
			or absf(ground[0] - ground[1]) > 0.8:
		return null
	# Pas de bosse devant (on la prendrait en pleine face), pas de ravin non plus.
	for d: float in [6.0, 12.0, 18.0, 24.0, 30.0]:
		var q := lip + t * d
		var h := map.height_at(q.x, q.y)
		if h > lip_ground + 0.8 or h < lip_ground - 6.0:
			return null
	var jump := IslandMap.Jump.new()
	jump.forward = Vector3(t.x, 0.0, t.y)
	jump.length = RAMP.z
	jump.width = RAMP.x
	jump.height = RAMP.y
	jump.ground = ground
	jump.position = Vector3(lip.x, lip_ground + RAMP.y, lip.y)
	jump.zone_index = map.zone_index_at(lip.x, lip.y)
	return jump


# --- Végétation et rochers -------------------------------------------------------------

func _place_vegetation() -> void:
	# Tirage à part : les tremplins et les lieux ne décalent pas les plantes.
	rng.seed = G.local_seed(283, 0)
	_place_crater_rocks()
	for j in range(0, map.depth, 2):
		for i in range(0, map.width, 2):
			var k := j * map.width + i
			var zid := map.zone_ids[k]
			if zid == IslandMap.SEA:
				continue
			var zone := map.zones[zid - 1]
			if zone.id != &"volcan" and zone.id != &"campagne":
				continue
			var base := map.vertex_position(i, j)
			if zone.id == &"campagne":
				_try(SHRUB, base, 0.22, Vector2(0.7, 1.3))
				_try(GRASS, base, 0.35, Vector2(0.7, 1.2))
				_try(ACACIA, base, 0.05, Vector2(0.8, 1.2))
				_try_rock(base, 0.025, Vector2(0.6, 1.4))
				continue
			var h := map.heights[k]
			if h >= G.VOLCANIC_ROCK_FROM or map.surfaces[k] == Surfaces.Type.GRAVEL:
				_try_rock(base, 0.1, Vector2(1.0, 2.8))
			elif h >= G.JUNGLE_UP_TO:
				_try(SHRUB, base, 0.3, Vector2(0.8, 1.4))
				_try(GRASS, base, 0.25, Vector2(0.8, 1.2))
				_try(TREE, base, 0.06, Vector2(0.7, 1.0))
				_try_rock(base, 0.06, Vector2(0.8, 2.0))
			else:
				_try(TREE, base, 0.32, Vector2(0.8, 1.35))
				_try(BUSH, base, 0.35, Vector2(0.7, 1.4))
				_try(FERN, base, 0.45, Vector2(0.7, 1.3))
				_try(FERN, base, 0.3, Vector2(0.6, 1.1))
				_try_rock(base, 0.02, Vector2(0.6, 1.4))


## Une plante de type `kind` près de `base` (avec la probabilité `chance`).
func _try(kind: StringName, base: Vector2, chance: float, scale_range: Vector2) -> void:
	# Le tirage a toujours lieu : retirer une plante ne décale pas les autres.
	var roll := rng.randf()
	var p := base + Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-7.0, 7.0))
	var size := rng.randf_range(scale_range.x, scale_range.y)
	var yaw := rng.randf() * TAU
	if roll >= chance or not _free(p) or map.coast_distance_at(p.x, p.y) < 8.0 or not _wild_zone(p):
		return
	var surface := map.surface_at(p.x, p.y)
	if surface == Surfaces.Type.SAND or (kind in TRUNKS and surface == Surfaces.Type.GRAVEL):
		return
	var clearance := map.road_clearance_at(p.x, p.y).x
	if clearance < (3.0 if kind in TRUNKS else 1.2):
		return
	if kind in TRUNKS:
		_reserve(p, 1.0)
	var plant := IslandMap.Plant.new()
	plant.kind = kind
	plant.position = Vector3(p.x, map.height_at(p.x, p.y) - 0.1, p.y)
	plant.yaw = yaw
	plant.scale = size
	map.plants.append(plant)


## Le volcan et la brousse (au bord d'un autre quartier, la plante décalée
## pourrait déborder chez lui).
func _wild_zone(p: Vector2) -> bool:
	var zone := map.zone_at(p.x, p.y)
	return zone != null and (zone.id == &"volcan" or zone.id == &"campagne")


func _try_rock(base: Vector2, chance: float, radius_range: Vector2) -> void:
	var roll := rng.randf()
	var p := base + Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-7.0, 7.0))
	var radius := rng.randf_range(radius_range.x, radius_range.y)
	var yaw := rng.randf() * TAU
	var squash := rng.randf_range(0.55, 0.85)
	if roll >= chance or not _wild_zone(p):
		return
	_add_rock(p, radius, yaw, squash)


func _add_rock(p: Vector2, radius: float, yaw: float, squash: float) -> bool:
	if map.coast_distance_at(p.x, p.y) < 6.0 or map.surface_at(p.x, p.y) == Surfaces.Type.SAND:
		return false
	if map.road_clearance_at(p.x, p.y).x < radius + 1.5:
		return false
	var r := ceili(radius / G.OCC_CELL)
	for dj in range(-r, r + 1):
		for di in range(-r, r + 1):
			if not _free(p + Vector2(di, dj) * G.OCC_CELL):
				return false
	_reserve(p, radius)
	var rock := IslandMap.Rock.new()
	rock.radius = radius
	rock.yaw = yaw
	rock.squash = squash
	# Enfoncé d'un bon tiers : un dôme, pas une boule posée.
	rock.position = Vector3(p.x, map.height_at(p.x, p.y) - radius * 0.35, p.y)
	map.rocks.append(rock)
	return true


## Blocs de lave refroidie sur le bord du cratère.
func _place_crater_rocks() -> void:
	for i in 26:
		var a := rng.randf() * TAU
		var r := L.CRATER_RADIUS * rng.randf_range(1.02, 1.35)
		var radius := rng.randf_range(1.2, 3.2)
		var p := L.VOLCANO_CENTER + Vector2(cos(a), sin(a)) * r
		_add_rock(p, radius, rng.randf() * TAU, rng.randf_range(0.6, 0.9))
