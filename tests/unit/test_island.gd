extends TestSuite
## Tests de l'île générée : déterminisme, lieux, routes, bâtiments, collisions,
## GPS, carte dessinée, voitures selon la richesse.
## L'île est générée une seule fois et partagée entre les tests.

const IslandLayoutScript := preload("res://scripts/world/island/island_layout.gd")

## Quartier attendu pour chaque lieu nommé.
## Lieux où l'on ne va qu'en bateau (pas de route).
const BY_SEA := ["Îlot des Contrebandiers"]
const LANDMARK_ZONES := {
	"Planque (Ghetto)": &"ghetto",
	"Centre-ville": &"centre",
	"Grande Plage": &"plage",
	"Port": &"port",
	"Quartier des Palmiers": &"moyen",
	"Les Hauts": &"riche",
	"Golf": &"golf",
	"Marina": &"marina",
	"Sommet du volcan": &"volcan",
	"Aérodrome": &"aerodrome",
	"QG des Requins": &"ghetto",
	"Quai du cargo": &"port",
	"Pontons": &"marina",
	# On n'y va qu'en bateau (J7) : le GPS mène au bout de route le plus proche.
	"Îlot des Contrebandiers": &"ilot",
	# Services publics (J4), placés près du centre-ville.
	"Commissariat": &"centre",
	"Hôpital": &"centre",
	# Bâtiments publics et industriels (Ville dense).
	"Mairie": &"centre",
	"Poste": &"moyen",
	"Caserne des pompiers": &"centre",
	"Église San Judas": &"moyen",
	"École": &"moyen",
	"Garage de Tío Fredo": &"ghetto",
	"Casse du Ferrailleur": &"ghetto",
	"Déchetterie": &"ghetto",
	"Entrepôts": &"port",
	"Hangars": &"aerodrome",
	# Tout-terrain (J6), au bord de la piste la plus proche.
	"Carrière": &"campagne",
	"Cascade": &"volcan",
	"Rallye du Volcan": &"volcan",
	# Centre commercial des Palmiers (J6).
	"Plaza Las Palmeras": &"moyen",
	"Banque Centrale": &"centre",
	"Bijouterie Oro Puro": &"centre",
	"Arcade Galaxia": &"centre",
	"VHS Paradiso": &"centre",
	"Discothèque Saturno": &"centre",
	"Food truck Cubano": &"plage",
	"Musée d'Art et d'Histoire": &"centre",
	"Base militaire Punta Pólvora": &"aerodrome",
	"Casino Le Flamant Rose": &"riche",
	# Miradors (jalon « Relief »).
	"Mirador del Cerro": &"riche",
	"Cap Loco": &"volcan",
	"Puente de la Calanque": &"volcan",
	"Punta Brava": &"volcan",
	"Cap Este": &"riche",
}
## Pente maximale tolérée par type de route.
## Depuis le raccord des routes aux carrefours (plus de marche au bord du
## disque), une route qui part en pente rattrape un peu plus vite son profil :
## Quai des Yachts 12,6 %, Piste du Volcan au-dessus du V de v_2 28,4 %.
const MAX_GRADE := {
	# Avenues et rues : les collines du jalon « Relief » (quelques pâtés à 20 %).
	&"avenue": 0.225,
	&"voie_rapide": 0.085,
	&"rue": 0.225,
	&"route": 0.15,
	&"piste": 0.3,
	&"piste_avion": 0.01,
}

static var _shared: IslandMap


static func _map() -> IslandMap:
	if _shared == null:
		_shared = IslandGenerator.new().generate()
	return _shared


func test_generation_is_deterministic() -> void:
	var a := _map()
	var b := IslandGenerator.new().generate()
	assert_eq(hash(b.heights), hash(a.heights), "mêmes altitudes")
	assert_eq(b.buildings.size(), a.buildings.size(), "mêmes bâtiments")
	assert_eq(b.parking.size(), a.parking.size(), "mêmes places")
	assert_eq(b.roads.size(), a.roads.size(), "mêmes routes")
	assert_eq(b.props.size(), a.props.size(), "même mobilier")
	assert_eq(b.cables.size(), a.cables.size(), "mêmes câbles")
	assert_eq(b.fences.size(), a.fences.size(), "mêmes clôtures")
	assert_eq(b.lots.size(), a.lots.size(), "mêmes parkings")


## Tirages locaux (J6) : chaque tronçon de route a sa graine, celle d'un point
## ne dépend que de sa place (un ajout ailleurs ne décale rien ici).
func test_local_seeds() -> void:
	var keys := {}
	for road in _map().roads:
		var k := road.key()
		assert_false(keys.has(k), "graine propre à %s (%s → %s)" % [road.name, road.from_node, road.to_node])
		keys[k] = true
	assert_eq(IslandGenerator.local_seed(2, 5, 7), IslandGenerator.local_seed(2, 5, 7), "même place, même graine")
	assert_true(IslandGenerator.local_seed(2, 5, 7) != IslandGenerator.local_seed(3, 5, 7), "une graine par passe")
	assert_true(IslandGenerator.local_seed(2, 5, 7) != IslandGenerator.local_seed(2, 7, 5), "une graine par place")
	assert_eq(IslandGenerator.spot_seed(71, Vector3(10.01, 3.0, 4.0)), IslandGenerator.spot_seed(71, Vector3(10.02, 99.0, 4.0)),
			"seule la place au sol compte")


