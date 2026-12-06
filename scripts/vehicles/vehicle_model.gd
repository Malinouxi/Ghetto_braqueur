class_name VehicleModel
extends RefCounted
## Modèles provisoires des véhicules, construits en boîtes low-poly « années 80 ».
##
## Ils seront remplacés par de vrais modèles 3D ; le reste du code n'en dépend pas.

static var _materials := {}
static var _puff: GradientTexture2D


static func build(data: VehicleData) -> Node3D:
	var root := Node3D.new()
	root.name = "Modele"
	var s := data.body_size
	var bottom := data.ground_clearance
	var paint := material(data.body_color)
	var dark := material(Color(0.08, 0.08, 0.1))
	var trim := material(Color(0.25, 0.25, 0.27))
	var glass := material(Color(0.12, 0.16, 0.22), 0.15)
	var chrome := material(Color(0.8, 0.8, 0.82), 0.25)
	var head := emissive(Color(1.0, 0.95, 0.75))
	var tail := emissive(Color(0.9, 0.08, 0.05))

	var body_y := bottom + s.y * 0.5
	var cabin := data.cabin_size
	var cabin_y := bottom + s.y + cabin.y * 0.5
	_box(root, s, Vector3(0, body_y, 0), paint)
	_box(root, cabin, Vector3(0, cabin_y, data.cabin_offset_z), paint)
	# Vitres : une bande sombre un peu plus large que l'habitacle.
	_box(root, Vector3(cabin.x * 1.02, cabin.y * 0.62, cabin.z * 0.9),
			Vector3(0, cabin_y + cabin.y * 0.05, data.cabin_offset_z), glass)
	_box(root, Vector3(cabin.x * 0.92, cabin.y * 0.62, cabin.z * 1.02),
			Vector3(0, cabin_y + cabin.y * 0.05, data.cabin_offset_z), glass)
	# Pare-chocs.
	var bumper_y := bottom + 0.12
	var bumper_mat := chrome if data.wealth_tier >= 1 else trim
	_box(root, Vector3(s.x * 1.01, 0.16, 0.14), Vector3(0, bumper_y, -s.z * 0.5 - 0.04), bumper_mat)
	_box(root, Vector3(s.x * 1.01, 0.16, 0.14), Vector3(0, bumper_y, s.z * 0.5 + 0.04), bumper_mat)
	# Phares et feux.
	var light_y := bottom + s.y * 0.6
	for side in [-1.0, 1.0]:
		_box(root, Vector3(0.36, 0.12, 0.04), Vector3(side * (s.x * 0.5 - 0.28), light_y, -s.z * 0.5 - 0.01), head)
		_box(root, Vector3(0.36, 0.12, 0.04), Vector3(side * (s.x * 0.5 - 0.28), light_y, s.z * 0.5 + 0.01), tail)

	match data.body_style:
		&"wagon":
			# Panneaux en faux bois sur les flancs, comme il se doit.
			var wood := material(Color(0.45, 0.27, 0.12))
			for side in [-1.0, 1.0]:
				_box(root, Vector3(0.03, s.y * 0.45, s.z * 0.8), Vector3(side * (s.x * 0.5 + 0.01), body_y, 0.1), wood)
			_box(root, Vector3(cabin.x * 0.9, 0.05, cabin.z * 0.8), Vector3(0, bottom + s.y + cabin.y + 0.05, data.cabin_offset_z), chrome)
		&"sport":
			# Aileron arrière et phares escamotables.
			_box(root, Vector3(s.x * 0.95, 0.05, 0.35), Vector3(0, bottom + s.y + 0.22, s.z * 0.5 - 0.2), paint)
			for side in [-1.0, 1.0]:
				_box(root, Vector3(0.06, 0.2, 0.06), Vector3(side * s.x * 0.35, bottom + s.y + 0.1, s.z * 0.5 - 0.2), dark)
				_box(root, Vector3(0.4, 0.05, 0.3), Vector3(side * (s.x * 0.5 - 0.3), bottom + s.y + 0.02, -s.z * 0.5 + 0.35), dark)
		&"offroad":
			# Arceau, roue de secours et galerie.
			_box(root, Vector3(cabin.x * 0.95, 0.06, cabin.z * 0.9), Vector3(0, bottom + s.y + cabin.y + 0.08, data.cabin_offset_z), dark)
			var spare := CylinderMesh.new()
			spare.top_radius = data.wheel_radius
			spare.bottom_radius = data.wheel_radius
			spare.height = data.wheel_width
			spare.radial_segments = 12
			var spare_mesh := MeshInstance3D.new()
			spare_mesh.mesh = spare
			spare_mesh.material_override = dark
			spare_mesh.rotation_degrees = Vector3(90, 0, 0)
			spare_mesh.position = Vector3(0, body_y + 0.1, s.z * 0.5 + data.wheel_width * 0.5 + 0.02)
			root.add_child(spare_mesh)
	return root


