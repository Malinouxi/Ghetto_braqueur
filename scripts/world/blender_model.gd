class_name BlenderModel
extends RefCounted
## Modèles faits dans Blender (`models/**/*.glb`, sources dans `models/sources/`),
## recopiés triangle par triangle dans des MeshKit : ils se fusionnent avec le reste
## du morceau d'île (un seul appel de dessin par partie) et prennent nos shaders.
##
## Chaque matériau Blender donne la couleur de ses triangles (couleur de base,
## convertie en linéaire comme les constantes Color() du code). Son nom choisit la
## partie : « lumiere* » = allumé la nuit, « vitre* » = verre, le reste = principal ;
## « peinture* » prend la couleur demandée (voitures repeintes, garées variées).
## Les triangles d'un fichier sont lus une fois puis gardés en cache.

const MAIN := &"main"
const LIGHTS := &"lights"
const GLASS := &"glass"

## Chemin → Array de surfaces {part, color, verts: PackedVector3Array (3 par triangle)}.
## Matières (alpha de la couleur des sommets).
const MATTE := 1.0
const LACQUER := 0.5
const CHROME := 0.0
## Cosinus de l'angle au-delà duquel une arête reste vive (38°).
const SMOOTH_COS := 0.79

static var _cache := {}
## Chemin → partie → Array de blocs {verts, normals, colors, paint} (ombrage plat,
## triangles dégénérés retirés, comme MeshKit.add_triangle).
static var _ready := {}


## Ajoute le modèle `path`, placé par `xform`, aux MeshKit de `kits` (clés MAIN,
## LIGHTS, GLASS ; une partie absente va dans MAIN). `paint` (si r ≥ 0) remplace la
## couleur des matériaux « peinture* ». Renvoie faux si le fichier manque.
static func add(path: String, xform: Transform3D, kits: Dictionary, paint := Color(-1, 0, 0)) -> bool:
	var surfaces := surfaces_of(path)
	if surfaces.is_empty():
		return false
	var main: MeshKit = kits[MAIN]
	if xform == Transform3D.IDENTITY:
		# Chemin rapide (véhicules : une carrosserie par couleur, construite en
		# cours de partie) : des tableaux tout prêts, recopiés d'un bloc.
		for part: StringName in _prepared(path):
			var kit: MeshKit = kits.get(part, main)
			for block: Dictionary in _prepared(path)[part]:
				var verts: PackedVector3Array = block["verts"]
				kit.vertices.append_array(verts)
				kit.normals.append_array(block["normals"])
				if block["paint"] and paint.r >= 0.0:
					var colors := PackedColorArray()
					colors.resize(verts.size())
					colors.fill(paint)
					kit.colors.append_array(colors)
				else:
					kit.colors.append_array(block["colors"])
		return true
	for s: Dictionary in surfaces:
		var kit: MeshKit = kits.get(s["part"], main)
		var verts: PackedVector3Array = s["verts"]
		var color: Color = paint if s["paint"] and paint.r >= 0.0 else s["color"]
		for i in range(0, verts.size(), 3):
			kit.add_triangle(xform * verts[i], xform * verts[i + 1], xform * verts[i + 2], color)
	return true


## Les surfaces du modèle (lues une fois). Vide si le fichier manque.
static func surfaces_of(path: String) -> Array:
	if _cache.has(path):
		return _cache[path]
	var out: Array = []
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Modèle introuvable : %s" % path)
		return out
	var root := scene.instantiate()
	_collect(root, Transform3D.IDENTITY, out)
	root.free()
	_cache[path] = out
	return out


static func _prepared(path: String) -> Dictionary:
	if _ready.has(path):
		return _ready[path]
	var parts := {}
	for s: Dictionary in surfaces_of(path):
		var src: PackedVector3Array = s["verts"]
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		for i in range(0, src.size(), 3):
			var a: Vector3 = src[i]
			var b: Vector3 = src[i + 1]
			var c: Vector3 = src[i + 2]
			var n := (c - a).cross(b - a)
			if n.length_squared() < 1e-12:
				continue
			n = n.normalized()
			verts.append_array([a, b, c])
			normals.append_array([n, n, n])
		if (s["color"] as Color).a < MATTE or s["part"] == GLASS:
			normals = smoothed(verts, normals)
		var colors := PackedColorArray()
		colors.resize(verts.size())
		colors.fill(s["color"])
		if not parts.has(s["part"]):
			parts[s["part"]] = []
		parts[s["part"]].append({"verts": verts, "normals": normals, "colors": colors, "paint": s["paint"]})
	_ready[path] = parts
	return parts


