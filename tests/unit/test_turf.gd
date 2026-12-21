extends TestSuite
## Les Affaires (3/6) : territoires. Découpage (douze secteurs, sans
## chevauchement, la planque chez elle, le QG des Requins chez eux, le port aux
## Barracudas), guetteurs, guerre (trois vagues puis tenir), défaite sans
## changement, contre-attaques (heure tirée, portée, une par jour, perdue :
## secteur rendu), revenus (plafond, versés en dormant), raids exclus de ses
## secteurs, ses gars en rose, Reine du ghetto.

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


## Un monde réduit (comme test_business_raids) avec ses territoires.
func _setup() -> Turf:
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
	var node := Turf.new()
	node.setup(map)
	add_node(node)
	node.set_physics_process(false)
	EventBus.pager_message.connect(_on_page)
	return node


func _kill(crew: GangCrew) -> void:
	for g in crew.members:
		if g.alive:
			g.take_hit(1000.0, g.global_position + Vector3(0, 0, 3), Vector3(0, 0, -1), null)


func _sector_of_landmark(name: String) -> int:
	var l := IslandTests._map().landmark(name)
	assert_false(l.is_empty(), "lieu « %s »" % name)
	if l.is_empty():
		return -1
	var p: Vector3 = l["position"]
	return Turf.sector_at(p.x, p.z)


func test_layout() -> void:
	assert_eq(Turf.count(), 12, "douze secteurs")
	for a in Turf.count():
		assert_true(Turf.rect(a).size.x > 100.0 and Turf.rect(a).size.y > 100.0, "%s : assez grand" % Turf.turf_name(a))
		for b in range(a + 1, Turf.count()):
			assert_false(Turf.rect(a).intersects(Turf.rect(b)), "%s et %s ne se chevauchent pas" % [Turf.turf_name(a), Turf.turf_name(b)])
	var home := _sector_of_landmark(IslandWorld.SPAWN)
	assert_eq(home, 0, "la planque dans le premier secteur")
	assert_eq(Turf.first_gang(0), Turf.CHISPA, "chez elle dès le début")
	var qg := _sector_of_landmark("QG des Requins")
	assert_true(qg >= 0 and Turf.first_gang(qg) == Turf.REQUINS, "le QG des Requins chez les Requins")
	var port := _sector_of_landmark("Port")
	assert_true(port >= 0 and Turf.first_gang(port) == Turf.BARRACUDAS, "le port aux Barracudas")
	assert_eq(Turf.taken_count(), 0, "rien de pris au début")


func test_spots_and_posts() -> void:
	var node := _setup()
	var map := IslandTests._map()
	for n in Turf.count():
		var list: Array = node.spots[n]
		assert_true(list.size() >= 8, "%s : des places sur les trottoirs (%d)" % [Turf.turf_name(n), list.size()])
		for q: Vector3 in list:
			assert_true(Turf.rect(n).has_point(Vector2(q.x, q.z)), "dans le secteur")
			var clear := map.road_clearance_at(q.x, q.z).x
			assert_between(clear, 0.3, IslandGenerator.SIDEWALK, "sur le trottoir")
		var post := node.posts[n]
		assert_true(Turf.rect(n).has_point(Vector2(post.x, post.z)), "%s : le coin des guetteurs dans le secteur" % Turf.turf_name(n))
		assert_true(map.is_land(post.x, post.z), "%s : sur la terre" % Turf.turf_name(n))
	assert_eq(Turf.sector_at(99999.0, 0.0), -1, "hors des secteurs")


func test_owner_saved_in_flags() -> void:
	GameState.new_game()
	assert_eq(Turf.gang_of(2), Turf.REQUINS)
	Turf.give_to(2, Turf.CHISPA)
	assert_eq(GameState.flags["turf_2"], "chispa", "dans les drapeaux sauvegardés")
	var post := Turf.rect(2).get_center()
	assert_true(Turf.owns_at(post.x, post.y))
	assert_eq(Turf.taken_count(), 1)
	assert_false(Turf.all_hers())


