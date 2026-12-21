extends TestSuite
## Tests de la vie des rues : personnages (maillage, palette), mobilier urbain,
## passants (trottoirs, voitures qui les renversent ou qu'ils esquivent).

const IslandTests := preload("res://tests/unit/test_island.gd")
const GRID := 32.0


static func _map() -> IslandMap:
	return IslandTests._map()


# --- Quartiers ------------------------------------------------------------------

## J6 : à la frontière, une partie des gens vient d'à côté ; au cœur d'un
## quartier, personne.
func test_neighbours_mix_at_borders() -> void:
	var map := _map()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Frontière ghetto | Palmiers (moyen) à x = -390.
	var border := Vector2(-395.0, -100.0)
	assert_eq(map.zone_at(border.x, border.y).id, &"ghetto")
	var from_next := 0
	for i in 400:
		var zone := map.mixed_zone_at(border.x, border.y, rng)
		assert_true(zone != null)
		if zone and zone.id != &"ghetto":
			from_next += 1
	print("      à la frontière ghetto | Palmiers : %d %% viennent d'à côté" % roundi(from_next / 4.0))
	assert_between(from_next / 400.0, 0.2, 0.6, "mélange à la frontière")
	# Au cœur du centre-ville : à plus de MIX_RADIUS de toute frontière.
	var heart := Vector2(-50.0, 430.0)
	for i in 200:
		assert_eq(map.mixed_zone_at(heart.x, heart.y, rng).id, &"centre")
	assert_true(map.mixed_zone_at(-1500.0, 1400.0, rng) == null, "en mer : personne")


# --- Personnages ------------------------------------------------------------------

func test_character_meshes_are_well_formed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var looks: Array[CharacterLook] = [CharacterLook.marisol()]
	for style: StringName in [&"ghetto", &"riche", &"plage", &"affaires", &"moyen"]:
		for i in 8:
			looks.append(CharacterLook.random(style, rng))
	var most := 0
	for look in looks:
		assert_eq(look.colors.size(), CharacterLook.SLOT_COUNT, "une couleur par emplacement")
		var mesh := CharacterModel.build_mesh(look)
		var arrays := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		assert_eq(colors.size(), vertices.size(), "une couleur par sommet")
		most = maxi(most, vertices.size())
		var bad := 0
		var top := -INF
		var bottom := INF
		for k in vertices.size():
			var slot := roundi(colors[k].r * 255.0)
			var bone := roundi(colors[k].g * 255.0)
			if slot < 0 or slot >= CharacterLook.SLOT_COUNT or bone < 0 or bone > CharacterModel.Bone.SHIN_R:
				bad += 1
			top = maxf(top, vertices[k].y)
			bottom = minf(bottom, vertices[k].y)
		assert_eq(bad, 0, "emplacements et os valides (%s)" % look.mesh_key())
		assert_between(bottom, -0.05, 0.05, "les pieds au sol (%s)" % look.mesh_key())
		assert_between(top, 1.6, 2.1, "taille humaine (%s)" % look.mesh_key())
	print("      %d silhouettes, %d sommets au plus" % [looks.size(), most])
	assert_true(most < 3000, "personnages légers")


func test_palette_rows_are_recycled() -> void:
	CharacterModel.material()
	var before := CharacterModel.free_row_count()
	var rows: Array[int] = []
	for i in 10:
		rows.append(CharacterModel.allocate_row(CharacterLook.marisol()))
	assert_eq(CharacterModel.free_row_count(), before - 10, "10 lignes prises")
	assert_false(rows.has(CharacterModel.PLAYER_ROW), "la ligne de l'héroïne n'est jamais prêtée")
	for row in rows:
		CharacterModel.free_row(row)
	CharacterModel.free_row(rows[0])
	assert_eq(CharacterModel.free_row_count(), before, "lignes rendues une seule fois")


# --- Mobilier -------------------------------------------------------------------

