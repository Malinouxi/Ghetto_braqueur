extends Node3D
## Terrain d'essai (jalons J0 et J1).
##
## Une grande dalle d'asphalte entourée des autres surfaces (terre, sable,
## herbe, boue, gravier), avec tremplins, escalier, murs, caisses à renverser
## et quelques immeubles pour l'échelle. Construit en code pour rester facile
## à modifier ; chaque sol porte sa surface dans la métadonnée `surface`.

const S := Surfaces.Type
## Taille d'une case du damier au sol, en mètres (aide à sentir la vitesse).
const CHECKER_METERS := 4.0

const LAYER_WORLD := 1
const LAYER_PROPS := 1 << 4

var _checker: Texture2D
var _materials := {}


func _ready() -> void:
	_checker = _make_checker_texture()
	_build_environment()
	_build_ground()
	_build_obstacles()
	_build_props()
	_build_city_blocks()
	_park_vehicles()
	EventBus.vehicle_spawn_requested.connect(_spawn_vehicle_near_player)
	var args := OS.get_cmdline_user_args()
	if "--demo-drive" in args:
		_demo_drive.call_deferred(&"sport", false)
	elif "--demo-sand" in args:
		_demo_drive.call_deferred(&"offroad", true)
	elif "--demo-moto" in args:
		_demo_drive.call_deferred(&"moto", false)
	elif "--demo-profiles" in args or Array(args).any(func(a: String) -> bool: return a.begins_with("--demo-profiles=")):
		_demo_profiles.call_deferred()


# --- Ambiance ---------------------------------------------------------------

func _build_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.28, 0.5, 0.86)
	sky_material.sky_horizon_color = Color(0.86, 0.8, 0.72)
	sky_material.ground_horizon_color = Color(0.86, 0.8, 0.72)
	sky_material.ground_bottom_color = Color(0.3, 0.28, 0.3)
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.8, 0.78, 0.75)
	env.fog_density = 0.0015
	env.fog_sky_affect = 0.0

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Soleil"
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 1.4
	sun.shadow_enabled = Settings.shadows
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 80.0
	sun.add_to_group(&"sun")
	add_child(sun)


# --- Sols -------------------------------------------------------------------

func _build_ground() -> void:
	# Dalle centrale et bandes de surfaces autour (le dessus des sols est à y = 0).
	_ground(Vector3(0, 0, 0), Vector2(120, 120), S.ASPHALT)
	_ground(Vector3(85, 0, 0), Vector2(50, 120), S.DIRT)
	_ground(Vector3(-85, 0, 0), Vector2(50, 120), S.SAND)
	_ground(Vector3(0, 0, -85), Vector2(220, 50), S.GRASS)
	_ground(Vector3(0, 0, 85), Vector2(120, 50), S.MUD)
	_ground(Vector3(85, 0, 85), Vector2(50, 50), S.GRAVEL)
	_ground(Vector3(-85, 0, 85), Vector2(50, 50), S.GRAVEL)

	# Place en béton surélevée de 15 cm (bordure de trottoir) et ponton en bois sur le sable.
	_box(Vector3(-32, 0.075, -32), Vector3(30, 0.15, 30), S.CONCRETE)
	_box(Vector3(-85, 0.15, 30), Vector3(8, 0.3, 40), S.WOOD)

	for zone in [
		[Vector3(0, 0, 30), "ASPHALTE"], [Vector3(85, 0, 0), "TERRE"],
		[Vector3(-85, 0, 0), "SABLE"], [Vector3(0, 0, -85), "HERBE"],
		[Vector3(0, 0, 85), "BOUE"], [Vector3(85, 0, 85), "GRAVIER"],
		[Vector3(-85, 0, 85), "GRAVIER"], [Vector3(-32, 0, -32), "BÉTON"],
	]:
		_sign(zone[0] + Vector3.UP * 6.0, zone[1])


func _ground(center: Vector3, size: Vector2, surface: Surfaces.Type) -> void:
	_box(center - Vector3(0, 0.5, 0), Vector3(size.x, 1.0, size.y), surface)


# --- Obstacles --------------------------------------------------------------

func _build_obstacles() -> void:
	# Tremplins.
	_ramp(Vector3(20, 0, 10), 0.0, Vector2(8, 12), 15.0, S.ASPHALT)
	_ramp(Vector3(35, 0, -20), 90.0, Vector2(6, 10), 22.0, S.ASPHALT)
	_ramp(Vector3(85, 0, -30), 0.0, Vector2(10, 14), 18.0, S.DIRT)
	_ramp(Vector3(-85, 0, -30), 180.0, Vector2(10, 10), 12.0, S.SAND)

	# Plateforme de 2 m avec un escalier (marches visuelles, collision en pente douce).
	_box(Vector3(-20, 1.0, 30), Vector3(10, 2, 10), S.CONCRETE)
	_stairs(Vector3(-20, 0, 39.5), 10, Vector3(4, 0.2, 0.45))

	# Murs et piliers pour tester la caméra.
	_box(Vector3(10, 2, -35), Vector3(20, 4, 0.6), S.CONCRETE)
	for i in 5:
		_box(Vector3(-5 + i * 5, 2.5, -45), Vector3(1, 5, 1), S.CONCRETE)