func test_island_has_a_sensible_size() -> void:
	var map := _map()
	var land := 0
	for c in map.coast:
		if c > 0.0:
			land += 1
	var km2 := land * map.cell * map.cell / 1.0e6
	print("      %.1f km² de terre, %d routes, %d bâtiments, %d places, %d palmiers" % [km2, map.roads.size(),
			map.buildings.size(), map.parking.size(), map.palms.size()])
	assert_between(km2, 3.5, 7.0, "surface de l'île")
	assert_true(map.buildings.size() > 600, "assez de bâtiments")
	assert_true(map.parking.size() > 300, "assez de places de parking")


func test_landmarks_are_on_land_in_their_district() -> void:
	var map := _map()
	assert_eq(map.landmarks.size(), LANDMARK_ZONES.size(), "nombre de lieux")
	for l in map.landmarks:
		var p: Vector3 = l["position"]
		assert_true(map.is_land(p.x, p.z), "%s est sur terre" % l["name"])
		var zone := map.zone_at(p.x, p.z)
		assert_eq(zone.id if zone else &"", LANDMARK_ZONES.get(l["name"], &"?"), "quartier de %s" % l["name"])
		assert_almost(p.y, map.height_at(p.x, p.z) + 0.45, 0.01, "%s posé au sol" % l["name"])


func test_roads_stay_on_land_with_gentle_slopes() -> void:
	var map := _map()
	var worst := {}
	var where := {}
	for road in map.roads:
		for i in range(1, road.points.size()):
			var a := road.points[i - 1]
			var b := road.points[i]
			assert_true(road.raised(i) or map.coast_distance_at(b.x, b.z) > 10.0, "%s loin de l'eau" % road.name)
			var flat := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
			if flat > 0.5:
				var grade := absf(b.y - a.y) / flat
				if grade > worst.get(road.type, 0.0):
					worst[road.type] = grade
					where[road.type] = "%s, %.0f m du début" % [road.name, road.distances[i]]
		if not failures.is_empty():
			return
	for type: StringName in worst:
		print("      pente max %s : %.1f %% (%s)" % [type, worst[type] * 100.0, where[type]])
		assert_true(worst[type] <= MAX_GRADE[type], "pente des %s" % type)


func test_buildings_keep_off_the_roads() -> void:
	var map := _map()
	# Points de route rangés par cases de 32 m.
	var grid := {}
	for road in map.roads:
		for p in road.points:
			var cell := Vector2i(floori(p.x / 32.0), floori(p.z / 32.0))
			if not grid.has(cell):
				grid[cell] = []
			grid[cell].append([Vector2(p.x, p.z), road.half_width])
	var bad := 0
	for b in map.buildings:
		var center := Vector2(b.position.x, b.position.z)
		var axis_x := Vector2(cos(b.yaw), -sin(b.yaw))
		var axis_z := Vector2(sin(b.yaw), cos(b.yaw))
		var half := Vector2(b.size.x, b.size.z) * 0.5
		var c := Vector2i(floori(center.x / 32.0), floori(center.y / 32.0))
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				for entry: Array in grid.get(c + Vector2i(dx, dz), []):
					var rel: Vector2 = entry[0] - center
					# Distance du point de route au rectangle du bâtiment.
					var local := Vector2(absf(rel.dot(axis_x)) - half.x, absf(rel.dot(axis_z)) - half.y)
					var outside := Vector2(maxf(local.x, 0.0), maxf(local.y, 0.0)).length()
					if outside < float(entry[1]) - 0.5:
						bad += 1
	assert_eq(bad, 0, "aucun bâtiment sur une chaussée")


func test_buildings_do_not_overlap() -> void:
	var map := _map()
	var grid := {}
	for i in map.buildings.size():
		var p := map.buildings[i].position
		var cell := Vector2i(floori(p.x / 64.0), floori(p.z / 64.0))
		if not grid.has(cell):
			grid[cell] = []
		grid[cell].append(i)
	var overlaps := 0
	for i in map.buildings.size():
		var a := map.buildings[i]
		var c := Vector2i(floori(a.position.x / 64.0), floori(a.position.z / 64.0))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for j: int in grid.get(c + Vector2i(dx, dz), []):
					if j > i and _root(map, i) != _root(map, j) and _footprints_overlap(a, map.buildings[j]):
						overlaps += 1
	assert_eq(overlaps, 0, "bâtiments qui se chevauchent (murs confondus)")


## Le pied d'une tour (un gradin est posé sur l'immeuble dessous, jalon « Monde »).
static func _root(map: IslandMap, i: int) -> int:
	while map.buildings[i].base >= 0:
		i = map.buildings[i].base
	return i


