extends TestSuite
## Jalon « Monde » (4) : la voie rapide surélevée (Autopista del Sol) : un
## viaduc par-dessus l'Avenida Central, des rampes, des piles hors des routes,
## rien sous le tablier, et la circulation qui y roule.

const IslandTests := preload("res://tests/unit/test_island.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


static func _highway(map: IslandMap) -> int:
	for i in map.roads.size():
		if map.roads[i].elevated:
			return i
	return -1


func test_highway_flies_over_the_avenida() -> void:
	var map := _map()
	var index := _highway(map)
	assert_true(index >= 0, "une voie rapide")
	if index < 0:
		return
	var road := map.roads[index]
	assert_eq(road.type, &"voie_rapide")
	assert_true(road.bare, "ni trottoirs ni façades")
	var highest := 0.0
	for i in road.points.size():
		highest = maxf(highest, road.lift[i])
	assert_true(highest > 6.0, "sur un viaduc (%.1f m au-dessus du sol)" % highest)
	assert_almost(road.lift[0], 0.0, 0.01, "au sol au départ")
	assert_almost(road.lift[road.lift.size() - 1], 0.0, 0.01, "au sol à l'arrivée")
	# L'Avenida passe dessous, avec de la hauteur libre.
	var under := 0
	for other in map.roads:
		if other.name != "Avenida Central":
			continue
		for p in other.points:
			var deck := map.deck_above(p.x, p.z)
			if is_nan(deck):
				continue
			under += 1
			assert_true(deck - p.y > IslandLayout.VIADUCT_CLEARANCE - 0.3,
					"hauteur libre au-dessus de l'Avenida (%.1f m)" % (deck - p.y))
	assert_true(under > 0, "l'Avenida passe sous le viaduc")


func test_terrain_stays_under_the_deck() -> void:
	var map := _map()
	var road := map.roads[_highway(map)]
	var raised := 0
	for i in road.points.size():
		if not road.raised(i):
			continue
		raised += 1
		# Au bout du viaduc, le remblai de la rampe touche le tablier.
		if not (road.raised(i - 3) and road.raised(i + 3)):
			continue
		var p := road.points[i]
		assert_true(map.height_at(p.x, p.z) < p.y - 0.25, "terrain sous le tablier (%.0f m du début)" % road.distances[i])
		# Sous le tablier, on marche sur le terrain, pas sur la chaussée d'en haut.
		assert_true(map.walk_height_at(p.x, p.z) < p.y - 0.25, "on marche dessous (%.0f m)" % road.distances[i])
	assert_true(raised > 40, "un long viaduc (%d points)" % raised)


func test_nothing_stands_under_the_deck() -> void:
	var map := _map()
	for prop in map.props:
		assert_true(is_nan(map.deck_above(prop.position.x, prop.position.z)), "%s sous le viaduc en %s" % [prop.kind, prop.position])
	for xf in map.palms:
		assert_true(is_nan(map.deck_above(xf.origin.x, xf.origin.z)), "palmier sous le viaduc en %s" % xf.origin)
	for b in map.buildings:
		var basis := Basis(Vector3.UP, b.yaw)
		for corner: Vector3 in [Vector3.ZERO, Vector3(b.size.x, 0, b.size.z) * 0.5, Vector3(-b.size.x, 0, b.size.z) * 0.5,
				Vector3(b.size.x, 0, -b.size.z) * 0.5, Vector3(-b.size.x, 0, -b.size.z) * 0.5]:
			var q := b.position + basis * corner
			assert_true(is_nan(map.deck_above(q.x, q.z)), "immeuble sous le viaduc en %s" % b.position)
		if not failures.is_empty():
			return


func test_pillars_hold_the_deck_off_the_roads() -> void:
	var map := _map()
	var road := map.roads[_highway(map)]
	var pillars := ViaductBuilder.pillars(map, road)
	assert_true(pillars.size() >= 10, "des piles (%d)" % pillars.size())
	for pillar: Array in pillars:
		var foot: Vector3 = pillar[0]
		var top: float = pillar[1]
		assert_true(map.road_clearance_at(foot.x, foot.z).x >= 1.0, "pile hors des routes en %s" % foot)
		assert_true(foot.y < map.height_at(foot.x, foot.z), "pile enterrée")
		var deck := map.deck_above(foot.x, foot.z)
		assert_false(is_nan(deck), "pile sous le tablier")
		assert_almost(top, deck - ViaductBuilder.DECK_THICKNESS, 0.5, "pile jusqu'au tablier")


## Le GPS la prend (plus courte que par les rues), et la circulation y roule.
func test_routes_and_traffic_use_it() -> void:
	var map := _map()
	var index := _highway(map)
	var road := map.roads[index]
	var a: Vector3 = IslandBuilder.road_point(road, road.trim_start + 20.0)[0]
	var b: Vector3 = IslandBuilder.road_point(road, road.length() - road.trim_end - 20.0)[0]
	var mid: Vector3 = IslandBuilder.road_point(road, road.length() * 0.5)[0]
	var route := map.graph.route(Vector2(a.x, a.z), Vector2(b.x, b.z))
	var passes := false
	for p in route:
		passes = passes or p.distance_to(Vector2(mid.x, mid.z)) < 6.0
	assert_true(passes, "l'itinéraire passe par le viaduc")
	var traffic := Traffic.new()
	traffic.map = map
	add_node(traffic)
	traffic._timer = 1.0e9
	assert_eq(traffic._road_ok[index], 1, "ouverte à la circulation")
	var data: VehicleData = null
	for d in VehicleCatalog.load_all():
		if VehicleCatalog.is_car(d):
			data = d
			break
	var car := TrafficCar.new()
	var s := road.length() * 0.4
	traffic.add_car(car, data, CharacterLook.random(&"riche", RandomNumberGenerator.new()), index, s, 1)
	for f in 60 * 3:
		await tree.physics_frame
	var p := car.vehicle.global_position
	assert_eq(car.road, index, "toujours sur la voie rapide")
	assert_true(car.s > s + 10.0, "elle avance (%.0f m)" % (car.s - s))
	var deck := map.deck_above(p.x, p.z)
	assert_false(is_nan(deck), "au-dessus du sol")
	assert_true(absf(p.y - deck) < 1.0, "sur le tablier (%.1f m d'écart)" % (p.y - deck))
