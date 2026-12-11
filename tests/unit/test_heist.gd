extends TestSuite
## Braquages (J8) : la Banque Centrale et la bijouterie Oro Puro, placées au
## centre-ville, où l'on entre par la porte ; employés et clients à
## l'intérieur ; la porte de la chambre forte qui bloque puis s'ouvre ;
## vitrines à casser, caméras, alarme, butin marqué revendu chez Don Chatarra.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")
const BANK_KINDS: Array[StringName] = [&"banque", &"bijouterie"]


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


static func _service(map: IslandMap, kind: StringName) -> IslandMap.Service:
	for svc in map.services:
		if svc.kind == kind:
			return svc
	return null


func test_bank_and_jeweller_are_downtown() -> void:
	var map := _map()
	var downtown := Vector2.INF
	for l: Dictionary in L.LANDMARKS:
		if l["name"] == "Centre-ville":
			downtown = l["at"]
	for kind in BANK_KINDS:
		var svc := _service(map, kind)
		assert_true(svc != null, "%s placée" % kind)
		if svc == null:
			continue
		var d := Vector2(svc.position.x, svc.position.z).distance_to(downtown)
		assert_true(d < 320.0, "%s au centre-ville (%.0f m)" % [svc.name, d])
	assert_eq(_service(map, &"banque").name, "Banque Centrale", "nom de la banque")
	assert_eq(_service(map, &"bijouterie").name, "Bijouterie Oro Puro", "nom de la bijouterie")


## Les bâtiments d'avant le J8 n'ont pas bougé (ajoutés en fin de liste).
func test_earlier_services_did_not_move() -> void:
	var map := _map()
	var kinds: Array[StringName] = []
	for svc in map.services:
		kinds.append(svc.kind)
	assert_true(kinds.find(&"banque") > kinds.find(&"centre_commercial"), "la banque vient après le centre commercial")


func test_inside_is_walkable_from_the_door() -> void:
	var map := _map()
	var space := await _bodies(map)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	for kind in BANK_KINDS:
		var svc := _service(map, kind)
		var xf := svc.transform()
		var fz := LandmarkModel.facade_z(kind)
		# Dans l'axe de la porte, de la rue jusqu'au fond du hall : rien ne bloque.
		var outside := xf * Vector3(0, 1.0, fz - 4.0)
		var hall := xf * Vector3(0, 1.0, fz + 3.0)
		var ray := PhysicsRayQueryParameters3D.create(outside, hall, 1)
		assert_true(space.intersect_ray(ray).is_empty(), "%s : on entre par la porte" % svc.name)
		# Le sol du hall porte (rayon vers le bas).
		ray = PhysicsRayQueryParameters3D.create(hall, hall + Vector3.DOWN * 3.0, 1)
		var hit := space.intersect_ray(ray)
		assert_true(not hit.is_empty() and absf(hit["position"].y - svc.position.y) < 0.15, "%s : plancher du hall" % svc.name)
		# Les murs à côté de la porte arrêtent.
		ray = PhysicsRayQueryParameters3D.create(xf * Vector3(5.0, 1.0, fz - 3.0), xf * Vector3(5.0, 1.0, fz + 3.0), 1)
		assert_false(space.intersect_ray(ray).is_empty(), "%s : la façade est pleine à côté de la porte" % svc.name)
		var pts := LandmarkModel.bank_points() if kind == &"banque" else LandmarkModel.jewel_points()
		for p: Array in pts:
			query.transform = Transform3D(Basis.IDENTITY, xf * (p[0] as Vector3) + Vector3.UP * 0.95)
			assert_true(space.intersect_shape(query, 1).is_empty(), "%s : place libre pour %s en %s" % [svc.name, p[3], p[0]])
	var jewel := _service(map, &"bijouterie")
	for at in LandmarkModel.jewel_cases():
		var p := jewel.transform() * at
		var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.5, p, 1)
		var top := space.intersect_ray(down)
		assert_true(not top.is_empty() and top["position"].y > p.y + 0.7, "vitrine pleine en %s" % at)


