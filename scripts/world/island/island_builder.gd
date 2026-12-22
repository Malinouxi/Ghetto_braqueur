class_name IslandBuilder
extends RefCounted
## Construit les nœuds de l'île (affichage et collisions) à partir d'IslandMap.
##
## Tout est découpé en morceaux de 256 m (CHUNK_CELLS mailles) pour que le
## moteur ne dessine que ce qui est proche :
## - terrain : un maillage par morceau, collision en carte de hauteurs ;
## - routes : un maillage par morceau (une surface par style de marquage),
##   collision en triangles avec la surface (asphalte, terre, béton) ;
## - bâtiments et palmiers : un MultiMesh par morceau (un seul appel de dessin
##   pour des dizaines d'objets), collisions ajoutées directement au serveur
##   physique (pas de nœud par objet).

const L := preload("res://scripts/world/island/island_layout.gd")
const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
const ROAD_SHADER := preload("res://shaders/road.gdshader")
const BUILDING_SHADER := preload("res://shaders/building.gdshader")
## Crépi taché (Poly Haven « Concrete Wall 003 », CC0), réduit à 128 px en gris.
## Chargé à la construction : un preload empêche l'import à froid (CI), les
## scripts étant compilés avant l'import des images.
const WALL_GRIME_PATH := "res://textures/wall_grime.png"

const TERRAIN_VISIBILITY := 1700.0
const ROAD_VISIBILITY := 900.0
## Immeubles détaillés : plus loin que la bascule de leur carré simplifié (FarDistricts).
const BUILDING_VISIBILITY := FarDistricts.DETAIL_END
## Côté des cases de collision des bâtiments (m).
const COLLISION_CELL := 64.0
## Détails des bâtiments : rebords, toits en pente et réservoirs de loin, le reste de près.
const DETAIL_FAR_VISIBILITY := 450.0
const DETAIL_NEAR_VISIBILITY := 280.0
## Relief des fenêtres (appuis, encadrements) : invisible au-delà.
const DETAIL_RELIEF_VISIBILITY := 110.0
const ROOF_VISIBILITY := 700.0
## Rayon du bassin de la fontaine des ronds-points (m).
const FOUNTAIN_RADIUS := 2.4
const PALM_VISIBILITY := 420.0
## Palmiers détaillés en deçà, simplifiés au-delà.
const PALM_DETAIL := 150.0
## Côté des morceaux du petit mobilier et des palmiers (m) : la distance
## d'affichage se mesure au centre du morceau, donc jamais plus courte que sa
## demi-diagonale (sinon un objet disparaît sous son nez).
const SMALL_CHUNK := 128.0
const SMALL_VISIBILITY := 130.0
const TINY_VISIBILITY := 100.0
## Tout petits objets, au ras du sol.
const PROP_TINY: Array[StringName] = [&"herbes", &"cartons", &"sacs", &"glaciere", &"boombox", &"cactus", &"borne", &"parcmetre", &"journaux", &"caddie",
		&"poubelle_renversee", &"palettes"]
## Au-delà de cette distance d'affichage, un objet va dans les grands morceaux.
const BIG_FROM := 200.0
const PROP_VISIBILITY := {&"lampadaire": 420.0, &"arret_bus": 260.0, &"cabine": 220.0, &"serviette": 220.0, &"parasol": 300.0,
		&"sacs": 120.0, &"pneus": 120.0, &"carcasse": 260.0, &"feu": 320.0, &"poteau": 380.0,
		&"etal": 140.0, &"kiosque": 200.0, &"terrasse": 180.0, &"bistrot": 120.0, &"cartons": 100.0, &"linge": 160.0,
		&"herbes": 60.0, &"cales": 220.0, &"caisses_poisson": 110.0, &"filets": 110.0,
		&"dominos": 120.0, &"perron": 140.0, &"boombox": 100.0, &"benne": 120.0, &"palettes": 100.0, &"rampe": 160.0,
		&"cone": 140.0, &"barriere": 200.0, &"panneau_travaux": 200.0,
		&"arbre": 260.0, &"horloge": 260.0, &"cabine_bain": 260.0}
## Petits objets sans ombre portée.
const PROP_NO_SHADOW: Array[StringName] = [&"serviette", &"bouche_incendie", &"sacs", &"pneus", &"cartons",
		&"herbes", &"linge", &"caisses_poisson", &"filets", &"bistrot",
		&"dominos", &"boombox", &"palettes", &"cone",
		&"poubelle", &"parcmetre", &"journaux", &"borne", &"panneau_rue", &"glaciere", &"transat", &"longue_vue", &"poubelle_renversee",
		&"caddie", &"velos", &"cactus", &"bac_fleurs", &"fut", &"haie", &"bobine", &"boite_lettres", &"douche"]
## Allumés la nuit : lampadaires, cabines, abribus, distributeurs, braseros...
const PROP_LIT: Array[StringName] = [&"lampadaire", &"cabine", &"arret_bus", &"barriere", &"distributeur", &"horloge", &"brasero"]
## Groupe des objets éclairés la nuit (lampadaires, cabines, abribus).
const STREET_LIGHTS := &"street_lights"
const LIGHT_POOL_SHADER := preload("res://shaders/light_pool.gdshader")
## Taille des spots des palmiers par rapport à la flaque d'un lampadaire.
const PALM_SPOT_SCALE := 0.55
## Rayon de la flaque de lumière sous un lampadaire (m).
const LIGHT_POOL_RADIUS := 5.0
## Bas-côté de part et d'autre de la chaussée (m).
const SHOULDER := IslandMap.SHOULDER
## La chaussée est posée un peu au-dessus de son profil.
const ROAD_LIFT := IslandMap.ROAD_LIFT

const SAND_COLOR := Color(0.93, 0.84, 0.62)
const DIRT_COLOR := Color(0.55, 0.42, 0.28)
const MUD_COLOR := Color(0.3, 0.22, 0.15)
const CLIFF_COLOR := Color(0.3, 0.23, 0.19)
const CLIFF_LIGHT_COLOR := Color(0.5, 0.4, 0.31)
const ROCK_COLOR := Color(0.38, 0.35, 0.34)
## Volcan (J6) : jungle au pied, broussailles plus haut, roche noire au sommet,
## cendre dans le cratère. Brousse : plaques d'herbe sèche (IslandMap.tint).
const JUNGLE_COLOR := Color(0.08, 0.21, 0.06)
const SCRUB_COLOR := Color(0.3, 0.32, 0.14)
const LAVA_ROCK_COLOR := Color(0.08, 0.07, 0.07)
const ASH_COLOR := Color(0.18, 0.17, 0.16)
const DRY_GRASS_COLOR := Color(0.6, 0.54, 0.28)
const VOLCANIC_DIRT_COLOR := Color(0.27, 0.19, 0.13)
## Béton du port et de l'aérodrome (J6).
const CONCRETE_COLOR := Color(0.4, 0.39, 0.36)
## Fairways du golf (J6), plus clairs que le rough (la couleur du quartier).
const FAIRWAY_COLOR := Color(0.24, 0.56, 0.14)

## Styles de chaussée : marquage du shader et couleurs.
const ROAD_STYLES := {
	&"avenue": {"lines": 2, "surface": Color(0.2, 0.2, 0.22), "shoulder": Color(0.62, 0.6, 0.56)},
	&"rue": {"lines": 1, "surface": Color(0.22, 0.22, 0.24), "shoulder": Color(0.62, 0.6, 0.56)},
	&"piste": {"lines": 0, "surface": Color(0.58, 0.44, 0.3), "shoulder": Color(0.5, 0.48, 0.3)},
	&"piste_avion": {"lines": 1, "surface": Color(0.36, 0.36, 0.38), "shoulder": Color(0.5, 0.55, 0.38)},
}

