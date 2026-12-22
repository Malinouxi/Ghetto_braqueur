extends TestSuite
## Intérieurs (jalon « Intérieurs ») : plans, intérieurs posés sous leur
## bâtiment à Interiors.DEPTH, portes (entrer, sortir), planchers, murs et
## escaliers solides, ce que la ville suit d'elle quand elle est dedans.

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	Interiors.reset()
	GameState.new_game()
	super()


static func _map() -> IslandMap:
	return IslandTests._map()


## Un monde réduit : carte, héroïne, intérieurs.
func _interiors() -> Interiors:
	GameState.new_game()
	_world = IslandWorld.new()
	_world.map = _map()
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	var interiors := Interiors.new()
	interiors.world = _world
	interiors.map = _world.map
	add_node(interiors)
	_world.interiors = interiors
	_world.is_ready = true
	return interiors


func _place(at: Vector3) -> void:
	_world.player.global_position = at
	_world.player.velocity = Vector3.ZERO


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var space := tree.root.world_3d.direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))


func test_mairie_plan() -> void:
	var plan := MairiePlan.new()
	assert_eq(plan.floors(), [0.0, MairiePlan.UPPER] as Array[float], "rez-de-chaussée et étage")
	var names := {}
	for r: Array in plan.rooms:
		names[r[0]] = true
	for n: String in ["Hall d'honneur", "Archives et cadastre", "Salle des mariages", "Secrétariat", "Bureau du maire"]:
		assert_true(names.has(n), "pièce : %s" % n)
	assert_eq(plan.room_at(plan.entry), "Hall d'honneur", "on entre dans le hall")
	assert_eq(plan.room_at(plan.spots["coffre"]), "Bureau du maire", "le coffre est chez le maire")
	assert_eq(plan.floor_index(plan.spots["palier"].y), 1, "le palier est à l'étage")
	var bounds := plan.bounds()
	for key: String in plan.spots:
		var s: Vector3 = plan.spots[key]
		assert_true(bounds.has_point(Vector2(s.x, s.z)), "point %s dans le bâtiment" % key)
	for p: Array in plan.people:
		var at: Vector3 = p[0]
		assert_false(plan.room_at(at).is_empty(), "occupant dans une pièce : %s" % at)


func test_interior_lies_under_its_building() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.MAIRIE)
	assert_true(it != null, "la mairie a son intérieur")
	assert_almost(it.global_position.y, Interiors.DEPTH, 0.01, "à −500 m")
	assert_false(it.visible, "caché tant qu'elle n'y est pas")
	var svc := it.svc
	var front := svc.transform() * Vector3(0, 0, LandmarkModel.facade_z(svc.kind))
	assert_true(Vector2(it.door.x - front.x, it.door.z - front.z).length() < 2.5, "porte devant la façade")
	var entry := it.entry_transform().origin
	assert_true(Vector2(entry.x - svc.position.x, entry.z - svc.position.z).length() < 30.0, "sous le bâtiment")
	assert_eq(it.room_polygons(0).size(), 3, "trois pièces en bas")
	assert_true(it.room_polygons(1).size() >= 5, "et à l'étage")


func test_floors_walls_and_stairs_are_solid() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.MAIRIE)
	it.set_active(true)
	await physics_frames(2)
	for r: Array in it.plan.rooms:
		var rect: Rect2 = r[1]
		var y: float = r[2]
		# Un coin de pièce sans meuble : au quart, près du mur.
		var c := rect.get_center()
		var hit := _ray(it.to_world(Vector3(c.x, y + 1.0, rect.position.y + 0.5)), it.to_world(Vector3(c.x, y - 1.0, rect.position.y + 0.5)))
		assert_false(hit.is_empty(), "plancher : %s" % r[0])
		if not hit.is_empty():
			assert_almost(hit["position"].y - it.global_position.y, y, 0.15, "plancher à la bonne hauteur : %s" % r[0])
	# Mur de façade à côté de la porte, cloison du hall à côté de sa porte.
	var front := _ray(it.to_world(Vector3(3.0, 1.0, 4.0)), it.to_world(Vector3(3.0, 1.0, -3.0)))
	assert_false(front.is_empty(), "mur de façade")
	var side := _ray(it.to_world(Vector3(0.0, 1.0, 13.0)), it.to_world(Vector3(-10.0, 1.0, 13.0)))
	assert_false(side.is_empty(), "cloison du hall")
	var door := _ray(it.to_world(Vector3(0.0, 1.0, 8.0)), it.to_world(Vector3(-10.0, 1.0, 8.0)))
	assert_true(door.is_empty() or it.to_local_point(door["position"]).x < -6.5, "porte vers les archives")
	# Escalier : la marche monte le long de la volée.
	var x := -(MairiePlan.HALL - 1.0)
	var mid := (MairiePlan.FLIGHT_START + MairiePlan.FLIGHT_END) * 0.5
	var step := _ray(it.to_world(Vector3(x, 8.0, mid)), it.to_world(Vector3(x, -1.0, mid)))
	assert_false(step.is_empty(), "volée d'escalier")
	if not step.is_empty():
		assert_between(step["position"].y - it.global_position.y, MairiePlan.UPPER * 0.3, MairiePlan.UPPER * 0.7, "à mi-hauteur au milieu")