func _ramp(base: Vector3, yaw_deg: float, size: Vector2, angle_deg: float, surface: Surfaces.Type) -> void:
	# Plan incliné : le bord bas affleure le sol, le bord haut sert de tremplin.
	var thickness := 1.0
	var angle := deg_to_rad(angle_deg)
	var body := _box(Vector3.ZERO, Vector3(size.x, thickness, size.y), surface)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis(Vector3.RIGHT, angle)
	var top_center := Vector3(0, size.y * 0.5 * sin(angle), 0)
	var offset := basis * Vector3(0, -thickness * 0.5, 0)
	body.transform = Transform3D(basis, base + top_center + offset)


func _stairs(bottom_front: Vector3, steps: int, step_size: Vector3) -> void:
	var material := _material_for(S.CONCRETE)
	for i in steps:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(step_size.x, step_size.y * (i + 1), step_size.z)
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = material
		instance.position = bottom_front + Vector3(0, step_size.y * (i + 1) * 0.5, -step_size.z * (i + 0.5))
		add_child(instance)
	# Collision : une pente lisse sous les marches, plus agréable à monter.
	var run := step_size.z * steps
	var rise := step_size.y * steps
	var length := Vector2(run, rise).length()
	var angle := atan2(rise, run)
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.set_meta(Surfaces.META_KEY, S.CONCRETE)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(step_size.x, 0.2, length)
	shape.shape = box
	body.add_child(shape)
	body.transform = Transform3D(Basis(Vector3.RIGHT, angle),
			bottom_front + Vector3(0, rise * 0.5 - 0.1, -run * 0.5))
	add_child(body)


# --- Objets dynamiques ------------------------------------------------------

func _build_props() -> void:
	# Pyramides de caisses.
	for pile in [Vector3(-10, 0, 15), Vector3(45, 0, 30), Vector3(80, 0, 40)]:
		for row in 3:
			for i in 3 - row:
				_crate(pile + Vector3(i * 1.05 + row * 0.52, 0.5 + row * 1.0, 0))
	# Barils.
	for i in 6:
		_barrel(Vector3(-40 + i * 1.2, 0.6, 10))


func _crate(pos: Vector3) -> void:
	var body := RigidBody3D.new()
	body.mass = 15.0
	body.collision_layer = LAYER_PROPS
	body.collision_mask = 0b11111
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3.ONE
	mesh.mesh = box_mesh
	mesh.material_override = _flat_material(Color(0.72, 0.52, 0.28))
	body.add_child(mesh)
	add_child(body)


func _barrel(pos: Vector3) -> void:
	var body := RigidBody3D.new()
	body.mass = 25.0
	body.collision_layer = LAYER_PROPS
	body.collision_mask = 0b11111
	body.position = pos
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.4
	cylinder.height = 1.2
	shape.shape = cylinder
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cylinder_mesh := CylinderMesh.new()
	cylinder_mesh.top_radius = 0.4
	cylinder_mesh.bottom_radius = 0.4
	cylinder_mesh.height = 1.2
	cylinder_mesh.radial_segments = 12
	mesh.mesh = cylinder_mesh
	mesh.material_override = _flat_material(Color(0.75, 0.15, 0.12))
	body.add_child(mesh)
	add_child(body)


# --- Véhicules ----------------------------------------------------------------

func _park_vehicles() -> void:
	# Une rangée de voitures garées devant le point de départ, nez vers le nord.
	var catalog := VehicleCatalog.load_all()
	for i in catalog.size():
		var v := Vehicle.create(catalog[i])
		v.position = Vector3(-9.0 + i * 6.0, 0.3, -2.0)
		add_child(v)


## Démonstrations pour les captures d'écran automatiques :
## « -- --demo-drive » : l'héroïne vole la sportive et fait un dérapage ;
## « -- --demo-sand » : elle traverse le sable en 4x4 ;
## « -- --demo-moto » : elle prend la moto et vire à gauche (penchée).
## (Et « -- --demo-profiles », plus bas.)
func _demo_drive(style: StringName, on_sand: bool) -> void:
	await get_tree().create_timer(0.3).timeout
	var player := get_tree().get_first_node_in_group(&"player") as Player
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v.data.body_style == style:
			if on_sand:
				v.global_transform = Transform3D(Basis.IDENTITY, Vector3(-75.0, 0.6, 40.0))
				v.reset_physics_interpolation()
			player.enter_vehicle(v)
			break
	Input.action_press(&"accelerate")
	if on_sand:
		return
	await get_tree().create_timer(2.0).timeout
	Input.action_press(&"steer_left", 0.8)
	if style != &"moto":
		Input.action_press(&"handbrake")
		await get_tree().create_timer(0.6).timeout
		Input.action_release(&"handbrake")