var map: IslandMap
## Racine de tous les nœuds construits.
var root := Node3D.new()
var height_texture: ImageTexture

## Objets cassables (Breakables.breaks) : où ils sont dessinés et leur collision.
## Prop -> [MultiMesh, n° d'instance, RID du corps (ou vide), n° de la forme (ou -1), modèle].
var prop_slots := {}
## Lampadaire -> [MultiMesh, n° d'instance, Transform3D] de sa flaque de lumière.
var pool_slots := {}
## Palmiers : voir Breakables.palm_slots.
var palm_slots: Array = []

var _road_materials := {}
## Quartiers simplifiés vus de loin (J7).
var far: FarDistricts
var _chunk_count := Vector2i.ZERO


func _init(island_map: IslandMap) -> void:
	map = island_map
	root.name = "Ile"
	_chunk_count = Vector2i((map.width - 1) / L.CHUNK_CELLS, (map.depth - 1) / L.CHUNK_CELLS)
	far = FarDistricts.new(map)
	far.terrain_material = _terrain_material()
	root.add_child(far.node)


## Construit tout. Coroutine : rend la main régulièrement (écran de chargement)
## et appelle `progress(fraction)`.
func build(tree: SceneTree, progress := Callable()) -> void:
	_build_height_texture()
	_build_water()
	var terrain := _new_body("Terrain", TerrainBody.new())
	(terrain as TerrainBody).map = map
	var steps := _chunk_count.x * _chunk_count.y
	var done := 0
	for cz in _chunk_count.y:
		for cx in _chunk_count.x:
			_build_terrain_chunk(terrain, cx, cz)
			done += 1
			if done % 12 == 0:
				_report(progress, 0.6 * done / steps)
				await tree.process_frame
	_build_roads()
	_build_roundabouts()
	ViaductBuilder.build(self)
	_report(progress, 0.75)
	await tree.process_frame
	_build_buildings()
	_build_facades()
	_report(progress, 0.85)
	await tree.process_frame
	_build_building_details()
	_report(progress, 0.92)
	await tree.process_frame
	_build_palms()
	_build_props()
	StreetInfraBuilder.build(self)
	NeonSigns.build(self)
	WildsBuilder.build(self)
	WildCoastBuilder.build(self)
	DocksBuilder.build(self)
	SeasideBuilder.build(self)
	GolfBuilder.build(self)
	VillasBuilder.build(self)
	IsletBuilder.build(self)
	HelipadsBuilder.build(self)
	far.build()
	_report(progress, 1.0)


func _report(progress: Callable, value: float) -> void:
	if progress.is_valid():
		progress.call(value)


func _new_body(body_name: String, body: StaticBody3D = null, surface := -1) -> StaticBody3D:
	if body == null:
		body = StaticBody3D.new()
	body.name = body_name
	body.collision_layer = 1
	body.collision_mask = 0
	if surface >= 0:
		body.set_meta(Surfaces.META_KEY, surface)
	root.add_child(body)
	return body


## Corps statique d'un morceau de carte, créé à la demande. Jolt reconstruit la
## forme composée d'un corps à chaque forme ajoutée : un seul corps pour toute
## l'île coûterait des secondes au chargement.
func chunk_body(bodies: Dictionary, prefix: String, chunk: Vector2i, surface: int) -> StaticBody3D:
	if not bodies.has(chunk):
		bodies[chunk] = _new_body("%s_%d_%d" % [prefix, chunk.x, chunk.y], null, surface)
	return bodies[chunk]


func _chunk_of(p: Vector3) -> Vector2i:
	var size := L.CHUNK_CELLS * map.cell
	return Vector2i(
			clampi(int((p.x - map.origin.x) / size), 0, _chunk_count.x - 1),
			clampi(int((p.z - map.origin.y) / size), 0, _chunk_count.y - 1))


# --- Eau -------------------------------------------------------------------------

func _build_height_texture() -> void:
	var image := Image.create_from_data(map.width, map.depth, false, Image.FORMAT_RF, map.heights.to_byte_array())
	image.convert(Image.FORMAT_RH)
	height_texture = ImageTexture.create_from_image(image)


## La mer (J7) : houle, maillage qui suit la caméra (voir Sea).
func _build_water() -> void:
	root.add_child(Sea.create(map, height_texture))


# --- Terrain ---------------------------------------------------------------------

static var _chunk_indices := PackedInt32Array()


static func chunk_indices(n: int) -> PackedInt32Array:
	if _chunk_indices.size() == (n - 1) * (n - 1) * 6:
		return _chunk_indices
	_chunk_indices = PackedInt32Array()
	for b in n - 1:
		for a in n - 1:
			var k00 := b * n + a
			var k10 := k00 + 1
			var k01 := k00 + n
			var k11 := k01 + 1
			# Diagonale (i + 1, j) → (i, j + 1), comme IslandMap.height_at
			# et comme le HeightMapShape3D de Jolt.
			_chunk_indices.append_array([k00, k10, k01, k10, k11, k01])
	return _chunk_indices


func _build_terrain_chunk(body: StaticBody3D, cx: int, cz: int) -> void:
	var c := L.CHUNK_CELLS
	var n := c + 1
	var i0 := cx * c
	var j0 := cz * c
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var collision := PackedFloat32Array()
	verts.resize(n * n)
	normals.resize(n * n)
	colors.resize(n * n)
	collision.resize(n * n)
	var highest := -INF
	var w := map.width
	for b in n:
		for a in n:
			var i := i0 + a
			var j := j0 + b
			var k := j * w + i
			var h := map.heights[k]
			highest = maxf(highest, h)
			var p := map.vertex_position(i, j)
			var idx := b * n + a
			verts[idx] = Vector3(p.x, h, p.y)
			collision[idx] = h / map.cell
			var hl := map.heights[k - 1] if i > 0 else h
			var hr := map.heights[k + 1] if i < w - 1 else h
			var hu := map.heights[k - w] if j > 0 else h
			var hd := map.heights[k + w] if j < map.depth - 1 else h
			normals[idx] = Vector3(hl - hr, 2.0 * map.cell, hu - hd).normalized()
			colors[idx] = ground_color(map, k, h)
	# Collision : carte de hauteurs de 33 × 33, mise à l'échelle d'une maille.
	var shape := HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	shape.map_data = collision
	var holder := CollisionShape3D.new()
	holder.shape = shape
	var center := map.vertex_position(i0, j0) + Vector2(c, c) * map.cell * 0.5
	holder.position = Vector3(center.x, 0.0, center.y)
	holder.scale = Vector3.ONE * map.cell
	body.add_child(holder)
	if highest < -0.8:
		return  # entièrement sous l'eau (opaque) : rien à dessiner
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = chunk_indices(n)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _terrain_material())
	var instance := MeshInstance3D.new()
	instance.name = "Sol_%d_%d" % [cx, cz]
	instance.mesh = mesh
	instance.visibility_range_end = TERRAIN_VISIBILITY
	body.add_child(instance)
	far.attach(instance, Vector2i(cx, cz))


static var _terrain_mat: ShaderMaterial


static func _terrain_material() -> ShaderMaterial:
	if _terrain_mat == null:
		_terrain_mat = ShaderMaterial.new()
		_terrain_mat.shader = TERRAIN_SHADER
	return _terrain_mat


