extends TestSuite
## Acte 4 (3/6) : la partie de golf avec le Don (parcours, putt, répliques),
## puis l'accident : hélicoptère et voiturettes de tueurs, fuite ou prime.

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	SaveGame.erase()
	GameState.new_game()
	super()


func _start(step: int) -> MissionRun:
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
	_world.is_ready = true
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	_world.player.global_position = MissionRun.golf_spot(map, "club") + Vector3.UP * 0.1
	var full: MissionData = load("res://data/missions/enzo_4.tres")
	var data := full.duplicate() as MissionData
	data.steps = full.steps.slice(step)
	data.intro = PackedStringArray()
	missions.start(data)
	return missions.run


func _step(m: Missions, delta := 0.1) -> void:
	m._physics_process(delta)
	m.skip_line()


func test_mission_is_wired() -> void:
	var data: MissionData = load("res://data/missions/enzo_4.tres")
	assert_true(data.requires.has(&"enzo_3"))
	assert_true(MissionCatalog.PATHS.has("res://data/missions/enzo_4.tres"))
	var golf := data.steps[1] as StepGolf
	assert_eq(golf.ride_lines.size(), golf.count, "une conversation par trou")
	assert_eq(golf.good_lines.size(), golf.count - 1)
	assert_eq(golf.bad_lines.size(), golf.count - 1)
	assert_true(data.steps[2].checkpoint, "abattue : on ne rejoue pas les cinq trous")


func test_putt_physics() -> void:
	for d: float in [4.0, 5.8, 7.6]:
		var zone := GolfRound.sweet_spot(d)
		assert_between(zone.y - zone.x, 0.12, 0.25, "zone jouable")
		assert_true(zone.y < 0.95 and zone.x > 0.2, "dans la jauge")
		assert_true(GolfRound.is_holed((zone.x + zone.y) * 0.5, d))
		assert_false(GolfRound.is_holed(zone.x - 0.02, d), "trop court")
		assert_false(GolfRound.is_holed(zone.y + 0.02, d), "trop fort")


func test_his_way_stays_on_land() -> void:
	var map := IslandTests._map()
	var none := func(_l: PackedVector2Array) -> int: return 0
	var from := GolfRound.flat(MissionRun.golf_spot(map, "club"))
	for h: Dictionary in (map.golf["holes"] as Array).slice(0, 5):
		var line := GolfRound.route(from, h, none)
		for p in line:
			assert_true(map.coast_distance_at(p.x, p.y) > 4.0, "à terre (%s)" % p)
		var stop := line[line.size() - 1]
		assert_true(stop.distance_to(GolfRound.flat(h["green"])) < 16.0, "garé au bord du green")
		for bunker: Dictionary in h["bunkers"]:
			assert_true(stop.distance_to(GolfRound.flat(bunker["position"])) > (bunker["size"] as Vector2).y, "pas dans le sable")
		from = stop


func test_whole_round() -> void:
	var run := _start(1)
	var m := Missions.current
	var step := run.current() as StepGolf
	var r := step.round_of(run)
	var p := _world.player
	var green_radius := GolfCourse.GREEN_RADIUS
	assert_eq(GameState.arsenal.current, &"fer_7", "un fer prêté")
	# Restée au club : il l'attend.
	for i in 400:
		_step(m)
	assert_eq(r.state, GolfRound.State.RIDE, "il l'attend")
	var waited := r.cart.global_position
	_step(m)
	assert_true(r.cart.global_position.distance_to(waited) < 0.1, "arrêté")
	var money := GameState.money
	var holed := 0
	for hole in 4:
		for i in 1500:
			if r.state == GolfRound.State.HER_TURN:
				break
			p.global_position = r.cart.global_position + Vector3(4, 0.2, 0)
			_step(m)
		assert_eq(r.hole, hole)
		assert_eq(r.state, GolfRound.State.HER_TURN, "à elle, trou %d" % (hole + 1))
		var ball := r.her_ball_at()
		assert_true(GolfRound.flat(ball).distance_to(GolfRound.flat(r.holes[hole]["green"])) < green_radius, "balle sur le green")
		assert_true(r.don.global_position.distance_to(ball) > 3.6, "le Don hors de portée de son fer")
		p.global_position = ball + Vector3(6, 0, 0)
		assert_eq(m.action_text(), "", "trop loin")
		p.global_position = ball + Vector3(0.8, 0, 0)
		_step(m, 0.01)
		assert_eq(m.action_text(), "Frapper la balle")
		var zone := GolfRound.sweet_spot(r.her_distance())
		r._gauge = ((zone.x + zone.y) * 0.5 if hole != 1 else 0.05) / GolfRound.GAUGE_SPEED
		m.act()
		assert_eq(m.action_text(), "", "un seul coup")
		for i in 60:
			if r.state == GolfRound.State.TALK:
				break
			_step(m)
		holed += int(hole != 1)
		assert_eq(r.score, holed, "trou %d" % (hole + 1))
	for i in 1500:
		if not (run.current() is StepGolf):
			break
		p.global_position = r.cart.global_position + Vector3(4, 0.2, 0)
		_step(m)
	assert_true(run.current() is StepAmbush, "au cinq, il s'en va")
	assert_eq(GameState.money, money + 3 * step.bonus, "trois balles rentrées, payées à la fin")
	assert_eq(r.state, GolfRound.State.LEAVING)
	await physics_frames(3)
	assert_false(GameState.arsenal.has(&"fer_7"), "le fer est rendu")


