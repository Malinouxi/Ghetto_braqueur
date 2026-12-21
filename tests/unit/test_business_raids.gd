extends TestSuite
## Les Affaires (2/6) : les Requins rackettent ses business. Heure tirée par
## jour, conditions (mission, étoiles, une fois par jour, caisse pleine),
## bipeur, mission sans seconde chance, victoire (prime, caisse intacte) et
## défaite (caisse vidée, néon éteint jusqu'au lendemain).

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld
var _pages: Array[String] = []


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	if EventBus.pager_message.is_connected(_on_page):
		EventBus.pager_message.disconnect(_on_page)
	_pages.clear()
	SaveGame.erase()
	GameState.new_game()
	super()


func _on_page(_number: String, text: String) -> void:
	_pages.append(text)


## Un monde réduit (comme test_missions) avec ses affaires.
func _setup() -> Businesses:
	GameState.new_game()
	var map := IslandTests._map()
	_world = IslandWorld.new()
	_world.map = map
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	_world.gps = Gps.new()
	_world.gps.map = map
	_world.gps.tracked = _world.actor_position
	add_node(_world.gps)
	_world.parked_cars = ParkedCars.new()
	_world.parked_cars.map = map
	_world.parked_cars.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(_world.parked_cars)
	_world.is_ready = true
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	var node := Businesses.new()
	node.setup(map)
	add_node(node)
	node.set_physics_process(false)
	EventBus.pager_message.connect(_on_page)
	return node


func _own(id: StringName, cash: int) -> BusinessData:
	Businesses._records()[String(id)] = {"jour": GameState.day, "caisse": cash}
	return Businesses.find(id)


## Un jour qui a un raid, et son heure.
func _raid_day() -> int:
	for day in range(2, 60):
		if Businesses.raid_hour(day) >= 0.0:
			return day
	return -1


func test_raid_hour_per_day() -> void:
	assert_eq(Businesses.raid_hour(1), -1.0, "jamais le premier jour")
	var with_raid := 0
	for day in range(2, 202):
		var h := Businesses.raid_hour(day)
		assert_eq(Businesses.raid_hour(day), h, "même tirage à chaque fois")
		if h >= 0.0:
			with_raid += 1
			assert_between(h, Businesses.RAID_HOURS.x, Businesses.RAID_HOURS.y, "dans la journée")
	assert_between(with_raid, 70, 130, "à peu près un jour sur deux")


func test_when_raids_happen() -> void:
	var node := _setup()
	var day := _raid_day()
	GameState.day = day
	var hour := Businesses.raid_hour(day)
	assert_false(node.raid_refusal(hour + 0.1).is_empty(), "rien à elle : pas de raid")
	var b := _own(&"arcade", 0)
	assert_eq(node.raid_refusal(hour + 0.1), "rien à prendre", "caisse vide : rien à prendre")
	Businesses._records()["arcade"]["caisse"] = 400
	assert_eq(node.raid_refusal(hour - 0.1), "pas l'heure")
	for i in 3:
		GameState.wanted.add_star(Vector3.ZERO)
	assert_eq(node.raid_refusal(hour + 0.1), "trop recherchée")
	GameState.wanted.clear(&"debug")
	GameState.day = day - 1 if Businesses.raid_hour(day - 1) < 0.0 else day
	if GameState.day != day:
		assert_eq(node.raid_refusal(23.0), "pas l'heure", "un jour sans raid")
	GameState.day = day
	assert_eq(node.raid_refusal(hour + 0.1), "", "c'est le moment")
	var target := node.try_raid(hour + 0.1)
	assert_eq(target, b, "l'arcade est visée")
	assert_eq(node.raid_target, &"arcade")
	assert_eq(_pages.size(), 1, "le bipeur sonne")
	assert_true(_pages[0].contains(b.display_name), "il dit où")
	var run := Missions.current.run
	assert_true(run != null and run.data.job == Businesses.RAID_JOB, "la mission du raid démarre")
	assert_false(run.data.retry, "sans seconde chance")
	assert_true(node.get_node_or_null("Gerant") != null, "le gérant, mains en l'air")
	var crew := run.crew(&"racket")
	assert_true(crew != null and crew.alive_count() >= Businesses.RAID_CREW.x, "la bande attend déjà devant")
	assert_false(run.data.start_banner, "pas de bandeau : le bipeur suffit")
	assert_eq(node.raid_refusal(hour + 0.1), "raid en cours")
	Missions.current.abandon()
	assert_eq(node.raid_refusal(hour + 0.2), "déjà un raid aujourd'hui", "un par jour")


