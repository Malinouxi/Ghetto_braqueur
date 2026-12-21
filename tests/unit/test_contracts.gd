extends TestSuite
## Cabines (6/6) : les contrats du Notaire (présentateur d'aérobic, hélicoptère
## du promoteur, critique gastronomique), les livraisons de Doña Pilar (plats
## qui refroidissent, hachoir, cubano piquant) et les bornes de l'Arcade
## Galaxia (Mouettes Invaders, Tío Racer, records).

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	Sea.reset()
	SaveGame.erase()
	GameState.new_game()
	super()


static func _map() -> IslandMap:
	return IslandTests._map()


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


func _start(missions: Missions, id: StringName) -> void:
	for data in missions.catalog:
		if data.id == id:
			for need in data.requires:
				GameState.flags["mission_%s" % need] = true
			missions._update_givers()
			missions.start(data)
	while missions.is_talking():
		missions.skip_line()


func _data(id: StringName) -> MissionData:
	for data in MissionCatalog.load_all():
		if data.id == id:
			return data
	return null


# --- Donneurs et missions ------------------------------------------------------------

func test_givers_downtown_and_at_the_food_truck() -> void:
	var missions := _missions()
	var map := _map()
	var grid := Collectibles.building_grid(map)
	for id: StringName in [&"notaire", &"pilar"]:
		var g := missions.giver(id)
		assert_true(g != null, "%s est placé" % id)
		var at := g.global_position
		assert_true(map.is_land(at.x, at.z), "%s : au sec" % id)
		if id == &"notaire":
			assert_false(Collectibles.in_building(map, at, 0.3, grid), "%s : pas dans un mur" % id)
	var truck: Vector3 = map.landmark("Food truck Cubano")["position"]
	var pilar := missions.giver(&"pilar").global_position
	assert_true(pilar.distance_to(truck) < 8.0, "Doña Pilar à son food truck")
	for svc in map.services:
		if svc.kind == LandmarkModel.FOODTRUCK:
			# Sur la terrasse (l'emprise du lot), devant le camion, pas dedans.
			var local := svc.transform().affine_inverse() * pilar
			var back := LandmarkModel.size_of(svc.kind).z * 0.5
			assert_true(local.z < back - 2.9, "devant le camion (z local %.1f)" % local.z)
			assert_true(absf(local.x) < LandmarkModel.size_of(svc.kind).x * 0.5, "sur la terrasse")
	assert_eq(missions.available_for(&"notaire"), null, "le Notaire attend la fin de l'acte 1")
	assert_eq(missions.available_for(&"pilar"), null, "Doña Pilar aussi")
	GameState.flags["mission_chucho_4"] = true
	GameState.flags["mission_chucho_2"] = true
	missions._update_givers()
	assert_eq(missions.available_for(&"notaire").id, &"notaire_1", "puis le contrat Aérobic")
	assert_eq(missions.available_for(&"pilar").id, &"pilar_1", "et les livraisons")


func test_chains_rewards_hachoir_and_cubano() -> void:
	var chain := {&"notaire_2": &"notaire_1", &"notaire_3": &"notaire_2"}
	for id: StringName in chain:
		assert_true(_data(id).requires.has(chain[id]), "%s après %s" % [id, chain[id]])
	for id: StringName in [&"notaire_1", &"notaire_2", &"notaire_3", &"pilar_1"]:
		assert_eq(_data(id).act, 0, "%s : mission annexe" % id)
		assert_true(_data(id).reward >= 900, "%s : payée" % id)
	assert_true(_data(&"notaire_1").steps[0] is StepJogger, "Aérobic : le présentateur")
	assert_true(_data(&"notaire_2").steps[0] is StepHeliHit, "Béton : l'hélicoptère")
	var given := false
	for s: Variant in _data(&"pilar_1").steps:
		if s is StepGive and (s as StepGive).weapon == &"hachoir":
			given = true
	assert_true(given, "Doña Pilar donne son hachoir")
	var sold := {}
	for item in ShopData.find(&"paco").items:
		sold[item.weapon] = item.unlock
	assert_eq(sold.get(&"hachoir"), "mission_pilar_1", "Paco revend le hachoir")
	assert_true(WeaponCatalog.order_of(&"hachoir") >= 0, "le hachoir dans la liste des armes")
	assert_true(WeaponModel.mesh(&"hachoir") != null, "et il a un modèle")
	assert_true(WeaponCatalog.find(&"hachoir").melee, "une arme de mêlée")
	var coco := load("res://data/shops/coco_loco.tres") as ShopData
	var cubano: ShopItem = null
	for item in coco.items:
		if item.unlock == "mission_pilar_1":
			cubano = item
	assert_true(cubano != null, "le cubano piquant au Coco Loco")
	assert_true(cubano.heal > 0.0 and cubano.energy_s >= 120.0, "il soigne et fait courir")
	assert_false(cubano.is_unlocked(), "pas avant les livraisons")
	GameState.flags["mission_pilar_1"] = true
	assert_true(cubano.is_unlocked(), "puis en vente")