func test_vault_door_blocks_then_opens() -> void:
	var map := _map()
	var svc := _service(map, &"banque")
	var vault := BankVault.create(svc.transform())
	add_node(vault)
	var space := await _bodies(map)
	assert_eq(BankVault.current, vault, "porte connue du jeu")
	var xf := svc.transform()
	var r := LandmarkModel.vault_rect()
	var before := xf * Vector3(r.get_center().x, 1.2, LandmarkModel.BANK_PARTITION - 2.0)
	var inside := xf * Vector3(r.get_center().x, 1.2, r.get_center().y)
	var ray := PhysicsRayQueryParameters3D.create(before, inside, 1)
	assert_false(space.intersect_ray(ray).is_empty(), "porte fermée : la chambre forte est close")
	vault.open()
	await physics_frames(int(BankVault.OPEN_TIME * 60.0) + 10)
	assert_true(vault.is_open, "ouverte")
	assert_true(space.intersect_ray(ray).is_empty(), "porte ouverte : on entre dans la chambre forte")
	vault.close()
	await physics_frames(3)
	assert_false(space.intersect_ray(ray).is_empty(), "refermée")


func test_staff_and_customers_wait_inside() -> void:
	var map := _map()
	var counts := {}
	for point in map.scenario_points:
		if point.kind in [&"guichetier", &"client_banque", &"bijoutier", &"client_bijou"]:
			counts[point.kind] = counts.get(point.kind, 0) + 1
			assert_true(point.indoor, "%s : à l'intérieur" % point.kind)
			assert_true(point.exit != Vector3.ZERO, "%s : ressort par la porte" % point.kind)
	assert_eq(counts.get(&"guichetier", 0), 4, "quatre guichetiers")
	assert_true(counts.get(&"client_banque", 0) >= 4, "des clients à la banque")
	assert_eq(counts.get(&"bijoutier", 0), 1, "le bijoutier")
	assert_true(Pedestrians.POINT_STYLES.has(&"guichetier"), "guichetiers en costume")


## Les deux bâtiments (collisions) posés dans un monde de test.
func _bodies(map: IslandMap) -> PhysicsDirectSpaceState3D:
	for kind in BANK_KINDS:
		var svc := _service(map, kind)
		var built := LandmarkModel.build(kind, svc.foundation, 0)
		var body := StaticBody3D.new()
		body.transform = svc.transform()
		for pair: Array in built["shapes"]:
			var cs := CollisionShape3D.new()
			cs.shape = pair[0]
			cs.transform = pair[1]
			body.add_child(cs)
		add_node(body)
	await physics_frames(2)
	return tree.root.world_3d.direct_space_state


func test_floor_inside_is_the_building_floor() -> void:
	var map := _map()
	for kind in BANK_KINDS:
		var svc := _service(map, kind)
		var xf := svc.transform()
		var fz := LandmarkModel.facade_z(kind)
		for local: Vector3 in [Vector3(0, 0, fz + 2.0), Vector3(-3.0, 0, 1.0), Vector3(2.0, 0, LandmarkModel.size_of(kind).z * 0.5 - 1.0)]:
			var p := xf * local
			assert_almost(map.ground_at(p.x, p.z), svc.position.y, 0.01, "%s : plancher en %s" % [svc.name, local])
		var out := xf * Vector3(0, 0, fz - 8.0)
		assert_true(absf(map.ground_at(out.x, out.z) - map.height_at(out.x, out.z)) < 2.0 or map.road_clearance_at(out.x, out.z).x <= 0.0,
				"%s : dehors, le terrain" % svc.name)


func test_cases_break_only_during_a_heist() -> void:
	var map := _map()
	var site := HeistSite.create(_service(map, &"bijouterie"))
	add_node(site)
	assert_eq(site.cases.size(), LandmarkModel.jewel_cases().size(), "une vitrine par meuble")
	assert_eq(site.cameras.size(), 3, "trois caméras")
	var c := site.cases[0]
	assert_false(c.is_target_valid(), "hors braquage, ce n'est pas une cible")
	site.arm(true)
	assert_true(c.is_target_valid(), "pendant le braquage, oui")
	assert_false(c.take_hit(5.0, Vector3.ZERO, Vector3.FORWARD, null), "une vitrine ne meurt pas")
	assert_true(c.broken, "un coup la casse")
	assert_eq(site.broken_cases(), 1, "comptée")
	assert_false(c.is_target_valid(), "cassée : plus une cible")
	site.repair()
	assert_eq(site.broken_cases(), 0, "réparée")


