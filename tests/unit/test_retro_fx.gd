extends TestSuite
## Refonte « Rétro » (4/5) : ombres en disques, halos des phares et traînées
## des feux, boule de feu pixelisée, reflets peints sur les vitres.

var _was_enabled := false


func cleanup() -> void:
	BlobShadow.set_enabled(tree, _was_enabled)
	super.cleanup()


func _init() -> void:
	_was_enabled = BlobShadow.enabled


## En rétro, l'ombre en disque remplace l'ombre portée ; sans rétro, l'ombre
## portée revient (réglage d'origine) et le disque se cache.
func test_blob_replaces_the_cast_shadow() -> void:
	var holder := Node3D.new()
	var body := MeshInstance3D.new()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	holder.add_child(body)
	add_node(holder)
	var blob := BlobShadow.attach(holder, Vector2(2.0, 4.5), body)
	BlobShadow.set_enabled(tree, true)
	assert_true(blob.visible)
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(blob.scale, Vector3(2.0, 1.0, 4.5))
	assert_almost(blob.position.y, BlobShadow.LIFT)
	assert_true(blob.mesh == BlobShadow.shared_mesh(), "maillage partagé")
	blob.set_suppressed(true)
	assert_false(blob.visible, "masquée (assise dans un véhicule)")
	blob.set_suppressed(false)
	BlobShadow.set_enabled(tree, false)
	assert_false(blob.visible)
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED, "ombre portée rendue")


## Les personnages ont leur disque, sauf ceux assis dans la circulation ; au
## volant ou à la nage, il disparaît.
func test_characters_get_a_blob() -> void:
	BlobShadow.set_enabled(tree, true)
	var walker := CharacterVisual.new()
	walker.setup(CharacterLook.new())
	add_node(walker)
	assert_true(walker.blob != null and walker.blob.visible)
	assert_eq(walker.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	walker.set_pose(CharacterVisual.Pose.DRIVE, true)
	walker.animate(0.016, 0.0)
	assert_false(walker.blob.visible, "au volant : pas d'ombre au sol")
	walker.set_pose(CharacterVisual.Pose.NONE, true)
	walker.animate(0.016, 1.0)
	assert_true(walker.blob.visible)
	var driver := CharacterVisual.new()
	driver.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	driver.setup(CharacterLook.new())
	add_node(driver)
	assert_true(driver.blob == null, "chauffeur de la circulation : rien")


## Voitures et deux-roues : disque et halos ; pas les bateaux.
func test_vehicles_get_blob_and_lights() -> void:
	BlobShadow.set_enabled(tree, true)
	var car := VehicleCatalog.instantiate(load("res://data/vehicles/sedanita.tres") as VehicleData)
	add_node(car)
	assert_true(car.blob != null and car.blob.visible)
	var s := car.data.body_size
	assert_true(car.blob.scale.x > s.x and car.blob.scale.z > s.z, "le disque déborde de la caisse")
	assert_true(car._light_fx != null and car._light_fx.mesh == CarLights.mesh_for(car.data))
	var boat := VehicleCatalog.instantiate(VehicleCatalog.boat("cigarro_veloz"))
	add_node(boat)
	assert_true(boat.blob == null and boat._light_fx == null, "un bateau n'a ni disque ni halos")


## Les lampes : deux phares et deux feux pour une voiture, un et un pour une
## moto ; un halo = 6 sommets, une traînée = deux rubans de 6 sommets.
func test_light_meshes() -> void:
	var car := load("res://data/vehicles/sedanita.tres") as VehicleData
	var moto := load("res://data/vehicles/rayo_250.tres") as VehicleData
	assert_true(moto.two_wheels())
	for pair: Array in [[car, 2], [moto, 1]]:
		var data: VehicleData = pair[0]
		var lamps: Array = CarLights.lamps(data)
		assert_eq((lamps[0] as Array).size(), pair[1])
		for head: Vector3 in lamps[0]:
			assert_true(head.z < 0.0, "phares devant (-Z)")
		for tail: Vector3 in lamps[1]:
			assert_true(tail.z > 0.0, "feux derrière")
		var arrays := CarLights.mesh_for(data).surface_get_arrays(0)
		var kinds: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var count := {0: 0, 1: 0, 2: 0}
		for k in kinds:
			count[int(k.x)] += 1
		assert_eq(count[CarLights.Kind.HEAD], 6 * int(pair[1]))
		assert_eq(count[CarLights.Kind.TAIL], 6 * int(pair[1]))
		assert_eq(count[CarLights.Kind.TRAIL], 12 * int(pair[1]))
	assert_true(CarLights.mesh_for(car) == CarLights.mesh_for(car), "un maillage par modèle")


## Traînée : rien à l'arrêt ni en marche arrière, pleine à vive allure, par paliers.
func test_trail_steps() -> void:
	assert_eq(CarLights.trail_for(0.0), 0.0)
	assert_eq(CarLights.trail_for(-10.0), 0.0)
	assert_eq(CarLights.trail_for(60.0), 1.0)
	var last := 0.0
	var steps := {}
	for i in 60:
		var t := CarLights.trail_for(i * 0.5)
		assert_true(t >= last, "croissante")
		last = t
		steps[t] = true
	assert_true(steps.size() <= int(CarLights.TRAIL_STEPS) + 1, "par paliers : %d valeurs" % steps.size())


## Les feux allumés passent aussi aux halos, et la vitesse à la traînée.
func test_lights_follow_the_car() -> void:
	var car := VehicleCatalog.instantiate(load("res://data/vehicles/sedanita.tres") as VehicleData)
	add_node(car)
	car.flashing = true
	car.speed = 20.0
	car.refresh_lights()
	assert_eq(car._light_fx.get_instance_shader_parameter(&"lights_on"), 1.0)
	assert_true(car._light_fx.visible)
	assert_eq(car._light_fx.get_instance_shader_parameter(&"trail"), CarLights.trail_for(20.0))
	car.flashing = false
	car.refresh_lights()
	assert_eq(car._light_fx.get_instance_shader_parameter(&"lights_on"), 0.0)
	assert_false(car._light_fx.visible, "éteint : pas dessiné")


## Boule de feu : face à la caméra, grandit avec le rayon, s'en va.
func test_fireball() -> void:
	var boom := Explosion.new()
	boom.radius = 4.0
	boom.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(boom)
	var ball := boom._fireball
	assert_true(ball != null and ball.mesh == Explosion.fireball_mesh())
	assert_almost(ball.scale.x, 4.0 * Explosion.FIREBALL_SCALE)
	boom._process(Explosion.FIREBALL_TIME * 0.5)
	assert_almost(float(ball.get_instance_shader_parameter(&"age")), 0.5, 0.01)
	boom._process(Explosion.FIREBALL_TIME)
	assert_true(boom._fireball == null, "partie après %.1f s" % Explosion.FIREBALL_TIME)


## Les effets sont préparés au chargement (pas de compilation en jeu), et les
## vitres ont leurs reflets peints.
func test_shaders_are_warmed_up() -> void:
	var code := FileAccess.get_file_as_string("res://scripts/world/shader_warmup.gd")
	for name in ["fireball_mesh", "BlobShadow", "CarLights"]:
		assert_true(code.contains(name), "préparé : %s" % name)
	assert_true(FileAccess.get_file_as_string("res://scripts/world/island_world.gd").contains("ShaderWarmup.start"))
	for path in ["res://shaders/glass.gdshader", "res://shaders/building.gdshader"]:
		assert_true(FileAccess.get_file_as_string(path).contains("Reflet"), "reflets peints : %s" % path)
