extends TestSuite
## Missions (J5) : catalogue, donneurs, déroulé d'une mission (vol, livraison,
## police à semer), échec et reprise au point de reprise, abandon, répliques ;
## acte 1 (enchaînement, braquage guidé, livraison chronométrée, peinture).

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
				if s is StepGoTo or s is StepSteal or s is StepCollect:
					var place: String = s.get(prop)
					if place.begins_with("villa:"):
						assert_true(Villas.heist_villa(map) >= 0, "%s : une villa à cambrioler" % data.id)
					elif place.begins_with("yacht:"):
						assert_true(map.marina.has("mafia"), "%s : le yacht" % data.id)
					elif place.begins_with("golf:"):
						assert_false(map.golf.is_empty(), "%s : un golf" % data.id)
					elif not place.begins_with("giver:") and not place.is_empty():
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


## « MISSION RATÉE » met le jeu en pause ; une mission arrêtée autrement
## (par le code : test d'endurance...) ferme le panneau et rend la main.
func test_fail_panel_closes_when_the_mission_ends() -> void:
	var missions := _missions()
	var hud := add_node(MissionHud.new()) as MissionHud
	missions.start(missions.available_for(&"fredo"))
	missions.fail("Test")
	await physics_frames(2)
	var was_open := hud.is_open()
	var was_paused := tree.paused
	missions.abandon()
	var still_open := hud.is_open()
	var still_paused := tree.paused
	tree.paused = false
	assert_true(was_open, "panneau « MISSION RATÉE »")
	assert_true(was_paused, "jeu en pause derrière")
	assert_false(still_open, "panneau fermé à la fin de la mission")
	assert_false(still_paused, "la partie reprend")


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


# --- Acte 1 -------------------------------------------------------------------------

func _data(id: StringName) -> MissionData:
	for data in MissionCatalog.load_all():
		if data.id == id:
			return data
	return null


func test_act1_chain() -> void:
	var missions := _missions()
	var order := [[&"fredo", &"fredo_1"], [&"chucho", &"chucho_1"], [&"chatarra", &"chatarra_1"], [&"fredo", &"fredo_2"],
		[&"chucho", &"chucho_2"], [&"chatarra", &"chatarra_2"], [&"morue", &"morue_1"], [&"chucho", &"chucho_3"]]
	for i in order.size():
		var giver: StringName = order[i][0]
		var id: StringName = order[i][1]
		missions._update_givers()
		var offered := missions.available_for(giver)
		assert_true(offered != null and offered.id == id, "%s propose %s" % [giver, id])
		assert_true(missions.giver(giver).discovered, "%s : sur la carte dès qu'il a une mission" % giver)
		for later in range(i + 1, order.size()):
			var other := missions.available_for(order[later][0])
			assert_true(other == null or other.id != order[later][1], "%s pas encore" % order[later][1])
		GameState.flags["mission_%s" % id] = true
	missions._update_givers()
	assert_false(missions.giver(&"chatarra").available, "plus rien chez Don Chatarra")


func test_chucho_lends_a_gun_and_sends_her_to_rob() -> void:
	var missions := _missions()
	var shops := Shops.new()
	shops.map = _world.map
	shops.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(shops)
	_world.shops = shops
	GameState.flags["mission_fredo_1"] = true
	assert_false(GameState.arsenal.has(&"pistolet"), "pas d'arme au début")
	missions.start(missions.available_for(&"chucho"))
	assert_true(GameState.arsenal.has(&"pistolet"), "Chucho lui prête son pistolet")
	assert_eq(GameState.arsenal.current, &"pistolet", "en main")
	while missions.is_talking():
		missions.skip_line()
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "au braquage")
	var step := missions.run.current() as StepRob
	var site := step.site(missions.run)
	assert_true(site != null and site.data.can_be_robbed(), "une boutique à braquer")
	var hideout: Vector3 = _world.map.landmark("Planque (Ghetto)")["position"]
	assert_true(site.global_position.distance_to(hideout) < 400.0, "dans le quartier (%d m)" % site.global_position.distance_to(hideout))
	assert_true(_world.gps.has_target(), "le GPS y mène")
	var money := GameState.money
	site.holdup.start(120)
	site.holdup.cash = 120
	site._robbed()
	await physics_frames(2)
	assert_eq(GameState.money, money + 120, "elle garde la caisse")
	assert_eq(missions.run.step, 2, "braquée : il faut semer la police")
	await physics_frames(10)
	assert_eq(missions.run.step, 2, "on attend que le caissier appelle")
	GameState.wanted.add_star(Vector3.ZERO)
	missions.run.elapsed += 10.0
	await physics_frames(2)
	assert_eq(missions.run.step, 2, "tant qu'il y a des étoiles")
	GameState.wanted.clear(&"debug")
	await physics_frames(2)
	assert_eq(missions.run.step, 3, "retour chez Chucho")
	_place(missions.giver(&"chucho").talk_spot())
	await physics_frames(3)
	assert_true(_data(&"chucho_1").is_done(), "le loyer est payé")


func test_killing_the_clerk_fails_the_holdup() -> void:
	var missions := _missions()
	var shops := Shops.new()
	shops.map = _world.map
	shops.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(shops)
	_world.shops = shops
	GameState.flags["mission_fredo_1"] = true
	missions.start(missions.available_for(&"chucho"))
	while missions.is_talking():
		missions.skip_line()
	await physics_frames(2)
	var step := missions.run.current() as StepRob
	var site := step.site(missions.run)
	var failed: Array[String] = []
	var on_fail := func(reason: String) -> void: failed.append(reason)
	EventBus.mission_failed.connect(on_fail)
	site.clerk.alive = false
	await physics_frames(3)
	EventBus.mission_failed.disconnect(on_fail)
	assert_eq(failed.size(), 1, "raté")
	assert_true(failed[0].contains("caissier"), "la raison est donnée")
	site.clerk.alive = true
	GameState.arsenal.from_dict({})
	missions.retry()
	await physics_frames(2)
	assert_true(missions.run.step <= 1, "on reprend au début du braquage")
	assert_true(GameState.arsenal.has(&"pistolet"), "Chucho redonne le pistolet")


