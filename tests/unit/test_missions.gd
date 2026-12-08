extends TestSuite
## Missions (J5) : catalogue, donneurs, déroulé d'une mission (vol, livraison,
## police à semer), échec et reprise au point de reprise, abandon, répliques.

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	SaveGame.erase()
	GameState.new_game()
	super()


static func _map() -> IslandMap:
	return IslandTests._map()


## Un monde réduit : la carte partagée, l'héroïne, le GPS, les voitures
## garées, l'heure ; et les missions.
func _missions() -> Missions:
	GameState.new_game()
	_world = IslandWorld.new()
	_world.map = _map()
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	_world.gps = Gps.new()
	_world.gps.map = _map()
	_world.gps.tracked = _world.actor_position
	add_node(_world.gps)
	_world.parked_cars = ParkedCars.new()
	_world.parked_cars.map = _map()
	_world.parked_cars.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(_world.parked_cars)
	_world.is_ready = true
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	return missions


func _place(at: Vector3) -> void:
	var p := _world.player
	if p.vehicle:
		p.vehicle.global_position = at
	else:
		p.global_position = at
	p.velocity = Vector3.ZERO


func test_catalog_is_consistent() -> void:
	var map := _map()
	var ids := {}
	var all := MissionCatalog.load_all()
	assert_eq(all.size(), MissionCatalog.PATHS.size(), "toutes les missions se chargent")
	for data in all:
		assert_false(ids.has(data.id), "%s : identifiant unique" % data.id)
		ids[data.id] = true
		assert_true(MissionCatalog.GIVERS.has(data.giver), "%s : donneur connu" % data.id)
		assert_false(data.title.is_empty() or data.pitch.is_empty(), "%s : titre et présentation" % data.id)
		assert_true(data.steps.size() > 0, "%s : des étapes" % data.id)
		for s: Variant in data.steps:
			assert_true(s is MissionStep, "%s : étape valide" % data.id)
			for prop: String in ["place"]:
				if s is StepGoTo or s is StepSteal:
					var place: String = s.get(prop)
					if not place.begins_with("giver:") and not place.is_empty():
						assert_false(map.landmark(place).is_empty(), "%s : lieu « %s » sur la carte" % [data.id, place])
			if s is StepSteal:
				assert_true((s as StepSteal).model != null, "%s : voiture à voler" % data.id)
		for line in data.intro + data.outro:
			assert_true(line.contains("|"), "%s : réplique « qui|texte »" % data.id)
	for id: StringName in MissionCatalog.GIVERS:
		var place: String = MissionCatalog.GIVERS[id]["place"]
		assert_false(map.landmark(place).is_empty(), "donneur %s : lieu sur la carte" % id)


func test_giver_offers_a_mission() -> void:
	var missions := _missions()
	var fredo := missions.giver(&"fredo")
	assert_true(fredo != null, "Tío Fredo est à son garage")
	var garage: Vector3 = _map().landmark("Garage de Tío Fredo")["position"]
	assert_true(fredo.global_position.distance_to(garage) < 8.0, "devant le garage")
	assert_eq(missions.available_for(&"fredo").id, &"fredo_1", "il propose sa première commande")
	assert_true(fredo.available, "icône visible")
	assert_eq(missions.giver_near(fredo.talk_spot()), fredo, "on peut lui parler de près")
	assert_eq(missions.giver_near(fredo.talk_spot() + Vector3(10, 0, 0)), null, "pas de loin")
	assert_eq(missions.available_for(&"chucho"), null, "Chucho n'a rien pour l'instant")
	var offered: Array = []
	var on_offer := func(data: Resource, _g: Node3D) -> void: offered.append(data)
	EventBus.mission_offered.connect(on_offer)
	missions.offer(fredo)
	EventBus.mission_offered.disconnect(on_offer)
	assert_eq(offered.size(), 1, "le panneau de proposition s'ouvre")
	GameState.flags["mission_fredo_1"] = true
	missions._update_givers()
	assert_eq(missions.available_for(&"fredo"), null, "mission faite : plus proposée")
	assert_false(fredo.available, "plus d'icône")


func test_first_mission_from_start_to_reward() -> void:
	var missions := _missions()
	var data := missions.available_for(&"fredo")
	_place(missions.giver(&"fredo").talk_spot())
	var passed: Array = []
	var on_pass := func(_d: Resource, reward: int) -> void: passed.append(reward)
	EventBus.mission_passed.connect(on_pass)
	missions.start(data)
	assert_true(missions.is_running(), "mission en cours")
	assert_false(missions.giver(&"fredo").available, "pas d'icône pendant la mission")
	var car := missions.run.vehicle(&"voiture")
	assert_true(car != null, "la Vendetta est garée quelque part")
	car.freeze = true
	var palms: Vector3 = _map().landmark("Quartier des Palmiers")["position"]
	assert_between(car.global_position.distance_to(palms), 15.0, 140.0, "près du Quartier des Palmiers")
	assert_eq(car.data.display_name, "Vendetta Turbo", "la bonne voiture")
	await physics_frames(2)
	assert_true(_world.gps.has_target(), "le GPS mène à la voiture")
	assert_true(missions.marker.visible, "repère au-dessus de la voiture")
	_world.player.enter_vehicle(car)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "volée : on passe à la livraison")
	assert_eq(missions.run.checkpoint.get("tag"), &"voiture", "point de reprise au volant")
	var garage: Vector3 = _map().landmark("Garage de Tío Fredo")["position"]
	assert_true(Vector2(_world.gps.target.x - garage.x, _world.gps.target.y - garage.z).length() < 1.0, "GPS vers le garage")
	GameState.wanted.add_star(car.global_position)
	_place(garage)
	await physics_frames(3)
	assert_true(missions.is_running(), "pas de livraison avec les flics aux trousses")
	assert_true(missions._objective.begins_with("Sème"), "consigne : semer la police")
	GameState.wanted.clear(&"debug")
	await physics_frames(3)
	EventBus.mission_passed.disconnect(on_pass)
	assert_false(missions.is_running(), "mission finie")
	assert_eq(passed, [350], "réussie, récompense annoncée")
	assert_eq(GameState.money, GameState.START_MONEY + 350, "payée")
	assert_true(data.is_done(), "notée comme faite")
	assert_true(SaveGame.exists(), "sauvegarde automatique")
	assert_eq(_world.player.vehicle, null, "elle descend de la voiture livrée")
	assert_true(car.has_meta(&"mission_locked"), "la voiture livrée n'est plus à elle")
	assert_false(_world.player._can_take(car), "on ne peut pas la reprendre")
	assert_true(missions.leftovers.has(car), "elle disparaîtra quand on s'éloigne")