func test_deliveries_go_cold_with_time() -> void:
	var data := _data(&"pilar_1")
	var deliveries := 0
	for s: Variant in data.steps:
		if s is StepGoTo and (s as StepGoTo).cool_time > 0.0:
			deliveries += 1
			assert_eq((s as StepGoTo).vehicle, &"scooter", "en scooter")
			assert_true((s as StepGoTo).min_health > 0.0, "les bosses comptent aussi")
	assert_eq(deliveries, 3, "trois livraisons chaudes")
	var missions := _missions()
	_start(missions, &"pilar_1")
	var scooter := missions.run.vehicle(&"scooter")
	assert_true(scooter != null and scooter.data.two_wheels(), "le scooter de Doña Pilar")
	scooter.freeze = true
	_world.player.enter_vehicle(scooter)
	await physics_frames(3)
	assert_eq(missions.run.step, 1, "en route vers la Mairie")
	var step := missions.run.current() as StepGoTo
	assert_almost(step.cargo(missions.run), 1.0, 0.05, "plat chaud au départ")
	missions.run.elapsed += step.cool_time * 0.5
	assert_almost(step.cargo(missions.run), 0.5, 0.05, "tiède à mi-chemin")
	assert_true(step.objective(missions.run).contains("Plat chaud"), "la jauge s'affiche")
	await physics_frames(2)
	assert_false(missions.run.failed, "encore mangeable")
	missions.run.elapsed += step.cool_time
	await physics_frames(2)
	assert_true(missions.run.failed, "froid : raté")
	assert_true(missions.run.fail_reason.contains("froid"), "le client se plaint")
	missions.abandon()


# --- Le présentateur ---------------------------------------------------------------

func test_jogger_runs_the_promenade_and_flees() -> void:
	var map := _map()
	var promenade: PackedVector3Array = map.beach["promenade"]
	assert_true(promenade.size() > 20, "une promenade")
	var j := Jogger.create(map, promenade, promenade.size() * 0.5, 7)
	add_node(j)
	var start := j.position
	var far := start + Vector3(0, 0, 200)
	for i in 60:
		j.advance(1.0 / 60.0, far)
	assert_eq(j.state, Jogger.State.JOG, "elle est loin : il trottine")
	var jogged := j.position.distance_to(start)
	assert_between(jogged, 2.0, 4.0, "à petites foulées (%.1f m en 1 s)" % jogged)
	var her := j.position + Vector3(10, 0, 0)
	j.advance(1.0 / 60.0, her)
	assert_eq(j.state, Jogger.State.FLEE, "il la reconnaît et file")
	var before := j.position
	for i in 60:
		j.advance(1.0 / 60.0, her)
	assert_true(j.position.distance_to(her) > before.distance_to(her), "à l'opposé d'elle")
	assert_true(j.position.distance_to(before) > 5.0, "en sprint")
	for i in 60 * 7:
		j.advance(1.0 / 60.0, far)
	assert_true(j.state == Jogger.State.PANT or j.state == Jogger.State.JOG, "puis il s'essouffle")
	var p := j.position
	var nearest := INF
	for q in promenade:
		nearest = minf(nearest, Vector2(q.x - p.x, q.z - p.z).length())
	assert_true(nearest < 30.0, "toujours sur la promenade")


func test_jogger_shot_ends_the_contract() -> void:
	var missions := _missions()
	_start(missions, &"notaire_1")
	await physics_frames(2)
	var step := missions.run.current() as StepJogger
	assert_true(step != null, "l'étape du présentateur")
	var j := step.jogger(missions.run)
	assert_true(j != null and j.is_in_group(Combat.TARGET_GROUP), "Rick Sueur, une cible")
	var promenade: PackedVector3Array = _world.map.beach["promenade"]
	var plage: Vector3 = _world.map.landmark("Grande Plage")["position"]
	var nearest := INF
	for q in promenade:
		nearest = minf(nearest, Vector2(q.x - plage.x, q.z - plage.z).length())
	assert_true(Vector2(j.position.x - plage.x, j.position.z - plage.z).length() <= nearest + 1.0, "parti de la Grande Plage")
	var pistol := WeaponCatalog.find(&"pistolet")
	assert_false(j.take_hit(pistol.damage, j.position + Vector3(5, 0, 0), Vector3.RIGHT, pistol), "une balle ne suffit pas")
	assert_eq(j.state, Jogger.State.FLEE, "blessé, il file")
	for i in 5:
		j.take_hit(pistol.damage, j.position + Vector3(5, 0, 0), Vector3.RIGHT, pistol)
	assert_true(j.is_dead(), "abattu")
	await physics_frames(3)
	assert_true(missions.run.step >= 1, "contrat rempli : retour chez le Notaire")
	missions.abandon()