func test_timed_delivery() -> void:
	var missions := _missions()
	GameState.flags["mission_fredo_1"] = true
	GameState.flags["mission_chucho_1"] = true
	var data := missions.available_for(&"chatarra")
	missions.start(data)
	var van := missions.run.vehicle(&"fourgon")
	assert_true(van != null, "le fourgon est là")
	van.freeze = true
	var casse: Vector3 = _world.map.landmark("Casse du Ferrailleur")["position"]
	assert_true(van.global_position.distance_to(casse) < 80.0, "près de la casse (%d m)" % van.global_position.distance_to(casse))
	_world.player.enter_vehicle(van)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "en route")
	var deliver := missions.run.current() as StepGoTo
	assert_true(missions._objective.contains("2:"), "le chrono s'affiche (%s)" % missions._objective)
	# Le chrono laisse le temps d'y aller sans voler : 15 m/s de moyenne.
	var graph := _world.map.graph
	var route := graph.route(Vector2(van.global_position.x, van.global_position.z), Vector2(deliver.target(missions.run).x, deliver.target(missions.run).z))
	var length := IslandMap.RoadGraph.length_of(route)
	assert_true(length / deliver.time_limit < 15.0, "faisable : %d m en %d s" % [length, deliver.time_limit])
	assert_true(length / deliver.time_limit > 5.0, "mais il faut se dépêcher")
	var failed: Array[String] = []
	var on_fail := func(reason: String) -> void: failed.append(reason)
	EventBus.mission_failed.connect(on_fail)
	missions.run.elapsed += deliver.time_limit
	await physics_frames(2)
	EventBus.mission_failed.disconnect(on_fail)
	assert_eq(failed.size(), 1, "trop tard : raté")
	assert_true(failed[0].contains("tard"), "la raison est donnée")


func test_repaint_at_the_workshop() -> void:
	var missions := _missions()
	for id in ["fredo_1", "chucho_1", "chatarra_1"]:
		GameState.flags["mission_%s" % id] = true
	var services := _world.map.services.filter(func(s: IslandMap.Service) -> bool: return s.kind == LandmarkModel.GARAGE)
	var workshop := Workshop.new()
	workshop.setup(services[0], _world.map)
	add_node(workshop)
	missions.start(missions.available_for(&"fredo"))
	var car := missions.run.vehicle(&"voiture")
	car.freeze = true
	var garage: Vector3 = _world.map.landmark("Garage de Tío Fredo")["position"]
	assert_between(car.global_position.distance_to(garage), 60.0, 300.0, "chez le Grand Kévin, pas devant le garage")
	_world.player.enter_vehicle(car)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "volée")
	assert_eq(GameState.wanted.stars, 2, "le voisin a appelé : deux étoiles")
	assert_true(Vector2(_world.gps.target.x - workshop.bay.x, _world.gps.target.y - workshop.bay.z).length() < 1.0, "GPS vers l'emplacement de l'atelier")
	GameState.wanted.seen = true
	await physics_frames(2)
	assert_true(missions._objective.contains("flics"), "consigne : les décrocher d'abord")
	GameState.wanted.seen = false
	var money := GameState.money
	assert_eq(Workshop.repaint_price(car), 0, "offerte pour la commande")
	assert_false(workshop.repaint(car).is_empty(), "repeinte")
	assert_eq(GameState.money, money, "gratis")
	assert_eq(GameState.wanted.stars, 0, "les flics perdent sa trace")
	await physics_frames(2)
	assert_eq(missions.run.step, 2, "repeinte : on la gare devant Fredo")
	_place(missions.giver(&"fredo").talk_spot())
	await physics_frames(3)
	assert_true(_data(&"fredo_2").is_done(), "commande livrée")
	assert_eq(_world.player.vehicle, null, "elle descend")


# --- Acte 1 : les Requins du Bitume ------------------------------------------------------

func _kill_all(crew: GangCrew) -> void:
	for g in crew.members:
		if g.alive:
			g.take_hit(1000.0, g.global_position + Vector3(0, 0, 3), Vector3(0, 0, -1), null)


func test_gang_stands_on_sidewalks() -> void:
	var missions := _missions()
	var center: Vector3 = _world.map.landmark("QG des Requins")["position"]
	var crew := GangCrew.create(_world)
	add_node(crew)
	crew.spawn(center, 6, true)
	assert_eq(crew.members.size(), 7, "six Requins et leur chef")
	assert_eq(crew.alive_count(), 7, "tous debout")
	assert_true(crew.boss() != null and crew.boss().visual.scale.y < 1.0 or crew.boss().health > Gangster.HEALTH, "le Grand Kévin est là")
	for g in crew.members:
		var clearance := _world.map.road_clearance_at(g.global_position.x, g.global_position.z).x
		assert_between(clearance, 0.3, IslandGenerator.SIDEWALK, "sur le trottoir")
		assert_true(g.global_position.distance_to(center) < 40.0, "près du QG")
		assert_eq(g.state, Gangster.State.IDLE, "tranquilles tant qu'elle n'approche pas")
	assert_true(missions != null, "monde prêt")


func test_gang_fights_back() -> void:
	_missions()
	var center: Vector3 = _world.map.landmark("QG des Requins")["position"]
	var crew := GangCrew.create(_world)
	add_node(crew)
	crew.spawn(center, 3)
	_place(center + Vector3(0, 0, 200))
	await physics_frames(5)
	assert_false(crew.hostile, "de loin : rien")
	var first := crew.members[0]
	first.take_hit(10.0, first.global_position + Vector3(0, 0, 5), Vector3(0, 0, -1), null)
	assert_true(crew.hostile, "on touche l'un d'eux : toute la bande attaque")
	for g in crew.members:
		assert_true(g.state != Gangster.State.IDLE, "à l'attaque")
	# Tout près du tireur, d'un côté où rien ne gêne. (À 200 m, un immeuble
	# pouvait être entre eux selon les places tirées : test capricieux.)
	var shooter := crew.members[1]
	var placed := false
	for k in 8:
		var a := TAU * k / 8.0
		var at := shooter.global_position + Vector3(cos(a), 0.0, sin(a)) * 3.0
		at.y = _world.map.ground_at(at.x, at.z)
		if crew._clear_shot(shooter.muzzle(), at + Vector3.UP * 1.25):
			_place(at)
			placed = true
			break
	assert_true(placed, "une place à découvert près du tireur")
	var health := GameState.health
	for i in 40:
		crew.fire(shooter, _world.player.global_position)
	assert_true(GameState.health < health, "ils tirent et touchent parfois")
	_kill_all(crew)
	assert_eq(crew.alive_count(), 0, "tous à terre")


func test_only_a_few_shoot_at_once() -> void:
	_missions()
	var center: Vector3 = _world.map.landmark("QG des Requins")["position"]
	var crew := GangCrew.create(_world)
	add_node(crew)
	crew.spawn(center, 6, true)
	var shooters := 0
	for g in crew.members:
		if not g.boss and crew.may_fire(g):
			crew.fire(g, _world.player.global_position)
			shooters += 1
	assert_eq(shooters, GangCrew.MAX_SHOOTERS, "pas plus de %d tireurs à la fois" % GangCrew.MAX_SHOOTERS)
	assert_true(crew.may_fire(crew.boss()), "le Grand Kévin tire quand il veut")
	assert_true(crew.may_fire(crew.members[1]), "un tireur continue sa rafale")


func test_gang_provoked_by_gunfire_nearby() -> void:
	_missions()
	var center: Vector3 = _world.map.landmark("QG des Requins")["position"]
	var crew := GangCrew.create(_world)
	add_node(crew)
	crew.spawn(center, 2)
	EventBus.stimulus_emitted.emit(&"coup_de_feu", center + Vector3(100, 0, 0), 40.0, _world.player)
	assert_false(crew.hostile, "un coup de feu loin : rien")
	EventBus.stimulus_emitted.emit(&"coup_de_feu", center + Vector3(10, 0, 0), 40.0, _world.player)
	assert_true(crew.hostile, "elle tire tout près : ils attaquent")