func test_physics_ground_matches_height_at() -> void:
	var map := _map()
	var builder := IslandBuilder.new(map)
	add_node(builder.root)
	await builder.build(tree)
	await physics_frames(2)
	var space := builder.root.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var checked := 0
	var worst := 0.0
	for n in 600:
		var x := rng.randf_range(map.origin.x, map.origin.x + map.size_meters().x)
		var z := rng.randf_range(map.origin.y, map.origin.y + map.size_meters().y)
		if not map.is_land(x, z):
			continue
		var query := PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -60.0, z))
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			_fail("aucun sol sous (%.0f, %.0f)" % [x, z])
			continue
		if hit["collider"] is IslandBuilder.TerrainBody:
			checked += 1
			worst = maxf(worst, absf(hit["position"].y - map.height_at(x, z)))
	print("      %d points vérifiés, écart max %.3f m" % [checked, worst])
	assert_true(checked > 100, "assez de points sur le terrain")
	assert_true(worst < 0.05, "le sol physique suit height_at()")


## Au bord du disque d'un carrefour, une route en pente faisait une marche de
## 20 à 50 cm (bloquant aux embranchements asphalte/terre).
func test_roads_meet_junctions_without_step() -> void:
	var map := _map()
	var builder := IslandBuilder.new(map)
	add_node(builder.root)
	await builder.build(tree)
	await physics_frames(2)
	var space := builder.root.get_world_3d().direct_space_state
	var worst := 0.0
	var where := ""
	for j in map.junctions:
		for road in map.roads:
			if road.from_node != j.node and road.to_node != j.node:
				continue
			var from_start := road.from_node == j.node
			var reach := minf(j.radius + IslandGenerator.JUNCTION_SHOULDER + IslandGenerator.JUNCTION_RAMP + 4.0, road.length() * 0.5)
			for side: float in [-1.0, 0.0, 1.0]:
				var last := NAN
				var s := 0.0
				while s < reach:
					var at: Array = IslandBuilder.road_point(road, s if from_start else road.length() - s)
					var p: Vector3 = at[0]
					var dir: Vector3 = at[1]
					p += Vector3(-dir.z, 0, dir.x) * side * (road.half_width - 0.5)
					var query := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p - Vector3(0, 6, 0))
					var hit := space.intersect_ray(query)
					if not hit.is_empty() and not String((hit["collider"] as Node).name).begins_with("Routes"):
						hit = {}
					if not hit.is_empty():
						var y: float = hit["position"].y
						if not is_nan(last) and absf(y - last) > worst:
							worst = absf(y - last)
							where = "%s (%s), %.1f m du carrefour %s" % [road.name, road.type, s, j.node]
						last = y
					s += 0.25
	print("      plus grande marche : %.3f m (%s)" % [worst, where])
	assert_true(worst < 0.08, "pas de marche à l'entrée des carrefours : %.2f m, %s" % [worst, where])


func test_gps_connects_every_landmark() -> void:
	var map := _map()
	var g := map.graph
	for a in map.landmarks:
		for b in map.landmarks:
			if a == b:
				continue
			var pa: Vector3 = a["position"]
			var pb: Vector3 = b["position"]
			var from := Vector2(pa.x, pa.z)
			var to := Vector2(pb.x, pb.z)
			var route := g.route(from, to)
			var label := "%s → %s" % [a["name"], b["name"]]
			if route.size() < 2:
				_fail("pas d'itinéraire " + label)
				continue
			if a["name"] in BY_SEA or b["name"] in BY_SEA:
				# L'Îlot : pas de route ; le GPS mène au bout de route le plus
				# proche, puis à vol d'oiseau (Gps._update).
				continue
			assert_true(route[0].distance_to(from) < 20.0, "départ près de " + label)
			assert_true(route[route.size() - 1].distance_to(to) < 20.0, "arrivée près de " + label)
			for i in range(1, route.size()):
				if route[i - 1].distance_to(route[i]) > 10.0:
					_fail("itinéraire troué " + label)
					break
			# Les bouts hors de la route (cour, aire d'un hangar) comptent aussi.
			var length := IslandMap.RoadGraph.length_of(route) + route[0].distance_to(from) 					+ route[route.size() - 1].distance_to(to)
			assert_true(length >= from.distance_to(to) - 1.0, "longueur de " + label)
		if not failures.is_empty():
			return


func test_gps_route_from_middle_of_a_street() -> void:
	var map := _map()
	# Milieu d'une longue route : il faut partir de là, pas du carrefour le plus proche.
	var road: IslandMap.Road = null
	for r in map.roads:
		if r.type == &"route" and r.length() > 400.0:
			road = r
			break
	assert_true(road != null, "une longue route")
	if road == null:
		return
	var mid := road.points[road.points.size() / 2]
	var dest: Vector3 = map.landmark("Centre-ville")["position"]
	var route := map.graph.route(Vector2(mid.x, mid.z), Vector2(dest.x, dest.z))
	assert_true(route.size() > 2, "itinéraire trouvé")
	assert_true(route[0].distance_to(Vector2(mid.x, mid.z)) < 1.0, "part du milieu de la route")