## Couleur du sol au sommet `k` de la grille (aussi pour le sol simplifié).
static func ground_color(map: IslandMap, k: int, h: float) -> Color:
	var zid := map.zone_ids[k]
	# Petite variation par sommet, pour éviter les aplats trop lisses.
	var jitter := 0.94 + 0.12 * float((k * 2654435761) % 1000) / 1000.0
	if zid == IslandMap.SEA:
		return SAND_COLOR.darkened(clampf(-h / 25.0, 0.0, 0.6))
	var zone := map.zones[zid - 1]
	var color := zone.ground_color
	var tint := float(map.tint[k]) / 255.0 if map.tint.size() > k else 0.5
	if zone.id == &"volcan":
		color = _volcano_color(map, k, h, tint)
	elif zone.id == &"campagne":
		color = color.lerp(DRY_GRASS_COLOR, smoothstep(0.55, 0.8, tint) * 0.6)
	elif zone.id == &"golf" and not map.golf.is_empty():
		var p := map.vertex_position(k % map.width, k / map.width)
		color = color.lerp(FAIRWAY_COLOR, GolfCourse.fairway_weight(map.golf, p))
	match map.surfaces[k] as Surfaces.Type:
		Surfaces.Type.SAND:
			color = SAND_COLOR
		Surfaces.Type.DIRT:
			color = VOLCANIC_DIRT_COLOR if zone.id == &"volcan" else DIRT_COLOR
		Surfaces.Type.MUD:
			color = MUD_COLOR
		Surfaces.Type.GRAVEL:
			if zone.id != &"volcan":
				color = ROCK_COLOR
			if map.coast[k] < 60.0:
				# Falaises de la côte sauvage : basalte brun, plus clair par bandes.
				color = CLIFF_COLOR.lerp(CLIFF_LIGHT_COLOR, tint)
		Surfaces.Type.CONCRETE:
			color = CONCRETE_COLOR
	return Color(color.r * jitter, color.g * jitter, color.b * jitter)


## Herbe du volcan selon l'altitude (bandes fondues l'une dans l'autre) ;
## gravier = roche noire, ou cendre dans le cratère.
static func _volcano_color(map: IslandMap, k: int, h: float, tint: float) -> Color:
	if map.surfaces[k] == Surfaces.Type.GRAVEL:
		var p := Vector2(float(k % map.width) * map.cell + map.origin.x, float(k / map.width) * map.cell + map.origin.y)
		var inside := p.distance_to(L.VOLCANO_CENTER) < L.CRATER_RADIUS * 1.08
		return ASH_COLOR if inside else LAVA_ROCK_COLOR.lerp(ROCK_COLOR, tint * 0.6)
	var jungle := JUNGLE_COLOR.lerp(JUNGLE_COLOR.lightened(0.15), tint)
	var color := jungle.lerp(SCRUB_COLOR, smoothstep(IslandGenerator.JUNGLE_UP_TO - 8.0, IslandGenerator.JUNGLE_UP_TO + 8.0, h))
	return color.lerp(LAVA_ROCK_COLOR, smoothstep(IslandGenerator.VOLCANIC_ROCK_FROM - 10.0, IslandGenerator.VOLCANIC_ROCK_FROM + 6.0, h))


# --- Routes ----------------------------------------------------------------------

func _road_style(type: StringName) -> StringName:
	if type == &"route":
		return &"rue"
	if type == &"voie_rapide":
		return &"avenue"
	return type


func _road_material(style: StringName) -> ShaderMaterial:
	if not _road_materials.has(style):
		var spec: Dictionary = ROAD_STYLES[style]
		var m := ShaderMaterial.new()
		m.shader = ROAD_SHADER
		m.set_shader_parameter(&"lines", spec["lines"])
		m.set_shader_parameter(&"surface_color", spec["surface"])
		m.set_shader_parameter(&"shoulder_color", spec["shoulder"])
		_road_materials[style] = m
	return _road_materials[style]


## Point et direction d'une route à la distance `s` de son début.
static func road_point(road: IslandMap.Road, s: float) -> Array:
	var d := road.distances
	var n := d.size()
	s = clampf(s, 0.0, d[n - 1])
	var i := d.bsearch(s)
	i = clampi(i, 1, n - 1)
	var t := (s - d[i - 1]) / maxf(d[i] - d[i - 1], 0.0001)
	var p := road.points[i - 1].lerp(road.points[i], t)
	var dir := road.points[i] - road.points[i - 1]
	return [p, Vector3(dir.x, 0, dir.z).normalized()]


func _build_roads() -> void:
	# Par morceau : un MeshKit par style, et les triangles de collision par surface.
	var meshes := {}
	var faces := {}
	for road in map.roads:
		var style := _road_style(road.type)
		var hw := road.half_width
		var s0 := road.trim_start
		var s1 := road.length() - road.trim_end
		if s1 - s0 < 0.5:
			continue
		# Points de la chaussée : début et fin exacts, échantillons entre les deux.
		var stations := PackedFloat32Array([s0])
		for d in road.distances:
			if d > s0 + 0.5 and d < s1 - 0.5:
				stations.append(d)
		stations.append(s1)
		var prev_cross: Array = []
		for idx in stations.size():
			var at: Array = road_point(road, stations[idx])
			var p: Vector3 = at[0]
			var dir: Vector3 = at[1]
			var right := Vector3(-dir.z, 0, dir.x)
			var y := p.y + ROAD_LIFT
			var base := Vector3(p.x, y, p.z)
			var shoulder_y := Vector3(0, -(ROAD_LIFT + IslandGenerator.ROAD_SINK - IslandMap.SHOULDER_EDGE), 0)
			# Sur le viaduc, les bas-côtés restent à plat jusqu'au parapet.
			if ViaductBuilder.lift_at(road, stations[idx]) > IslandMap.Road.RAISED_FROM:
				shoulder_y = Vector3.ZERO
			var cross := [
				base - right * (hw + SHOULDER) + shoulder_y,
				base - right * hw,
				base + right * hw,
				base + right * (hw + SHOULDER) + shoulder_y,
			]
			if idx > 0:
				var mid: Vector3 = (base + prev_cross[1]) * 0.5
				var chunk := _chunk_of(mid)
				var kit := _kit_for(meshes, chunk, style)
				var face_list := _faces_for(faces, chunk, road.surface)
				var v0 := stations[idx - 1]
				var v1 := stations[idx]
				var us := [-1.0 - SHOULDER / hw, -1.0, 1.0, 1.0 + SHOULDER / hw]
				for col in 3:
					var a: Vector3 = prev_cross[col]
					var b: Vector3 = cross[col]
					var c: Vector3 = cross[col + 1]
					var d: Vector3 = prev_cross[col + 1]
					kit.add_quad(a, b, c, d, Color.WHITE,
							Vector2(us[col], v0), Vector2(us[col], v1), Vector2(us[col + 1], v1), Vector2(us[col + 1], v0))
					face_list.append_array([a, b, c, a, c, d])
			prev_cross = cross
	for j in map.junctions:
		_add_junction(meshes, faces, j)
	# Nœuds : un maillage par morceau, un corps physique par surface.
	var roads_node := Node3D.new()
	roads_node.name = "Routes"
	root.add_child(roads_node)
	for chunk: Vector2i in meshes:
		var mesh: ArrayMesh = null
		for style: StringName in meshes[chunk]:
			mesh = (meshes[chunk][style] as MeshKit).commit(_road_material(style), mesh)
		var instance := MeshInstance3D.new()
		instance.name = "Route_%d_%d" % [chunk.x, chunk.y]
		instance.mesh = mesh
		instance.visibility_range_end = ROAD_VISIBILITY
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roads_node.add_child(instance)
		far.attach(instance, chunk)
	var bodies := {}
	for key: String in faces:
		var surface := int(key.get_slice(":", 0))
		if not bodies.has(surface):
			bodies[surface] = _new_body("Routes_%s" % Surfaces.NAMES[surface], null, surface)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces[key])
		var holder := CollisionShape3D.new()
		holder.shape = shape
		(bodies[surface] as Node).add_child(holder)