func test_tow_truck_is_guarded() -> void:
	var missions := _missions()
	for id in ["fredo_1", "chucho_1", "chatarra_1", "fredo_2", "chucho_2"]:
		GameState.flags["mission_%s" % id] = true
	missions.start(missions.available_for(&"chatarra"))
	var truck := missions.run.vehicle(&"grua")
	assert_true(truck != null, "la dépanneuse est là")
	truck.freeze = true
	var qg: Vector3 = _world.map.landmark("QG des Requins")["position"]
	assert_true(truck.global_position.distance_to(qg) < 70.0, "devant le QG")
	var guards := missions.run.crew(&"gardes_grua")
	assert_true(guards != null and guards.members.size() == 4, "quatre gardes")
	for g in guards.members:
		assert_true(g.global_position.distance_to(truck.global_position) > 3.0, "pas dans la dépanneuse")
	missions.abandon()
	assert_true(guards.is_queued_for_deletion(), "mission abandonnée : les gardes s'en vont")


func test_final_against_the_grand_kevin() -> void:
	var missions := _missions()
	for id in ["fredo_1", "chucho_1", "chatarra_1", "fredo_2", "chucho_2", "chatarra_2", "morue_1"]:
		GameState.flags["mission_%s" % id] = true
	var data := missions.available_for(&"chucho")
	assert_eq(data.id, &"chucho_3", "la finale")
	missions.start(data)
	assert_true(GameState.arsenal.has(&"pm"), "une mitraillette de la part de Fredo")
	while missions.is_talking():
		missions.skip_line()
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "au QG")
	var crew := missions.run.crew(&"requins")
	assert_true(crew != null and crew.boss() != null, "Kévin et sa bande")
	assert_true(missions._objective.contains("Grand Kévin"), "consigne : %s" % missions._objective)
	assert_true(missions.marker.visible, "flèche sur le Requin le plus proche")
	var heard: Array[String] = []
	var on_line := func(who: String, _c: Color, _t: String) -> void: heard.append(who)
	EventBus.dialogue_line.connect(on_line)
	crew.provoke()
	await physics_frames(2)
	while missions.is_talking():
		missions.skip_line()
	EventBus.dialogue_line.disconnect(on_line)
	assert_true(heard.has("Le Grand Kévin"), "Kévin l'insulte")
	_kill_all(crew)
	await physics_frames(2)
	while missions.is_talking():
		missions.skip_line()
	await physics_frames(3)
	assert_eq(missions.run.step, 3, "fouillé : direction le port")
	var morue := missions.giver(&"morue")
	_place(morue.talk_spot())
	await physics_frames(3)
	while missions.is_talking():
		missions.skip_line()
	await physics_frames(3)
	assert_true(data.is_done(), "acte 1 fini : Morue est payé")
	assert_eq(GameState.money, GameState.START_MONEY + 3000, "il reste 3 000 $ de la fortune de Kévin")
	# Le port est loin du QG : la bande est déjà partie.
	assert_true(not is_instance_valid(crew) or crew.is_queued_for_deletion(), "les Requins disparaissent une fois loin")


func test_released_crew_stays_until_she_leaves() -> void:
	_missions()
	var center: Vector3 = _world.map.landmark("QG des Requins")["position"]
	var crew := GangCrew.create(_world)
	add_node(crew)
	crew.spawn(center, 2)
	_place(center + Vector3(0, 0, 5))
	crew.release()
	await physics_frames(2)
	assert_false(crew.is_queued_for_deletion(), "elle est là : les corps restent")
	assert_false(crew.hostile, "une bande libérée ne provoque plus")
	_place(center + Vector3(GangCrew.RELEASE_RANGE + 30.0, 0, 0))
	await physics_frames(2)
	assert_true(not is_instance_valid(crew) or crew.is_queued_for_deletion(), "elle s'éloigne : ils disparaissent")


func test_fish_delivery_is_feasible() -> void:
	var map := _map()
	var data: MissionData = load("res://data/missions/morue_1.tres")
	var deliver := data.steps[1] as StepGoTo
	var from: Vector3 = map.landmark("Port")["position"]
	var to: Vector3 = map.landmark(deliver.place)["position"]
	var length := IslandMap.RoadGraph.length_of(map.graph.route(Vector2(from.x, from.z), Vector2(to.x, to.z)))
	assert_between(length / deliver.time_limit, 5.0, 15.0, "%d m en %d s" % [length, deliver.time_limit])


# --- Acte 2 : le port --------------------------------------------------------------------

## Fin de l'acte 1 : Morue propose l'acte 2 ; Lebœuf seulement après lui.
func test_act2_opening_chain() -> void:
	var missions := _missions()
	for id in [&"fredo_1", &"chucho_1", &"chatarra_1", &"fredo_2", &"chucho_2", &"chatarra_2", &"morue_1"]:
		GameState.flags["mission_%s" % id] = true
	missions._update_givers()
	assert_eq(missions.available_for(&"morue"), null, "rien chez Morue avant la finale de l'acte 1")
	GameState.flags["mission_chucho_3"] = true
	missions._update_givers()
	var offered := missions.available_for(&"morue")
	assert_true(offered != null and offered.id == &"morue_2", "Morue ouvre l'acte 2")
	assert_eq(offered.act, 2, "acte 2")
	var leboeuf := missions.giver(&"leboeuf")
	assert_true(leboeuf != null, "Lebœuf est devant le commissariat")
	var at := leboeuf.global_position
	var map := _map()
	assert_true(map.road_clearance_at(at.x, at.z).x > 0.3, "sur le trottoir, pas sur la chaussée")
	for b in map.buildings:
		var rel := Vector2(at.x - b.position.x, at.z - b.position.z).rotated(b.yaw)
		assert_false(absf(rel.x) < b.size.x * 0.5 and absf(rel.y) < b.size.z * 0.5, "pas dans un bâtiment")
	assert_eq(missions.available_for(&"leboeuf"), null, "Lebœuf attend son tour")
	GameState.flags["mission_morue_2"] = true
	missions._update_givers()
	offered = missions.available_for(&"leboeuf")
	assert_true(offered != null and offered.id == &"leboeuf_1", "puis Lebœuf veut sa part")