func test_jogger_gets_away_after_the_time_limit() -> void:
	var missions := _missions()
	_start(missions, &"notaire_1")
	await physics_frames(2)
	missions.run.elapsed += 1000.0
	await physics_frames(2)
	assert_true(missions.run.failed, "trop tard")
	assert_true(missions.run.fail_reason.contains("footing"), "il a fini son footing")
	missions.abandon()


# --- L'hélicoptère du promoteur ------------------------------------------------------

func test_heli_hit_takes_the_hospital_pad() -> void:
	var map := _map()
	var pad := StepHeliHit.pad_of(map, &"hopital")
	assert_false(pad.is_empty(), "une hélistation sur l'hôpital")
	var missions := _missions()
	var spots := AircraftSpots.new()
	spots.map = map
	add_node(spots)
	_world.aircraft_spots = spots
	var index := -1
	for i in spots.spots.size():
		if (spots.spots[i]["position"] as Vector3).distance_to(pad["position"]) < 6.0:
			index = i
	assert_true(index >= 0 and spots.crafts[index] != null, "un hélicoptère garé sur le toit")
	_start(missions, &"notaire_2")
	await physics_frames(2)
	var step := missions.run.current() as StepHeliHit
	assert_true(step != null, "l'étape de l'hélicoptère")
	assert_eq(spots.crafts[index], null, "l'hélicoptère garé laisse la place")
	var heli := step.heli(missions.run)
	assert_true(heli != null and heli.position.distance_to(Helipads.heli_transform(pad).origin) < 0.5, "le promoteur sur l'aire")
	spots.refresh(index, Vector3(5000, 0, 5000))
	assert_eq(spots.crafts[index], null, "rien ne revient sur l'aire tant qu'il y est")
	missions.abandon()
	await physics_frames(2)
	spots.refresh(index, Vector3(5000, 0, 5000))
	assert_true(spots.crafts[index] != null, "puis l'hélicoptère garé revient")


func test_promoter_takes_off_and_escapes() -> void:
	var map := _map()
	var pad := StepHeliHit.pad_of(map, &"hopital")
	var at := Helipads.heli_transform(pad)
	var h := PromoterHeli.create("colibri", map, at, at.origin + Vector3(0, 0, 800))
	add_node(h)
	var far := at.origin + Vector3(300, 0, 0)
	h.advance(0.1, far)
	assert_eq(h.state, PromoterHeli.State.WAIT, "il attend ses facettes")
	assert_false(h.is_airborne(), "posé")
	h.advance(0.1, at.origin + Vector3(20, 0, 0))
	assert_eq(h.state, PromoterHeli.State.CLIMB, "elle approche : il décolle")
	for i in 60 * 10:
		h.advance(1.0 / 60.0, far)
	assert_eq(h.state, PromoterHeli.State.FLEE, "puis il file")
	assert_true(h.position.y > at.origin.y + PromoterHeli.CRUISE - 1.0, "en altitude")
	assert_true(h.is_airborne(), "une cible en l'air")
	for i in 60 * 40:
		h.advance(1.0 / 60.0, far)
	assert_true(h.escaped(), "trop loin : envolé")


func test_promoter_waits_then_leaves_anyway() -> void:
	var map := _map()
	var at := Helipads.heli_transform(StepHeliHit.pad_of(map, &"hopital"))
	var h := PromoterHeli.create("colibri", map, at, at.origin + Vector3(0, 0, 800))
	add_node(h)
	for i in 60 * 80:
		h.advance(1.0 / 60.0, at.origin + Vector3(400, 0, 0))
	assert_true(h.is_flying(), "au bout d'un moment, il part sans elle")


