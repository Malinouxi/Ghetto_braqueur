extends TestSuite
## Courses de rue la nuit (Bitume 6/6) : parcours dans les rues, horaires,
## mise et pot, classement, élastique des rivaux, rivaux qui finissent seuls,
## étoile si un policier voit la course.

const IslandTests := preload("res://tests/unit/test_island.gd")
const DT := 1.0 / 60.0


func cleanup() -> void:
	GameState.new_game()
	DayNight.clock = 12.0
	super()


func _race(i: int) -> StreetRace:
	var race := StreetRace.new()
	race.setup(i, IslandTests._map())
	add_node(race)
	race.set_physics_process(false)
	return race


func test_courses_follow_the_streets() -> void:
	var map := IslandTests._map()
	assert_eq(IslandLayout.STREET_RACES.size(), 3, "ghetto, port, front de mer")
	var bets: Array[int] = []
	for i in IslandLayout.STREET_RACES.size():
		var race := StreetRace.new()
		race.setup(i, map)
		var course := race.course
		assert_true(course.size() >= 5, "%s : des portes (%d)" % [race.map_label(), course.size()])
		assert_between(race.length(), 700.0, 3000.0, "%s : longueur" % race.map_label())
		for k in course.size():
			var c := map.road_clearance_at(course[k].x, course[k].z)
			assert_true(c.x < 0.5, "%s, porte %d : sur la chaussée" % [race.map_label(), k])
		for k in range(1, course.size()):
			var gap := RacerCar._flat(course[k], course[k - 1])
			assert_true(gap <= StreetRace.GATE_SPACING * 1.4, "portes pas trop espacées (%.0f m)" % gap)
			assert_true(gap >= StreetRace.GATE_SPACING * 0.3, "ni collées")
		bets.append(int(race.info()["bet"]))
		race.free()
	assert_eq(bets, [100, 500, 2000] as Array[int], "trois mises")


func test_only_at_night() -> void:
	assert_true(StreetRace.is_open(21.0))
	assert_true(StreetRace.is_open(23.5))
	assert_true(StreetRace.is_open(3.9))
	assert_false(StreetRace.is_open(4.0))
	assert_false(StreetRace.is_open(12.0))
	assert_false(StreetRace.is_open(20.9))
	var race := _race(0)
	DayNight.clock = 14.0
	assert_eq(race.start_point(), Vector3.INF, "pas de course le jour (ni de damier sur la carte)")
	DayNight.clock = 22.0
	assert_true(race.start_point().distance_to(race.course[0]) < 0.01, "la nuit, le départ")
	assert_eq(race.title(), "Carrera del Ghetto")


func test_bet_and_pot() -> void:
	GameState.new_game()
	DayNight.clock = 22.0
	var race := _race(1)
	race.missions = Missions.new()
	GameState.money = 200
	race.start(null)
	assert_eq(GameState.money, 200, "pas assez pour miser : rien ne part")
	assert_false(race.running)
	# Arrivée : première, le pot ; deuxième, rien.
	race.bet = 500
	GameState.money = 0
	race._arrivals = 0
	race.finish(90.0)
	assert_eq(GameState.money, 500 * StreetRace.POT, "première : trois fois la mise")
	assert_almost(float(GameState.flags[race.record_key()]), 90.0, 0.01, "record")
	GameState.money = 0
	race._arrivals = 1
	race.finish(80.0)
	assert_eq(GameState.money, 0, "deuxième : la mise est perdue")
	assert_almost(float(GameState.flags[race.record_key()]), 80.0, 0.01, "le temps compte quand même")
	race.missions.free()


func test_progress_and_band() -> void:
	var course: Array[Vector3] = [Vector3.ZERO, Vector3(0, 0, -100), Vector3(0, 0, -200)]
	assert_almost(RacerCar.progress_at(course, 1, Vector3(0, 0, -30)), 30.0, 0.01)
	assert_almost(RacerCar.progress_at(course, 2, Vector3(0, 0, -150)), 150.0, 0.01)
	assert_true(is_inf(RacerCar.progress_at(course, 3, Vector3.ZERO)), "arrivé")
	assert_true(RacerCar.progress_at(course, 2, Vector3(0, 0, -101)) > RacerCar.progress_at(course, 1, Vector3(0, 0, -99)))
	assert_true(RacerCar.band(100.0, 300.0) > 1.0, "loin derrière elle : plus vite")
	assert_true(RacerCar.band(300.0, 100.0) < 1.0, "loin devant : moins vite")
	assert_almost(RacerCar.band(100.0, 1000.0), 1.0 + RacerCar.BAND, 0.001, "borné")
	assert_almost(RacerCar.band(INF, 0.0), 1.0, 0.001)


func test_police_sees_the_race_once() -> void:
	GameState.new_game()
	var race := _race(0)
	race.running = true

	var units := PoliceUnits.new()
	var police := Police.new()
	police.units = units
	race.police = police
	# Personne ne la voit : rien.
	race._watch_police()
	assert_eq(GameState.wanted.stars, 0)
	police.free()
	units.free()
	# Un policier qui la voit (une sous-classe de test) : une étoile, une fois.
	var seeing := SeeingUnits.new()
	var police2 := Police.new()
	police2.units = seeing
	race.police = police2
	race._watch_police()
	assert_eq(GameState.wanted.stars, 1, "une étoile")
	assert_eq(GameState.wanted.last_crime, StreetRace.SEEN_CRIME)
	var heat := GameState.wanted.heat
	race._watch_police()
	assert_almost(GameState.wanted.heat, heat, 0.001, "une fois par course")
	police2.free()
	seeing.free()


class SeeingUnits:
	extends PoliceUnits

	func witnessed(_at: Vector3) -> bool:
		return true


## Sans elle : les trois rivaux partent de la grille et passent toutes les
## portes d'un parcours raccourci (sol plat, pas de décor dans les tests).
func test_rivals_finish_on_their_own() -> void:
	GameState.new_game()
	DayNight.clock = 22.0
	var map := IslandTests._map()
	var traffic := Traffic.new()
	traffic.map = map
	add_node(traffic)
	var race := StreetRace.new()
	race.setup(0, map)
	race.traffic = traffic
	race.course = race.course.slice(0, 4)
	add_node(race)
	race.set_physics_process(false)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1200.0, 1.0, 1200.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position = race.course[0] - Vector3(0.0, 0.5, 0.0)
	add_node(ground)
	traffic._player_pos = race.course[0] + Vector3(0, 0, 500)
	race._spawn_rivals()
	assert_eq(race.rivals.size(), StreetRace.RIVALS, "trois rivaux sur la grille")
	for r in race.rivals:
		r.vehicle.global_position.y = race.course[0].y + 0.4
		assert_true(r.vehicle.global_position.distance_to(race.course[0]) < 25.0, "derrière la ligne")
	await physics_frames(30)
	for r in race.rivals:
		assert_true(absf(r.vehicle.speed) < 1.0, "ils attendent")
	var order: Array[RacerCar] = []
	for r in race.rivals:
		r.launch(race.course, 0)
		r.crossed_line.connect(func(car: RacerCar) -> void: order.append(car))
	for frame in int(120.0 / DT):
		await physics_frames(1)
		if order.size() == race.rivals.size():
			break
	assert_eq(order.size(), StreetRace.RIVALS, "tous arrivés (%d/%d)" % [order.size(), StreetRace.RIVALS])
	for r in race.rivals:
		assert_eq(r.task, ResponderCar.Task.PARKED, "arrêtés après la ligne")
