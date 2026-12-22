extends TestSuite
## Acte 4 (4/6) : l'équipe de braquage. Trois recrues (Concha conduit pendant
## qu'elle tire, Luz coupe caméras et cabines, El Mudo tire de loin), les
## tueurs en berline, les caméras de la villa du traiteur, le déguisement de
## serveuse et les gardes du yacht.

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld
var _toasts: Array[String] = []


func cleanup() -> void:
	Input.action_release(&"attack")
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	if EventBus.toast_requested.is_connected(_on_toast):
		EventBus.toast_requested.disconnect(_on_toast)
	_toasts.clear()
	DayNight.night = 0.0
	GameState.new_game()
	super()


func _on_toast(text: String) -> void:
	_toasts.append(text)


func _done(id: StringName) -> void:
	GameState.flags["mission_%s" % id] = true


## Un monde réduit, elle sur un sol plat à `at` (la rue du ghetto sinon).
func _setup(at := Vector3.INF) -> Squad:
	GameState.new_game()
	var map := IslandTests._map()
	_world = IslandWorld.new()
	_world.map = map
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	if at == Vector3.INF:
		var turf := Turf.new()
		turf.setup(map)
		at = turf.posts[0]
		turf.free()
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	floor.add_child(shape)
	floor.position = at - Vector3(0, 0.5, 0)
	add_node(floor)
	_world.player.global_position = at + Vector3.UP * 0.1
	var squad := Squad.new()
	squad.map = map
	add_node(squad)
	EventBus.toast_requested.connect(_on_toast)
	return squad


func _missions() -> Missions:
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	return missions


func _start(step: MissionStep) -> MissionRun:
	var data := MissionData.new()
	data.id = &"test_equipe"
	data.steps = [step]
	Missions.current.start(data)
	return Missions.current.run


func _car(at: Vector3) -> Vehicle:
	var v := Vehicle.create(load("res://data/vehicles/sedanita.tres"))
	v.transform = Transform3D(Basis(), at + Vector3.UP * 0.6)
	add_node(v)
	return v


# --- Missions -------------------------------------------------------------------------

func test_missions_are_wired() -> void:
	var map := IslandTests._map()
	var found := {}
	for data in MissionCatalog.load_all():
		found[data.id] = data
		for s in data.steps:
			if s is StepMeet or s is StepRide:
				assert_false(map.landmark(s.get("place")).is_empty(), "%s : lieu « %s »" % [data.id, s.get("place")])
			if s is StepInterior and data.id == &"chatarra_5":
				assert_true(Interiors.plan_for((s as StepInterior).building).spots.has((s as StepInterior).spot), "les scellés")
	for role: StringName in Specialists.ROLES:
		assert_true(found.has(Specialists.ROLES[role]["mission"]), "mission de recrutement : %s" % role)
	for id: StringName in [&"fredo_5", &"chatarra_5", &"leboeuf_4", &"chucho_8"]:
		assert_true((found[id] as MissionData).requires.has(&"enzo_4"), "%s après la partie de golf" % id)
	assert_true((found[&"chucho_9"] as MissionData).requires.has(&"chucho_8"), "la serveuse après les invitations")


# --- Recrues ----------------------------------------------------------------------------

func test_specialists_wait_then_join() -> void:
	var squad := _setup()
	var crew := Specialists.new()
	crew.setup(_world.map)
	add_node(crew)
	assert_eq(crew.spots.size(), 3, "une place par recrue")
	var p: Vector3 = (crew.spots[Specialists.PIRATE] as Transform3D).origin
	assert_eq(crew.near(p), &"", "pas encore recrutée")
	_done(&"chatarra_5")
	assert_eq(crew.near(p), Specialists.PIRATE, "sa mission faite, elle attend là")
	crew.hire(Specialists.PIRATE)
	var luz := squad.specialist(Specialists.PIRATE)
	assert_true(luz != null, "elle est dans l'équipe")
	assert_eq(luz.mate_name, "Luz")
	assert_eq(crew.near(p), &"", "plus à la planque")
	# Abattue : blessée aujourd'hui, de retour demain.
	squad.on_member_hit(luz, true)
	assert_false(Specialists.available(Specialists.PIRATE), "blessée")
	GameState.day += 1
	assert_true(Specialists.available(Specialists.PIRATE), "le lendemain, si")