func test_camera_films_what_is_in_front() -> void:
	var map := _map()
	var space := await _bodies(map)
	assert_true(space != null, "monde")
	var site := HeistSite.create(_service(map, &"bijouterie"))
	add_node(site)
	await physics_frames(2)
	var fz := LandmarkModel.facade_z(&"bijouterie")
	var shop_floor := site.global_transform * Vector3(0, 0, fz + 3.5)
	assert_true(site.filmed(shop_floor), "au milieu de la boutique, elle est filmée")
	var street := site.global_transform * Vector3(0, 0, fz - 12.0)
	assert_false(site.filmed(street), "dans la rue, non (les murs)")
	for cam in site.cameras:
		cam.armed = true
		cam.take_hit(1.0, Vector3.ZERO, Vector3.FORWARD, null)
	assert_false(site.filmed(shop_floor), "caméras cassées : plus filmée")
	assert_eq(site.working_cameras(), 0, "aucune en état")


## Le casse de la bijouterie, du début à la revente chez Don Chatarra.
func test_jewel_heist_and_fence() -> void:
	var missions := _missions()
	var map := _world.map
	var site := HeistSite.create(_service(map, &"bijouterie"))
	add_node(site)
	var data := MissionData.new()
	data.id = &"test_bijoux"
	var heist := StepHeist.new()
	heist.building = "Bijouterie Oro Puro"
	heist.need = 3
	heist.guards = false
	heist.text = "Casse"
	var fence := StepFence.new()
	fence.text = "Écoule"
	data.steps = [heist, fence]
	var inside := site.global_transform * Vector3(0, 0, LandmarkModel.facade_z(&"bijouterie") + 3.5)
	_place(inside + Vector3.UP * 0.1)
	missions.start(data)
	await physics_frames(2)
	assert_true(site.cases[0].is_target_valid(), "vitrines armées")
	for i in 3:
		site.cases[i].smash()
	await physics_frames(2)
	var run := missions.run
	assert_eq(int(run.vars["butin"]), 3 * JewelCase.VALUE, "trois vitrines dans le sac")
	assert_true(bool(run.vars["alarme"]), "l'alarme sonne")
	assert_true(GameState.wanted.stars >= heist.alarm_stars, "la police arrive")
	assert_eq(run.step, 0, "pas fini tant qu'elle est dedans")
	assert_true(heist.objective(run).begins_with(heist.out_text), "consigne : sors")
	_place(site.global_transform * Vector3(0, 0, -30.0))
	await physics_frames(2)
	assert_eq(run.step, 1, "dehors avec le sac : place au receleur")
	assert_false(site.cases[3].is_target_valid(), "vitrines désarmées après le casse")
	var spot := fence.spot(run)
	_place(spot)
	await physics_frames(2)
	assert_true(missions.is_running(), "recherchée : Don Chatarra ne reçoit pas")
	assert_eq(fence.objective(run), fence.wanted_text, "consigne : sème les flics")
	GameState.wanted.clear(&"test")
	var money := GameState.money
	await physics_frames(2)
	assert_false(missions.is_running(), "butin écoulé")
	assert_eq(GameState.money - money, roundi(3 * JewelCase.VALUE * 0.7), "moins 30 % de commission")


func test_jewel_heist_follows_the_port() -> void:
	var missions := _missions()
	for data in MissionCatalog.load_all():
		if data.act <= 2:
			GameState.flags[data.flag()] = true
	GameState.flags.erase("mission_chucho_4")
	missions._update_givers()
	var offered := missions.available_for(&"chucho")
	assert_true(offered == null or offered.id != &"chucho_5", "pas avant le cargo")
	GameState.flags["mission_chucho_4"] = true
	missions._update_givers()
	offered = missions.available_for(&"chucho")
	assert_true(offered != null and offered.id == &"chucho_5", "après le cargo : Oro Puro")
	var steps: Array = offered.steps
	assert_true(steps.any(func(st: Variant) -> bool: return st is StepHeist), "un casse")
	assert_true(steps.back() is StepFence, "fini chez le receleur")


