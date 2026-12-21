extends TestSuite
## Cabines (4/6) : Mamie Paulette et le Prophète du parking. Donneurs sur le
## trottoir, rouleau qui assomme, fusil de chasse, Molotov et flaque de feu,
## bétonnière, haie à raser, chat insolent, club de bridge, conserves au
## chrono, bûchers et lance-flammes prêté.

const IslandTests := preload("res://tests/unit/test_island.gd")
const CombatTests := preload("res://tests/unit/test_combat.gd")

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


func _place(at: Vector3) -> void:
	var p := _world.player
	if p.vehicle:
		p.vehicle.global_position = at
	else:
		p.global_position = at
	p.velocity = Vector3.ZERO


func _data(id: StringName) -> MissionData:
	for data in MissionCatalog.load_all():
		if data.id == id:
			return data
	return null


# --- Donneurs et missions ------------------------------------------------------------

func test_givers_stand_on_the_sidewalk() -> void:
	var missions := _missions()
	var map := _map()
	var grid := Collectibles.building_grid(map)
	for id: StringName in [&"paulette", &"prophete"]:
		var g := missions.giver(id)
		assert_true(g != null, "%s est placé" % id)
		var at := g.global_position
		var clear := map.road_clearance_at(at.x, at.z).x
		assert_between(clear, 0.2, 2.5, "%s : sur le trottoir (%.1f m de la chaussée)" % [id, clear])
		assert_false(Collectibles.in_building(map, at, 0.3, grid), "%s : pas dans un mur" % id)
	assert_eq(missions.available_for(&"paulette"), null, "Mamie attend qu'on ait fait ses preuves")
	GameState.flags["mission_chatarra_1"] = true
	missions._update_givers()
	assert_eq(missions.available_for(&"paulette").id, &"paulette_1", "puis elle propose la haie")
	GameState.flags["mission_chucho_3"] = true
	missions._update_givers()
	assert_eq(missions.available_for(&"prophete").id, &"prophete_1", "le Prophète, à la fin de l'acte 1")


func test_chains_and_rewards() -> void:
	var chain := {&"paulette_2": &"paulette_1", &"paulette_3": &"paulette_2", &"prophete_2": &"prophete_1", &"prophete_3": &"prophete_2"}
	for id: StringName in chain:
		assert_true(_data(id).requires.has(chain[id]), "%s après %s" % [id, chain[id]])
	var rewards := {&"paulette_1": &"rouleau", &"paulette_3": &"fusil_chasse", &"prophete_3": &"molotov"}
	for id: StringName in rewards:
		var given := false
		for s: Variant in _data(id).steps:
			if s is StepGive and (s as StepGive).weapon == rewards[id]:
				given = true
		assert_true(given, "%s : %s en récompense" % [id, rewards[id]])
		assert_eq(_data(id).act, 0, "%s : mission annexe" % id)
	var paco := ShopData.find(&"paco")
	var sold := {}
	for item in paco.items:
		sold[item.weapon] = item.unlock
	assert_eq(sold.get(&"fusil_chasse"), "mission_paulette_3", "Paco revend le fusil une fois gagné")
	assert_eq(sold.get(&"molotov"), "mission_prophete_3", "et les Molotov")


# --- Armes --------------------------------------------------------------------------

func test_rolling_pin_knocks_out_without_killing() -> void:
	var peds := Pedestrians.new()
	peds.map = _map()
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	var rng := RandomNumberGenerator.new()
	var at: Vector3 = _map().landmark("Centre-ville")["position"]
	var ped := peds._take(_map().zones[0], &"trottoir")
	ped.reset(CharacterLook.random(&"moyen", rng), at, 0.0)
	ped.state = Pedestrian.State.IDLE
	ped.timer = 100.0
	var pin := WeaponCatalog.find(&"rouleau")
	assert_true(pin.melee and pin.stun > 0.0, "le rouleau assomme")
	ped.health = 5.0
	var killed := ped.take_hit(pin.damage, at + Vector3(1, 0, 0), Vector3(-1, 0, 0), pin)
	assert_false(killed, "jamais tué, même à bout de forces")
	assert_true(ped.alive and ped.health >= 1.0, "il lui reste un point de vie")
	assert_true(ped.is_knocked_out(), "assommé")
	for i in 120:
		ped.step(1.0 / 60.0)
		if ped.state == Pedestrian.State.DOWN:
			break
	assert_eq(ped.state, Pedestrian.State.DOWN, "à terre")
	assert_almost(ped.timer, pin.stun, 0.1, "à terre pour la durée du coup")
	for i in int(60 * (pin.stun + 0.5)):
		ped.step(1.0 / 60.0)
	assert_true(ped.alive and ped.state != Pedestrian.State.DOWN, "il se relève")
	assert_false(ped.is_knocked_out(), "réveillé")
	var bat := WeaponCatalog.find(&"batte")
	ped.health = 5.0
	ped.state = Pedestrian.State.IDLE
	assert_true(ped.take_hit(bat.damage, at, Vector3(-1, 0, 0), bat), "la batte, elle, tue")


