class_name ScorchMarks
extends MultiMeshInstance3D
## Traces noires des explosions au sol (v1.1) : une tache déchiquetée, plus
## sombre au centre, posée à plat sur ce qu'il y a dessous ; elle reste
## `LIFE` s puis s'efface. Un tampon circulaire de `MAX_MARKS` taches dans un
## seul MultiMesh (un appel de dessin), comme les traces de pneus. Créé au
## chargement de l'île (matériau compilé avant la partie).

const GROUP := &"scorch_marks"
const MAX_MARKS := 24
const LIFE := 120.0
## La tache s'efface pendant ses FADE dernières secondes.
const FADE := 30.0
const HEIGHT_OFFSET := 0.035
const POINTS := 14

var _next := 0
## Âge de chaque tache (s), < 0 : libre.
var _age := PackedFloat32Array()
var _xforms: Array[Transform3D] = []
var _tick := 0.0
var _ray := PhysicsRayQueryParameters3D.new()

static var _mesh: ArrayMesh


static func get_or_create(context: Node) -> ScorchMarks:
	var tree := context.get_tree()
	var existing := tree.get_first_node_in_group(GROUP) as ScorchMarks
	if existing:
		return existing
	var marks := ScorchMarks.new()
	marks.name = "Brulures"
	var parent := tree.current_scene if tree.current_scene else tree.root
	parent.add_child.call_deferred(marks)
	return marks


## Une tache de rayon `size` (m) sous l'explosion en `at`.
static func add_at(context: Node, at: Vector3, size: float) -> void:
	if context.is_inside_tree():
		get_or_create(context).add(at, size)


func _init() -> void:
	add_to_group(GROUP)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = scorch_mesh()
	mm.instance_count = MAX_MARKS
	mm.visible_instance_count = MAX_MARKS
	multimesh = mm
	_age.resize(MAX_MARKS)
	_age.fill(-1.0)
	for i in MAX_MARKS:
		_xforms.append(Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		mm.set_instance_transform(i, _xforms[i])
		mm.set_instance_color(i, Color(1, 1, 1, 0))
	custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))
	_ray.collision_mask = 1


## Tache déchiquetée d'un mètre de rayon, noire au centre, qui se fond au bord
## (alpha des sommets). Matériau préparé une fois.
static func scorch_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Color(0.01, 0.009, 0.008, 1.0)
	var mid := Color(0.02, 0.018, 0.015, 0.9)
	var edge := Color(0.04, 0.035, 0.03, 0.0)
	var inner: Array[Vector3] = []
	var outer: Array[Vector3] = []
	for k in POINTS:
		var a := TAU * k / POINTS
		var dir := Vector3(cos(a), 0.0, sin(a))
		inner.append(dir * rng.randf_range(0.45, 0.65))
		outer.append(dir * rng.randf_range(0.8, 1.15))
	for k in POINTS:
		var k2 := (k + 1) % POINTS
		# Vers le haut (Y) : sens des aiguilles vu d'en haut.
		for v: Array in [[Vector3.ZERO, center], [inner[k2], mid], [inner[k], mid],
				[inner[k], mid], [inner[k2], mid], [outer[k2], edge],
				[inner[k], mid], [outer[k2], edge], [outer[k], edge]]:
			st.set_color(v[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	_mesh = st.commit()
	return _mesh


## Ajoute une tache en `at` (posée sur le sol juste dessous, s'il y en a).
func add(at: Vector3, size: float) -> void:
	var ground := at
	var normal := Vector3.UP
	if is_inside_tree():
		_ray.from = at + Vector3.UP * 1.0
		_ray.to = at + Vector3.DOWN * 3.0
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if hit.is_empty():
			return
		ground = hit["position"]
		normal = hit["normal"]
	var x := normal.cross(Vector3.FORWARD)
	if x.length_squared() < 0.01:
		x = normal.cross(Vector3.RIGHT)
	x = x.normalized().rotated(normal, randf() * TAU)
	var z := x.cross(normal)
	var xform := Transform3D(Basis(x * size, normal, z * size), ground + normal * HEIGHT_OFFSET)
	_xforms[_next] = xform
	_age[_next] = 0.0
	multimesh.set_instance_transform(_next, xform)
	multimesh.set_instance_color(_next, Color.WHITE)
	_next = (_next + 1) % MAX_MARKS


## Nombre de taches visibles.
func count() -> int:
	var n := 0
	for a in _age:
		if a >= 0.0:
			n += 1
	return n


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 0.5:
		return
	var step := _tick
	_tick = 0.0
	for i in MAX_MARKS:
		if _age[i] < 0.0:
			continue
		_age[i] += step
		if _age[i] >= LIFE:
			_age[i] = -1.0
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		elif _age[i] > LIFE - FADE:
			multimesh.set_instance_color(i, Color(1, 1, 1, (LIFE - _age[i]) / FADE))