func test_enter_and_leave_by_the_door() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.MAIRIE)
	var p := _world.player
	_place(it.door + Vector3.UP * 0.2)
	var portal := interiors.portal_near(p.global_position)
	assert_eq(portal.get("interior"), it, "devant la porte")
	assert_eq(Interiors.hint_for(portal), "Entrer : Mairie", "bouton Entrer")
	await interiors.enter(it)
	assert_true(Interiors.inside, "dedans")
	assert_true(it.visible, "intérieur montré")
	assert_true(p.global_position.y < Interiors.SURFACE_FROM, "sous l'île")
	assert_eq(_world.actor_position(), it.door, "la ville la suit à la porte")
	assert_eq(Interiors.surface(p.global_position), it.door, "passants et circulation aussi")
	assert_true(p.camera_rig.camera.far <= CameraRig.INDOOR_FAR, "caméra courte : rien de l'île")
	await physics_frames(30)
	assert_true(p.is_on_floor(), "debout sur le plancher")
	assert_false(p.is_swimming(), "pas sous l'eau à −500 m")
	assert_almost(p.global_position.y, Interiors.DEPTH, 0.3, "au rez-de-chaussée")
	assert_true(interiors.portal_near(p.global_position).is_empty(), "loin de la sortie")
	_place(it.to_world(it.plan.exit_door) + Vector3.UP * 0.1)
	portal = interiors.portal_near(p.global_position)
	assert_eq(portal.get("interior"), it, "devant la sortie")
	assert_eq(Interiors.hint_for(portal), "Sortir", "bouton Sortir")
	await interiors.leave()
	assert_false(Interiors.inside, "dehors")
	assert_false(it.visible, "intérieur caché")
	assert_true(p.global_position.distance_to(it.door) < 2.0, "devant la porte")
	assert_true(p.camera_rig.camera.far > CameraRig.INDOOR_FAR, "caméra de dehors")


func test_respawning_outside_leaves_the_interior() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.MAIRIE)
	interiors.jump(it)
	await physics_frames(2)
	assert_true(Interiors.inside, "dedans")
	_world.player.respawn_at(it.outside)
	await physics_frames(2)
	assert_false(Interiors.inside, "réapparue dehors : plus dedans")
	assert_false(it.visible, "intérieur caché")


func test_fall_under_the_floor_puts_her_back() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.MAIRIE)
	interiors.jump(it)
	_place(Vector3(it.door.x, Interiors.FALL_BELOW - 5.0, it.door.z))
	await physics_frames(2)
	assert_true(Interiors.inside, "toujours dedans")
	assert_true(_world.player.global_position.y > Interiors.FALL_BELOW, "remise à l'entrée")