func test_hunting_rifle_two_shots_then_long_reload() -> void:
	var rifle := WeaponCatalog.find(&"fusil_chasse")
	var pump := WeaponCatalog.find(&"pompe")
	assert_eq(rifle.clip_size, 2, "deux coups")
	assert_true(rifle.reload_time > pump.reload_time, "recharge plus longue que le fusil à pompe")
	assert_true(rifle.damage * rifle.pellets > pump.damage * pump.pellets * 1.4, "beaucoup plus puissant")
	for id: StringName in [&"rouleau", &"fusil_chasse", &"molotov"]:
		assert_true(WeaponModel.mesh(id) != null, "%s : un modèle" % id)
		assert_true(WeaponCatalog.order_of(id) >= 0, "%s : au catalogue" % id)


func test_molotov_shatters_and_burns() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var by := Node3D.new()
	add_node(by)
	var target := CombatTests.FakeTarget.new()
	target.health = 1000.0
	add_node(target)
	target.add_to_group(Combat.TARGET_GROUP)
	target.global_position = Vector3(1.0, 0.0, -8.0)
	var pyre := Pyre.new()
	add_node(pyre)
	pyre.global_position = Vector3(-1.0, 0.0, -8.0)
	var far := CombatTests.FakeTarget.new()
	add_node(far)
	far.add_to_group(Combat.TARGET_GROUP)
	far.global_position = Vector3(0.0, 0.0, -20.0)
	await physics_frames(3)
	var w := WeaponCatalog.find(&"molotov")
	var from := Vector3(0, 1.4, 0)
	var v := Combat.throw_velocity(from, Vector3(0, 0, -8.0), Projectile.GRAVITY)
	var bottle := Projectile.launch(get_tree_root(), w, from, v, by)
	assert_eq(bottle.kind, &"molotov", "un cocktail en vol")
	await physics_frames(90)
	assert_false(is_instance_valid(bottle) and not bottle.exploded, "brisé en touchant")
	var pools := get_tree_root().get_tree().get_nodes_in_group(FirePool.GROUP)
	assert_eq(pools.size(), 1, "une flaque de feu")
	var pool := pools[0] as FirePool
	assert_true(Vector2(pool.global_position.x, pool.global_position.z + 8.0).length() < 2.5, "là où il est tombé")
	await physics_frames(30)
	var burning := false
	for c in target.get_children():
		burning = burning or c is Burning
	assert_true(burning, "la cible dans les flammes prend feu")
	assert_true(pyre.lit, "le bûcher s'allume")
	assert_true(far.hits.is_empty() and far.get_child_count() == 0, "loin des flammes : rien")
	pool.time_left = 0.05
	await physics_frames(5)
	assert_true(get_tree_root().get_tree().get_nodes_in_group(FirePool.GROUP).is_empty(), "le feu s'éteint")
	GameState.new_game()


func test_fire_pool_damages_cars_and_caps_its_count() -> void:
	var car := VehicleCatalog.instantiate(VehicleCatalog.load_all()[0])
	add_node(car)
	car.global_position = Vector3(0, 0.5, 0)
	car.freeze = true
	var pools: Array[FirePool] = []
	for i in FirePool.MAX_POOLS + 2:
		pools.append(FirePool.spawn(get_tree_root(), Vector3(i * 30.0, 0, 0), 3.0, null))
	await physics_frames(2)
	var alive := 0
	for p in pools:
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			alive += 1
	assert_true(alive <= FirePool.MAX_POOLS, "pas plus de %d flaques à la fois" % FirePool.MAX_POOLS)
	var pool := FirePool.spawn(get_tree_root(), Vector3.ZERO, 3.0, null)
	await physics_frames(1)
	var before := car.health
	pool.burn_around()
	assert_true(car.health < before, "la voiture dans le feu s'abîme")
	assert_true(pool.covers(Vector3(2.5, 0.5, 0)) and not pool.covers(Vector3(4.0, 0, 0)), "le disque de feu")
	for p in get_tree_root().get_tree().get_nodes_in_group(FirePool.GROUP):
		p.free()