func test_armor_stops_most_damage() -> void:
	var data := load("res://data/vehicles/blindado.tres") as VehicleData
	assert_true(data.armor > 0.5, "le fourgon est blindé")
	assert_false(VehicleCatalog.PATHS.has(data.resource_path), "jamais tiré au hasard dans la circulation")
	assert_true(BlenderModel.exists(VehicleModel.model_path(data)), "modèle Blender")
	var v := Vehicle.create(data)
	add_node(v)
	v.damage(0.5)
	assert_almost(v.health, 1.0 - 0.5 * (1.0 - data.armor), 0.001, "le blindage arrête l'essentiel")
	var plain := Vehicle.create(load("res://data/vehicles/furgon.tres"))
	add_node(plain)
	plain.damage(0.5)
	assert_almost(plain.health, 0.5, 0.001, "une camionnette ordinaire prend tout")


## Le fourgon blindé : dans la circulation, gardé de loin, arrêté, convoyeurs,
## perceuse, butin ; retiré de la circulation à la fin de la mission.
func test_armored_van_heist() -> void:
	var missions := _missions()
	var traffic := _traffic()
	var data := MissionData.new()
	data.id = &"test_fourgon"
	var step := StepArmoredVan.new()
	step.place = "Banque Centrale"
	step.model = load("res://data/vehicles/blindado.tres")
	step.drill_time = 1.0
	step.guards = 2
	step.text = "Fourgon"
	var fence := StepFence.new()
	fence.text = "Écoule"
	data.steps = [step, fence]
	missions.start(data)
	await physics_frames(2)
	var run := missions.run
	var node := step.van(run)
	assert_true(node != null and node.is_valid(), "le fourgon roule")
	assert_true(traffic.cars().has(node.car), "dans la circulation")
	assert_eq(node.van.data.display_name, "Fortaleza Blindado", "le bon fourgon")
	assert_eq(step.objective(run), step.stop_text, "consigne : arrête-le")
	# Loin d'elle, la circulation ne le retire pas.
	traffic._player_pos = node.van.global_position + Vector3(0, 0, 300)
	traffic._tick()
	assert_true(node.is_valid(), "gardé de loin")
	# Arrêté : le chauffeur file, les convoyeurs sortent, l'alarme part.
	_place(node.van.global_position + Vector3(6, 0, 0))
	node.stop(_world.player.global_position)
	await physics_frames(2)
	assert_eq(node.phase, ArmoredVan.Phase.STOPPED, "arrêté")
	assert_eq(node.car.mode, TrafficCar.Mode.GONE, "le chauffeur est parti")
	assert_eq(node.guards_left(), 2, "deux convoyeurs")
	assert_true(node.guards.hostile, "ils tirent")
	assert_true(GameState.wanted.stars >= step.alarm_stars, "la radio a prévenu la police")
	node.guards.process_mode = Node.PROCESS_MODE_DISABLED
	_place(node.rear_point())
	# Pas de sol dans ce monde réduit : elle reste où on la pose.
	_world.player.process_mode = Node.PROCESS_MODE_DISABLED
	await physics_frames(20)
	assert_true(node.drill > 0.0, "la perceuse tourne")
	assert_true(step.objective(run).begins_with(step.drill_text), "consigne : perce")
	await physics_frames(60)
	assert_eq(run.step, 1, "portes percées")
	assert_eq(int(run.vars["butin"]), step.loot, "les sacs dans le butin")
	var car := node.car
	missions.abandon()
	await physics_frames(2)
	var still := false
	for c in traffic.cars():
		if is_instance_valid(car) and c == car:
			still = true
	assert_false(still, "le fourgon quitte la circulation avec la mission")