func test_furniture_stays_on_sidewalks() -> void:
	var map := _map()
	var roads := _road_grid(map)
	var houses := _building_grid(map)
	var counts := {}
	var on_road := 0
	var in_building := 0
	for prop in map.props:
		counts[prop.kind] = counts.get(prop.kind, 0) + 1
		if prop.kind == &"serviette" or prop.kind == &"parasol":
			assert_eq(map.surface_at(prop.position.x, prop.position.z), Surfaces.Type.SAND, "%s sur le sable" % prop.kind)
			continue
		# Les chantiers ferment une voie : cônes et barrières sont sur la chaussée.
		if prop.kind in Roadworks.KINDS:
			continue
		var clearance := _road_clearance(roads, prop.position)
		if clearance < -0.05:
			on_road += 1
			print("      %s sur la chaussée en %s (%.2f m)" % [prop.kind, prop.position, clearance])
		if _inside_building(houses, prop.position, 0.2):
			in_building += 1
			print("      %s dans un bâtiment en %s" % [prop.kind, prop.position])
	print("      mobilier : %s" % counts)
	assert_eq(on_road, 0, "aucun objet sur la chaussée")
	assert_eq(in_building, 0, "aucun objet dans un bâtiment")
	assert_true(counts.get(&"lampadaire", 0) > 200, "des lampadaires")
	assert_true(counts.get(&"banc", 0) > 40, "des bancs")
	assert_true(counts.get(&"arret_bus", 0) > 5, "des arrêts de bus")
	assert_true(counts.get(&"serviette", 0) > 20, "des serviettes sur la plage")


func test_scenario_points_sit_on_their_furniture() -> void:
	var map := _map()
	var props := {}
	for prop in map.props:
		var cell := Vector2i(floori(prop.position.x / GRID), floori(prop.position.z / GRID))
		var list: Array = props.get(cell, [])
		list.append(prop)
		props[cell] = list
	var orphans := 0
	for point in map.scenario_points:
		if point.kind in Docks.WORK_POINTS or point.kind in Seaside.POINT_KINDS or point.kind in GolfCourse.POINT_KINDS \
				or point.kind in Villas.POINT_KINDS or point.kind in LandmarkModel.POINT_KINDS \
				or point.kind in StreetLife.POINT_KINDS:
			# Dockers et mécanos : debout sur le quai (voir test_port) ;
			# sauveteurs, paillotes, marins (voir test_seaside) ; golfeurs,
			# transats, bords de piscine, clients de la galerie (voir
			# test_uptown) ; vie des trottoirs (voir test_street_life).
			continue
		if point.shop >= 0:
			# Client d'une boutique : au comptoir du stand ou dans la supérette.
			var shop := map.shops[point.shop]
			if shop.position.distance_to(point.position) > 8.0:
				orphans += 1
			continue
		var cell := Vector2i(floori(point.position.x / GRID), floori(point.position.z / GRID))
		var found := false
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for prop: IslandMap.Prop in props.get(cell + Vector2i(dx, dz), []):
					# Assis sur le banc, ou debout à côté de l'abri de bus.
					if prop.kind == point.kind and prop.position.distance_to(point.position) < 3.0:
						found = true
		if not found:
			orphans += 1
	print("      %d points de scénario" % map.scenario_points.size())
	assert_true(map.scenario_points.size() > 100, "assez de points de scénario")
	assert_eq(orphans, 0, "chaque point est sur son objet")


func test_storefronts_face_the_street() -> void:
	var map := _map()
	var by_zone := {}
	var wrong := 0
	for sf in map.storefronts:
		var zone := map.zones[sf.zone_index - 1]
		by_zone[zone.id] = by_zone.get(zone.id, 0) + 1
		var forward := Basis(Vector3.UP, sf.yaw) * Vector3.FORWARD
		var front := sf.position + forward * 3.0
		var back := sf.position - forward * 3.0
		if map.road_clearance_at(front.x, front.z).x >= map.road_clearance_at(back.x, back.z).x:
			wrong += 1
		assert_false(sf.name.is_empty(), "une enseigne")
	print("      vitrines : %s" % by_zone)
	assert_eq(wrong, 0, "les vitrines regardent la rue")
	assert_true(by_zone.get(&"ghetto", 0) > 40, "des boutiques au ghetto")
	assert_true(by_zone.get(&"centre", 0) > 30, "des boutiques en centre-ville")
	assert_eq(by_zone.get(&"riche", 0), 0, "pas de vitrines chez les riches (villas)")


