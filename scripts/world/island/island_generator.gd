class_name IslandGenerator
extends RefCounted
## Fabrique l'île à partir du plan (IslandLayout) et des quartiers (ZoneData).
##
## Étapes, toutes déterministes (même graine = même île) :
## 1. terres : remplissage du contour de la côte, distance au rivage ;
## 2. quartiers : remplissage des polygones, puis altitude, largeur de plage et
##    relief de chaque quartier, adoucis pour des transitions douces ;
## 3. altitude : plage → plateau du quartier, bosses, volcan, fonds marins ;
## 4. routes : tronçons entre carrefours, virages adoucis, profil en long
##    lissé, terrain aplani dessous ;
## 5. sols (sable, terre, boue, gravier...) ;
## 6. bâtiments, places de parking et palmiers le long des routes ;
## 7. graphe routier (GPS) et lieux nommés.

const L := preload("res://scripts/world/island/island_layout.gd")
## Altitude du sable au ras de l'eau (m).
const SHORE_HEIGHT := 0.6
## Distance (m) sur laquelle la plage monte de 0 à SHORE_HEIGHT depuis l'eau.
const SHORE_RAMP := 6.0
## Le terrain est aplani sous la route jusqu'à cette distance au-delà du bord
## (au moins la diagonale d'une maille, sinon il percerait la chaussée)...
const ROAD_CORE := 12.0
## ... puis rejoint le relief naturel sur cette distance.
const ROAD_BLEND := 18.0
## Le terrain sous la chaussée est un peu plus bas qu'elle.
const ROAD_SINK := 0.15
## Bas-côté autour du disque d'un carrefour (`IslandBuilder.SHOULDER`), plus une marge.
const JUNCTION_SHOULDER := 2.0
## Longueur sur laquelle une route quitte le niveau d'un carrefour pour son profil.
const JUNCTION_RAMP := 16.0
## Pente ajoutée au plus par ces raccords (la rampe s'allonge au besoin).
const JUNCTION_EXTRA_GRADE := 0.025
## Deux routes qui partent en V du même carrefour suivent le même profil tant
## qu'elles se chevauchent, sur cette longueur au plus.
const JUNCTION_CROWD_MAX := 60.0
## Palier plat autour d'un carrefour, au-delà de son disque, sur une colline (m).
const CITY_LANDING := 5.0
## Le terrain reste au moins d'autant sous un tablier (m).
const DECK_CLEARANCE := 0.9
## Un viaduc rejoint la pente de la colline sur cette longueur (m).
const CITY_RAMP := 50.0
## Pas d'échantillonnage des routes (m).
const SAMPLE_STEP := 4.0
## Trottoir entre la chaussée et les bâtiments (m).
const SIDEWALK := 2.0
## Maille de la grille d'occupation (bâtiments, palmiers, routes) en m.
const OCC_CELL := 2.0
## Distance au rivage calculée exactement jusqu'à ce nombre de mailles.
const EXACT_COAST_CELLS := 6.0
const COAST_GRID := 64.0
## Altitude minimale d'une route (au-dessus de la mer).
const ROAD_MIN_HEIGHT := 1.2
## Grille d'occupation : 1 = route et trottoir, 2 = bâtiment ou palmier,
## 3 = mobilier urbain (le mobilier se pose sur le trottoir, pas dans le reste).
const OCC_ROAD := 1
const OCC_SOLID := 2
const OCC_FURNITURE := 3
## Distances au bord de la chaussée (m) : passants, lampadaires, bancs...
const WALK_OFFSET := 1.1
const CURB_OFFSET := 0.25
const BENCH_OFFSET := 2.75
const ZONE_BLUR_RADIUS := 6
const ZONE_BLUR_PASSES := 3
## Volcan : la jungle monte jusqu'à cette altitude (m), la roche volcanique
## commence à celle-ci ; entre les deux, broussailles et terre.
const JUNGLE_UP_TO := 75.0
const VOLCANIC_ROCK_FROM := 112.0

var map := IslandMap.new()
## Durée de chaque étape (ms), pour suivre les performances.
var timings := {}
## Pente maximale (en %) de chaque type de route, mesurée après lissage.
var max_grades := {}
## Affiche la durée de chaque étape.
var verbose := false

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _land := PackedByteArray()
var _zone_raw := PackedByteArray()
var _zone_index := {}
var _base := PackedFloat32Array()
var _beach := PackedFloat32Array()
var _relief := PackedFloat32Array()
var _occ := PackedByteArray()
var _occ_size := Vector2i.ZERO
var _node_height := {}
var _key_nodes := {}
var _chains: Array[Dictionary] = []
var _clock := 0
var _junction_points := PackedVector2Array()
## Placement des boutiques et des services : sur le réseau d'avant les
## ronds-points et les rues ajoutées. Leurs tirages suivent les places
## candidates le long des routes ; un rond-point plus large ou un carrefour
## de plus en aurait retiré quelques-unes, et tout le reste de la liste aurait
## bougé (la Poste, la déchetterie, la bijouterie...).
var _before_rings := false
## Jalon « Rues » : les routes d'avant les rues ajoutées (`added`), coupées à
## leurs seuls carrefours d'avant. Boutiques et services s'y placent (mêmes
## places candidates, même tirage) ; ce qui tomberait sur une rue nouvelle
## cherche plus loin. `_legacy_junctions` : [position, rayon sans les
## ronds-points, rayon réel].
var _legacy_roads: Array[IslandMap.Road] = []
var _legacy_trims := {}
var _legacy_junctions: Array = []
## Voie rapide : profil qu'elle aurait au sol (pour recalculer `lift` après le
## raccord aux carrefours).
var _viaduct_ground := {}



## Part des places de stationnement sur les rues ajoutées (jalon « Rues ») :
## autant de voitures garées autour d'elle qu'avant, ou presque (chacune coûte
## une dizaine d'appels de dessin).
const ADDED_PARKING := 0.5
## Hauteur de la bordure de l'îlot d'un rond-point (m).
const ROUNDABOUT_CURB := 0.3


func generate() -> IslandMap:
	_rng.seed = L.SEED
	_noise.seed = L.SEED
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0 / 260.0
	_noise.fractal_octaves = 3
	_detail.seed = L.SEED + 1
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_detail.frequency = 1.0 / 70.0
	map.setup(L.GRID_ORIGIN, L.CELL, L.GRID_CELLS)
	_clock = Time.get_ticks_usec()
	if map.zones.is_empty():
		load_zones()
	_rasterize_land()
	_lap("terres")
	_distance_field()
	_lap("rivage")
	_rasterize_zones()
	_zone_fields()
	_lap("quartiers")
	_compute_heights()
	Relief.add_wild(map, _planned_axes())
	_lap("altitude")
	_build_chains()
	_flatten_under_roads()
	_lap("routes")
	_compute_surfaces()
	_lap("sols")
	_init_occupancy()
	var docks := Docks.new()
	docks.reserve(self)
	var seaside := Seaside.new()
	seaside.reserve(self)
	var golf := GolfCourse.new()
	golf.reserve(self)
	var wild_coast := WildCoast.new()
	wild_coast.reserve(self)
	_before_rings = true
	_place_shops()
	_place_services()
	_before_rings = false
	# Magasins d'après la 1.9 : sur les rues d'aujourd'hui, après tout le reste.
	_place_shops(L.STORES, 181)
	_place_buildings()
	_place_parking()
	_place_palms()
	_lap("bâtiments")
	_place_furniture()
	_place_beach_spots()
	_place_storefronts()
	_place_grime()
	_lap("mobilier")
	_place_back_rows()
	_lap("arrière-cours")
	_fill_blocks()
	_lap("cœurs d'îlots")
	_dress_buildings()
	_lap("toits")
	StreetInfra.new().place(self)
	_lap("équipements")
	_build_graph()
	_place_landmarks()
	_lap("graphe")
	Wilds.new().place(self)
	wild_coast.place(self)
	_lap("tout-terrain")
	docks.place(self)
	_lap("port")
	seaside.place(self)
	_lap("plage et marina")
	golf.place(self)
	_lap("golf")
	Villas.new().place(self)
	_lap("villas")
	_place_mall()
	_place_heist_points()
	_lap("centre commercial")
	Islet.new().place(self)
	_lap("îlot")
	Helipads.place(self)
	_lap("hélistations")
	StreetClutter.new().place(self)
	StreetLife.new().place(self)
	BuildingMassing.new().place(self)
	_lap("volumes")
	AlleyClutter.new().place(self)
	_lap("ruelles")
	_plant_roundabouts()
	Roadworks.new().place(self)
	Collectibles.new().place(self)
	StreetDressing.new().place(self)
	_lap("collection")
	return map


## Quatre palmiers sur l'îlot de chaque rond-point (jalon « Monde »), autour
## de la fontaine.
func _plant_roundabouts() -> void:
	for j in map.junctions:
		if not j.is_roundabout():
			continue
		for k in 4:
			var a := TAU * (k + 0.5) / 4.0
			var at := j.position + Vector3(cos(a), 0.0, sin(a)) * j.island * 0.62 + Vector3.UP * ROUNDABOUT_CURB
			map.palms.append(Transform3D(Basis(Vector3.UP, a * 1.7).scaled(Vector3.ONE * 0.9), at))


## Graine d'un tirage local (une route, un immeuble, un bout de la grille) :
## chaque passe repart de là, si bien qu'un ajout quelque part sur l'île ne
## décale pas ce qui est tiré ailleurs.
static func local_seed(salt: int, a: int, b: int = 0, c: int = 0) -> int:
	return hash(Vector4i(L.SEED + salt, a, b, c))


## Graine propre à un point du plan (au huitième de mètre).
static func spot_seed(salt: int, p: Vector3, extra: int = 0) -> int:
	return local_seed(salt, roundi(p.x * 8.0), roundi(p.z * 8.0), extra)


func _lap(step: String) -> void:
	var now := Time.get_ticks_usec()
	timings[step] = (now - _clock) / 1000.0
	if OS.is_debug_build() and verbose:
		print("  île : %s en %.0f ms" % [step, timings[step]])
	_clock = now


# --- 1. Terres et rivage -------------------------------------------------------

## Charge les quartiers. À appeler sur le fil principal avant de lancer
## `generate()` dans un autre fil : charger des ressources hors du fil principal
## pendant que celui-ci exécute des scripts fait planter Godot.
func load_zones() -> void:
	var ids: Array[StringName] = [L.ZONE_DEFAULT]
	for z in L.ZONES:
		ids.append(z["id"])
	for id in ids:
		var zone := load("res://data/zones/%s.tres" % id) as ZoneData
		map.zones.append(zone)
		_zone_index[id] = map.zones.size()


