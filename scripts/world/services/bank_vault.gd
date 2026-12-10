class_name BankVault
extends Node3D
## La porte ronde de la chambre forte de la Banque Centrale (J8) : un disque
## d'acier avec son volant, qui bouche l'ouverture de la cloison
## (LandmarkModel.vault_door_local). Fermée, elle arrête tout ; `open()` la
## fait pivoter sur ses gonds (côté gauche vu du couloir) en OPEN_TIME s.

const RADIUS := 1.55
const THICKNESS := 0.55
const OPEN_TIME := 3.0
const OPEN_ANGLE := 1.9

static var current: BankVault
static var _mesh: ArrayMesh

var is_open := false
var _hinge: Node3D
var _body: StaticBody3D
var _t := 0.0


## Posée dans le repère du bâtiment (`building` : transform du service).
static func create(building: Transform3D) -> BankVault:
	var v := BankVault.new()
	v.name = "PorteChambreForte"
	v.transform = building * LandmarkModel.vault_door_local()
	return v


func _ready() -> void:
	current = self
	# Gonds à gauche (x −RADIUS), la porte devant (vers −Z) de l'axe.
	_hinge = Node3D.new()
	_hinge.position = Vector3(-RADIUS, 0.0, -LandmarkModel.VAULT_WALL * 0.5)
	add_child(_hinge)
	var mesh := MeshInstance3D.new()
	mesh.mesh = door_mesh()
	mesh.position = Vector3(RADIUS, 0.0, 0.0)
	mesh.visibility_range_end = 120.0
	_hinge.add_child(mesh)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(RADIUS * 2.0, 3.2, THICKNESS)
	shape.shape = box
	shape.position = Vector3(RADIUS, 0.1, 0.0)
	_body.add_child(shape)
	_hinge.add_child(_body)


func _exit_tree() -> void:
	if current == self:
		current = null


func open() -> void:
	if is_open:
		return
	is_open = true
	set_physics_process(true)


## Refermée d'un coup (nouvelle partie, braquage raté).
func close() -> void:
	is_open = false
	_t = 0.0
	_hinge.rotation.y = 0.0


func _physics_process(delta: float) -> void:
	if not is_open:
		set_physics_process(false)
		return
	_t = minf(_t + delta / OPEN_TIME, 1.0)
	# Elle pivote vers le couloir (−Z).
	_hinge.rotation.y = OPEN_ANGLE * smoothstep(0.0, 1.0, _t)
	if _t >= 1.0:
		set_physics_process(false)


## Disque d'acier, bourrelet, volant à rayons et verrous (partagé).
static func door_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var kit := MeshKit.new()
	var steel := Color(0.58, 0.6, 0.64)
	var dark := Color(0.3, 0.31, 0.34)
	var face := -THICKNESS * 0.5
	var lie := Basis(Vector3.RIGHT, PI * 0.5)
	kit.add_cylinder(RADIUS, RADIUS, THICKNESS, 24, Transform3D(lie, Vector3.ZERO), steel)
	kit.add_cylinder(RADIUS * 0.82, RADIUS * 0.82, 0.06, 24, Transform3D(lie, Vector3(0, 0, face - 0.02)), dark)
	kit.add_cylinder(0.18, 0.18, 0.25, 12, Transform3D(lie, Vector3(0, 0, face - 0.15)), Color(0.85, 0.66, 0.25))
	for i in 3:
		var spoke := Basis(Vector3.BACK, i * PI / 3.0)
		kit.add_box(Vector3(1.4, 0.07, 0.07), Transform3D(spoke, Vector3(0, 0, face - 0.26)), Color(0.85, 0.66, 0.25))
	kit.add_cylinder(0.7, 0.7, 0.05, 20, Transform3D(lie, Vector3(0, 0, face - 0.27)), Color(0.85, 0.66, 0.25))
	for i in 8:
		var a := i * TAU / 8.0
		kit.add_box(Vector3(0.18, 0.18, 0.08), Transform3D(Basis.IDENTITY, Vector3(cos(a), sin(a), 0) * (RADIUS * 0.9) + Vector3(0, 0, face - 0.04)), dark)
	_mesh = kit.commit(MeshKit.vertex_color_material(0.4))
	return _mesh