func test_luz_blinds_cameras_and_booths() -> void:
	var squad := _setup()
	var her := _world.player.global_position
	var cam := SecurityCamera.new()
	add_node(cam)
	cam.global_position = her + Vector3(0, 3, 6)
	assert_true(cam.sees(her), "la caméra la voit")
	squad.add_specialist(Specialists.PIRATE, her + Vector3(3, 0, 0))
	assert_false(cam.sees(her), "Luz est là : écran noir")
	assert_true(Squad.jams(her) and not Squad.jams(her + Vector3(200, 0, 0)), "seulement autour d'elle")


func test_mudo_shoots_far() -> void:
	var squad := _setup()
	var mudo := squad.add_specialist(Specialists.TIREUR, _world.player.global_position + Vector3(2, 0, 0))
	assert_true(mudo.fire_range() > Follower.FIRE_RANGE * 1.5, "plus loin qu'un gars du coin")
	var walking := mudo.fire_range()
	mudo.waiting = true
	assert_true(mudo.fire_range() > walking, "à l'affût, encore plus loin")
	assert_true(WeaponModel.kit_of(Marksman.RIFLE) != null, "un vrai fusil à lunette")


# --- Passagère --------------------------------------------------------------------------

func test_concha_takes_the_wheel() -> void:
	var squad := _setup()
	var player := _world.player
	var v := _car(player.global_position + Vector3(4, 0, 0))
	await physics_frames(2)
	player.enter_vehicle(v)
	player.swap_seats()
	assert_false(player.is_passenger(), "personne à bord : elle garde le volant")
	var concha := squad.add_specialist(Specialists.CHAUFFEUSE, player.global_position)
	concha.board(v, squad.free_seat(v, concha))
	assert_eq(concha.seat, 0, "Concha a la place de devant")
	player.swap_seats()
	assert_true(player.is_passenger(), "Concha conduit")
	assert_true(v.is_player_driven(), "la voiture reste à elle (police, HUD)")
	assert_true(player.visual.position.x > 0.0 and concha.visual.position.x < 0.0, "places échangées")
	player.swap_seats()
	assert_false(player.is_passenger(), "elle reprend le volant")
	assert_true(player.visual.position.x < 0.0 and concha.visual.position.x > 0.0, "chacune à sa place")
	player.swap_seats()
	player.exit_vehicle()
	assert_true(player.chauffeur == null and player.vehicle == null, "descendue")


func test_passenger_shoots_behind() -> void:
	_setup()
	var player := _world.player
	var v := _car(player.global_position)
	await physics_frames(2)
	player.enter_vehicle(v)
	player.set_chauffeur(Chauffeur.new(v, null, _world.map))
	player.chauffeur.goal = v.global_position
	GameState.arsenal.lend(&"pm", 200)
	var crew := GangCrew.new()
	crew.map = _world.map
	add_node(crew)
	crew.process_mode = Node.PROCESS_MODE_DISABLED
	var g := Gangster.new()
	crew.add_child(g)
	var forward := player.camera_rig.get_yaw_basis() * Vector3.FORWARD
	# Pile dans son dos : à pied, elle ne le viserait pas.
	g.setup(crew, crew._member_look(), player.global_position - forward * 14.0, 0.0)
	crew.members.append(g)
	Input.action_press(&"attack")
	await physics_frames(50)
	assert_true(player.leaning, "le buste par la fenêtre")
	assert_true(player.combat.target() == g or not g.alive, "elle vise derrière elle")
	assert_true(g.health < Gangster.HEALTH, "et elle touche")
	Input.action_release(&"attack")
	player.set_chauffeur(null)
	assert_false(player.leaning, "rentrée")
	assert_true(player.combat.shown_target() == null, "au volant, plus d'arme")