func test_never_touch_the_don() -> void:
	var run := _start(1)
	var step := run.current() as StepGolf
	var r := step.round_of(run)
	assert_false(r.don.is_target_valid(), "jamais visé d'office")
	r.don.take_hit(10.0, Vector3.ZERO, Vector3.FORWARD, null)
	_step(Missions.current)
	assert_eq(run.fail_reason, step.offended_text)
	Missions.current.retry()
	await physics_frames(3)
	assert_true(step.round_of(run) != null and step.round_of(run) != r, "une nouvelle partie")
	assert_true(GameState.arsenal.has(&"fer_7"), "le fer est de nouveau prêté")


func test_police_stops_the_game() -> void:
	var run := _start(1)
	GameState.wanted.add_star(Vector3.ZERO)
	_step(Missions.current)
	assert_true((run.current() as StepGolf).round_of(run).paused)
	GameState.wanted.clear(&"test")


func test_ambush_escape() -> void:
	var run := _start(2)
	var step := run.current() as StepAmbush
	var p := _world.player
	var center := run.resolve("golf:5")
	p.global_position = center + Vector3.UP * 0.2
	assert_true(step.heli(run).heli.global_position.distance_to(center) > 200.0, "il vient de loin")
	assert_eq(step.crews(run).size(), 2)
	for c in step.crews(run):
		assert_between(c.cart.global_position.distance_to(center), 40.0, 80.0, "voiturettes à distance")
		assert_true(_world.map.coast_distance_at(c.cart.global_position.x, c.cart.global_position.z) > 3.0, "à terre")
	assert_true(run.vehicle(StepAmbush.CAR) != null, "la décapotable d'Enzo attend")
	assert_true(step.target(run) != Vector3.INF)
	await physics_frames(5)
	assert_true(run.current() == step)
	assert_false(GameState.arsenal.has(&"roquettes"), "sans le Caddie, pas de sac")
	var heli := step.heli(run)
	p.global_position = center + Vector3(0, 0.2, -step.escape - 20.0)
	await physics_frames(3)
	assert_true(run.current() is StepGoTo, "assez loin : ils rompent")
	assert_true(not is_instance_valid(heli) or heli.leaving, "l'hélicoptère s'en va")


func test_ambush_prize_and_caddie() -> void:
	var run := _start(2)
	var step := run.current() as StepAmbush
	GameState.flags["mission_caddie_3"] = true
	_world.player.global_position = run.resolve("golf:5") + Vector3.UP * 0.2
	run.elapsed += step.friend_after
	await physics_frames(3)
	assert_eq(GameState.arsenal.current, &"roquettes", "le sac du Caddie")
	assert_true(GameState.arsenal.has(&"fer_7"))
	var money := GameState.money
	var heli := step.heli(run)
	assert_true(Combat.is_airborne(heli) and heli.can_take_hit())
	heli.take_hit(10000.0, Vector3.ZERO, Vector3.UP, null)
	await physics_frames(3)
	assert_true(run.current() is StepGoTo)
	assert_eq(GameState.money, money + step.prize, "la prime")


func test_hit_cart_chases_and_dies() -> void:
	var ground := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = Vector3(400, 1, 400)
	box.position.y = -0.5
	ground.add_child(box)
	add_node(ground)
	var p := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	p.position = Vector3(0, 0.1, 0)
	add_node(p)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var root := Node3D.new()
	add_node(root)
	var c := HitCart.spawn(root, p, null, Transform3D(Basis(), Vector3(10, 0.4, 60)), 7)
	var closest := INF
	GameState.health = 100.0
	for i in 60:
		await physics_frames(10)
		closest = minf(closest, c.global_position.distance_to(p.global_position))
	assert_true(closest < 16.0, "ils la rattrapent (%.0f m)" % closest)
	assert_true(c.cart.global_basis.y.y > 0.7, "encore sur leurs roues")
	assert_false(c.take_hit(HitCart.HEALTH * 0.5, Vector3.ZERO, Vector3.FORWARD, null))
	assert_true(c.take_hit(HitCart.HEALTH, Vector3.ZERO, Vector3.FORWARD, null), "abattus")
	assert_false(c.is_target_valid())
	assert_eq(c.pilot.get_target_pose(), CharacterVisual.Pose.LIE)
	await physics_frames(60)
	assert_true(absf(c.cart.speed) < 1.5, "la voiturette s'arrête")


func test_hit_heli_orbits_and_shoots() -> void:
	var p := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	p.position = Vector3(0, 0.1, 0)
	add_node(p)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var root := Node3D.new()
	add_node(root)
	var shots := [0]
	var count := func(kind: StringName, _at: Vector3, _r: float, source: Node) -> void:
		if kind == &"coup_de_feu" and source is HitHeli:
			shots[0] += 1
	EventBus.stimulus_emitted.connect(count)
	var h := HitHeli.spawn(root, p, null, Transform3D(Basis(), Vector3(0, 50, 220)), 25.0)
	GameState.health = 100.0
	await physics_frames(900)
	EventBus.stimulus_emitted.disconnect(count)
	assert_true(h.sees, "il la voit")
	assert_true(GolfRound.flat(h.heli.global_position).length() < PoliceHeli.ORBIT + 30.0, "il tourne")
	assert_true(shots[0] >= PoliceHeli.BURST, "il tire (%d)" % shots[0])
	assert_true(GameState.health > 40.0, "elle a le temps de réagir (%d)" % GameState.health)
	h.leave()
	var before := h.heli.global_position.length()
	await physics_frames(300)
	assert_true(not is_instance_valid(h) or h.heli.global_position.length() > before + 30.0, "il s'en va")


## Une particule pas encore née a une échelle nulle : sans `keep_scale`, elle
## était dessinée en grand et en noir au premier dérapage de chaque voiture.
func test_no_black_puffs() -> void:
	var p := VehicleModel.build_wheel_particles()
	var mat := (p.mesh as QuadMesh).material as StandardMaterial3D
	assert_true(mat.billboard_keep_scale)
	p.free()
