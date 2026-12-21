extends TestSuite
## Jalon « Monde » (2) : ruelles entre deux immeubles (bennes, palettes,
## rampes de planches).

const IslandTests := preload("res://tests/unit/test_island.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


## Des ruelles au ghetto et au port, meublées ; rien sur le trottoir ni dans un
## immeuble ; la rampe monte vers le fond de la ruelle.
func test_alleys_are_dressed() -> void:
	var map := _map()
	var alleys := AlleyClutter.find_alleys(map)
	assert_true(alleys.size() > 60, "des ruelles : %d" % alleys.size())
	var count := {}
	for prop in map.props:
		if not prop.kind in AlleyClutter.ALLEY_KINDS:
			continue
		count[prop.kind] = int(count.get(prop.kind, 0)) + 1
		assert_true(map.road_clearance_at(prop.position.x, prop.position.z).x >= StreetClutter.KEEP_OFF_WALK,
				"%s hors du trottoir" % prop.kind)
		for b in map.buildings:
			if absf(b.position.x - prop.position.x) > 40.0 or absf(b.position.z - prop.position.z) > 40.0:
				continue
			var local := Transform3D(Basis(Vector3.UP, b.yaw), b.position).affine_inverse() * prop.position
			assert_false(absf(local.x) < b.size.x * 0.5 - 0.2 and absf(local.z) < b.size.z * 0.5 - 0.2,
					"%s pas dans un immeuble" % prop.kind)
		if prop.kind == &"rampe":
			# Son devant (-Z, le bas des planches) regarde la rue : plus près de l'asphalte.
			var low := prop.position + Basis(Vector3.UP, prop.yaw) * Vector3(0, 0, -3.0)
			var high := prop.position + Basis(Vector3.UP, prop.yaw) * Vector3(0, 0, 3.0)
			assert_true(map.road_clearance_at(low.x, low.z).x < map.road_clearance_at(high.x, high.z).x,
					"rampe : on y monte depuis la rue")
	print("      ruelles : %d, objets : %s" % [alleys.size(), count])
	assert_true(int(count.get(&"benne", 0)) >= 30, "des bennes")
	assert_true(int(count.get(&"palettes", 0)) >= 30, "des palettes")
	assert_true(int(count.get(&"rampe", 0)) >= 3, "quelques rampes")


## Benne et palettes sont solides, la rampe est un plan incliné.
func test_alley_props_collide() -> void:
	for kind: StringName in AlleyClutter.ALLEY_KINDS:
		assert_false(PropMeshes.collision(kind).is_empty(), "%s solide" % kind)
		assert_false(PropMeshes.mesh(kind).get_surface_count() == 0, "%s dessiné" % kind)
	var ramp: ConvexPolygonShape3D = PropMeshes.collision(&"rampe")[0]
	var top := -INF
	for p in ramp.points:
		if p.y > 0.5:
			assert_true(p.z > 0.0, "la lèvre au fond (+Z)")
		top = maxf(top, p.y)
	assert_almost(top, PropMeshes.RAMP_SIZE.y, 0.001)
