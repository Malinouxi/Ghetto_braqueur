extends TestSuite
## Quartiers simplifiés vus de loin (J7) : chaque carré de l'île a son sol
## simplifié (routes posées dessus) et une copie de ses immeubles et bâtiments
## publics ; il ne se dessine qu'au-delà de FAR_FROM m, et ses morceaux
## détaillés ne se dessinent qu'en deçà (parent de visibilité), sans trou
## entre les deux. En hélicoptère, la caméra voit toute l'île.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")

## L'île construite sans ce qui n'a rien à voir ; `with_detail` : avec le sol
## et les routes détaillés (à relier à leur carré), sinon les immeubles seuls.
func _builder(with_detail := false) -> IslandBuilder:
	var map := IslandTests._map()
	var builder := IslandBuilder.new(map)
	add_node(builder.root)
	if with_detail:
		var terrain := StaticBody3D.new()
		terrain.name = "Terrain"
		builder.root.add_child(terrain)
		for cz in (map.depth - 1) / L.CHUNK_CELLS:
			for cx in (map.width - 1) / L.CHUNK_CELLS:
				builder._build_terrain_chunk(terrain, cx, cz)
		builder._build_roads()
	builder._build_buildings()
	builder.far.build()
	return builder


func test_every_building_has_its_far_copy() -> void:
	var builder := _builder()
	var map := builder.map
	var far := builder.far
	var copies := 0
	var grounds := 0
	for child in far.node.get_children():
		if child is MultiMeshInstance3D:
			copies += (child as MultiMeshInstance3D).multimesh.instance_count
		elif child is MeshInstance3D:
			grounds += 1
	assert_eq(copies, map.buildings.size() + map.services.size(), "chaque immeuble et bâtiment public, une fois")
	assert_true(grounds >= 20, "un sol simplifié par carré de terre (%d)" % grounds)
	var count := far.block_count()
	assert_true(grounds < count.x * count.y, "pas de carré tout en mer")