## Prépare le modèle d'avance (sous l'écran de chargement).
static func prepare(path: String) -> void:
	_prepared(path)


## Normales lissées d'une facette à l'autre tant que l'angle reste doux (moins
## de SMOOTH_COS) : les reflets glissent sur la tôle, les arêtes restent vives.
## Les grandes facettes pèsent plus : un capot plat le reste.
static func smoothed(verts: PackedVector3Array, flat: PackedVector3Array) -> PackedVector3Array:
	var around := {}
	var weights := PackedFloat32Array()
	weights.resize(verts.size())
	for i in range(0, verts.size(), 3):
		var area := (verts[i + 1] - verts[i]).cross(verts[i + 2] - verts[i]).length()
		for k in range(i, i + 3):
			weights[k] = area
			var key := Vector3i(verts[k] * 500.0)
			if around.has(key):
				(around[key] as Array).append(k)
			else:
				around[key] = [k]
	var out := flat.duplicate()
	for shared: Array in around.values():
		if shared.size() < 2:
			continue
		for i: int in shared:
			var n := flat[i]
			var sum := Vector3.ZERO
			for j: int in shared:
				if n.dot(flat[j]) > SMOOTH_COS:
					sum += flat[j] * weights[j]
			if sum.length_squared() > 1e-14:
				out[i] = sum.normalized()
	return out


static func exists(path: String) -> bool:
	return ResourceLoader.exists(path)


## Boîte englobante du modèle (repère du fichier).
static func bounds(path: String) -> AABB:
	var box := AABB()
	var first := true
	for s: Dictionary in surfaces_of(path):
		for v: Vector3 in s["verts"]:
			if first:
				box = AABB(v, Vector3.ZERO)
				first = false
			else:
				box = box.expand(v)
	return box


static func triangle_count(path: String) -> int:
	var n := 0
	for s: Dictionary in surfaces_of(path):
		n += (s["verts"] as PackedVector3Array).size() / 3
	return n


static func part_of(material_name: String) -> StringName:
	var label := material_name.to_lower()
	if label.begins_with("lumiere"):
		return LIGHTS
	if label.begins_with("vitre"):
		return GLASS
	return MAIN


## Matière d'après le nom du matériau, rangée dans l'alpha de la couleur (lue par
## shaders/vehicle.gdshader, ignorée par les autres).
static func finish_of(material_name: String) -> float:
	var label := material_name.to_lower()
	for prefix: String in ["chrome", "inox", "alu", "jante"]:
		if label.begins_with(prefix):
			return CHROME
	for prefix: String in ["peinture", "bleu_police", "blanc", "bande", "marine", "creme"]:
		if label.begins_with(prefix):
			return LACQUER
	return MATTE


static func _collect(node: Node, xform: Transform3D, out: Array) -> void:
	var here := xform
	if node is Node3D:
		here = xform * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var mesh := (node as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var mat := mesh.surface_get_material(si)
			var color := Color.WHITE
			if mat is BaseMaterial3D:
				# Les couleurs des sommets sont prises telles quelles par nos shaders.
				color = (mat as BaseMaterial3D).albedo_color.srgb_to_linear()
			var arrays := mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if indices.is_empty():
				for i in verts.size():
					indices.append(i)
			var tris := PackedVector3Array()
			tris.resize(indices.size() - indices.size() % 3)
			for i in tris.size():
				tris[i] = here * verts[indices[i]]
			var label := mat.resource_name if mat else ""
			color.a = finish_of(label)
			out.append({"part": part_of(label), "color": color, "verts": tris,
					"paint": label.to_lower().begins_with("peinture")})
	for child in node.get_children():
		_collect(child, here, out)