## Lignes de mailles couvertes par un polygone : [rangée, début, fin] inclus.
func _polygon_spans(polygon: PackedVector2Array) -> Array[Vector3i]:
	var spans: Array[Vector3i] = []
	var n := polygon.size()
	for j in map.depth:
		var z := map.origin.y + j * map.cell
		var xs: Array[float] = []
		for e in n:
			var a := polygon[e]
			var b := polygon[(e + 1) % n]
			if (a.y <= z and z < b.y) or (b.y <= z and z < a.y):
				xs.append(a.x + (z - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for p in range(0, xs.size() - 1, 2):
			var i0 := maxi(ceili((xs[p] - map.origin.x) / map.cell), 0)
			var i1 := mini(floori((xs[p + 1] - map.origin.x) / map.cell), map.width - 1)
			if i1 >= i0:
				spans.append(Vector3i(j, i0, i1))
	return spans


func _rasterize_land() -> void:
	_land.resize(map.width * map.depth)
	_land.fill(0)
	for polygon in L.coast_polygons():
		for s in _polygon_spans(polygon):
			var row := s.x * map.width
			for i in range(s.y, s.z + 1):
				_land[row + i] = 1


## Distance au rivage par transformée de chanfrein (deux passes), puis un peu
## de bruit pour que la côte ne soit pas trop régulière.
func _distance_field() -> void:
	var w := map.width
	var d := map.depth
	var n := w * d
	var dist := PackedFloat32Array()
	dist.resize(n)
	const FAR := 1.0e6
	const DIAG := 1.41421
	# Les mailles au bord (voisine de l'autre type) partent à une demi-maille.
	for j in d:
		for i in w:
			var k := j * w + i
			var me := _land[k]
			var edge := (i > 0 and _land[k - 1] != me) or (i < w - 1 and _land[k + 1] != me) \
					or (j > 0 and _land[k - w] != me) or (j < d - 1 and _land[k + w] != me)
			dist[k] = 0.5 if edge else FAR
	for j in d:
		for i in w:
			var k := j * w + i
			var v := dist[k]
			if i > 0:
				v = minf(v, dist[k - 1] + 1.0)
			if j > 0:
				v = minf(v, dist[k - w] + 1.0)
				if i > 0:
					v = minf(v, dist[k - w - 1] + DIAG)
				if i < w - 1:
					v = minf(v, dist[k - w + 1] + DIAG)
			dist[k] = v
	for j in range(d - 1, -1, -1):
		for i in range(w - 1, -1, -1):
			var k := j * w + i
			var v := dist[k]
			if i < w - 1:
				v = minf(v, dist[k + 1] + 1.0)
			if j < d - 1:
				v = minf(v, dist[k + w] + 1.0)
				if i < w - 1:
					v = minf(v, dist[k + w + 1] + DIAG)
				if i > 0:
					v = minf(v, dist[k + w - 1] + DIAG)
			dist[k] = v
	# Près du rivage, la distance exacte au polygone de la côte : la transformée
	# seule fait des marches d'escalier de la taille d'une maille.
	var grid := _coast_segment_grid()
	for j in d:
		for i in w:
			var k := j * w + i
			var p := map.vertex_position(i, j)
			var meters := dist[k] * map.cell
			if dist[k] <= EXACT_COAST_CELLS:
				var exact := _exact_coast_distance(p, grid)
				if exact < INF:
					var t := clampf((dist[k] - (EXACT_COAST_CELLS - 2.0)) / 2.0, 0.0, 1.0)
					meters = lerpf(exact, meters, t)
			var signed := meters * (1.0 if _land[k] else -1.0)
			# Les quais (port, marina) sont droits : pas de bruit le long.
			var straight := maxf(Docks.straight_coast(p), Seaside.straight_coast(p))
			map.coast[k] = signed + _detail.get_noise_2d(p.x * 0.6, p.y * 0.6) * 10.0 * (1.0 - straight)


## Segments de la côte rangés par cases de COAST_GRID mètres : chaque case
## connaît tous les segments à moins de EXACT_COAST_CELLS mailles d'elle.
func _coast_segment_grid() -> Dictionary:
	var grid := {}
	var reach := (EXACT_COAST_CELLS + 1.0) * map.cell
	for polygon in L.coast_polygons():
		var n := polygon.size()
		for e in n:
			var a := polygon[e]
			var b := polygon[(e + 1) % n]
			var lo := Vector2i(((a.min(b) - Vector2(reach, reach)) / COAST_GRID).floor())
			var hi := Vector2i(((a.max(b) + Vector2(reach, reach)) / COAST_GRID).floor())
			for cz in range(lo.y, hi.y + 1):
				for cx in range(lo.x, hi.x + 1):
					# Un tableau « Packed » est copié quand on le sort du
					# dictionnaire : on le modifie puis on le remet.
					var cell := Vector2i(cx, cz)
					var list: PackedVector2Array = grid.get(cell, PackedVector2Array())
					list.append(a)
					list.append(b)
					grid[cell] = list
	return grid


func _exact_coast_distance(p: Vector2, grid: Dictionary) -> float:
	var segments: PackedVector2Array = grid.get(Vector2i((p / COAST_GRID).floor()), PackedVector2Array())
	var best := INF
	for s in range(0, segments.size(), 2):
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, segments[s], segments[s + 1])))
	return best


# --- 2. Quartiers ---------------------------------------------------------------

func _rasterize_zones() -> void:
	var n := map.width * map.depth
	_zone_raw.resize(n)
	_zone_raw.fill(_zone_index[L.ZONE_DEFAULT])
	for z in L.ZONES:
		var id: int = _zone_index[z["id"]]
		for s in _polygon_spans(PackedVector2Array(z["polygon"])):
			var row := s.x * map.width
			for i in range(s.y, s.z + 1):
				_zone_raw[row + i] = id
	for k in n:
		map.zone_ids[k] = _zone_raw[k] if map.coast[k] > 0.0 else IslandMap.SEA


func _zone_fields() -> void:
	var n := map.width * map.depth
	_base.resize(n)
	_beach.resize(n)
	_relief.resize(n)
	for k in n:
		var zone := map.zones[_zone_raw[k] - 1]
		_base[k] = zone.base_height
		_beach[k] = zone.beach_width
		_relief[k] = zone.relief
	for pass_index in ZONE_BLUR_PASSES:
		_base = _box_blur(_base, ZONE_BLUR_RADIUS)
		_beach = _box_blur(_beach, ZONE_BLUR_RADIUS)
		_relief = _box_blur(_relief, ZONE_BLUR_RADIUS)


## Flou en boîte séparable (moyenne glissante), en O(n).
func _box_blur(src: PackedFloat32Array, radius: int) -> PackedFloat32Array:
	var w := map.width
	var d := map.depth
	var tmp := PackedFloat32Array()
	tmp.resize(src.size())
	var span := 2 * radius + 1
	for j in d:
		var row := j * w
		var sum := 0.0
		for i in range(-radius, radius + 1):
			sum += src[row + clampi(i, 0, w - 1)]
		for i in w:
			tmp[row + i] = sum / span
			sum += src[row + mini(i + radius + 1, w - 1)] - src[row + maxi(i - radius, 0)]
	var out := PackedFloat32Array()
	out.resize(src.size())
	for i in w:
		var sum := 0.0
		for j in range(-radius, radius + 1):
			sum += tmp[clampi(j, 0, d - 1) * w + i]
		for j in d:
			out[j * w + i] = sum / span
			sum += tmp[mini(j + radius + 1, d - 1) * w + i] - tmp[maxi(j - radius, 0) * w + i]
	return out


# --- 3. Altitude ----------------------------------------------------------------

func _compute_heights() -> void:
	for j in map.depth:
		for i in map.width:
			var k := j * map.width + i
			var p := map.vertex_position(i, j)
			var d := map.coast[k]
			var beach := maxf(_beach[k], 4.0)
			var base := _base[k]
			# Côte sauvage (Relief) : plateau relevé et falaise, sauf au fond des
			# criques, en sable et en pente.
			var wild := Relief.wild_coast(p) if absf(d) < Relief.CLIFF_INLAND.y else 0.0
			if wild > 0.0:
				beach = lerpf(beach, Relief.CLIFF_SHORE, wild)
				base += Relief.CLIFF_LIFT * wild * (1.0 - smoothstep(Relief.CLIFF_INLAND.x, Relief.CLIFF_INLAND.y, d))
				for cove: Array in Relief.COVES:
					var gap := p.distance_to(cove[0])
					var reach: float = cove[1]
					if gap < reach + 20.0:
						beach = lerpf(float(cove[2]), beach, smoothstep(reach * 0.45, reach + 20.0, gap))
			var h: float
			# L'altitude est continue au rivage (0 m pile au bord de l'eau) : un
			# saut entre deux sommets ferait suivre à la ligne d'eau les mailles
			# de la grille, en escalier.
			if d >= 0.0:
				var t := smoothstep(0.0, beach, d)
				var bumps := _noise.get_noise_2d(p.x, p.y) * _relief[k]
				var shore := SHORE_HEIGHT * clampf(d / SHORE_RAMP, 0.0, 1.0)
				h = lerpf(shore, base + bumps, t)
				h += volcano_height(p) * smoothstep(0.0, 40.0, d)
				h += quarry_height(p)
				h += Islet.hill_height(p) * smoothstep(0.0, 30.0, d)
				# Terre-plein du port, esplanade de la marina : plats, au niveau du quai.
				h = lerpf(h, L.PORT_LEVEL, Docks.port_flatten(p))
				h = lerpf(h, L.MARINA_LEVEL, Seaside.marina_flatten(p))
				var cave := WildCoast.cave_floor(p)
				if not is_nan(cave):
					h = cave
			else:
				# Fonds marins : pente douce devant une plage, chute rapide de
				# 5 m au pied d'une falaise ou d'un quai.
				var depth := -d
				if beach < 15.0:
					h = -(minf(depth * 0.8, 5.0) + maxf(depth - 6.25, 0.0) * 0.12)
				else:
					h = -depth * 0.12
				h = maxf(h, -30.0)
				# Au pied du quai, l'eau est profonde (le cargo y mouille).
				if Docks.in_port_water(p):
					h = minf(h, Docks.QUAY_DEPTH)
				elif Seaside.in_marina_water(p):
					h = minf(h, Seaside.MARINA_WATER_DEPTH)
			map.heights[k] = h


static func volcano_height(p: Vector2) -> float:
	var r := p.distance_to(L.VOLCANO_CENTER)
	if r >= L.VOLCANO_RADIUS:
		return 0.0
	var cone := L.VOLCANO_HEIGHT * pow(1.0 - r / L.VOLCANO_RADIUS, 1.4)
	# Cratère : une cuvette sous le bord (CRATER_RADIUS), qui rejoint le cône
	# en arête vive. Hors du cratère, la cuvette prolongée passe au-dessus du
	# cône : le plus bas des deux donne les deux.
	var rim := L.VOLCANO_HEIGHT * pow(1.0 - L.CRATER_RADIUS / L.VOLCANO_RADIUS, 1.4)
	var bowl := rim - L.CRATER_DEPTH * (1.0 - pow(r / L.CRATER_RADIUS, 2.0))
	return minf(cone, bowl)


## La carrière : une cuvette au fond plat, aux bords en pente roulable.
static func quarry_height(p: Vector2) -> float:
	var r := p.distance_to(L.QUARRY_CENTER)
	if r >= L.QUARRY_RADIUS:
		return 0.0
	return -L.QUARRY_DEPTH * smoothstep(L.QUARRY_RADIUS, L.QUARRY_RADIUS * 0.55, r)


## Altitude du terrain lissée sur un petit disque (pour les routes).
func _smoothed_height(p: Vector2, radius: float) -> float:
	var sum := 0.0
	for o: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
			Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
		sum += map.height_at(p.x + o.x * radius, p.y + o.y * radius)
	return sum / 9.0


# --- 4. Routes ------------------------------------------------------------------

## Axes des routes du plan que les collines sauvages laissent en paix (toutes,
## sauf celles qui les gravissent).
func _planned_axes() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for def in L.ROADS:
		if def.get("climbs", false):
			continue
		var pts := PackedVector2Array()
		for node: StringName in def["nodes"]:
			pts.append(L.NODES[node])
		out.append(_chaikin(pts, 2))
	return out


## Pont (`L.BRIDGES`) qui porte la route en `p` : [centre, demi-portée], ou vide.
static func _bridge_at(p: Vector2) -> Array:
	for bridge: Array in L.BRIDGES:
		if p.distance_to(bridge[0]) < float(bridge[1]):
			return bridge
	return []


