extends TestSuite
## Jalon « Vie » (4/6) : urgences (feu, malaise, contrôle de police), secours
## qui viennent par la route et font leur travail.

const IslandTests := preload("res://tests/unit/test_island.gd")
const DT := 1.0 / 60.0


## Circulation en marche (ses véhicules en sont les enfants : à l'arrêt, ils
## seraient figés), urgences pas à pas (`_process` appelé ici).
func _setup() -> Dictionary:
	var map := IslandTests._map()
	var traffic := Traffic.new()
	traffic.map = map
	add_node(traffic)
	var peds := Pedestrians.new()
	peds.map = map
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	traffic.pedestrians = peds
	var heroine := Node3D.new()
	add_node(heroine)
	heroine.global_position = map.landmark("Centre-ville")["position"]
	traffic._player_pos = heroine.global_position
	var em := Emergencies.new()
	em.map = map
	em.traffic = traffic
	em.pedestrians = peds
	em.target = heroine
	em.auto = false
	em.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(em)
	return {"map": map, "traffic": traffic, "peds": peds, "heroine": heroine, "em": em}


## Le tirage : pas de contrôle de police quand elle est recherchée.
func test_kinds() -> void:
	var em := Emergencies.new()
	for k in 200:
		assert_true(em.pick_kind(k % 2 == 0, 2) != &"bagarre")
	var seen := {}
	for k in 300:
		seen[em.pick_kind(true, 0)] = true
	assert_eq(seen.size(), 3)
	em.free()


## Les secours roulent jusqu'au feu, l'éteignent et repartent.
func test_firefighters_put_out_a_bin_fire() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var fire := em.start(&"feu", null) as FireIncident
	assert_true(fire != null, "un feu de poubelle")
	if fire == null:
		return
	var d := fire.global_position.distance_to((w["heroine"] as Node3D).global_position)
	assert_between(d, Emergencies.NEAR - 15.0, Emergencies.FAR + 15.0)
	assert_true(_send(em, fire), "le camion part")
	var truck := fire.responder
	_ground(truck.vehicle.global_position)
	assert_true(truck.vehicle.data.body_style == &"fire")
	assert_true(truck.vehicle.siren_on, "sirène")
	var traffic: Traffic = w["traffic"]
	var arrived := false
	var sprayed := false
	for frame in int(150.0 / DT):
		await physics_frames(1)
		em._process(DT)
		if truck.arrived():
			arrived = true
		if fire.phase == FireIncident.Phase.SPRAY:
			sprayed = true
		if fire.finished:
			break
	assert_true(arrived, "le camion est arrivé")
	assert_true(sprayed, "les lances ont arrosé")
	assert_true(fire.finished, "feu éteint")
	assert_eq(fire.strength, 0.0)
	assert_eq(truck.task, ResponderCar.Task.LEAVING, "il repart")
	assert_true(fire.crew.is_empty(), "les pompiers sont remontés")


## Garé puis poussé en arrière (une voiture le heurte) : il s'arrête au lieu
## de repartir à reculons (le frein recule quand on roule en arrière).
func test_parked_truck_pushed_back_stops() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var fire := em.start(&"feu", null) as FireIncident
	assert_true(fire != null and _send(em, fire), "le camion part")
	if fire == null or fire.responder == null:
		return
	var truck := fire.responder
	_ground(truck.vehicle.global_position)
	await physics_frames(2)
	truck.task = ResponderCar.Task.PARKED
	var back := truck.vehicle.global_transform.basis.z
	truck.vehicle.linear_velocity = back * 7.0
	await physics_frames(2)
	assert_true(truck.vehicle.speed < -1.0, "il recule (%.1f m/s)" % truck.vehicle.speed)
	var start := truck.vehicle.global_position
	for frame in int(4.0 / DT):
		await physics_frames(1)
	assert_true(absf(truck.vehicle.speed) < 0.5, "arrêté (%.1f m/s)" % truck.vehicle.speed)
	assert_true(truck.vehicle.global_position.distance_to(start) < 12.0, "il n'est pas reparti (%.0f m)" % truck.vehicle.global_position.distance_to(start))


