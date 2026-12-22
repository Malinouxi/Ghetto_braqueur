extends TestSuite
## Acte 4 (2/6) : les vols de contrebande. Largage (chute, viseur, cibles,
## colis comptés), treuil au-dessus de la barge des douanes, bouton d'action.

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	SaveGame.erase()
	GameState.new_game()
	super()


func _start(id: String, step := 0) -> MissionRun:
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
	_world.is_ready = true
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	var full: MissionData = load("res://data/missions/%s.tres" % id)
	var data := full.duplicate() as MissionData
	data.steps = full.steps.slice(step)
	data.intro = PackedStringArray()
	missions.start(data)
	return missions.run


## À bord d'un appareil figé (la physique du vol a ses propres tests).
func _aboard(run: MissionRun, tag: StringName, file: String, at: Vector3) -> Vehicle:
	var v := run.vehicle(tag)
	if v == null:
		v = run.spawn_vehicle(tag, VehicleCatalog.aircraft(file), Color(0, 0, 0, 0), Transform3D(Basis(), at))
	v.freeze = true
	v.set_physics_process(false)
	v.global_position = at
	(v as Aircraft).landed = false
	(v as Aircraft).ground_gap = 60.0
	_world.player.enter_vehicle(v)
	return v


func test_prediction_matches_the_fall() -> void:
	var map := IslandTests._map()
	var from := Vector3(-620, 90, -680)
	var v := Vector3(35, -2, 12)
	add_node(Node3D.new())
	var aim := Airdrop.predict(tree.root.get_world_3d().direct_space_state, from, v, map, [])
	assert_true(aim != Vector3.INF)
	var crate := Airdrop.create(from, v, map, [])
	add_node(crate)
	for i in 900:
		await tree.physics_frame
		if crate.landed:
			break
	assert_true(crate.landed, "tombée")
	assert_true(StepDrop.flat(crate.global_position, aim) < 6.0, "le viseur dit vrai (%.1f m)" % StepDrop.flat(crate.global_position, aim))
	assert_true(StepDrop.flat(aim, from) > 60.0, "elle garde de l'élan : il faut larguer avant")


func test_targets_are_real_places() -> void:
	var data: MissionData = load("res://data/missions/enzo_2.tres")
	var step := data.steps[1] as StepDrop
	var map := IslandTests._map()
	assert_eq(step.targets.size(), step.names.size())
	assert_true(step.crates > step.targets.size(), "le droit à l'erreur")
	var sea := step.targets[step.boat_target]
	assert_true(map.coast_distance_at(sea.x, sea.z) < -30.0, "le chalutier est en mer")
	for pad: Dictionary in map.helipads:
		var p: Vector3 = pad["position"]
		if pad["site"] == &"hopital":
			assert_true(StepDrop.flat(p, step.targets[4]) < 2.0 and absf(p.y - step.targets[4].y) < 1.0, "le toit de l'hôpital")
		elif pad["site"] == &"yacht":
			assert_true(StepDrop.flat(p, step.targets[2]) < 2.0, "la poupe du yacht")


func test_board_then_drop_all() -> void:
	var run := _start("enzo_2")
	await physics_frames(2)
	assert_true(run.current() is StepAircraft)
	var plane := run.vehicle(&"avion")
	assert_true(plane is Airplane, "un avion attend")
	assert_true(plane.global_position.distance_to(run.resolve("Aérodrome")) < 120.0, "à l'aérodrome")
	assert_eq(Missions.current.action_text(), "", "pas de bouton au sol")
	_aboard(run, &"avion", "pelicano", Vector3(0, 80, 0))
	await physics_frames(3)
	var step := run.current() as StepDrop
	assert_true(step != null, "à bord : on largue")
	assert_true(Missions.current.action_text().begins_with("LARGUER"))
	assert_true(run.vehicle(&"chalutier") is Boat, "le chalutier attend")
	var money := GameState.money
	Missions.current.act()
	assert_eq(step.left(run), step.crates - 1)
	Missions.current.act()
	assert_eq(step.left(run), step.crates - 1, "une caisse à la fois")
	(step.falling(run)[0] as Airdrop).land(Vector3(0, 0, 0))
	await physics_frames(2)
	assert_eq(step.done(run).size(), 0, "à côté")
	for i in step.targets.size():
		run.vars[step._key(run, "attente")] = 0.0
		Missions.current.act()
		var off := Vector3(2, 0.2, 0) if i < 2 else Vector3(15, 0.2, 0)
		(step.falling(run)[0] as Airdrop).land(step.spot(run, i) + off)
		await physics_frames(2)
	assert_true(run.current() is StepGoTo, "cinq sur cinq : on rentre")
	assert_eq(GameState.money, money + 2 * step.bullseye_bonus, "deux dans le mille, payés à la fin")


