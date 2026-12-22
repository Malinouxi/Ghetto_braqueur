extends TestSuite
## Acte 4 (1/6) : le casino *Le Flamant Rose* (bâtiment, salle, décapotable
## d'Enzo), la roulette, et la mission « Le rendez-vous ».

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld


func cleanup() -> void:
	tree.paused = false
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	SaveGame.erase()
	GameState.new_game()
	super()


## Un monde réduit avec circulation, le casino, et « Le rendez-vous » lancé,
## rendu à l'étape `step`.
func _start_date(step: int) -> MissionRun:
	GameState.new_game()
	var map := IslandTests._map()
	_world = IslandWorld.new()
	_world.map = map
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	_world.player.process_mode = Node.PROCESS_MODE_DISABLED
	_world.gps = Gps.new()
	_world.gps.map = map
	_world.gps.tracked = _world.actor_position
	add_node(_world.gps)
	_world.parked_cars = ParkedCars.new()
	_world.parked_cars.map = map
	_world.parked_cars.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(_world.parked_cars)
	var traffic := Traffic.new()
	traffic.map = map
	add_node(traffic)
	traffic.set_process(false)
	var peds := Pedestrians.new()
	peds.map = map
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	traffic.pedestrians = peds
	_world.traffic = traffic
	_world.pedestrians = peds
	_world.is_ready = true
	_casino()
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	_world.player.global_position = Casino.current.spot("entree") + Vector3(0, 0.1, 0)
	var full: MissionData = load("res://data/missions/enzo_1.tres")
	var data := full.duplicate() as MissionData
	data.steps = full.steps.slice(step)
	data.intro = PackedStringArray()
	missions.start(data)
	return missions.run


func _hush() -> void:
	for i in 40:
		Missions.current.skip_line()


func _service() -> IslandMap.Service:
	for svc in IslandTests._map().services:
		if svc.kind == LandmarkModel.CASINO:
			return svc
	return null


func _casino() -> Casino:
	var c := Casino.new()
	c.setup(IslandTests._map())
	add_node(c)
	return c


# --- Le bâtiment ----------------------------------------------------------------------

func test_casino_stands_in_les_hauts() -> void:
	var map := IslandTests._map()
	var svc := _service()
	assert_true(svc != null, "le casino a trouvé sa place")
	if svc == null:
		return
	assert_eq(map.zone_at(svc.position.x, svc.position.z).id, &"riche", "dans Les Hauts")
	assert_false(map.landmark("Casino Le Flamant Rose").is_empty(), "un lieu de la carte")
	assert_eq(map.services[map.services.size() - 1].kind, LandmarkModel.CASINO, "ajouté en dernier : rien ne bouge avant lui")


func test_hall_has_a_floor_and_free_spots() -> void:
	var map := IslandTests._map()
	var svc := _service()
	var spots := {"roulette": CasinoModel.ROULETTE_SPOT, "table": CasinoModel.dinner_spot(), "porte": Vector3(0, 0, LandmarkModel.facade_z(LandmarkModel.CASINO))}
	for id: String in spots:
		var p: Vector3 = svc.transform() * (spots[id] as Vector3)
		assert_true(absf(map.ground_at(p.x, p.z) - p.y) < 0.1, "%s : au niveau du plancher" % id)
	# Les solides de la salle ne couvrent ni les places, ni l'allée centrale.
	var model := LandmarkModel.build(LandmarkModel.CASINO, svc.foundation)
	var free: Array[Vector3] = []
	free.assign(spots.values())
	for z in range(-12, 15):
		free.append(Vector3(0.0, 0.0, z))
	for point: Array in CasinoModel.points():
		free.append(point[0])
	for shape: Array in model["shapes"]:
		var box := _box_of(shape)
		for p in free:
			var chest := p + Vector3(0, 1.0, 0)
			assert_false(box.grow(0.12).has_point(chest), "libre en %s (boîte %s)" % [p, box])


static func _box_of(shape: Array) -> AABB:
	var size := Vector3.ZERO
	var center := Vector3.ZERO
	for part: Variant in shape:
		if part is Vector3:
			if size == Vector3.ZERO:
				size = part
			else:
				center = part
		elif part is BoxShape3D:
			size = (part as BoxShape3D).size
		elif part is Transform3D:
			center = (part as Transform3D).origin
	return AABB(center - size * 0.5, size)


func test_hall_is_peopled() -> void:
	var found := {}
	for p in IslandTests._map().scenario_points:
		if p.kind == &"croupier" or p.kind == &"joueur":
			found[p.kind] = int(found.get(p.kind, 0)) + 1
			assert_true(p.indoor, "dans la salle, pas sur le trottoir")
	assert_true(int(found.get(&"croupier", 0)) >= 3, "des croupiers")
	assert_true(int(found.get(&"joueur", 0)) >= 4, "des joueurs")


