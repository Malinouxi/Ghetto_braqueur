extends TestSuite
## Jalon « Vie » (3/6) : le camion poubelle, sa tournée et ses éboueurs ;
## les véhicules des services (pompiers, ambulance) qui viennent avec.

const IslandTests := preload("res://tests/unit/test_island.gd")
const DT := 1.0 / 30.0


## Les trois véhicules des services : chargés, à part du reste.
func test_service_vehicles_stay_apart() -> void:
	for path in VehicleCatalog.SERVICE_PATHS:
		var data := load(path) as VehicleData
		assert_true(data != null, path)
		assert_true(data.is_service(), path)
		assert_true(data.livery, "%s garde ses couleurs" % path)
		assert_false(VehicleCatalog.PATHS.has(path), "%s ni garé, ni à l'export" % path)
		assert_true(VehicleCatalog.debug_paths().has(path))
		assert_false(VehicleCatalog.is_car(data))
	assert_false(VehicleCatalog.service("basurero").is_emergency())
	assert_true(VehicleCatalog.service("bomba_furiosa").is_emergency())
	assert_true(VehicleCatalog.service("ambulancia_milagro").is_emergency())
	assert_false(VehicleCatalog.service("ambulancia_milagro").is_police())


## Benne qui bouge à part, gyrophares des urgences, lettrage.
func test_service_models() -> void:
	var garbage := VehicleModel.build(VehicleCatalog.service("basurero"))
	assert_true(garbage.get_node_or_null(^"Benne") != null, "trémie à part")
	assert_true(garbage.get_node_or_null(^"Lettrage") != null)
	assert_true(garbage.get_node_or_null(^"Gyrophare") == null)
	for file in ["bomba_furiosa", "ambulancia_milagro"]:
		var m := VehicleModel.build(VehicleCatalog.service(file))
		assert_true(m.get_node_or_null(^"Gyrophare") != null, "%s : gyrophare" % file)
		m.free()
	garbage.free()
	# Marchepieds derrière la caisse, gueule de la benne au-dessus.
	var data := VehicleCatalog.service("basurero")
	var step := VehicleModel.garbage_step(data, 1.0)
	assert_true(step.z > data.body_size.z * 0.5)
	assert_true(VehicleModel.garbage_mouth(data).y > step.y)


func test_on_duty_by_day() -> void:
	assert_true(GarbageRound.on_duty(9.0))
	assert_false(GarbageRound.on_duty(2.0))
	assert_false(GarbageRound.on_duty(21.0))
	assert_true(SoundKit.SHORT.has(&"compacteur"))
	assert_almost(SoundKit.get_sound(&"compacteur").get_length(), SoundKit.COMPACTOR_TIME, 0.05)


## Un camion au centre-ville, assez loin du bout de sa rue pour s'arrêter.
func _truck(traffic: Traffic) -> GarbageCar:
	var tour := GarbageRound.new()
	tour.traffic = traffic
	add_node(tour)
	tour.process_mode = Node.PROCESS_MODE_DISABLED
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	traffic._rng.seed = 20261212
	traffic._player_pos = traffic.map.landmark("Centre-ville")["position"]
	for attempt in 30:
		if tour.spawn(0.0, 200.0, null) and tour.truck.distance_to_end() > 45.0:
			return tour.truck
		if tour.truck:
			traffic._remove(tour.truck)
			tour.truck = null
	return tour.truck


func _traffic() -> Traffic:
	var traffic := Traffic.new()
	traffic.map = IslandTests._map()
	add_node(traffic)
	return traffic


## Il s'arrête, les éboueurs vont chercher les sacs, les jettent, remontent ;
## la benne compacte et le camion repart.
func test_truck_stops_and_collects() -> void:
	var traffic := _traffic()
	var truck := _truck(traffic)
	assert_true(truck != null, "un camion est parti")
	if truck == null:
		return
	assert_eq(truck.crew.size(), 2)
	truck.to_stop = 14.0
	var collected := false
	var bags_seen := 0
	var walked := false
	for frame in int(90.0 / DT):
		truck.step_rail(DT)
		bags_seen = maxi(bags_seen, truck.bags.size())
		if truck.collecting:
			collected = true
			for w: Dictionary in truck.crew:
				if (w["visual"] as Node).get_parent() == truck:
					walked = true
		if truck.stops_done >= 1:
			break
	assert_true(collected, "il s'est arrêté pour la collecte")
	assert_true(bags_seen > 0, "des sacs l'attendaient")
	assert_true(walked, "les éboueurs sont descendus")
	assert_eq(truck.stops_done, 1, "collecte finie")
	assert_true(truck.bags.is_empty(), "plus de sacs sur le trottoir")
	for w: Dictionary in truck.crew:
		assert_eq((w["visual"] as Node).get_parent(), truck.vehicle.seat_parent(), "remonté sur le marchepied")
		assert_eq(w["bag"], null)
	assert_false(truck.collecting)
	# Il repart.
	for frame in 60:
		truck.step_rail(DT)
	assert_true(truck.speed > 0.5, "il repart")


## Volé : le chauffeur et les deux éboueurs s'enfuient.
func test_stolen_truck_frees_the_crew() -> void:
	var traffic := _traffic()
	var peds := Pedestrians.new()
	peds.map = traffic.map
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	traffic.pedestrians = peds
	var truck := _truck(traffic)
	if truck == null:
		assert_true(false, "pas de camion")
		return
	truck.speed = 0.0
	truck.vehicle.speed = 0.0
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(player)
	player.global_position = truck.vehicle.global_transform * Vector3(-2.2, 0.5, 0.0)
	player.enter_vehicle(truck.vehicle)
	assert_eq(truck.vehicle.driver, player)
	assert_true(truck.crew.is_empty(), "plus d'éboueurs sur le camion")
	assert_eq(peds.active_count(), 3, "chauffeur et éboueurs à pied")
	player.exit_vehicle()
