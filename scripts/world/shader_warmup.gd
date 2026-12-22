class_name ShaderWarmup
extends Node3D
## Prépare sous l'écran de chargement les shaders des effets qui n'existent
## pas encore au chargement (boule de feu des explosions, ombres en disques,
## halos des phares : refonte « Rétro ») : un petit carré de chacun devant la
## caméra pendant quelques images, puis tout disparaît. Sans ça, la
## compilation figerait le jeu à la première explosion.

const FRAMES := 4

var _frames := 0


## Accroche les carrés à la caméra en cours ; se retire seul.
static func start(world: Node) -> ShaderWarmup:
	var camera := world.get_viewport().get_camera_3d()
	if camera == null:
		return null
	var warm := ShaderWarmup.new()
	warm.name = "PreparationShaders"
	camera.add_child(warm)
	var meshes: Array[Mesh] = [Explosion.fireball_mesh(), BlobShadow.shared_mesh()]
	var lights := CarLights.material()
	var quad := QuadMesh.new()
	quad.material = lights
	meshes.append(quad)
	# Murs des intérieurs (cachés sous l'île tant qu'elle n'y entre pas).
	var walls := MeshKit.new()
	walls.add_box(Vector3.ONE, Transform3D.IDENTITY, Color.WHITE)
	var wall_material := ShaderMaterial.new()
	wall_material.shader = InteriorLight.SHADER
	meshes.append(walls.commit(wall_material))
	for i in meshes.size():
		var m := MeshInstance3D.new()
		m.mesh = meshes[i]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(-0.3 + 0.3 * i, 0.0, -3.0)
		m.scale = Vector3.ONE * 0.05
		if meshes[i] == quad:
			m.set_instance_shader_parameter(&"lights_on", 1.0)
		warm.add_child(m)
	return warm


func _process(_delta: float) -> void:
	_frames += 1
	if _frames > FRAMES:
		queue_free()