## « Du poisson très sec » de bout en bout : le camion, les quatre caisses
## entre les conteneurs (à pied), la livraison ; promue Soldat.
func test_rum_crates_from_start_to_promotion() -> void:
	var missions := _missions()
	GameState.flags["mission_chucho_3"] = true
	var data: MissionData = load("res://data/missions/morue_2.tres")
	_place(missions.giver(&"morue").talk_spot())
	missions.start(data)
	var van := missions.run.vehicle(&"camion")
	assert_true(van != null, "le camion de Morue est garé au port")
	van.freeze = true
	_world.player.enter_vehicle(van)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "au volant : direction le quai")
	_place(_map().landmark("Quai du cargo")["position"])
	await physics_frames(3)
	assert_eq(missions.run.step, 2, "au quai : les caisses")
	var step := data.steps[2] as StepCollect
	var crates := step.remaining(missions.run)
	assert_eq(crates.size(), 4, "quatre caisses posées")
	assert_true(missions._objective.ends_with("(0/4)"), "compteur dans la consigne : %s" % missions._objective)
	for c: Node3D in crates:
		var ground := _map().ground_at(c.global_position.x, c.global_position.z)
		assert_almost(c.global_position.y, ground, 0.05, "posée au sol")
	_world.player.exit_vehicle()
	await physics_frames(1)
	for i in crates.size():
		var c: Node3D = crates[i]
		_place(c.global_position + Vector3(0.8, 0.2, 0.0))
		await physics_frames(2)
	assert_eq(missions.run.step, 3, "toutes prises : la livraison")
	_world.player.enter_vehicle(van)
	_place(_map().landmark("Entrepôts")["position"])
	await physics_frames(3)
	assert_false(missions.is_running(), "livrée")
	assert_true(data.is_done(), "réussie")
	assert_eq(MissionCatalog.rank(), 1, "promue")
	assert_eq(MissionCatalog.rank_name(), "Soldat", "Soldat")


## Les caisses à terre ne tombent ni dans un conteneur, ni dans un bâtiment,
## ni à l'eau.
func test_crates_are_reachable() -> void:
	var map := _map()
	for data in MissionCatalog.load_all():
		for s: Variant in data.steps:
			var collect := s as StepCollect
			if collect == null:
				continue
			var origin: Vector3 = map.landmark(collect.place)["position"]
			for offset in collect.points:
				var p := origin + offset
				var where := "%s : caisse en (%.0f, %.0f)" % [data.id, p.x, p.z]
				if collect.at_sea:
					assert_true(map.coast_distance_at(p.x, p.z) < -10.0, "%s en mer" % where)
					continue
				if collect.on_floor:
					# Au fond : vérifié par test_fisher_caddie (StepCollect.floor_spot).
					assert_true(map.coast_distance_at(p.x, p.z) < 0.0, "%s sous l'eau" % where)
					continue
				assert_true(map.is_land(p.x, p.z), "%s sur terre" % where)
				for box in map.boxes:
					var rel := Vector2(p.x - box.position.x, p.z - box.position.z).rotated(box.yaw)
					var inside := absf(rel.x) < box.size.x * 0.5 + 0.6 and absf(rel.y) < box.size.z * 0.5 + 0.6
					assert_false(inside, "%s pas dans un conteneur" % where)
				for b in map.buildings:
					var rel := Vector2(p.x - b.position.x, p.z - b.position.z).rotated(b.yaw)
					assert_false(absf(rel.x) < b.size.x * 0.5 + 0.5 and absf(rel.y) < b.size.z * 0.5 + 0.5,
							"%s pas dans un bâtiment" % where)


## Les caisses en mer suivent la houle et se prennent en bateau, de plus loin.
func test_floating_crates_ride_the_swell() -> void:
	var missions := _missions()
	var data := MissionData.new()
	data.id = &"test_mer"
	var step := StepCollect.new()
	step.place = "Pontons"
	step.points = PackedVector3Array([Vector3(0, 0, 60)])
	step.at_sea = true
	step.text = "Repêche"
	data.steps = [step]
	missions.start(data)
	await physics_frames(2)
	var crate: Node3D = step.remaining(missions.run)[0]
	assert_almost(crate.global_position.y, Sea.height_at(crate.global_position.x, crate.global_position.z) - StepCollect.SIZE.y * 0.3, 0.05,
			"elle flotte")
	assert_true(step.flies_there(missions.run), "GPS en ligne droite")
	_place(crate.global_position + Vector3(3.0, 0.0, 0.0))
	await physics_frames(2)
	assert_true(missions.is_running(), "à pied (à la nage), 3 m c'est trop loin")
	var boat := Boat.create_boat(VehicleCatalog.boat("cigarro_veloz"))
	add_node(boat)
	boat.freeze = true
	_world.player.enter_vehicle(boat)
	_place(crate.global_position + Vector3(4.0, 0.0, 0.0))
	await physics_frames(2)
	assert_false(missions.is_running(), "en bateau, elle la prend de 4 m")


## Après Lebœuf, Morue envoie en mer : « Tombé du cargo » puis « Le rhum de
## l'Îlot ».
func test_act2_sea_chain() -> void:
	var missions := _missions()
	for id in [&"chucho_3", &"morue_2", &"leboeuf_1"]:
		GameState.flags["mission_%s" % id] = true
	missions._update_givers()
	var offered := missions.available_for(&"morue")
	assert_true(offered != null and offered.id == &"morue_3", "Tombé du cargo")
	GameState.flags["mission_morue_3"] = true
	missions._update_givers()
	offered = missions.available_for(&"morue")
	assert_true(offered != null and offered.id == &"morue_4", "puis le rhum de l'Îlot")
	GameState.flags["mission_morue_4"] = true
	missions._update_givers()
	offered = missions.available_for(&"morue")
	assert_true(offered != null and offered.id == &"morue_5", "puis les magnétoscopes")
	assert_eq(missions.available_for(&"leboeuf"), null, "Lebœuf attend")
	GameState.flags["mission_morue_5"] = true
	missions._update_givers()
	offered = missions.available_for(&"leboeuf")
	assert_true(offered != null and offered.id == &"leboeuf_2", "puis le fédéral à pied")
	GameState.flags["mission_leboeuf_2"] = true
	missions._update_givers()
	offered = missions.available_for(&"morue")
	assert_true(offered != null and offered.id == &"morue_6", "puis la Barracuda")
	GameState.flags["mission_morue_6"] = true
	missions._update_givers()
	offered = missions.available_for(&"morue")
	assert_true(offered != null and offered.id == &"morue_7", "puis les cigares sous escorte")
	GameState.flags["mission_morue_7"] = true
	missions._update_givers()
	offered = missions.available_for(&"morue")
	assert_true(offered != null and offered.id == &"morue_8", "puis le coup de sa vie")
	GameState.flags["mission_morue_8"] = true
	missions._update_givers()
	assert_eq(missions.available_for(&"morue"), null, "plus rien chez Morue")
	offered = missions.available_for(&"chucho")
	assert_true(offered != null and offered.id == &"chucho_4", "Chucho propose la finale")


## « Le fédéral à pied » : la berline à la casse en deux minutes et demie,
## c'est faisable (par la route, à 60 km/h de moyenne).
func test_federal_car_run_is_feasible() -> void:
	var missions := _missions()
	GameState.flags["mission_morue_5"] = true
	var data: MissionData = load("res://data/missions/leboeuf_2.tres")
	missions.start(data)
	var car := missions.run.vehicle(&"federale")
	assert_true(car != null, "la berline est garée près du commissariat")
	var goal: Vector3 = _map().landmark("Casse du Ferrailleur")["position"]
	var from := car.global_position
	var length := IslandMap.RoadGraph.length_of(_map().graph.route(Vector2(from.x, from.z), Vector2(goal.x, goal.z)))
	var limit := (data.steps[1] as StepGoTo).time_limit
	assert_between(length / limit, 5.0, 15.0, "%.0f m en %.0f s" % [length, limit])


