class_name FarDistricts
extends RefCounted
## Quartiers simplifiés vus de loin (J7, vue aérienne) : l'île est coupée en
## carrés de BLOCK_CHUNKS × BLOCK_CHUNKS morceaux. Au-delà de FAR_FROM m du
## centre d'un carré, il se dessine en deux appels : un sol à mailles de
## STRIDE cases (routes posées dessus en rubans, jupes sur les bords pour ne
## pas voir le ciel entre deux carrés) et ses immeubles (mêmes boîtes, même
## matériau et mêmes données qu'au détail, bâtiments publics en boîtes). Plus
## près, il s'efface et les morceaux détaillés de son carré (sol, routes,
## immeubles, bâtiments publics) le remplacent : `visibility_parent` de Godot
## (HLOD), donc jamais les deux à la fois ni aucun des deux.

const L := preload("res://scripts/world/island/island_layout.gd")
const BLOCK_CHUNKS := 2
const STRIDE := 2
## Distance (m) au centre du carré à partir de laquelle il est simplifié.
const FAR_FROM := 1000.0
## Distance d'affichage des morceaux détaillés qui en dépendent : au-delà de
## FAR_FROM + la demi-diagonale d'un carré, pour qu'aucun ne s'efface avant
## que son carré prenne le relais.
const DETAIL_END := 1400.0
## Les rubans des routes au-dessus du sol simplifié (m), et leur pas.
const RIBBON_LIFT := 0.5
const RIBBON_STEP := 8.0
const SKIRT_DEPTH := 6.0
const NODE_NAME := "Lointain"
## Bâtiments publics vus de loin : béton clair, petites fenêtres.
const SERVICE_COLOR := Color(0.78, 0.75, 0.68, 0.0)
## Terrains à ciel ouvert (épaves, bennes) : une boîte basse.
const OPEN_YARDS: Array[StringName] = [&"casse", &"dechetterie"]
const OPEN_YARD_HEIGHT := 2.5

var map: IslandMap
var node := Node3D.new()
## Maillage des immeubles (boîte unité et son matériau), donné par IslandBuilder.
var building_mesh: Mesh
var terrain_material: Material
## Carré → nœud du sol simplifié (le parent de visibilité de ses morceaux).
var blocks := {}
## Carré → [transformations, couleurs, données] de ses immeubles (copies de
## celles du détail : le MultiMesh ne se relit pas dans les tests).
var towers := {}
## [nœud détaillé, carré] en attente de build().
var _pending: Array = []
var _cells := Vector2i.ZERO


func _init(island_map: IslandMap) -> void:
	map = island_map
	node.name = NODE_NAME
	_cells = Vector2i(map.width - 1, map.depth - 1)


## Carré d'un point (même découpage que les morceaux d'IslandBuilder).
func block_at(p: Vector3) -> Vector2i:
	var size := L.CHUNK_CELLS * map.cell
	var chunk := Vector2i(
			clampi(int((p.x - map.origin.x) / size), 0, _cells.x / L.CHUNK_CELLS - 1),
			clampi(int((p.z - map.origin.y) / size), 0, _cells.y / L.CHUNK_CELLS - 1))
	return chunk / BLOCK_CHUNKS


func block_count() -> Vector2i:
	var chunks := _cells / L.CHUNK_CELLS
	return Vector2i(ceili(float(chunks.x) / BLOCK_CHUNKS), ceili(float(chunks.y) / BLOCK_CHUNKS))


## Un immeuble, avec les données de son MultiMesh détaillé.
func add_building(xform: Transform3D, color: Color, custom: Color) -> void:
	var block := block_at(xform.origin)
	if not towers.has(block):
		towers[block] = [[], [], []]
	var lists: Array = towers[block]
	lists[0].append(xform)
	lists[1].append(color)
	lists[2].append(custom)


## Le morceau détaillé `detail` (du morceau `chunk`) ne se dessine que tant que
## son carré n'est pas simplifié. Effectif à build().
func attach(detail: Node3D, chunk: Vector2i) -> void:
	_pending.append([detail, chunk / BLOCK_CHUNKS])


## Pareil, après build() : le carré est celui du point `at`.
func attach_at(detail: Node3D, at: Vector3) -> void:
	_link(detail, block_at(at))