func test_pyre_only_takes_fire() -> void:
	var pyre := Pyre.new()
	add_node(pyre)
	assert_true(pyre.is_in_group(Combat.TARGET_GROUP), "une cible")
	pyre.take_hit(30.0, Vector3.ZERO, Vector3.FORWARD, WeaponCatalog.find(&"pistolet"))
	assert_false(pyre.lit, "les balles n'y font rien")
	pyre.take_hit(10.0, Vector3.ZERO, Vector3.FORWARD, WeaponCatalog.find(&"lance_flammes"))
	assert_true(pyre.lit, "le lance-flammes l'allume")
	assert_false(pyre.can_take_hit() or pyre.is_target_valid(), "allumé : plus une cible")
	var other := Pyre.new()
	add_node(other)
	other.take_hit(50.0, Vector3.ZERO, Vector3.FORWARD, Explosion.blast_weapon())
	assert_true(other.lit, "une explosion aussi")


# --- Bétonnière ---------------------------------------------------------------------

func test_cement_mixer_turns() -> void:
	var data := VehicleCatalog.service("betonniere")
	assert_true(data != null and data.is_service(), "un véhicule des services")
	assert_false(data.is_emergency(), "sans sirène")
	var model := VehicleModel.build(data)
	add_node(model)
	var drum := model.get_node_or_null("Toupie") as MixerDrum
	assert_true(drum != null, "une toupie à part")
	var before := drum.basis
	drum._process(0.5)
	assert_false(drum.basis.is_equal_approx(before), "elle tourne")
	var pivot := VehicleModel.mixer_drum_pivot(data)
	assert_true(pivot.y + VehicleModel.MIXER_RADIUS < 4.2, "sous les ponts (%.1f m)" % (pivot.y + VehicleModel.MIXER_RADIUS))
	assert_true(absf(pivot.z) + VehicleModel.MIXER_LENGTH * 0.5 < data.body_size.z * 0.5 + 0.3, "sur le châssis")


# --- La haie -------------------------------------------------------------------------

func test_hedge_on_the_neighbours_sidewalk() -> void:
	var missions := _missions()
	var map := _map()
	var paulette := missions.giver(&"paulette").global_position
	var spots := StepSmash.hedge_spots(map, paulette, 12.0, 8)
	assert_true(spots.size() >= 4, "assez de haie à raser (%d)" % spots.size())
	var grid := Collectibles.building_grid(map)
	for xform: Transform3D in spots:
		var at := xform.origin
		assert_true(at.distance_to(paulette) > 10.0, "chez le voisin, pas chez elle")
		assert_true(at.distance_to(paulette) < 60.0, "le voisin d'à côté")
		assert_true(map.road_clearance_at(at.x, at.z).x > 0.3, "sur le trottoir, pas sur la chaussée")
		assert_false(Collectibles.in_building(map, at, 0.0, grid), "pas dans la maison")


func test_razing_the_hedge() -> void:
	var missions := _missions()
	_start(missions, &"paulette_1")
	assert_true(missions.is_running(), "« La haie » commence")
	var cart := missions.run.vehicle(&"tondeuse")
	assert_true(cart != null and cart.data.body_style == &"golfcart", "la voiturette de Mamie est là")
	var step := missions.run.current() as StepSmash
	var segments: Array = missions.run.vars["haie"]
	assert_true(segments.size() >= 4, "la haie est plantée")
	var car := VehicleCatalog.instantiate(VehicleCatalog.load_all()[0])
	add_node(car)
	car.freeze = true
	_world.player.enter_vehicle(car)
	var first := segments[0] as Node3D
	car.global_position = first.global_position + Vector3.UP * 0.5
	await physics_frames(2)
	assert_true(first.visible, "à l'arrêt, la haie résiste")
	car.freeze = false
	car.linear_velocity = Vector3(6, 0, 0)
	car.global_position = first.global_position + Vector3.UP * 0.5
	step.tick(missions.run, 1.0 / 60.0)
	assert_false(first.visible, "en roulant : en feuilles")
	for s: Variant in segments:
		(s as Node3D).visible = false
	car.freeze = true
	await physics_frames(3)
	assert_eq(missions.run.step, 1, "rasée : retour chez Mamie")
	_world.player.exit_vehicle()
	_place(missions.giver(&"paulette").talk_spot())
	await physics_frames(3)
	while missions.is_talking():
		missions.skip_line()
	await physics_frames(3)
	assert_true(_data(&"paulette_1").is_done(), "mission réussie")
	assert_true(GameState.arsenal.has(&"rouleau"), "le rouleau à pâtisserie")


