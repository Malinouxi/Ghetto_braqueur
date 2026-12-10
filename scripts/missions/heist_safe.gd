class_name HeistSafe
extends Node3D
## Un coffre-fort qu'on perce (J8) : la villa du juge, la banque. Elle reste à
## pied devant sa porte (−Z local, à moins de REACH) pendant `drill_time`
## secondes (on peut s'interrompre : ça reprend où ça en était) ; la porte
## s'ouvre. Coffre solide (collision), bruyant (stimulus de temps en temps).

const SIZE := Vector3(0.9, 1.2, 0.8)
const REACH := 1.6
const NOISE_EVERY := 1.2

static var _body_mesh: ArrayMesh
static var _door_mesh: ArrayMesh

var drill_time := 8.0
var progress := 0.0
var opened := false
var _door: MeshInstance3D
var _noise := 0.0


func _ready() -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = body_mesh()
	mesh.visibility_range_end = 90.0
	add_child(mesh)
	# Porte sur ses gonds (à gauche vu de face).
	var hinge := Node3D.new()
	hinge.name = "Gonds"
	hinge.position = Vector3(-SIZE.x * 0.5, 0.0, -SIZE.z * 0.5)
	add_child(hinge)
	_door = MeshInstance3D.new()
	_door.mesh = door_mesh()
	_door.position = Vector3(SIZE.x * 0.5, 0.0, 0.0)
	_door.visibility_range_end = 90.0
	hinge.add_child(_door)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE
	cs.shape = box
	cs.position = Vector3(0, SIZE.y * 0.5, 0)
	body.add_child(cs)
	add_child(body)


## Où se tenir pour percer : devant la porte, au sol.
func front() -> Vector3:
	return global_transform * Vector3(0.0, 0.0, -SIZE.z * 0.5 - 0.7)


## Une image : elle est en `heroine`, à pied ou non. Vrai quand ça s'ouvre.
func step(delta: float, heroine: Vector3, on_foot: bool) -> bool:
	if opened:
		return false
	var d := front() - heroine
	if not on_foot or Vector2(d.x, d.z).length() > REACH or absf(d.y) > 1.5:
		return false
	progress = minf(progress + delta / drill_time, 1.0)
	_noise -= delta
	if _noise <= 0.0:
		_noise = NOISE_EVERY
		EventBus.stimulus_emitted.emit(&"agression", global_position, 14.0, self)
	if progress >= 1.0:
		open()
		return true
	return false


func open() -> void:
	opened = true
	progress = 1.0
	if _door:
		(_door.get_parent() as Node3D).rotation.y = 1.9


## Caisse d'acier vert sombre, liseré, pieds.
static func body_mesh() -> ArrayMesh:
	if _body_mesh:
		return _body_mesh
	var kit := MeshKit.new()
	var steel := Color(0.2, 0.26, 0.22)
	kit.add_box(Vector3(SIZE.x, SIZE.y - 0.08, SIZE.z), Transform3D(Basis.IDENTITY, Vector3(0, SIZE.y * 0.5 + 0.04, 0)), steel)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.1, 0.08, 0.1), Transform3D(Basis.IDENTITY, Vector3(sx * 0.35, 0.04, sz * 0.3)), Color(0.1, 0.1, 0.1))
	# L'intérieur : liasses et lingots (visibles porte ouverte).
	kit.add_box(Vector3(SIZE.x - 0.16, 0.04, SIZE.z - 0.2), Transform3D(Basis.IDENTITY, Vector3(0, 0.55, -0.02)), Color(0.15, 0.15, 0.15))
	for k in 3:
		kit.add_box(Vector3(0.2, 0.08, 0.12), Transform3D(Basis.IDENTITY, Vector3(-0.22 + k * 0.22, 0.62, -0.25)), Color(0.4, 0.62, 0.38))
		kit.add_box(Vector3(0.2, 0.08, 0.1), Transform3D(Basis.IDENTITY, Vector3(-0.22 + k * 0.22, 0.3, -0.25)), LandmarkModel.GOLD)
	_body_mesh = kit.commit(MeshKit.vertex_color_material(0.45))
	return _body_mesh


## Porte : plaque d'acier, cadran laiton, poignée.
static func door_mesh() -> ArrayMesh:
	if _door_mesh:
		return _door_mesh
	var kit := MeshKit.new()
	var steel := Color(0.24, 0.3, 0.26)
	kit.add_box(Vector3(SIZE.x - 0.04, SIZE.y - 0.16, 0.08), Transform3D(Basis.IDENTITY, Vector3(0, SIZE.y * 0.5 + 0.04, -0.04)), steel)
	var lie := Basis(Vector3.RIGHT, PI * 0.5)
	kit.add_cylinder(0.13, 0.13, 0.05, 12, Transform3D(lie, Vector3(0.05, SIZE.y * 0.6, -0.1)), LandmarkModel.BRASS)
	kit.add_box(Vector3(0.05, 0.25, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.28, SIZE.y * 0.45, -0.11)), Color(0.8, 0.8, 0.8))
	_door_mesh = kit.commit(MeshKit.vertex_color_material(0.45))
	return _door_mesh