func _build_chains() -> void:
	# Un carrefour est un point utilisé par plusieurs routes, ou une extrémité.
	var degree := {}
	var users := {}
	for road_index in L.ROADS.size():
		var nodes: Array = L.ROADS[road_index]["nodes"]
		for idx in nodes.size():
			var node: StringName = nodes[idx]
			var add := 1 if idx == 0 or idx == nodes.size() - 1 else 2
			degree[node] = degree.get(node, 0) + add
			if not users.has(node):
				users[node] = {}
			users[node][road_index] = true
	for node: StringName in degree:
		if degree[node] != 2 or users[node].size() >= 2:
			_key_nodes[node] = degree[node]
	for node: StringName in _key_nodes:
		var p: Vector2 = L.NODES[node]
		_node_height[node] = maxf(_smoothed_height(p, 14.0), ROAD_MIN_HEIGHT)

	for road in L.ROADS:
		var nodes: Array = road["nodes"]
		var chain: Array[StringName] = [nodes[0]]
		for idx in range(1, nodes.size()):
			chain.append(nodes[idx])
			if _key_nodes.has(nodes[idx]):
				_add_chain(road, chain)
				chain = [nodes[idx]]

	# Carrefours : un disque d'asphalte à chaque croisement.
	for node: StringName in _key_nodes:
		if _key_nodes[node] < 2:
			continue
		var radius := 0.0
		for c in _chains:
			if c["from"] == node or c["to"] == node:
				radius = maxf(radius, (c["road"] as IslandMap.Road).half_width)
		var j := IslandMap.Junction.new()
		j.node = node
		var p: Vector2 = L.NODES[node]
		j.position = Vector3(p.x, _node_height[node], p.y)
		j.radius = radius + 1.5
		if L.ROUNDABOUTS.has(node):
			j.radius = maxf(j.radius, float(L.ROUNDABOUTS[node]))
			j.island = j.radius - L.RING_WIDTH
			map.graph.rings[Vector2(j.position.x, j.position.z)] = j.ring_lane()
		map.junctions.append(j)
		for c in _chains:
			var road: IslandMap.Road = c["road"]
			# La chaussée commence sous le disque, sur toute sa largeur : coupée
			# plus loin, ses coins dépassaient du disque (rebord de 15 à 25 cm).
			var trim := minf(j.radius - 1.0, sqrt(maxf(j.radius * j.radius - road.half_width * road.half_width, 0.0)) - 0.5)
			trim = maxf(trim, 0.5)
			if c["from"] == node:
				road.trim_start = maxf(road.trim_start, trim)
			if c["to"] == node:
				road.trim_end = maxf(road.trim_end, trim)
	for j in map.junctions:
		_ease_into_junction(j)
	_build_legacy()
	_climb_city_hills()
	Relief.add_city_hills(map)
	for road in map.roads:
		if road.bridge:
			_lift_bridge(road)
	# Hauteur au-dessus du terrain naturel, sous l'axe et sous les deux bords :
	# là où la chaussée passe dessous, on creuse comme pour une route ordinaire.
	for road: IslandMap.Road in _viaduct_ground:
		var n := road.points.size()
		for i in n:
			var p := road.points[i]
			var q := road.points[mini(i + 1, n - 1)] - road.points[maxi(i - 1, 0)]
			var side := Vector2(-q.z, q.x).normalized() * (road.half_width + IslandMap.SHOULDER)
			var ground := map.height_at(p.x, p.z)
			for k: float in [-1.0, 1.0]:
				ground = maxf(ground, map.height_at(p.x + side.x * k, p.z + side.y * k))
			road.lift[i] = maxf(p.y - ground, 0.0)


## Les collines des villes (Relief.CITY_HILLS) s'ajoutent au profil des routes
## une fois raccordées aux carrefours : le disque de chacun reste plat, et la
## montée se fait entre les deux, sur toute la longueur qui reste (en marches
## d'escalier, comme à San Francisco).
func _climb_city_hills() -> void:
	var flat := {}
	for j in map.junctions:
		j.position.y += Relief.city_height(Vector2(j.position.x, j.position.z))
		flat[j.node] = j.radius + CITY_LANDING
	for road in map.roads:
		var n := road.points.size()
		var total := road.length()
		var a := minf(float(flat.get(road.from_node, 0.0)), total * 0.3)
		var z := minf(float(flat.get(road.to_node, 0.0)), total * 0.3)
		var rise := PackedFloat32Array()
		var any := false
		for i in n:
			var s := clampf((road.distances[i] - a) / maxf(total - a - z, 1.0), 0.0, 1.0) * total
			var k := clampi(road.distances.bsearch(s), 1, n - 1)
			var t := (s - road.distances[k - 1]) / maxf(road.distances[k] - road.distances[k - 1], 0.0001)
			var p := road.points[k - 1].lerp(road.points[k], clampf(t, 0.0, 1.0))
			rise.append(Relief.city_height(Vector2(p.x, p.z)))
			any = any or rise[i] > 0.0
		if not any:
			continue
		if road.elevated:
			# Le viaduc suit la colline elle-même (le terrain dessous n'est pas
			# aplani) ; il quitte en douceur le palier de ses carrefours.
			for i in n:
				var p := road.points[i]
				var own := Relief.city_height(Vector2(p.x, p.z))
				var from := lerpf(rise[0], own, smoothstep(a, a + CITY_RAMP, road.distances[i]))
				rise[i] = lerpf(rise[n - 1], from, smoothstep(z, z + CITY_RAMP, total - road.distances[i]))
		var smooth := _moving_average(rise, 1)
		for i in n:
			var s := road.distances[i]
			var on_disc := s < a - CITY_LANDING + JUNCTION_SHOULDER or total - s < z - CITY_LANDING + JUNCTION_SHOULDER
			var p := road.points[i]
			p.y += rise[i] if on_disc or i == 0 or i == n - 1 else smooth[i]
			road.points[i] = p


## Hauteur du tablier d'un pont au-dessus du terrain creusé dessous (0 hors de
## la portée : là, la route est posée au sol comme les autres).
func _lift_bridge(road: IslandMap.Road) -> void:
	road.lift.resize(road.points.size())
	road.lift.fill(0.0)
	for i in road.points.size():
		var p := road.points[i]
		if not _bridge_at(Vector2(p.x, p.z)).is_empty():
			road.lift[i] = maxf(p.y - map.height_at(p.x, p.z), 0.0)


## Le disque d'un carrefour est plat, à la hauteur du nœud : une route qui y
## arrivait en pente faisait une marche de 20 à 50 cm à son bord, et deux pistes
## qui en partent en V se chevauchaient à des hauteurs différentes (jusqu'à
## 1,3 m). Les routes qui se chevauchent en le quittant suivent la moyenne de
## leurs profils, puis reprennent chacune le sien ; toutes partent à plat du
## bord du disque et rejoignent leur profil sur une rampe assez longue pour ne
## pas trop ajouter à la pente (`JUNCTION_EXTRA_GRADE`).
func _ease_into_junction(j: IslandMap.Junction) -> void:
	var ends := []
	for c in _chains:
		if c["from"] == j.node:
			ends.append([c["road"], true])
		if c["to"] == j.node:
			ends.append([c["road"], false])
	var rim := j.radius + JUNCTION_SHOULDER
	# Profils d'origine, lus depuis le carrefour.
	var profiles := []
	for e in ends:
		profiles.append(_profile_from_end(e[0], e[1]))
	# Longueur sur laquelle la chaussée de chaque route chevauche celle d'une
	# autre route du carrefour, et lesquelles.
	var crowd := []
	var partners := []
	for e in ends:
		var road: IslandMap.Road = e[0]
		var n := road.points.size()
		var total := road.distances[n - 1]
		var reach := 0.0
		var with := {}
		for k in n:
			var idx: int = k if e[1] else n - 1 - k
			var s: float = road.distances[idx] if e[1] else total - road.distances[idx]
			if s > minf(total * 0.4, JUNCTION_CROWD_MAX):
				break
			var p := Vector2(road.points[idx].x, road.points[idx].z)
			var crowded := false
			for o in ends.size():
				var other: IslandMap.Road = ends[o][0]
				if other == road and ends[o][1] == e[1]:
					continue
				if _distance_to_road_end(other, ends[o][1], p) < road.half_width + other.half_width:
					crowded = true
					with[o] = true
			if not crowded:
				break
			reach = s
		crowd.append(reach)
		partners.append(with.keys())
	for i in ends.size():
		var road: IslandMap.Road = ends[i][0]
		var from_start: bool = ends[i][1]
		var n := road.points.size()
		var total := road.distances[n - 1]
		var limit := total * 0.5
		var shared: float = crowd[i] if crowd[i] > rim else 0.0
		var group: Array = [i]
		if shared > 0.0:
			group.append_array(partners[i])
		# Deux rampes qui peuvent se superposer : chacune la moitié de la pente
		# ajoutée permise.
		var extra := JUNCTION_EXTRA_GRADE * (0.5 if group.size() > 1 else 1.0)
		var part_end := 0.0
		if group.size() > 1:
			var gap_end := absf(_group_gap(profiles, group, i, shared))
			part_end = minf(shared + maxf(JUNCTION_RAMP, 1.5 * gap_end / extra), limit)
		# Profil visé : la moyenne du groupe tant qu'elles se chevauchent, puis
		# le sien (l'écart est rattrapé à pente ajoutée bornée) ; puis la hauteur du disque à son bord, rattrapée de la même façon.
		var offset := _group_base(profiles, group, i, rim, shared, part_end) - j.position.y
		var ramp := clampf(1.5 * absf(offset) / extra, JUNCTION_RAMP, maxf(limit - rim, 1.0))
		var reach := minf(maxf(part_end, rim + ramp), limit)
		for idx in n:
			var s: float = road.distances[idx] if from_start else total - road.distances[idx]
			if s >= reach:
				continue
			if s < rim:
				road.points[idx].y = j.position.y
			else:
				road.points[idx].y = _group_base(profiles, group, i, s, shared, part_end) - offset * (1.0 - smoothstep(rim, rim + ramp, s))


## Écart entre le profil de la route `i` et la moyenne de son groupe en `s`.
static func _group_gap(profiles: Array, group: Array, i: int, s: float) -> float:
	var sum := 0.0
	for g: int in group:
		sum += _height_on_profile(profiles[g], s)
	return _height_on_profile(profiles[i], s) - sum / group.size()


## Hauteur visée par la route `i` en `s` : la moyenne de son groupe jusqu'à
## `shared`, puis la sienne, atteinte en `part_end`.
static func _group_base(profiles: Array, group: Array, i: int, s: float, shared: float, part_end: float) -> float:
	var own := _height_on_profile(profiles[i], s)
	if group.size() < 2:
		return own
	return own - _group_gap(profiles, group, i, s) * (1.0 - smoothstep(shared, part_end, s))


## Altitudes d'une route lues depuis une de ses extrémités : [distances, hauteurs].
static func _profile_from_end(road: IslandMap.Road, from_start: bool) -> Array:
	var n := road.points.size()
	var total := road.distances[n - 1]
	var ds := PackedFloat32Array()
	var hs := PackedFloat32Array()
	for k in n:
		var idx: int = k if from_start else n - 1 - k
		ds.append(road.distances[idx] if from_start else total - road.distances[idx])
		hs.append(road.points[idx].y)
	return [ds, hs]


static func _height_on_profile(profile: Array, s: float) -> float:
	var ds: PackedFloat32Array = profile[0]
	var hs: PackedFloat32Array = profile[1]
	var n := ds.size()
	if s <= ds[0]:
		return hs[0]
	if s >= ds[n - 1]:
		return hs[n - 1]
	var i := clampi(ds.bsearch(s), 1, n - 1)
	return lerpf(hs[i - 1], hs[i], (s - ds[i - 1]) / maxf(ds[i] - ds[i - 1], 0.0001))


## Distance de `p` à la moitié d'une route du côté de l'extrémité donnée.
static func _distance_to_road_end(road: IslandMap.Road, from_start: bool, p: Vector2) -> float:
	var n := road.points.size()
	var total := road.distances[n - 1]
	var best := INF
	for i in range(1, n):
		var s := road.distances[i - 1] if from_start else total - road.distances[i]
		if s > 60.0:
			continue
		var a := Vector2(road.points[i - 1].x, road.points[i - 1].z)
		var b := Vector2(road.points[i].x, road.points[i].z)
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


## Routes où se placent boutiques et services : celles d'avant le jalon
## « Rues » pendant leur placement, les vraies ensuite.
func _placement_roads() -> Array[IslandMap.Road]:
	return _legacy_roads if _before_rings else map.roads


## Le réseau d'avant le jalon « Rues » (sans les routes `added`), en plan
## seulement : tronçons coupés aux carrefours d'avant (un nœud inséré dans une
## rue droite pour la croiser n'y est qu'un point de passage), points lissés
## et rééchantillonnés comme les vrais, rognures et rayons d'avant les
## ronds-points (les routes de la voie rapide n'élargissent pas un carrefour).
func _build_legacy() -> void:
	var defs: Array = L.ROADS.filter(func(r: Dictionary) -> bool: return not r.get("added", false))
	var degree := {}
	var users := {}
	for ri in defs.size():
		var nodes: Array = defs[ri]["nodes"]
		for idx in nodes.size():
			var node: StringName = nodes[idx]
			degree[node] = degree.get(node, 0) + (1 if idx == 0 or idx == nodes.size() - 1 else 2)
			if not users.has(node):
				users[node] = {}
			users[node][ri] = true
	var keys := {}
	for node: StringName in degree:
		if degree[node] != 2 or users[node].size() >= 2:
			keys[node] = degree[node]
	var chains: Array = []
	for def: Dictionary in defs:
		var nodes: Array = def["nodes"]
		var chain: Array[StringName] = [nodes[0]]
		for idx in range(1, nodes.size()):
			chain.append(nodes[idx])
			if keys.has(nodes[idx]):
				var pts := PackedVector2Array()
				for node in chain:
					pts.append(L.NODES[node])
				pts = _resample(_chaikin(pts, 3), SAMPLE_STEP)
				var road := IslandMap.Road.new()
				road.name = def["name"]
				road.type = def["type"]
				road.half_width = L.ROAD_TYPES[road.type]["half_width"]
				road.bare = def.get("bare", false)
				road.elevated = def.get("elevated", false)
				road.from_node = chain[0]
				road.to_node = chain[chain.size() - 1]
				var dist := 0.0
				for i in pts.size():
					if i > 0:
						dist += pts[i].distance_to(pts[i - 1])
					road.distances.append(dist)
					road.points.append(Vector3(pts[i].x, 0.0, pts[i].y))
				_legacy_roads.append(road)
				chains.append(road)
				chain = [nodes[idx]]
	for node: StringName in keys:
		if keys[node] < 2:
			continue
		var radius := 0.0
		var plain_radius := 0.0
		for r: IslandMap.Road in chains:
			if r.from_node == node or r.to_node == node:
				radius = maxf(radius, r.half_width)
				if not r.elevated:
					plain_radius = maxf(plain_radius, r.half_width)
		var plain := plain_radius + 1.5
		var real := radius + 1.5
		if L.ROUNDABOUTS.has(node):
			real = maxf(real, float(L.ROUNDABOUTS[node]))
		_legacy_junctions.append([L.NODES[node] as Vector2, plain, real])
		for r: IslandMap.Road in chains:
			var t := maxf(minf(plain - 1.0, sqrt(maxf(plain * plain - r.half_width * r.half_width, 0.0)) - 0.5), 0.5)
			var cut: Array = _legacy_trims.get(r, [0.0, 0.0])
			if r.from_node == node:
				cut[0] = maxf(cut[0], t)
			if r.to_node == node:
				cut[1] = maxf(cut[1], t)
			_legacy_trims[r] = cut