func _kit_for(meshes: Dictionary, chunk: Vector2i, style: StringName) -> MeshKit:
	if not meshes.has(chunk):
		meshes[chunk] = {}
	if not meshes[chunk].has(style):
		var kit := MeshKit.new()
		kit.with_uv = true
		meshes[chunk][style] = kit
	return meshes[chunk][style]


func _faces_for(faces: Dictionary, chunk: Vector2i, surface: int) -> PackedVector3Array:
	var key := "%d:%d:%d" % [surface, chunk.x, chunk.y]
	if not faces.has(key):
		faces[key] = PackedVector3Array()
	return faces[key]


## Carrefour : disque de chaussée sans marquage, entouré d'un bas-côté.
func _add_junction(meshes: Dictionary, faces: Dictionary, j: IslandMap.Junction) -> void:
	var chunk := _chunk_of(j.position)
	# Style et surface de la route la plus large qui arrive ici.
	var style := &"rue"
	var surface := Surfaces.Type.ASPHALT
	var widest := 0.0
	for road in map.roads:
		if (road.from_node == j.node or road.to_node == j.node) and road.half_width > widest:
			widest = road.half_width
			style = _road_style(road.type)
			surface = road.surface
	var kit := _kit_for(meshes, chunk, style)
	var face_list := _faces_for(faces, chunk, surface)
	# Un peu plus haut que les chaussées qui arrivent : pas de scintillement.
	var center := j.position + Vector3(0, ROAD_LIFT + 0.015, 0)
	var drop := Vector3(0, -(ROAD_LIFT + 0.015 + IslandGenerator.ROAD_SINK - 0.03), 0)
	var segments := 20
	for k in segments:
		var a0 := TAU * k / segments
		var a1 := TAU * (k + 1) / segments
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var p0 := center + d0 * j.radius
		var p1 := center + d1 * j.radius
		var q0 := center + d0 * (j.radius + SHOULDER) + drop
		var q1 := center + d1 * (j.radius + SHOULDER) + drop
		kit.add_triangle(center, p0, p1, Color.WHITE, Vector2(0, -1), Vector2(0, -1), Vector2(0, -1))
		kit.add_quad(p0, q0, q1, p1, Color.WHITE, Vector2(0, -1), Vector2(1.5, -1), Vector2(1.5, -1), Vector2(0, -1))
		face_list.append_array([center, p0, p1, p0, q0, q1, p0, q1, p1])


# --- Bâtiments ---------------------------------------------------------------------

func _build_buildings() -> void:
	var by_chunk := {}
	for b in map.buildings:
		var chunk := _chunk_of(b.position)
		if not by_chunk.has(chunk):
			by_chunk[chunk] = []
		by_chunk[chunk].append(b)
	var material := ShaderMaterial.new()
	material.shader = BUILDING_SHADER
	material.set_shader_parameter(&"wall_grime", load(WALL_GRIME_PATH) as Texture2D)
	var box := BoxMesh.new()
	box.material = material
	far.building_mesh = box
	var node := Node3D.new()
	node.name = "Batiments"
	root.add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED
	# Immeubles à boutiques : rez-de-chaussée sans fenêtres (bande sombre des
	# vitrines). Les autres ont des fenêtres dès le rez-de-chaussée.
	var shops := {}
	for sf in map.storefronts:
		if sf.building >= 0:
			shops[map.buildings[sf.building]] = true
	# Collisions : un corps par case de COLLISION_CELL m, pour que la physique ne
	# teste que les boîtes proches (un seul corps pour toute l'île coûtait cher).
	var bodies := {}
	for chunk: Vector2i in by_chunk:
		var list: Array = by_chunk[chunk]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = box
		mm.instance_count = list.size()
		for i in list.size():
			var b: IslandMap.Building = list[i]
			var xform := b.transform()
			mm.set_instance_transform(i, xform)
			# Alpha = saleté du quartier : dose de la texture de crépi taché.
			var color := b.color
			color.a = map.zones[b.zone_index - 1].grime if b.zone_index > 0 else 0.0
			mm.set_instance_color(i, color)
			var windows := b.window_size
			if b.base < 0 and not shops.has(b):
				windows += 2.0
			var custom := Color(windows, rng.randf(), b.window_floor(), b.position.y + b.size.y)
			mm.set_instance_custom_data(i, custom)
			far.add_building(xform, color, custom)
			var cell := Vector2i(floori(b.position.x / COLLISION_CELL), floori(b.position.z / COLLISION_CELL))
			if not bodies.has(cell):
				var created := _new_body("Batiments_collisions_%d_%d" % [cell.x, cell.y], null, Surfaces.Type.CONCRETE)
				created.set_meta(&"shapes", [] as Array[Shape3D])
				bodies[cell] = created
			var body: StaticBody3D = bodies[cell]
			var shape := BoxShape3D.new()
			shape.size = b.size
			(body.get_meta(&"shapes") as Array[Shape3D]).append(shape)
			PhysicsServer3D.body_add_shape(body.get_rid(), shape.get_rid(),
					Transform3D(Basis(Vector3.UP, b.yaw), xform.origin))
			for extra: Array in solid_parts(b):
				var part: Shape3D = extra[0]
				(body.get_meta(&"shapes") as Array[Shape3D]).append(part)
				PhysicsServer3D.body_add_shape(body.get_rid(), part.get_rid(), extra[1])
		var instance := MultiMeshInstance3D.new()
		instance.name = "Batiments_%d_%d" % [chunk.x, chunk.y]
		instance.multimesh = mm
		instance.visibility_range_end = BUILDING_VISIBILITY
		node.add_child(instance)
		far.attach(instance, chunk)


## Ce qui dépasse de la boîte d'un bâtiment et arrête les véhicules (jalon
## « Monde ») : cheminée, silos, quai de chargement. [forme, transformation du
## monde].
static func solid_parts(b: IslandMap.Building) -> Array:
	var out := []
	if not (b.details & (IslandMap.DETAIL_CHIMNEY | IslandMap.DETAIL_SILOS | IslandMap.DETAIL_DOCK)):
		return out
	var xf := Transform3D(Basis(Vector3.UP, b.yaw), b.position - Vector3.UP * b.lift())
	var cylinders := []
	if b.details & IslandMap.DETAIL_CHIMNEY:
		cylinders.append(BuildingDetails.chimney_parts(b)[0])
	if b.details & IslandMap.DETAIL_SILOS:
		cylinders.append_array(BuildingDetails.silo_parts(b))
	for part: Array in cylinders:
		var c := CylinderShape3D.new()
		c.radius = part[1]
		c.height = part[2]
		var base: Vector3 = part[0]
		out.append([c, xf * Transform3D(Basis.IDENTITY, base + Vector3(0, b.lift() + c.height * 0.5, 0))])
	if b.details & IslandMap.DETAIL_DOCK:
		var dock := BuildingDetails.dock_box(b)
		var box := BoxShape3D.new()
		box.size = dock.size
		out.append([box, xf * Transform3D(Basis.IDENTITY, dock.position + dock.size * 0.5 + Vector3.UP * b.lift())])
	return out


# --- Détails des bâtiments ----------------------------------------------------------