func test_armored_van_can_escape() -> void:
	var missions := _missions()
	_traffic()
	var data := MissionData.new()
	data.id = &"test_fuite"
	var step := StepArmoredVan.new()
	step.place = "Banque Centrale"
	step.model = load("res://data/vehicles/blindado.tres")
	data.steps = [step]
	missions.start(data)
	await physics_frames(2)
	var node := step.van(missions.run)
	assert_true(missions.is_running(), "loin au départ : rien de raté")
	_place(node.van.global_position + Vector3(20.0, 0, 0))
	await physics_frames(2)
	_place(node.van.global_position + Vector3(StepArmoredVan.ESCAPE + 50.0, 0, 0))
	await physics_frames(3)
	assert_true(missions.run == null or missions.run.failed, "semée : raté")


func test_van_follows_the_jewels() -> void:
	var missions := _missions()
	for d in MissionCatalog.load_all():
		if d.act <= 2:
			GameState.flags[d.flag()] = true
	missions._update_givers()
	assert_true(missions.available_for(&"fredo") == null, "Fredo attend la bijouterie")
	GameState.flags["mission_chucho_5"] = true
	missions._update_givers()
	var offered := missions.available_for(&"fredo")
	assert_true(offered != null and offered.id == &"fredo_3", "puis le fourgon Fortaleza")


func test_heist_villa_is_set_up() -> void:
	var map := _map()
	var vi := Villas.heist_villa(map)
	assert_true(vi >= 0, "une villa à piscine dans Les Hauts")
	assert_eq(Villas.heist_villa(map), vi, "toujours la même")
	var spots := Villas.heist_spots(map, vi)
	var villa: Dictionary = map.villas[vi]
	var frame: Transform3D = villa["frame"]
	var garden := map.gardens[villa["garden"]]
	var house := map.buildings[garden.building]
	var inside := func(p: Vector3) -> bool:
		var local := frame.affine_inverse() * p
		return absf(local.x) < garden.half_width and local.z > house.size.z * 0.5 \
				and local.z < house.size.z * 0.5 + garden.depth
	var safe: Transform3D = spots["safe"]
	var safe_front := safe * Vector3(0, 0, -HeistSafe.SIZE.z * 0.5 - 0.7)
	var posts: Array = spots["posts"]
	assert_true(inside.call(posts[0]) and inside.call(posts[2]), "deux vigiles dans le jardin")
	assert_false(inside.call(posts[1]), "un devant le portail")
	for post: Vector3 in posts:
		assert_true(post.distance_to(safe_front) > StepVilla.SIGHT_NIGHT + StepVilla.PACE,
				"de nuit, le coffre est hors de vue du poste %s" % post)
	assert_true(inside.call(safe.origin), "coffre dans le jardin")
	assert_false(inside.call(spots["gate"]), "on arrive par la rue")
	var pool: Transform3D = villa["pool"]
	var size: Vector2 = villa["pool_size"]
	var rel := pool.affine_inverse() * safe.origin
	assert_false(absf(rel.x) < size.x * 0.5 + 0.5 and absf(rel.z) < size.y * 0.5 + 0.5, "le coffre n'est pas dans la piscine")
	# La porte du coffre regarde le jardin (+Z du repère du jardin).
	assert_true((-safe.basis.z).dot(frame.basis.z) > 0.9, "porte du coffre vers le jardin")


