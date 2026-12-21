class_name Pyre
extends Node3D
## Un bûcher du Prophète (« Le signe », Cabines 4/6) : un tas de palettes et
## de pneus sur la plage. Une cible du combat (groupe Combat.TARGET_GROUP)
## qui ne meurt pas : le lance-flammes, une explosion, un Molotov (flaque de
## feu : `catch_fire`) ou quelqu'un qui brûle dessus l'allument. Les balles
## n'y font rien. Allumé : flammes, fumée noire, lueur.

signal lit_up

const WOOD := Color(0.5, 0.33, 0.18)
const TIRE := Color(0.08, 0.08, 0.08)

var lit := false

var _light: OmniLight3D

static var _mesh: ArrayMesh


func _ready() -> void:
	add_to_group(Combat.TARGET_GROUP)
	var m := MeshInstance3D.new()
	m.mesh = pyre_mesh()
	m.visibility_range_end = 220.0
	add_child(m)


## Allume le bûcher (une seule fois).
func light() -> void:
	if lit:
		return
	lit = true
	var flames := Incident.flames(64)
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flames.emission_box_extents = Vector3(0.7, 0.7, 0.7)
	flames.lifetime = 1.1
	flames.initial_velocity_max = 2.6
	flames.scale_amount_min = 2.4
	flames.scale_amount_max = 4.2
	flames.position = Vector3.UP * 0.9
	add_child(flames)
	flames.emitting = true
	var smoke := Incident.smoke()
	smoke.position = Vector3.UP * 2.4
	add_child(smoke)
	smoke.emitting = true
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 12.0
	_light.light_energy = 3.0
	_light.position = Vector3.UP * 1.6
	add_child(_light)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = CombatSounds.get_sound(&"flammes")
	sound.unit_size = 5.0
	sound.max_distance = 45.0
	sound.volume_db = -4.0
	add_child(sound)
	sound.play()
	lit_up.emit()


func catch_fire() -> void:
	light()


func _process(_delta: float) -> void:
	if _light:
		var t := Time.get_ticks_msec() * 0.001
		_light.light_energy = 2.7 + 0.6 * sin(t * 17.0) * sin(t * 5.3)


# --- Cible du combat -----------------------------------------------------------

func is_target_valid() -> bool:
	return not lit and is_inside_tree()


func can_take_hit() -> bool:
	return not lit


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 0.8


func hit_capsule() -> Array:
	return [global_position + Vector3.UP * 0.3, global_position + Vector3.UP * 1.3, 0.8]


## Le feu (lance-flammes, flammes de Burning : arme nulle) et les explosions
## l'allument ; le reste ricoche.
func take_hit(_amount: float, _from: Vector3, _direction: Vector3, weapon: WeaponData) -> bool:
	if weapon == null or weapon.flame or weapon.id == &"souffle":
		light()
	return false


func is_threat() -> bool:
	return false


## Palettes en croix, pneus empilés, un mannequin du Maire au sommet.
static func pyre_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var kit := MeshKit.new()
	for k in 4:
		var y := 0.1 + k * 0.22
		var turn := Basis(Vector3.UP, k * PI * 0.5 + 0.2)
		for j in 3:
			kit.add_box(Vector3(1.6 - k * 0.25, 0.08, 0.18), Transform3D(turn, turn * Vector3(0, y, (j - 1) * 0.5 * (1.0 - k * 0.15))), WOOD.darkened(0.1 * (k % 2)))
	for k in 2:
		kit.add_cylinder(0.42, 0.42, 0.2, 12, Transform3D(Basis.IDENTITY, Vector3(0, 1.05 + k * 0.2, 0)), TIRE, true, TIRE.lightened(0.1))
	# Un poteau et un épouvantail en costume crème (le Prophète ne l'aime pas).
	kit.add_box(Vector3(0.08, 1.4, 0.08), Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0)), WOOD)
	kit.add_box(Vector3(0.7, 0.08, 0.08), Transform3D(Basis.IDENTITY, Vector3(0, 2.0, 0)), WOOD)
	kit.add_box(Vector3(0.36, 0.5, 0.2), Transform3D(Basis.IDENTITY, Vector3(0, 1.95, 0)), Color(0.95, 0.92, 0.82))
	kit.add_box(Vector3(0.2, 0.22, 0.2), Transform3D(Basis.IDENTITY, Vector3(0, 2.35, 0)), Color(0.85, 0.75, 0.55))
	_mesh = kit.commit(MeshKit.vertex_color_material(0.9))
	return _mesh