## Trois guetteurs dans un secteur ennemi ; arme à la main, ils réagissent ;
## partis quand elle s'éloigne ; tous abattus : la guerre.
func test_loiterers_start_war() -> void:
	var node := _setup()
	var n := 2
	var post := node.posts[n]
	node.update_loiterers(post + Vector3(300, 0, 0), false)
	assert_true(node.loiter == null, "trop loin : personne")
	node.update_loiterers(post + Vector3(80, 0, 0), false)
	assert_true(node.loiter != null, "à 80 m : les guetteurs")
	assert_eq(node.loiter_sector, n)
	assert_eq(node.loiter.members.size(), Turf.LOITER_COUNT, "trois")
	assert_eq(node.loiter.style, Turf.gang_of(n), "de la bande du secteur")
	assert_eq(node.loiter.aggro_range, 0.0, "mains vides : ils la laissent passer")
	node.update_loiterers(post + Vector3(80, 0, 0), true)
	assert_eq(node.loiter.aggro_range, Turf.ARMED_RANGE, "arme à la main : ils la surveillent")
	node.update_loiterers(post + Vector3(500, 0, 0), false)
	assert_true(node.loiter == null, "loin : partis")
	node.update_loiterers(post + Vector3(80, 0, 0), false)
	_kill(node.loiter)
	node.update_loiterers(post + Vector3(80, 0, 0), false)
	var run := Missions.current.run
	assert_true(run != null and run.data.job == Turf.WAR_JOB, "la guerre commence")
	assert_eq(node.war_sector, n)
	assert_false(run.data.retry, "sans seconde chance")
	assert_true(node.loiter == null)
	Missions.current.abandon()


func test_no_loiterers_in_her_sectors() -> void:
	var node := _setup()
	Turf.give_to(2, Turf.CHISPA)
	node.update_loiterers(node.posts[2] + Vector3(60, 0, 0), false)
	assert_true(node.loiter == null or node.loiter_sector != 2, "pas chez elle")


func test_war_mission_shape() -> void:
	var data := Turf.build_war(5)
	assert_eq(data.steps.size(), Turf.WAVES.size() + 1, "trois vagues et tenir")
	for w in Turf.WAVES.size():
		var e := data.steps[w] as StepEliminate
		assert_true(e != null, "vague %d" % (w + 1))
		assert_eq(e.count, Turf.WAVES[w])
		assert_eq(e.place, "turf:5")
		assert_eq(e.style, Turf.BARRACUDAS, "les Barracudas au port")
		assert_true(e.hostile, "ils tirent tout de suite")
		assert_eq(e.rapid, w == Turf.WAVES.size() - 1, "la dernière en rafales")
	var hold := data.steps[-1] as StepHold
	assert_true(hold != null, "puis tenir")
	assert_eq(hold.area, Turf.rect(5))
	assert_almost(hold.duration, Turf.HOLD_TIME, 0.01)


## La guerre jusqu'au bout : trois vagues abattues, tenir, le secteur est à elle.
func test_war_won() -> void:
	var node := _setup()
	var n := 2
	var center := Turf.rect(n).get_center()
	_world.player.global_position = Vector3(center.x, IslandTests._map().ground_at(center.x, center.y) + 0.5, center.y)
	node.start_war(n)
	var missions := Missions.current
	var her := _world.player.global_position
	var rally := missions.run.resolve("turf:%d" % n)
	assert_true(Turf.rect(n).has_point(Vector2(rally.x, rally.z)), "les vagues arrivent du secteur")
	var d := Vector2(rally.x - her.x, rally.z - her.z).length()
	assert_between(d, Turf.RALLY.x - 1.0, 400.0, "pas sous son nez")
	var money := GameState.money
	for w in Turf.WAVES.size():
		await physics_frames(2)
		assert_eq(missions.run.step, w, "vague %d" % (w + 1))
		var crew := missions.run.crew(StringName("vague_%d" % (w + 1)))
		assert_true(crew != null and crew.hostile, "vague %d hostile" % (w + 1))
		assert_eq(crew.rapid, w == Turf.WAVES.size() - 1, "rafales à la dernière")
		_kill(crew)
	await physics_frames(3)
	assert_eq(missions.run.step, Turf.WAVES.size(), "tenir le secteur")
	assert_true(missions.run.crew(&"retardataires") != null, "des retardataires")
	missions.run.vars["tenir"] = Turf.HOLD_TIME - 0.01
	await physics_frames(4)
	assert_true(missions.run == null, "gagnée")
	assert_eq(Turf.gang_of(n), Turf.CHISPA, "le secteur est à elle")
	assert_eq(node.war_sector, -1)
	assert_eq(GameState.money, money + Turf.WAR_REWARD, "la prime")