## Les rendez-vous en bateau sont dans l'eau (assez profonde), le hors-bord de
## Morue attend à flot près du port.
func test_sea_missions_meet_on_water() -> void:
	var map := _map()
	Sea.setup(map)
	for data in MissionCatalog.load_all():
		var by_boat := {}
		for s: Variant in data.steps:
			var steal := s as StepSteal
			if steal and steal.model.is_boat():
				by_boat[steal.tag] = true
			var chase := s as StepBoatChase
			if chase:
				by_boat[chase.tag] = true
				var from: Vector3 = map.landmark(chase.place)["position"] + chase.offset
				assert_true(Sea.depth_at(from.x, from.z) > 5.0, "%s : les Barracudas partent du large" % data.id)
		for s: Variant in data.steps:
			var go := s as StepGoTo
			if go == null or not by_boat.has(go.vehicle):
				continue
			var goal: Vector3 = go.offset
			goal += StepServe.stern(map) if go.place.begins_with("yacht:") else map.landmark(go.place)["position"] as Vector3
			var deep := 0.0
			for k in 8:
				var p := goal + Vector3(go.radius * 0.6, 0, 0).rotated(Vector3.UP, k * TAU / 8.0)
				deep = maxf(deep, Sea.depth_at(p.x, p.z))
			assert_true(deep > 1.5, "%s : %s (%.0f, %.0f) dans l'eau (%.1f m)" % [data.id, go.place, goal.x, goal.z, deep])
	var missions := _missions()
	Sea.setup(map)
	GameState.flags["mission_leboeuf_1"] = true
	missions.start(load("res://data/missions/morue_3.tres"))
	var boat := missions.run.vehicle(&"bateau")
	assert_true(boat is Boat, "un vrai bateau")
	var at := boat.global_position
	assert_true(Sea.depth_at(at.x, at.z) > 2.0, "à flot")
	var port: Vector3 = map.landmark("Port")["position"]
	assert_true(Vector2(at.x - port.x, at.z - port.z).length() < 200.0, "près du port (%.0f m)" % Vector2(at.x - port.x, at.z - port.z).length())
	missions.abandon()
	Sea.reset()


## « Le rhum de l'Îlot » : l'aller en bateau, les caisses à pied sur l'Îlot,
## les garde-côtes (deux étoiles), le retour une fois semés.
func test_rum_from_the_islet() -> void:
	var map := _map()
	var missions := _missions()
	Sea.setup(map)
	GameState.flags["mission_morue_3"] = true
	var data: MissionData = load("res://data/missions/morue_4.tres")
	missions.start(data)
	var boat := missions.run.vehicle(&"bateau")
	boat.freeze = true
	_world.player.enter_vehicle(boat)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "à la barre : cap sur l'Îlot")
	var jetty: Vector3 = map.landmark("Îlot des Contrebandiers")["position"] + Vector3(-34, 0, 0)
	_place(Vector3(jetty.x, 0.0, jetty.z))
	await physics_frames(3)
	assert_eq(missions.run.step, 2, "accostée : les caisses")
	var step := data.steps[2] as StepCollect
	var crates := step.remaining(missions.run)
	assert_eq(crates.size(), 4, "quatre caisses sur l'Îlot")
	_world.player.exit_vehicle()
	await physics_frames(1)
	for c: Node3D in crates:
		_place(c.global_position + Vector3(0.8, 0.2, 0.0))
		await physics_frames(2)
	assert_eq(missions.run.step, 3, "chargées : il faut semer")
	assert_eq(GameState.wanted.stars, 2, "les garde-côtes arrivent")
	GameState.wanted.clear(&"semee")
	await physics_frames(3)
	await physics_frames(140)
	assert_eq(missions.run.step, 4, "semés : le retour")
	_world.player.enter_vehicle(boat)
	_place(map.landmark("Port")["position"] + Vector3(-126, -2.8, -6))
	await physics_frames(3)
	assert_false(missions.is_running(), "rentrée")
	assert_true(data.is_done(), "réussie")
	Sea.reset()


## « La Barracuda » : le hors-bord rival fuit, éperonné il cale, elle
## l'aborde (l'équipage saute à l'eau) et le ramène au quai.
func test_barracuda_flees_stalls_and_is_boarded() -> void:
	var map := _map()
	var missions := _missions()
	Sea.setup(map)
	GameState.flags["mission_leboeuf_2"] = true
	var data: MissionData = load("res://data/missions/morue_6.tres")
	missions.start(data)
	var mine := missions.run.vehicle(&"bateau")
	_world.player.enter_vehicle(mine)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "à la barre : la poursuite")
	var chase := data.steps[1] as StepBoatChase
	var rival := chase.rival(missions.run)
	assert_true(rival != null and rival.is_active(), "les Barracudas sont à flot")
	assert_eq(rival.mode, RivalBoat.Mode.FLEE, "ils fuient")
	# Elle arrive tout près : ils filent.
	var start := rival.boat.global_position
	mine.global_position = start + Vector3(0, 0, 30)
	mine.forget_impacts()
	await physics_frames(240)
	var gap := rival.boat.global_position.distance_to(mine.global_position)
	assert_true(gap > 40.0, "il s'éloigne d'elle (%.0f m)" % gap)
	assert_true(rival.boat.get_speed_kmh() > 25.0, "à bonne allure (%.0f km/h)" % rival.boat.get_speed_kmh())
	# Éperonné : il s'abîme.
	var before := rival.boat.health
	mine.global_position = rival.boat.global_position + Vector3(4.0, 0, 0)
	mine.linear_velocity = Vector3(-10.0, 0, 0) + rival.boat.linear_velocity
	rival._check_ram(0.016)
	assert_true(rival.boat.health < before, "l'éperonnage l'abîme")
	rival.boat.damage(0.6)
	await physics_frames(2)
	assert_true(rival.stalled, "moteur calé")
	assert_true(missions._objective.contains("aborde"), "consigne : l'aborder (%s)" % missions._objective)
	await physics_frames(300)
	assert_true(absf(rival.boat.speed) < Player.BOARD_SPEED, "il s'arrête")
	assert_true(rival.can_be_carjacked(), "on peut l'aborder")
	mine.linear_velocity = Vector3.ZERO
	mine.global_position = rival.boat.global_position + rival.boat.global_basis.x * 3.0
	mine.forget_impacts()
	_world.player.board(rival.boat)
	await physics_frames(2)
	assert_false(is_instance_valid(rival), "l'équipage a sauté, il est parti")
	assert_eq(missions.run.step, 2, "à elle : retour au quai")
	assert_eq(missions.run.vehicle(&"barracuda"), _world.player.vehicle, "le hors-bord pris est à la mission")
	_place(map.landmark("Port")["position"] + Vector3(-126, -2.8, -6))
	await physics_frames(3)
	assert_true(data.is_done(), "réussie")