func test_grime_stays_in_poor_neighbourhoods() -> void:
	var map := _map()
	var counts := {}
	for prop in map.props:
		if prop.kind == &"sacs" or prop.kind == &"pneus" or prop.kind == &"carcasse":
			counts[prop.kind] = counts.get(prop.kind, 0) + 1
			assert_true(map.zones[prop.zone_index - 1].grime > 0.0, "%s dans un quartier sale" % prop.kind)
	print("      saleté : %s" % counts)
	assert_true(counts.get(&"sacs", 0) > 15, "des sacs poubelle")
	assert_true(counts.get(&"carcasse", 0) >= 3, "des épaves")


func test_road_surface_sits_above_the_terrain() -> void:
	var map := _map()
	var checked := 0
	for road in map.roads:
		var mid: Vector3 = IslandBuilder.road_point(road, road.length() * 0.5)[0]
		# Le tablier d'un viaduc n'est pas le sol (voir test_viaduct.gd).
		if ViaductBuilder.lift_at(road, road.length() * 0.5) > IslandMap.Road.RAISED_FROM:
			assert_almost(map.deck_above(mid.x, mid.z), mid.y + IslandMap.ROAD_LIFT, 0.05, "tablier de %s" % road.name)
			continue
		var at := map.road_clearance_at(mid.x, mid.z)
		assert_almost(at.x, -road.half_width, 0.05, "milieu de %s" % road.name)
		assert_almost(at.y, mid.y + IslandMap.ROAD_LIFT, 0.05, "altitude de %s" % road.name)
		# Jamais sous l'asphalte (le terrain peut dépasser un peu dans les pentes).
		assert_true(map.ground_at(mid.x, mid.z) >= at.y - 0.001, "on marche sur %s" % road.name)
		checked += 1
	assert_true(checked > 50, "assez de routes")
	# Loin des routes (sur la plage) : le terrain, tout simplement.
	for prop in map.props:
		if prop.kind == &"serviette" and map.road_clearance_at(prop.position.x, prop.position.z).x > 0.0:
			assert_almost(map.ground_at(prop.position.x, prop.position.z), prop.position.y, 0.001, "hors des routes")
			break


# --- Passants -------------------------------------------------------------------

func test_sidewalks_run_beside_the_road_outside_buildings() -> void:
	var map := _map()
	var peds := _manager(false)
	var houses := _building_grid(map)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var checked := 0
	var inside := 0
	var wrong_offset := 0
	for road_index in map.roads.size():
		if peds._road_ok[road_index] == 0:
			continue
		var r := map.roads[road_index]
		var range_s := peds.sidewalk_range(road_index)
		for k in 4:
			var s := rng.randf_range(range_s.x, range_s.y)
			for side: float in [1.0, -1.0]:
				var p := peds.sidewalk_position(road_index, side, s, 0.0)
				var center: Vector3 = IslandBuilder.road_point(r, s)[0]
				var lateral := Vector2(p.x - center.x, p.z - center.z).length()
				if absf(lateral - (r.half_width + IslandGenerator.WALK_OFFSET)) > 0.05:
					wrong_offset += 1
				if _inside_building(houses, p, 0.25):
					inside += 1
				checked += 1
	print("      %d positions de trottoir, %d dans un bâtiment" % [checked, inside])
	assert_eq(wrong_offset, 0, "à la bonne distance de la chaussée")
	assert_true(inside <= checked / 100, "presque jamais dans un bâtiment")


