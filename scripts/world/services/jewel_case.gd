class_name JewelCase
extends Node3D
## Une vitrine de la bijouterie Oro Puro (J8) : couvercle de verre et bijoux,
## posés sur le meuble du bâtiment (LandmarkModel.jewel_cases). Pendant un
## braquage (`armed`), c'est une cible du combat : un coup de poing, de batte
## ou une balle la casse, les bijoux vont dans le sac (`smashed`). Réparée au
## début du braquage suivant.

signal smashed(case: JewelCase)

## Bijoux d'une vitrine, au prix du receleur avant sa commission ($).
const VALUE := 1000
const SIZE := Vector3(1.6, 0.4, 0.8)
## Hauteur du dessus du meuble.
const TOP := 0.92

static var _glass_mesh: ArrayMesh
static var _gems_mesh: ArrayMesh

var armed := false
var broken := false
var _glass: MeshInstance3D
var _gems: MeshInstance3D
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group(Combat.TARGET_GROUP)
	_glass = MeshInstance3D.new()
	_glass.mesh = glass_mesh()
	_glass.visibility_range_end = 60.0
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glass)
	_gems = MeshInstance3D.new()
	_gems.mesh = gems_mesh()
	_gems.visibility_range_end = 40.0
	_gems.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gems)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = CombatSounds.get_sound(&"verre")
	_sound.unit_size = 6.0
	add_child(_sound)


# --- Cible (Combat.TARGET_GROUP) ----------------------------------------------------

func is_target_valid() -> bool:
	return armed and not broken and is_visible_in_tree()


func can_take_hit() -> bool:
	return is_target_valid()


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (TOP + 0.15)


func hit_capsule() -> Array:
	var y := Vector3.UP * (TOP + 0.15)
	var half := global_basis.x * (SIZE.x * 0.5 - 0.3)
	return [global_position + y - half, global_position + y + half, 0.45]


func is_threat() -> bool:
	return false


## Un coup suffit : le verre de la Joyería, c'est surtout de la confiance.
func take_hit(_amount: float, _from: Vector3, _direction: Vector3, _weapon: WeaponData) -> bool:
	smash()
	return false


func smash() -> void:
	if broken:
		return
	broken = true
	_glass.visible = false
	_gems.visible = false
	if _sound.is_inside_tree():
		_sound.play()
	EventBus.stimulus_emitted.emit(&"agression", global_position, 18.0, self)
	smashed.emit(self)


func repair() -> void:
	broken = false
	_glass.visible = true
	_gems.visible = true


## Couvercle de verre (matériau des vitres des voitures, déjà prêt).
static func glass_mesh() -> ArrayMesh:
	if _glass_mesh:
		return _glass_mesh
	var kit := MeshKit.new()
	kit.add_box(SIZE, Transform3D(Basis.IDENTITY, Vector3(0, TOP + SIZE.y * 0.5, 0)), LandmarkModel.GLASS)
	_glass_mesh = kit.commit(VehicleModel.glass_material())
	return _glass_mesh


## Colliers, bagues et montres sur le velours.
static func gems_mesh() -> ArrayMesh:
	if _gems_mesh:
		return _gems_mesh
	var kit := MeshKit.new()
	var colors := [LandmarkModel.GOLD, Color(0.7, 0.9, 1.0), Color(0.9, 0.2, 0.3), LandmarkModel.GOLD]
	for k in 4:
		var at := Vector3(-0.5 + k * 0.33, TOP + 0.04, 0.05 * (k % 2))
		kit.add_box(Vector3(0.14, 0.05, 0.14), Transform3D(Basis.IDENTITY, at), colors[k])
	kit.add_box(Vector3(0.5, 0.02, 0.04), Transform3D(Basis.IDENTITY, Vector3(0, TOP + 0.02, -0.22)), LandmarkModel.GOLD)
	_gems_mesh = kit.commit(MeshKit.vertex_color_material(0.25))
	return _gems_mesh