func _add_chain(road_def: Dictionary, nodes: Array[StringName]) -> void:
	var type: StringName = road_def["type"]
	var spec: Dictionary = L.ROAD_TYPES[type]
	var pts := PackedVector2Array()
	for node in nodes:
		pts.append(L.NODES[node])
	pts = _chaikin(pts, 3)
	pts = _resample(pts, SAMPLE_STEP)

	var road := IslandMap.Road.new()
	road.name = road_def["name"]
	road.type = type
	road.half_width = spec["half_width"]
	road.surface = spec["surface"]
	road.lines = spec["lines"]
	road.from_node = nodes[0]
	road.to_node = nodes[nodes.size() - 1]
	road.bare = road_def.get("bare", false)
	road.elevated = road_def.get("elevated", false)
	road.added = road_def.get("added", false)

	# Profil en long : altitude du terrain lissée, extrémités calées sur les carrefours.
	var n := pts.size()
	var hs := PackedFloat32Array()
	hs.resize(n)
	for i in n:
		hs[i] = _smoothed_height(pts[i], road.half_width + 4.0)
	# Pont : la route passe tout droit au-dessus du vide.
	if type != &"piste" and type != &"piste_avion":
		var first := -1
		for i in n:
			if _bridge_at(pts[i]).is_empty():
				continue
			if first < 0:
				first = i
			if i == n - 1 or _bridge_at(pts[i + 1]).is_empty():
				var a := hs[maxi(first - 1, 0)]
				var b := hs[mini(i + 1, n - 1)]
				for m in range(first, i + 1):
					hs[m] = lerpf(a, b, float(m - first + 1) / float(i - first + 2))
				road.bridge = true
				first = -1
	var window := maxi(int(spec["smooth"] / SAMPLE_STEP), 1)
	hs = _moving_average(_moving_average(hs, window), window)
	var start_fix: float = _node_height.get(road.from_node, hs[0]) - hs[0]
	var end_fix: float = _node_height.get(road.to_node, hs[n - 1]) - hs[n - 1]
	var dist := 0.0
	for i in n:
		if i > 0:
			dist += pts[i].distance_to(pts[i - 1])
		road.distances.append(dist)
	for i in n:
		var t := road.distances[i] / maxf(dist, 0.001)
		var h := maxf(hs[i] + lerpf(start_fix, end_fix, t), ROAD_MIN_HEIGHT)
		# Au port, l'impasse est au niveau du terre-plein qu'elle longe ; à la
		# marina, le Quai des Yachts à celui de l'esplanade.
		h = lerpf(h, L.PORT_LEVEL, Docks.port_flatten(pts[i]))
		h = lerpf(h, L.MARINA_LEVEL, Seaside.marina_road_flatten(pts[i]))
		road.points.append(Vector3(pts[i].x, h, pts[i].y))
	if road.elevated:
		_raise_viaduct(road)
	for i in range(1, n):
		var run := road.distances[i] - road.distances[i - 1]
		if run > 0.5:
			var grade := absf(road.points[i].y - road.points[i - 1].y) / run * 100.0
			max_grades[type] = maxf(max_grades.get(type, 0.0), grade)
	map.roads.append(road)
	_chains.append({"road": road, "from": road.from_node, "to": road.to_node})