func test_map_image_shows_land_and_sea() -> void:
	var map := _map()
	var painter := IslandMapImage.new(map)
	painter.paint()
	var img := painter.image
	assert_eq(img.get_size(), Vector2i(map.size_meters() / IslandMapImage.METERS_PER_PIXEL), "taille de l'image")
	var corner := img.get_pixel(2, 2)
	assert_true(_color_distance(corner, IslandMapImage.SEA_DEEP) < 0.05, "le large est bleu nuit")
	for l in map.landmarks:
		var p: Vector3 = l["position"]
		var px := painter.to_pixel(Vector2(p.x, p.z))
		var col := img.get_pixelv(Vector2i(px))
		assert_true(_color_distance(col, IslandMapImage.SEA_DEEP) > 0.2 and _color_distance(col, IslandMapImage.SEA_SHALLOW) > 0.1,
				"%s n'est pas dans la mer sur la carte" % l["name"])


func test_parked_cars_follow_district_wealth() -> void:
	var map := _map()
	var catalog := {}
	for path in VehicleCatalog.PATHS:
		catalog[path.get_file().get_basename()] = load(path) as VehicleData
	var mean_power := {}
	for zone in map.zones:
		for model: String in zone.vehicle_weights:
			assert_true(catalog.has(model), "%s existe (quartier %s)" % [model, zone.id])
		if zone.vehicle_weights.is_empty():
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var total := 0.0
		for i in 400:
			var model := zone.pick_vehicle(rng)
			total += (catalog[model] as VehicleData).power_kw if catalog.has(model) else 0.0
		mean_power[zone.id] = total / 400.0
	print("      puissance moyenne des voitures garées : ghetto %.0f kW, palmiers %.0f kW, centre %.0f kW, hauts %.0f kW" % [
			mean_power[&"ghetto"], mean_power[&"moyen"], mean_power[&"centre"], mean_power[&"riche"]])
	assert_true(mean_power[&"ghetto"] < mean_power[&"centre"], "le ghetto roule moins fort que le centre")
	assert_true(mean_power[&"centre"] < mean_power[&"riche"], "le centre roule moins fort que les Hauts")


func test_mesh_kit_faces_point_outward() -> void:
	var kit := MeshKit.new()
	var center := Vector3(1, 2, 3)
	kit.add_box(Vector3(2, 1, 3), Transform3D(Basis(), center), Color.WHITE)
	kit.add_cylinder(0.5, 0.4, 2.0, 8, Transform3D(Basis(), center), Color.WHITE, true, Color.WHITE)
	var wrong := 0
	for t in kit.vertices.size() / 3:
		var a := kit.vertices[t * 3]
		var b := kit.vertices[t * 3 + 1]
		var c := kit.vertices[t * 3 + 2]
		# Face avant de Godot : sens horaire, normale (c - a) × (b - a).
		var n := (c - a).cross(b - a)
		var centroid := (a + b + c) / 3.0
		if n.dot(centroid - center) <= 0.0 or kit.normals[t * 3].dot(n) <= 0.0:
			wrong += 1
	assert_eq(wrong, 0, "triangles tournés vers l'intérieur")


func test_radar_clips_lines_on_its_rim() -> void:
	var hits := Radar._circle_hits(Vector2(-20, 0), Vector2(20, 0), 10.0)
	assert_eq(hits.size(), 2, "deux points sur le bord")
	if hits.size() == 2:
		assert_almost(hits[0].x, -10.0, 0.001)
		assert_almost(hits[1].x, 10.0, 0.001)
	assert_eq(Radar._circle_hits(Vector2(-20, 15), Vector2(20, 15), 10.0).size(), 0, "ligne hors du radar")
	assert_eq(Radar._circle_hits(Vector2(0, 0), Vector2(20, 0), 10.0).size(), 1, "sortie du radar")


func test_dense_districts_fill_their_blocks() -> void:
	var map := _map()
	var rows := {}
	for b in map.buildings:
		var key := "%s/%d" % [map.zones[b.zone_index - 1].id, b.row]
		rows[key] = rows.get(key, 0) + 1
		# Arrière-cours et cœurs d'îlots restent dans leur quartier.
		assert_eq(map.zone_index_at(b.position.x, b.position.z), b.zone_index, "bâtiment dans son quartier")
	print("      ghetto : %d sur rue, %d derrière, %d au cœur des pâtés" % [rows.get("ghetto/0", 0),
			rows.get("ghetto/1", 0) + rows.get("ghetto/2", 0) + rows.get("ghetto/3", 0), rows.get("ghetto/4", 0)])
	assert_true(rows.get("ghetto/1", 0) > 100, "deuxième rangée au ghetto")
	assert_true(rows.get("ghetto/3", 0) > 20, "quatrième rangée au ghetto")
	assert_true(rows.get("ghetto/4", 0) > 200, "cœurs d'îlots bâtis au ghetto")
	assert_true(rows.get("centre/1", 0) > 30, "deuxième rangée au centre-ville")
	assert_eq(rows.get("riche/1", 0) + rows.get("riche/4", 0), 0, "Les Hauts gardent leurs jardins")
	assert_eq(rows.get("plage/4", 0), 0, "pas de cœurs d'îlots à la plage")


