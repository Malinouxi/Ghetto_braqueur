class_name SecurityCamera
extends Node3D
## Caméra de surveillance au plafond de la banque ou de la bijouterie (J8),
## objectif vers −Z local. Elle filme ce qui est devant elle (`sees`) ;
## pendant un braquage (`armed`), on peut la casser (coup ou balle) : si
## une caméra en état filme quand l'alarme sonne, la police a son visage
## (une étoile de plus, StepHeist).

signal broken_now(camera: SecurityCamera)

## Portée et demi-angle du champ (cosinus) de l'objectif.
const RANGE := 16.0
const CONE := 0.5

static var _mesh: ArrayMesh

var armed := false
var broken := false
## Coupée à distance (Luz, « Les invitations »).
var jammed := false
var _head: MeshInstance3D


func _ready() -> void:
	add_to_group(Combat.TARGET_GROUP)
	_head = MeshInstance3D.new()
	_head.mesh = camera_mesh()
	_head.visibility_range_end = 60.0
	_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Penchée vers le sol.
	_head.rotation.x = -0.45
	add_child(_head)


## Elle est dans le champ, et rien entre l'objectif et elle.
func sees(at: Vector3) -> bool:
	if broken or jammed or Squad.jams(global_position):
		return false
	var to := at + Vector3.UP * 1.2 - global_position
	var d := to.length()
	if d > RANGE or d < 0.01:
		return false
	var forward := -global_basis.z
	forward.y = 0.0
	var flat := Vector3(to.x, 0.0, to.z)
	if flat.length() > 1.5 and forward.normalized().dot(flat.normalized()) < CONE:
		return false
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return true
	var ray := PhysicsRayQueryParameters3D.create(global_position - global_basis.z * 0.4, at + Vector3.UP * 1.2, 1)
	return space.intersect_ray(ray).is_empty()


# --- Cible (Combat.TARGET_GROUP) ----------------------------------------------------

func is_target_valid() -> bool:
	return armed and not broken and is_visible_in_tree()


func can_take_hit() -> bool:
	return is_target_valid()


func aim_point() -> Vector3:
	return global_position


func hit_capsule() -> Array:
	return [global_position + Vector3.UP * 0.1, global_position - global_basis.z * 0.4, 0.35]


func is_threat() -> bool:
	return false


func take_hit(_amount: float, _from: Vector3, _direction: Vector3, _weapon: WeaponData) -> bool:
	if broken:
		return false
	broken = true
	_head.rotation.x = -1.3
	_head.rotation.z = 0.5
	broken_now.emit(self)
	return false


func repair() -> void:
	broken = false
	_head.rotation = Vector3(-0.45, 0.0, 0.0)


## Boîtier gris, objectif noir, voyant rouge, support au plafond.
static func camera_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var kit := MeshKit.new()
	kit.add_box(Vector3(0.08, 0.3, 0.08), Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), Color(0.3, 0.3, 0.32))
	kit.add_box(Vector3(0.24, 0.22, 0.5), Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.15)), Color(0.85, 0.85, 0.82))
	kit.add_box(Vector3(0.14, 0.14, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.42)), Color(0.05, 0.05, 0.06))
	kit.add_box(Vector3(0.04, 0.04, 0.02), Transform3D(Basis.IDENTITY, Vector3(0.08, 0.08, -0.41)), Color(1.0, 0.1, 0.1))
	_mesh = kit.commit(MeshKit.vertex_color_material(0.5))
	return _mesh