## L'ambulance charge la victime et repart sirène hurlante.
func test_ambulance_picks_up_a_patient() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var med := em.start(&"malaise", null) as MedicalIncident
	assert_true(med != null, "quelqu'un à terre")
	if med == null:
		return
	assert_eq(med.victim.get_target_pose(), CharacterVisual.Pose.LIE)
	assert_eq(med.witness.get_target_pose(), CharacterVisual.Pose.PHONE, "un témoin appelle")
	assert_true(_send(em, med), "l'ambulance part")
	_ground(med.responder.vehicle.global_position)
	var traffic: Traffic = w["traffic"]
	var carried := false
	for frame in int(160.0 / DT):
		await physics_frames(1)
		em._process(DT)
		if med.phase == MedicalIncident.Phase.CARRY:
			carried = true
		if med.finished:
			break
	assert_true(carried, "sur la civière")
	assert_true(med.finished, "chargé")
	assert_true(med.responder.vehicle.siren_on, "repart sirène hurlante")


## Un passant tué : l'ambulance vient parfois le chercher ; la victime de la
## rue disparaît sur la civière.
func test_dead_pedestrian_can_be_picked_up() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var peds: Pedestrians = w["peds"]
	var at: Vector3 = (w["heroine"] as Node3D).global_position + Vector3(10, 0, 0)
	var ped := peds.spawn_fleeing(CharacterLook.random(&"moyen", RandomNumberGenerator.new()), at, 0.0, at + Vector3.ONE, false)
	ped.alive = false
	var before := em.incidents.size()
	for k in 20:
		em._on_stimulus(&"mort", at, 25.0, ped)
		if em.incidents.size() > before:
			break
	assert_eq(em.incidents.size(), before + 1, "une ambulance est appelée")
	var med := em.incidents.back() as MedicalIncident
	assert_true(med.body == ped)
	assert_eq(med.label(), "blessé")


## Le contrôle : suspect contre le mur, voiture de patrouille aux gyrophares ;
## il détale, se fait rattraper, tout le monde monte en voiture.
func test_police_stop_plays_out() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var stop := em.start(&"bagarre", null) as ArrestIncident
	assert_true(stop != null, "un contrôle")
	if stop == null:
		return
	assert_eq(stop.suspect.get_target_pose(), CharacterVisual.Pose.HANDS_UP)
	assert_true(is_instance_valid(stop.car))
	assert_true(stop.car.data.is_police())
	var phases := {}
	for frame in int(60.0 / DT):
		stop.tick(DT)
		phases[stop.phase] = true
		if stop.finished:
			break
	assert_true(phases.has(ArrestIncident.Phase.BREAK), "il détale")
	assert_true(phases.has(ArrestIncident.Phase.SCUFFLE), "il se fait rattraper")
	assert_true(stop.finished, "tout le monde en voiture")


## Un coup de feu à côté : le contrôle se disperse (des passants qui fuient).
func test_gunshot_scatters_the_stop() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var peds: Pedestrians = w["peds"]
	var stop := em.start(&"bagarre", null) as ArrestIncident
	if stop == null:
		assert_true(false, "pas de contrôle")
		return
	var before := peds.active_count()
	em._on_stimulus(&"coup_de_feu", stop.global_position + Vector3(5, 0, 0), 40.0, null)
	assert_true(stop.finished)
	assert_eq(peds.active_count(), before + 3, "suspect et agents s'enfuient")


## Une voiture qui saute : son épave brûle, les pompiers sont appelés.
func test_exploded_car_calls_firefighters() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var car := Vehicle.create(load("res://data/vehicles/sedanita.tres"))
	car.position = (w["heroine"] as Node3D).global_position + Vector3(0, 0.5, 12)
	add_node(car)
	em._on_vehicle_exploded(car)
	assert_eq(em.incidents.size(), 1)
	var fire := em.incidents[0] as FireIncident
	assert_true(fire.from_wreck)
	assert_eq(fire.responder_file(), "bomba_furiosa")
	em._on_vehicle_exploded(car)
	assert_eq(em.incidents.size(), 1, "un seul feu par épave")


# --- Les petites histoires (étape 5) ----------------------------------------------

## Pas de mariage ni de tournage la nuit ; les histoires ne comptent pas
## dans le plafond des urgences.
func test_story_kinds() -> void:
	var em := Emergencies.new()
	var seen := {}
	for k in 300:
		var kind := em.pick_story(true)
		assert_false(kind in Emergencies.DAY_STORIES, "la nuit : %s" % kind)
		seen[em.pick_story(false)] = true
	assert_eq(seen.size(), StreetStory.KINDS.size(), "le jour, toutes")
	em.free()