## Le cambriolage : vu de dos, pas d'alarme ; vu de face, l'alarme ; le
## coffre percé, le butin ; fini loin du coffre.
func test_villa_burglary() -> void:
	var missions := _missions()
	DayNight.night = 1.0
	var data := MissionData.new()
	data.id = &"test_villa"
	var step := StepVilla.new()
	step.drill_time = 1.0
	step.text = "Villa"
	data.steps = [step]
	missions.start(data)
	await physics_frames(2)
	var run := missions.run
	var guards := step.crew(run)
	var box := step.safe(run)
	assert_true(guards != null and guards.members.size() == 3, "trois vigiles")
	assert_true(box != null, "le coffre")
	guards.process_mode = Node.PROCESS_MODE_DISABLED
	await physics_frames(2)
	var g: Gangster = guards.members[0]
	# Les deux autres, loin : on regarde celui-là seul.
	for i in range(1, guards.members.size()):
		guards.members[i].global_position += Vector3(0, 0, 200)
	var behind := g.global_position + g.global_basis.z * 4.0
	var front := g.global_position - g.global_basis.z * 4.0
	var far := g.global_position - g.global_basis.z * (StepVilla.SIGHT_NIGHT + 3.0)
	assert_false(step.spotted(run, behind), "dans son dos, il ne la voit pas")
	assert_false(step.spotted(run, far), "trop loin dans la nuit")
	assert_true(step.spotted(run, front), "devant lui, si")
	_place(box.front())
	_world.player.process_mode = Node.PROCESS_MODE_DISABLED
	g.global_position += Vector3(0, 0, 200)
	await physics_frames(80)
	assert_true(box.opened, "coffre percé")
	assert_eq(int(run.vars["butin"]), step.loot, "le butin dans le sac")
	assert_false(bool(run.vars["alarme"]), "sans se faire voir : pas d'alarme")
	assert_eq(GameState.wanted.stars, 0, "pas d'étoile")
	_world.player.process_mode = Node.PROCESS_MODE_INHERIT
	_place(box.global_position + Vector3(StepVilla.LEAVE + 5.0, 0, 0))
	await physics_frames(2)
	assert_false(missions.is_running(), "loin du coffre : réussi")
	DayNight.night = 0.0


func test_villa_alarm_when_seen() -> void:
	var missions := _missions()
	DayNight.night = 1.0
	var data := MissionData.new()
	data.id = &"test_villa_vue"
	var step := StepVilla.new()
	data.steps = [step]
	missions.start(data)
	await physics_frames(2)
	var run := missions.run
	var g: Gangster = step.crew(run).members[1]
	_place(g.global_position - g.global_basis.z * 3.0)
	_world.player.process_mode = Node.PROCESS_MODE_DISABLED
	await physics_frames(2)
	assert_true(bool(run.vars["alarme"]), "vue : alarme")
	assert_true(step.crew(run).hostile, "les vigiles tirent")
	assert_true(GameState.wanted.stars >= step.alarm_stars, "la police arrive")
	DayNight.night = 0.0


## Le casse de la banque : perceuse, alarme, porte ronde, sacs lourds,
## sortie à quatre étoiles, puis le receleur qui reprend les sacs.
func test_bank_heist() -> void:
	var missions := _missions()
	var map := _world.map
	var svc := _service(map, &"banque")
	var site := HeistSite.create(svc)
	add_node(site)
	var vault := BankVault.create(svc.transform())
	add_node(vault)
	var data := MissionData.new()
	data.id = &"test_banque"
	var step := StepBank.new()
	step.drill_time = 1.0
	step.alarm_delay = 0.0
	step.guards = false
	step.text = "Banque"
	var fence := StepFence.new()
	fence.text = "Écoule"
	data.steps = [step, fence]
	missions.start(data)
	await physics_frames(2)
	var run := missions.run
	var p := _world.player
	assert_true(site.is_inside(step.drill_point(run)), "on perce de l'intérieur")
	assert_true(step.objective(run).begins_with(step.drill_text), "consigne : perce")
	_place(step.drill_point(run))
	p.process_mode = Node.PROCESS_MODE_DISABLED
	await physics_frames(75)
	assert_true(vault.is_open, "la porte ronde s'ouvre")
	assert_true(bool(run.vars["alarme"]), "la perceuse déclenche l'alarme")
	assert_true(GameState.wanted.stars >= step.alarm_stars, "trois étoiles au moins")
	var bags: Array = run.vars["sacs"]
	assert_eq(bags.size(), step.bags, "les sacs dans la chambre forte")
	var r := LandmarkModel.vault_rect()
	for bag: Node3D in bags:
		var local := site.global_transform.affine_inverse() * bag.global_position
		assert_true(r.has_point(Vector2(local.x, local.z)), "sac dans la chambre forte")
	var spots: Array[Vector3] = []
	for bag: Node3D in bags:
		spots.append(bag.global_position)
	for at in spots:
		_place(at)
		await physics_frames(2)
	assert_eq(int(run.vars["sacs_pris"]), step.bags, "tous les sacs")
	assert_eq(p.loot_bags, step.bags, "sur son dos")
	assert_almost(p.load_factor(), 1.0 - Player.BAG_SLOW * step.bags, 0.001, "ils la ralentissent")
	assert_eq(int(run.vars["butin"]), step.bags * step.bag_value, "le butin")
	assert_eq(run.step, 0, "pas fini dans la banque")
	_place(site.global_transform * Vector3(0, 0, -30))
	await physics_frames(2)
	assert_eq(run.step, 1, "dehors avec les sacs")
	assert_true(GameState.wanted.stars >= step.exit_stars, "toute l'île la cherche")
	assert_false(site.cameras[0].is_target_valid(), "caméras désarmées après le casse")
	GameState.wanted.clear(&"test")
	var money := GameState.money
	_place(fence.spot(run))
	await physics_frames(3)
	assert_false(missions.is_running(), "écoulé")
	assert_eq(GameState.money - money, roundi(step.bags * step.bag_value * 0.7), "moins la commission")
	assert_eq(p.loot_bags, 0, "plus de sacs sur le dos")
	assert_almost(p.load_factor(), 1.0, 0.001, "elle court de nouveau")