func test_far_blocks_switch_together_at_their_center() -> void:
	var far := _builder().far
	var size := L.CHUNK_CELLS * FarDistricts.BLOCK_CHUNKS * far.map.cell
	for block: Vector2i in far.blocks:
		var ground: MeshInstance3D = far.blocks[block]
		assert_almost(ground.visibility_range_begin, FarDistricts.FAR_FROM, 0.01, "%s : de loin seulement" % ground.name)
		assert_almost(ground.visibility_range_end, 0.0, 0.01, "%s : jusqu'à l'horizon" % ground.name)
		assert_eq(ground.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s : sans ombre" % ground.name)
		var center := ground.custom_aabb.get_center()
		var expected := far.map.origin + (Vector2(block) + Vector2(0.5, 0.5)) * size
		# Le dernier rang de carrés est plus court (la grille ne tombe pas juste).
		assert_true(absf(center.x - expected.x) < size * 0.26 and absf(center.z - expected.y) < size * 0.26,
				"%s : centré sur son carré" % ground.name)
		var towers := far.node.get_node_or_null("Loin_immeubles_%d_%d" % [block.x, block.y]) as GeometryInstance3D
		if towers:
			assert_eq(towers.custom_aabb, ground.custom_aabb, "%s : immeubles et sol changent ensemble" % ground.name)
			assert_almost(towers.visibility_range_begin, FarDistricts.FAR_FROM, 0.01, "%s : immeubles de loin" % ground.name)


func test_detail_hands_over_without_a_gap() -> void:
	var builder := _builder(true)
	var far := builder.far
	var linked := 0
	for group in ["Terrain", "Routes", "Batiments"]:
		for child in builder.root.get_node(group).get_children():
			if not child is GeometryInstance3D:
				continue
			var parts := String(child.name).split("_")
			var chunk := Vector2i(int(parts[-2]), int(parts[-1]))
			var block := chunk / FarDistricts.BLOCK_CHUNKS
			if not far.blocks.has(block):
				continue
			var parent := (child as Node3D).get_node_or_null((child as Node3D).visibility_parent)
			assert_true(parent == far.blocks[block], "%s : relié à son carré" % child.name)
			linked += 1
	assert_true(linked > 200, "sol, routes et immeubles reliés (%d)" % linked)
	# Le détail tient jusqu'à ce que son carré prenne le relais, même dans un coin.
	var half_diagonal := L.CHUNK_CELLS * FarDistricts.BLOCK_CHUNKS * far.map.cell * sqrt(2.0) * 0.5
	assert_true(FarDistricts.DETAIL_END >= FarDistricts.FAR_FROM + half_diagonal, "pas de trou à la bascule")
	assert_true(IslandBuilder.TERRAIN_VISIBILITY >= FarDistricts.DETAIL_END, "sol détaillé")
	assert_true(IslandBuilder.BUILDING_VISIBILITY >= FarDistricts.DETAIL_END, "immeubles détaillés")


func test_far_ground_follows_the_terrain_and_roads_lie_on_it() -> void:
	var far := _builder().far
	var map := far.map
	var checked := 0
	var buried := 0
	var quads := 0
	for block: Vector2i in far.blocks:
		var ground: MeshInstance3D = far.blocks[block]
		var arrays := ground.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var grid: Vector2i = ground.get_meta(&"grid")
		# Les sommets de la grille sont ceux du terrain (un sur STRIDE).
		for n in range(0, grid.x * grid.y, 37):
			var v := verts[n]
			var i := roundi((v.x - map.origin.x) / map.cell)
			var j := roundi((v.z - map.origin.y) / map.cell)
			assert_almost(v.y, map.heights[j * map.width + i], 0.01, "%s : sommet sur le terrain" % ground.name)
			assert_almost(far.coarse_height(v.x, v.z), v.y, 0.01, "%s : coarse_height au sommet" % ground.name)
			checked += 1
		# Rubans des routes (par quatre sommets) : au-dessus du sol simplifié,
		# bords et milieu.
		var from: int = ground.get_meta(&"ribbons_from")
		for n in range(from, verts.size(), 4):
			var mid := (verts[n] + verts[n + 1] + verts[n + 2] + verts[n + 3]) * 0.25
			for v in [verts[n], verts[n + 2], mid]:
				if (v as Vector3).y < far.coarse_height(v.x, v.z) + 0.05:
					buried += 1
			quads += 1
	assert_true(checked > 200, "sommets vérifiés (%d)" % checked)
	assert_true(quads > 1000, "des routes (%d tronçons)" % quads)
	assert_true(buried <= quads / 100, "routes au-dessus du sol (%d points enterrés sur %d tronçons)" % [buried, quads])


func test_public_buildings_far_box_sits_behind_the_courtyard() -> void:
	var far := _builder().far
	var map := far.map
	var hospital: IslandMap.Service = null
	for svc in map.services:
		if svc.kind == ServiceModel.HOPITAL:
			hospital = svc
	assert_true(hospital != null, "un hôpital")
	if hospital == null:
		return
	var lists: Array = far.towers[far.block_at(hospital.position)]
	var size := ServiceModel.size_of(hospital.kind)
	var found := false
	for n in (lists[0] as Array).size():
		var xf: Transform3D = lists[0][n]
		var local := hospital.transform().affine_inverse() * xf.origin
		if absf(local.x) < 0.5 and lists[1][n] == FarDistricts.SERVICE_COLOR:
			found = true
			assert_almost(xf.basis.y.length(), size.y, 0.01, "de la hauteur du bâtiment")
			assert_true(local.z > 0.0, "au fond du terrain, derrière la cour")
			assert_almost(local.z + xf.basis.z.length() * 0.5, size.z * 0.5, 0.05, "jusqu'à l'arrière du terrain")
	assert_true(found, "l'hôpital a sa boîte vue de loin")


func test_helicopter_camera_sees_the_whole_island() -> void:
	var map := IslandTests._map()
	var extent := map.size_meters().length()
	assert_true(CameraRig.HELI_FAR > extent, "toute l'île d'un bout à l'autre (%.0f m)" % extent)
	assert_true(Sea.FAR > CameraRig.HELI_FAR, "et la mer jusqu'au bout de la vue")
