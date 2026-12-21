extends TestSuite
## Cabines (3/6) : le carnet (compteurs, pourcentage de jeu complété) et les
## codes de triche composés sur une cabine.

var _extra: Array[Node] = []


func cleanup() -> void:
	for n in _extra:
		if is_instance_valid(n):
			n.free()
	_extra.clear()
	Cheats.armed_citizens = false
	Weather.reset()
	GameState.new_game()
	super()


func _stats() -> Stats:
	GameState.new_game()
	var s := Stats.new()
	add_node(s)
	s.set_physics_process(false)
	return s


func test_counters() -> void:
	_stats()
	var her := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate()
	_extra.append(her)
	var other := Node.new()
	_extra.append(other)
	EventBus.crime_committed.emit(&"pieton_renverse", Vector3.ZERO, 2, her)
	EventBus.crime_committed.emit(&"pieton_renverse", Vector3.ZERO, 2, her)
	EventBus.crime_committed.emit(&"pieton_renverse", Vector3.ZERO, 2, other)
	EventBus.crime_committed.emit(&"meurtre", Vector3.ZERO, 3, her)
	EventBus.crime_committed.emit(&"policier_tue", Vector3.ZERO, 3, her)
	assert_eq(Stats.count(Stats.RUN_OVER), 2, "seulement les siens")
	assert_eq(Stats.count(Stats.KILLS), 1)
	assert_eq(Stats.count(Stats.COPS), 1)
	var car := Node3D.new()
	_extra.append(car)
	EventBus.vehicle_entered.emit(car)
	EventBus.vehicle_exited.emit(car)
	EventBus.vehicle_entered.emit(car)
	assert_eq(Stats.count(Stats.VEHICLES), 1, "chaque véhicule une fois")
	EventBus.player_arrested.emit()
	EventBus.player_died.emit("test")
	EventBus.vehicle_exploded.emit(car)
	assert_eq(Stats.count(Stats.ARRESTS), 1)
	assert_eq(Stats.count(Stats.DEATHS), 1)
	assert_eq(Stats.count(Stats.BLASTS), 1)


func test_lost_police() -> void:
	_stats()
	GameState.wanted.add_star(Vector3.ZERO)
	GameState.wanted.clear(&"semee")
	GameState.wanted.add_star(Vector3.ZERO)
	GameState.wanted.clear(&"pot_de_vin")
	assert_eq(Stats.count(Stats.LOST), 1, "semée, pas achetée")


func test_distances() -> void:
	GameState.new_game()
	assert_eq(Stats.mode_of(null), Stats.FOOT, "à pied")
	Stats.travel(12.0, Stats.FOOT)
	Stats.travel(500.0, Stats.FOOT)
	Stats.travel(30.0, Stats.ROAD)
	assert_almost(Stats.value(Stats.FOOT), 12.0, 0.01, "une téléportation ne compte pas")
	assert_eq(Stats.km(Stats.ROAD), "0.0 km")
	Stats.travel(40.0, Stats.ROAD)
	assert_eq(Stats.km(Stats.ROAD), "0.1 km")
	# Sauvegarde : les flottants reviennent.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags)) as Dictionary
	assert_almost(Stats.value(Stats.ROAD), 70.0, 0.01, "relu")


func test_notebook_lines() -> void:
	GameState.new_game()
	Stats.add(Stats.RUN_OVER, 214)
	var lines := Stats.notebook({})
	var text := ""
	for l: Array in lines:
		text += "%s : %s\n" % l
	assert_true(text.contains("Gens renversés : 214. Excuses présentées : 0."), "le ton du carnet")
	assert_true(text.contains("Jeu complété : 0 %"), "le pourcentage en tête")
	assert_false(text.contains("Tricheuse"), "pas tricheuse")
	GameState.flags[Stats.CHEATER_FLAG] = true
	var cheated := Stats.notebook({})
	assert_eq(cheated.back()[0], "Tricheuse", "une partie qui a triché le dit")
	assert_true(PauseMenu.notebook_text(cheated).contains("[b]"), "mis en forme")


const INFO := {"sauts": 4, "sauts_mer": 2}


func test_completion_zero_at_start() -> void:
	GameState.new_game()
	assert_eq(Completion.percent(INFO), 0, "0 % au début")
	assert_eq(Completion.percent({}), 0)


func test_completion_counts_half() -> void:
	GameState.new_game()
	var list := []
	for i in Collectibles.CASSETTES / 2:
		list.append(i)
	GameState.flags[Collection.CASSETTE_FLAG] = list
	var total := 0.0
	for w: Array in Completion.WEIGHTS.values():
		total += float(w[1])
	assert_eq(Completion.percent(INFO), int(floor(8.0 * 0.5 / total * 100.0)), "la moitié des cassettes")