func test_back_rows_keep_away_from_the_streets() -> void:
	var map := _map()
	var close := 0
	for b in map.buildings:
		if b.row == 0:
			continue
		assert_true(b.front != 0.0, "façade orientée")
		# Le centre d'un immeuble de cœur d'îlot est loin de l'asphalte.
		if b.row == 4 and map.road_clearance_at(b.position.x, b.position.z).x < 24.0:
			close += 1
	assert_eq(close, 0, "cœurs d'îlots à plus de 24 m des rues")


func test_roofs_follow_the_building() -> void:
	var map := _map()
	var counts := [0, 0, 0, 0, 0, 0, 0]
	for b in map.buildings:
		counts[b.roof] += 1
		var floors := b.floors()
		if b.roof == IslandMap.ROOF_PITCHED:
			assert_true(floors <= 2, "toit en pente seulement sur les petits immeubles")
			assert_eq(b.details & (IslandMap.DETAIL_ROOF_AC | IslandMap.DETAIL_WATER_TANK
					| IslandMap.DETAIL_ANTENNA | IslandMap.DETAIL_DISH | IslandMap.DETAIL_STAIRWELL), 0,
					"rien sur un toit en tuiles")
		if b.details & IslandMap.DETAIL_STAIRWELL:
			assert_eq(b.roof, IslandMap.ROOF_PARAPET, "cage d'escalier sur un toit-terrasse")
			assert_true(floors >= 3, "cage d'escalier sur un immeuble")
		if b.details & IslandMap.DETAIL_WATER_TANK:
			assert_true(b.size.x >= 8.0 and b.size.z >= 8.0, "réservoir sur un toit assez grand")
		if b.details & IslandMap.DETAIL_FIRE_ESCAPE:
			assert_true(floors >= 2, "escalier de secours sur deux étages au moins")
			assert_eq(b.details & IslandMap.DETAIL_BALCONIES, 0, "balcons ou escalier, pas les deux")
	print("      toits : %d plats, %d à rebord, %d en pente, %d pyramides, %d dômes, %d flèches, %d sheds" % counts)
	assert_true(counts[IslandMap.ROOF_PITCHED] > 100, "des toits en tuiles")
	assert_true(counts[IslandMap.ROOF_PARAPET] > 500, "des toits-terrasses à rebord")


func test_window_columns_match_the_shader_grid() -> void:
	var map := _map()
	var checked := 0
	for i in range(0, map.buildings.size(), 37):
		var b := map.buildings[i]
		var basis := Basis(Vector3.UP, b.yaw)
		for n: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
			var face := BuildingDetails.Face.new(n, b)
			var world_n := basis * n
			for u in BuildingDetails.window_columns(b, face):
				assert_true(absf(u) + BuildingDetails.WS * 0.5 <= face.half_length + 0.01, "fenêtre entière sur le mur")
				# Même abscisse que le shader : (x, z) · (−n.z, n.x).
				var p := b.position + basis * face.point(u, 0.0, 0.0)
				var along := p.x * -world_n.z + p.z * world_n.x
				var phase := fposmod(along, BuildingDetails.WS)
				assert_almost(phase, BuildingDetails.WS * 0.5, 0.01, "milieu d'une colonne de fenêtres")
				checked += 1
	assert_true(checked > 200, "colonnes vérifiées")


func test_building_details_stay_on_the_building() -> void:
	var map := _map()
	var batch := BuildingDetails.Batch.new()
	var tested := 0
	for b in map.buildings:
		if b.details == 0 and b.roof != IslandMap.ROOF_PARAPET:
			continue
		var before := batch.near.size() + batch.far.size() + batch.cylinders.size()
		var start := [batch.near.size(), batch.far.size(), batch.cylinders.size()]
		BuildingDetails.add(batch, b, b.position.y, 0.3)
		var inv := Transform3D(Basis(Vector3.UP, b.yaw), b.position).affine_inverse()
		var lists := [batch.near, batch.far, batch.cylinders]
		for li in 3:
			var list: Array[Transform3D] = lists[li]
			for k in range(start[li], list.size()):
				var local := inv * list[k].origin
				# (Marquises : jusqu'à MARQUEE_DEPTH du mur ; cheminées, silos et
				# mâts montent bien au-dessus du toit.)
				var reach := BuildingDetails.MARQUEE_DEPTH + 0.2
				assert_true(absf(local.x) <= b.size.x * 0.5 + reach and absf(local.z) <= b.size.z * 0.5 + reach,
						"détail collé au bâtiment")
				var tall := b.details & (IslandMap.DETAIL_CHIMNEY | IslandMap.DETAIL_SILOS | IslandMap.DETAIL_MAST) \
						or b.roof in [IslandMap.ROOF_SPIRE, IslandMap.ROOF_DOME, IslandMap.ROOF_PYRAMID]
				assert_true(local.y > -0.5 and local.y < b.size.y + (34.0 if tall else 6.0), "détail à hauteur du bâtiment (%.1f, toit %d, détails %d, haut %.1f)" % [local.y, b.roof, b.details, b.size.y])
		assert_true(batch.near.size() + batch.far.size() + batch.cylinders.size() > before, "détails ajoutés")
		tested += 1
		if tested >= 150:
			break
	assert_eq(tested, 150, "bâtiments habillés")