## Le business visé : celui qui a le plus à prendre, le plus souvent.
func test_target_weighted_by_cash() -> void:
	var node := _setup()
	var day := _raid_day()
	_own(&"arcade", 10)
	_own(&"videoclub", 1800)
	GameState.day = day
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var videoclub := 0
	for i in 40:
		GameState.flags.erase(Businesses.RAID_FLAG)
		var t := node.try_raid(23.5, rng)
		if t and t.id == &"videoclub":
			videoclub += 1
		Missions.current.abandon()
		# Abandonné : caisse vidée, on la remplit pour le tour suivant.
		Businesses._records()["arcade"]["caisse"] = 10
		Businesses._records()["videoclub"]["caisse"] = 1800
	assert_true(videoclub >= 34, "le vidéo-club, presque toujours (%d / 40)" % videoclub)


func test_raid_mission_shape() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var b := Businesses.find(&"saturno")
	var data := Businesses.build_raid(b, 3000.0, rng)
	assert_eq(data.steps.size(), 2)
	var go := data.steps[0] as StepGoTo
	assert_true(go != null and go.place == "affaire:saturno", "y aller")
	assert_almost(go.time_limit, 3000.0 / Businesses.RAID_PACE + 40.0, 0.01, "loin : plus de temps")
	assert_almost(Businesses.build_raid(b, 100.0, rng).steps[0].time_limit, Businesses.RAID_TIME, 0.01, "près : trois minutes")
	var fight := data.steps[1] as StepEliminate
	assert_true(fight != null, "chasser la bande")
	assert_between(fight.count, Businesses.RAID_CREW.x, Businesses.RAID_CREW.y, "quatre à six")
	assert_eq(data.reward, Businesses.RAID_REWARD)


## Gagné : la bande à terre, la prime, la caisse intacte.
func test_raid_won() -> void:
	var node := _setup()
	var day := _raid_day()
	GameState.day = day
	var b := _own(&"videoclub", 600)
	var counter: Vector3 = node.counters[b.id]
	_world.player.global_position = counter + Vector3(0, 0.5, 0)
	assert_eq(node.try_raid(23.5), b)
	var missions := Missions.current
	assert_eq(missions.run.resolve("affaire:videoclub"), counter, "le lieu du raid : son comptoir")
	await physics_frames(3)
	assert_eq(missions.run.step, 1, "arrivée : la bande")
	var crew := missions.run.crew(&"racket")
	assert_true(crew != null and crew.alive_count() >= 4, "les Requins sont là")
	var money := GameState.money
	for g in crew.members:
		if g.alive:
			g.take_hit(1000.0, g.global_position + Vector3(0, 0, 3), Vector3(0, 0, -1), null)
	await physics_frames(3)
	assert_true(missions.run == null, "mission finie")
	assert_eq(GameState.money, money + Businesses.RAID_REWARD, "la prime")
	assert_eq(Businesses.cash_in(b.id), 600, "la caisse intacte")
	assert_false(Businesses.is_off(b.id), "le néon brille")
	assert_eq(node.raid_target, &"")
	await physics_frames(1)
	assert_true(node.get_node_or_null("Gerant") == null, "le gérant baisse les bras")


## Trop tard : pas de « Réessayer », la caisse est vidée, le néon éteint
## jusqu'au lendemain.
func test_raid_lost() -> void:
	var node := _setup()
	var day := _raid_day()
	GameState.day = day
	var b := _own(&"arcade", 800)
	var failed := [false]
	var on_failed := func(_reason: String) -> void: failed[0] = true
	EventBus.mission_failed.connect(on_failed)
	_world.player.global_position = Vector3(3000, 0, 3000)
	node.try_raid(23.5)
	var missions := Missions.current
	missions.run.elapsed = 10000.0
	missions.fail("Trop tard")
	await physics_frames(2)
	EventBus.mission_failed.disconnect(on_failed)
	assert_false(failed[0], "pas de panneau Réessayer")
	assert_true(missions.run == null, "la mission s'arrête")
	assert_eq(Businesses.cash_in(b.id), 0, "caisse vidée")
	assert_true(Businesses.is_off(b.id), "néon éteint")
	var label := node.get_node("Panneau_arcade") as Label3D
	assert_eq(label.modulate, Businesses.OFF_COLOR, "le panneau aussi")
	GameState.day = day + 1
	assert_false(Businesses.is_off(b.id), "le lendemain, rallumé")
	node._physics_process(2.0)
	assert_eq(label.modulate, Businesses.PINK, "le panneau suit")
	assert_eq(Businesses.cash_in(b.id), b.income, "et la caisse se remplit")


## Une mission ordinaire garde son panneau « Réessayer ».
func test_ordinary_missions_keep_retry() -> void:
	_setup()
	var data := MissionData.new()
	data.id = &"essai"
	var step := StepGoTo.new()
	step.point = Vector3(100, 0, 100)
	data.steps = [step]
	assert_true(data.retry, "par défaut")
	var failed := [false]
	var on_failed := func(_reason: String) -> void: failed[0] = true
	EventBus.mission_failed.connect(on_failed)
	Missions.current.start(data)
	Missions.current.fail("raté")
	await physics_frames(2)
	EventBus.mission_failed.disconnect(on_failed)
	assert_true(failed[0], "panneau Réessayer")
	assert_true(Missions.current.run != null, "la mission attend son choix")
