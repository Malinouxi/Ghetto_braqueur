class_name BlobShadow
extends MeshInstance3D
## Ombre en disque (refonte « Rétro », étape 4) : un carré posé à plat sous
## un personnage ou un véhicule (`shaders/blob_shadow.gdshader`). En rendu
## rétro, elle remplace son ombre portée (`caster` ne projette plus d'ombre :
## des images/s de gagnées sur le téléphone) ; sans rétro, elle se cache et
## l'ombre portée revient. Maillage et matériau partagés.

const SHADER := preload("res://shaders/blob_shadow.gdshader")
const GROUP := &"ombres_disques"
## Au-dessus du sol (pas de scintillement avec la route).
const LIFT := 0.05
const VISIBILITY := 70.0

## Ombres en disques (rendu rétro) ou ombres portées.
static var enabled := false
static var _mesh: PlaneMesh
static var _material: ShaderMaterial

## Ce qui projetait une ombre, et son réglage d'origine.
var caster: GeometryInstance3D
var _cast_setting := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
## Masquée par son porteur (assise dans une voiture, à la nage).
var suppressed := false


## Pose une ombre de `size` (m, dans le repère de `parent`) sous `parent`.
static func attach(parent: Node3D, size: Vector2, new_caster: GeometryInstance3D = null) -> BlobShadow:
	var blob := BlobShadow.new()
	blob.name = "OmbreDisque"
	blob.mesh = shared_mesh()
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.visibility_range_end = VISIBILITY
	blob.position.y = LIFT
	blob.resize(size)
	blob.caster = new_caster
	if new_caster:
		blob._cast_setting = new_caster.cast_shadow
	blob.add_to_group(GROUP)
	parent.add_child(blob)
	blob.refresh()
	return blob


static func shared_mesh() -> PlaneMesh:
	if _mesh == null:
		_mesh = PlaneMesh.new()
		_mesh.size = Vector2.ONE
		_mesh.material = material()
	return _mesh


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


func resize(size: Vector2) -> void:
	scale = Vector3(size.x, 1.0, size.y)


## Affichée ou non, et l'ombre portée de son porteur.
func refresh() -> void:
	visible = enabled and not suppressed
	if caster and is_instance_valid(caster):
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if enabled else _cast_setting


func set_suppressed(on: bool) -> void:
	if on != suppressed:
		suppressed = on
		visible = enabled and not suppressed


## Passe toutes les ombres en disques (ou les retire) : rendu rétro changé.
static func set_enabled(tree: SceneTree, on: bool) -> void:
	enabled = on
	if tree == null:
		return
	for node in tree.get_nodes_in_group(GROUP):
		(node as BlobShadow).refresh()