func test_war_lost_changes_nothing() -> void:
	var node := _setup()
	node.start_war(3)
	assert_true(Missions.current.run != null)
	Missions.current.fail("Morte")
	await physics_frames(2)
	assert_true(Missions.current.run == null, "pas de Réessayer : la mission s'arrête")
	assert_eq(Turf.gang_of(3), Turf.REQUINS, "le secteur reste aux Requins")
	assert_eq(node.war_sector, -1)


func test_hold_step() -> void:
	_setup()
	var hold := StepHold.new()
	hold.area = Rect2(0, 0, 100, 100)
	hold.duration = 10.0
	hold.grace = 2.0
	hold.count = 0
	hold.text = "Tiens"
	var data := MissionData.new()
	data.id = &"tenir"
	data.steps = [hold]
	_world.player.global_position = Vector3(50, 0.5, 50)
	Missions.current.start(data)
	var run := Missions.current.run
	assert_eq(hold.tick(run, 4.0), MissionStep.Result.RUNNING, "dedans : le temps passe")
	assert_true(hold.objective(run).begins_with("Tiens"), "compte à rebours")
	assert_true(hold.target(run) == Vector3.INF, "pas de repère dedans")
	_world.player.global_position = Vector3(150, 0.5, 50)
	assert_eq(hold.tick(run, 1.5), MissionStep.Result.RUNNING, "sortie courte : pardonnée")
	assert_true(hold.objective(run).begins_with("Reviens"), "on la rappelle")
	assert_true(hold.target(run) != Vector3.INF, "un repère pour revenir")
	_world.player.global_position = Vector3(50, 0.5, 50)
	assert_eq(hold.tick(run, 5.0), MissionStep.Result.RUNNING)
	assert_eq(hold.tick(run, 1.5), MissionStep.Result.DONE, "dix secondes en tout")
	hold.begin(run)
	_world.player.global_position = Vector3(150, 0.5, 50)
	hold.tick(run, 1.5)
	assert_eq(hold.tick(run, 1.0), MissionStep.Result.FAILED, "trop longtemps dehors")
	Missions.current.abandon()


func test_attack_hour_per_day() -> void:
	assert_eq(Turf.attack_hour(1), -1.0, "jamais le premier jour")
	var days := 0
	for day in range(2, 202):
		var h := Turf.attack_hour(day)
		assert_eq(Turf.attack_hour(day), h, "même tirage")
		if h >= 0.0:
			days += 1
			assert_between(h, Turf.ATTACK_HOURS.x, Turf.ATTACK_HOURS.y)
	assert_between(days, 55, 105, "à peu près quatre jours sur dix (%d)" % days)


func _attack_day() -> int:
	for day in range(2, 80):
		if Turf.attack_hour(day) >= 0.0:
			return day
	return -1


## Une contre-attaque : sur un secteur pris, à portée, une fois par jour ;
## perdue, le secteur retourne à sa bande.
func test_counter_attack() -> void:
	var node := _setup()
	var day := _attack_day()
	GameState.day = day
	var hour := Turf.attack_hour(day) + 0.1
	var post := node.posts[2]
	assert_eq(node.attack_target(post, hour), -1, "rien de pris : rien à attaquer")
	Turf.give_to(2, Turf.CHISPA)
	assert_eq(node.attack_target(post + Vector3(Turf.DEFEND_RANGE + 50.0, 0, 0), hour), -1, "trop loin : ça attendra")
	assert_eq(node.attack_target(post, hour - 0.2), -1, "pas encore l'heure")
	assert_eq(node.attack_target(post, hour), 2, "le secteur pris, à côté")
	assert_eq(node.try_attack(post, hour), 2)
	assert_eq(_pages.size(), 1, "le bipeur sonne")
	assert_true(_pages[0].contains(Turf.turf_name(2)), "il dit où")
	var run := Missions.current.run
	assert_true(run != null and run.data.job == Turf.DEFENSE_JOB, "la défense commence")
	var fight := run.data.steps[0] as StepEliminate
	assert_almost(fight.time_limit, Turf.DEFEND_TIME, 0.01, "cinq minutes")
	run.elapsed = Turf.DEFEND_TIME + 1.0
	await physics_frames(3)
	assert_true(Missions.current.run == null, "trop tard")
	assert_eq(Turf.gang_of(2), Turf.REQUINS, "le secteur est perdu")
	Turf.give_to(2, Turf.CHISPA)
	assert_eq(node.attack_target(post, hour + 1.0), -1, "une par jour")