func test_museum_plan() -> void:
	var plan := MuseePlan.new()
	assert_eq(plan.floors(), [MuseePlan.BASEMENT, 0.0] as Array[float], "sous-sol et rez-de-chaussée")
	assert_eq(plan.floor_name(0), "sous-sol", "nom du sous-sol")
	assert_eq(plan.floor_name(1), "rez-de-chaussée", "nom du rez-de-chaussée")
	assert_eq(plan.room_at(plan.entry), "Atrium", "on entre dans l'atrium")
	assert_eq(plan.room_at(plan.spots["masque"]), "Salle du Masque d'or", "le masque au fond")
	assert_eq(plan.room_at(plan.spots["securite"]), "Salle de sécurité", "la sécurité au sous-sol")
	assert_eq(plan.room_at(plan.spots["quai"]), "Quai de chargement", "le quai au sous-sol")
	for i in MuseePlan.cases().size():
		assert_eq(plan.room_at(plan.spots["vitrine_%d" % i]), "Galerie A · Or des Incas", "vitrine %d dans la galerie A" % i)
	assert_eq(plan.portals.size(), 1, "une porte de service")


func test_museum_is_downtown_and_has_a_back_door() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.MUSEE)
	assert_true(it != null, "le musée a son intérieur")
	assert_eq(it.doors.size(), 2, "porte principale et quai de chargement")
	var local := it.svc.transform().affine_inverse() * (it.doors[1]["outside"] as Vector3)
	assert_true(local.z > LandmarkModel.size_of(LandmarkModel.MUSEE).z * 0.5, "le quai donne derrière le musée")
	var p := _world.player
	_place((it.doors[1]["outside"] as Vector3) + Vector3.UP * 0.2)
	var portal := interiors.portal_near(p.global_position)
	assert_eq(portal.get("door", -1), 1, "devant le rideau du quai")
	assert_eq(Interiors.hint_for(portal), "Entrer : Musée (quai de chargement)", "bouton du quai")
	await interiors.enter(it, 1)
	assert_eq(it.plan.room_at(it.to_local_point(p.global_position)), "Quai de chargement", "arrivée au quai")
	assert_eq(Interiors.surface(p.global_position), it.doors[1]["outside"], "la ville l'attend derrière")
	_place((it.doors[1]["inside"] as Vector3) + Vector3.UP * 0.1)
	portal = interiors.portal_near(p.global_position)
	assert_eq(Interiors.hint_for(portal), "Sortir (quai de chargement)", "on ressort par le quai")
	await interiors.leave(1)
	assert_true(p.global_position.distance_to(it.doors[1]["outside"]) < 2.0, "dans la rue de derrière")


func test_museum_service_stairs_reach_the_basement() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.MUSEE)
	it.set_active(true)
	await physics_frames(2)
	var mid := (MuseePlan.STAIR_TOP + MuseePlan.STAIR_BOTTOM) * 0.5
	var hit := _ray(it.to_world(Vector3(MuseePlan.STAIR_X, 2.0, mid)), it.to_world(Vector3(MuseePlan.STAIR_X, -6.0, mid)))
	assert_false(hit.is_empty(), "escalier de service")
	if not hit.is_empty():
		assert_between(hit["position"].y - it.global_position.y, MuseePlan.BASEMENT * 0.7, MuseePlan.BASEMENT * 0.3, "à mi-hauteur")
	for r: Array in it.plan.rooms:
		var rect: Rect2 = r[1]
		var y: float = r[2]
		var c := rect.get_center()
		var floor_hit := _ray(it.to_world(Vector3(c.x, y + 1.0, rect.end.y - 0.6)), it.to_world(Vector3(c.x, y - 1.0, rect.end.y - 0.6)))
		assert_false(floor_hit.is_empty(), "plancher : %s" % r[0])


func test_school_plan() -> void:
	var plan := EcolePlan.new()
	assert_eq(plan.floors(), [0.0, EcolePlan.UPPER] as Array[float], "rez-de-chaussée et étage")
	assert_eq(plan.floor_name(1), "étage 1", "nom de l'étage")
	assert_eq(plan.room_at(plan.entry), "Hall", "on entre dans le hall")
	assert_eq(plan.room_at(plan.spots["proviseur"]), "Bureau du proviseur", "le proviseur en haut")
	assert_eq(plan.room_at(plan.spots["labo"]), "Laboratoire de chimie", "le labo en haut")
	assert_eq(plan.room_at(plan.spots["cantine"]), "Cantine", "la cantine")
	assert_eq(plan.room_at(plan.spots["gymnase"]), "Gymnase", "le gymnase")
	assert_eq(plan.room_at(plan.spots["vestiaires"]), "Vestiaires", "les vestiaires")
	assert_eq(plan.room_at(plan.spots["casiers"]), "Couloir des casiers", "les casiers")
	assert_eq(plan.portals.size(), 1, "une porte des vestiaires")