## Une histoire posée près d'elle : ses personnages, ses répliques.
func test_wedding_has_cast_and_lines() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var heroine: Node3D = w["heroine"]
	var wedding := em.start(&"mariage", null) as StreetStory
	assert_true(wedding != null, "un mariage")
	if wedding == null:
		return
	assert_eq(wedding.cast.size(), 6, "les mariés et quatre invités")
	assert_eq(wedding.responder_file(), "", "pas de secours")
	var toasts: Array[String] = []
	var on_toast := func(t: String) -> void: toasts.append(t)
	EventBus.toast_requested.connect(on_toast)
	wedding.tick(DT)
	assert_true(toasts.is_empty(), "trop loin pour entendre")
	heroine.global_position = wedding.global_position + Vector3(6, 0, 0)
	wedding.tick(DT)
	wedding.tick(StreetStory.LINE_EVERY + 0.1)
	EventBus.toast_requested.disconnect(on_toast)
	assert_eq(toasts.size(), 2, "une réplique de temps en temps")
	assert_true(toasts[0] != toasts[1], "pas deux fois la même")
	var dancers := 0
	for c: Dictionary in wedding.cast:
		if (c["visual"] as CharacterVisual).get_target_pose() == CharacterVisual.Pose.DANCE:
			dancers += 1
	assert_eq(dancers, 4, "les invités dansent")


## Le vol de sac : quand elle approche, le voleur détale ; abattu, il laisse
## tomber le sac.
func test_bag_snatcher_drops_the_bag() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var heroine: Node3D = w["heroine"]
	var pickups := Pickups.new()
	pickups.map = w["map"]
	add_node(pickups)
	em.pickups = pickups
	var story := em.start(&"voleur", null) as StreetStory
	if story == null:
		assert_true(false, "pas d'histoire")
		return
	story.tick(DT)
	assert_eq(story.runner, null, "elle est loin : rien")
	heroine.global_position = story.global_position + Vector3(12, 0, 0)
	story.tick(DT)
	assert_true(story.runner != null, "le voleur détale")
	assert_true(story.runner.alive)
	var before := pickups.count()
	story.runner.alive = false
	story.tick(DT)
	assert_true(story.finished)
	assert_eq(pickups.count(), before + 1, "le sac tombe")
	assert_between(pickups.total(), 60, 150, "de l'argent dedans")


## Le vendeur de montres : rester devant lui coûte 20 $ et il file.
func test_watch_seller_scams_her() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var heroine: Node3D = w["heroine"]
	GameState.new_game()
	var story := em.start(&"montres", null) as StreetStory
	if story == null:
		assert_true(false, "pas d'histoire")
		return
	var money := GameState.money
	heroine.global_position = story.global_position + Vector3(2, 0, 0)
	for k in 10:
		story.tick(0.3)
	assert_eq(GameState.money, money - StreetStory.SCAM_PRICE, "20 $ pour l'avoir regardée")
	assert_true(story.runner != null, "il file")
	GameState.new_game()


## Un coup de feu à côté : la noce s'enfuit.
func test_gunshot_scatters_a_story() -> void:
	var w := _setup()
	var em: Emergencies = w["em"]
	var peds: Pedestrians = w["peds"]
	var story := em.start(&"predicateur", null) as StreetStory
	if story == null:
		assert_true(false, "pas d'histoire")
		return
	var before := peds.active_count()
	em._on_stimulus(&"coup_de_feu", story.global_position + Vector3(4, 0, 0), 40.0, null)
	assert_true(story.finished)
	assert_eq(peds.active_count(), before + 4, "le prédicateur et ses fidèles s'enfuient")


func _send(em: Emergencies, inc: Incident) -> bool:
	for attempt in 10:
		if em.send_responder(inc, 60.0, 140.0, null):
			return true
	return false


## Pas de décor construit dans les tests : un grand sol plat à la hauteur où
## part le véhicule (posé avant d'entrer dans la scène).
func _ground(at: Vector3) -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(800.0, 1.0, 800.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position = at - Vector3(0.0, 0.5, 0.0)
	add_node(ground)