func test_window_relief_follows_the_windows() -> void:
	# Appuis (et encadrements) : un par fenêtre entière de la façade sur rue,
	# collés au mur, sous la fenêtre que dessine le shader.
	var map := _map()
	var checked := 0
	for b in map.buildings:
		if b.front == 0.0 or b.size.y < 8.0:
			continue
		var batch := BuildingDetails.Batch.new()
		BuildingDetails.add(batch, b, b.position.y, 0.2)
		var front := BuildingDetails.Face.new(Vector3(0, 0, b.front), b)
		var rows := BuildingDetails.window_rows(b, 0.0)
		var cols := BuildingDetails.window_columns(b, front)
		assert_eq(batch.relief.size(), rows.size() * cols.size(), "un appui par fenêtre (quartier modeste)")
		var inv := Transform3D(Basis(Vector3.UP, b.yaw), b.position).affine_inverse()
		for xf in batch.relief:
			var local := inv * xf.origin
			assert_almost(local.z * b.front, b.size.z * 0.5 + 0.07, 0.01, "collé à la façade sur rue")
			var u := local.x
			var near := INF
			for c in cols:
				near = minf(near, absf(c - u))
			assert_almost(near, 0.0, 0.01, "sous une colonne de fenêtres")
			var in_floor := fposmod(local.y + 0.05, BuildingDetails.FH)
			assert_almost(in_floor, BuildingDetails.WINDOW_BOTTOM * BuildingDetails.FH, 0.01, "au bas de la fenêtre")
		checked += 1
		if checked >= 60:
			break
	assert_eq(checked, 60, "bâtiments vérifiés")


func test_doors_avoid_shopfronts() -> void:
	var b := IslandMap.Building.new()
	b.size = Vector3(14.0, 10.0, 10.0)
	b.front = 1.0
	b.color = Color(0.7, 0.6, 0.5)
	# Toute la façade est une vitrine sauf un passage au bout.
	var spans := PackedVector2Array([Vector2(-7.0, 2.0)])
	var doors := 0
	for n in 20:
		b.detail_seed = n
		var batch := BuildingDetails.Batch.new()
		BuildingDetails.add(batch, b, 0.0, 0.5, spans)
		for xf in batch.near:
			# La porte : boîte de 1,3 × 2,3 m posée au sol sur la façade.
			if is_equal_approx(xf.basis.get_scale().y, 2.3):
				assert_true(xf.origin.x > 3.0 - 0.01, "porte hors de la vitrine")
				doors += 1
	assert_true(doors >= 10, "une porte trouve sa place le plus souvent")


func test_public_buildings_find_their_place() -> void:
	var map := _map()
	var L := IslandLayoutScript
	assert_eq(map.services.size(), L.SERVICES.size(), "tous les bâtiments publics ont trouvé une place")
	var grid := {}
	for i in map.buildings.size():
		var p := map.buildings[i].position
		var cell := Vector2i(floori(p.x / 64.0), floori(p.z / 64.0))
		if not grid.has(cell):
			grid[cell] = []
		grid[cell].append(i)
	for i in mini(map.services.size(), L.SERVICES.size()):
		var svc := map.services[i]
		var spec: Dictionary = L.SERVICES[i]
		assert_eq(svc.kind, spec["kind"], "dans l'ordre de la liste")
		var near: Vector3 = map.landmark(spec["near"])["position"]
		var d := Vector2(svc.position.x, svc.position.z).distance_to(Vector2(near.x, near.z))
		assert_true(d < float(spec["distance"]) + 160.0, "%s près de %s (%.0f m)" % [svc.kind, spec["near"], d])
		# L'emprise : ni sur la chaussée, ni dans un immeuble.
		var size := ServiceModel.size_of(svc.kind)
		var xf := svc.transform()
		var on_road := 0
		for a in 9:
			for b in 9:
				var p := xf * Vector3((a / 8.0 - 0.5) * size.x, 0.0, (b / 8.0 - 0.5) * size.z)
				if map.road_clearance_at(p.x, p.z).x < 1.5:
					on_road += 1
		assert_eq(on_road, 0, "%s : pas sur la chaussée" % svc.kind)
		var fake := IslandMap.Building.new()
		fake.position = svc.position
		fake.yaw = svc.yaw
		fake.size = size
		var c := Vector2i(floori(svc.position.x / 64.0), floori(svc.position.z / 64.0))
		var hits := 0
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for j: int in grid.get(c + Vector2i(dx, dz), []):
					if _footprints_overlap(fake, map.buildings[j]):
						hits += 1
		assert_eq(hits, 0, "%s : aucun immeuble dans son emprise" % svc.kind)
		if not svc.name.is_empty():
			assert_false(map.landmark(svc.name).is_empty(), "%s : lieu du GPS" % svc.name)