## Voie rapide (jalon « Monde ») : la chaussée passe à `VIADUCT_CLEARANCE`
## au-dessus des routes qu'elle croise, sur `VIADUCT_PLATEAU` m de part et
## d'autre, et redescend vers son profil au sol à `VIADUCT_GRADE` ; les deux
## bouts restent au niveau des carrefours. Les routes qui partent des mêmes
## carrefours ne comptent pas (elles la rejoignent, elles ne la croisent pas).
func _raise_viaduct(road: IslandMap.Road) -> void:
	var n := road.points.size()
	var base := PackedFloat32Array()
	var need := PackedFloat32Array()
	base.resize(n)
	need.resize(n)
	need.fill(-INF)
	for i in n:
		base[i] = road.points[i].y
	var reach := road.half_width + 3.0
	for c in _chains:
		var other: IslandMap.Road = c["road"]
		if other == road or other.elevated or other.type == &"piste_avion":
			continue
		if c["from"] in [road.from_node, road.to_node] or c["to"] in [road.from_node, road.to_node]:
			continue
		var gap := reach + other.half_width
		for k in range(1, other.points.size()):
			var a := other.points[k - 1]
			var b := other.points[k]
			var a2 := Vector2(a.x, a.z)
			var ab := Vector2(b.x, b.z) - a2
			for i in n:
				var p := Vector2(road.points[i].x, road.points[i].z)
				var t := clampf((p - a2).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				if p.distance_to(a2 + ab * t) < gap:
					need[i] = maxf(need[i], lerpf(a.y, b.y, t) + L.VIADUCT_CLEARANCE)
	# Palier raccourci là où la rampe n'aurait pas la place de redescendre
	# jusqu'au carrefour.
	var total := road.length()
	var ys := PackedFloat32Array()
	ys.resize(n)
	for i in n:
		var y := base[i]
		for k in n:
			if need[k] == -INF:
				continue
			var sk := road.distances[k]
			var before := clampf(sk - (need[k] - base[0]) / L.VIADUCT_GRADE, 0.0, L.VIADUCT_PLATEAU)
			var after := clampf((total - sk) - (need[k] - base[n - 1]) / L.VIADUCT_GRADE, 0.0, L.VIADUCT_PLATEAU)
			var d := road.distances[i] - sk
			var run := maxf(-d - before, 0.0) if d < 0.0 else maxf(d - after, 0.0)
			y = maxf(y, need[k] - run * L.VIADUCT_GRADE)
		ys[i] = y
	# Cassures de pente arrondies, sans jamais descendre sous le profil au sol.
	ys = _moving_average(ys, 3)
	road.lift.resize(n)
	for i in n:
		var y := maxf(ys[i], base[i])
		if i == 0 or i == n - 1:
			y = base[i]
		road.lift[i] = y - base[i]
		_viaduct_ground[road] = base
		var q := road.points[i]
		q.y = y
		road.points[i] = q


## Coupe les coins (Chaikin) en gardant les extrémités.
static func _chaikin(pts: PackedVector2Array, iterations: int) -> PackedVector2Array:
	for it in iterations:
		if pts.size() < 3:
			return pts
		var out := PackedVector2Array([pts[0]])
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			if i > 0:
				out.append(a.lerp(b, 0.25))
			if i < pts.size() - 2:
				out.append(a.lerp(b, 0.75))
		out.append(pts[pts.size() - 1])
		pts = out
	return pts


## Points régulièrement espacés le long d'une polyligne.
static func _resample(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	var count := maxi(ceili(total / step), 1)
	var spacing := total / count
	var out := PackedVector2Array([pts[0]])
	var seg := 0
	var seg_start := 0.0
	var seg_len := pts[1].distance_to(pts[0]) if pts.size() > 1 else 0.0
	for k in range(1, count):
		var target := k * spacing
		while seg < pts.size() - 2 and seg_start + seg_len < target:
			seg_start += seg_len
			seg += 1
			seg_len = pts[seg + 1].distance_to(pts[seg])
		var t := (target - seg_start) / maxf(seg_len, 0.0001)
		out.append(pts[seg].lerp(pts[seg + 1], clampf(t, 0.0, 1.0)))
	out.append(pts[pts.size() - 1])
	return out


static func _moving_average(values: PackedFloat32Array, radius: int) -> PackedFloat32Array:
	var n := values.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var sum := 0.0
		var count := 0
		for k in range(maxi(i - radius, 0), mini(i + radius + 1, n)):
			sum += values[k]
			count += 1
		out[i] = sum / count
	return out


## Aplanit le terrain sous les routes et les carrefours (un peu sous la chaussée).
func _flatten_under_roads() -> void:
	var n := map.width * map.depth
	var target := PackedFloat32Array()
	target.resize(n)
	var weight := PackedFloat32Array()
	weight.resize(n)
	weight.fill(0.0)
	var best := PackedFloat32Array()
	best.resize(n)
	best.fill(INF)
	for road in map.roads:
		var pts := road.points
		var stride := 4
		var i := 0
		while i < pts.size() - 1:
			var k := mini(i + stride, pts.size() - 1)
			# Une corde qui s'écarte du profil (raccord d'un carrefour, bosse)
			# laisserait le terrain au-dessus ou en dessous de la chaussée.
			while k > i + 1 and _chord_error(pts, i, k) > 0.03:
				k -= 1
			# Sous le viaduc, le terrain reste tel quel.
			if road.raised(i) or road.raised(k):
				k = i + 1
				if road.raised(i) or road.raised(k):
					i = k
					continue
			_flatten_segment(pts[i], pts[k], road.half_width, target, weight, best)
			i = k
	for j in map.junctions:
		_flatten_segment(j.position, j.position + Vector3(0.01, 0, 0), j.radius, target, weight, best)
	for k in n:
		if weight[k] > 0.0:
			# Le terre-plein du port et l'esplanade de la marina restent plats :
			# les rues qui les longent n'y creusent pas.
			var vp := map.vertex_position(k % map.width, k / map.width)
			if Docks.in_port_apron(vp) or Seaside.in_marina_esplanade(vp):
				continue
			map.heights[k] = lerpf(map.heights[k], target[k], weight[k])
	_clear_under_decks()


## Le remblai d'un bout de pont ou de viaduc déborde sous les premières
## travées : là où la route monte, il dépassait du tablier.
func _clear_under_decks() -> void:
	for road in map.roads:
		var reach := road.half_width + map.cell
		for i in road.lift.size():
			if not (road.raised(i - 2) and road.raised(i + 2)):
				continue
			var p := road.points[i]
			for j in range(ceili((p.z - reach - map.origin.y) / map.cell), floori((p.z + reach - map.origin.y) / map.cell) + 1):
				for q in range(ceili((p.x - reach - map.origin.x) / map.cell), floori((p.x + reach - map.origin.x) / map.cell) + 1):
					var k := j * map.width + q
					map.heights[k] = minf(map.heights[k], p.y - DECK_CLEARANCE)


## Écart vertical maximal entre les points `i` à `k` et la corde qui les relie.
static func _chord_error(pts: PackedVector3Array, i: int, k: int) -> float:
	var worst := 0.0
	for m in range(i + 1, k):
		var t := float(m - i) / float(k - i)
		worst = maxf(worst, absf(pts[m].y - lerpf(pts[i].y, pts[k].y, t)))
	return worst


## `best` : distance au tronçon retenu pour chaque sommet. Dans le cœur de
## plusieurs tronçons, le plus proche l'emporte : le premier donnerait, au-delà
## de son bout, la hauteur de ce bout (des marches sur une pente raide).
func _flatten_segment(a: Vector3, b: Vector3, half_width: float,
		target: PackedFloat32Array, weight: PackedFloat32Array, best: PackedFloat32Array) -> void:
	var reach := half_width + ROAD_CORE + ROAD_BLEND
	var lo := Vector2(minf(a.x, b.x) - reach, minf(a.z, b.z) - reach)
	var hi := Vector2(maxf(a.x, b.x) + reach, maxf(a.z, b.z) + reach)
	var i0 := maxi(ceili((lo.x - map.origin.x) / map.cell), 0)
	var i1 := mini(floori((hi.x - map.origin.x) / map.cell), map.width - 1)
	var j0 := maxi(ceili((lo.y - map.origin.y) / map.cell), 0)
	var j1 := mini(floori((hi.y - map.origin.y) / map.cell), map.depth - 1)
	var a2 := Vector2(a.x, a.z)
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var len2 := maxf(ab.length_squared(), 0.0001)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var p := map.vertex_position(i, j)
			var t := clampf((p - a2).dot(ab) / len2, 0.0, 1.0)
			var dist := p.distance_to(a2 + ab * t)
			if dist >= reach:
				continue
			var w := 1.0 - smoothstep(half_width + ROAD_CORE, reach, dist)
			var k := j * map.width + i
			if w > weight[k] + 0.001 or (w >= 0.999 and dist < best[k]):
				weight[k] = w
				target[k] = lerpf(a.y, b.y, t) - ROAD_SINK
				best[k] = dist


# --- 5. Sols --------------------------------------------------------------------

func _compute_surfaces() -> void:
	var w := map.width
	# Variation du sol (herbe sèche, mousse) : un bruit à part, qui ne change
	# rien au reste.
	var tint := FastNoiseLite.new()
	tint.seed = L.SEED + 83
	tint.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	tint.frequency = 1.0 / 90.0
	tint.fractal_octaves = 2
	map.tint.resize(map.width * map.depth)
	for j in map.depth:
		for i in w:
			var k := j * w + i
			var zid := map.zone_ids[k]
			var q := map.vertex_position(i, j)
			map.tint[k] = clampi(int((tint.get_noise_2d(q.x, q.y) * 0.5 + 0.5) * 255.0), 0, 255)
			if zid == IslandMap.SEA:
				map.surfaces[k] = Surfaces.Type.SAND
				continue
			var zone := map.zones[zid - 1]
			var h := map.heights[k]
			var surface := zone.ground
			var p := map.vertex_position(i, j)
			var n := _detail.get_noise_2d(p.x, p.y)
			var slope := 0.0
			if i > 0 and j > 0 and i < w - 1 and j < map.depth - 1:
				slope = maxf(absf(map.heights[k + 1] - map.heights[k - 1]),
						absf(map.heights[k + w] - map.heights[k - w])) / (2.0 * map.cell)
			if Docks.in_port_apron(p) or Docks.in_airfield_apron(p) or Seaside.in_marina_esplanade(p, 2.0):
				surface = Surfaces.Type.CONCRETE
			elif map.coast[k] < 60.0 and Relief.wild_coast(p) > 0.5:
				# Côte sauvage : sable des criques, roche nue sur les falaises.
				if h < 3.5 and (Relief.in_cove(p) or not is_nan(WildCoast.cave_floor(p))):
					surface = Surfaces.Type.SAND
				elif slope > 0.55 or map.coast[k] < 9.0:
					surface = Surfaces.Type.GRAVEL
			elif zone.sandy_shore and map.coast[k] < _beach[k] * 0.7 + 8.0 and h < 3.5:
				surface = Surfaces.Type.SAND
			elif p.distance_to(L.QUARRY_CENTER) < L.QUARRY_RADIUS * 0.8:
				# La carrière : boue au fond, gravier sur les bords.
				surface = Surfaces.Type.MUD if p.distance_to(L.QUARRY_CENTER) < L.QUARRY_RADIUS * 0.6 or n > 0.2 \
						else Surfaces.Type.GRAVEL
			elif zone.id == &"volcan":
				# Jungle en bas (herbe du quartier), broussailles et terre à mi-pente,
				# roche volcanique en haut, cendres dans le cratère.
				if p.distance_to(L.VOLCANO_CENTER) < L.CRATER_RADIUS * 1.08 or h > VOLCANIC_ROCK_FROM \
						or (slope > 0.45 and n < -0.2):
					surface = Surfaces.Type.GRAVEL
				elif n > 0.45 and slope < 0.15:
					surface = Surfaces.Type.MUD
				elif h > JUNGLE_UP_TO and n > 0.05:
					surface = Surfaces.Type.DIRT
			elif zone.id == &"ghetto" or zone.id == &"campagne":
				if n > 0.4:
					surface = Surfaces.Type.DIRT
			map.surfaces[k] = surface


# --- 6. Bâtiments, parkings, palmiers -------------------------------------------

func _init_occupancy() -> void:
	var size := map.size_meters()
	_occ_size = Vector2i(ceili(size.x / OCC_CELL) + 1, ceili(size.y / OCC_CELL) + 1)
	_occ.resize(_occ_size.x * _occ_size.y)
	_occ.fill(0)
	for road in map.roads:
		var pts := road.points
		var reach := road.half_width + SIDEWALK
		for i in pts.size():
			_mark_disc(Vector2(pts[i].x, pts[i].z), reach)
	for j in map.junctions:
		_mark_disc(Vector2(j.position.x, j.position.z), j.radius + SIDEWALK)
	_junction_points = PackedVector2Array()
	for j in map.junctions:
		_junction_points.append(Vector2(j.position.x, j.position.z))


func _occ_index(p: Vector2) -> int:
	var i := int((p.x - map.origin.x) / OCC_CELL)
	var j := int((p.y - map.origin.y) / OCC_CELL)
	if i < 0 or j < 0 or i >= _occ_size.x or j >= _occ_size.y:
		return -1
	return j * _occ_size.x + i


func _mark_disc(center: Vector2, radius: float) -> void:
	var r := ceili(radius / OCC_CELL)
	for dj in range(-r, r + 1):
		for di in range(-r, r + 1):
			var p := center + Vector2(di, dj) * OCC_CELL
			if p.distance_to(center) <= radius:
				var k := _occ_index(p)
				if k >= 0:
					_occ[k] = 1


## Visite les points d'un rectangle orienté (centre, axe u, demi-tailles).
func _rect_points(center: Vector2, u: Vector2, half: Vector2, step: float) -> PackedVector2Array:
	var v := Vector2(-u.y, u.x)
	var out := PackedVector2Array()
	var nu := maxi(ceili(half.x * 2.0 / step), 1)
	var nv := maxi(ceili(half.y * 2.0 / step), 1)
	for a in nu + 1:
		for b in nv + 1:
			out.append(center + u * lerpf(-half.x, half.x, float(a) / nu) + v * lerpf(-half.y, half.y, float(b) / nv))
	return out


## Boutiques près des lieux nommés, avant les immeubles (qui laissent la place).
## Tirage à part : ajouter une boutique ne déplace pas tout le reste de l'île.
func _place_shops(specs: Array = L.SHOPS, salt := 31) -> void:
	map.index_roads()
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + salt
	for spec: Dictionary in specs:
		var near := Vector2.INF
		for l: Dictionary in L.LANDMARKS:
			if l["name"] == spec["near"]:
				near = l["at"]
		if near == Vector2.INF:
			push_warning("Boutique %s : lieu inconnu « %s »" % [spec["id"], spec["near"]])
			continue
		var placed := false
		var spots := _spots_near(near, spec["distance"], rng)
		if spec.has("at"):
			_nearest_first(spots, spec["at"], ShopModel.size_of(spec["kind"]).z * 0.5)
		for c: Array in spots:
			if _try_shop(spec, c[1], c[2], c[3]):
				placed = true
				break
		if not placed:
			push_warning("Boutique %s : pas de place près de « %s »" % [spec["id"], spec["near"]])


## Trie des places candidates : celle dont le magasin (`depth` m derrière le
## trottoir) tomberait le plus près de `at` d'abord.
func _nearest_first(spots: Array, at: Vector2, depth: float) -> void:
	var roads := _placement_roads()
	for c: Array in spots:
		var road := roads[c[1]]
		var idx: int = c[2]
		var a := road.points[idx - 1]
		var b := road.points[idx + 1]
		var t := Vector2(b.x - a.x, b.z - a.z).normalized()
		var p := Vector2(road.points[idx].x, road.points[idx].z)
		c[0] = (p + Vector2(-t.y, t.x) * float(c[3]) * (road.half_width + SIDEWALK + 1.0 + depth)).distance_to(at)
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## Bords de rue (avec immeubles, ou des genres `types`) autour de `near`, les
## plus proches de la distance voulue d'abord : [écart, tronçon, point, côté].
## `street` : seulement le long de la rue de ce nom.
func _spots_near(near: Vector2, wanted: float, rng: RandomNumberGenerator, types: Array = [], street := "") -> Array:
	var candidates: Array = []
	var roads := _placement_roads()
	for ri in roads.size():
		var road := roads[ri]
		if road.bare or (not street.is_empty() and road.name != street):
			continue
		if types.is_empty():
			if not L.ROAD_TYPES[road.type]["buildings"]:
				continue
		elif not types.has(road.type):
			continue
		var trims: Array = [road.trim_start, road.trim_end]
		if _before_rings:
			trims = _legacy_trims.get(road, [0.0, 0.0])
		var s_min: float = trims[0] + 8.0
		var s_max: float = road.length() - trims[1] - 8.0
		for idx in range(1, road.points.size() - 1):
			var s := road.distances[idx]
			if s < s_min or s > s_max:
				continue
			var d := Vector2(road.points[idx].x, road.points[idx].z).distance_to(near)
			if d < 12.0 or d > wanted + 150.0:
				continue
			for side: float in [1.0, -1.0]:
				candidates.append([absf(d - wanted) + rng.randf() * 6.0, ri, idx, side])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return candidates


func _try_shop(spec: Dictionary, road_index: int, idx: int, side: float) -> bool:
	var road := _placement_roads()[road_index]
	var kind: StringName = spec["kind"]
	var p := Vector2(road.points[idx].x, road.points[idx].z)
	var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
			- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
	var out := Vector2(-t.y, t.x) * side
	var size := ShopModel.size_of(kind)
	var superette := ShopModel.has_store(kind)
	# Station-service : l'aire des pompes entre le trottoir et le magasin.
	var court := ShopModel.FORECOURT if kind == ShopModel.STATION else 0.0
	# Supérette : un mètre de parvis après le trottoir. Stand : au bord du
	# trottoir, les clients mangent sur le trottoir.
	var front := road.half_width + SIDEWALK + (1.0 + court if superette else 0.45)
	var center_z := 0.0 if superette else ShopModel.STAND_CENTER_Z
	var origin := p + out * (front + size.z * 0.5 - center_z) if superette else p + out * (front + 0.6)
	if _near_junction(p, size.x * 0.5 + 3.0):
		return false
	var zid := map.zone_index_at(origin.x, origin.y)
	if zid == IslandMap.SEA:
		return false
	# Boutique d'un quartier précis (J6) : pas chez le voisin.
	if spec.has("zone") and map.zones[zid - 1].id != spec["zone"]:
		return false
	# Repère de la boutique : -Z local vers la rue.
	var yaw := atan2(out.x, out.y)
	var basis := Basis(Vector3.UP, yaw)
	var u := Vector2(basis.x.x, basis.x.z)
	var v := Vector2(basis.z.x, basis.z.z)
	var foot_center := origin + v * (center_z - court * 0.5)
	var half := Vector2(size.x, size.z + court) * 0.5
	var lowest := INF
	var highest := -INF
	# La grille d'occupation est grossière près des routes : on y accepte les
	# cases de trottoir et on mesure la vraie distance à la chaussée.
	var min_clearance := SIDEWALK + 0.6 if superette else SIDEWALK - 0.1
	for q in _rect_points(foot_center, u, half, 1.0):
		var k := _occ_index(q)
		if k < 0 or _occ[k] >= OCC_SOLID or map.coast_distance_at(q.x, q.y) < 4.0:
			return false
		if map.road_clearance_at(q.x, q.y).x < min_clearance:
			return false
		var gh := map.height_at(q.x, q.y)
		lowest = minf(lowest, gh)
		highest = maxf(highest, gh)
	if highest - lowest > (0.6 if superette and court == 0.0 else (0.4 if superette else 0.5)):
		return false
	var shop := IslandMap.Shop.new()
	shop.id = spec["id"]
	shop.kind = kind
	shop.yaw = yaw
	shop.zone_index = zid
	shop.landmark = spec["near"]
	if superette:
		var door_local := ShopModel.door_outside(kind)
		var door := origin + u * door_local.x + v * door_local.z
		shop.position = Vector3(origin.x, highest + 0.08, origin.y)
		shop.foundation = shop.position.y - lowest + 0.3
		shop.step = maxf(shop.position.y - map.height_at(door.x, door.y), 0.0)
	else:
		shop.position = Vector3(origin.x, map.height_at(origin.x, origin.y), origin.y)
	# On réserve la place (et un peu autour) : ni immeuble ni mobilier dessus.
	for q in _rect_points(foot_center, u, half + Vector2(1.5, 1.5), 1.0):
		var k := _occ_index(q)
		if k >= 0:
			_occ[k] = OCC_SOLID
	var shop_index := map.shops.size()
	map.shops.append(shop)
	var xf := shop.transform()
	var exit := xf * ShopModel.door_outside(kind)
	exit.y = map.height_at(exit.x, exit.z)
	for c: Dictionary in ShopModel.customer_points(kind):
		var at: Vector3 = xf * (c["at"] as Vector3)
		if not c["indoor"]:
			at.y = map.height_at(at.x, at.z)
		_add_point(c["kind"], at, yaw + float(c["yaw"]), c["pose"], zid)
		var point: IslandMap.ScenarioPoint = map.scenario_points.back()
		point.shop = shop_index
		point.indoor = c["indoor"]
		point.exit = exit
	return true


## Commissariat et hôpital (J4), après les boutiques et avant les immeubles.
## Tirage à part, comme les boutiques.
func _place_services() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + 61
	for spec: Dictionary in L.SERVICES:
		var near := Vector2.INF
		for l: Dictionary in L.LANDMARKS:
			if l["name"] == spec["near"]:
				near = l["at"]
		if near == Vector2.INF:
			push_warning("Service %s : lieu inconnu « %s »" % [spec["kind"], spec["near"]])
			continue
		var placed := false
		for c: Array in _spots_near(near, spec["distance"], rng, spec.get("roads", []), spec.get("street", "")):
			if _try_service(spec, c[1], c[2], c[3]):
				placed = true
				break
		if not placed:
			push_warning("Service %s : pas de place près de « %s »" % [spec["kind"], spec["near"]])


func _try_service(spec: Dictionary, road_index: int, idx: int, side: float) -> bool:
	var road := _placement_roads()[road_index]
	var kind: StringName = spec["kind"]
	var p := Vector2(road.points[idx].x, road.points[idx].z)
	var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
			- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
	var out := Vector2(-t.y, t.x) * side
	var size := ServiceModel.size_of(kind)
	var front := road.half_width + SIDEWALK + 0.4
	var origin := p + out * (front + size.z * 0.5)
	if _near_junction(p, size.x * 0.5 + 4.0):
		return false
	var zid := map.zone_index_at(origin.x, origin.y)
	if zid == IslandMap.SEA:
		return false
	var yaw := atan2(out.x, out.y)
	var basis := Basis(Vector3.UP, yaw)
	var u := Vector2(basis.x.x, basis.x.z)
	var v := Vector2(basis.z.x, basis.z.z)
	var half := Vector2(size.x, size.z) * 0.5
	var lowest := INF
	var highest := -INF
	# Grille d'occupation de 2 m : un point tous les 2 m suffit aux grands sites.
	var step := 2.0 if size.x > 20.0 else 1.0
	for q in _rect_points(origin, u, half, step):
		var k := _occ_index(q)
		if k < 0 or _occ[k] >= OCC_SOLID or map.coast_distance_at(q.x, q.y) < 6.0:
			return false
		if map.road_clearance_at(q.x, q.y).x < SIDEWALK + 0.2:
			return false
		var gh := map.height_at(q.x, q.y)
		lowest = minf(lowest, gh)
		highest = maxf(highest, gh)
	if highest - lowest > 0.9:
		return false
	# Le bâtiment (au fond) sur son soubassement ; la cour reste sur le terrain.
	var svc := IslandMap.Service.new()
	svc.kind = kind
	svc.name = spec["name"]
	svc.yaw = yaw
	svc.zone_index = zid
	svc.position = Vector3(origin.x, highest + 0.08, origin.y)
	svc.foundation = svc.position.y - lowest + 0.3
	svc.floor_rect = LandmarkModel.floor_rect(kind)
	var exit_local := ServiceModel.exit_local(kind)
	var exit := origin + u * exit_local.x + v * exit_local.z
	svc.exit = Vector3(exit.x, map.height_at(exit.x, exit.y), exit.y)
	for q in _rect_points(origin, u, half + Vector2(1.5, 1.5), 1.0):
		var k := _occ_index(q)
		if k >= 0:
			_occ[k] = OCC_SOLID
	map.services.append(svc)
	return true


func _place_buildings() -> void:
	for road in map.roads:
		if road.bare or not L.ROAD_TYPES[road.type]["buildings"]:
			continue
		_rng.seed = local_seed(2, road.key())
		var next := [road.trim_start + 6.0, road.trim_start + 6.0]
		var end := road.length() - road.trim_end - 6.0
		for idx in range(1, road.points.size() - 1):
			var s := road.distances[idx]
			if s > end:
				break
			var p := Vector2(road.points[idx].x, road.points[idx].z)
			var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
					- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
			var right := Vector2(-t.y, t.x)
			for side_i in 2:
				if s < next[side_i]:
					continue
				var side := 1.0 if side_i == 0 else -1.0
				var probe := p + right * side * (road.half_width + 10.0)
				var zone := map.zone_at(probe.x, probe.y)
				if zone == null or zone.building_chance <= 0.0:
					next[side_i] = s + 10.0
					continue
				if _rng.randf() > zone.building_chance:
					next[side_i] = s + _rng.randf_range(zone.building_gap.x, zone.building_gap.y) + 8.0
					continue
				var w := _rng.randf_range(zone.building_width.x, zone.building_width.y)
				var d := _rng.randf_range(zone.building_depth.x, zone.building_depth.y)
				var h := _rng.randf_range(zone.building_height.x, zone.building_height.y)
				if _rng.randf() < zone.tower_chance:
					h = minf(h * _rng.randf_range(2.0, 3.0), 110.0)
				var offset := road.half_width + SIDEWALK + zone.building_setback + d * 0.5
				var center := p + t * (w * 0.5) + right * side * offset
				if _try_building(center, t, w, d, h, zone):
					# Le Z local de l'immeuble est la droite de la route : la façade
					# sur rue est donc du côté opposé au côté de la route.
					map.buildings.back().front = -side
					next[side_i] = s + w + _rng.randf_range(zone.building_gap.x, zone.building_gap.y)
				else:
					next[side_i] = s + 4.0


func _try_building(center: Vector2, t: Vector2, w: float, d: float, h: float, zone: ZoneData,
		rng: RandomNumberGenerator = null) -> bool:
	if rng == null:
		rng = _rng
	var zid := map.zone_index_at(center.x, center.y)
	if zid == IslandMap.SEA or map.zones[zid - 1] != zone:
		return false
	var lowest := INF
	var highest := -INF
	for q in _rect_points(center, t, Vector2(w, d) * 0.5, 3.0):
		var k := _occ_index(q)
		if k < 0 or _occ[k] != 0 or map.coast_distance_at(q.x, q.y) < 4.0:
			return false
		var gh := map.height_at(q.x, q.y)
		lowest = minf(lowest, gh)
		highest = maxf(highest, gh)
	if highest - lowest > 5.0:
		return false
	for q in _rect_points(center, t, Vector2(w + 3.0, d + 3.0) * 0.5, 2.0):
		var k := _occ_index(q)
		if k >= 0:
			_occ[k] = OCC_SOLID
	var b := IslandMap.Building.new()
	b.position = Vector3(center.x, lowest - 0.5, center.y)
	b.size = Vector3(w, h + (highest - lowest) + 0.5, d)
	b.yaw = atan2(-t.y, t.x)
	b.color = zone.building_colors[rng.randi() % zone.building_colors.size()]
	b.window_size = zone.window_size
	b.zone_index = zid
	map.buildings.append(b)
	return true


## Rangées d'immeubles derrière celles qui donnent sur la rue, séparées par des
## ruelles : le ghetto et le centre-ville ne sont plus une rangée de façades
## devant des terrains vagues. Tirage à part (après le mobilier) : le reste de
## l'île ne bouge pas.
func _place_back_rows() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + 67
	var previous: Array[int] = []
	for i in map.buildings.size():
		if map.buildings[i].front != 0.0:
			previous.append(i)
	for row in range(1, 4):
		var placed: Array[int] = []
		for bi in previous:
			var b := map.buildings[bi]
			var zone := map.zones[b.zone_index - 1]
			rng.seed = spot_seed(67, b.position, row)
			if zone.back_rows < row or rng.randf() > zone.back_row_chance:
				continue
			var basis := Basis(Vector3.UP, b.yaw)
			var back := basis.z * -b.front
			var t := Vector2(basis.x.x, basis.x.z)
			var away := Vector2(back.x, back.z)
			var d := rng.randf_range(zone.building_depth.x, zone.building_depth.y)
			var alley := rng.randf_range(zone.alley_width.x, zone.alley_width.y)
			var h := rng.randf_range(zone.building_height.x, zone.building_height.y)
			if rng.randf() < zone.tower_chance * 0.5:
				h = minf(h * rng.randf_range(1.5, 2.5), 90.0)
			var w := b.size.x * rng.randf_range(0.7, 1.0)
			var slide := rng.randf_range(-(b.size.x - w) * 0.5, (b.size.x - w) * 0.5)
			var center := Vector2(b.position.x, b.position.z) + away * (b.size.z * 0.5 + alley + d * 0.5) + t * slide
			if _try_building(center, t, w, d, h, zone, rng):
				var added: IslandMap.Building = map.buildings.back()
				# Même orientation : la façade regarde la ruelle (et la rue au loin).
				added.front = b.front
				added.row = row
				placed.append(map.buildings.size() - 1)
		previous = placed


## Cœur des pâtés de maisons : là où il reste de la place loin des rues, on
## bâtit encore, orienté comme l'immeuble le plus proche (les rues du quartier
## gardent leur alignement). Tirage à part.
func _fill_blocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + 73
	const STEP := 14.0
	const BUCKET := 40.0
	var buckets := {}
	for i in map.buildings.size():
		var p := map.buildings[i].position
		var key := Vector2i(floori(p.x / BUCKET), floori(p.z / BUCKET))
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(i)
	var size := map.size_meters()
	var nx := int(size.x / STEP)
	var nz := int(size.y / STEP)
	for gz in nz:
		for gx in nx:
			if gx % 8 == 0:
				rng.seed = local_seed(73, gx, gz)
			var p := map.origin + Vector2(gx + 0.5, gz + 0.5) * STEP
			p += Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
			var zid := map.zone_index_at(p.x, p.y)
			if zid == IslandMap.SEA:
				continue
			var zone := map.zones[zid - 1]
			if zone.infill_chance <= 0.0 or rng.randf() > zone.infill_chance:
				continue
			var k := _occ_index(p)
			if k < 0 or _occ[k] != 0:
				continue
			if map.road_clearance_at(p.x, p.y).x < 24.0:
				continue
			var near := _nearest_building(buckets, p, BUCKET)
			if near < 0:
				continue
			var model := map.buildings[near]
			var basis := Basis(Vector3.UP, model.yaw)
			var t := Vector2(basis.x.x, basis.x.z)
			var w := rng.randf_range(zone.building_width.x, zone.building_width.y) * 0.8
			var d := rng.randf_range(zone.building_depth.x, zone.building_depth.y) * 0.8
			var h := rng.randf_range(zone.building_height.x, zone.building_height.y)
			# Coins déjà pris : inutile d'essayer (rapide, avant le test complet).
			var n := Vector2(-t.y, t.x)
			var blocked := false
			for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var c := p + t * (w * 0.5 * corner.x) + n * (d * 0.5 * corner.y)
				var ck := _occ_index(c)
				if ck < 0 or _occ[ck] != 0:
					blocked = true
					break
			if blocked:
				continue
			if _try_building(p, t, w, d, h, zone, rng):
				var added: IslandMap.Building = map.buildings.back()
				added.front = model.front
				added.row = 4
				var key := Vector2i(floori(p.x / BUCKET), floori(p.y / BUCKET))
				if not buckets.has(key):
					buckets[key] = []
				(buckets[key] as Array).append(map.buildings.size() - 1)


func _nearest_building(buckets: Dictionary, p: Vector2, bucket: float) -> int:
	var best := -1
	var best_d := INF
	var cell := Vector2i(floori(p.x / bucket), floori(p.y / bucket))
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			for i: int in buckets.get(cell + Vector2i(dx, dz), []):
				var q := map.buildings[i].position
				var d := Vector2(q.x - p.x, q.z - p.y).length_squared()
				if d < best_d:
					best_d = d
					best = i
	return best


## Toits et détails de chaque bâtiment selon son quartier (tirage à part).
func _dress_buildings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + 71
	for b in map.buildings:
		var zone := map.zones[b.zone_index - 1]
		rng.seed = spot_seed(71, b.position)
		b.detail_seed = rng.randi()
		var floors := b.floors()
		if floors <= 2 and rng.randf() < zone.pitched_roof_chance:
			b.roof = IslandMap.ROOF_PITCHED
			b.roof_color = zone.roof_colors[rng.randi() % zone.roof_colors.size()]
		elif rng.randf() < zone.parapet_chance:
			b.roof = IslandMap.ROOF_PARAPET
		var details := 0
		if floors >= 1 and rng.randf() < zone.balcony_chance:
			details |= IslandMap.DETAIL_BALCONIES
		elif floors >= 2 and rng.randf() < zone.fire_escape_chance:
			details |= IslandMap.DETAIL_FIRE_ESCAPE
		if floors >= 1 and rng.randf() < zone.wall_ac_chance:
			details |= IslandMap.DETAIL_WALL_AC
		if b.roof != IslandMap.ROOF_PITCHED:
			if rng.randf() < zone.roof_clutter:
				details |= IslandMap.DETAIL_ROOF_AC
			if b.size.x >= 8.0 and b.size.z >= 8.0 and rng.randf() < zone.water_tank_chance:
				details |= IslandMap.DETAIL_WATER_TANK
			if rng.randf() < zone.roof_clutter * 0.6:
				details |= IslandMap.DETAIL_ANTENNA
			if rng.randf() < zone.roof_clutter * (1.0 - zone.wealth) * 0.6:
				details |= IslandMap.DETAIL_DISH
			if b.roof == IslandMap.ROOF_PARAPET and floors >= 3 and rng.randf() < 0.6:
				details |= IslandMap.DETAIL_STAIRWELL
		b.details = details


func _place_parking() -> void:
	for road in map.roads:
		if road.bare or road.type == &"piste" or road.type == &"piste_avion":
			continue
		_rng.seed = local_seed(3, road.key())
		var s := road.trim_start + 12.0
		var end := road.length() - road.trim_end - 12.0
		var idx := 1
		while s < end:
			while idx < road.points.size() - 2 and road.distances[idx] < s:
				idx += 1
			var p := Vector2(road.points[idx].x, road.points[idx].z)
			var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
					- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
			var right := Vector2(-t.y, t.x)
			for side: float in [1.0, -1.0]:
				var probe := p + right * side * (road.half_width + 8.0)
				var zid := map.zone_index_at(probe.x, probe.y)
				if zid == IslandMap.SEA:
					continue
				var zone := map.zones[zid - 1]
				if _rng.randf() >= zone.parking_chance * (ADDED_PARKING if road.added else 1.0):
					continue
				var spot := IslandMap.ParkingSpot.new()
				# Au ras du trottoir : la circulation passe à côté.
				var at := p + right * side * (road.half_width - 1.15)
				spot.position = Vector3(at.x, road.points[idx].y, at.y)
				# On se gare dans le sens de la circulation (à droite).
				var facing := t * side
				spot.yaw = atan2(-facing.x, -facing.y)
				spot.zone_index = zid
				map.parking.append(spot)
			s += _rng.randf_range(9.0, 16.0)


func _place_palms() -> void:
	# Le long des routes.
	for road in map.roads:
		if road.bare or road.type == &"piste_avion":
			continue
		_rng.seed = local_seed(5, road.key())
		var s := road.trim_start + 8.0
		var end := road.length() - road.trim_end - 8.0
		var idx := 1
		while s < end:
			while idx < road.points.size() - 2 and road.distances[idx] < s:
				idx += 1
			var p := Vector2(road.points[idx].x, road.points[idx].z)
			var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
					- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
			var right := Vector2(-t.y, t.x)
			for side: float in [1.0, -1.0]:
				var at := p + right * side * (road.half_width + SIDEWALK + 1.0)
				var zone := map.zone_at(at.x, at.y)
				if zone and _rng.randf() < zone.palm_chance:
					_try_palm(at)
			s += _rng.randf_range(12.0, 18.0)
	# Sur les plages et dans la jungle.
	for j in range(0, map.depth, 2):
		for i in range(0, map.width, 2):
			if i % 32 == 0:
				_rng.seed = local_seed(6, i, j)
			var k := j * map.width + i
			var zid := map.zone_ids[k]
			if zid == IslandMap.SEA:
				continue
			var zone := map.zones[zid - 1]
			var p := map.vertex_position(i, j) + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
			var c := map.coast[k]
			var beach := map.surfaces[k] == Surfaces.Type.SAND and c > 12.0 and c < 90.0
			var jungle := zone.id == &"volcan" and map.heights[k] < 110.0
			if beach and _rng.randf() < zone.palm_chance * 0.25:
				_try_palm(p)
			elif jungle and _rng.randf() < 0.14:
				_try_palm(p)


func _try_palm(at: Vector2) -> void:
	var k := _occ_index(at)
	if k < 0 or _occ[k] != 0 or map.coast_distance_at(at.x, at.y) < 3.0:
		return
	_occ[k] = OCC_SOLID
	var tilt := Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.0, 0.18))
	var basis := tilt * Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * _rng.randf_range(0.8, 1.3))
	map.palms.append(Transform3D(basis, Vector3(at.x, map.height_at(at.x, at.y) - 0.2, at.y)))