func test_completion_full() -> void:
	GameState.new_game()
	for m in MissionCatalog.load_all():
		GameState.flags["mission_%s" % m.id] = true
	for path in PayphoneCalls.PATHS:
		GameState.flags[PayphoneCalls.count_flag((load(path) as ChallengeData).id)] = 1
	var c := []
	for i in Collectibles.CASSETTES:
		c.append(i)
	GameState.flags[Collection.CASSETTE_FLAG] = c
	var f := []
	for i in Collectibles.FLAMINGOS:
		f.append(i)
	GameState.flags[Collection.FLAMINGO_FLAG] = f
	assert_true(Completion.percent(INFO) < 100, "Don Fortuna pas encore remis à sa place")
	GameState.flags[Collection.FORTUNA_FLAG] = true
	for i in 4:
		GameState.flags[StuntJumps.flag(i)] = true
	for i in 2:
		GameState.flags[SeaJumps.flag(i)] = true
	for k in Completion.race_keys():
		GameState.flags[k] = 60.0
	for n in Turf.count():
		Turf.give_to(n, Turf.CHISPA)
	for b in Businesses.data_list():
		Businesses._records()[String(b.id)] = {}
	assert_eq(Completion.percent(INFO), 100, "100 % avec tout")
	for item: Array in Completion.items(INFO):
		assert_eq(item[1], item[2], "%s : tout" % item[0])


func test_keypad() -> void:
	assert_eq(Cheats.digits("PLUIE"), "75843")
	assert_eq(Cheats.digits("tank"), "8265")
	assert_eq(Cheats.digits("FLAMANT"), "3526268")
	assert_eq(Cheats.digits("PIOU"), "7468")
	assert_eq(Cheats.digits("ZEN"), "936")
	assert_eq(Cheats.code_for("555-75843"), &"pluie")
	assert_eq(Cheats.code_for("5557468"), &"piou")
	assert_eq(Cheats.code_for("5547468"), &"", "pas le bon préfixe")
	assert_eq(PhoneDial.pretty("5557468"), "555-7468")


func _cheats() -> Cheats:
	GameState.new_game()
	var c := Cheats.new()
	add_node(c)
	return c


func test_wrong_numbers() -> void:
	var c := _cheats()
	assert_eq(c.dial("12"), Cheats.SHORT_NUMBER)
	assert_eq(c.dial("5550199"), Cheats.WRONG_NUMBER)
	assert_true(c.dial("911").contains("Police"), "la police ne répond pas")
	assert_false(GameState.flags.get(Stats.CHEATER_FLAG, false), "un faux numéro n'est pas une triche")


func test_zen_clears_stars() -> void:
	var c := _cheats()
	GameState.wanted.add_star(Vector3.ZERO)
	GameState.wanted.add_star(Vector3.ZERO)
	assert_true(GameState.wanted.stars >= 2)
	var said := c.dial("555" + Cheats.digits("ZEN"))
	assert_eq(GameState.wanted.stars, 0, "plus aucune étoile")
	assert_true(said.begins_with("Triche"), said)
	assert_true(GameState.flags.get(Stats.CHEATER_FLAG, false), "tricheuse")
	assert_eq(Stats.count(Stats.CHEATS), 1)


func test_rain_toggles() -> void:
	var c := _cheats()
	var w := Weather.new()
	add_node(w)
	var world := IslandWorld.new()
	_extra.append(world)
	world.weather = w
	c.world = world
	c.dial("555" + Cheats.digits("PLUIE"))
	assert_eq(Weather.mode, Weather.Mode.RAIN, "la pluie")
	c.dial("555" + Cheats.digits("PLUIE"))
	assert_eq(Weather.mode, Weather.Mode.AUTO, "encore : le temps normal")


func test_tank_is_the_sturdiest() -> void:
	var best := Cheats.sturdiest()
	assert_true(best != null and best.drivable, "un véhicule qu'on conduit")
	for d in VehicleCatalog.load_all():
		if d.drivable and not d.is_police():
			assert_true(d.armor <= best.armor, "%s pas plus solide" % d.display_name)
	var c := _cheats()
	assert_true(c.dial("555" + Cheats.digits("TANK")).contains(best.display_name), "annoncé")


func test_flamingo_rain() -> void:
	var c := _cheats()
	c.dial("555" + Cheats.digits("FLAMANT"))
	assert_eq(c.falling_count(), Cheats.FLAMINGO_RAIN, "il pleut des flamants")


func test_armed_passers_by_toggle() -> void:
	var c := _cheats()
	c.dial("555" + Cheats.digits("PIOU"))
	assert_true(Cheats.armed_citizens, "les passants sont armés")
	assert_eq(c.arm_passers_by(Vector3.ZERO), 0, "personne autour (pas de passants)")
	c.dial("555" + Cheats.digits("PIOU"))
	assert_false(Cheats.armed_citizens, "encore : ils rangent leurs armes")