func test_hit_at_speed_kills_and_bleeds() -> void:
	var peds := _manager(false)
	var deaths: Array[StringName] = []
	var on_stimulus := func(kind: StringName, _o: Vector3, _r: float, _s: Node) -> void: deaths.append(kind)
	EventBus.stimulus_emitted.connect(on_stimulus)
	var ped := _walker(peds)
	var start := ped.global_position
	ped.hit(Vector3(16.0, 0.0, 0.0), start - Vector3(2.0, 0.0, 0.0))
	assert_eq(ped.state, Pedestrian.State.FLYING, "projeté")
	assert_false(ped.alive, "tué sur le coup à 58 km/h")
	for i in 600:
		ped.step(1.0 / 60.0)
		if ped.state != Pedestrian.State.FLYING:
			break
	EventBus.stimulus_emitted.disconnect(on_stimulus)
	var flight := Vector2(ped.global_position.x - start.x, ped.global_position.z - start.z).length()
	print("      projeté à %.1f m" % flight)
	assert_eq(ped.state, Pedestrian.State.DEAD, "mort à l'atterrissage")
	assert_between(flight, 3.0, 40.0, "vol plané raisonnable")
	assert_true(peds.blood_count() >= 2, "du sang au premier rebond et à l'arrivée")
	assert_true(deaths.has(&"mort"), "les passants autour sont prévenus")
	assert_almost(ped.global_position.y, peds.surface_height(ped.global_position), 0.05, "posé au sol")


func test_light_hit_knocks_down_then_runs_away() -> void:
	var peds := _manager(false)
	var ped := _walker(peds)
	ped.hit(Vector3(0.0, 0.0, -5.0), ped.global_position + Vector3(0.0, 0.0, 2.0))
	assert_true(ped.alive, "survit à 18 km/h")
	var states := {}
	for i in 60 * 10:
		ped.step(1.0 / 60.0)
		states[ped.state] = true
	assert_true(states.has(Pedestrian.State.DOWN), "à terre un moment")
	assert_true(ped.state == Pedestrian.State.FLEE or ped.state == Pedestrian.State.WALK, "se relève et repart")


func test_car_ahead_is_dodged_or_runs_over() -> void:
	var peds := _manager(false)
	var car := Vehicle.create(VehicleCatalog.load_all()[1])
	add_node(car)
	car.gravity_scale = 0.0
	var ped := _walker(peds)
	var p := ped.global_position
	# La voiture fonce vers le passant à 54 km/h (son avant est -Z).
	car.global_transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.6, 12.0))
	car.linear_velocity = Vector3(0.0, 0.0, -15.0)
	ped.set_meta(&"seen", car.get_instance_id())
	ped.set_meta(&"will_dodge", true)
	assert_true(peds._test_vehicle(ped, car, ped.global_position - car.global_position), "le passant réagit")
	assert_eq(ped.state, Pedestrian.State.DODGE, "il saute de côté")
	# Un autre, distrait, est pris de plein fouet.
	var other := _walker(peds)
	car.global_transform = Transform3D(Basis.IDENTITY, other.global_position + Vector3(0.0, 0.6, 0.5))
	car.linear_velocity = Vector3(0.0, 0.0, -15.0)
	assert_true(peds._test_vehicle(other, car, other.global_position - car.global_position), "touché")
	assert_eq(other.state, Pedestrian.State.FLYING, "renversé")


func test_street_life_runs_downtown() -> void:
	var map := _map()
	var peds := _manager(true)
	var player := Node3D.new()
	player.add_to_group(&"player")
	add_node(player)
	player.global_position = map.landmark("Centre-ville")["position"]
	peds.refresh_now()
	await physics_frames(60 * 15)
	var houses := _building_grid(map)
	var kinds := {}
	var walking := 0
	var inside := 0
	for ped in peds.active():
		kinds[peds._kind[ped]] = kinds.get(peds._kind[ped], 0) + 1
		if ped.state == Pedestrian.State.WALK:
			walking += 1
			if _inside_building(houses, ped.global_position, 0.3):
				inside += 1
	print("      centre-ville après 15 s : %d passants %s, %d qui marchent, %.2f ms par image" % [
			peds.active_count(), kinds, walking, peds.cost_ms])
	assert_true(peds.active_count() >= 15, "du monde en centre-ville")
	assert_true(walking >= 5, "des gens qui marchent")
	assert_eq(inside, 0, "personne ne marche dans les murs")


