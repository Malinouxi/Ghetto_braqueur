extends Node3D
## Galerie du mobilier et des palmiers (outil de développement). Options après
## `--` : --page=N (12 objets par page, tous modèles), --palmiers (les quatre
## espèces, de près puis de loin), --casse (épaves et débris des types cassés).

const PER_PAGE := 12


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 60)
	ground.mesh = plane
	add_child(ground)
	var page := 0
	var palms := false
	var stubs := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--page="):
			page = arg.trim_prefix("--page=").to_int()
		elif arg == "--palmiers":
			palms = true
		elif arg == "--casse":
			stubs = true
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	if palms:
		for s in 4:
			_show(Palms.mesh(s), Vector3(-15.0 + s * 7.5, 0, 0), 0.4)
			_show(Palms.mesh(s, true), Vector3(-11.6 + s * 7.5, 0, -9), 0.4)
		cam.position = Vector3(-2.5, 6.0, 17)
	else:
		var models := []
		for kind: StringName in StreetMeshes.SOLID.keys() + [&"lampadaire", &"banc", &"poubelle", &"cabine", &"bouche_incendie", &"arret_bus", &"kiosque", &"etal"]:
			for v in PropMeshes.variants(kind):
				models.append([kind, v])
		for k in PER_PAGE:
			var i := page * PER_PAGE + k
			if i < models.size():
				var mesh := Breakables._stub_mesh(models[i][0]) if stubs else PropMeshes.mesh(models[i][0], models[i][1])
				# Le devant (-Z) vers la caméra, un peu de trois quarts.
				_show(mesh, Vector3((k % 6 - 2.5) * 2.1, 0, -float(k / 6) * 3.2), PI + 0.45)
		cam.position = Vector3(0, 3.0, 8.0)
		cam.rotation_degrees.x = -14.0
	cam.make_current()
	var shot := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			shot = arg.trim_prefix("--screenshot=")
	if not shot.is_empty():
		for i in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()


func _show(mesh: Mesh, at: Vector3, yaw: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.rotation.y = yaw
	add_child(m)
	m.set_instance_shader_parameter(&"lights_on", 0.5)