## « Cigares sous escorte » : deux hors-bords lancés à ses trousses, qui se
## rapprochent ; partis à l'arrivée.
func test_barracudas_give_chase() -> void:
	var map := _map()
	var missions := _missions()
	Sea.setup(map)
	GameState.flags["mission_morue_6"] = true
	var data: MissionData = load("res://data/missions/morue_7.tres")
	missions.start(data)
	var mine := missions.run.vehicle(&"bateau")
	mine.freeze = true
	_world.player.enter_vehicle(mine)
	await physics_frames(2)
	var go := data.steps[1] as StepGoTo
	var chasers := go.chasers_left(missions.run)
	assert_eq(chasers.size(), 2, "deux Barracudas")
	var before := 0.0
	for r in chasers:
		assert_eq(r.mode, RivalBoat.Mode.CHASE, "en chasse")
		assert_true(Sea.depth_at(r.boat.global_position.x, r.boat.global_position.z) > CoastGuard.MIN_DEPTH, "à flot")
		before += r.boat.global_position.distance_to(mine.global_position)
	await physics_frames(360)
	var after := 0.0
	for r in chasers:
		after += r.boat.global_position.distance_to(mine.global_position)
	assert_true(after < before - 40.0, "ils se rapprochent (%.0f → %.0f m)" % [before, after])
	_place(map.landmark("Grande Plage")["position"] + Vector3(0, -2.2, 210))
	await physics_frames(3)
	assert_true(data.is_done(), "livrée")
	await physics_frames(2)
	for r in chasers:
		assert_false(is_instance_valid(r), "les Barracudas sont partis")


## « Le coup de sa vie » : la livraison aux pontons est un piège (quatre
## étoiles), Lebœuf ne répond pas, il faut semer la police et rentrer à la
## planque. La proposition annonce une récompense qui ne viendra pas.
func test_big_delivery_is_a_trap() -> void:
	var map := _map()
	var missions := _missions()
	GameState.flags["mission_morue_7"] = true
	GameState.flags[Bribe.UNLOCK_FLAG] = true
	var data: MissionData = load("res://data/missions/morue_8.tres")
	assert_eq(data.reward, 0, "rien à gagner")
	assert_true(data.promised > 0, "mais beaucoup de promis")
	var goal: Vector3 = map.landmark("Pontons")["position"]
	assert_true(map.is_land(goal.x, goal.z), "les pontons : on y arrive en camion")
	missions.start(data)
	var van := missions.run.vehicle(&"camion")
	van.freeze = true
	_world.player.enter_vehicle(van)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "au volant")
	_place(goal + Vector3.UP * 0.5)
	await physics_frames(3)
	assert_eq(missions.run.step, 2, "arrivée : le piège")
	assert_eq(GameState.wanted.stars, 4, "quatre étoiles")
	GameState.money = 50000
	assert_false(Bribe.pay(), "Lebœuf ne répond pas")
	assert_eq(GameState.wanted.stars, 4, "toujours recherchée")
	assert_eq(GameState.money, 50000, "rien payé")
	GameState.wanted.clear(&"semee")
	await physics_frames(140)
	assert_eq(missions.run.step, 3, "semée : à la planque")
	_world.player.exit_vehicle()
	_place(map.landmark("Planque (Ghetto)")["position"] + Vector3.UP * 0.3)
	await physics_frames(3)
	assert_true(data.is_done(), "réussie")
	assert_eq(GameState.money, 50000, "sans un dollar")
	GameState.wanted.add_star(Vector3.ZERO)
	assert_true(Bribe.pay(), "après la mission, Lebœuf répond de nouveau")


## Finale de l'acte 2 : Chucho après la trahison ; les Barracudas sur le
## quai, Morue et Lebœuf sur le pont du cargo, la poursuite ; le port à elle,
## promue Lieutenant.
func test_final_on_the_cargo() -> void:
	var map := _map()
	var missions := _missions()
	Sea.setup(map)
	for id in [&"chucho_3", &"morue_8"]:
		GameState.flags["mission_%s" % id] = true
	missions._update_givers()
	var data := missions.available_for(&"chucho")
	assert_true(data != null and data.id == &"chucho_4", "Chucho propose la finale")
	missions.start(data)
	while missions.is_talking():
		missions.skip_line()
	await physics_frames(2)
	assert_true(GameState.arsenal.has(&"pm"), "le PM du cousin Paco")
	assert_eq(missions.run.step, 1, "au quai")
	var crew := missions.run.crew(&"barracudas")
	assert_true(crew != null, "les Barracudas gardent la passerelle")
	assert_eq(crew.alive_count(), 6, "six")
	assert_eq(crew.kill_text, RivalBoat.KILL_TEXT, "leurs balles à eux")
	for g in crew.members:
		var p := g.global_position
		assert_true(map.is_land(p.x, p.z), "à terre")
		for b in map.boxes:
			var rel := Vector2(p.x - b.position.x, p.z - b.position.z).rotated(b.yaw)
			assert_false(absf(rel.x) < b.size.x * 0.5 and absf(rel.y) < b.size.z * 0.5, "pas dans un conteneur")
	_kill_all(crew)
	await physics_frames(3)
	while missions.is_talking():
		missions.skip_line()
	assert_eq(missions.run.step, 2, "la passerelle")
	var deck: Vector3 = map.landmark("Quai du cargo")["position"] + Vector3(-62.5, 3.7, -9)
	_place(Vector3(-1049.0, 2.7, deck.z))
	await physics_frames(3)
	assert_eq(missions.run.step, 2, "pas depuis le quai, en contrebas")
	_place(deck + Vector3.UP * 0.1)
	await physics_frames(3)
	assert_eq(missions.run.step, 3, "sur le pont : on s'explique")
	while missions.is_talking():
		missions.skip_line()
	await physics_frames(3)
	assert_eq(missions.run.step, 4, "le hors-bord de course")
	var mine := missions.run.vehicle(&"course")
	assert_true(mine is Boat, "à flot")
	_world.player.enter_vehicle(mine)
	await physics_frames(2)
	assert_eq(missions.run.step, 5, "la poursuite")
	var rival := (data.steps[5] as StepBoatChase).rival(missions.run)
	rival.boat.damage(0.6)
	await physics_frames(300)
	mine.linear_velocity = Vector3.ZERO
	mine.global_position = rival.boat.global_position + rival.boat.global_basis.x * 3.0
	mine.forget_impacts()
	_world.player.board(rival.boat)
	await physics_frames(2)
	assert_eq(missions.run.step, 6, "abordés : retour au quai")
	_place(map.landmark("Port")["position"] + Vector3(-126, -2.8, -6))
	await physics_frames(3)
	assert_true(data.is_done(), "acte 2 fini")
	assert_eq(MissionCatalog.rank_name(), "Lieutenant", "promue Lieutenant")
	assert_true(PortBusiness.owned(), "le port est à elle")