## Toits, balcons, escaliers de secours, climatiseurs... (BuildingDetails) : par
## morceau, deux MultiMesh de cubes (de loin, de près), un de cylindres et un
## maillage de toits en pente. Pas d'ombres : les bâtiments en font déjà.
func _build_building_details() -> void:
	var batches := {}
	# Vitrines de chaque bâtiment (début, fin le long de la façade) : pas de porte devant.
	var shopfronts := {}
	for sf in map.storefronts:
		if sf.building < 0:
			continue
		var owner := map.buildings[sf.building]
		var u := (sf.position - owner.position).dot(Basis(Vector3.UP, owner.yaw).x)
		var spans: PackedVector2Array = shopfronts.get(sf.building, PackedVector2Array())
		spans.append(Vector2(u - sf.width * 0.5, u + sf.width * 0.5))
		shopfronts[sf.building] = spans
	for bi in map.buildings.size():
		var b := map.buildings[bi]
		var chunk := _chunk_of(b.position)
		if not batches.has(chunk):
			batches[chunk] = BuildingDetails.Batch.new()
		var basis := Basis(Vector3.UP, b.yaw)
		var face := b.position + basis.z * (b.front if b.front != 0.0 else 1.0) * (b.size.z * 0.5 + 1.0)
		var zone := map.zones[b.zone_index - 1]
		BuildingDetails.add(batches[chunk], b, map.height_at(face.x, face.z), zone.wealth,
				shopfronts.get(bi, PackedVector2Array()))
	var node := Node3D.new()
	node.name = "Details_batiments"
	root.add_child(node)
	var box := BuildingDetails.unit_box()
	var cylinder := BuildingDetails.unit_cylinder()
	var roof_material := MeshKit.vertex_color_material(0.75)
	for chunk: Vector2i in batches:
		var batch: BuildingDetails.Batch = batches[chunk]
		var suffix := "%d_%d" % [chunk.x, chunk.y]
		_add_detail_instances(node, "Details_loin_" + suffix, box, batch.far, batch.far_colors, DETAIL_FAR_VISIBILITY)
		_add_detail_instances(node, "Details_pres_" + suffix, box, batch.near, batch.near_colors, DETAIL_NEAR_VISIBILITY)
		_add_detail_instances(node, "Details_fenetres_" + suffix, box, batch.relief, batch.relief_colors, DETAIL_RELIEF_VISIBILITY)
		_add_detail_instances(node, "Cylindres_" + suffix, cylinder, batch.cylinders, batch.cylinder_colors,
				DETAIL_FAR_VISIBILITY * 0.7)
		if not batch.roofs.is_empty():
			var roofs := MeshInstance3D.new()
			roofs.name = "Toits_" + suffix
			roofs.mesh = batch.roofs.commit(roof_material)
			roofs.visibility_range_end = ROOF_VISIBILITY
			roofs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(roofs)


func _add_detail_instances(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array[Transform3D],
		colors: PackedColorArray, visibility: float) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	var buffer := PackedFloat32Array()
	buffer.resize(xforms.size() * 16)
	for i in xforms.size():
		var t := xforms[i]
		var c := colors[i]
		var o := i * 16
		buffer[o] = t.basis.x.x
		buffer[o + 1] = t.basis.y.x
		buffer[o + 2] = t.basis.z.x
		buffer[o + 3] = t.origin.x
		buffer[o + 4] = t.basis.x.y
		buffer[o + 5] = t.basis.y.y
		buffer[o + 6] = t.basis.z.y
		buffer[o + 7] = t.origin.y
		buffer[o + 8] = t.basis.x.z
		buffer[o + 9] = t.basis.y.z
		buffer[o + 10] = t.basis.z.z
		buffer[o + 11] = t.origin.z
		buffer[o + 12] = c.r
		buffer[o + 13] = c.g
		buffer[o + 14] = c.b
		buffer[o + 15] = c.a
	mm.buffer = buffer
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = mm
	instance.visibility_range_end = visibility
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


# --- Vitrines et tags ------------------------------------------------------------

## Vitrines des rez-de-chaussée (allumées la nuit), auvents rayés, enseignes en
## néon (Label3D), et tags sur les murs des quartiers sales.
func _build_facades() -> void:
	var node := Node3D.new()
	node.name = "Facades"
	root.add_child(node)
	var kits := {}
	var lit := {}
	for sf in map.storefronts:
		var chunk := _chunk_of(sf.position)
		if not kits.has(chunk):
			kits[chunk] = MeshKit.new()
			lit[chunk] = MeshKit.new()
		var xf := Transform3D(Basis(Vector3.UP, sf.yaw), sf.position)
		_add_storefront(kits[chunk], lit[chunk], sf, xf)
		var label := Label3D.new()
		label.text = sf.name
		label.font_size = 64
		label.shaded = false
		label.outline_size = 10
		label.modulate = sf.neon
		label.outline_modulate = sf.neon.darkened(0.7)
		var board := minf(sf.width - 0.6, 5.5)
		label.pixel_size = SignFit.pixel_size(sf.name, 64, 10, board - 0.3, 0.0065)
		label.visibility_range_end = 110.0
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Un Label3D se lit depuis +Z : on le tourne vers la rue (-Z de la vitrine).
		label.transform = xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 3.35, -0.12))
		node.add_child(label)
	_add_graffiti(kits)
	var material := MeshKit.vertex_color_material(0.8, false, true)
	for chunk: Vector2i in kits:
		var kit: MeshKit = kits[chunk]
		var mesh := kit.commit(material)
		var glow: MeshKit = lit.get(chunk)
		if glow and not glow.is_empty():
			glow.commit(MeshKit.vertex_color_material(0.4, true), mesh)
		var instance := MeshInstance3D.new()
		instance.name = "Facades_%d_%d" % [chunk.x, chunk.y]
		instance.mesh = mesh
		instance.visibility_range_end = 260.0
		instance.add_to_group(STREET_LIGHTS)
		node.add_child(instance)


## Une vitrine : porte, vitrine (qui s'allume la nuit), cadre, auvent rayé, panneau.
func _add_storefront(kit: MeshKit, lit: MeshKit, sf: IslandMap.Storefront, xf: Transform3D) -> void:
	var w := sf.width
	var frame := sf.awning.darkened(0.45)
	var door_x := -w * 0.5 + 0.75
	kit.add_box(Vector3(1.05, 2.25, 0.08), xf * Transform3D(Basis.IDENTITY, Vector3(door_x, 1.12, -0.04)), Color(0.16, 0.12, 0.1))
	var x0 := -w * 0.5 + 1.45
	var x1 := w * 0.5 - 0.2
	lit.add_box(Vector3(x1 - x0, 1.85, 0.05), xf * Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, 1.45, -0.03)), Color(0.42, 0.31, 0.17))
	for y: float in [0.47, 2.43]:
		kit.add_box(Vector3(x1 - x0 + 0.2, 0.12, 0.1), xf * Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, y, -0.06)), frame)
	for x: float in [x0, x1, (x0 + x1) * 0.5]:
		kit.add_box(Vector3(0.1, 2.0, 0.1), xf * Transform3D(Basis.IDENTITY, Vector3(x, 1.45, -0.06)), frame)
	# Auvent rayé en pente, et son lambrequin.
	var stripes := maxi(int(w / 0.6), 4)
	for i in stripes:
		var a := -w * 0.5 + w * i / stripes
		var b := -w * 0.5 + w * (i + 1) / stripes
		var c := sf.awning if i % 2 == 0 else Color(0.93, 0.92, 0.88)
		var p: Array[Vector3] = []
		for k in 8:
			var x := b if k & 1 else a
			var y := (0.05 if k & 2 else 0.0) + (2.45 if k & 4 else 2.9)
			var z := -1.3 if k & 4 else 0.0
			p.append(xf * Vector3(x, y, z))
		kit.add_hexahedron(p, c)
		kit.add_box(Vector3(b - a, 0.25, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3((a + b) * 0.5, 2.36, -1.31)), c)
	var board := minf(w - 0.6, 5.5)
	kit.add_box(Vector3(board, 0.75, 0.1), xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.35, -0.06)), Color(0.07, 0.05, 0.09))
	_add_storefront_details(kit, lit, sf, xf, door_x, x0, x1, board, frame)


