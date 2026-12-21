extends TestSuite
## Jalon « Monde » (5) : chantiers sur les avenues, changements de voie (pour
## contourner un chantier, pour doubler un lent), voitures qui se rangent
## devant une sirène, et rien sous le viaduc qui arrête ceux du dessus.

const IslandTests := preload("res://tests/unit/test_island.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


func _traffic(map: IslandMap) -> Traffic:
	var traffic := Traffic.new()
	traffic.map = map
	add_node(traffic)
	traffic._timer = 1.0e9
	return traffic


## Une « héroïne » factice (le trafic ne regarde que sa position) loin au-dessus.
func _watcher(at: Vector3) -> Node3D:
	var node := Node3D.new()
	add_node(node)
	node.global_position = at + Vector3(0, 40, 0)
	node.add_to_group(&"player")
	return node


static func _car_data() -> VehicleData:
	for d in VehicleCatalog.load_all():
		if VehicleCatalog.is_car(d):
			return d
	return null


func _add(traffic: Traffic, road: int, s: float, dir: int, lane: int, cruise := -1.0) -> TrafficCar:
	var car := TrafficCar.new()
	traffic.add_car(car, _car_data(), CharacterLook.random(&"moyen", RandomNumberGenerator.new()), road, s, dir)
	car.lane = lane
	if cruise >= 0.0:
		car.cruise = cruise
		car.speed = cruise
	car.step_rail(0.0)
	return car


func test_roadworks_close_a_lane_on_avenues() -> void:
	var map := _map()
	assert_true(map.roadworks.size() >= 2, "des chantiers (%d)" % map.roadworks.size())
	for site: Roadworks.Site in map.roadworks:
		var road := map.roads[site.road]
		assert_true(road.type in Roadworks.ROAD_TYPES, "sur une avenue")
		assert_true(site.from > road.trim_start + Roadworks.END_MARGIN - 0.1, "loin du carrefour du début")
		assert_true(site.to < road.length() - road.trim_end - Roadworks.END_MARGIN + 0.1, "loin du carrefour de la fin")
		var mid := Roadworks.lane_point(road, site, (site.from + site.to) * 0.5)
		var counts := {}
		for prop in map.props:
			if prop.kind in Roadworks.KINDS and prop.position.distance_to(mid) < 40.0:
				counts[prop.kind] = counts.get(prop.kind, 0) + 1
				assert_true(map.road_clearance_at(prop.position.x, prop.position.z).x < 0.0, "%s sur la chaussée" % prop.kind)
		assert_true(counts.get(&"cone", 0) >= 8, "des cônes (%s)" % counts)
		assert_eq(counts.get(&"barriere", 0), 2, "deux barrières")
		assert_eq(counts.get(&"panneau_travaux", 0), 1, "un panneau")
		for q in Roadworks.curb_points(road, site):
			for spot in map.parking:
				assert_true(spot.position.distance_to(q) > Roadworks.PARKED_CLEARANCE - 0.01, "pas de voiture garée le long du chantier")


## Une voiture sur la voie fermée se rabat avant les cônes et passe à côté.
func test_cars_merge_before_roadworks() -> void:
	var map := _map()
	var traffic := _traffic(map)
	var site: Roadworks.Site = map.roadworks[0]
	var start := site.from - 70.0 if site.dir > 0 else site.to + 70.0
	_watcher(traffic.lane_pose(site.road, site.dir, site.lane, start)[0])
	var car := _add(traffic, site.road, start, site.dir, site.lane, 11.0)
	var passed := false
	var inside_closed := false
	var merged_at := INF
	for f in 60 * 12:
		await tree.physics_frame
		if car.road != site.road:
			break
		if car.lane != site.lane and merged_at == INF:
			merged_at = site.ahead_of(car.s)
		if site.covers(car.s) and car.lane == site.lane:
			inside_closed = true
		if site.ahead_of(car.s) < -(site.to - site.from) - 5.0:
			passed = true
			break
	assert_true(merged_at > 0.0 and merged_at < Traffic.WORKS_MERGE + 1.0, "elle se rabat avant le chantier (%.0f m)" % merged_at)
	assert_false(inside_closed, "jamais sur la voie fermée")
	assert_true(passed, "et passe")


## Une voiture lente devant : celle qui suit change de voie et la double.
func test_slow_cars_get_overtaken() -> void:
	var map := _map()
	var traffic := _traffic(map)
	var road := -1
	for i in map.roads.size():
		var r := map.roads[i]
		if r.type == &"avenue" and traffic._road_ok[i] == 1 and traffic.drive_range(i).y - traffic.drive_range(i).x > 260.0:
			var closed := false
			for site: Roadworks.Site in map.roadworks:
				closed = closed or site.road == i
			if not closed:
				road = i
				break
	assert_true(road >= 0, "une longue avenue sans chantier")
	var s0 := traffic.drive_range(road).x + 30.0
	_watcher(traffic.lane_pose(road, 1, 0, s0)[0])
	var slow := _add(traffic, road, s0 + 20.0, 1, 0, 3.0)
	var fast := _add(traffic, road, s0, 1, 0, 13.0)
	for f in 60 * 8:
		await tree.physics_frame
		if fast.road != road or fast.s > slow.s + 8.0:
			break
	assert_eq(fast.lane, 1, "elle a changé de voie")
	assert_true(fast.road != road or fast.s > slow.s, "et doublé (%.0f m contre %.0f m)" % [fast.s, slow.s])


## Une sirène arrive derrière : la voiture ralentit et se range à droite.
func test_cars_pull_over_for_a_siren() -> void:
	var map := _map()
	var traffic := _traffic(map)
	var road := -1
	for i in map.roads.size():
		if map.roads[i].type == &"rue" and traffic._road_ok[i] == 1 and traffic.drive_range(i).y - traffic.drive_range(i).x > 160.0:
			road = i
			break
	var s0 := traffic.drive_range(road).x + 50.0
	var pose: Array = traffic.lane_pose(road, 1, 0, s0)
	_watcher(pose[0])
	var car := _add(traffic, road, s0, 1, 0, 9.0)
	var ambulance := Vehicle.create(_car_data())
	add_node(ambulance)
	var back: Vector3 = (pose[0] as Vector3) - (pose[1] as Vector3) * 20.0 + Vector3.UP * 0.6
	ambulance.global_transform = Transform3D(Basis.looking_at(pose[1], Vector3.UP), back)
	ambulance.siren_on = true
	# Elle la suit à 15 m.
	for f in 60 * 3:
		await tree.physics_frame
		var at: Array = traffic.lane_pose(car.road, car.dir, car.lane, car.s - 15.0 * car.dir)
		ambulance.global_transform = Transform3D(Basis.looking_at(at[1], Vector3.UP), (at[0] as Vector3) + Vector3.UP * 0.6)
	assert_true(car.yield_time > 0.0, "elle a entendu la sirène")
	assert_true(car.speed < TrafficCar.YIELD_SPEED + 0.5, "elle ralentit (%.1f m/s)" % car.speed)
	var d: Vector3 = traffic.lane_pose(car.road, car.dir, car.lane, car.s)[1]
	var right := Vector3(-d.z, 0.0, d.x)
	assert_true(car.offset.dot(right) > 0.8, "elle se range à droite (%.2f m)" % car.offset.dot(right))
	ambulance.siren_on = false
	for f in 60 * 4:
		await tree.physics_frame
	assert_eq(car.yield_time, 0.0, "puis repart")
	assert_true(car.speed > TrafficCar.YIELD_SPEED + 1.0, "à son allure (%.1f m/s)" % car.speed)


## Quelqu'un sous le viaduc n'arrête pas les voitures qui roulent dessus.
func test_people_under_the_deck_do_not_stop_the_highway() -> void:
	var map := _map()
	var traffic := _traffic(map)
	var road := -1
	for i in map.roads.size():
		if map.roads[i].elevated:
			road = i
	var r := map.roads[road]
	var s_top := 0.0
	for i in r.points.size():
		if r.lift[i] > r.lift[maxi(i - 1, 0)] and r.lift[i] > 6.0:
			s_top = r.distances[i]
			break
	var car := _add(traffic, road, s_top - 25.0, 1, 0, 12.0)
	# L'héroïne à pied, sous le tablier, droit devant.
	var under: Vector3 = traffic.lane_pose(road, 1, 0, s_top)[0]
	var watcher := Node3D.new()
	add_node(watcher)
	watcher.global_position = Vector3(under.x, map.height_at(under.x, under.z) + 1.0, under.z)
	watcher.add_to_group(&"player")
	var before := car.s
	for f in 60 * 2:
		await tree.physics_frame
	assert_eq(car.obstacle_gap, INF, "personne devant elle là-haut")
	assert_true(car.s - before > 15.0, "elle roule (%.0f m)" % (car.s - before))