func test_landmark_models_fit_their_footprint() -> void:
	for kind: StringName in LandmarkModel.SIZES:
		var size := LandmarkModel.size_of(kind)
		var built := LandmarkModel.build(kind, 0.9, 1)
		var mesh: ArrayMesh = built["mesh"]
		assert_true(mesh.get_surface_count() >= 2, "%s : un maillage" % kind)
		var box := mesh.get_aabb()
		assert_true(box.position.x >= -size.x * 0.5 - 1.0 and box.end.x <= size.x * 0.5 + 1.0, "%s : dans sa largeur (%s)" % [kind, box])
		assert_true(box.position.z >= -size.z * 0.5 - 1.0 and box.end.z <= size.z * 0.5 + 1.0, "%s : dans sa profondeur (%s)" % [kind, box])
		assert_true(box.end.y <= size.y + 0.6, "%s : pas plus haut que prévu (%.1f m)" % [kind, box.end.y])
		var shapes: Array = built["shapes"]
		assert_true(shapes.size() >= 3, "%s : des collisions" % kind)
		for pair: Array in shapes:
			var at: Vector3 = (pair[1] as Transform3D).origin
			assert_true(absf(at.x) <= size.x * 0.5 + 0.5 and absf(at.z) <= size.z * 0.5 + 0.5, "%s : collision dans l'emprise" % kind)
		# La façade ou le portail est dégagé pour qu'on puisse arriver par la rue.
		var exit := LandmarkModel.exit_local(kind)
		for pair: Array in shapes:
			var shape: BoxShape3D = pair[0]
			var local := (pair[1] as Transform3D).affine_inverse() * (exit + Vector3.UP)
			var inside := absf(local.x) < shape.size.x * 0.5 and absf(local.y) < shape.size.y * 0.5 					and absf(local.z) < shape.size.z * 0.5
			assert_false(inside, "%s : on arrive devant l'entrée sans être dans un mur" % kind)
	# Les modèles faits dans Blender sont bien chargés (des milliers de triangles).
	for kind: StringName in LandmarkModel.BLENDER_MODELS:
		var mesh: ArrayMesh = LandmarkModel.build(kind, 0.5)["mesh"]
		var triangles := 0
		for s in mesh.get_surface_count():
			triangles += (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		assert_true(triangles > 1500, "%s : modèle Blender chargé (%d triangles)" % [kind, triangles])


static func _footprints_overlap(a: IslandMap.Building, b: IslandMap.Building) -> bool:
	# Test des axes séparateurs sur les deux rectangles (plan x, z).
	var axes := [Vector2(cos(a.yaw), -sin(a.yaw)), Vector2(sin(a.yaw), cos(a.yaw)),
			Vector2(cos(b.yaw), -sin(b.yaw)), Vector2(sin(b.yaw), cos(b.yaw))]
	var ca := Vector2(a.position.x, a.position.z)
	var cb := Vector2(b.position.x, b.position.z)
	for axis: Vector2 in axes:
		var ra := _projected_radius(a, axis)
		var rb := _projected_radius(b, axis)
		if absf((cb - ca).dot(axis)) >= ra + rb - 0.01:
			return false
	return true


static func _projected_radius(b: IslandMap.Building, axis: Vector2) -> float:
	var ax := Vector2(cos(b.yaw), -sin(b.yaw)) * b.size.x * 0.5
	var az := Vector2(sin(b.yaw), cos(b.yaw)) * b.size.z * 0.5
	return absf(ax.dot(axis)) + absf(az.dot(axis))


static func _color_distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func test_walk_height_follows_sidewalk() -> void:
	# Le trottoir visible = bordure de la route, en pente du bord de l'asphalte
	# (route + ROAD_LIFT) jusqu'à SHOULDER_EDGE au-dessus du terrain enfoncé.
	var map := _map()
	var checked := 0
	for road in map.roads:
		if road.length() < 30.0 or road.trim_start + road.trim_end > road.length() - 20.0:
			continue
		var at: Array = IslandBuilder.road_point(road, road.length() * 0.5)
		var p: Vector3 = at[0]
		var dir: Vector3 = at[1]
		var right := Vector3(-dir.z, 0, dir.x)
		for d: float in [0.4, 0.8, 1.2]:
			var q := p + right * (road.half_width + d)
			var clearance := map.road_clearance_at(q.x, q.z)
			if absf(clearance.x - d) > 0.05:
				continue  # une autre route plus proche
			var drawn := p.y + IslandMap.ROAD_LIFT - (IslandMap.ROAD_LIFT + IslandGenerator.ROAD_SINK - IslandMap.SHOULDER_EDGE) * d / IslandMap.SHOULDER
			assert_almost(map.walk_height_at(q.x, q.z), maxf(drawn, map.height_at(q.x, q.z)), 0.02,
					"pieds au ras du trottoir à %.1f m du bord" % d)
			assert_true(map.walk_height_at(q.x, q.z) >= map.height_at(q.x, q.z), "jamais sous le terrain")
			checked += 1
		if checked > 60:
			break
	assert_true(checked > 30, "assez de trottoirs vérifiés (%d)" % checked)


# --- Jalon « Rues » -------------------------------------------------------------------

## Plus grand pâté (m²) du ghetto et des Palmiers : la surface d'un seul
## tenant, à terre, sans asphalte, dans le rectangle des deux quartiers.
static func largest_block(map: IslandMap, rect: Rect2, step: float) -> float:
	var cols := int(rect.size.x / step)
	var rows := int(rect.size.y / step)
	var free := PackedByteArray()
	free.resize(cols * rows)
	for j in rows:
		for i in cols:
			var x := rect.position.x + (i + 0.5) * step
			var z := rect.position.y + (j + 0.5) * step
			free[j * cols + i] = 1 if map.is_land(x, z) and map.road_clearance_at(x, z).x > 0.0 else 0
	var best := 0
	var best_at := Vector2.ZERO
	var seen := PackedByteArray()
	seen.resize(cols * rows)
	for start in cols * rows:
		if free[start] == 0 or seen[start] == 1:
			continue
		var stack: Array[int] = [start]
		seen[start] = 1
		var count := 0
		while not stack.is_empty():
			var k: int = stack.pop_back()
			count += 1
			var i := k % cols
			var j := k / cols
			for n: int in [k - 1 if i > 0 else -1, k + 1 if i < cols - 1 else -1, k - cols if j > 0 else -1, k + cols if j < rows - 1 else -1]:
				if n >= 0 and free[n] == 1 and seen[n] == 0:
					seen[n] = 1
					stack.append(n)
		if count > best:
			best = count
			best_at = rect.position + Vector2(start % cols, start / cols) * step
	print("      plus grand pâté : %.0f m², autour de (%.0f, %.0f)" % [best * step * step, best_at.x, best_at.y])
	return best * step * step


## Une rue du jalon « Rues » (pas une piste de cap ni la montée du mirador).
static func _town_street(road: Dictionary) -> bool:
	return road["type"] != &"piste" and not road.get("climbs", false)


func test_streets_cut_the_big_blocks() -> void:
	var map := _map()
	# Du ghetto (Rue du Garage) au bout des Palmiers (Rue de la Mairie), de la
	# Rue des Docks à la Rue de la Laverie.
	var rect := Rect2(-750, -300, 1100, 750)
	var biggest := largest_block(map, rect, 5.0)
	# Avant le jalon « Rues » : 200 m sur 230 (plus de 40 000 m²).
	assert_true(biggest < 20000.0, "plus de pâté de 200 m de côté (%.0f m²)" % biggest)
	var added := 0
	for road: Dictionary in IslandLayoutScript.ROADS:
		if road.get("added", false) and _town_street(road):
			added += 1
			assert_eq(road["type"], &"rue", "%s : une rue" % road["name"])
	assert_eq(added, 11, "onze rues ajoutées")


func test_added_streets_are_lined_with_buildings() -> void:
	var map := _map()
	var names := {}
	for road: Dictionary in IslandLayoutScript.ROADS:
		if road.get("added", false) and _town_street(road):
			names[road["name"]] = 0
	for b in map.buildings:
		if b.row != 0:
			continue
		for road in map.roads:
			if not names.has(road.name):
				continue
			var near := false
			for p in road.points:
				if Vector2(p.x, p.z).distance_to(Vector2(b.position.x, b.position.z)) < road.half_width + 14.0:
					near = true
					break
			if near:
				names[road.name] += 1
				break
	for n: String in names:
		print("      %s : %d immeubles sur rue" % [n, names[n]])
		assert_true(names[n] >= 4 or n == "Pasaje de la Sardina", "%s bordée d'immeubles" % n)


## Boutiques et services se placent sur le réseau d'avant les rues ajoutées :
## ils sont restés où le joueur les connaît (positions de la version 1.6.0).
func test_added_streets_move_nothing() -> void:
	var map := _map()
	var before := {
		"Planque (Ghetto)": Vector2(-568, 150), "Hôpital": Vector2(112, 500), "Mairie": Vector2(-76, 569),
		"Caserne des pompiers": Vector2(259, 448), "École": Vector2(144, -139),
		"Casse du Ferrailleur": Vector2(-741, -62), "Garage de Tío Fredo": Vector2(-551, 90),
		"Bijouterie Oro Puro": Vector2(91, 221), "VHS Paradiso": Vector2(91, 540),
		"Église San Judas": Vector2(-61, -209), "Plaza Las Palmeras": Vector2(-61, -245),
	}
	for l in map.landmarks:
		if before.has(l["name"]):
			var p: Vector3 = l["position"]
			assert_true(Vector2(p.x, p.z).distance_to(before[l["name"]]) < 1.5, "%s n'a pas bougé (%.0f, %.0f)" % [l["name"], p.x, p.z])
	var shops: Array = [[&"super24", Vector2(-572, 205)], [&"tacos_loco", Vector2(-568, 181)],
			[&"super24", Vector2(-36, -50)], [&"paco", Vector2(-547.5, 252)],
			[&"flamingo", Vector2(76, -182)], [&"flamingo", Vector2(-695, 26)]]
	for want: Array in shops:
		var found := false
		for s in map.shops:
			if s.id == want[0] and Vector2(s.position.x, s.position.z).distance_to(want[1]) < 1.5:
				found = true
		assert_true(found, "boutique %s à sa place %s" % want)
	# Et rien ne tombe sur la chaussée d'une rue nouvelle.
	for svc in map.services:
		assert_true(map.road_clearance_at(svc.position.x, svc.position.z).x > 0.0, "%s hors de la chaussée" % svc.name)
	for s in map.shops:
		assert_true(map.road_clearance_at(s.position.x, s.position.z).x > 0.0, "%s hors de la chaussée" % s.id)