func test_school_stairs_floors_and_back_door() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.ECOLE)
	assert_true(it != null, "l'école a son intérieur")
	assert_eq(it.doors.size(), 2, "porte principale et vestiaires")
	it.set_active(true)
	await physics_frames(2)
	var mid := (EcolePlan.STAIR_FROM + EcolePlan.STAIR_TO) * 0.5
	var hit := _ray(it.to_world(Vector3(EcolePlan.STAIR_X, EcolePlan.UPPER + 1.0, mid)), it.to_world(Vector3(EcolePlan.STAIR_X, -1.0, mid)))
	assert_false(hit.is_empty(), "escalier de l'étage")
	if not hit.is_empty():
		assert_between(hit["position"].y - it.global_position.y, EcolePlan.UPPER * 0.3, EcolePlan.UPPER * 0.7, "à mi-hauteur")
	for r: Array in it.plan.rooms:
		var rect: Rect2 = r[1]
		var y: float = r[2]
		var c := rect.get_center()
		var floor_hit := _ray(it.to_world(Vector3(c.x, y + 1.0, rect.end.y - 0.6)), it.to_world(Vector3(c.x, y - 1.0, rect.end.y - 0.6)))
		assert_false(floor_hit.is_empty(), "plancher : %s" % r[0])
	var p := _world.player
	_place((it.doors[1]["outside"] as Vector3) + Vector3.UP * 0.2)
	var portal := interiors.portal_near(p.global_position)
	assert_eq(portal.get("door", -1), 1, "devant la porte des vestiaires")
	await interiors.enter(it, 1)
	assert_eq(it.plan.room_at(it.to_local_point(p.global_position)), "Vestiaires", "arrivée aux vestiaires")
	await interiors.leave(1)
	assert_true(p.global_position.distance_to(it.doors[1]["outside"]) < 2.0, "dehors, sur le côté")


func test_base_plan() -> void:
	var plan := BasePlan.new()
	assert_eq(plan.floors(), [BasePlan.LOWER, 0.0] as Array[float], "deux niveaux sous terre")
	assert_eq(plan.floor_name(0), "niveau −2", "le hangar en bas")
	assert_eq(plan.floor_name(1), "niveau −1", "le niveau du monte-charge")
	assert_eq(plan.room_at(plan.entry), "Monte-charge", "on arrive dans la cabine")
	assert_eq(plan.room_at(plan.spots["commandement"]), "Poste de commandement", "le PC")
	assert_eq(plan.room_at(plan.spots["cartes"]), "Salle des cartes", "les cartes")
	assert_eq(plan.room_at(plan.spots["armurerie"]), "Armurerie", "l'armurerie")
	assert_eq(plan.room_at(plan.spots["coffre_general"]), "Bureau du général", "le coffre du général")
	assert_eq(plan.room_at(plan.spots["prototype"]), "Hangar secret", "le prototype en bas")
	assert_eq(plan.portals.size(), 1, "la rampe du hangar")
	var lift := plan.outside_door()
	var s := LandmarkModel.size_of(LandmarkModel.BASE)
	assert_true(absf(lift.x) < s.x * 0.5 - 6.0 and absf(lift.z) < s.z * 0.5 - 6.0, "le monte-charge est dans l'enclos")
	var ramp: Vector3 = plan.portals[0]["outside"]
	assert_true(absf(ramp.x) < s.x * 0.5 - 4.0 and absf(ramp.z) < s.z * 0.5 - 4.0, "la rampe sort dans l'enclos")


