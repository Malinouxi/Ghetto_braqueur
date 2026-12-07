extends Node3D
## Galerie des personnages (outil de développement) : l'héroïne et une rangée
## de PNJ tirés au hasard, chacun dans une pose. Options après `--` :
## --pose=<numéro> (même pose pour tous), --walk (tout le monde marche sur place),
## --style=<ghetto|moyen|riche|plage|affaires>, --seed=<n>.

const COUNT := 14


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
	plane.size = Vector2(40, 20)
	ground.mesh = plane
	add_child(ground)

	var pose := -1
	var walk := false
	var style := &""
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pose="):
			pose = arg.trim_prefix("--pose=").to_int()
		elif arg == "--walk":
			walk = true
		elif arg.begins_with("--style="):
			style = StringName(arg.trim_prefix("--style="))
		elif arg.begins_with("--seed="):
			rng.seed = arg.trim_prefix("--seed=").to_int()
	var styles: Array[StringName] = [&"ghetto", &"moyen", &"riche", &"plage", &"affaires"]
	for i in COUNT:
		var look := CharacterLook.marisol() if i == 0 else CharacterLook.random(style if style != &"" else styles[i % styles.size()], rng)
		var c := CharacterVisual.new()
		add_child(c)
		c.setup(look, CharacterModel.PLAYER_ROW if i == 0 else -1)
		var row := i / 7
		c.position = Vector3((i % 7 - 3) * 1.1, 0, -row * 2.2)
		c.rotation.y = PI + 0.35
		var p := pose if pose >= 0 else (i % CharacterVisual.Pose.size() if not walk else 0)
		c.set_pose(p as CharacterVisual.Pose, true)
		c.set_meta(&"walk", walk or pose < 0 and i % 3 == 0)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.0, 6.2)
	cam.rotation_degrees = Vector3(-12, 0, 0)
	cam.fov = 55
	add_child(cam)


func _process(delta: float) -> void:
	for c in get_children():
		if c is CharacterVisual:
			var speed := 1.4 if c.get_meta(&"walk") and c.pose == CharacterVisual.Pose.NONE else 0.0
			(c as CharacterVisual).animate(delta, speed)
