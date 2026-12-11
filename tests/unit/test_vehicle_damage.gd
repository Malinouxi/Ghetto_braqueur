extends TestSuite
## Dégâts visibles des voitures (J9) : creux, pare-chocs, feu, explosion.

const SEDAN := "res://data/vehicles/sedanita.tres"


func test_dents_on_the_hit_side() -> void:
	_ground()
	var v := _spawn(SEDAN)
	await physics_frames(30)
	assert_true(v.shows_damage(), "une berline se cabosse")
	# Choc de face : la voiture a percuté vers l'avant (−Z).
	v.dent_from(-v.global_basis.z, 8.0)
	assert_eq(v.dents.size(), 1, "un creux")
	var front := v.dents[0]
	assert_true(front.z < -v.data.body_size.z * 0.45, "à l'avant")
	assert_true(front.w > 0.0 and front.w <= Vehicle.DENT_MAX_DEPTH)
	assert_eq(v.cut, Vector2.ZERO, "pas assez fort pour le pare-chocs")
	v.dent_from(-v.global_basis.z, 8.0)
	assert_eq(v.dents.size(), 1, "le même creux se creuse")
	assert_true(v.dents[0].w > front.w)
	v.dent_from(v.global_basis.x, 6.0)
	assert_eq(v.dents.size(), 2, "un creux sur le côté")
	assert_true(v.dents[1].x > v.data.body_size.x * 0.45, "à droite")
	for i in 6:
		v.add_dent(Vector3(0, 1, i * 2.0 - 5.0), 0.1)
	assert_eq(v.dents.size(), Vehicle.MAX_DENTS, "quatre au plus")
	for i in 20:
		v.dent_from(-v.global_basis.z, 8.0)
	for d in v.dents:
		assert_true(d.w <= Vehicle.DENT_MAX_DEPTH, "profondeur bornée")
	v.repair()
	assert_true(v.dents.is_empty(), "réparée : plus de creux")


func test_bumper_falls_off() -> void:
	_ground()
	var v := _spawn(SEDAN)
	await physics_frames(30)
	var before := VehicleDebris.count()
	v.dent_from(v.global_basis.z, Vehicle.BUMPER_IMPACT + 1.0)
	assert_true(v.cut.y > 0.0 and v.cut.x == 0.0, "pare-chocs arrière arraché")
	assert_eq(VehicleDebris.count(), before + 1, "il tombe par terre")
	v.dent_from(v.global_basis.z, Vehicle.BUMPER_IMPACT + 1.0)
	assert_eq(VehicleDebris.count(), before + 1, "une seule fois")
	v.repair()
	assert_eq(v.cut, Vector2.ZERO, "réparée")


func test_hard_crash_dents_for_real() -> void:
	_ground()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 4, 1)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 2, -40)
	add_node(wall)
	var v := _spawn(SEDAN)
	await physics_frames(30)
	v.input_handbrake = false
	v.input_throttle = 1.0
	for i in 400:
		await tree.physics_frame
		if not v.dents.is_empty():
			break
	assert_false(v.dents.is_empty(), "le mur l'a cabossée")
	assert_true(v.dents[0].z < 0.0, "par l'avant")


func test_wreck_burns_then_explodes() -> void:
	_ground()
	var v := _spawn(SEDAN)
	var other := _spawn(SEDAN)
	other.position = Vector3(4, 0.3, 0)
	await physics_frames(30)
	v.damage(2.0)
	assert_true(v.is_wrecked())
	assert_true(v.burn > 0.0, "l'épave prend feu")
	await physics_frames(int(Vehicle.BURN_TIME * 60.0) + 10)
	assert_true(v.exploded, "puis elle saute")
	assert_true(v.cut.x > 0.0 and v.cut.y > 0.0, "sans pare-chocs")
	assert_true(other.health < 1.0, "la voisine est abîmée")
	var boom := false
	for n in v.get_parent().get_children():
		boom = boom or n is Explosion
	assert_true(boom, "l'explosion")
	v.repair()
	assert_false(v.exploded or v.burn >= 0.0, "réparée")


func test_open_vehicles_dont_dent() -> void:
	_ground()
	var v := _spawn("res://data/vehicles/scooter.tres") if ResourceLoader.exists("res://data/vehicles/scooter.tres") else null
	if v == null:
		for path in VehicleCatalog.PATHS:
			var data := load(path) as VehicleData
			if data.is_open():
				v = _spawn(path)
				break
	await physics_frames(5)
	assert_false(v.shows_damage(), "pas de creux sur un deux-roues")
	v.dent_from(Vector3.FORWARD, 12.0)
	assert_true(v.dents.is_empty())
	v.damage(2.0)
	assert_true(v.burn < 0.0, "ni de feu")


func test_explosion_falloff() -> void:
	assert_almost(Explosion.falloff(0.0), 1.0)
	assert_almost(Explosion.falloff(Explosion.RADIUS), 0.0)
	assert_almost(Explosion.falloff(Explosion.RADIUS * 2.0), 0.0)


func _ground() -> void:
	var body := StaticBody3D.new()
	body.set_meta(Surfaces.META_KEY, Surfaces.Type.ASPHALT)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 400)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_node(body)


func _spawn(path: String) -> Vehicle:
	var v := Vehicle.create(load(path))
	v.position = Vector3(0, 0.3, 0)
	add_node(v)
	return v


func test_sparks_on_hard_hits() -> void:
	var scene := Node3D.new()
	add_node(scene)
	var before := tree.current_scene
	tree.current_scene = scene
	if is_instance_valid(Sparks._current):
		Sparks._current.queue_free()
	Sparks._current = null
	Sparks.burst(Vector3(0, 1, 0), Vector3.UP, 12)
	var sparks: Sparks = Sparks._current
	assert_true(is_instance_valid(sparks) and sparks.get_parent() == scene, "une réserve d'étincelles dans la scène")
	assert_eq(sparks.emitters().size(), Sparks.POOL)
	var lit := sparks.emitters().filter(func(p: CPUParticles3D) -> bool: return p.emitting)
	assert_eq(lit.size(), 1, "une gerbe")
	for i in Sparks.POOL + 2:
		Sparks.burst(Vector3(i, 1, 0), Vector3.UP, 40)
	assert_eq(scene.get_children().filter(func(n: Node) -> bool: return n is Sparks).size(), 1, "réutilisée")
	assert_true(sparks.emitters()[0].amount <= 32, "bornée")
	tree.current_scene = before


func test_camera_shakes_near_explosions() -> void:
	var p := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(p)
	await physics_frames(2)
	var rig := p.camera_rig
	CameraRig.shake_near(tree, p.global_position + Vector3(100, 0, 0), 1.0, 40.0)
	assert_almost(rig.trauma, 0.0, 0.001, "trop loin : rien")
	CameraRig.shake_near(tree, p.global_position + Vector3(10, 0, 0), 1.0, 40.0)
	assert_almost(rig.trauma, 0.75, 0.01, "plus fort de près")
	rig._apply_shake(0.05)
	assert_true(absf(rig.camera.h_offset) + absf(rig.camera.v_offset) > 0.0, "l'image bouge")
	for i in 60:
		rig._apply_shake(0.05)
	assert_almost(rig.trauma, 0.0, 0.001, "ça se calme")
	assert_almost(rig.camera.h_offset, 0.0, 0.0001, "image recentrée")