## Détails d'une vitrine (Modèles 5/6) : porte vitrée à poignée et marche,
## allège carrelée sous la vitrine, marchandises sur deux étagères (devant le
## fond allumé), coffre du rideau de fer, bras et joues de l'auvent, cadre et
## spots de l'enseigne. Tirage propre à la vitrine (sa position).
func _add_storefront_details(kit: MeshKit, lit: MeshKit, sf: IslandMap.Storefront, xf: Transform3D,
		door_x: float, x0: float, x1: float, board: float, frame: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = IslandGenerator.spot_seed(139, sf.position)
	var at := func(x: float, y: float, z: float) -> Transform3D:
		return xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	var iron := Color(0.14, 0.14, 0.16)
	# Porte : chambranle, vitre haute, poignée, marche.
	kit.add_box(Vector3(1.25, 0.1, 0.12), at.call(door_x, 2.3, -0.06), frame)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.1, 2.3, 0.12), at.call(door_x + side * 0.57, 1.15, -0.06), frame)
	kit.add_box(Vector3(0.75, 1.0, 0.02), at.call(door_x, 1.55, -0.09), Color(0.2, 0.26, 0.32))
	kit.add_box(Vector3(0.04, 0.3, 0.05), at.call(door_x + 0.36, 1.05, -0.12), Color(0.8, 0.78, 0.7))
	kit.add_box(Vector3(1.4, 0.12, 0.45), at.call(door_x, 0.06, -0.22), Color(0.55, 0.54, 0.52))
	# Allège carrelée sous la vitrine.
	var tile := frame.lerp(Color(0.85, 0.82, 0.75), 0.55)
	kit.add_box(Vector3(x1 - x0, 0.42, 0.06), at.call((x0 + x1) * 0.5, 0.21, -0.04), tile)
	var tiles := int((x1 - x0) / 0.3)
	for i in range(1, tiles):
		kit.add_box(Vector3(0.015, 0.42, 0.065), at.call(x0 + i * (x1 - x0) / tiles, 0.21, -0.04), frame)
	# Marchandises sur deux étagères, en silhouettes colorées devant le fond.
	for shelf: float in [0.78, 1.42]:
		kit.add_box(Vector3(x1 - x0 - 0.1, 0.03, 0.12), at.call((x0 + x1) * 0.5, shelf, -0.1), frame)
		var x := x0 + 0.15
		while x < x1 - 0.25:
			var wd := rng.randf_range(0.12, 0.3)
			var ht := rng.randf_range(0.12, 0.42)
			var c := Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.8), rng.randf_range(0.4, 0.9))
			kit.add_box(Vector3(wd, ht, 0.08), at.call(x + wd * 0.5, shelf + 0.015 + ht * 0.5, -0.11), c)
			x += wd + rng.randf_range(0.04, 0.18)
	# Coffre du rideau de fer au-dessus de la vitrine.
	kit.add_box(Vector3(x1 - x0 + 0.2, 0.22, 0.2), at.call((x0 + x1) * 0.5, 2.6, -0.1), Color(0.5, 0.5, 0.52))
	# Auvent : joues triangulaires et bras en fer.
	var w := sf.width
	for side: float in [-1.0, 1.0]:
		var x := side * w * 0.5
		kit.add_hexahedron([xf * Vector3(x - 0.02, 2.9, 0.0), xf * Vector3(x + 0.02, 2.9, 0.0),
				xf * Vector3(x - 0.02, 2.95, 0.0), xf * Vector3(x + 0.02, 2.95, 0.0),
				xf * Vector3(x - 0.02, 2.45, -1.3), xf * Vector3(x + 0.02, 2.45, -1.3),
				xf * Vector3(x - 0.02, 2.5, -1.3), xf * Vector3(x + 0.02, 2.5, -1.3)] as Array[Vector3], sf.awning)
		kit.add_box(Vector3(0.04, 0.04, 1.35), xf * Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(side * (w * 0.5 - 0.15), 2.3, -0.55)), iron)
	# Enseigne : cadre clair et deux spots sur potences.
	var trim := sf.neon.lerp(Color.WHITE, 0.5)
	for y: float in [2.96, 3.74]:
		kit.add_box(Vector3(board + 0.1, 0.05, 0.12), at.call(0.0, y, -0.07), trim)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.05, 0.83, 0.12), at.call(side * (board * 0.5 + 0.03), 3.35, -0.07), trim)
		var spot := Vector3(side * board * 0.3, 3.95, -0.45)
		kit.add_box(Vector3(0.03, 0.03, 0.42), at.call(spot.x, 3.95, -0.24), iron)
		kit.add_box(Vector3(0.14, 0.1, 0.14), at.call(spot.x, spot.y, spot.z), iron)
		lit.add_box(Vector3(0.1, 0.02, 0.1), at.call(spot.x, spot.y - 0.055, spot.z), Color(1.0, 0.92, 0.7))


