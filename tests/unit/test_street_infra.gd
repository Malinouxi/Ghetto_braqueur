extends TestSuite
## Tests des équipements de la rue (StreetInfra) : feux tricolores et passages
## piétons aux grands carrefours, voitures qui s'arrêtent au rouge, lignes
## électriques, panneaux publicitaires, parkings, grillages et murets.

const IslandTests := preload("res://tests/unit/test_island.gd")
const G := preload("res://scripts/world/island/island_generator.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


## Branches carrossables d'un carrefour : [tronçon, au début du tronçon ?].
static func _arms(map: IslandMap, j: IslandMap.Junction) -> Array:
	var arms: Array = []
	for road in map.roads:
		for at_start: bool in [true, false]:
			if (road.from_node if at_start else road.to_node) == j.node and StreetInfra.DRIVE_TYPES.has(road.type) \
					and road.length() - road.trim_start - road.trim_end >= TrafficSignals.POLE_AT + 4.0:
				arms.append([road, at_start])
	return arms


func test_signal_cycle_never_gives_green_to_both_groups() -> void:
	var green := [0.0, 0.0]
	var t := 0.0
	while t < TrafficSignals.CYCLE:
		var a := TrafficSignals.state(t, 3.7, 0)
		var b := TrafficSignals.state(t, 3.7, 1)
		assert_true(a == TrafficSignals.RED or b == TrafficSignals.RED, "un des deux groupes est au rouge (t = %.2f)" % t)
		if a == TrafficSignals.GREEN:
			green[0] += 0.25
		if b == TrafficSignals.GREEN:
			green[1] += 0.25
		t += 0.25
	assert_between(green[0], TrafficSignals.GREEN_TIME - 0.3, TrafficSignals.GREEN_TIME + 0.3, "vert du groupe 0")
	assert_between(green[1], TrafficSignals.GREEN_TIME - 0.3, TrafficSignals.GREEN_TIME + 0.3, "vert du groupe 1")
	# Après le vert vient l'orange, puis le rouge.
	assert_eq(TrafficSignals.state(TrafficSignals.GREEN_TIME + 0.5, 0.0, 0), TrafficSignals.AMBER, "orange après le vert")
	assert_eq(TrafficSignals.state(TrafficSignals.GREEN_TIME + TrafficSignals.AMBER_TIME + 0.2, 0.0, 0), TrafficSignals.RED, "puis rouge")


func test_big_junctions_have_signals_and_crossings() -> void:
	var map := _map()
	var signalled := 0
	var broken := 0
	for j in map.junctions:
		var zone := map.zone_at(j.position.x, j.position.z)
		var arms := _arms(map, j)
		var avenue := false
		var paved := 0
		for arm: Array in arms:
			var type: StringName = (arm[0] as IslandMap.Road).type
			avenue = avenue or type == &"avenue"
			if type != &"piste":
				paved += 1
		var expected := zone != null and zone.furniture >= 0.35 and paved >= 3 and avenue and not j.is_roundabout()
		if expected:
			assert_true(j.has_signals(), "%s (%s) : des feux à ce grand carrefour" % [j.node, zone.id])
		if not j.has_signals():
			continue
		signalled += 1
		if j.signal_broken:
			broken += 1
			assert_eq(zone.id, &"ghetto", "%s : les feux en panne sont au ghetto" % j.node)
		var poles := 0
		var c := Vector2(j.position.x, j.position.z)
		for prop in map.props:
			if prop.kind != &"feu" or Vector2(prop.position.x, prop.position.z).distance_to(c) > j.radius + 14.0:
				continue
			poles += 1
			# Le mât est sur le trottoir, le feu suspendu au-dessus de la chaussée.
			var clear := map.road_clearance_at(prop.position.x, prop.position.z).x
			assert_true(clear >= G.CURB_OFFSET - 0.1, "%s : feu sur le trottoir (%.2f m du bord)" % [j.node, clear])
			var head := prop.position + Basis(Vector3.UP, prop.yaw) * Vector3(0, 0, -PropMeshes.SIGNAL_ARM + 0.2)
			assert_true(map.road_clearance_at(head.x, head.z).x < -0.5, "%s : feu au-dessus de la voie" % j.node)
			assert_eq(prop.traffic_signal.x, j.signal_offset, "%s : cycle du carrefour" % j.node)
		assert_true(poles >= arms.size() - 1, "%s : un feu par branche (%d pour %d)" % [j.node, poles, arms.size()])
		var crossings := 0
		for crossing in map.crossings:
			if Vector2(crossing.position.x, crossing.position.z).distance_to(c) < j.radius + 6.0:
				crossings += 1
				var clear := map.road_clearance_at(crossing.position.x, crossing.position.z).x
				assert_true(clear < -crossing.half_width + 1.0, "%s : passage piéton sur la chaussée" % j.node)
		assert_eq(crossings, arms.size(), "%s : un passage piéton par branche" % j.node)
	print("      %d carrefours à feux (%d en panne), %d passages piétons" % [signalled, broken, map.crossings.size()])
	assert_true(signalled >= 20, "assez de carrefours à feux")
	assert_true(broken >= 2, "les feux du ghetto clignotent")


func test_cars_stop_at_red_light_and_go_on_green() -> void:
	var map := _map()
	var traffic := Traffic.new()
	traffic.map = map
	add_node(traffic)
	# Pas d'apparition ni de disparition : une seule voiture.
	traffic._timer = 1.0e9
	var found := []
	for j in map.junctions:
		if not j.has_signals() or j.signal_broken:
			continue
		for i in map.roads.size():
			var r := map.roads[i]
			if traffic._road_ok[i] == 1 and r.to_node == j.node and traffic.drive_range(i).y - traffic.drive_range(i).x > 70.0:
				found = [j, i]
				break
		if not found.is_empty():
			break
	assert_false(found.is_empty(), "une branche de carrefour à feux assez longue")
	if found.is_empty():
		return
	var j: IslandMap.Junction = found[0]
	var road: int = found[1]
	var away: Vector2 = TrafficSignals.arm_point(map.roads[road], false, TrafficSignals.POLE_AT)[1]
	var group := j.signal_group(away)
	# Le feu vient de passer au rouge pour cette branche (rouge pendant 16,5 s).
	traffic._clock = TrafficSignals.GREEN_TIME + TrafficSignals.AMBER_TIME + 0.5 - j.signal_offset + group * TrafficSignals.HALF
	assert_eq(TrafficSignals.state(traffic._clock, j.signal_offset, group), TrafficSignals.RED, "rouge au départ")
	var car := TrafficCar.new()
	var end := traffic.drive_range(road).y
	traffic.add_car(car, VehicleCatalog.load_all()[0], CharacterLook.random(&"moyen", RandomNumberGenerator.new()), road, end - 50.0, 1)
	await physics_frames(60 * 10)
	var before_line := car.distance_to_end() - car.half_length() - TrafficSignals.STOP_LINE
	print("      au rouge : %.1f m avant la ligne, %.1f m/s" % [before_line, car.speed])
	assert_eq(car.road, road, "toujours sur sa branche")
	assert_false(car.in_junction, "pas dans le carrefour")
	assert_true(car.speed < 0.3, "arrêtée au feu")
	assert_between(before_line, -0.3, 3.0, "arrêtée juste avant la ligne")
	# Le vert revient au bout de 16,5 s : elle repart.
	await physics_frames(60 * 12)
	assert_true(car.road != road or car.in_junction or car.distance_to_end() < 3.0, "repartie au vert")


func test_power_lines_run_along_poor_streets() -> void:
	var map := _map()
	var by_zone := {}
	var poles: Array[IslandMap.Prop] = []
	for prop in map.props:
		if prop.kind == &"poteau":
			poles.append(prop)
			var id := map.zones[prop.zone_index - 1].id
			by_zone[id] = by_zone.get(id, 0) + 1
			var clear := map.road_clearance_at(prop.position.x, prop.position.z).x
			assert_true(clear >= G.CURB_OFFSET - 0.1, "poteau sur le trottoir (%.2f m du bord)" % clear)
	print("      poteaux par quartier : %s, %d câbles" % [by_zone, map.cables.size()])
	assert_true(by_zone.get(&"ghetto", 0) >= 40, "des poteaux au ghetto")
	assert_eq(by_zone.get(&"riche", 0), 0, "réseau enterré aux Hauts")
	assert_eq(by_zone.get(&"centre", 0), 0, "réseau enterré au centre-ville")
	assert_true(map.cables.size() > poles.size() * 2, "des câbles entre les poteaux")
	var low := INF
	for cable in map.cables:
		# Un bout est accroché à un poteau.
		var hooked := false
		for pole in poles:
			if Vector2(pole.position.x, pole.position.z).distance_to(Vector2(cable.a.x, cable.a.z)) < 1.0:
				hooked = true
				break
		assert_true(hooked, "câble accroché à un poteau")
		for k in range(1, 10):
			var q := StreetInfra.cable_point(cable.a, cable.b, cable.sag, k / 10.0)
			var gap := q.y - map.height_at(q.x, q.z)
			if Vector2(cable.a.x, cable.a.z).distance_to(Vector2(cable.b.x, cable.b.z)) > 20.0:
				low = minf(low, gap)
			for b in map.buildings:
				var local := Transform3D(Basis(Vector3.UP, b.yaw), b.position).affine_inverse() * q
				if absf(local.x) < b.size.x * 0.5 and absf(local.z) < b.size.z * 0.5 and local.y < b.size.y:
					assert_true(false, "câble dans un immeuble en (%.0f, %.0f)" % [q.x, q.z])
					return
	print("      câble le plus bas : %.1f m au-dessus du sol" % low)
	assert_true(low > 4.5, "les camions passent sous les câbles")


func test_billboards_and_lots_stay_off_the_road() -> void:
	var map := _map()
	assert_true(map.billboards.size() >= 12, "des panneaux publicitaires (%d)" % map.billboards.size())
	assert_true(map.lots.size() >= 5, "des parkings (%d)" % map.lots.size())
	for bb in map.billboards:
		var xf := Transform3D(Basis(Vector3.UP, bb.yaw), bb.position)
		for corner: Vector3 in [Vector3(-3.7, 0, -1), Vector3(3.7, 0, -1), Vector3(-3.7, 0, 1), Vector3(3.7, 0, 1)]:
			var p := xf * corner
			assert_true(map.road_clearance_at(p.x, p.z).x >= G.SIDEWALK, "panneau derrière le trottoir")
		var front := xf * Vector3(0, 0, -6)
		var back := xf * Vector3(0, 0, 6)
		assert_true(map.road_clearance_at(front.x, front.z).x < map.road_clearance_at(back.x, back.z).x, "l'affiche regarde la rue")
		_assert_clear_of_buildings(map, Vector2(bb.position.x, bb.position.z), 4.0, "panneau")
	for lot in map.lots:
		var xf := lot.transform()
		var hx := lot.size.x * 0.5
		var hz := lot.size.y * 0.5
		for corner: Vector3 in [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(-hx, 0, hz), Vector3(hx, 0, hz)]:
			var p := xf * corner
			assert_true(map.road_clearance_at(p.x, p.z).x >= G.SIDEWALK - 0.4, "%s : hors de la chaussée et du trottoir" % lot.name)
		var entrance := xf * Vector3(0, 0, -hz)
		assert_true(map.road_clearance_at(entrance.x, entrance.z).x < G.SIDEWALK + 2.0, "%s : entrée sur la rue" % lot.name)
		_assert_clear_of_buildings(map, Vector2(lot.position.x, lot.position.z), hz, lot.name)
		for shop in map.shops:
			assert_true(Vector2(shop.position.x - lot.position.x, shop.position.z - lot.position.z).length() > hz + 4.0, "%s : pas sur une boutique" % lot.name)
		var spots := 0
		for spot in map.parking:
			var local := xf.affine_inverse() * spot.position
			if absf(local.x) < hx and absf(local.z) < hz:
				spots += 1
				assert_true(absf(spot.position.y - map.height_at(spot.position.x, spot.position.z) - StreetInfra.LOT_LIFT) < 0.05, "voiture posée sur l'asphalte")
		assert_true(spots >= 2, "%s : des voitures garées (%d)" % [lot.name, spots])


func test_fences_and_garden_walls() -> void:
	var map := _map()
	var kinds := {}
	for fence in map.fences:
		var zone := map.zone_at((fence.a.x + fence.b.x) * 0.5, (fence.a.z + fence.b.z) * 0.5)
		var key := "%s/%s" % [fence.kind, zone.id if zone else &"mer"]
		kinds[key] = kinds.get(key, 0) + 1
		for k in 5:
			var q := fence.a.lerp(fence.b, k / 4.0)
			assert_true(map.road_clearance_at(q.x, q.z).x >= G.SIDEWALK + 0.2, "%s : pas sur le trottoir" % fence.kind)
			for b in map.buildings:
				var local := Transform3D(Basis(Vector3.UP, b.yaw), b.position).affine_inverse() * Vector3(q.x, b.position.y + 1.0, q.z)
				if absf(local.x) < b.size.x * 0.5 - 0.2 and absf(local.z) < b.size.z * 0.5 - 0.2:
					assert_true(false, "%s dans un immeuble en (%.0f, %.0f)" % [fence.kind, q.x, q.z])
					return
	print("      clôtures : %s" % kinds)
	assert_true(kinds.get("barbele/ghetto", 0) >= 10, "terrains vagues grillagés au ghetto")
	assert_true(kinds.get("muret/moyen", 0) >= 40, "murets des jardins aux Palmiers")
	assert_true(kinds.get("muret/riche", 0) >= 20, "murs des villas aux Hauts")


func _assert_clear_of_buildings(map: IslandMap, at: Vector2, radius: float, what: String) -> void:
	for b in map.buildings:
		var local := Transform3D(Basis(Vector3.UP, b.yaw), b.position).affine_inverse() * Vector3(at.x, b.position.y, at.y)
		if absf(local.x) < b.size.x * 0.5 + radius * 0.5 and absf(local.z) < b.size.z * 0.5 + radius * 0.5:
			assert_true(false, "%s dans un immeuble en (%.0f, %.0f)" % [what, at.x, at.y])
			return