# --- 6 bis. Mobilier urbain et plages ------------------------------------------

func _place_furniture() -> void:
	map.index_roads()
	var pose_sit := CharacterVisual.Pose.SIT
	for road in map.roads:
		if road.bare or not L.ROAD_TYPES[road.type]["buildings"]:
			continue
		_rng.seed = local_seed(7, road.key())
		var hw := road.half_width
		var big_road := road.type == &"avenue" or road.type == &"route"
		var s0 := road.trim_start + 5.0
		var end := road.length() - road.trim_end - 5.0
		# Prochaine abscisse de chaque objet, par côté (décalées pour alterner).
		var next := {
			&"lampadaire": [s0 + 4.0, s0 + 18.0], &"banc": [s0 + 8.0, s0 + 14.0],
			&"cabine": [s0 + 30.0, s0 + 90.0], &"arret_bus": [s0 + 60.0, s0 + 160.0],
			&"poubelle": [s0 + 10.0, s0 + 22.0], &"bouche_incendie": [s0 + 20.0, s0 + 50.0],
		}
		for idx in range(1, road.points.size() - 1):
			var s := road.distances[idx]
			if s < s0:
				continue
			if s > end:
				break
			var p := Vector2(road.points[idx].x, road.points[idx].z)
			var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
					- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
			var right := Vector2(-t.y, t.x)
			if _near_junction(p, 4.0):
				continue
			for side_i in 2:
				var side := 1.0 if side_i == 0 else -1.0
				var out := right * side
				var probe := p + out * (hw + 6.0)
				var zid := map.zone_index_at(probe.x, probe.y)
				if zid == IslandMap.SEA:
					continue
				var zone := map.zones[zid - 1]
				var f := zone.furniture
				if f <= 0.0:
					continue
				# Le devant des objets regarde la rue.
				var facing_road := atan2(out.x, out.y)
				if s >= next[&"lampadaire"][side_i]:
					if _put_prop(&"lampadaire", p + out * (hw + CURB_OFFSET), facing_road, zid, 0.3):
						next[&"lampadaire"][side_i] = s + lerpf(44.0, 26.0, f)
				if s >= next[&"bouche_incendie"][side_i] and _rng.randf() < 0.5 * f:
					if _put_prop(&"bouche_incendie", p + out * (hw + CURB_OFFSET), facing_road, zid, 0.3):
						next[&"bouche_incendie"][side_i] = s + _rng.randf_range(70.0, 120.0)
				if s >= next[&"arret_bus"][side_i] and big_road and f >= 0.4:
					var at := p + out * (hw + BENCH_OFFSET + 0.2)
					if _put_prop(&"arret_bus", at, facing_road, zid, 1.8):
						next[&"arret_bus"][side_i] = s + _rng.randf_range(220.0, 320.0)
						for k in 3:
							_add_point(&"arret_bus", at + t * (k - 1) * 0.75 + out * 0.32, facing_road, pose_sit, zid)
						for k in 2:
							_add_point(&"arret_bus", p + out * (hw + 1.6) + t * (k * 1.6 - 2.2), facing_road + PI * 0.5 * side, CharacterVisual.Pose.NONE, zid)
						continue
				if s >= next[&"cabine"][side_i] and f >= 0.3 and _rng.randf() < 0.6:
					var at := p + out * (hw + BENCH_OFFSET)
					# On téléphone face à l'appareil, au fond de la cabine.
					if _put_prop(&"cabine", at, facing_road, zid, 0.8):
						next[&"cabine"][side_i] = s + _rng.randf_range(120.0, 200.0)
						_add_point(&"cabine", at + out * 0.05, facing_road + PI, CharacterVisual.Pose.PHONE, zid)
						continue
				if s >= next[&"banc"][side_i]:
					next[&"banc"][side_i] = s + 6.0
					if _rng.randf() < 0.3 * f:
						var at := p + out * (hw + BENCH_OFFSET)
						if _put_prop(&"banc", at, facing_road, zid, 1.2):
							next[&"banc"][side_i] = s + _rng.randf_range(18.0, 40.0)
							for k: float in [-0.45, 0.45]:
								_add_point(&"banc", at + t * k, facing_road, pose_sit, zid)
							continue
				if s >= next[&"poubelle"][side_i]:
					next[&"poubelle"][side_i] = s + 8.0
					if _rng.randf() < 0.25 * f:
						if _put_prop(&"poubelle", p + out * (hw + BENCH_OFFSET - 0.3) + t * 1.5, facing_road, zid, 0.4):
							next[&"poubelle"][side_i] = s + _rng.randf_range(25.0, 60.0)