func test_chauffeur_follows_the_road() -> void:
	_setup()
	var map := _world.map
	var from := _world.player.global_position
	var line := map.graph.route(Vector2(from.x, from.z), Vector2(from.x + 90.0, from.z + 60.0))
	assert_true(line.size() >= 2, "un itinéraire")
	while line.size() > 2 and line[0].distance_to(line[1]) < 0.5:
		line.remove_at(0)
	var way := (line[1] - line[0]).normalized()
	var v := _car(Vector3(line[0].x, from.y, line[0].y))
	v.global_transform = Transform3D(Basis.looking_at(Vector3(way.x, 0, way.y), Vector3.UP), v.global_position)
	await physics_frames(3)
	v.set_driver(_world.player)
	var pilot := RoadPilot.new(map, v)
	var goal := Vector3(line[line.size() - 1].x, from.y, line[line.size() - 1].y)
	var arrived := false
	for i in 1500:
		if pilot.drive(goal, 1.0 / 60.0, 12.0):
			arrived = true
			break
		await physics_frames(1)
	var left := Vector2(v.global_position.x - goal.x, v.global_position.z - goal.z).length()
	assert_true(arrived, "arrivée (reste %.0f m)" % left)
	assert_true(absf(v.speed) < 2.0, "arrêtée")


func test_ride_needs_the_car() -> void:
	_setup()
	_missions()
	var v := _car(_world.player.global_position + Vector3(4, 0, 0))
	await physics_frames(2)
	var step := StepRide.new()
	step.place = "Port"
	step.vehicle = &"voiture"
	_world.player.process_mode = Node.PROCESS_MODE_DISABLED
	var data := MissionData.new()
	data.id = &"test_course"
	data.steps = [StepTalk.new(), step]
	Missions.current.start(data)
	var run := Missions.current.run
	run.vehicles[&"voiture"] = v
	await physics_frames(3)
	assert_eq(run.step, 1, "la course commence")
	assert_true(_world.player.is_passenger(), "elle est montée à droite")
	assert_true(_world.player.chauffeur.locked, "et elle y reste")
	assert_true(GameState.arsenal.has(&"pm"), "arme prêtée")
	assert_true(step.behind(run).is_empty(), "pas de tueurs tant qu'elle n'a pas roulé")
	# Une trace de 100 m derrière elle : ils apparaissent dessus, loin.
	var at := Vector2(v.global_position.x, v.global_position.z)
	var trail := PackedVector2Array()
	for i in 21:
		trail.append(at - Vector2(100.0 - i * 5.0, 0.0))
	step._data(run)["trail"] = trail
	var spot := step.behind(run)
	assert_false(spot.is_empty(), "une place derrière elle")
	assert_true((spot[0] as Vector2).distance_to(at) >= StepRide.TRAIL_MIN, "hors de portée")
	assert_true(step._send(run, step._data(run)), "une berline part")
	assert_eq(step.active(run), 1)
	var killers: ChaseCar = step.cars(run)[0]
	assert_true(killers.is_threat() and killers.is_target_valid(), "une cible")
	killers.take_hit(ChaseCar.CREW_HEALTH + 1.0, Vector3.ZERO, Vector3.FORWARD, null)
	assert_eq(step.active(run), 0, "équipage abattu : ils abandonnent")
	_world.player.exit_vehicle()
	await physics_frames(2)
	assert_true(run.failed, "sautée en marche : raté")


# --- El Mudo embusqué ----------------------------------------------------------------------

func test_marksman_waits_for_the_first_shot() -> void:
	_setup()
	var at := _world.player.global_position
	var crew := GangCrew.new()
	crew.map = _world.map
	add_node(crew)
	crew.process_mode = Node.PROCESS_MODE_DISABLED
	var g := Gangster.new()
	crew.add_child(g)
	g.setup(crew, crew._member_look(), at + Vector3(0, 0, 20), 0.0)
	crew.members.append(g)
	var mudo := Marksman.post(tree.root, at + Vector3(0, 8, -10), g.global_position)
	mudo._cd = 0.0
	await physics_frames(40)
	assert_eq(g.health, Gangster.HEALTH, "bande calme : il attend")
	crew.hostile = true
	for i in 6:
		if g.alive:
			mudo._cd = 0.0
			await physics_frames(30)
	assert_false(g.alive, "elle ouvre le bal : il l'abat")
	mudo.free()