## Tags à la bombe sur les façades des quartiers sales : une tache de couleur
## cernée de noir, et quelques traits de « lettres » par-dessus.
func _add_graffiti(kits: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + 59
	const SPRAY: Array[Color] = [Color(1.0, 0.25, 0.55), Color(0.2, 0.85, 1.0), Color(1.0, 0.85, 0.15),
			Color(0.35, 0.95, 0.35), Color(1.0, 0.5, 0.1), Color(0.65, 0.4, 1.0), Color(0.95, 0.95, 0.95)]
	for b in map.buildings:
		if b.front == 0.0:
			continue
		var grime := map.zones[b.zone_index - 1].grime
		if grime <= 0.0:
			continue
		rng.seed = IslandGenerator.spot_seed(59, b.position)
		var count := int(rng.randf() * 3.5 * grime)
		var basis := Basis(Vector3.UP, b.yaw)
		var out := basis.z * b.front
		var along := (-out).cross(Vector3.UP)
		for n in count:
			var tag_w := rng.randf_range(1.2, 2.8)
			var tag_h := rng.randf_range(0.5, 1.1)
			var slide := rng.randf_range(-b.size.x * 0.5 + tag_w * 0.6, b.size.x * 0.5 - tag_w * 0.6)
			var base := b.position + out * (b.size.z * 0.5) + basis.x * slide
			base.y = map.height_at(base.x, base.z) + rng.randf_range(0.9, 1.7)
			var chunk := _chunk_of(base)
			if not kits.has(chunk):
				kits[chunk] = MeshKit.new()
			var kit: MeshKit = kits[chunk]
			var fill := SPRAY[rng.randi() % SPRAY.size()]
			var ink := SPRAY[rng.randi() % SPRAY.size()]
			var blob := PackedVector2Array()
			var sides := 10
			for i in sides:
				var a := TAU * i / sides
				var r := rng.randf_range(0.8, 1.05)
				blob.append(Vector2(cos(a) * tag_w * 0.5 * r, sin(a) * tag_h * 0.5 * r))
			_fan(kit, base, along, out, blob, 1.12, 0.03, Color(0.05, 0.04, 0.06))
			_fan(kit, base, along, out, blob, 1.0, 0.04, fill)
			# Lettres : des traits penchés en zigzag.
			var letters := rng.randi_range(3, 5)
			for i in letters:
				var x := lerpf(-tag_w * 0.35, tag_w * 0.35, (i + 0.5) / letters)
				var lean := rng.randf_range(-0.15, 0.15)
				var h := tag_h * rng.randf_range(0.45, 0.7)
				var q := PackedVector2Array([Vector2(x - 0.06 + lean, h * 0.5), Vector2(x + 0.06 + lean, h * 0.5),
						Vector2(x + 0.06 - lean, -h * 0.5), Vector2(x - 0.06 - lean, -h * 0.5)])
				_fan(kit, base, along, out, q, 1.0, 0.05, ink if ink != fill else Color(0.05, 0.04, 0.06))


## Éventail de triangles d'un polygone (repère du mur : `along` vers la droite,
## haut vers le haut), décollé du mur de `lift` vers `out`.
func _fan(kit: MeshKit, base: Vector3, along: Vector3, out: Vector3, pts: PackedVector2Array,
		scale_factor: float, lift: float, color: Color) -> void:
	var center := Vector2.ZERO
	for p in pts:
		center += p
	center /= pts.size()
	var c3 := base + along * center.x + Vector3.UP * center.y + out * lift
	for i in pts.size():
		var a := pts[i] * scale_factor
		var b := pts[(i + 1) % pts.size()] * scale_factor
		kit.add_triangle(c3, base + along * b.x + Vector3.UP * b.y + out * lift,
				base + along * a.x + Vector3.UP * a.y + out * lift, color)


# --- Ronds-points -------------------------------------------------------------------

## L'îlot central des ronds-points (jalon « Monde ») : bordure blanche et
## rouge, pelouse, massif de fleurs, fontaine (bassin, colonne, vasque, eau).
## Bordure basse (on peut monter dessus), fontaine solide. Les palmiers sont
## dans `map.palms`.
func _build_roundabouts() -> void:
	var kits := {}
	var water := {}
	for j in map.junctions:
		if not j.is_roundabout():
			continue
		var chunk := _chunk_of(j.position)
		if not kits.has(chunk):
			kits[chunk] = MeshKit.new()
			water[chunk] = MeshKit.new()
		var kit: MeshKit = kits[chunk]
		var c := j.position + Vector3.UP * ROAD_LIFT
		var h := IslandGenerator.ROUNDABOUT_CURB
		var r := j.island
		var segs := 24
		kit.add_cylinder(r, r, h, segs, Transform3D(Basis.IDENTITY, c + Vector3.UP * (h * 0.5 - 0.1)), Color(0.9, 0.9, 0.86))
		for k in segs:
			if k % 2 == 0:
				var a := TAU * (k + 0.5) / segs
				kit.add_box(Vector3(0.12, 0.05, TAU * r / segs * 0.95), Transform3D(Basis(Vector3.UP, -a),
						c + Vector3(cos(a), 0.0, sin(a)) * (r + 0.01) + Vector3.UP * (h - 0.15)), Color(0.8, 0.15, 0.12))
		kit.add_cylinder(r - 0.3, r - 0.3, 0.06, segs, Transform3D(Basis.IDENTITY, c + Vector3.UP * (h - 0.06)), Color(0.32, 0.55, 0.22))
		var flowers: Array[Color] = [Color(1.0, 0.3, 0.55), Color(1.0, 0.85, 0.2), Color(0.95, 0.95, 0.9)]
		for k in 16:
			var a := TAU * k / 16.0
			kit.add_box(Vector3(0.7, 0.25, 0.7), Transform3D(Basis(Vector3.UP, a), c + Vector3(cos(a), 0, sin(a)) * (r * 0.38)
					+ Vector3.UP * (h + 0.05)), flowers[k % flowers.size()])
		var stone := Color(0.86, 0.82, 0.72)
		kit.add_cylinder(FOUNTAIN_RADIUS, FOUNTAIN_RADIUS, 0.65, 12, Transform3D(Basis.IDENTITY, c + Vector3.UP * (h + 0.3)), stone)
		kit.add_cylinder(0.35, 0.3, 2.3, 8, Transform3D(Basis.IDENTITY, c + Vector3.UP * (h + 1.6)), stone)
		kit.add_cylinder(0.3, 1.0, 0.3, 10, Transform3D(Basis.IDENTITY, c + Vector3.UP * (h + 2.8)), stone)
		(water[chunk] as MeshKit).add_cylinder(FOUNTAIN_RADIUS - 0.2, FOUNTAIN_RADIUS - 0.2, 0.05, 12,
				Transform3D(Basis.IDENTITY, c + Vector3.UP * (h + 0.58)), Color(0.25, 0.6, 0.75))
		(water[chunk] as MeshKit).add_cylinder(0.85, 0.85, 0.05, 10, Transform3D(Basis.IDENTITY, c + Vector3.UP * (h + 2.92)),
				Color(0.25, 0.6, 0.75))
		# Collisions : bordure basse et fontaine.
		var body := _new_body("RondPoint_%s" % j.node, null, Surfaces.Type.CONCRETE)
		var curb := CylinderShape3D.new()
		curb.radius = r
		curb.height = h + 0.1
		var basin := CylinderShape3D.new()
		basin.radius = FOUNTAIN_RADIUS
		basin.height = 3.2
		var shapes: Array[Shape3D] = [curb, basin]
		body.set_meta(&"shapes", shapes)
		PhysicsServer3D.body_add_shape(body.get_rid(), curb.get_rid(), Transform3D(Basis.IDENTITY, c + Vector3.UP * ((h + 0.1) * 0.5 - 0.1)))
		PhysicsServer3D.body_add_shape(body.get_rid(), basin.get_rid(), Transform3D(Basis.IDENTITY, c + Vector3.UP * (h + 1.6)))
	var node := Node3D.new()
	node.name = "RondsPoints"
	root.add_child(node)
	for chunk: Vector2i in kits:
		var instance := MeshInstance3D.new()
		instance.name = "RondPoint_%d_%d" % [chunk.x, chunk.y]
		instance.mesh = (kits[chunk] as MeshKit).commit(MeshKit.vertex_color_material(0.8))
		(water[chunk] as MeshKit).commit(MeshKit.vertex_color_material(0.2), instance.mesh)
		instance.visibility_range_end = 420.0
		node.add_child(instance)
		far.attach(instance, chunk)


# --- Palmiers ----------------------------------------------------------------------

## Un maillage détaillé de près, un simplifié au-delà (Palms), par espèce et par
## bout d'île de `SMALL_CHUNK` m.
func _build_palms() -> void:
	var groups := {}
	for xform in map.palms:
		var species := Palms.species_at(map, xform)
		var key := [species, _small_chunk_of(xform.origin)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(xform)
	var node := Node3D.new()
	node.name = "Palmiers"
	root.add_child(node)
	var bodies := {}
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.3
	trunk.height = 5.0
	var shapes: Array[Shape3D] = [trunk]
	for key: Array in groups:
		var list: Array = groups[key]
		var chunk: Vector2i = key[1]
		var meshes: Array[MultiMesh] = []
		for far_away: bool in [false, true]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Palms.mesh(key[0], far_away)
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			meshes.append(mm)
			var instance := MultiMeshInstance3D.new()
			instance.name = "Palmiers%s_%d_%d_%d" % ["Loin" if far_away else "", key[0], chunk.x, chunk.y]
			instance.multimesh = mm
			# Même centre pour les deux : jamais les deux à la fois, ni aucun.
			instance.visibility_range_begin = PALM_DETAIL if far_away else 0.0
			instance.visibility_range_end = PALM_VISIBILITY if far_away else PALM_DETAIL
			instance.custom_aabb = _palms_box(list)
			if far_away:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(instance)
		for i in list.size():
			var xform: Transform3D = list[i]
			var body := chunk_body(bodies, "Palmiers_collisions", _chunk_of(xform.origin), Surfaces.Type.WOOD)
			PhysicsServer3D.body_add_shape(body.get_rid(), trunk.get_rid(),
					Transform3D(Basis.IDENTITY, xform.origin + Vector3(0, 2.5, 0)))
			palm_slots.append([xform, key[0], meshes[0], meshes[1], i, body.get_rid(), PhysicsServer3D.body_get_shape_count(body.get_rid()) - 1])
	for chunk: Vector2i in bodies:
		(bodies[chunk] as StaticBody3D).set_meta(&"shapes", shapes)


static func _palms_box(list: Array) -> AABB:
	var box := AABB((list[0] as Transform3D).origin, Vector3.ZERO)
	for xform: Transform3D in list:
		box = box.expand(xform.origin).expand(xform.origin + Vector3.UP * 10.0)
	return box.grow(4.0)


func _small_chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - map.origin.x) / SMALL_CHUNK), floori((p.z - map.origin.y) / SMALL_CHUNK))


