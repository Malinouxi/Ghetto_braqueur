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
	assert_eq(interiors.portal_near(p.global_position), it, "devant la porte")
	assert_eq(Interiors.hint_for(it), "Entrer : Mairie", "bouton Entrer")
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
	assert_eq(interiors.portal_near(p.global_position), null, "loin de la sortie")
	_place(it.to_world(it.plan.exit_door) + Vector3.UP * 0.1)
	assert_eq(interiors.portal_near(p.global_position), it, "devant la sortie")
	assert_eq(Interiors.hint_for(it), "Sortir", "bouton Sortir")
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
