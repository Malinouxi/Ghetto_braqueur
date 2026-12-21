extends TestSuite
## Les Affaires (5/6) : l'élection du Maire Probité. Le donneur à la mairie
## après la bijouterie, les quatre missions à la suite, l'étape « poser »
## (affiches sur les panneaux, bombe sous la camionnette, vigiles, mèche) et
## les effets de l'élection (amendes, zone de recherche).

const HeistTests := preload("res://tests/unit/test_heist.gd")
const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	SaveGame.erase()
	GameState.new_game()
	super()


## Un monde réduit (comme test_heist) ; l'héroïne figée (pas de sol ici).
func _missions() -> Missions:
	GameState.new_game()
	_world = IslandWorld.new()
	_world.map = IslandTests._map()
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	_world.player.process_mode = Node.PROCESS_MODE_DISABLED
	_world.gps = Gps.new()
	_world.gps.map = _world.map
	_world.gps.tracked = _world.actor_position
	add_node(_world.gps)
	_world.parked_cars = ParkedCars.new()
	_world.parked_cars.map = _world.map
	_world.parked_cars.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(_world.parked_cars)
	_world.is_ready = true
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	return missions


func _place(at: Vector3) -> void:
	_world.player.global_position = at
	_world.player.velocity = Vector3.ZERO


func _load(id: String) -> MissionData:
	return load("res://data/missions/%s.tres" % id) as MissionData


func test_four_missions_in_a_row() -> void:
	var ids: Array[StringName] = []
	for data in MissionCatalog.load_all():
		if data.giver == &"probite":
			ids.append(data.id)
			assert_eq(data.act, 3, "%s : acte 3" % data.id)
			assert_true(data.reward > 0, "%s : payée" % data.id)
	assert_eq(ids, [&"probite_1", &"probite_2", &"probite_3", &"probite_4"] as Array[StringName], "quatre missions")
	assert_eq(_load("probite_1").requires, [&"chucho_5"] as Array[StringName], "après la bijouterie")
	for i in range(2, 5):
		assert_eq(_load("probite_%d" % i).requires, [StringName("probite_%d" % (i - 1))] as Array[StringName], "à la suite")


func test_mayor_waits_at_the_town_hall() -> void:
	var missions := _missions()
	assert_true(MissionCatalog.GIVERS.has(&"probite"), "donneur")
	assert_eq(MissionCatalog.GIVERS[&"probite"]["place"], "Mairie")
	missions._update_givers()
	assert_true(missions.available_for(&"probite") == null, "pas avant la bijouterie")
	GameState.flags["mission_chucho_5"] = true
	missions._update_givers()
	var offered := missions.available_for(&"probite")
	assert_true(offered != null and offered.id == &"probite_1", "les affiches d'abord")


func test_places_exist() -> void:
	var map := IslandTests._map()
	for place in ["Mairie", "Les Hauts", "École", "Poste", "Église San Judas"]:
		assert_false(map.landmark(place).is_empty(), "lieu « %s »" % place)


func test_posters_on_billboards_near_the_town_hall() -> void:
	var map := IslandTests._map()
	var hall: Vector3 = map.landmark("Mairie")["position"]
	var plant := _load("probite_1").steps[0] as StepPlant
	var spots := StepPlant.billboards_near(map, hall, plant.count)
	assert_eq(spots.size(), 6, "six panneaux")
	var far := 0.0
	for p: Vector3 in spots:
		far = maxf(far, p.distance_to(hall))
	assert_true(far < 750.0, "à portée en cinq minutes (le plus loin à %.0f m)" % far)


func test_posters_mission() -> void:
	var missions := _missions()
	var data := _load("probite_1")
	missions.start(data)
	var run := missions.run
	var plant := data.steps[0] as StepPlant
	var points: Array = run.vars["plant_points"]
	assert_eq(points.size(), 6)
	var money := GameState.money
	for i in points.size():
		var at: Vector3 = points[i]
		_place(at + Vector3(1.0, 0.0, 0.0))
		assert_eq(plant.tick(run, 0.5), MissionStep.Result.RUNNING, "il faut tenir")
		assert_true(plant.objective(run).contains("tiens bon"), "elle colle")
		var r := plant.tick(run, plant.hold_time)
		assert_eq(r, MissionStep.Result.DONE if i == points.size() - 1 else MissionStep.Result.RUNNING, "affiche %d" % (i + 1))
	assert_eq(plant.remaining(run).size(), 0, "toutes collées")
	assert_true(money == GameState.money, "pas encore payée")
	missions.abandon()


func test_posters_need_her_on_foot_and_in_time() -> void:
	var missions := _missions()
	var data := _load("probite_1")
	missions.start(data)
	var run := missions.run
	var plant := data.steps[0] as StepPlant
	var at: Vector3 = run.vars["plant_points"][0]
	_place(at + Vector3(10.0, 0.0, 0.0))
	plant.tick(run, plant.hold_time + 0.1)
	assert_eq(plant.remaining(run).size(), 6, "trop loin : rien")
	run.elapsed += plant.time_limit + 1.0
	assert_eq(plant.tick(run, 0.1), MissionStep.Result.FAILED, "trop tard")
	missions.abandon()