func test_perch_over_the_quay() -> void:
	var map := IslandTests._map()
	var quay: Vector3 = map.landmark("Quai du cargo")["position"]
	var perch := Marksman.find_perch(map, quay)
	assert_true(perch != Vector3.INF, "un perchoir au port")
	assert_true(perch.y - quay.y >= Marksman.PERCH_HEIGHT, "en hauteur (%.1f m)" % (perch.y - quay.y))


# --- Les invitations ------------------------------------------------------------------------

func test_caterer_villa_and_cameras() -> void:
	var map := IslandTests._map()
	var judge := Villas.heist_villa(map)
	var caterer := Villas.heist_villa(map, Villas.rank_of("traiteur"))
	assert_true(caterer >= 0 and caterer != judge, "une autre villa que celle du juge")
	var spots := Villas.heist_spots(map, caterer)
	var safe: Transform3D = spots["safe"]
	var front := safe * Vector3(0, 0, -0.8)
	assert_eq((spots["cameras"] as Array).size(), 2, "façade et portail")
	var gate_seen := false
	for i in 2:
		var cam := SecurityCamera.new()
		add_node(cam)
		cam.global_transform = spots["cameras"][i]
		var yaw := cam.global_rotation.y
		for k in 21:
			cam.rotation.y = yaw + lerpf(-StepVilla.SWEEP, StepVilla.SWEEP, k / 20.0)
			assert_false(cam.sees(front), "la caméra %d ne voit jamais le coffre" % i)
			gate_seen = gate_seen or cam.sees(spots["gate"])
	assert_true(gate_seen, "le portail est surveillé")


func test_camera_rings_and_luz_cuts() -> void:
	for with_luz: bool in [false, true]:
		_setup(Villas.heist_spots(IslandTests._map(), Villas.heist_villa(IslandTests._map(), 1))["center"])
		if with_luz:
			_done(&"chatarra_5")
		_missions()
		DayNight.night = 1.0
		_world.player.process_mode = Node.PROCESS_MODE_DISABLED
		var step := StepVilla.new()
		step.owner = "traiteur"
		step.cameras = true
		var run := _start(step)
		await physics_frames(2)
		assert_eq(step.eyes(run).size(), 2, "deux caméras")
		for g in step.crew(run).members:
			g.global_position += Vector3(0, 0, 300)
		step.crew(run).process_mode = Node.PROCESS_MODE_DISABLED
		var cam: SecurityCamera = step.eyes(run)[1]
		_world.player.global_position = cam.global_position - cam.global_basis.z * 6.0 - Vector3.UP * 2.5
		await physics_frames(100)
		assert_eq(bool(run.vars["alarme"]), not with_luz, "filmée : alarme, sauf si Luz est là (%s)" % with_luz)
		var was := _world
		cleanup()
		assert_true(was == null or not is_instance_valid(was), "monde rendu")


# --- Déguisement ---------------------------------------------------------------------------

func test_suspicion() -> void:
	var d := Disguise.new()
	for i in 60:
		d.step(0.1, true, 5.0, 5.0, false, false)
	assert_eq(d.suspicion, 0.0, "elle marche : rien")
	for i in 10:
		d.step(0.1, true, 5.0, 8.5, false, false)
	assert_true(d.suspicion > 0.3 and not d.blown, "elle court : ils tiquent")
	for i in 40:
		d.step(0.1, false, INF, 8.5, false, false)
	assert_eq(d.suspicion, 0.0, "hors de vue, ils oublient")
	assert_true(d.step(0.1, true, 5.0, 0.0, false, true), "une arme : démasquée tout de suite")
	assert_true(d.blown)


