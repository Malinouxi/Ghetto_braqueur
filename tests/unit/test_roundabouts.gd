extends TestSuite
## Jalon « Monde » (3) : ronds-points (îlot central, sans feux, on tourne
## l'îlot à gauche ; voitures et itinéraires font le tour).

const IslandTests := preload("res://tests/unit/test_island.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


static func _rings(map: IslandMap) -> Array[IslandMap.Junction]:
	var out: Array[IslandMap.Junction] = []
	for j in map.junctions:
		if j.is_roundabout():
			out.append(j)
	return out


func test_roundabouts_have_an_island_and_no_lights() -> void:
	var map := _map()
	var rings := _rings(map)
	assert_eq(rings.size(), IslandLayout.ROUNDABOUTS.size(), "un par nœud du plan")
	for j in rings:
		assert_almost(j.radius, float(IslandLayout.ROUNDABOUTS[j.node]), 0.01)
		assert_almost(j.island, j.radius - IslandLayout.RING_WIDTH, 0.01)
		assert_false(j.has_signals(), "%s : pas de feux" % j.node)
		assert_between(j.ring_lane(), j.island + 2.0, j.radius - 2.0, "voie au milieu de l'anneau")
		var palms := 0
		for xf in map.palms:
			if Vector2(xf.origin.x - j.position.x, xf.origin.z - j.position.z).length() < j.island:
				palms += 1
		assert_eq(palms, 4, "quatre palmiers sur l'îlot")
		for prop in map.props:
			var d := Vector2(prop.position.x - j.position.x, prop.position.z - j.position.z).length()
			if prop.kind == &"feu":
				assert_true(d > j.radius + 8.0, "%s : pas de feu tricolore" % j.node)
			assert_true(d > j.radius - 0.5, "%s : rien sur l'anneau (%s)" % [j.node, prop.kind])
		# Les routes qui arrivent commencent au bord de l'anneau.
		for r in map.roads:
			if r.from_node == j.node:
				assert_true(r.trim_start > j.island + 3.0, "route rognée par l'anneau")
			if r.to_node == j.node:
				assert_true(r.trim_end > j.island + 3.0, "route rognée par l'anneau")


## La trajectoire tourne autour de l'îlot, dans le sens où l'angle diminue
## (îlot à gauche), de l'entrée jusqu'à la sortie.
func test_ring_curve_goes_around_the_island() -> void:
	var c := Vector3(10, 2, 20)
	var r := 10.0
	# On arrive du sud (z+) vers le nord, on sort vers l'ouest (x-) : tourner
	# à gauche fait les trois quarts du tour.
	var p0 := c + Vector3(1.5, 0, 14)
	var p3 := c + Vector3(-14, 0, -1.5)
	var pts := Traffic.ring_curve(c, r, p0, Vector3(0, 0, -1), p3, Vector3(-1, 0, 0))
	assert_true(pts[0].is_equal_approx(p0) and pts[pts.size() - 1].is_equal_approx(p3), "de l'entrée à la sortie")
	var swept := 0.0
	var previous := Vector2(pts[0].x - c.x, pts[0].z - c.z).angle()
	for p in pts:
		var d := Vector2(p.x - c.x, p.z - c.z)
		assert_true(d.length() > r - 2.5, "jamais sur l'îlot")
		var step := wrapf(d.angle() - previous, -PI, PI)
		assert_true(step < 0.3, "toujours dans le même sens")
		swept += step
		previous = d.angle()
	assert_between(-swept, PI * 1.2, PI * 1.8, "trois quarts du tour pour tourner à gauche")
	# À droite : un petit quart.
	var right := Traffic.ring_curve(c, r, p0, Vector3(0, 0, -1), c + Vector3(14, 0, 1.5), Vector3(1, 0, 0))
	var a := 0.0
	previous = Vector2(right[0].x - c.x, right[0].z - c.z).angle()
	for p in right:
		var d := Vector2(p.x - c.x, p.z - c.z)
		a += wrapf(d.angle() - previous, -PI, PI)
		previous = d.angle()
	assert_between(-a, PI * 0.25, PI * 0.8, "un quart de tour pour tourner à droite")


## L'itinéraire (GPS, police, secours) contourne l'îlot.
func test_routes_go_around_the_island() -> void:
	var map := _map()
	for j in _rings(map):
		var c := Vector2(j.position.x, j.position.z)
		var ends: Array[Vector2] = []
		for r in map.roads:
			if r.from_node == j.node:
				var p: Vector3 = IslandBuilder.road_point(r, r.trim_start + 25.0)[0]
				ends.append(Vector2(p.x, p.z))
			elif r.to_node == j.node:
				var p: Vector3 = IslandBuilder.road_point(r, r.length() - r.trim_end - 25.0)[0]
				ends.append(Vector2(p.x, p.z))
		assert_true(ends.size() >= 3, "%s : trois branches au moins" % j.node)
		var route := map.graph.route(ends[0], ends[1])
		assert_true(route.size() > 4, "itinéraire trouvé")
		for p in route:
			assert_true(p.distance_to(c) > j.island + 1.0, "%s : l'itinéraire contourne l'îlot" % j.node)


## Une voiture de la circulation entre, fait le tour sans passer sur l'îlot, et
## repart sur une autre branche.
func test_traffic_drives_around() -> void:
	var map := _map()
	var traffic := Traffic.new()
	traffic.map = map
	add_node(traffic)
	traffic._timer = 1.0e9
	var j := _rings(map)[0]
	var road := -1
	for i in map.roads.size():
		if traffic._road_ok[i] == 1 and map.roads[i].to_node == j.node and traffic.drive_range(i).y - traffic.drive_range(i).x > 40.0:
			road = i
			break
	assert_true(road >= 0, "une branche")
	var car := TrafficCar.new()
	var data: VehicleData = null
	for d in VehicleCatalog.load_all():
		if VehicleCatalog.is_car(d):
			data = d
			break
	traffic.add_car(car, data, CharacterLook.random(&"moyen", RandomNumberGenerator.new()), road, traffic.drive_range(road).y - 30.0, 1)
	var c := Vector2(j.position.x, j.position.z)
	var closest := INF
	var entered := false
	for f in 60 * 14:
		await tree.physics_frame
		var p := car.vehicle.global_position
		closest = minf(closest, Vector2(p.x, p.z).distance_to(c))
		if car.in_junction:
			entered = true
		if entered and not car.in_junction:
			break
	assert_true(entered, "elle s'engage")
	assert_false(car.in_junction, "et ressort")
	assert_true(car.road != road or car.dir != 1, "sur une autre branche")
	assert_true(closest > j.island + 0.5, "jamais sur l'îlot (%.1f m du centre)" % closest)
