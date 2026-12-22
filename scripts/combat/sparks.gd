class_name Sparks
extends Node3D
## Étincelles (J9) : gerbe de petits traits lumineux quand une balle touche
## une voiture, ou quand une voiture percute quelque chose fort. Réserve de
## POOL émetteurs (rien n'est alloué pendant le jeu), matériau lumineux du
## combat (déjà compilé). Un seul nœud par scène (`Sparks.burst`).

const POOL := 6
## Plus loin que ça de la caméra, on ne s'embête pas (m).
const RANGE := 60.0

static var _current: Sparks
var _emitters: Array[CPUParticles3D] = []
var _next := 0


## Gerbe en `at`, vers `toward` (le rebond), `amount` étincelles (taille ×).
static func burst(at: Vector3, toward: Vector3, amount := 12) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var cam := tree.root.get_camera_3d()
	if cam and cam.global_position.distance_to(at) > RANGE:
		return
	if not is_instance_valid(_current) or not _current.is_inside_tree():
		_current = Sparks.new()
		_current.name = "Etincelles"
		tree.current_scene.add_child(_current)
	_current.emit(at, toward, amount)


func _ready() -> void:
	top_level = true
	var streak := BoxMesh.new()
	streak.size = Vector3(0.018, 0.16, 0.018)
	streak.material = CombatFx._glow_material()
	for i in POOL:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = 16
		ParticleBuffer.blank(p)
		p.lifetime = 0.45
		p.local_coords = false
		p.mesh = streak
		p.particle_flag_align_y = true
		p.spread = 50.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 8.0
		p.gravity = Vector3(0, -12.0, 0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.3
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(1.0, 0.97, 0.75), Color(1.0, 0.6, 0.15), Color(0.6, 0.15, 0.02)])
		p.color_ramp = ramp
		p.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
		add_child(p)
		_emitters.append(p)


func emit(at: Vector3, toward: Vector3, amount: int) -> void:
	var p := _emitters[_next]
	_next = (_next + 1) % _emitters.size()
	p.amount = clampi(amount, 4, 32)
	ParticleBuffer.blank(p)
	p.global_position = at
	var dir := toward.normalized() if toward.length_squared() > 0.0001 else Vector3.UP
	p.direction = dir + Vector3.UP * 0.4
	p.restart()


## Émetteurs prêts (tests).
func emitters() -> Array[CPUParticles3D]:
	return _emitters