func test_base_lies_by_the_airfield_with_its_bunker() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.BASE)
	assert_true(it != null, "la base a son bunker")
	var airfield := _world.map.landmark("Aérodrome")["position"] as Vector3
	assert_true(Vector2(it.svc.position.x - airfield.x, it.svc.position.z - airfield.z).length() < 450.0, "à côté de l'aérodrome")
	assert_eq(it.doors.size(), 2, "monte-charge et rampe")
	it.set_active(true)
	await physics_frames(2)
	var mid := (BasePlan.STAIR_TOP + BasePlan.STAIR_FOOT) * 0.5
	var hit := _ray(it.to_world(Vector3(0.0, 1.0, mid)), it.to_world(Vector3(0.0, BasePlan.LOWER - 1.0, mid)))
	assert_false(hit.is_empty(), "escalier du hangar")
	if not hit.is_empty():
		assert_between(hit["position"].y - it.global_position.y, BasePlan.LOWER * 0.7, BasePlan.LOWER * 0.3, "à mi-hauteur")
	for r: Array in it.plan.rooms:
		var rect: Rect2 = r[1]
		var y: float = r[2]
		var c := rect.get_center()
		var floor_hit := _ray(it.to_world(Vector3(c.x, y + 1.0, rect.end.y - 0.6)), it.to_world(Vector3(c.x, y - 1.0, rect.end.y - 0.6)))
		assert_false(floor_hit.is_empty(), "plancher : %s" % r[0])
	var p := _world.player
	_place((it.doors[0]["outside"] as Vector3) + Vector3.UP * 0.2)
	var portal := interiors.portal_near(p.global_position)
	assert_eq(portal.get("door", -1), 0, "devant le monte-charge")
	assert_eq(Interiors.hint_for(portal), "Entrer : Bunker", "bouton du monte-charge")
	_place((it.doors[1]["outside"] as Vector3) + Vector3.UP * 0.2)
	portal = interiors.portal_near(p.global_position)
	assert_eq(portal.get("door", -1), 1, "devant le hangar 2")
	await interiors.enter(it, 1)
	assert_eq(it.plan.room_at(it.to_local_point(p.global_position)), "Hangar secret", "en bas de la rampe")
	await interiors.leave(1)
	assert_true(p.global_position.distance_to(it.doors[1]["outside"]) < 2.0, "devant le hangar 2")


## La police (sans circulation ni passants), qui suit ce que la ville voit d'elle.
func _police() -> PoliceUnits:
	var units := PoliceUnits.new()
	units.map = _world.map
	units.tracked = _world.actor_position
	add_node(units)
	return units


func test_indoor_guards_stand_on_their_floors() -> void:
	var interiors := _interiors()
	var museum := interiors.find(LandmarkModel.MUSEE)
	assert_true(museum.guards != null, "le musée a ses vigiles")
	assert_eq(museum.guards.members.size(), museum.plan.guards.size(), "un vigile par poste")
	await interiors.enter(museum)
	await physics_frames(10)
	for i in museum.guards.members.size():
		var g := museum.guards.members[i]
		var want: Vector3 = museum.to_world(museum.plan.guards[i][0])
		assert_between(g.global_position.y, want.y - 0.3, want.y + 0.3, "vigile %d sur son plancher" % i)
	var base := interiors.find(LandmarkModel.BASE)
	assert_eq(base.guards.uniform, &"soldat", "des soldats au bunker")
	assert_true(base.guards.strict, "en alerte")


func test_soldiers_shoot_trespassers_only_inside_the_fence() -> void:
	var guards := SiteGuards.create_site(null, "Soldats", [Vector3(0, 0, 0)], [0.0], &"soldat")
	guards.zone = Transform3D(Basis.IDENTITY, Vector3(10.0, 0.0, 0.0))
	guards.zone_half = Vector2(20.0, 10.0)
	assert_true(guards.strict, "les soldats sont en alerte")
	assert_true(guards.in_zone(Vector3(25.0, 0.0, 5.0)), "dans l'enceinte")
	assert_false(guards.in_zone(Vector3(10.0, 0.0, -12.0)), "dans la rue devant")
	guards.free()
	var vigiles := SiteGuards.create_site(null, "Vigiles", [Vector3(0, 0, 0)], [0.0], &"vigile")
	assert_false(vigiles.strict, "les vigiles ne tirent pas sur une passante")
	vigiles.free()