## Vitrines au rez-de-chaussée des immeubles qui donnent sur la rue.
## Tirage à part : l'habillage ne déplace rien d'autre.
func _place_storefronts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + 47
	var decks := {}
	const NEONS: Array[Color] = [Color(1.0, 0.3, 0.7), Color(0.3, 0.95, 1.0), Color(1.0, 0.9, 0.2),
			Color(0.4, 1.0, 0.5), Color(1.0, 0.55, 0.15), Color(0.75, 0.45, 1.0)]
	const AWNINGS: Array[Color] = [Color(0.85, 0.15, 0.2), Color(0.15, 0.45, 0.8), Color(0.15, 0.6, 0.35),
			Color(0.95, 0.6, 0.1), Color(0.6, 0.2, 0.6), Color(0.1, 0.65, 0.65)]
	for bi in map.buildings.size():
		var b := map.buildings[bi]
		if b.front == 0.0:
			continue
		var zone := map.zones[b.zone_index - 1]
		if zone.storefront_chance <= 0.0 or zone.storefront_names.is_empty() or b.size.x < 6.5:
			continue
		rng.seed = spot_seed(47, b.position)
		if rng.randf() > zone.storefront_chance:
			continue
		var basis := Basis(Vector3.UP, b.yaw)
		var out := basis.z * b.front
		var face := b.position + out * (b.size.z * 0.5)
		# Façade trop loin de la rue (en retrait) : personne ne la verrait.
		if map.road_clearance_at(face.x, face.z).x > 9.0:
			continue
		var w := minf(b.size.x - 1.5, rng.randf_range(5.5, 9.0))
		var slide := rng.randf_range(-(b.size.x - w) * 0.5, (b.size.x - w) * 0.5)
		var at := face + basis.x * slide
		at.y = map.height_at(at.x, at.z)
		var sf := IslandMap.Storefront.new()
		sf.position = at
		sf.yaw = atan2(-out.x, -out.z)
		sf.width = w
		sf.zone_index = b.zone_index
		sf.building = bi
		# Paquet d'enseignes par quartier, mélangé, sans répétition tant qu'il en reste.
		var deck: PackedStringArray = decks.get(zone.id, PackedStringArray())
		if deck.is_empty():
			deck = zone.storefront_names.duplicate()
			for i in range(deck.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp := deck[i]
				deck[i] = deck[j]
				deck[j] = tmp
		sf.name = deck[deck.size() - 1]
		deck.remove_at(deck.size() - 1)
		decks[zone.id] = deck
		sf.neon = NEONS[rng.randi() % NEONS.size()]
		var awning := AWNINGS[rng.randi() % AWNINGS.size()]
		# Au ghetto, les couleurs ont passé au soleil.
		sf.awning = awning.lerp(Color(0.6, 0.58, 0.52), zone.grime * 0.35)
		map.storefronts.append(sf)


## Saleté des quartiers pauvres : sacs poubelle au bord du trottoir, pneus,
## épaves de voitures sur les terrains vagues.
func _place_grime() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + 53
	for road in map.roads:
		if road.bare or not L.ROAD_TYPES[road.type]["buildings"]:
			continue
		rng.seed = local_seed(53, road.key())
		var hw := road.half_width
		var s := road.trim_start + 6.0
		var end := road.length() - road.trim_end - 6.0
		var idx := 1
		while s < end:
			while idx < road.points.size() - 2 and road.distances[idx] < s:
				idx += 1
			var p := Vector2(road.points[idx].x, road.points[idx].z)
			var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
					- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
			var right := Vector2(-t.y, t.x)
			s += rng.randf_range(5.0, 9.0)
			if _near_junction(p, 3.0):
				continue
			for side: float in [1.0, -1.0]:
				var out := right * side
				var probe := p + out * (hw + 6.0)
				var zid := map.zone_index_at(probe.x, probe.y)
				if zid == IslandMap.SEA:
					continue
				var grime := map.zones[zid - 1].grime
				if grime <= 0.0:
					continue
				var facing_road := atan2(out.x, out.y)
				var roll := rng.randf()
				if roll < 0.1 * grime:
					_put_prop(&"sacs", p + out * (hw + BENCH_OFFSET + 0.3) + t * rng.randf_range(-1.5, 1.5),
							facing_road + rng.randf_range(-0.6, 0.6), zid, 0.8)
				elif roll < 0.13 * grime:
					_put_prop(&"pneus", p + out * (hw + BENCH_OFFSET + 0.3) + t * rng.randf_range(-1.5, 1.5),
							rng.randf() * TAU, zid, 0.5)
				elif roll < 0.16 * grime:
					# Épave garée de travers sur un terrain vague (libre de tout).
					var along := atan2(-t.x, -t.y) + rng.randf_range(-0.35, 0.35) + (PI if rng.randf() < 0.5 else 0.0)
					_put_prop(&"carcasse", p + out * (hw + SIDEWALK + 3.4), along, zid, 2.6)


## Serviettes (et parasols) sur le sable des plages : on y bronze.
func _place_beach_spots() -> void:
	for j in range(1, map.depth - 1):
		for i in range(1, map.width - 1):
			if i % 32 == 1:
				_rng.seed = local_seed(8, i, j)
			var k := j * map.width + i
			var zid := map.zone_ids[k]
			if zid == IslandMap.SEA or map.surfaces[k] != Surfaces.Type.SAND:
				continue
			var zone := map.zones[zid - 1]
			if not zone.pedestrian_styles.has("plage") or zone.pedestrian_density <= 0.0:
				continue
			var c := map.coast[k]
			if c < 7.0 or c > 45.0 or _rng.randf() > 0.3:
				continue
			var at := map.vertex_position(i, j) + Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3))
			if map.coast_distance_at(at.x, at.y) < 6.0:
				continue
			# Face à la mer : là où la distance au rivage diminue.
			var gx := map.coast_distance_at(at.x + 4.0, at.y) - map.coast_distance_at(at.x - 4.0, at.y)
			var gz := map.coast_distance_at(at.x, at.y + 4.0) - map.coast_distance_at(at.x, at.y - 4.0)
			var to_sea := -Vector2(gx, gz).normalized() if Vector2(gx, gz).length_squared() > 0.01 else Vector2(0, 1)
			var yaw := atan2(-to_sea.x, -to_sea.y) + _rng.randf_range(-0.4, 0.4)
			if not _put_prop(&"serviette", at, yaw, zid, 1.4, false):
				continue
			# Allongé sur le dos, pieds vers la mer (le corps couché est centré
			# sur l'origine du personnage, la tête en +Z).
			_add_point(&"serviette", at, yaw, CharacterVisual.Pose.SUNBATHE, zid)
			if _rng.randf() < 0.5:
				var side := Basis(Vector3.UP, yaw) * Vector3(1.1, 0, 0.3)
				_put_prop(&"parasol", at + Vector2(side.x, side.z), yaw, zid, 0.3, false)