func test_foot_of_the_hospital_does_not_count() -> void:
	var run := _start("enzo_2", 1)
	var step := run.current() as StepDrop
	var roof := step.targets[4]
	assert_eq(step.target_at(run, roof + Vector3(5, 0, 5)), 4)
	assert_eq(step.target_at(run, roof + Vector3(5, -10, 5)), -1, "dans la rue, non")


func test_out_of_crates() -> void:
	var run := _start("enzo_2", 1)
	_aboard(run, &"avion", "pelicano", Vector3(0, 80, 0))
	await physics_frames(2)
	var step := run.current() as StepDrop
	run.vars[step._key(run, "caisses")] = 1
	Missions.current.act()
	await physics_frames(2)
	assert_false(run.failed, "le dernier colis tombe encore")
	(step.falling(run)[0] as Airdrop).land(Vector3.ZERO)
	await physics_frames(2)
	assert_eq(run.fail_reason, step.empty_text)


func test_winch() -> void:
	var run := _start("enzo_3", 1)
	var step := run.current() as StepWinch
	var map := IslandTests._map()
	assert_true(map.coast_distance_at(step.at.x, step.at.y) < -30.0, "la barge est en mer")
	assert_eq(step.cargo(run).size(), 3)
	var first: Vector3 = (step.cargo(run)[0] as Node3D).get_meta(&"home")
	var v := _aboard(run, &"helico", "colibri", first + Vector3(0, 40, 0))
	await physics_frames(4)
	assert_eq(GameState.wanted.stars, step.stars, "l'alerte est donnée")
	assert_true(step.hooked(run) == null, "trop haut")
	assert_true(step.objective(run).begins_with("Descends"))
	v.global_position = first + Vector3(1, 9, 1)
	await physics_frames(60)
	assert_true(step.hold(run) > 0.5, "le câble descend")
	assert_true(_world.player.camera_rig.look_down, "la caméra regarde sous elle")
	v.global_position = first + Vector3(30, 9, 0)
	await physics_frames(20)
	assert_true(step.hold(run) < 0.9, "écartée : ça redescend")
	for i in 3:
		var home: Vector3 = (step.cargo(run)[0] as Node3D).get_meta(&"home")
		v.global_position = home + Vector3(0, 9, 0)
		await physics_frames(195)
	assert_true(run.current() is StepGoTo, "trois caisses : on rentre")
	assert_false(_world.player.camera_rig.look_down)


func test_heli_waits_on_the_green() -> void:
	var run := _start("enzo_3")
	await physics_frames(2)
	var v := run.vehicle(&"helico")
	assert_true(v is Helicopter)
	var flag := run.resolve("golf:3")
	assert_true(StepDrop.flat(v.global_position, flag) < 9.0, "sur le trou n° 3")
	assert_true(absf(v.global_position.y - flag.y) < 0.6, "à plat sur le green")


func test_missions_follow_each_other() -> void:
	assert_true((load("res://data/missions/enzo_2.tres") as MissionData).requires.has(&"enzo_1"))
	assert_true((load("res://data/missions/enzo_3.tres") as MissionData).requires.has(&"enzo_2"))