func test_police_comes_in_on_foot_and_waits_at_the_door() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.MAIRIE)
	for g in it.guards.members:
		g.queue_free()
	it.guards.members.clear()
	it.guards.posts.clear()
	var units := _police()
	await interiors.enter(it)
	GameState.wanted.add_star(it.door)
	GameState.wanted.add_star(it.door)
	assert_eq(_world.actor_position(), it.door, "la ville l'attend à la porte")
	# Un agent du dehors, devant la porte : il ne l'arrête pas à travers le plafond.
	var outside_cop := units._new_cop(it.door + Vector3(0.5, 0.0, 0.0), 0.0)
	outside_cop.state = Cop.State.GUARD
	for i in int(PoliceUnits.RAID_DELAY * 60.0) + 30:
		await physics_frames(1)
	assert_true(not _world.player.is_arrested(), "pas d'arrestation par le plafond")
	var indoors := units.cops.filter(func(c: Cop) -> bool: return PoliceUnits.is_indoors(c))
	assert_true(indoors.size() >= 1, "un policier est entré à pied")
	if not indoors.is_empty():
		var cop: Cop = indoors[0]
		assert_true(cop.global_position.distance_to(it.doors[0]["in_xf"].origin) < 8.0, "par la porte")
		assert_between(cop.global_position.y - it.global_position.y, -0.3, 0.5, "sur le plancher du hall")
	await interiors.leave()
	for i in 10:
		await physics_frames(1)
	GameState.wanted.clear(&"test")


func test_interior_missions_point_to_real_spots() -> void:
	var ids := [&"fredo_4", &"leboeuf_3", &"chatarra_4", &"morue_9"]
	var buildings := {}
	for path in MissionCatalog.PATHS:
		var data := load(path) as MissionData
		if not data.id in ids:
			continue
		var steps: Array = data.steps
		var step: StepInterior = steps[0]
		var plan := Interiors.plan_for(step.building)
		assert_true(plan != null, "%s : bâtiment visitable" % data.id)
		if plan:
			assert_true(plan.spots.has(step.spot), "%s : point « %s » dans le plan" % [data.id, step.spot])
		buildings[step.building] = true
		ids.erase(data.id)
	assert_eq(ids, [], "les quatre missions sont au catalogue")
	assert_eq(buildings.size(), 4, "une par bâtiment")


func test_interior_heist_enter_take_and_leave() -> void:
	var interiors := _interiors()
	_world.gps = Gps.new()
	_world.gps.map = _world.map
	_world.gps.tracked = _world.actor_position
	add_node(_world.gps)
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	var it := interiors.find(LandmarkModel.MUSEE)
	for g in it.guards.members:
		g.queue_free()
	it.guards.members.clear()
	it.guards.posts.clear()
	var data := MissionData.new()
	data.id = &"test_masque"
	var step := StepInterior.new()
	step.building = LandmarkModel.MUSEE
	step.spot = "socle"
	step.work_time = 1.0
	step.loot = 1000
	step.alarm_stars = 2
	step.text = "Masque"
	data.steps = [step]
	missions.start(data)
	await physics_frames(2)
	var run := missions.run
	assert_eq(step.objective(run), step.enter_text, "d'abord entrer")
	assert_eq(step.target(run), it.door, "le repère à la porte")
	await interiors.enter(it)
	assert_eq(step.objective(run), step.work_text, "dedans : au travail")
	var spot := it.to_world(it.plan.spots["socle"])
	assert_true(step.target(run).distance_to(spot) < 0.01, "le repère sur le socle")
	_place(spot + Vector3.UP * 0.1)
	for i in 90:
		await physics_frames(1)
		_world.player.velocity = Vector3.ZERO
	assert_true(step.taken(run), "le masque est pris")
	assert_eq(int(run.vars["butin"]), 1000, "dans le sac")
	assert_eq(GameState.wanted.stars, 2, "l'alarme")
	assert_true(missions.is_running(), "pas fini tant qu'elle est dedans")
	await interiors.leave()
	await physics_frames(3)
	assert_false(missions.is_running(), "dehors avec le masque : réussi")
	GameState.wanted.clear(&"test")


func test_debug_line_says_where_she_is() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.BASE)
	await interiors.enter(it)
	var at := it.to_world(it.plan.spots["prototype"])
	var text := DebugOverlay.interior_text(it, at, null)
	assert_true(text.begins_with("Intérieur Bunker · niveau −2 · Hangar secret"), "intérieur, niveau, pièce : %s" % text)
	assert_true(text.contains("%d gardes" % it.guards.members.size()), "les gardes comptés")