func _near_junction(p: Vector2, margin: float) -> bool:
	if _before_rings:
		# Carrefours d'avant (rayons d'avant les ronds-points), puis les
		# nouveaux, seulement là où leur disque déborderait sur la place.
		for lj: Array in _legacy_junctions:
			if p.distance_to(lj[0]) < maxf(float(lj[1]) + SIDEWALK + margin, float(lj[2]) + SIDEWALK):
				return true
		for idx in _junction_points.size():
			if p.distance_to(_junction_points[idx]) < map.junctions[idx].radius + SIDEWALK:
				return true
		return false
	for idx in _junction_points.size():
		if p.distance_to(_junction_points[idx]) < map.junctions[idx].radius + SIDEWALK + margin:
			return true
	return false


## Pose un objet si la place est libre (pas de bâtiment, de palmier ni d'autre
## objet à moins de `radius`). `on_sidewalk` : on accepte les cases de trottoir.
func _put_prop(kind: StringName, at: Vector2, yaw: float, zid: int, radius: float, on_sidewalk := true) -> bool:
	var r := ceili(radius / OCC_CELL)
	for dj in range(-r, r + 1):
		for di in range(-r, r + 1):
			var q := at + Vector2(di, dj) * OCC_CELL * 0.5
			if q.distance_to(at) > radius:
				continue
			var k := _occ_index(q)
			if k < 0:
				return false
			var occ := _occ[k]
			if occ >= OCC_SOLID or (occ == OCC_ROAD and not on_sidewalk):
				return false
	if map.coast_distance_at(at.x, at.y) < 2.0:
		return false
	# La grille est grossière : on vérifie aussi la distance exacte aux chaussées
	# (près d'un carrefour, celle d'une autre route peut être toute proche).
	if on_sidewalk and map.road_clearance_at(at.x, at.y).x < CURB_OFFSET - 0.05:
		return false
	# Rien sous le tablier d'un viaduc (un lampadaire y passait la tête).
	if not is_nan(map.deck_above(at.x, at.y)):
		return false
	var k := _occ_index(at)
	_occ[k] = OCC_FURNITURE
	# Une épave tient plusieurs cases : un immeuble posé ensuite (qui sonde tous
	# les 3 m) pouvait la recouvrir.
	if radius > OCC_CELL:
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var q := at + Vector2(di, dj) * OCC_CELL
				var qk := _occ_index(q)
				if q.distance_to(at) <= radius and qk >= 0 and _occ[qk] == 0:
					_occ[qk] = OCC_FURNITURE
	var prop := IslandMap.Prop.new()
	prop.kind = kind
	prop.position = Vector3(at.x, map.height_at(at.x, at.y), at.y)
	prop.yaw = yaw
	prop.zone_index = zid
	map.props.append(prop)
	return true


func _add_point(kind: StringName, at, yaw: float, pose: int, zid: int) -> void:
	var point := IslandMap.ScenarioPoint.new()
	point.kind = kind
	var pos: Vector3
	if at is Vector2:
		pos = Vector3(at.x, map.height_at(at.x, at.y), at.y)
	else:
		pos = at
	point.position = pos
	point.yaw = yaw
	point.pose = pose
	point.zone_index = zid
	map.scenario_points.append(point)


## Parking et clients du centre commercial des Palmiers (J6), en dernier : les
## places s'ajoutent au bout de la liste (les voitures garées ailleurs ne
## changent pas). Tirage local (sel 127).
func _place_mall() -> void:
	for svc in map.services:
		if svc.kind != LandmarkModel.CENTRE:
			continue
		var xf := svc.transform()
		var rect := LandmarkModel.mall_lot()
		var center := xf * Vector3(rect.get_center().x, 0.0, rect.get_center().y)
		var lot := IslandMap.ParkingLot.new()
		lot.position = Vector3(center.x, map.height_at(center.x, center.z), center.z)
		lot.yaw = svc.yaw
		lot.size = rect.size
		lot.name = "PARKING PLAZA"
		lot.zone_index = svc.zone_index
		map.lots.append(lot)
		var rng := RandomNumberGenerator.new()
		rng.seed = spot_seed(127, svc.position)
		var lot_xf := lot.transform()
		# Garées en marche avant, le nez vers la galerie (+Z).
		var toward := xf.basis.z
		for x in StreetInfra.lot_stalls(lot):
			if rng.randf() >= 0.7:
				continue
			var at := lot_xf * Vector3(x, 0, lot.size.y * 0.5 - StreetInfra.STALL.y * 0.5)
			var spot := IslandMap.ParkingSpot.new()
			spot.length = StreetInfra.STALL.y + 0.4
			spot.position = Vector3(at.x, map.height_at(at.x, at.z) + StreetInfra.LOT_LIFT, at.z)
			spot.yaw = atan2(-toward.x, -toward.z)
			spot.zone_index = svc.zone_index
			map.parking.append(spot)
		for p: Array in LandmarkModel.mall_points():
			var at := xf * (p[0] as Vector3)
			_add_point(&"galerie", Vector2(at.x, at.z), svc.yaw + float(p[1]), p[2], svc.zone_index)


## Employés et clients de la banque et de la bijouterie (J8), à l'intérieur :
## on y est déjà en arrivant, on ressort par la porte. Points ajoutés en
## dernier (rien ne se renumérote).
func _place_heist_points() -> void:
	for svc in map.services:
		var pts: Array = []
		if svc.kind == LandmarkModel.BANQUE:
			pts = LandmarkModel.bank_points()
		elif svc.kind == LandmarkModel.BIJOUTERIE:
			pts = LandmarkModel.jewel_points()
		elif svc.kind == LandmarkModel.CASINO:
			pts = CasinoModel.points()
		else:
			continue
		var xf := svc.transform()
		for p: Array in pts:
			var at := xf * (p[0] as Vector3)
			_add_point(p[3], at, svc.yaw + float(p[1]), p[2], svc.zone_index)
			var point: IslandMap.ScenarioPoint = map.scenario_points.back()
			point.indoor = true
			point.exit = svc.exit


# --- 7. Graphe routier et lieux -------------------------------------------------

func _build_graph() -> void:
	var g := map.graph
	var next_id := 0
	for node: StringName in _key_nodes:
		g.node_ids[node] = next_id
		g.add_point(next_id, L.NODES[node])
		next_id += 1
	for c in _chains:
		var road: IslandMap.Road = c["road"]
		var a: int = g.node_ids[c["from"]]
		var b: int = g.node_ids[c["to"]]
		if a == b:
			continue
		var k := g.key(a, b)
		if g.lengths.has(k) and g.lengths[k] <= road.length():
			continue
		var line := PackedVector2Array()
		for p in road.points:
			line.append(Vector2(p.x, p.z))
		if a > b:
			line.reverse()
		g.lengths[k] = road.length()
		g.polylines[k] = line
		g.connect_points(a, b)


func _place_landmarks() -> void:
	for l in L.LANDMARKS:
		var at: Vector2 = l["at"]
		var heading: Vector2 = l["heading"]
		map.landmarks.append({
			"name": l["name"],
			"position": Vector3(at.x, map.height_at(at.x, at.y) + ROAD_SINK + 0.3, at.y),
			"yaw": atan2(-heading.x, -heading.y),
		})
	# Les services publics : on y réapparaît (et on s'y téléporte).
	for svc in map.services:
		if svc.kind == LandmarkModel.PLANQUE:
			# La planque : devant la porte du studio, face à la rue.
			for l in map.landmarks:
				if l["name"] == L.LANDMARKS[0]["name"]:
					l["position"] = Vector3(svc.exit.x, map.height_at(svc.exit.x, svc.exit.z) + ROAD_SINK + 0.3, svc.exit.z)
					l["yaw"] = svc.yaw
			continue
		if svc.name.is_empty():
			continue
		map.landmarks.append({
			"name": svc.name,
			"position": Vector3(svc.exit.x, map.height_at(svc.exit.x, svc.exit.z) + ROAD_SINK + 0.3, svc.exit.z),
			"yaw": svc.yaw,
		})