func test_counter_attack_won() -> void:
	var node := _setup()
	var day := _attack_day()
	GameState.day = day
	Turf.give_to(3, Turf.CHISPA)
	var post := node.posts[3]
	_world.player.global_position = post + Vector3(0, 0.5, 0)
	assert_eq(node.try_attack(post, Turf.attack_hour(day) + 0.1), 3)
	await physics_frames(2)
	_kill(Missions.current.run.crew(&"contre_attaque"))
	await physics_frames(3)
	assert_true(Missions.current.run == null, "chassés")
	assert_eq(Turf.gang_of(3), Turf.CHISPA, "le secteur reste à elle")
	assert_eq(node.defense_sector, -1)


func test_no_attack_in_mission_or_wanted() -> void:
	var node := _setup()
	var day := _attack_day()
	GameState.day = day
	Turf.give_to(2, Turf.CHISPA)
	var post := node.posts[2]
	var hour := Turf.attack_hour(day) + 0.1
	for i in 3:
		GameState.wanted.add_star(Vector3.ZERO)
	assert_eq(node.attack_target(post, hour), -1, "trop recherchée")
	GameState.wanted.clear(&"debug")
	node.start_war(5)
	assert_eq(node.attack_target(post, hour), -1, "en guerre ailleurs")
	Missions.current.abandon()


func test_income_capped_and_paid_when_sleeping() -> void:
	GameState.new_game()
	GameState.day = 4
	assert_eq(Turf.accrue(), 0, "premier passage : on note le jour")
	Turf.give_to(2, Turf.CHISPA)
	Turf.give_to(5, Turf.CHISPA)
	GameState.day = 5
	assert_eq(Turf.accrue(), 2 * Turf.INCOME, "un jour, deux secteurs")
	GameState.day = 15
	Turf.accrue()
	assert_eq(int(GameState.flags[Turf.CASH_FLAG]), 2 * Turf.INCOME * Turf.CAP_DAYS, "plafond de trois jours")
	var money := GameState.money
	var hideout := Hideout.new()
	hideout.rest()
	hideout.free()
	assert_eq(GameState.money, money + 2 * Turf.INCOME * Turf.CAP_DAYS, "Chucho paie quand elle dort")
	assert_eq(int(GameState.flags[Turf.CASH_FLAG]), 0, "la caisse des quartiers est vide")


func test_home_sector_earns_nothing() -> void:
	GameState.new_game()
	GameState.day = 2
	Turf.accrue()
	GameState.day = 3
	assert_eq(Turf.accrue(), 0, "Chez Chucho ne compte pas")


func test_no_raid_in_her_sectors() -> void:
	var node := _setup()
	var businesses := Businesses.new()
	businesses.setup(IslandTests._map())
	add_node(businesses)
	businesses.set_physics_process(false)
	Businesses._records()["arcade"] = {"jour": GameState.day, "caisse": 400}
	assert_eq(businesses._raid_candidates().size(), 1, "l'arcade, cible")
	var at: Vector3 = businesses.counters[&"arcade"]
	var n := Turf.sector_at(at.x, at.z)
	assert_true(n >= 0, "l'arcade dans un secteur")
	Turf.give_to(n, Turf.CHISPA)
	assert_eq(businesses._raid_candidates().size(), 0, "ses gars veillent : pas de racket")
	assert_true(node != null)


func test_crew_look_pink() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var look := Turf.crew_look(CharacterLook.random(&"ghetto", rng))
	assert_eq(look.top, &"veste", "un blouson")
	assert_eq(look.colors[CharacterLook.Slot.TOP], Turf.PINK_TOP, "rose")


func test_queen_of_the_ghetto() -> void:
	GameState.new_game()
	for n in Turf.count() - 1:
		Turf.give_to(n, Turf.CHISPA)
	assert_false(Turf.check_queen(), "pas encore tout")
	Turf.give_to(Turf.count() - 1, Turf.CHISPA)
	var money := GameState.money
	assert_true(Turf.check_queen(), "tout est à elle")
	assert_eq(GameState.money, money + Turf.QUEEN_BONUS, "la prime")
	assert_true(GameState.flags[Turf.QUEEN_FLAG])
	assert_false(Turf.check_queen(), "une seule fois")