## Le port lui verse sa part chaque nouveau jour (pas le jour même) et son
## hors-bord de course l'attend au quai, remis en place quand il est perdu.
func test_port_pays_and_keeps_her_boat() -> void:
	var map := _map()
	_missions()
	Sea.setup(map)
	var port := PortBusiness.new()
	port.world = _world
	add_node(port)
	GameState.day = 3
	assert_eq(port.collect(), 0, "pas avant la fin de l'acte 2")
	GameState.flags[PortBusiness.OWNER_FLAG] = true
	assert_eq(port.collect(), 0, "rien le jour même")
	assert_eq(port.collect(), 0, "toujours rien")
	var money := GameState.money
	GameState.day = 4
	assert_eq(port.collect(), PortBusiness.INCOME, "le lendemain, sa part")
	assert_eq(port.collect(), 0, "une fois par jour")
	GameState.day = 6
	assert_eq(port.collect(), 2 * PortBusiness.INCOME, "deux jours d'absence, deux parts")
	assert_eq(GameState.money, money + 3 * PortBusiness.INCOME, "versé")
	var berth := port.berth()
	assert_true(Sea.depth_at(berth.x, berth.z) > 2.0, "le hors-bord est à flot")
	_place(berth + Vector3(400, 0, 0))
	port._keep_boat()
	var boat := port.boat
	assert_true(boat != null and boat.data.display_name == "Cigarro Veloz", "le Cigarro Veloz l'attend")
	assert_eq(boat.paint, PortBusiness.PAINT, "rose Chispa")
	port._keep_boat()
	assert_eq(port.boat, boat, "un seul")
	boat.damage(1.0)
	port._keep_boat()
	await physics_frames(1)
	assert_false(is_instance_valid(boat), "épave remplacée")
	assert_true(port.boat != null and port.boat != boat, "un neuf au quai")


## Le pot-de-vin : seulement après Lebœuf, recherchée, devant une cabine qui
## marche ; de plus en plus cher ; refusé sans l'argent.
func test_bribe_at_a_phone_booth() -> void:
	var map := _map()
	assert_eq(Bribe.price(1, 0), 300, "300 $ l'étoile au premier appel")
	assert_eq(Bribe.price(3, 0), 900, "900 $ pour trois")
	assert_eq(Bribe.price(2, 2), 900, "+25 % par appel déjà payé")
	var booth := -1
	for i in map.scenario_points.size():
		if map.scenario_points[i].kind == &"cabine":
			booth = i
			break
	assert_true(booth >= 0, "des cabines sur l'île")
	var front := Police.booth_front(map.scenario_points[booth])
	GameState.new_game()
	GameState.wanted.add_star(front)
	GameState.wanted.add_star(front)
	assert_false(Bribe.available(map, front), "pas avant d'avoir rencontré Lebœuf")
	GameState.flags[Bribe.UNLOCK_FLAG] = true
	assert_true(Bribe.available(map, front), "devant la cabine, recherchée")
	assert_false(Bribe.available(map, front + Vector3(6, 0, 0)), "pas loin de la cabine")
	Breakables.set_point_broken(booth, true)
	assert_false(Bribe.available(map, front), "pas d'une cabine démolie")
	Breakables.set_point_broken(booth, false)
	GameState.money = 100
	assert_false(Bribe.pay(), "pas d'argent, pas de cadeau")
	assert_eq(GameState.wanted.stars, 2, "toujours recherchée")
	GameState.money = 2000
	assert_true(Bribe.pay(), "payé")
	assert_eq(GameState.money, 2000 - 600, "600 $ pour deux étoiles")
	assert_eq(GameState.wanted.stars, 0, "plus d'étoiles")
	assert_false(Bribe.available(map, front), "plus rien à effacer")
	GameState.wanted.add_star(front)
	GameState.wanted.add_star(front)
	assert_eq(Bribe.current_price(), 750, "le deuxième appel coûte plus cher")
	GameState.wanted.clear(&"debug")


# --- Jobs : taxi et livraisons ---------------------------------------------------------

func _jobs(missions: Missions) -> Jobs:
	var jobs := Jobs.new()
	jobs.missions = missions
	add_node(jobs)
	return jobs


func _drive(path: String) -> Vehicle:
	var v := Vehicle.create(load(path))
	add_node(v)
	v.global_position = _world.player.global_position + Vector3(3, 0.5, 0)
	v.freeze = true
	_world.player.enter_vehicle(v)
	return v


func test_job_vehicles() -> void:
	var taxi: VehicleData = load("res://data/vehicles/taxi.tres")
	assert_true(VehicleCatalog.PATHS.has(taxi.resource_path), "le taxi est au catalogue")
	assert_true(taxi.livery, "il garde son jaune")
	assert_true(VehicleCatalog.is_car(taxi), "une voiture (la dépanneuse peut l'emmener)")
	for pair: Array in [["taxi", &"taxi"], ["furgon", &"livraison"], ["sedanita", &""], ["patrulla", &""],
			["ambulancia_milagro", &"ambulance"], ["bomba_furiosa", &"pompier"], ["basurero", &""]]:
		var v := Vehicle.create(load("res://data/vehicles/%s.tres" % pair[0]))
		assert_eq(Jobs.kind_for(v), pair[1], "%s : job %s" % pair)
		v.free()
	var centre: ZoneData = load("res://data/zones/centre.tres")
	assert_true(centre.vehicle_weights.has("taxi"), "des taxis circulent au centre-ville")


func test_job_levels_are_feasible() -> void:
	var map := _map()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var from: Vector3 = map.landmark("Centre-ville")["position"]
	for k: StringName in Jobs.KINDS:
		var rewards: Array[int] = []
		for lvl in [1, 4, 8]:
			var data := Jobs.build(k, lvl, from, map, rng)
			assert_true(data != null, "%s niveau %d construit" % [k, lvl])
			assert_eq(data.job, k, "c'est un job")
			rewards.append(data.reward)
			var at := from
			for step: Variant in data.steps:
				var point: Vector3 = step.point
				var clearance := map.road_clearance_at(point.x, point.z).x
				assert_between(clearance, 0.3, IslandGenerator.SIDEWALK, "%s : au bord du trottoir" % k)
				if step is StepGoTo:
					var go := step as StepGoTo
					var length := Jobs.route_length(map, at, point)
					assert_true(go.stop, "il faut s'arrêter")
					assert_between(length / go.time_limit, 4.0, Jobs.PACE.z, "%s niveau %d : %d m en %d s" % [k, lvl, length, go.time_limit])
				at = point
		assert_true(rewards[2] > rewards[0], "%s : mieux payé aux niveaux élevés (%s)" % [k, rewards])
	assert_eq(Jobs.build(&"taxi", 1, from, null, rng), null, "sans carte : rien")