func test_promoter_shot_down_crashes() -> void:
	var map := _map()
	var at := Helipads.heli_transform(StepHeliHit.pad_of(map, &"hopital"))
	var h := PromoterHeli.create("colibri", map, at, at.origin + Vector3(0, 0, 800))
	add_node(h)
	var down := [false]
	h.shot_down.connect(func() -> void: down[0] = true)
	var rifle := WeaponCatalog.find(&"pistolet")
	h.take_hit(rifle.damage, at.origin, Vector3.UP, rifle)
	assert_true(h.state == PromoterHeli.State.CLIMB, "une balle : il décolle en catastrophe")
	for i in 60 * 3:
		h.advance(1.0 / 60.0, at.origin)
	var shots := 0
	while not h.is_down() and shots < 100:
		h.take_hit(rifle.damage, at.origin, Vector3.UP, rifle)
		shots += 1
	assert_true(h.is_down() and down[0], "abattu (%d balles)" % shots)
	assert_true(shots >= 3, "il encaisse un peu")
	assert_false(h.is_target_valid(), "plus une cible")
	for i in 60 * 8:
		h.advance(1.0 / 60.0, at.origin)
	assert_eq(h.state, PromoterHeli.State.WRECK, "écrasé")
	assert_false(h.escaped(), "il ne s'en tire pas")
	for e in h.get_tree().get_nodes_in_group(ScorchMarks.GROUP):
		e.free()


func test_heli_contract_done_when_shot_down() -> void:
	var missions := _missions()
	_start(missions, &"notaire_2")
	await physics_frames(2)
	var step := missions.run.current() as StepHeliHit
	var heli := step.heli(missions.run)
	assert_true(step.objective(missions.run).contains("attend"), "il attend sur le toit")
	heli.take_hit(1000.0, heli.position, Vector3.UP, null)
	await physics_frames(2)
	assert_true(missions.run.step >= 1, "contrat rempli")
	missions.abandon()
	for e in _world.player.get_tree().get_nodes_in_group(ScorchMarks.GROUP):
		e.free()


# --- Le critique ---------------------------------------------------------------------

func test_critic_dinner_route() -> void:
	var data := _data(&"notaire_3")
	var steal := data.steps[0] as StepSteal
	assert_eq(steal.tag, &"traiteur", "la camionnette du traiteur")
	var places: Array[String] = []
	for s: Variant in data.steps:
		if s is StepGoTo:
			places.append((s as StepGoTo).place)
	assert_true(places.has("Hôpital"), "un détour par la pharmacie")
	assert_true(places.has("golf:club"), "livré au club-house")
	assert_true(MissionRun.golf_spot(_map(), "club") != Vector3.INF, "le club-house existe")
	var dinner: StepGoTo = null
	for s: Variant in data.steps:
		if s is StepGoTo and (s as StepGoTo).place == "golf:club":
			dinner = s
	assert_true(dinner.time_limit > 0.0 and dinner.leave_vehicle, "avant que le soufflé retombe, et on descend")
	assert_true(dinner.arrival_toast.contains("Fourchette"), "le critique s'effondre")


# --- Les bornes ----------------------------------------------------------------------

func test_invaders_shoot_gulls_and_waves() -> void:
	var g := InvadersGame.new(42)
	assert_eq(g.left_count(), InvadersGame.COLS * InvadersGame.ROWS, "l'escadrille au complet")
	# Sous une mouette du bas : tir, et la mouette tombe.
	var target := g.gull_position((InvadersGame.ROWS - 1) * InvadersGame.COLS + 3)
	g.player_x = target.x
	g.step(0.01, 0.0, true)
	assert_eq(g.shots.size(), 1, "un churro part")
	for i in 60:
		g.step(1.0 / 60.0, 0.0, false)
	assert_true(g.left_count() < InvadersGame.COLS * InvadersGame.ROWS, "une mouette touchée")
	assert_true(g.score > 0, "des points")
	# Toutes abattues : nouvelle vague, plus rapide.
	var slow := g.fleet_speed()
	g.alive.fill(0)
	g.step(0.01, 0.0, false)
	assert_eq(g.wave, 2, "vague suivante")
	assert_eq(g.left_count(), InvadersGame.COLS * InvadersGame.ROWS, "une nouvelle escadrille")
	assert_true(g.fleet_speed() > slow * 0.9, "pas plus lente")
	# Le canon reste dans l'écran.
	for i in 200:
		g.step(1.0 / 60.0, -1.0, false)
	assert_almost(g.player_x, InvadersGame.PLAYER_HALF, 0.001, "bloqué au bord")