func test_waitress_outfit_is_a_gift() -> void:
	GameState.new_game()
	assert_false(Outfits.has(&"serveuse"))
	Outfits.give(&"serveuse")
	assert_true(Outfits.has(&"serveuse"), "à elle")
	assert_eq(Outfits.current(), Outfits.DEFAULT, "mais pas encore portée")
	assert_false(Disguise.fits([&"serveuse"]))
	Outfits.wear(&"serveuse")
	assert_true(Disguise.fits([&"serveuse"]))


func test_yacht_guards_and_service() -> void:
	var map := IslandTests._map()
	var step := load("res://data/missions/chucho_9.tres").steps[4] as StepServe
	assert_true(step != null, "l'étape du service")
	# Tout le monde sur le pont, à l'air libre : pas dans la cabine.
	for at: Vector2 in step.spots + StepServe.POSTS.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])):
		for deck: Array in SeasideBuilder.MAFIA_DECKS:
			var inside := absf(at.x) < float(deck[0]) * 0.5 + 0.2 and absf(at.y - float(deck[4])) < float(deck[2]) * 0.5 + 0.2
			assert_false(inside, "(%.1f, %.1f) hors de la superstructure" % [at.x, at.y])
	assert_eq(step.spots.size(), step.gossip.size(), "un ragot par arrêt")
	assert_eq(step.spots.size(), step.spot_texts.size())
	_setup(StepServe.deck(map, step.spots[0]))
	_missions()
	var run := _start(step)
	await physics_frames(3)
	var guards := step.guards(run)
	assert_eq(guards.members.size(), 4, "quatre gorilles")
	assert_eq(Outfits.current(), &"serveuse", "en tenue")
	assert_true(guards.is_fooled(), "ils la prennent pour la serveuse")
	await physics_frames(60)
	assert_false(guards.hostile, "elle passe")
	_world.player.global_position = StepServe.deck(map, step.spots[0]) + Vector3.UP * 0.05
	_world.player.velocity = Vector3.ZERO
	await physics_frames(200)
	assert_eq(step.done_count(run), 1, "première tournée servie")
	# Sans la tenue : ils tirent.
	Outfits.wear(Outfits.DEFAULT)
	await physics_frames(60)
	assert_true(guards.hostile and run.failed, "la Chispa en personne : raté")


## « Réessayer » : ni l'ancienne recrue (encore là, bientôt libérée), ni les
## anciens gardes qui l'ont démasquée.
func test_retry_starts_fresh() -> void:
	var map := IslandTests._map()
	_setup(StepServe.deck(map, Vector2(2.8, 14.6)))
	_missions()
	var data := MissionData.new()
	data.id = &"test_reprise"
	var meet := StepMeet.new()
	meet.role = Specialists.PIRATE
	meet.place = "Pontons"
	meet.sidewalk = false
	var cover := StepCover.new()
	cover.place = "Quai du cargo"
	cover.count = 2
	cover.open_ground = true
	data.steps = [meet, cover, load("res://data/missions/chucho_9.tres").steps[4]]
	for i in 3:
		Missions.current.start(data)
		var run := Missions.current.run
		run.step = i
		run.save_checkpoint()
		Missions.current._begin_step(false)
		await physics_frames(3)
		assert_false(run.failed, "étape %d : partie (%s)" % [i, run.fail_reason])
		if i == 2:
			(data.steps[i] as StepServe).guards(run).disguise.blown = true
			await physics_frames(3)
			assert_true(run.failed, "démasquée")
		else:
			Missions.current.fail("essai")
		Missions.current.retry()
		await physics_frames(10)
		assert_false(run.failed, "étape %d : reprise (%s)" % [i, run.fail_reason])
		if i == 1:
			assert_true(cover.sniper(run) != null, "El Mudo est revenu")
		Missions.current.abandon()
		await physics_frames(2)


func test_ride_layout() -> void:
	var ride: Dictionary = TouchControls.ride_layout()
	var actions: Array = (ride["buttons"] as Array).map(func(b: Dictionary) -> StringName: return b["action"])
	assert_true(actions.has(&"attack") and actions.has(&"interact"), "tirer et sortir")
	assert_false(actions.has(&"accelerate"), "pas de pédales : elle ne conduit pas")
