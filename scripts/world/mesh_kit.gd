class_name MeshKit
extends RefCounted
## Petit constructeur de maillages low-poly à couleurs par sommet.
##
## On y empile des boîtes, cylindres et triangles (ombrage plat), puis
## `commit()` produit un seul ArrayMesh : un seul appel de dessin pour tout un
## objet au lieu d'un par morceau. C'est ce qui permet d'avoir des dizaines de
## voitures garées et des centaines de palmiers sur le téléphone.

const VERTEX_COLOR_SHADER := preload("res://shaders/vertex_color.gdshader")
const VERTEX_COLOR_DOUBLE_SHADER := preload("res://shaders/vertex_color_double.gdshader")
## Carrosseries des voitures (J9) : avec les dégâts visibles.
const VEHICLE_SHADER := preload("res://shaders/vehicle.gdshader")

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
## Si vrai, `add_*` remplit aussi `uvs` (sinon on l'ignore).
var with_uv := false


func is_empty() -> bool:
	return vertices.is_empty()


func add_triangle(a: Vector3, b: Vector3, c: Vector3, color: Color,
		uv_a := Vector2.ZERO, uv_b := Vector2.ZERO, uv_c := Vector2.ZERO) -> void:
	# Godot affiche les faces dont les sommets tournent dans le sens horaire
	# vu de devant : la normale est donc (c - a) × (b - a).
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	vertices.append_array([a, b, c])
	normals.append_array([n, n, n])
	colors.append_array([color, color, color])
	if with_uv:
		uvs.append_array([uv_a, uv_b, uv_c])


## Quadrilatère a-b-c-d (sens horaire vu de devant).
func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color,
		uv_a := Vector2.ZERO, uv_b := Vector2.ZERO, uv_c := Vector2.ZERO, uv_d := Vector2.ZERO) -> void:
	add_triangle(a, b, c, color, uv_a, uv_b, uv_c)
	add_triangle(a, c, d, color, uv_a, uv_c, uv_d)


## Boîte de taille `size` centrée sur `xform.origin`.
func add_box(size: Vector3, xform: Transform3D, color: Color) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for i in 8:
		var corner := Vector3(
				h.x if i & 1 else -h.x,
				h.y if i & 2 else -h.y,
				h.z if i & 4 else -h.z)
		p.append(xform * corner)
	add_hexahedron(p, color)


## Tronc de pyramide vertical : section `bottom` (x, z) en `y0`, `top` en `y1`,
## centré sur (`x`, `z`). Pratique pour les membres et les torses.
func add_frustum(bottom: Vector2, top: Vector2, y0: float, y1: float, color: Color,
		x := 0.0, z := 0.0, xform := Transform3D.IDENTITY) -> void:
	var p: Array[Vector3] = []
	for i in 8:
		var s := top if i & 2 else bottom
		var corner := Vector3(
				x + (s.x if i & 1 else -s.x) * 0.5,
				y1 if i & 2 else y0,
				z + (s.y if i & 4 else -s.y) * 0.5)
		p.append(xform * corner)
	add_hexahedron(p, color)


## Six faces à partir de 8 coins rangés comme ceux d'une boîte (bit 0 : +x,
## bit 1 : +y, bit 2 : +z).
func add_hexahedron(p: Array[Vector3], color: Color) -> void:
	# Faces vues de l'extérieur, sommets dans le sens horaire.
	add_quad(p[0], p[1], p[3], p[2], color)  # -Z
	add_quad(p[5], p[4], p[6], p[7], color)  # +Z
	add_quad(p[4], p[0], p[2], p[6], color)  # -X
	add_quad(p[1], p[5], p[7], p[3], color)  # +X
	add_quad(p[2], p[3], p[7], p[6], color)  # +Y
	add_quad(p[4], p[5], p[1], p[0], color)  # -Y


## Cylindre (ou cône tronqué) le long de l'axe Y local, centré sur l'origine.
func add_cylinder(radius_bottom: float, radius_top: float, height: float, segments: int,
		xform: Transform3D, color: Color, caps := true, cap_color := Color(-1, 0, 0)) -> void:
	var cap := color if cap_color.r < 0.0 else cap_color
	var half := height * 0.5
	var top_center := xform * Vector3(0, half, 0)
	var bottom_center := xform * Vector3(0, -half, 0)
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var b0 := xform * (d0 * radius_bottom + Vector3(0, -half, 0))
		var b1 := xform * (d1 * radius_bottom + Vector3(0, -half, 0))
		var t0 := xform * (d0 * radius_top + Vector3(0, half, 0))
		var t1 := xform * (d1 * radius_top + Vector3(0, half, 0))
		add_quad(b0, b1, t1, t0, color)
		if caps:
			if radius_top > 0.0:
				add_triangle(top_center, t0, t1, cap)
			if radius_bottom > 0.0:
				add_triangle(bottom_center, b1, b0, cap)


## Ajoute le contenu de `other`, déplacé par `xform`.
func append(other: MeshKit, xform := Transform3D.IDENTITY) -> void:
	var basis := xform.basis
	for i in other.vertices.size():
		vertices.append(xform * other.vertices[i])
		normals.append((basis * other.normals[i]).normalized())
	colors.append_array(other.colors)
	if with_uv:
		if other.with_uv:
			uvs.append_array(other.uvs)
		else:
			for i in other.vertices.size():
				uvs.append(Vector2.ZERO)


## Ajoute une surface au maillage `mesh` (créé s'il est nul) et le renvoie.
func commit(material: Material = null, mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if vertices.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	if with_uv and uvs.size() == vertices.size():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material:
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


## Matériau qui prend la couleur des sommets (partagé, mis en cache).
## Shader maison (voir shaders/include/lighting.gdshaderinc) : l'éclairage
## standard de Godot fait des points noirs face au soleil sur téléphone.
## `emissive` : les zones claires brillent quand l'instance a `lights_on` à 1.
static func vertex_color_material(roughness := 0.8, emissive := false, double_sided := false) -> ShaderMaterial:
	var key := "%.2f/%s/%s" % [roughness, emissive, double_sided]
	if _vc_materials.has(key):
		return _vc_materials[key]
	var m := ShaderMaterial.new()
	m.shader = VERTEX_COLOR_DOUBLE_SHADER if double_sided else VERTEX_COLOR_SHADER
	m.set_shader_parameter(&"roughness", roughness)
	if emissive:
		m.set_shader_parameter(&"emission_energy", 2.5)
	_vc_materials[key] = m
	return m


static var _vc_materials := {}


## Comme vertex_color_material, pour une carrosserie qui se cabosse (J9).
static func vehicle_material(roughness := 0.8, emissive := false) -> ShaderMaterial:
	var key := "vehicule/%.2f/%s" % [roughness, emissive]
	if _vc_materials.has(key):
		return _vc_materials[key]
	var m := ShaderMaterial.new()
	m.shader = VEHICLE_SHADER
	m.set_shader_parameter(&"roughness", roughness)
	if emissive:
		m.set_shader_parameter(&"emission_energy", 2.5)
	_vc_materials[key] = m
	return m