static func build_wheel(data: VehicleData, left: bool) -> Node3D:
	var holder := Node3D.new()
	var tire := CylinderMesh.new()
	tire.top_radius = data.wheel_radius
	tire.bottom_radius = data.wheel_radius
	tire.height = data.wheel_width
	tire.radial_segments = 14
	tire.rings = 1
	var tire_mesh := MeshInstance3D.new()
	tire_mesh.mesh = tire
	tire_mesh.material_override = material(Color(0.07, 0.07, 0.08))
	tire_mesh.rotation_degrees = Vector3(0, 0, 90)
	holder.add_child(tire_mesh)
	# Jante, décalée vers l'extérieur.
	var hub := CylinderMesh.new()
	hub.top_radius = data.wheel_radius * 0.55
	hub.bottom_radius = data.wheel_radius * 0.55
	hub.height = 0.02
	hub.radial_segments = 8
	var hub_mesh := MeshInstance3D.new()
	hub_mesh.mesh = hub
	hub_mesh.material_override = material(Color(0.7, 0.7, 0.72), 0.3)
	hub_mesh.rotation_degrees = Vector3(0, 0, 90)
	hub_mesh.position.x = (-1.0 if left else 1.0) * data.wheel_width * 0.5
	holder.add_child(hub_mesh)
	return holder


static func build_wheel_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 20
	p.lifetime = 0.9
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 60.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, 0.5, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(1, 1, 1, 0.5)
	mat.albedo_texture = _puff_texture()
	quad.material = mat
	p.mesh = quad
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	return p


## Bouffée ronde et douce générée en code (aucune image à importer).
static func _puff_texture() -> GradientTexture2D:
	if _puff:
		return _puff
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.6))
	_puff = GradientTexture2D.new()
	_puff.gradient = g
	_puff.fill = GradientTexture2D.FILL_RADIAL
	_puff.fill_from = Vector2(0.5, 0.5)
	_puff.fill_to = Vector2(1.0, 0.5)
	_puff.width = 64
	_puff.height = 64
	return _puff


static func dust_color(surface: Surfaces.Type) -> Color:
	match surface:
		Surfaces.Type.DIRT:
			return Color(0.6, 0.45, 0.3)
		Surfaces.Type.SAND:
			return Color(0.92, 0.84, 0.62)
		Surfaces.Type.MUD:
			return Color(0.28, 0.2, 0.12)
		Surfaces.Type.GRASS:
			return Color(0.35, 0.55, 0.25)
		Surfaces.Type.GRAVEL:
			return Color(0.6, 0.58, 0.55)
	# Fumée de pneus sur les surfaces dures.
	return Color(0.9, 0.9, 0.9)


static func material(color: Color, roughness: float = 0.7) -> StandardMaterial3D:
	var key := "%s/%.2f" % [color.to_html(), roughness]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = roughness
		_materials[key] = m
	return _materials[key]


static func emissive(color: Color) -> StandardMaterial3D:
	var key := "emissive/%s" % color.to_html()
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.5
		_materials[key] = m
	return _materials[key]


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	parent.add_child(instance)
