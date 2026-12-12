class_name CarLights
extends MeshInstance3D
## Halos des phares et traînées rouges des feux arrière, la nuit (refonte
## « Rétro », étape 4) : un maillage par modèle de véhicule, dessiné par
## `shaders/car_lights.gdshader` (carrés tournés vers la caméra, rubans
## étirés par la vitesse). Allumé avec les feux (`lights_on`, Vehicle), la
## traînée suit la vitesse par paliers (`trail_for`). Rien à calculer quand
## c'est éteint.

const SHADER := preload("res://shaders/car_lights.gdshader")
const VISIBILITY := 220.0
## Vitesse (m/s) à laquelle la traînée est la plus longue ; paliers.
const TRAIL_FULL := 25.0
const TRAIL_STEPS := 8.0
## Largeur d'une traînée (m).
const TRAIL_WIDTH := 0.16
enum Kind { HEAD, TAIL, TRAIL }

static var _meshes := {}
static var _material: ShaderMaterial


static func build(data: VehicleData) -> CarLights:
	var fx := CarLights.new()
	fx.name = "HalosDesFeux"
	fx.mesh = mesh_for(data)
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.visibility_range_end = VISIBILITY
	# Les carrés sortent de la boîte du maillage (vers la caméra, la traînée).
	fx.extra_cull_margin = 8.0
	fx.visible = false
	return fx


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


## Longueur de la traînée (0 à 1, par paliers) pour une vitesse en marche avant.
static func trail_for(speed: float) -> float:
	return floorf(clampf((speed - 3.0) / TRAIL_FULL, 0.0, 1.0) * TRAIL_STEPS) / TRAIL_STEPS


## Où sont les lampes : [phares, feux arrière] (repère du véhicule, -Z devant).
static func lamps(data: VehicleData) -> Array:
	var s := data.body_size
	var y := data.ground_clearance + s.y * 0.55
	if data.two_wheels():
		return [[Vector3(0, y + 0.25, -s.z * 0.5)], [Vector3(0, y + 0.1, s.z * 0.5)]]
	var x := maxf(s.x * 0.5 - 0.3, 0.2)
	return [[Vector3(-x, y, -s.z * 0.5), Vector3(x, y, -s.z * 0.5)],
			[Vector3(-x, y + 0.05, s.z * 0.5), Vector3(x, y + 0.05, s.z * 0.5)]]


static func mesh_for(data: VehicleData) -> ArrayMesh:
	var key := data.resource_path if data.resource_path != "" else str(data.get_instance_id())
	if _meshes.has(key):
		return _meshes[key]
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var kinds := PackedVector2Array()
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var all: Array = lamps(data)
	for k in 2:
		for at: Vector3 in all[k]:
			for c: Vector2 in corners:
				verts.append(at)
				uvs.append(c)
				kinds.append(Vector2(float(k), 0))
	# Traînées : un ruban à plat et un debout derrière chaque feu arrière.
	for at: Vector3 in all[Kind.TAIL]:
		for flat in 2:
			var side := Vector3(TRAIL_WIDTH * 0.5, 0, 0) if flat == 0 else Vector3(0, TRAIL_WIDTH * 0.5, 0)
			var start := at + Vector3(0, 0, 0.05)
			var quad := [[start - side, Vector2(-1, 0)], [start + side, Vector2(1, 0)], [start + side, Vector2(1, 1)],
					[start - side, Vector2(-1, 0)], [start + side, Vector2(1, 1)], [start - side, Vector2(-1, 1)]]
			for q: Array in quad:
				verts.append(q[0])
				uvs.append(q[1])
				kinds.append(Vector2(float(Kind.TRAIL), 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = kinds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())
	# Boîte assez grande pour les halos et la traînée la plus longue.
	var s := data.body_size
	mesh.custom_aabb = AABB(Vector3(-s.x, 0, -s.z * 0.5 - 1.5), Vector3(s.x * 2.0, s.y + 2.5, s.z + 10.0))
	_meshes[key] = mesh
	return mesh