func test_enzo_car_waits_and_comes_back() -> void:
	var c := _casino()
	assert_true(is_instance_valid(c.enzo_car), "la décapotable attend dans la cour")
	assert_eq(c.enzo_car.data.display_name, "Fantasía Rosa")
	assert_true(IslandTests._map().road_clearance_at(c.car_xf().origin.x, c.car_xf().origin.z).x > 2.5, "ni sur la rue ni sur le trottoir")
	assert_false(c.car_missing())
	c.take_car()
	assert_true(c.car_missing(), "il est parti avec")
	c._park_car()
	assert_false(c.car_missing(), "une autre la remplace")


# --- La roulette ----------------------------------------------------------------------

func test_wheel_is_a_real_one() -> void:
	var seen := {}
	for n in RouletteGame.WHEEL:
		seen[n] = true
	assert_eq(seen.size(), 37, "0 à 36, chacun une fois")
	assert_eq(RouletteGame.WHEEL.size(), 37)
	assert_eq(RouletteGame.REDS.size(), 18, "18 rouges, 18 noirs")


func test_bets_win_and_lose() -> void:
	for id: StringName in RouletteGame.BETS:
		var hits := 0
		for n in 37:
			hits += int(RouletteGame.wins(id, n))
		assert_eq(hits, 12 if RouletteGame.payout_of(id) == 2 else 18, "%s : bon nombre de cases" % id)
		assert_false(RouletteGame.wins(id, 0), "le zéro est pour la maison")
	assert_true(RouletteGame.wins(&"n0", 0) and RouletteGame.wins(&"n17", 17) and not RouletteGame.wins(&"n17", 18))
	assert_eq(RouletteGame.payout_of(&"n17"), 35)
	for bad: StringName in [&"n37", &"n-1", &"nx", &"", &"bleu"]:
		assert_false(RouletteGame.is_bet(bad), "%s n'est pas une mise" % bad)


func test_money_moves_and_daily_cap() -> void:
	GameState.money = 2000
	assert_true(RouletteGame.place(&"rouge", 100))
	assert_eq(GameState.money, 1900, "mise payée d'avance")
	assert_eq(RouletteGame.settle(&"rouge", 100, 2), 0, "noir : perdu")
	assert_eq(RouletteGame.net_today(), -100)
	RouletteGame.place(&"noir", 100)
	assert_eq(RouletteGame.settle(&"noir", 100, 2), 200)
	assert_eq(GameState.money, 2000)
	# Un plein à 1 000 $ : 35 000 en théorie, la maison s'arrête au plafond.
	RouletteGame.place(&"n7", 1000)
	RouletteGame.settle(&"n7", 1000, 7)
	assert_eq(RouletteGame.net_today(), RouletteGame.DAILY_CAP, "gain net plafonné")
	assert_false(RouletteGame.refusal(&"rouge", 10).is_empty(), "plafond atteint : on ne joue plus")
	GameState.day += 1
	assert_eq(RouletteGame.net_today(), 0, "demain est un autre jour")
	assert_true(RouletteGame.refusal(&"rouge", 10).is_empty())
	GameState.money = 5
	assert_false(RouletteGame.place(&"rouge", 10), "pas assez d'argent")
	assert_eq(GameState.money, 5)


func test_panel_plays_a_round() -> void:
	GameState.money = 500
	var panel := RoulettePanel.new()
	add_node(panel)
	panel.open()
	assert_true(panel.visible and tree.paused, "la rue attend")
	panel.choose(&"rouge")
	panel.choose_stake(100)
	panel.spin()
	assert_true(panel.drawn >= 0 and GameState.money == 400, "lancé, mise payée")
	panel.spin()
	assert_eq(GameState.money, 400, "une seule mise à la fois")
	panel.choose(&"noir")
	panel.drawn = 3
	panel.close()
	assert_eq(GameState.money, 600, "partie avant la fin : le rouge misé est payé quand même")
	assert_false(tree.paused)


func test_wanted_cannot_play() -> void:
	GameState.wanted._set_stars(2)
	assert_eq(Casino.play(), Casino.WANTED_LINE)


# --- Le rendez-vous -------------------------------------------------------------------

func test_mission_is_wired() -> void:
	var data: MissionData = load("res://data/missions/enzo_1.tres")
	assert_true(data.requires.has(&"chucho_7"), "après l'acte 3")
	assert_eq(data.steps.size(), 4)
	assert_true(MissionCatalog.GIVERS.has(&"enzo"))
	var duel := data.steps[1] as StepDuel
	var map := IslandTests._map()
	var course := duel.build_course(map)
	var length := StepDuel.length_of(course)
	assert_true(length > 800.0 and length < 1800.0, "parcours de %d m" % length)
	var corniche := 0
	for p in course:
		assert_true(map.road_clearance_at(p.x, p.z).x < 1.0, "porte sur la route en %s" % p)
		corniche += int(p.x > 1090.0)
	assert_true(corniche >= 2, "ça passe par la Corniche")
	var svc := _service()
	assert_true(course[0].distance_to(svc.position) < 110.0, "départ tout près du casino")
	assert_true(duel.time_limit > length / 11.0, "le chrono laisse de la marge")


