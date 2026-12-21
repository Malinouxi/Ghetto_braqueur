extends TestSuite
## Jalon « Monde » (1) : volumes des immeubles (gradins, couronnements, sheds,
## marquises).

const IslandTests := preload("res://tests/unit/test_island.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


static func _zone_id(map: IslandMap, b: IslandMap.Building) -> StringName:
	return map.zones[b.zone_index - 1].id


## Un gradin est posé sur le toit de l'immeuble dessous, dans son emprise, plus
## petit, et ses étages continuent la grille des fenêtres du pied de la tour.
func test_tiers_sit_on_their_base() -> void:
	var map := _map()
	var tiers := 0
	var per_zone := {}
	for i in map.buildings.size():
		var t := map.buildings[i]
		if t.base < 0:
			continue
		tiers += 1
		assert_true(t.base < i, "le gradin vient après son immeuble")
		var under := map.buildings[t.base]
		assert_almost(t.position.y, under.position.y + under.size.y, 0.01, "posé sur le toit")
		assert_almost(t.window_floor(), under.window_floor(), 0.01, "même grille d'étages")
		assert_almost(t.yaw, under.yaw, 0.0001)
		assert_eq(t.front, under.front)
		assert_true(t.size.x < under.size.x and t.size.z < under.size.z, "plus petit")
		var basis := Basis(Vector3.UP, under.yaw)
		for sx: float in [-0.5, 0.5]:
			for sz: float in [-0.5, 0.5]:
				var corner := t.position + basis * Vector3(t.size.x * sx, 0.0, t.size.z * sz)
				var local := basis.inverse() * (corner - under.position)
				assert_true(absf(local.x) <= under.size.x * 0.5 + 0.01 and absf(local.z) <= under.size.z * 0.5 + 0.01,
						"dans l'emprise de l'immeuble dessous")
		assert_true(t.position.y + t.size.y - t.window_floor() <= BuildingMassing.MAX_TOTAL_HEIGHT + 0.01, "pas trop haut")
		assert_true(under.upper.size != Vector2.ZERO, "le toit dessous sait qu'il est occupé")
		assert_eq(under.roof, IslandMap.ROOF_PARAPET, "toit-terrasse à rebord sous le gradin")
		# La terrasse est côté rue : le gradin recule.
		var shift := basis.inverse() * (t.position - under.position)
		assert_true(shift.z * (under.front if under.front != 0.0 else 1.0) <= 0.01, "le gradin recule de la rue")
		var root := t.base
		while map.buildings[root].base >= 0:
			root = map.buildings[root].base
		assert_true(i in BuildingMassing.tiers_of(map, root), "retrouvé depuis le pied de la tour")
		var zid := _zone_id(map, t)
		per_zone[zid] = int(per_zone.get(zid, 0)) + 1
	assert_true(int(per_zone.get(&"centre", 0)) >= 8, "des tours en gradins au centre : %s" % per_zone)
	assert_true(int(per_zone.get(&"plage", 0)) >= 3, "et sur le front de mer : %s" % per_zone)
	assert_false(per_zone.has(&"riche"), "pas de tours chez les riches")


## Couronnements au centre et sur le front de mer, sheds au port, marquises dans
## les beaux quartiers ; jamais de climatiseur sous un couronnement.
func test_crowns_sheds_and_marquees() -> void:
	var map := _map()
	var crowns := {}
	var sheds := {}
	var marquees := {}
	for b in map.buildings:
		var zid := _zone_id(map, b)
		if b.roof in [IslandMap.ROOF_PYRAMID, IslandMap.ROOF_DOME, IslandMap.ROOF_SPIRE]:
			crowns[zid] = int(crowns.get(zid, 0)) + 1
			assert_eq(b.details & BuildingMassing.ROOF_ONLY, 0, "rien sur un toit pointu")
			assert_true(b.upper.size == Vector2.ZERO, "rien au-dessus d'un couronnement")
		if b.roof == IslandMap.ROOF_SAWTOOTH:
			sheds[zid] = int(sheds.get(zid, 0)) + 1
			assert_true(b.floors() <= BuildingMassing.SAWTOOTH_MAX_FLOORS, "sheds sur les bâtiments bas")
		if b.details & IslandMap.DETAIL_MARQUEE:
			marquees[zid] = int(marquees.get(zid, 0)) + 1
			assert_eq(b.row, 0, "marquise sur rue")
			assert_true(b.base < 0, "au rez-de-chaussée")
	assert_true(int(crowns.get(&"centre", 0)) >= 5, "couronnements au centre : %s" % crowns)
	assert_true(int(sheds.get(&"port", 0)) >= 3, "sheds au port : %s" % sheds)
	assert_true(int(marquees.get(&"centre", 0)) >= 10, "marquises au centre : %s" % marquees)
	assert_false(marquees.has(&"ghetto"), "pas de marquise au ghetto")


## Détails d'un immeuble qui porte un gradin : rien posé sur le toit dans son
## emprise ; ceux du gradin restent au-dessus de son pied (rien d'enfoui dans
## l'immeuble dessous) ; couronnements et sheds font des triangles.
func test_details_respect_tiers() -> void:
	var under := IslandMap.Building.new()
	under.position = Vector3(0, 2, 0)
	under.size = Vector3(20, 30, 16)
	under.front = 1.0
	under.roof = IslandMap.ROOF_PARAPET
	under.details = IslandMap.DETAIL_ROOF_AC | IslandMap.DETAIL_DISH | IslandMap.DETAIL_ANTENNA
	under.upper = Rect2(Vector2(-7, -7), Vector2(14, 10))
	for seed in 20:
		under.detail_seed = seed
		var batch := BuildingDetails.Batch.new()
		BuildingDetails.add(batch, under, 2.0, 0.6)
		for list: Array[Transform3D] in [batch.near, batch.far]:
			for t in list:
				if t.origin.y > under.position.y + under.size.y + 0.1:
					var inside := under.upper.grow(0.2).has_point(Vector2(t.origin.x, t.origin.z))
					assert_false(inside, "rien sur le toit sous le gradin (graine %d, %s)" % [seed, t.origin])
	var tier := IslandMap.Building.new()
	tier.position = Vector3(0, 32, -2)
	tier.size = Vector3(14, 10.6, 10)
	tier.front = 1.0
	tier.base = 0
	tier.floor_y = 2.0
	tier.roof = IslandMap.ROOF_SPIRE
	tier.details = IslandMap.DETAIL_BALCONIES
	var batch := BuildingDetails.Batch.new()
	BuildingDetails.add(batch, tier, 2.0, 0.6)
	assert_false(batch.roofs.is_empty(), "la flèche")
	for list: Array[Transform3D] in [batch.near, batch.far, batch.relief]:
		for t in list:
			assert_true(t.origin.y >= tier.position.y - 0.2, "rien sous le pied du gradin : %s" % t.origin)
	var shed := IslandMap.Building.new()
	shed.size = Vector3(24, 7, 14)
	shed.roof = IslandMap.ROOF_SAWTOOTH
	var sb := BuildingDetails.Batch.new()
	BuildingDetails.add(sb, shed, 0.0, 0.2)
	assert_false(sb.roofs.is_empty(), "les sheds")
	# Toutes les faces des sheds regardent vers le haut ou vers l'extérieur.
	for k in range(0, sb.roofs.normals.size(), 3):
		var n: Vector3 = sb.roofs.normals[k]
		var c: Vector3 = (sb.roofs.vertices[k] + sb.roofs.vertices[k + 1] + sb.roofs.vertices[k + 2]) / 3.0
		assert_true(n.y > -0.1, "pas de face tournée vers le bas")
		if absf(n.x) > 0.9:
			assert_true(signf(n.x) == signf(c.x), "pignon vers l'extérieur")


## Kit architectural (étape 2) : climatisations et hélisurfaces sur les tours,
## industrie au port ; ce qui dépasse a une collision.
func test_architectural_kit() -> void:
	var map := _map()
	var count := {}
	for b in map.buildings:
		for flag: int in [IslandMap.DETAIL_HVAC, IslandMap.DETAIL_HELIPAD, IslandMap.DETAIL_MAST, IslandMap.DETAIL_PIPES,
				IslandMap.DETAIL_CHIMNEY, IslandMap.DETAIL_DOCK, IslandMap.DETAIL_SILOS]:
			if b.details & flag:
				var key := "%d/%s" % [flag, _zone_id(map, b)]
				count[key] = int(count.get(key, 0)) + 1
		if b.details & IslandMap.DETAIL_HELIPAD:
			assert_true(b.roof == IslandMap.ROOF_PARAPET or b.roof == IslandMap.ROOF_FLAT, "hélisurface sur un toit plat")
			assert_true(b.upper.size == Vector2.ZERO, "rien au-dessus")
		if b.details & IslandMap.DETAIL_CHIMNEY:
			assert_eq(b.roof, IslandMap.ROOF_SAWTOOTH, "cheminée sur les sheds")
		var solids := IslandBuilder.solid_parts(b)
		var expected := 0
		if b.details & IslandMap.DETAIL_CHIMNEY:
			expected += 1
		if b.details & IslandMap.DETAIL_SILOS:
			expected += BuildingDetails.silo_parts(b).size()
		if b.details & IslandMap.DETAIL_DOCK:
			expected += 1
		assert_eq(solids.size(), expected, "une collision par cheminée, silo, quai")
	print("      kit : %s" % count)
	assert_true(int(count.get("%d/centre" % IslandMap.DETAIL_HVAC, 0)) >= 5, "climatisations au centre")
	assert_true(int(count.get("%d/centre" % IslandMap.DETAIL_HELIPAD, 0)) >= 1, "une hélisurface au centre")
	assert_true(int(count.get("%d/port" % IslandMap.DETAIL_DOCK, 0)) >= 3, "quais au port")
	assert_true(int(count.get("%d/port" % IslandMap.DETAIL_PIPES, 0)) >= 3, "tuyaux au port")
	assert_true(int(count.get("%d/port" % IslandMap.DETAIL_CHIMNEY, 0)) >= 1, "cheminée au port")


## Silos dans l'emprise du bâtiment, quai contre la façade arrière.
func test_industry_geometry() -> void:
	var b := IslandMap.Building.new()
	b.size = Vector3(30, 8, 20)
	b.front = 1.0
	b.detail_seed = 5
	for silo: Array in BuildingDetails.silo_parts(b):
		var c: Vector3 = silo[0]
		var r: float = silo[1]
		assert_true(absf(c.x) + r <= b.size.x * 0.5 and absf(c.z) + r <= b.size.z * 0.5, "silo dans l'emprise")
		assert_true(c.z < 0.0, "à l'arrière (façade sur rue en +Z)")
		assert_true(float(silo[2]) > b.size.y, "plus haut que le toit")
	var dock := BuildingDetails.dock_box(b)
	assert_almost(dock.end.z, -b.size.z * 0.5, 0.001, "collé à la façade arrière")
	b.front = -1.0
	dock = BuildingDetails.dock_box(b)
	assert_almost(dock.position.z, b.size.z * 0.5, 0.001, "de l'autre côté si la rue est en -Z")