func test_invaders_droppings_cost_lives() -> void:
	var g := InvadersGame.new(7)
	g.drops.append(Vector2(g.player_x, InvadersGame.PLAYER_Y - 0.05))
	for i in 30:
		g.step(1.0 / 60.0, 0.0, false)
	assert_eq(g.lives, InvadersGame.LIVES - 1, "une fiente sur le canon")
	g.drops.append(Vector2(g.player_x, InvadersGame.PLAYER_Y - 0.02))
	g.step(1.0 / 60.0, 0.0, false)
	assert_eq(g.lives, InvadersGame.LIVES - 1, "invincible un instant")
	# Les mouettes qui touchent le sol : fini.
	var h := InvadersGame.new(3)
	h.fleet.y = InvadersGame.GROUND
	h.step(0.01, 0.0, false)
	assert_true(h.over, "les mouettes ont gagné")
	# Partie jouée au hasard : elle finit, sans planter.
	var r := InvadersGame.new(11)
	var t := 0
	while not r.over and t < 60 * 600:
		r.step(1.0 / 60.0, sin(t * 0.03), t % 20 == 0)
		t += 1
	assert_true(r.over, "une partie finit toujours (%d s)" % (t / 60))


func test_racer_dodges_and_crashes() -> void:
	var g := RacerGame.new(5)
	assert_eq(g.lane, 1, "au milieu")
	g.steer(-1)
	g.steer(-1)
	assert_eq(g.lane, 0, "pas plus à gauche que la voie de gauche")
	g.steer(1)
	for i in 30:
		g.step(1.0 / 60.0)
	assert_almost(g.x, 1.0, 0.01, "coup de volant fini")
	# Une voiture en face sur sa voie : choc.
	g.things.append({"lane": 1, "y": RacerGame.PLAYER_Y - 0.2, "peso": false, "tint": 0})
	g.things.append({"lane": 0, "y": RacerGame.PLAYER_Y - 0.2, "peso": true, "tint": 0})
	g.steer(-1)
	for i in 30:
		g.step(1.0 / 60.0)
	assert_false(g.over, "évitée")
	assert_eq(g.pesos, 1, "et un peso ramassé au passage")
	g.things.append({"lane": 0, "y": RacerGame.PLAYER_Y - 0.1, "peso": false, "tint": 1})
	for i in 30:
		g.step(1.0 / 60.0)
	assert_true(g.over, "boum")
	assert_true(g.score() >= RacerGame.PESO_POINTS, "le score compte les pesos")
	# Chaque rangée laisse une voie libre.
	var r := RacerGame.new(9)
	r.speed = RacerGame.MAX_SPEED
	for i in 200:
		r._spawn_row()
		var taken := {}
		for t in r.things:
			if not t["peso"] and is_equal_approx(float(t["y"]), -RacerGame.CAR_LENGTH):
				taken[t["lane"]] = true
		assert_true(taken.size() < RacerGame.LANES, "toujours un trou")
		r.things.clear()


func test_arcade_records_and_counter() -> void:
	GameState.new_game()
	assert_eq(ArcadePanel.record(&"mouettes"), 0, "pas de record au début")
	assert_true(ArcadePanel.submit(&"mouettes", 450), "premier record")
	assert_false(ArcadePanel.submit(&"mouettes", 300), "moins bien : rien")
	assert_eq(int(GameState.flags["record_arcade_mouettes"]), 450, "gardé dans la sauvegarde")
	var arcade: BusinessData = null
	for b in Businesses.data_list():
		if b.id == Businesses.ARCADE:
			arcade = b
	assert_true(arcade != null, "l'Arcade Galaxia")
	assert_false(Businesses.hint_for(arcade) == Businesses.ARCADE_HINT, "pas à elle : on l'achète")
	GameState.flags[Businesses.FLAG] = {"arcade": {"caisse": 0, "jour": GameState.day}}
	assert_eq(Businesses.hint_for(arcade), Businesses.ARCADE_HINT, "à elle, caisse vide : les bornes")
	Businesses._records()["arcade"]["caisse"] = 300
	assert_true(Businesses.hint_for(arcade).contains("caisse"), "la caisse d'abord")
	Businesses._records()["arcade"]["caisse"] = 0
	var panel := ArcadePanel.new()
	add_node(panel)
	var tree := panel.get_tree()
	panel.open()
	assert_true(tree.paused and panel.visible, "le jeu en pause devant la borne")
	panel.start(&"racer")
	assert_true(panel.racer != null, "Tío Racer lancé")
	panel.racer.distance = 100.0
	panel.racer.over = true
	panel._process(0.1)
	assert_eq(ArcadePanel.record(&"racer"), 1000, "le record s'enregistre en fin de partie")
	assert_true(panel.new_record, "« NOUVEAU RECORD ! »")
	panel.close()
	assert_false(tree.paused, "et le jeu repart")
