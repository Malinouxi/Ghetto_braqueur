extends TestSuite
## Refonte « Rétro » (3/5) : décor des rues (étals, terrasses, kiosques,
## cartons, linge, herbes, voitures sur cales, caisses du port).

const IslandTests := preload("res://tests/unit/test_island.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


static func _clutter(map: IslandMap) -> Dictionary:
	var by_kind := {}
	for prop in map.props:
		if prop.kind in StreetClutter.KINDS:
			if not by_kind.has(prop.kind):
				by_kind[prop.kind] = []
			by_kind[prop.kind].append(prop)
	return by_kind


## Il y a de tout, en quantité raisonnable.
func test_every_kind_is_placed() -> void:
	var by_kind := _clutter(_map())
	var counts := {}
	for kind: StringName in StreetClutter.KINDS:
		counts[kind] = (by_kind.get(kind, []) as Array).size()
		assert_true(counts[kind] > 0, "aucun objet « %s »" % kind)
	print("  décor des rues : ", counts)
	assert_true(counts[&"herbes"] < 4000, "trop d'herbes : %d" % counts[&"herbes"])
	assert_true(counts[&"cales"] < 40, "trop de voitures sur cales : %d" % counts[&"cales"])


## Le décor reste hors des trottoirs et de la chaussée (sauf le linge, en
## l'air) et ne se marche pas dessus.
func test_clutter_keeps_off_the_sidewalk() -> void:
	var map := _map()
	for prop in map.props:
		if not prop.kind in StreetClutter.KINDS or prop.kind == &"linge" or prop.kind == &"herbes":
			continue
		var clearance := map.road_clearance_at(prop.position.x, prop.position.z).x
		assert_true(clearance >= IslandGenerator.SIDEWALK, "%s sur le trottoir à %s (%.2f m)" % [prop.kind, prop.position, clearance])
	var big: Array[IslandMap.Prop] = []
	for prop in map.props:
		if prop.kind in [&"etal", &"kiosque", &"cales", &"terrasse"]:
			big.append(prop)
	for i in big.size():
		for j in range(i + 1, big.size()):
			var d := Vector2(big[i].position.x - big[j].position.x, big[i].position.z - big[j].position.z).length()
			assert_true(d > 1.5, "%s et %s l'un sur l'autre (%s)" % [big[i].kind, big[j].kind, big[i].position])


## Étals, terrasses et kiosques sont devant une vitrine, tournés vers la rue ;
## cartons, linge et herbes collés à une façade des quartiers qui en ont.
func test_clutter_follows_the_districts() -> void:
	var map := _map()
	var by_kind := _clutter(map)
	for kind: StringName in [&"etal", &"terrasse", &"bistrot", &"kiosque"]:
		for prop: IslandMap.Prop in by_kind[kind]:
			var best := INF
			for sf in map.storefronts:
				best = minf(best, Vector2(sf.position.x - prop.position.x, sf.position.z - prop.position.z).length() - sf.width * 0.5)
			assert_true(best < 3.0, "%s loin des vitrines (%s)" % [kind, prop.position])
			var zone := map.zones[prop.zone_index - 1]
			var chance := zone.stall_chance if kind == &"etal" else (zone.kiosk_chance if kind == &"kiosque" else zone.terrace_chance)
			assert_true(chance > 0.0, "%s dans « %s »" % [kind, zone.id])
	for prop: IslandMap.Prop in by_kind[&"linge"]:
		var zone := map.zones[prop.zone_index - 1]
		assert_true(zone.laundry > 0.0, "linge dans « %s »" % zone.id)
		assert_true(prop.position.y - map.height_at(prop.position.x, prop.position.z) >= StreetClutter.LINE_LOW - 0.6,
				"linge trop bas (%s)" % prop.position)
	for kind: StringName in [&"cartons", &"herbes", &"cales"]:
		for prop: IslandMap.Prop in by_kind[kind]:
			assert_true(map.zones[prop.zone_index - 1].grime > 0.0, "%s dans « %s »" % [kind, map.zones[prop.zone_index - 1].id])
	assert_eq(_zone(map, &"riche").laundry, 0.0, "pas de linge chez les riches")


static func _zone(map: IslandMap, id: StringName) -> ZoneData:
	for zone in map.zones:
		if zone.id == id:
			return zone
	return null


## Au port : caisses de poisson à côté des échelles, posées sur la dalle du quai.
func test_port_ladders_have_fish_crates() -> void:
	var map := _map()
	var crates: Array = _clutter(map)[&"caisses_poisson"]
	for ladder: Dictionary in map.ladders:
		if ladder.get("site", &"") != &"port":
			continue
		var top: Vector3 = ladder["position"]
		var near := false
		for prop: IslandMap.Prop in crates:
			if prop.position.distance_to(top) < 6.0:
				near = true
				assert_almost(prop.position.y, top.y - 0.05, 0.01, "caisse sur la dalle du quai")
		assert_true(near, "pas de caisses près de l'échelle %s" % top)


## Maillages : un par type, le linge a sa toile à part (matériau qui
## bouge, préparé une fois), alpha = combien ça pend sous le fil.
func test_meshes() -> void:
	for kind: StringName in StreetClutter.KINDS:
		for v in PropMeshes.variants(kind):
			var mesh := PropMeshes.mesh(kind, v)
			assert_true(mesh != null and mesh.get_surface_count() >= 1, "maillage de %s" % kind)
	var laundry := PropMeshes.mesh(&"linge", 0)
	assert_eq(laundry.get_surface_count(), 2)
	assert_true(laundry.surface_get_material(1) == PropMeshes.laundry_material(), "toile au matériau du vent")
	var arrays := laundry.surface_get_arrays(1)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		if is_zero_approx(verts[i].y):
			assert_almost(colors[i].a, 0.0, 0.001, "pinces : ne bouge pas")
		elif verts[i].y < -0.25:
			assert_true(colors[i].a > 0.3, "le bas du linge bat au vent")
	for kind: StringName in [&"etal", &"kiosque", &"cales"]:
		assert_false(PropMeshes.collision(kind).is_empty(), "%s est solide" % kind)
	assert_true(PropMeshes.collision(&"herbes").is_empty(), "on marche dans les herbes")


## Ajouter le décor n'a rien déplacé : le décor est la dernière passe, et
## avant lui l'île est celle d'avant (mêmes immeubles, mêmes vitrines).
func test_clutter_is_the_last_pass() -> void:
	var map := _map()
	var first := -1
	for i in map.props.size():
		if map.props[i].kind in StreetClutter.KINDS:
			first = i
			break
	assert_true(first > 0)
	for i in range(first, map.props.size()):
		assert_true(map.props[i].kind in StreetClutter.KINDS or map.props[i].kind == &"pneus"
				or map.props[i].kind in StreetLife.LIFE_KINDS or map.props[i].kind in AlleyClutter.ALLEY_KINDS
				or map.props[i].kind in Roadworks.KINDS or map.props[i].kind in StreetDressing.DRESS_KINDS,
				"objet %s après le décor" % map.props[i].kind)