# --- Le chat -----------------------------------------------------------------------

func test_cat_flees_tires_and_stays_out_of_walls() -> void:
	var map := _map()
	var start: Vector3 = _map().landmark("Quartier des Palmiers")["position"]
	var at := StepCatch.start_spot(map, start, 25.0)
	var grid := Collectibles.building_grid(map)
	var cat := AlleyCat.create(map, at, grid)
	add_node(cat)
	cat.advance(0.1, at + Vector3(40, 0, 0))
	assert_eq(cat.mode, AlleyCat.Mode.IDLE, "elle est loin : il attend")
	var her := at + Vector3(6, 0, 0)
	var rested := false
	var start_d := Vector2(cat.position.x - her.x, cat.position.z - her.z).length()
	for i in 60 * 12:
		# Elle le suit en courant (moins vite que lui).
		var to := Vector3(cat.position.x - her.x, 0, cat.position.z - her.z)
		if to.length() > 0.5:
			her += to.normalized() * 5.5 / 60.0
		cat.advance(1.0 / 60.0, her)
		rested = rested or cat.mode == AlleyCat.Mode.REST
		assert_false(Collectibles.in_building(map, cat.position, 0.0, grid), "jamais dans un mur")
		assert_true(map.is_land(cat.position.x, cat.position.z), "jamais à l'eau")
		assert_true(map.road_clearance_at(cat.position.x, cat.position.z).x <= AlleyCat.STREET + 0.3, "par les rues, pas dans les jardins")
	assert_true(rested, "il s'arrête pour la narguer")
	assert_true(cat.position.distance_to(cat.home) < AlleyCat.LEASH + 20.0, "il reste dans son quartier")
	assert_true(start_d > 3.0, "il partait de loin")


func test_catching_the_cat() -> void:
	var missions := _missions()
	_start(missions, &"paulette_2")
	var step := missions.run.current() as StepCatch
	assert_true(step != null, "« Le chat insolent » commence")
	var cat := step.cat(missions.run)
	assert_true(cat != null, "Général Moustache attend")
	var paulette := missions.giver(&"paulette").global_position
	assert_between(cat.position.distance_to(paulette), 20.0, 60.0, "pas loin de chez Mamie")
	cat.mode = AlleyCat.Mode.REST
	cat.timer = 5.0
	_place(cat.global_position + Vector3(0.6, 0, 0))
	await physics_frames(3)
	assert_eq(missions.run.step, 1, "attrapé : on rapporte le dentier")


func test_cat_escapes_when_too_slow() -> void:
	var missions := _missions()
	_start(missions, &"paulette_2")
	var step := missions.run.current() as StepCatch
	missions.run.elapsed += step.time_limit + 1.0
	await physics_frames(2)
	assert_true(missions.run.failed or not missions.is_running(), "trop lent : il s'enfuit")


# --- Le club de bridge ---------------------------------------------------------------

func test_bridge_club_cars_to_dent() -> void:
	var missions := _missions()
	_start(missions, &"paulette_3")
	var step := missions.run.current() as StepDestroy
	assert_true(step != null and step.vehicle_model != null, "des voitures précises")
	var cars: Array[Vehicle] = []
	for i in step.count:
		var v := missions.run.vehicle(StepDestroy.target_tag(i))
		assert_true(v != null, "voiture %d garée" % i)
		v.freeze = true
		cars.append(v)
	assert_eq(step.destroyed(missions.run), 0, "intactes au début")
	assert_true(step.target(missions.run) != Vector3.INF, "une flèche vers la plus proche")
	cars[0].damage(0.5)
	assert_eq(step.destroyed(missions.run), 1, "une cabossée")
	assert_true(step.objective(missions.run).contains("3"), "il en reste trois")
	for v in cars:
		v.damage(0.5)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "toutes cabossées : retour chez Mamie")


# --- Le Prophète ----------------------------------------------------------------------