# --- Outils -----------------------------------------------------------------------

func _manager(processing: bool) -> Pedestrians:
	var peds := Pedestrians.new()
	peds.map = _map()
	if not processing:
		peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	return peds


## Un passant sur un trottoir du centre-ville.
func _walker(peds: Pedestrians) -> Pedestrian:
	var center: Vector3 = peds.map.landmark("Centre-ville")["position"]
	var snap := peds.nearest_sidewalk(center)
	var zone := peds.map.zone_at(center.x, center.z)
	var rng := RandomNumberGenerator.new()
	var ped := peds._take(zone, &"trottoir")
	ped.reset(CharacterLook.random(&"moyen", rng), center, 0.0)
	ped.start_walking(snap["road"], snap["side"], snap["s"], 1.0)
	return ped


func _road_grid(map: IslandMap) -> Dictionary:
	var grid := {}
	for road in map.roads:
		for i in range(1, road.points.size()):
			var a := Vector2(road.points[i - 1].x, road.points[i - 1].z)
			var b := Vector2(road.points[i].x, road.points[i].z)
			var lo := Vector2i(floori(minf(a.x, b.x) / GRID), floori(minf(a.y, b.y) / GRID))
			var hi := Vector2i(floori(maxf(a.x, b.x) / GRID), floori(maxf(a.y, b.y) / GRID))
			for cz in range(lo.y, hi.y + 1):
				for cx in range(lo.x, hi.x + 1):
					var list: Array = grid.get(Vector2i(cx, cz), [])
					list.append([a, b, road.half_width])
					grid[Vector2i(cx, cz)] = list
	return grid


## Distance au bord de la chaussée la plus proche (négative : sur la chaussée).
func _road_clearance(grid: Dictionary, p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	var c := Vector2i(floori(q.x / GRID), floori(q.y / GRID))
	var best := INF
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for seg: Array in grid.get(c + Vector2i(dx, dz), []):
				var closest := Geometry2D.get_closest_point_to_segment(q, seg[0], seg[1])
				best = minf(best, q.distance_to(closest) - float(seg[2]))
	return best


func _building_grid(map: IslandMap) -> Dictionary:
	var grid := {}
	for b in map.buildings:
		var reach := Vector2(b.size.x, b.size.z).length() * 0.5
		var lo := Vector2i(floori((b.position.x - reach) / GRID), floori((b.position.z - reach) / GRID))
		var hi := Vector2i(floori((b.position.x + reach) / GRID), floori((b.position.z + reach) / GRID))
		for cz in range(lo.y, hi.y + 1):
			for cx in range(lo.x, hi.x + 1):
				var list: Array = grid.get(Vector2i(cx, cz), [])
				list.append(b)
				grid[Vector2i(cx, cz)] = list
	return grid


## Le point est-il dans l'emprise d'un bâtiment (rétrécie de `margin`) ?
func _inside_building(grid: Dictionary, p: Vector3, margin: float) -> bool:
	var c := Vector2i(floori(p.x / GRID), floori(p.z / GRID))
	for b: IslandMap.Building in grid.get(c, []):
		var rel := Vector2(p.x - b.position.x, p.z - b.position.z)
		var axis_x := Vector2(cos(b.yaw), -sin(b.yaw))
		var axis_z := Vector2(sin(b.yaw), cos(b.yaw))
		if absf(rel.dot(axis_x)) < b.size.x * 0.5 - margin and absf(rel.dot(axis_z)) < b.size.z * 0.5 - margin:
			return true
	return false