## Les plans qui existent, par genre de bâtiment.
const KINDS: Array[StringName] = [&"mairie", &"musee", &"ecole", &"base_militaire",
		&"commissariat", &"hopital", &"eglise", &"planque", &"disco"]
## Pas de la marche simulée (m).
const WALK_STEP := 0.4


## Marche de proche en proche depuis l'entrée (rayon vers le sol, capsule qui
## doit passer) et renvoie les endroits atteints (positions locales).
func _walkable(it: Interior) -> Array[Vector3]:
	var space := tree.root.world_3d.direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.3
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	# (Décalé : jamais pile sur le joint de deux dalles.)
	var start := it.plan.entry + Vector3(0.017, 0.0, 0.013)
	var seen := {Vector3i(0, 0, 0): true}
	var todo: Array = [[Vector2i.ZERO, start.y]]
	var out: Array[Vector3] = [start]
	while not todo.is_empty():
		var cell: Array = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell[0] + d
			var x := start.x + next.x * WALK_STEP
			var z := start.z + next.y * WALK_STEP
			var y: float = cell[1]
			var ray := PhysicsRayQueryParameters3D.create(it.to_world(Vector3(x, y + 0.8, z)), it.to_world(Vector3(x, y - 0.8, z)), 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or (hit["normal"] as Vector3).y < 0.6:
				continue
			var ground := it.to_local_point(hit["position"]).y
			if ground > y + 0.45:
				continue
			var key := Vector3i(next.x, roundi(ground / 1.5), next.y)
			if seen.has(key):
				continue
			query.transform = Transform3D(Basis.IDENTITY, it.to_world(Vector3(x, ground + 1.12, z)))
			if not space.intersect_shape(query, 1).is_empty():
				continue
			seen[key] = true
			todo.append([next, ground])
			out.append(Vector3(x, ground, z))
	return out


func test_every_interior_is_walkable_to_its_spots() -> void:
	var interiors := _interiors()
	for kind in KINDS:
		var it := interiors.find(kind)
		assert_true(it != null, "%s : a son intérieur" % kind)
		if it == null:
			continue
		if it.guards:
			for g in it.guards.members:
				g.queue_free()
			it.guards.members.clear()
			it.guards.posts.clear()
		it.set_active(true)
		await physics_frames(2)
		var reached := _walkable(it)
		var goals := it.plan.spots.duplicate()
		for i in it.plan.actions.size():
			goals["action_%d" % i] = it.plan.actions[i][2]
		for i in it.plan.guards.size():
			goals["garde_%d" % i] = it.plan.guards[i][0]
		goals["sortie"] = it.plan.exit_door + Vector3(0, 0, 0.6)
		for name: String in goals:
			var goal: Vector3 = goals[name]
			assert_false(it.plan.room_at(goal).is_empty(), "%s : « %s » dans une pièce" % [kind, name])
			var best := INF
			for p in reached:
				if absf(p.y - goal.y) < 0.6:
					best = minf(best, Vector2(p.x - goal.x, p.z - goal.z).length())
			assert_true(best < 1.35, "%s : on arrive à « %s » (%.1f m)" % [kind, name, best])
		for p: Array in it.plan.people:
			assert_false(it.plan.room_at(p[0]).is_empty(), "%s : occupant dans une pièce %s" % [kind, p[0]])
		it.set_active(false)


func test_new_doors_let_her_in_and_out() -> void:
	var interiors := _interiors()
	var p := _world.player
	for kind: StringName in [&"commissariat", &"hopital", &"eglise", &"planque", &"disco"]:
		var it := interiors.find(kind)
		_place(it.door + Vector3.UP * 0.2)
		var portal := interiors.portal_near(p.global_position)
		assert_eq(portal.get("interior"), it, "%s : bouton Entrer devant la porte" % kind)
		await interiors.enter(it)
		assert_true(Interiors.inside, "%s : dedans" % kind)
		await interiors.leave()
		assert_false(Interiors.inside, "%s : dehors" % kind)


## Le lit, l'armoire... : le bouton n'existe que devant.
func test_actions_show_only_on_their_spot() -> void:
	var interiors := _interiors()
	var it := interiors.find(LandmarkModel.PLANQUE)
	assert_eq(InteriorActions.near(it.door), [], "rien dehors")
	interiors.jump(it)
	assert_eq(InteriorActions.near(it.to_world(it.plan.entry)), [], "rien à l'entrée")
	assert_eq(InteriorActions.near(it.to_world(it.plan.spots["lit"]))[0], &"dormir", "le lit")
	assert_eq(InteriorActions.near(it.to_world(it.plan.spots["armoire"]))[0], &"armoire", "l'armoire")
	var under: Vector3 = it.plan.spots["lit"]
	under.y = 0.0
	assert_eq(InteriorActions.near(it.to_world(under)), [], "pas depuis la laverie, sous le lit")


func test_hospital_care_costs_and_heals() -> void:
	GameState.new_game()
	GameState.money = 1000
	assert_false(InteriorActions.care().is_empty(), "en pleine forme : renvoyée")
	assert_eq(GameState.money, 1000, "rien payé")
	GameState.health = 20.0
	InteriorActions.care()
	assert_eq(GameState.health, GameState.MAX_HEALTH, "recousue")
	assert_eq(GameState.money, 1000 - InteriorActions.CARE_PRICE, "payé")
	GameState.health = 20.0
	GameState.money = 0
	InteriorActions.care()
	assert_eq(GameState.health, 20.0, "sans argent, pas de fil")


func test_confession_drops_one_star_a_day() -> void:
	GameState.new_game()
	GameState.money = 1000
	InteriorActions.confess()
	assert_eq(GameState.money, 1000, "pas recherchée : gratuit et inutile")
	GameState.wanted.add_star(Vector3.ZERO)
	GameState.wanted.add_star(Vector3.ZERO)
	GameState.wanted.add_star(Vector3.ZERO)
	InteriorActions.confess()
	assert_eq(GameState.wanted.stars, 2, "une étoile de moins")
	assert_eq(GameState.money, 1000 - InteriorActions.CONFESSION_PRICE, "payé")
	InteriorActions.confess()
	assert_eq(GameState.wanted.stars, 2, "une fois par jour")
	GameState.wanted.clear(&"test")


func test_seized_weapons_wait_at_the_station() -> void:
	GameState.new_game()
	assert_false(InteriorActions.has_seized(), "rien aux scellés")
	GameState.arsenal.give(&"pistolet", 30)
	GameState.arrest()
	assert_false(GameState.arsenal.has(&"pistolet"), "confisqué")
	assert_true(InteriorActions.has_seized(), "aux scellés")
	GameState.arrest()
	assert_true(InteriorActions.has_seized(), "une arrestation sans arme n'efface rien")
	var interiors := _interiors_keeping_state()
	var it := interiors.find(ServiceModel.COMMISSARIAT)
	interiors.jump(it)
	InteriorActions.take_seized()
	assert_true(GameState.arsenal.has(&"pistolet"), "repris")
	assert_eq(GameState.arsenal.clip_ammo(&"pistolet") + GameState.arsenal.reserve_ammo(&"pistolet"), 30, "avec ses balles")
	assert_eq(GameState.wanted.stars, InteriorActions.SEIZED_STARS, "l'alarme")
	assert_true(it.guards.hostile, "les agents la visent")
	assert_false(InteriorActions.has_seized(), "une seule fois")
	GameState.wanted.clear(&"test")


func _interiors_keeping_state() -> Interiors:
	var flags := GameState.flags.duplicate(true)
	var interiors := _interiors()
	GameState.flags = flags
	return interiors


## Carte de lumière : plus clair sous une lampe, plus sombre au pied d'un meuble.
func test_painted_light_map() -> void:
	var plan := HopitalPlan.new()
	var kit := InteriorKit.new()
	plan.build(kit)
	var image := InteriorLight.bake(plan, kit)
	var area := plan.bounds()
	var pixel := func(x: float, z: float) -> Color:
		return image.get_pixel(int((x - area.position.x) / InteriorLight.CELL), int((z - area.position.y) / InteriorLight.CELL))
	assert_true(pixel.call(-3.0, 3.0).r > pixel.call(-5.6, 8.6).r, "plus clair sous la lampe que dans le coin")
	assert_true(pixel.call(0.0, 6.6).g < pixel.call(0.0, 4.0).g, "ombre au pied du comptoir")