func test_failure_then_retry_from_checkpoint() -> void:
	var missions := _missions()
	missions.start(missions.available_for(&"fredo"))
	var car := missions.run.vehicle(&"voiture")
	car.freeze = true
	var paint := car.paint
	_world.player.enter_vehicle(car)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "au volant")
	var failed: Array[String] = []
	var on_fail := func(reason: String) -> void: failed.append(reason)
	EventBus.mission_failed.connect(on_fail)
	EventBus.player_arrested.emit()
	await physics_frames(2)
	EventBus.mission_failed.disconnect(on_fail)
	assert_eq(failed.size(), 1, "mission ratée")
	assert_true(failed[0].contains("poste"), "la raison est donnée")
	assert_false(missions.is_running(), "plus en cours")
	assert_false(missions.marker.visible, "plus de repère")
	_world.player.exit_vehicle()
	GameState.wanted.add_star(Vector3.ZERO)
	missions.retry()
	await physics_frames(2)
	assert_true(missions.is_running(), "c'est reparti")
	assert_eq(missions.run.step, 1, "à la livraison, pas au début")
	var again := missions.run.vehicle(&"voiture")
	assert_true(again != null and not is_instance_valid(car), "une Vendetta neuve, l'ancienne est partie")
	assert_eq(_world.player.vehicle, again, "elle est au volant")
	assert_eq(GameState.wanted.stars, 0, "sans étoiles")
	assert_eq(again.paint, paint, "même couleur")


func test_abandoned_car_fails_the_mission() -> void:
	var missions := _missions()
	missions.start(missions.available_for(&"fredo"))
	var car := missions.run.vehicle(&"voiture")
	car.freeze = true
	_world.player.enter_vehicle(car)
	await physics_frames(2)
	_world.player.exit_vehicle()
	_place(car.global_position + Vector3(MissionRun.LOST_DISTANCE + 20.0, 0, 0))
	var failed: Array[String] = []
	var on_fail := func(reason: String) -> void: failed.append(reason)
	EventBus.mission_failed.connect(on_fail)
	await physics_frames(3)
	EventBus.mission_failed.disconnect(on_fail)
	assert_eq(failed.size(), 1, "voiture abandonnée : ratée")
	assert_true(failed[0].contains("abandonné"), "la raison est donnée")
	missions.abandon()
	assert_eq(missions.run, null, "abandonnée")
	assert_true(car.is_queued_for_deletion(), "la voiture de mission s'en va")
	assert_true(missions.giver(&"fredo").available, "Fredo la propose à nouveau")


func test_mission_car_takes_a_reserved_spot() -> void:
	var missions := _missions()
	missions.start(missions.available_for(&"fredo"))
	assert_eq(missions.run.reserved.size(), 1, "une place réservée")
	var idx := missions.run.reserved[0]
	assert_true(_world.parked_cars.is_reserved(idx), "ParkedCars n'y gare rien")
	missions.abandon()
	assert_false(_world.parked_cars.is_reserved(idx), "libérée à l'abandon")


func test_dialogue_lines_play_in_order() -> void:
	var missions := _missions()
	var heard: Array[String] = []
	var on_line := func(who: String, _c: Color, text: String) -> void: heard.append("%s:%s" % [who, text])
	EventBus.dialogue_line.connect(on_line)
	missions.say(PackedStringArray(["fredo|Salut.", "marisol|Bonjour."]))
	assert_true(missions.is_talking(), "ça parle")
	missions.skip_line()
	missions.skip_line()
	EventBus.dialogue_line.disconnect(on_line)
	assert_eq(heard, ["Tío Fredo:Salut.", "Marisol:Bonjour.", ":"] as Array[String], "dans l'ordre, puis plus rien")
	assert_false(missions.is_talking(), "fini")
	assert_between(Missions.line_duration("Court."), 2.4, 3.0, "réplique courte : vite lue")
	assert_eq(Missions.line_duration("x".repeat(400)), 7.0, "réplique longue : pas plus de 7 s")


func test_mission_hours() -> void:
	var data := MissionData.new()
	data.hours = Vector2(20.0, 4.0)
	assert_true(data.open_at(23.0) and data.open_at(2.0), "la nuit")
	assert_false(data.open_at(12.0), "pas à midi")
	data.hours = Vector2(8.0, 18.0)
	assert_true(data.open_at(9.0), "en journée")
	data.requires = [&"fredo_1"]
	assert_false(data.is_unlocked(), "il faut la commande de Fredo d'abord")
	GameState.flags["mission_fredo_1"] = true
	assert_true(data.is_unlocked(), "débloquée")