## Construit les carrés simplifiés (sous `node`, à ajouter à l'île avant),
## puis relie les morceaux détaillés à leur carré.
func build() -> void:
	_add_services()
	var count := block_count()
	for bz in count.y:
		for bx in count.x:
			_build_block(Vector2i(bx, bz))
	for pair: Array in _pending:
		_link(pair[0], pair[1])
	_pending.clear()


func _link(detail: Node3D, block: Vector2i) -> void:
	var far: Node3D = blocks.get(block)
	if far == null or not is_instance_valid(detail):
		return
	detail.visibility_parent = detail.get_path_to(far)


## Bâtiments publics : une boîte du fond de la cour à l'arrière du terrain.
func _add_services() -> void:
	for svc in map.services:
		var size := ServiceModel.size_of(svc.kind)
		var front := ServiceModel.facade_z(svc.kind)
		var height := OPEN_YARD_HEIGHT if svc.kind in OPEN_YARDS else size.y
		var box := Vector3(size.x, height, size.z * 0.5 - front)
		var base := svc.transform()
		var center := base * Vector3(0.0, height * 0.5, (front + size.z * 0.5) * 0.5)
		var xf := Transform3D(base.basis.orthonormalized().scaled_local(box), center)
		add_building(xf, SERVICE_COLOR, Color(0.4, 0.5, base.origin.y, base.origin.y + height))


## Bornes du carré en cases de la grille du terrain (début inclus, fin incluse).
func _block_cells(block: Vector2i) -> Rect2i:
	var span := L.CHUNK_CELLS * BLOCK_CHUNKS
	var from := block * span
	var to := Vector2i(mini(from.x + span, _cells.x), mini(from.y + span, _cells.y))
	return Rect2i(from, to - from)


func _build_block(block: Vector2i) -> void:
	var cells := _block_cells(block)
	var nx := cells.size.x / STRIDE + 1
	var nz := cells.size.y / STRIDE + 1
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var highest := -INF
	for b in nz:
		for a in nx:
			var i := cells.position.x + a * STRIDE
			var j := cells.position.y + b * STRIDE
			var k := j * map.width + i
			var h := map.heights[k]
			highest = maxf(highest, h)
			var p := map.vertex_position(i, j)
			verts.append(Vector3(p.x, h, p.y))
			colors.append(IslandBuilder.ground_color(map, k, h))
	var lists: Array = towers.get(block, [])
	if highest < -0.8 and lists.is_empty():
		return  # rien que de la mer
	for b in nz - 1:
		for a in nx - 1:
			var k00 := b * nx + a
			var k10 := k00 + 1
			var k01 := k00 + nx
			var k11 := k01 + 1
			# Diagonale (i + 1, j) → (i, j + 1), comme le terrain détaillé.
			indices.append_array([k00, k10, k01, k10, k11, k01])
	_add_skirts(verts, colors, indices, nx, nz)
	var ribbons_from := verts.size()
	var top := highest
	for road in map.roads:
		top = maxf(top, _add_ribbon(road, block, verts, colors, indices))
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if terrain_material:
		mesh.surface_set_material(0, terrain_material)
	for xf: Transform3D in (lists[0] if not lists.is_empty() else []):
		top = maxf(top, xf.origin.y + xf.basis.y.length() * 0.5)
	# Même boîte pour le sol et les immeubles : ils changent ensemble (la distance
	# est mesurée au centre de la boîte).
	var lo := map.vertex_position(cells.position.x, cells.position.y)
	var hi := map.vertex_position(cells.end.x, cells.end.y)
	var aabb := AABB(Vector3(lo.x - 30.0, -30.0, lo.y - 30.0), Vector3(hi.x - lo.x + 60.0, top + 35.0, hi.y - lo.y + 60.0))
	var ground := MeshInstance3D.new()
	ground.name = "Loin_%d_%d" % [block.x, block.y]
	ground.mesh = mesh
	ground.custom_aabb = aabb
	ground.visibility_range_begin = FAR_FROM
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.set_meta(&"grid", Vector2i(nx, nz))
	ground.set_meta(&"ribbons_from", ribbons_from)
	node.add_child(ground)
	blocks[block] = ground
	if lists.is_empty() or building_mesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = building_mesh
	mm.instance_count = lists[0].size()
	for n in mm.instance_count:
		mm.set_instance_transform(n, lists[0][n])
		mm.set_instance_color(n, lists[1][n])
		mm.set_instance_custom_data(n, lists[2][n])
	var buildings := MultiMeshInstance3D.new()
	buildings.name = "Loin_immeubles_%d_%d" % [block.x, block.y]
	buildings.multimesh = mm
	buildings.custom_aabb = aabb
	buildings.visibility_range_begin = FAR_FROM
	buildings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(buildings)