## « -- --demo-profiles » : les véhicules garés de profil, côte à côte, vus
## d'une caméra fixe (vérifier roues et carrosseries), chacun avec son
## conducteur ; la dépanneuse remorque une berline.
func _demo_profiles() -> void:
	var x := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var truck: Vehicle = null
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		var length := ParkedCars.vehicle_length(v.data)
		# Place pour la voiture remorquée derrière la dépanneuse.
		if v.tow:
			x += 5.0
		x += length * 0.5
		v.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x, 0.4, -10.0))
		v.reset_physics_interpolation()
		x += length * 0.5 + 1.2
		var driver := CharacterVisual.new()
		v.seat_parent().add_child(driver)
		driver.setup(CharacterLook.random(&"moyen", rng))
		driver.set_pose(TrafficCar.seated_pose(v.data), true)
		driver.position = TrafficCar.seat_position(v.data, driver.look.height)
		if v.tow:
			truck = v
	if truck:
		# Une berline de plus, accrochée derrière la dépanneuse.
		var towed := Vehicle.create(load("res://data/vehicles/sedanita.tres"))
		towed.paint = Color(0.2, 0.45, 0.7)
		add_child(towed)
		await get_tree().physics_frame
		truck.tow.attach(towed, -1)
	# « --demo-profiles=N » : caméra centrée sur le N-ième véhicule (de près).
	var focus := x * 0.5
	var distance := x * 0.75
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo-profiles="):
			var nodes := get_tree().get_nodes_in_group(Vehicle.GROUP)
			var index := clampi(arg.trim_prefix("--demo-profiles=").to_int(), 0, nodes.size() - 1)
			focus = (nodes[index] as Node3D).global_position.x
			distance = 9.0
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.global_position = Vector3(focus, 2.4, -10.0 + distance)
	cam.look_at(Vector3(focus, 0.8, -10.0))
	cam.make_current()


func _spawn_vehicle_near_player(index: int) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var catalog := VehicleCatalog.load_all()
	if player == null or catalog.is_empty():
		return
	var rig := player.get_node_or_null(^"CameraRig") as CameraRig
	var yaw := rig.yaw if rig else 0.0
	var forward := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var v := Vehicle.create(catalog[index % catalog.size()])
	v.transform = Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), player.global_position + forward * 6.0 + Vector3.UP * 0.8)
	add_child(v)


# --- Décor ------------------------------------------------------------------

func _build_city_blocks() -> void:
	# Quelques immeubles au nord-ouest pour donner l'échelle.
	var colors := [Color(0.85, 0.75, 0.6), Color(0.6, 0.7, 0.8), Color(0.9, 0.6, 0.5), Color(0.7, 0.8, 0.65)]
	var heights := [12.0, 24.0, 8.0, 18.0, 30.0, 10.0]
	for i in heights.size():
		var h: float = heights[i]
		var pos := Vector3(-50 + (i % 3) * 16, h * 0.5, -55 - floori(i / 3.0) * 16)
		var body := _box(pos, Vector3(12, h, 12), S.CONCRETE)
		var mesh := body.get_child(1) as MeshInstance3D
		mesh.material_override = _flat_material(colors[i % colors.size()])


# --- Outils de construction -------------------------------------------------

func _box(center: Vector3, size: Vector3, surface: Surfaces.Type) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	body.position = center
	body.set_meta(Surfaces.META_KEY, surface)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	mesh.material_override = _material_for(surface)
	body.add_child(mesh)
	add_child(body)
	return body


func _sign(pos: Vector3, text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.pixel_size = 0.04
	label.font_size = 96
	label.outline_size = 24
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)


func _material_for(surface: Surfaces.Type) -> StandardMaterial3D:
	if not _materials.has(surface):
		var material := StandardMaterial3D.new()
		material.albedo_color = Surfaces.DEBUG_COLORS[surface]
		material.albedo_texture = _checker
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE / (CHECKER_METERS * 2.0)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.roughness = 0.9
		_no_sun_glint(material)
		_materials[surface] = material
	return _materials[surface]


func _flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	_no_sun_glint(material)
	return material


## Lambert sans reflet : l'éclairage par défaut (Burley + GGX) fait des points
## noirs face au soleil sur téléphone (voir shaders/include/lighting.gdshaderinc).
static func _no_sun_glint(material: StandardMaterial3D) -> void:
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED


func _make_checker_texture() -> Texture2D:
	var size := 64
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var light := (floori(x / 32.0) + floori(y / 32.0)) % 2 == 0
			image.set_pixel(x, y, Color(1, 1, 1) if light else Color(0.84, 0.84, 0.84))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
