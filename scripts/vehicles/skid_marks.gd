class_name SkidMarks
extends MultiMeshInstance3D
## Traces de pneus : un tampon circulaire de quadrilatères dans un seul
## MultiMesh (un seul draw call pour toutes les traces du niveau).

const GROUP := &"skid_marks"
const MAX_MARKS := 600
const HEIGHT_OFFSET := 0.02

var _next := 0


## Renvoie l'instance du niveau courant, en la créant si besoin.
static func get_or_create(context: Node) -> SkidMarks:
	var tree := context.get_tree()
	var existing := tree.get_first_node_in_group(GROUP) as SkidMarks
	if existing:
		return existing
	var marks := SkidMarks.new()
	var parent := tree.current_scene if tree.current_scene else tree.root
	parent.add_child.call_deferred(marks)
	return marks


func _init() -> void:
	add_to_group(GROUP)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.05, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = MAX_MARKS
	mm.visible_instance_count = 0
	multimesh = mm
	# Le tampon couvre tout le niveau : pas de culling par la boîte englobante.
	custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))


## Ajoute un segment de trace entre deux points de contact.
func add_segment(from: Vector3, to: Vector3, normal: Vector3, width: float) -> void:
	var dir := to - from
	var length := dir.length()
	if length < 0.01:
		return
	var z := dir / length
	var x := normal.cross(z).normalized()
	var basis := Basis(x * width, normal, z * length)
	var center := (from + to) * 0.5 + normal * HEIGHT_OFFSET
	multimesh.set_instance_transform(_next, Transform3D(basis, center))
	_next = (_next + 1) % MAX_MARKS
	multimesh.visible_instance_count = mini(multimesh.visible_instance_count + 1, MAX_MARKS)
