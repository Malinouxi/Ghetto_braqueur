extends TestSuite
## Migration pendulaire : la circulation et le stationnement suivent l'heure.

const IslandTests := preload("res://tests/unit/test_island.gd")


func cleanup() -> void:
	DayNight.clock = 12.0
	super.cleanup()


func test_rush_hours_and_flow() -> void:
	assert_eq(Commute.rush(3.0), 0.0, "pas de pointe la nuit")
	assert_eq(Commute.rush(12.0), 0.0, "ni à midi")
	assert_eq(Commute.rush(8.0), 1.0, "pointe du matin")
	assert_eq(Commute.rush(18.0), 1.0, "pointe du soir")
	assert_true(Commute.rush(7.2) > 0.0 and Commute.rush(7.2) < 1.0, "la pointe monte doucement")
	assert_eq(Commute.flow(8.0), 1, "le matin, on va au travail")
	assert_eq(Commute.flow(18.0), -1, "le soir, on rentre")
	assert_eq(Commute.flow(13.0), 0, "à midi, chacun va où il veut")
	assert_true(Commute.goal_zones(8.0).has(&"centre") and Commute.goal_zones(8.0).has(&"port"), "le matin : centre-ville et port")
	assert_true(Commute.goal_zones(18.0).has(&"ghetto") and Commute.goal_zones(18.0).has(&"moyen"), "le soir : ghetto et Palmiers")
	assert_true(Commute.goal_zones(14.0).is_empty(), "hors des pointes : nulle part en particulier")


func test_density_follows_the_hour() -> void:
	assert_eq(Commute.density(&"ghetto", 12.0), 1.0, "à midi, la circulation habituelle")
	assert_true(Commute.density(&"ghetto", 8.0) > 1.3, "plus de monde à la pointe")
	assert_true(Commute.density(&"ghetto", 3.0) < 0.25, "la nuit, les rues se vident")
	assert_true(Commute.density(&"plage", 23.5) > 0.6, "sauf sur le front de mer")
	assert_true(Commute.density(&"centre", 23.5) > Commute.density(&"moyen", 23.5) * 1.5, "et autour des boîtes")
	assert_eq(Commute.max_cars(Traffic.MAX_CARS, 12.0), Traffic.MAX_CARS, "plafond habituel")
	assert_eq(Commute.max_cars(Traffic.MAX_CARS, 8.0), Commute.RUSH_CARS, "plafond relevé à la pointe")
	assert_true(Commute.pace(18.0) < 0.9, "on se traîne à la pointe")
	assert_eq(Commute.pace(14.0), 1.0, "et pas après")


func test_parked_cars_change_district() -> void:
	assert_true(Commute.occupancy(&"ghetto", 2.0) > 0.9, "la nuit, on dort au ghetto")
	assert_true(Commute.occupancy(&"ghetto", 12.0) < 0.6, "le jour, le ghetto se vide")
	assert_true(Commute.occupancy(&"centre", 12.0) > 0.9, "le jour, le centre-ville est plein")
	assert_true(Commute.occupancy(&"port", 2.0) < 0.5, "la nuit, le port se vide")
	# Une place a son seuil fixe ; la part des places prises suit le quartier.
	var day := 0
	var night := 0
	for idx in 2000:
		assert_eq(Commute.parked(&"ghetto", idx, 12.0), Commute.parked(&"ghetto", idx, 12.0), "toujours pareil")
		if Commute.parked(&"ghetto", idx, 12.0):
			day += 1
			assert_true(Commute.parked(&"ghetto", idx, 2.0), "celles qui restent le jour sont là la nuit")
		if Commute.parked(&"ghetto", idx, 2.0):
			night += 1
	assert_true(absf(day / 2000.0 - Commute.occupancy(&"ghetto", 12.0)) < 0.05, "part du jour (%d)" % day)
	assert_true(absf(night / 2000.0 - Commute.occupancy(&"ghetto", 2.0)) < 0.05, "part de la nuit (%d)" % night)


func test_parked_spots_fill_by_district() -> void:
	var map := IslandTests._map()
	var parked := ParkedCars.new()
	parked.map = map
	parked.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(parked)
	var counts := {}
	for idx in map.parking.size():
		var id: StringName = map.zones[map.parking[idx].zone_index - 1].id
		if id != &"ghetto" and id != &"centre":
			continue
		var c: Array = counts.get(id, [0, 0, 0])
		c[0] += 1
		c[1] += 1 if parked.spot_used(idx, 3.0) else 0
		c[2] += 1 if parked.spot_used(idx, 12.0) else 0
		counts[id] = c
	assert_true(counts.has(&"ghetto") and counts.has(&"centre"), "des places dans les deux quartiers")
	var ghetto: Array = counts[&"ghetto"]
	var centre: Array = counts[&"centre"]
	assert_true(ghetto[1] > ghetto[2], "ghetto plus plein la nuit (%d contre %d)" % [ghetto[1], ghetto[2]])
	assert_true(centre[2] > centre[1], "centre plus plein le jour (%d contre %d)" % [centre[2], centre[1]])


func test_morning_traffic_heads_downtown() -> void:
	var traffic := Traffic.new()
	traffic.map = IslandTests._map()
	add_node(traffic)
	var player := Node3D.new()
	player.add_to_group(&"player")
	add_node(player)
	var home: Vector3 = traffic.map.landmark("Planque (Ghetto)")["position"]
	player.global_position = home
	assert_true(traffic.zone_center(&"centre") != Vector3.INF, "le centre-ville a un centre")
	DayNight.clock = 3.0
	traffic.refresh_now()
	var night := traffic.car_count()
	DayNight.clock = 12.0
	traffic.refresh_now()
	var noon := traffic.car_count()
	DayNight.clock = 8.0
	traffic.refresh_now()
	var rush := traffic.car_count()
	assert_true(night < noon, "moins de voitures la nuit (%d contre %d)" % [night, noon])
	assert_true(rush > noon, "plus de voitures à la pointe (%d contre %d)" % [rush, noon])
	# Le matin, la plupart vont vers le centre-ville ou le port.
	var going := 0
	var toward := 0
	for car in traffic.cars():
		if car.commuting:
			going += 1
			var ahead: Vector3 = traffic.lane_pose(car.road, car.dir, car.lane, car.s)[1]
			if ahead.dot(car.commute_to - car.vehicle.global_position) > 0.0:
				toward += 1
	assert_true(going >= rush / 2, "la plupart vont au travail (%d sur %d)" % [going, rush])
	assert_eq(toward, going, "dans le bon sens")
	assert_true(traffic.cruise_speed(traffic.cars()[0]) < float(Traffic.SPEEDS[traffic.map.roads[traffic.cars()[0].road].type]) * 1.15 * 0.8,
		"on roule moins vite à la pointe")
	# Au carrefour, la route qui mène au travail est préférée.
	var picks := 0
	var good := 0
	for car in traffic.cars():
		if not car.commuting:
			continue
		for attempt in 10:
			traffic.choose_next(car)
			if car.next_road == car.road:
				continue
			var node_pos: Vector3 = traffic.lane_pose(car.road, car.dir, car.lane, traffic.entry_s(car.road, -car.dir))[0]
			var next: Vector3 = traffic.lane_pose(car.next_road, car.next_dir, 0, traffic.entry_s(car.next_road, car.next_dir))[1]
			picks += 1
			if next.dot(car.commute_to - node_pos) > 0.0:
				good += 1
	assert_true(picks > 20 and good > picks * 0.6, "on tourne vers le travail (%d sur %d)" % [good, picks])