func test_three_superettes_on_one_clock() -> void:
	var missions := _missions()
	var shops := Shops.new()
	shops.map = _world.map
	shops.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(shops)
	_world.shops = shops
	GameState.arsenal.give(&"pistolet", 30)
	_start(missions, &"prophete_1")
	var robbed: Array[ShopSite] = []
	for k in 3:
		var step := missions.run.current() as StepRob
		assert_true(step != null, "braquage %d" % (k + 1))
		var site := step.site(missions.run)
		assert_true(site != null and site.shop.id == &"super24", "une supérette Super 24")
		assert_false(robbed.has(site), "une autre à chaque fois")
		robbed.append(site)
		var left := step.time_left(missions.run)
		assert_true(left <= 300.0 and left > 300.0 - 60.0 * (k + 1), "un seul chrono pour les trois (%d s)" % int(left))
		assert_true(step.objective(missions.run).contains(":"), "le chrono s'affiche")
		missions.run.elapsed += 30.0
		site.holdup.start(80)
		site.holdup.cash = 80
		site._robbed()
		await physics_frames(2)
	assert_eq(missions.run.step, 3, "trois supérettes : retour au Prophète")
	GameState.wanted.clear(&"debug")


func test_superettes_too_slow() -> void:
	var missions := _missions()
	var shops := Shops.new()
	shops.map = _world.map
	shops.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(shops)
	_world.shops = shops
	_start(missions, &"prophete_1")
	missions.run.elapsed += 301.0
	await physics_frames(2)
	assert_true(missions.run.failed or not missions.is_running(), "5 minutes passées : raté")


func test_cement_mixer_delivery_is_timed() -> void:
	var missions := _missions()
	_start(missions, &"prophete_2")
	var mixer := missions.run.vehicle(&"toupie")
	assert_true(mixer != null and mixer.data.body_style == &"mixer", "une bétonnière au port")
	var port: Vector3 = _map().landmark("Port")["position"]
	assert_true(mixer.global_position.distance_to(port) < 150.0, "garée au port")
	mixer.freeze = true
	_world.player.enter_vehicle(mixer)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "volée : en route")
	var deliver := missions.run.current() as StepGoTo
	var prophete := missions.giver(&"prophete").global_position
	var d := mixer.global_position.distance_to(prophete)
	assert_true(deliver.time_limit > 0.0, "chronométré")
	# Allure d'un camion en ville, avec de la marge : faisable.
	assert_true(d / (40.0 / 3.6) < deliver.time_limit, "faisable (%d m en %d s)" % [int(d), int(deliver.time_limit)])


func test_signal_pyres_and_lent_flamethrower() -> void:
	var missions := _missions()
	assert_false(GameState.arsenal.has(&"lance_flammes"), "pas de lance-flammes")
	_start(missions, &"prophete_3")
	var step := missions.run.current() as StepIgnite
	assert_true(step != null, "« Le signe » commence")
	assert_true(GameState.arsenal.has(&"lance_flammes"), "le lance-flammes est prêté")
	assert_eq(GameState.arsenal.current, &"lance_flammes", "en main")
	var map := _map()
	var pyres: Array = missions.run.vars["buchers"]
	assert_eq(pyres.size(), 3, "trois bûchers")
	for p: Variant in pyres:
		var at := (p as Pyre).global_position
		assert_eq(map.surface_at(at.x, at.z), Surfaces.Type.SAND, "sur le sable")
		assert_between(map.coast_distance_at(at.x, at.z), 10.0, 60.0, "vers la mer, au sec")
	(pyres[0] as Pyre).light()
	(pyres[1] as Pyre).light()
	await physics_frames(2)
	assert_eq(missions.run.step, 0, "un bûcher éteint")
	(pyres[2] as Pyre).light()
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "le signe brûle")
	assert_false(GameState.arsenal.has(&"lance_flammes"), "le lance-flammes est rendu")


func test_lent_flamethrower_returned_on_abandon() -> void:
	var missions := _missions()
	GameState.arsenal.give(&"pistolet", 20)
	_start(missions, &"prophete_3")
	assert_true(GameState.arsenal.has(&"lance_flammes"), "prêté")
	missions.abandon()
	await physics_frames(2)
	assert_false(GameState.arsenal.has(&"lance_flammes"), "abandon : rendu")
	assert_eq(GameState.arsenal.current, &"pistolet", "son arme revient en main")


# --- Outils ---------------------------------------------------------------------------

func get_tree_root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _ground(center: Vector3) -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	ground.add_child(shape)
	add_node(ground)
	ground.global_position = center - Vector3(0, 0.5, 0)