func test_bags_go_when_the_mission_fails() -> void:
	var missions := _missions()
	var data := MissionData.new()
	data.id = &"test_sacs"
	data.steps = [StepLoseWanted.new()]
	GameState.wanted.add_star(Vector3.ZERO)
	missions.start(data)
	_world.player.set_loot_bags(2)
	missions.abandon()
	await physics_frames(2)
	assert_eq(_world.player.loot_bags, 0, "abandon : les sacs disparaissent")


func test_bank_is_the_last_heist() -> void:
	var missions := _missions()
	for d in MissionCatalog.load_all():
		if d.act <= 2:
			GameState.flags[d.flag()] = true
	for id in ["chucho_5", "fredo_3"]:
		GameState.flags["mission_" + id] = true
	missions._update_givers()
	var offered := missions.available_for(&"chucho")
	assert_true(offered == null or offered.id != &"chucho_6", "pas avant la villa")
	DayNight.clock = 23.0
	offered = missions.available_for(&"chatarra")
	assert_true(offered != null and offered.id == &"chatarra_3", "la villa, de nuit")
	DayNight.clock = 12.0
	assert_eq(missions.available_for(&"chatarra"), null, "pas en plein jour")
	GameState.flags["mission_chatarra_3"] = true
	missions._update_givers()
	offered = missions.available_for(&"chucho")
	assert_true(offered != null and offered.id == &"chucho_6", "puis la banque")
	var steps: Array = offered.steps
	assert_true(steps.any(func(st: Variant) -> bool: return st is StepBank), "le casse")
	assert_true(steps.back() is StepFence, "chez le receleur à la fin")
	GameState.flags["mission_chucho_6"] = true
	missions._update_givers()
	offered = missions.available_for(&"chucho")
	assert_true(offered != null and offered.id == &"chucho_7", "puis le partage")
	assert_true(offered.steps.any(func(st: Variant) -> bool: return st is StepTalk), "Don Fortuna appelle")
	assert_eq(MissionCatalog.speaker_name(&"fortuna"), "Don Fortuna")


## La circulation (sans simulation : on la fait avancer à la main).
func _traffic() -> Traffic:
	var traffic := Traffic.new()
	traffic.map = _world.map
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(traffic)
	var peds := Pedestrians.new()
	peds.map = _world.map
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	traffic.pedestrians = peds
	_world.traffic = traffic
	return traffic


## Un monde réduit (comme test_missions) : carte, héroïne, GPS, missions.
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


func _place(at: Vector3) -> void:
	var p := _world.player
	if p.vehicle:
		p.vehicle.global_position = at
	else:
		p.global_position = at
	p.velocity = Vector3.ZERO