func test_taxi_shift() -> void:
	var missions := _missions()
	var jobs := _jobs(missions)
	var taxi := _drive("res://data/vehicles/taxi.tres")
	assert_eq(jobs.button_text(taxi), "Faire le taxi", "le bouton apparaît au volant d'un taxi")
	var money := GameState.money
	jobs.press(taxi)
	assert_true(missions.is_running(), "première course")
	assert_eq(missions.run.data.job, &"taxi", "un job")
	assert_eq(missions.run.vehicle(&"taxi"), taxi, "avec son taxi")
	assert_eq(jobs.button_text(taxi), "Fin du service", "le bouton arrête le service")
	assert_eq(missions.run.props.size(), 1, "un client attend")
	var pickup := missions.run.current() as StepPickup
	_place(pickup.point + Vector3(2, 0.3, 0))
	await physics_frames(3)
	assert_eq(missions.run.step, 1, "il est monté")
	assert_true(missions._objective.contains(":"), "chrono (%s)" % missions._objective)
	var drop := missions.run.current() as StepGoTo
	_place(drop.point + Vector3(2, 0.3, 0))
	taxi.speed = 12.0
	assert_eq(drop.tick(missions.run, 0.0), MissionStep.Result.RUNNING, "pas déposé en roulant")
	assert_eq(drop.objective(missions.run).get_slice("  ", 0), drop.stop_text, "consigne : s'arrêter")
	taxi.speed = 0.0
	await physics_frames(4)
	assert_eq(missions.run, null, "course finie")
	assert_true(GameState.money > money, "payée")
	assert_eq(int(GameState.flags.get("record_taxi", 0)), 1, "record")
	assert_false(GameState.flags.has("mission_job_taxi"), "pas de progression de l'histoire")
	assert_true(is_instance_valid(taxi) and not taxi.is_queued_for_deletion(), "le taxi reste à elle")
	assert_false(taxi.has_meta(&"mission"), "plus marqué « mission »")
	jobs._next_timer = 0.01
	await physics_frames(2)
	assert_true(missions.is_running() and missions.run.data.title == "Course n°2", "la course suivante démarre")
	jobs.press(taxi)
	assert_eq(missions.run, null, "fin du service")
	assert_eq(jobs.kind, &"", "plus de job")


## Jalon « Vie » (5/6) : ambulancière. Un blessé allongé, sirène, l'hôpital.
func test_ambulance_shift() -> void:
	var missions := _missions()
	var jobs := _jobs(missions)
	var amb := _drive("res://data/vehicles/ambulancia_milagro.tres")
	assert_eq(jobs.button_text(amb), "Ambulancière")
	var money := GameState.money
	jobs.press(amb)
	assert_true(missions.is_running(), "première urgence")
	assert_true(amb.siren_on, "sirène hurlante")
	var pickup := missions.run.current() as StepPickup
	var patient := missions.run.props[0] as CharacterVisual
	assert_eq(patient.get_target_pose(), CharacterVisual.Pose.LIE, "le blessé est allongé")
	_place(pickup.point + Vector3(2, 0.3, 0))
	await physics_frames(3)
	assert_eq(missions.run.step, 1, "chargé")
	var drop := missions.run.current() as StepGoTo
	var hospital := _world.map.service(ServiceModel.HOPITAL)
	assert_true(drop.point.distance_to(hospital.exit) < 50.0, "direction l'hôpital")
	_place(drop.point + Vector3(2, 0.3, 0))
	amb.speed = 0.0
	await physics_frames(4)
	assert_eq(missions.run, null, "patient livré")
	assert_true(GameState.money > money, "payée")
	assert_eq(int(GameState.flags.get("record_ambulance", 0)), 1, "record")
	jobs.stop()
	assert_false(amb.siren_on, "fin du service : sirène coupée")


## Pompière : arrêtée près de la poubelle en feu, la lance l'éteint ; partie
## trop loin, le feu reprend.
func test_firefighter_shift() -> void:
	var missions := _missions()
	var jobs := _jobs(missions)
	var truck := _drive("res://data/vehicles/bomba_furiosa.tres")
	assert_eq(jobs.button_text(truck), "Pompière")
	var money := GameState.money
	jobs.press(truck)
	assert_true(missions.is_running(), "première intervention")
	var fire := missions.run.current() as StepExtinguish
	assert_true(fire != null, "un feu à éteindre")
	assert_true(fire.time_limit > 0.0, "chrono")
	fire.duration = 0.5
	assert_eq(fire.tick(missions.run, 0.2), MissionStep.Result.RUNNING, "loin : rien")
	assert_almost(fire.strength(missions.run), 1.0, 0.001, "le feu ne baisse pas")
	_place(fire.point + Vector3(6, 0.3, 0))
	truck.speed = 14.0
	fire.tick(missions.run, 0.2)
	assert_almost(fire.strength(missions.run), 1.0, 0.001, "en roulant : on n'arrose pas")
	truck.speed = 0.0
	await physics_frames(3)
	var jet := (missions.run.vars["feu_0"] as Node).get_node("Lance") as CPUParticles3D
	assert_true(fire.strength(missions.run) < 1.0, "arrêtée à côté : le feu baisse")
	assert_true(jet.emitting, "la lance arrose")
	await physics_frames(45)
	assert_eq(missions.run, null, "feu éteint")
	assert_true(GameState.money > money, "payée")
	assert_eq(int(GameState.flags.get("record_pompier", 0)), 1, "record")
	jobs.stop()


## Trop lente : la poubelle a fini de brûler.
func test_fire_burns_out_when_late() -> void:
	var missions := _missions()
	var jobs := _jobs(missions)
	var truck := _drive("res://data/vehicles/bomba_furiosa.tres")
	jobs.press(truck)
	var fire := missions.run.current() as StepExtinguish
	assert_eq(fire.tick(missions.run, fire.time_limit + 1.0), MissionStep.Result.FAILED, "trop tard")
	assert_eq(missions.run.fail_reason, fire.late_text)
	missions.abandon()
	await physics_frames(1)


func test_failed_fare_keeps_the_taxi() -> void:
	var missions := _missions()
	var jobs := _jobs(missions)
	var taxi := _drive("res://data/vehicles/taxi.tres")
	jobs.press(taxi)
	var pickup := missions.run.current() as StepPickup
	_place(pickup.point + Vector3(2, 0.3, 0))
	await physics_frames(3)
	var failed: Array[String] = []
	var on_fail := func(reason: String) -> void: failed.append(reason)
	EventBus.mission_failed.connect(on_fail)
	missions.run.elapsed += 1000.0
	await physics_frames(2)
	EventBus.mission_failed.disconnect(on_fail)
	assert_eq(failed.size(), 1, "trop lente : ratée")
	missions.retry()
	await physics_frames(2)
	assert_eq(missions.run.vehicle(&"taxi"), taxi, "le même taxi")
	assert_eq(_world.player.vehicle, taxi, "elle est au volant")
	assert_eq(missions.run.step, 0, "on reprend la course au début")
	missions.abandon()
	await physics_frames(1)
	assert_eq(jobs.kind, &"", "abandon : fin du service")
	assert_true(is_instance_valid(taxi) and not taxi.is_queued_for_deletion(), "le taxi reste")