func test_poodle_and_ballots_shape() -> void:
	var poodle := _load("probite_2")
	var steal := poodle.steps[0] as StepSteal
	assert_true(steal != null and steal.place == "Les Hauts", "voler la voiture dans Les Hauts")
	var deliver := poodle.steps[1] as StepGoTo
	assert_true(deliver.vehicle == steal.tag and deliver.place == "Mairie", "la ramener à la mairie")
	assert_almost(deliver.min_health, 0.8, 0.001, "sans une égratignure")
	var ballots := _load("probite_3")
	assert_eq((ballots.steps[0] as StepGoTo).arrival_stars, 2, "deux étoiles avec les cartons")
	var places: Array[String] = []
	for st in ballots.steps:
		if st is StepGoTo:
			places.append((st as StepGoTo).place)
	for place in ["École", "Poste", "Église San Judas"]:
		assert_true(places.has(place), "un carton à %s" % place)
	assert_true(ballots.steps.back() is StepLoseWanted, "puis semer la police")


## La camionnette : la bombe, la mèche, l'explosion (elle loin).
func test_debate_bomb() -> void:
	var missions := _missions()
	var data := _load("probite_4")
	var hall: Vector3 = _world.map.landmark("Mairie")["position"]
	_place(hall)
	missions.start(data)
	var run := missions.run
	run.step = 1
	var plant := data.steps[1] as StepPlant
	plant.begin(run)
	var van := run.vehicle(plant.tag)
	assert_true(van != null, "la camionnette de Limpio")
	var guards := run.crew(StepPlant.GUARD_CREW)
	assert_true(guards != null and guards.alive_count() == plant.guards, "sa sécurité autour")
	assert_eq(guards.style, &"securite", "en chemise sable")
	_place(van.global_position + Vector3(1.5, 0.0, 0.0))
	assert_eq(plant.tick(run, plant.hold_time + 0.1), MissionStep.Result.RUNNING, "posée : la mèche brûle")
	assert_true(plant.objective(run).begins_with("Éloigne-toi"), "consigne : s'éloigner")
	_place(van.global_position + Vector3(40.0, 0.0, 0.0))
	assert_eq(plant.tick(run, plant.fuse + 0.1), MissionStep.Result.DONE, "boum")
	assert_true(van.exploded, "la camionnette a sauté")
	missions.abandon()


func test_debate_seen_or_too_close() -> void:
	var missions := _missions()
	var data := _load("probite_4")
	_place(_world.map.landmark("Mairie")["position"])
	missions.start(data)
	var run := missions.run
	run.step = 1
	var plant := data.steps[1] as StepPlant
	plant.begin(run)
	run.crew(StepPlant.GUARD_CREW).provoke()
	assert_eq(plant.tick(run, 0.1), MissionStep.Result.FAILED, "vue par la sécurité")
	assert_eq(run.fail_reason, plant.seen_text)
	missions.abandon()
	missions.start(data)
	run = missions.run
	run.step = 1
	plant.begin(run)
	var van := run.vehicle(plant.tag)
	_place(van.global_position + Vector3(1.5, 0.0, 0.0))
	plant.tick(run, plant.hold_time + 0.1)
	assert_eq(plant.tick(run, plant.fuse + 0.1), MissionStep.Result.FAILED, "restée à côté : trop près")
	missions.abandon()


func test_mayor_elected_effects() -> void:
	GameState.new_game()
	GameState.money = 10000
	var normal := GameState.arrest()
	GameState.money = 10000
	GameState.flags[MissionCatalog.MAYOR_FLAG] = true
	var elected := GameState.arrest()
	assert_eq(elected, ceili(normal * MissionCatalog.MAYOR_FINE), "amendes de moitié")
	GameState.money = 10000
	var hospital := GameState.revive()
	GameState.flags.erase(MissionCatalog.MAYOR_FLAG)
	GameState.money = 10000
	assert_eq(hospital, ceili(GameState.revive() * MissionCatalog.MAYOR_FINE), "l'hôpital aussi")
	GameState.flags[MissionCatalog.MAYOR_FLAG] = true
	GameState.wanted.add_star(Vector3.ZERO)
	assert_almost(GameState.wanted.zone_radius, Wanted.ZONE_RADIUS[1] * MissionCatalog.MAYOR_ZONE, 0.01, "zone de recherche plus petite")
	GameState.flags.erase(MissionCatalog.MAYOR_FLAG)
	GameState.wanted.clear(&"test")
	GameState.wanted.add_star(Vector3.ZERO)
	assert_almost(GameState.wanted.zone_radius, float(Wanted.ZONE_RADIUS[1]), 0.01, "avant l'élection : normale")