func test_suitor_lets_her_win() -> void:
	var car := SuitorCar.new()
	var line: Array[Vector3] = [Vector3.ZERO, Vector3(0, 0, -500), Vector3(0, 0, -1000)]
	car.gates = line
	car.total = 1000.0
	car.racing = true
	car.gate = 1
	car.vehicle = Vehicle.create(load(Casino.CAR) as VehicleData)
	add_node(car.vehicle)
	car.vehicle.global_position = Vector3(0, 0, -300)
	assert_true(car.max_speed() > 10.0, "au début, il roule")
	car.gate = 2
	car.vehicle.global_position = Vector3(0, 0, -700)
	car.heroine_progress = 400.0
	assert_true(car.is_crawling() and car.max_speed() <= SuitorCar.CRAWL, "en tête à la fin : il « tombe en panne »")
	car.heroine_progress = 760.0
	assert_false(car.is_crawling(), "doublé : il repart, derrière")
	assert_false(car.can_be_carjacked())
	car.vehicle = null


func test_dinner() -> void:
	var run := _start_date(0)
	await physics_frames(2)
	var step := run.current() as StepDinner
	assert_true(step.guest(run) != null, "Enzo est à table")
	assert_false(Missions.current.giver(&"enzo").visible, "il n'est plus devant la porte")
	await physics_frames(5)
	assert_true(run.current() == step, "elle est encore dehors")
	_world.player.global_position = run.resolve("casino:table")
	await physics_frames(2)
	assert_true(Missions.current.is_talking(), "le dîner commence")
	_hush()
	await physics_frames(3)
	assert_true(run.current() is StepDuel, "au tour de la course")


func test_duel_she_wins() -> void:
	var run := _start_date(1)
	await physics_frames(2)
	var step := run.current() as StepDuel
	var rival := step.rival_car(run)
	assert_true(rival != null and is_instance_valid(rival.vehicle), "sa décapotable est sur la ligne")
	var loan := run.vehicle(&"voiture")
	assert_true(loan != null, "une voiture prêtée")
	assert_true(loan.global_position.distance_to(rival.vehicle.global_position) > 3.0, "côte à côte, sans se toucher")
	assert_eq(step.phase(run), StepDuel.Phase.GRID, "à pied : on attend")
	_world.player.enter_vehicle(loan)
	await physics_frames(10)
	assert_eq(step.phase(run), StepDuel.Phase.COUNTDOWN, "au volant sur la ligne : compte à rebours")
	await physics_frames(200)
	assert_eq(step.phase(run), StepDuel.Phase.RACING, "parti")
	assert_true(rival.racing)
	var points := step.course(run)
	for i in range(1, points.size()):
		assert_eq(step.gate(run), i, "porte %d" % i)
		loan.global_position = points[i] + Vector3.UP * 0.5
		loan.linear_velocity = Vector3.ZERO
		loan.forget_impacts()
		await physics_frames(3)
	assert_true(run.current() is StepPaparazzo, "gagné : le paparazzi")
	assert_true(rival.vehicle == null or not rival.vehicle.has_meta(&"mission"), "Enzo repart")


func test_duel_lost_if_he_arrives_first() -> void:
	var run := _start_date(1)
	await physics_frames(2)
	var step := run.current() as StepDuel
	var rival := step.rival_car(run)
	_world.player.enter_vehicle(run.vehicle(&"voiture"))
	await physics_frames(200)
	assert_eq(step.phase(run), StepDuel.Phase.RACING)
	rival.racing = false
	await physics_frames(2)
	assert_eq(run.fail_reason, step.beaten_text)


func test_paparazzo_caught_on_foot() -> void:
	var run := _start_date(2)
	await physics_frames(2)
	var step := run.current() as StepPaparazzo
	var car := step.car(run)
	assert_true(car != null and car.vehicle.data.two_wheels(), "à scooter")
	await physics_frames(3)
	car._leave_car(_world.player.global_position, true)
	await physics_frames(2)
	assert_eq(step.phase(run), StepMark.Phase.ON_FOOT, "tombé, il court")
	var ped := step.runner(run)
	_world.player.global_position = ped.global_position + Vector3(1.0, 0, 0)
	await physics_frames(3)
	assert_true(run.current() is StepGoTo, "il a donné la pellicule")
	assert_true(ped.alive, "sans une égratignure")


func test_film_burns_with_the_scooter() -> void:
	var run := _start_date(2)
	await physics_frames(2)
	var step := run.current() as StepPaparazzo
	step.car(run).vehicle.exploded = true
	await physics_frames(2)
	assert_eq(run.fail_reason, step.burnt_text)


func test_enzo_gets_unstuck() -> void:
	var run := _start_date(1)
	await physics_frames(2)
	var step := run.current() as StepDuel
	var rival := step.rival_car(run)
	_world.player.enter_vehicle(run.vehicle(&"voiture"))
	await physics_frames(200)
	assert_true(rival.racing)
	var before := rival.vehicle.global_position
	rival._rescue()
	# À plat : sans sol dans ce monde réduit, il tombait.
	var moved := RacerCar._flat(rival.vehicle.global_position, before)
	assert_between(moved, 8.0, 40.0, "reposé un peu plus loin sur la route")
	var at := rival.vehicle.global_position
	assert_true(IslandTests._map().road_clearance_at(at.x, at.z).x < 0.0, "sur l'asphalte")