## Mobilier urbain et plage : un MultiMesh par type (et coloris) et par
## morceau d'île, et les collisions des objets solides dans un seul corps.
func _build_props() -> void:
	var groups := {}
	for i in map.props.size():
		var prop := map.props[i]
		var zone := map.zones[prop.zone_index - 1] if prop.zone_index > 0 else null
		var variant := PropMeshes.variant_for(prop, i, zone)
		var small := float(PROP_VISIBILITY.get(prop.kind, 160.0)) < BIG_FROM
		var chunk := _small_chunk_of(prop.position) if small else _chunk_of(prop.position)
		if small and not PropMeshes.by_district(prop.kind):
			# Un seul coloris par morceau : autant d'appels de dessin en moins.
			variant = posmod(hash(chunk) + String(prop.kind).length(), PropMeshes.variants(prop.kind))
		var key := [prop.kind, variant, chunk]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(prop)
	var node := Node3D.new()
	node.name = "Mobilier"
	root.add_child(node)
	var bodies := {}
	var shapes: Array[Shape3D] = []
	var shape_of := {}
	for key: Array in groups:
		var kind: StringName = key[0]
		var list: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = PropMeshes.mesh(kind, key[1])
		# Feux tricolores : décalage du cycle et groupe, lus par le shader des lampes.
		mm.use_custom_data = kind == &"feu"
		mm.instance_count = list.size()
		if not shape_of.has(kind):
			shape_of[kind] = PropMeshes.collision(kind)
			if not (shape_of[kind] as Array).is_empty():
				shapes.append(shape_of[kind][0])
		var collision: Array = shape_of[kind]
		for i in list.size():
			var prop: IslandMap.Prop = list[i]
			var xform := Transform3D(Basis(Vector3.UP, prop.yaw), prop.position)
			mm.set_instance_transform(i, xform)
			if mm.use_custom_data:
				mm.set_instance_custom_data(i, Color(prop.traffic_signal.x, prop.traffic_signal.y, 0, 0))
			var rid := RID()
			var shape := -1
			if not collision.is_empty():
				var body := chunk_body(bodies, "Mobilier_collisions", _chunk_of(prop.position), Surfaces.Type.CONCRETE)
				rid = body.get_rid()
				PhysicsServer3D.body_add_shape(rid, (collision[0] as Shape3D).get_rid(),
						xform * Transform3D(Basis.IDENTITY, collision[1]))
				shape = PhysicsServer3D.body_get_shape_count(rid) - 1
			if Breakables.breaks(kind):
				prop_slots[prop] = [mm, i, rid, shape, key[1]]
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%d_%d" % [kind, key[2].x, key[2].y]
		instance.multimesh = mm
		var reach := float(PROP_VISIBILITY.get(kind, 160.0))
		instance.visibility_range_end = reach if reach >= BIG_FROM else (TINY_VISIBILITY if kind in PROP_TINY else SMALL_VISIBILITY)
		if kind in PROP_NO_SHADOW:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind in PROP_LIT:
			instance.add_to_group(STREET_LIGHTS)
		node.add_child(instance)
	for chunk: Vector2i in bodies:
		(bodies[chunk] as StaticBody3D).set_meta(&"shapes", shapes)
	_build_light_pools(node)


## Une flaque de lumière au sol sous chaque lampadaire (visible la nuit),
## teintée selon le quartier (sodium orange au ghetto et au port : refonte
## « Rétro »), et des spots colorés au pied des palmiers de la plage, de la
## marina et des Hauts (`ZoneData.palm_spots`, couleurs des néons).
func _build_light_pools(parent: Node3D) -> void:
	var by_chunk := {}
	for prop in map.props:
		if prop.kind != &"lampadaire":
			continue
		var zone := map.zone_at(prop.position.x, prop.position.z)
		_add_pool(by_chunk, prop, prop.position + Basis(Vector3.UP, prop.yaw) * Vector3(0, 0, -1.75),
				zone.lamp_tint if zone else Color(1.0, 0.72, 0.4), 1.0)
	for spot: Array in palm_spots(map):
		_add_pool(by_chunk, null, spot[0], spot[1], PALM_SPOT_SCALE)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * LIGHT_POOL_RADIUS * 2.0
	var material := ShaderMaterial.new()
	material.shader = LIGHT_POOL_SHADER
	quad.material = material
	for chunk: Vector2i in by_chunk:
		var list: Array = by_chunk[chunk]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = quad
		mm.instance_count = list.size()
		for i in list.size():
			var entry: Array = list[i]
			var c: Vector3 = entry[1]
			# Incliné comme le sol, posé juste au-dessus.
			var dx := map.height_at(c.x + 2.0, c.z) - map.height_at(c.x - 2.0, c.z)
			var dz := map.height_at(c.x, c.z + 2.0) - map.height_at(c.x, c.z - 2.0)
			var up := Vector3(-dx / 4.0, 1.0, -dz / 4.0).normalized()
			var right := up.cross(Vector3.FORWARD).normalized()
			var basis := Basis(right, up, right.cross(up)).orthonormalized().scaled(Vector3.ONE * float(entry[3]))
			# Sur la chaussée (un peu plus haute que le terrain dessous).
			var xform := Transform3D(basis, Vector3(c.x, map.ground_at(c.x, c.z) + 0.05, c.z))
			mm.set_instance_transform(i, xform)
			mm.set_instance_color(i, entry[2])
			if entry[0] != null:
				pool_slots[entry[0]] = [mm, i, xform]
		var instance := MultiMeshInstance3D.new()
		instance.name = "Halo_%d_%d" % [chunk.x, chunk.y]
		instance.multimesh = mm
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = 180.0
		instance.add_to_group(STREET_LIGHTS)
		parent.add_child(instance)


func _add_pool(by_chunk: Dictionary, prop: Variant, at: Vector3, tint: Color, scale: float) -> void:
	var chunk := _chunk_of(at)
	if not by_chunk.has(chunk):
		by_chunk[chunk] = []
	by_chunk[chunk].append([prop, at, tint, scale])


## Spots colorés au pied des palmiers : [position, couleur] (graine propre à
## chaque palmier).
static func palm_spots(island: IslandMap) -> Array:
	var spots := []
	for xform: Transform3D in island.palms:
		var p := xform.origin
		var zone := island.zone_at(p.x, p.z)
		if zone == null or zone.palm_spots <= 0.0 or zone.neon_colors.is_empty():
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(NeonSigns.SALT, p, 1)
		if rng.randf() < zone.palm_spots:
			spots.append([p, zone.neon_colors[rng.randi() % zone.neon_colors.size()]])
	return spots


## Corps du terrain : répond à la question « quel sol à cet endroit ? ».
class TerrainBody:
	extends StaticBody3D
	var map: IslandMap

	func surface_at(p: Vector3) -> Surfaces.Type:
		return map.surface_at(p.x, p.z)