## Jupes : chaque bord du carré descend de SKIRT_DEPTH m, dans les deux sens
## (le sol détaillé du voisin, plus fin, ne suit pas exactement le bord).
func _add_skirts(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, nx: int, nz: int) -> void:
	var edges: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for a in nx:
		edges[0].append(a)
		edges[1].append((nz - 1) * nx + a)
	for b in nz:
		edges[2].append(b * nx)
		edges[3].append(b * nx + nx - 1)
	for edge in edges:
		for n in edge.size() - 1:
			var top_a := edge[n]
			var top_b := edge[n + 1]
			var base := verts.size()
			verts.append(verts[top_a] - Vector3(0.0, SKIRT_DEPTH, 0.0))
			verts.append(verts[top_b] - Vector3(0.0, SKIRT_DEPTH, 0.0))
			colors.append(colors[top_a])
			colors.append(colors[top_b])
			indices.append_array([top_a, top_b, base, top_b, base + 1, base,
					top_a, base, top_b, top_b, base, base + 1])


## Le ruban d'une route dans ce carré (les tronçons dont le milieu y tombe),
## sur toute sa longueur (il couvre les carrefours) ; rend son point le plus haut.
func _add_ribbon(road: IslandMap.Road, block: Vector2i, verts: PackedVector3Array,
		colors: PackedColorArray, indices: PackedInt32Array) -> float:
	var length := road.length()
	if length < 1.0:
		return -INF
	var spec: Dictionary = IslandBuilder.ROAD_STYLES.get(&"rue" if road.type == &"route" else road.type, IslandBuilder.ROAD_STYLES[&"rue"])
	var color: Color = spec["surface"]
	var steps := maxi(ceili(length / RIBBON_STEP), 1)
	var top := -INF
	var prev: Array = []
	for n in steps + 1:
		var at: Array = IslandBuilder.road_point(road, length * n / steps)
		var p: Vector3 = at[0]
		var dir: Vector3 = at[1]
		var right := Vector3(-dir.z, 0.0, dir.x) * road.half_width
		var left_p := p - right
		var right_p := p + right
		var y := maxf(p.y + IslandMap.ROAD_LIFT, maxf(coarse_height(left_p.x, left_p.z), coarse_height(right_p.x, right_p.z))) + RIBBON_LIFT
		var pair := [Vector3(left_p.x, y, left_p.z), Vector3(right_p.x, y, right_p.z)]
		if n > 0 and block_at((p + (prev[0] + prev[1]) * 0.5) * 0.5) == block:
			var base := verts.size()
			verts.append_array(PackedVector3Array([prev[0], prev[1], pair[1], pair[0]]))
			colors.append_array(PackedColorArray([color, color, color, color]))
			indices.append_array([base, base + 3, base + 1, base + 1, base + 3, base + 2])
			top = maxf(top, y)
		prev = pair
	return top


## Altitude du sol simplifié (triangles à mailles de STRIDE cases).
func coarse_height(x: float, z: float) -> float:
	var step := map.cell * STRIDE
	var gx := clampf((x - map.origin.x) / step, 0.0, float(_cells.x / STRIDE) - 0.001)
	var gz := clampf((z - map.origin.y) / step, 0.0, float(_cells.y / STRIDE) - 0.001)
	var i := int(gx)
	var j := int(gz)
	var fx := gx - i
	var fz := gz - j
	var h00 := _coarse(i, j)
	var h10 := _coarse(i + 1, j)
	var h01 := _coarse(i, j + 1)
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	var h11 := _coarse(i + 1, j + 1)
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


func _coarse(i: int, j: int) -> float:
	return map.heights[(j * STRIDE) * map.width + i * STRIDE]
