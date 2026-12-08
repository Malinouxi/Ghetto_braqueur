class_name WildsBuilder
extends RefCounted
## Maillages et collisions du tout-terrain (voir Wilds) :
## - plantes et rochers : un MultiMesh par type et par morceau de carte ; troncs
##   (cylindres) et rochers (formes convexes) dans un corps par morceau ;
## - cratère : panache de fumée (particules préparées au chargement) et lave
##   qui rougeoie la nuit (groupe STREET_LIGHTS) ;
## - carrière (engins, tas de gravier, baraque), cascade (falaise, rideau d'eau,
##   bassin), cabane de l'ermite, tremplins des sauts uniques, portes du rallye :
##   fusionnés par morceau (MeshKit), comme StreetInfraBuilder.

const L := preload("res://scripts/world/island/island_layout.gd")
const WATERFALL_SHADER := preload("res://shaders/waterfall.gdshader")
const SMOKE_SHADER := preload("res://shaders/smoke.gdshader")

const VIS_TREE := 450.0
const VIS_BUSH := 220.0
const VIS_SMALL := 130.0
const VIS_ROCK := 380.0
const VIS_SITE := 500.0

const BARK := Color(0.36, 0.27, 0.19)
const WOOD := Color(0.34, 0.23, 0.14)
const PLANK := Color(0.5, 0.36, 0.21)
const RUST := Color(0.55, 0.3, 0.17)
const TIN := Color(0.58, 0.6, 0.6)
const ROCK_DARK := Color(0.27, 0.24, 0.23)
const ROCK_LIGHT := Color(0.56, 0.5, 0.42)
const MACHINE := Color(0.93, 0.68, 0.1)
const TIRE := Color(0.08, 0.08, 0.09)
const DARK := Color(0.1, 0.1, 0.12)
const WHITE := Color(0.95, 0.95, 0.92)

var b: IslandBuilder
var map: IslandMap
var node := Node3D.new()
## Morceau → partie → MeshKit.
var _kits := {}
## Corps des collisions : préfixe → {morceau → corps}.
var _bodies := {}
var _shapes: Array[Shape3D] = []
var _rng := RandomNumberGenerator.new()

static var _meshes := {}


static func build(builder: IslandBuilder) -> void:
	var w := WildsBuilder.new()
	w._run(builder)


func _run(builder: IslandBuilder) -> void:
	b = builder
	map = builder.map
	_rng.seed = L.SEED + 97
	node.name = "ToutTerrain"
	b.root.add_child(node)
	_build_plants()
	_build_rocks()
	_build_crater()
	_build_quarry()
	_build_waterfall()
	_build_cabin()
	for jump in map.jumps:
		_add_jump(jump)
	_build_rally()
	for prefix: String in _bodies:
		for chunk: Vector2i in _bodies[prefix]:
			(_bodies[prefix][chunk] as StaticBody3D).set_meta(&"shapes", _shapes)
	_commit()


func _kit(at: Vector3, part := "solid") -> MeshKit:
	var chunk := b._chunk_of(at)
	if not _kits.has(chunk):
		_kits[chunk] = {}
	if not _kits[chunk].has(part):
		_kits[chunk][part] = MeshKit.new()
	return _kits[chunk][part]


func _commit() -> void:
	for chunk: Vector2i in _kits:
		for part: String in _kits[chunk]:
			var instance := MeshInstance3D.new()
			instance.name = "%s_%d_%d" % ["Sites" if part == "solid" else "Lueurs", chunk.x, chunk.y]
			instance.mesh = (_kits[chunk][part] as MeshKit).commit(
					MeshKit.vertex_color_material(0.85) if part == "solid" else MeshKit.vertex_color_material(0.4, true))
			instance.visibility_range_end = VIS_SITE
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part == "glow":
				instance.add_to_group(IslandBuilder.STREET_LIGHTS)
			node.add_child(instance)


func _body(prefix: String, at: Vector3, surface: int) -> StaticBody3D:
	if not _bodies.has(prefix):
		_bodies[prefix] = {}
	return b.chunk_body(_bodies[prefix], prefix, b._chunk_of(at), surface)


func _collide_box(size: Vector3, xform: Transform3D, surface := Surfaces.Type.CONCRETE, prefix := "Sites_collisions") -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(_body(prefix, xform.origin, surface).get_rid(), shape.get_rid(), xform)


func _collide_convex(points: PackedVector3Array, at: Vector3, surface := Surfaces.Type.CONCRETE, prefix := "Sites_collisions") -> void:
	var local := PackedVector3Array()
	for p in points:
		local.append(p - at)
	var shape := ConvexPolygonShape3D.new()
	shape.points = local
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(_body(prefix, at, surface).get_rid(), shape.get_rid(), Transform3D(Basis.IDENTITY, at))


func _ground(p: Vector3) -> float:
	return map.height_at(p.x, p.z)


# --- Plantes -----------------------------------------------------------------------

func _build_plants() -> void:
	var groups := {}
	for p in map.plants:
		var key := [p.kind, b._chunk_of(p.position)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(p)
	var holder := Node3D.new()
	holder.name = "Vegetation"
	node.add_child(holder)
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.35
	trunk.height = 4.0
	_shapes.append(trunk)
	for key: Array in groups:
		var kind: StringName = key[0]
		var list: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = plant_mesh(kind)
		mm.instance_count = list.size()
		var has_trunk := kind in Wilds.TRUNKS
		for i in list.size():
			var plant: IslandMap.Plant = list[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, plant.yaw).scaled(Vector3.ONE * plant.scale), plant.position))
			if has_trunk:
				PhysicsServer3D.body_add_shape(_body("Arbres", plant.position, Surfaces.Type.WOOD).get_rid(), trunk.get_rid(),
						Transform3D(Basis.IDENTITY, plant.position + Vector3.UP * 2.0))
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%d_%d" % [kind, key[1].x, key[1].y]
		instance.multimesh = mm
		instance.visibility_range_end = VIS_TREE if has_trunk else (VIS_BUSH if kind == Wilds.BUSH or kind == Wilds.SHRUB else VIS_SMALL)
		if not has_trunk:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(instance)


## Maillage d'une plante (mis en cache).
static func plant_mesh(kind: StringName) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var kit := MeshKit.new()
	var double := false
	match kind:
		Wilds.TREE:
			kit.add_cylinder(0.3, 0.2, 5.6, 6, Transform3D(Basis.IDENTITY, Vector3(0, 2.8, 0)), BARK, false)
			for k in 3:
				var root_basis := Basis(Vector3.UP, TAU * k / 3.0)
				kit.add_box(Vector3(0.14, 0.9, 1.0), Transform3D(root_basis, root_basis * Vector3(0, 0.4, 0.45)), BARK.darkened(0.1))
			_add_blob(kit, Transform3D(Basis.from_scale(Vector3(2.9, 1.5, 2.9)), Vector3(0, 6.3, 0)), Color(0.08, 0.24, 0.08), 3)
			_add_blob(kit, Transform3D(Basis.from_scale(Vector3(1.9, 1.2, 1.9)), Vector3(1.6, 5.6, 0.9)), Color(0.11, 0.29, 0.09), 4)
			_add_blob(kit, Transform3D(Basis.from_scale(Vector3(1.7, 1.0, 1.7)), Vector3(-1.3, 5.2, -1.2)), Color(0.13, 0.33, 0.1), 5)
		Wilds.ACACIA:
			kit.add_cylinder(0.22, 0.16, 3.0, 6, Transform3D(Basis(Vector3.BACK, 0.15), Vector3(0.2, 1.5, 0)), BARK, false)
			kit.add_cylinder(0.15, 0.1, 1.8, 5, Transform3D(Basis(Vector3.BACK, -0.5), Vector3(0.0, 3.4, 0)), BARK, false)
			_add_blob(kit, Transform3D(Basis.from_scale(Vector3(3.4, 0.6, 3.0)), Vector3(-0.3, 4.4, 0)), Color(0.36, 0.42, 0.18), 6)
		Wilds.BUSH:
			_add_blob(kit, Transform3D(Basis.from_scale(Vector3(1.3, 0.9, 1.3)), Vector3(0, 0.55, 0)), Color(0.1, 0.28, 0.09), 7)
			_add_blob(kit, Transform3D(Basis.from_scale(Vector3(0.8, 0.6, 0.8)), Vector3(0.9, 0.4, 0.3)), Color(0.13, 0.32, 0.1), 8)
			_add_blob(kit, Transform3D(Basis.from_scale(Vector3(0.7, 0.5, 0.7)), Vector3(-0.6, 0.35, -0.7)), Color(0.09, 0.25, 0.08), 9)
		Wilds.SHRUB:
			_add_blob(kit, Transform3D(Basis.from_scale(Vector3(1.0, 0.55, 1.0)), Vector3(0, 0.4, 0)), Color(0.45, 0.43, 0.22), 10)
			_add_blob(kit, Transform3D(Basis.from_scale(Vector3(0.6, 0.4, 0.6)), Vector3(0.6, 0.3, -0.4)), Color(0.5, 0.45, 0.25), 11)
		Wilds.FERN:
			double = true
			for k in 8:
				var basis := Basis(Vector3.UP, TAU * k / 8.0 + 0.2)
				var green := Color(0.12, 0.34 + 0.05 * (k % 3), 0.1)
				var base := Vector3(0, 0.05, 0)
				var mid := basis * Vector3(0.55, 0.5, 0)
				var tip := basis * Vector3(1.2, 0.25, 0)
				var side := basis * Vector3(0, 0, 0.2)
				kit.add_triangle(base, mid - side, mid + side, green)
				kit.add_triangle(mid - side, tip, mid + side, green)
		Wilds.GRASS:
			double = true
			for k in 7:
				var basis := Basis(Vector3.UP, TAU * k / 7.0 + 0.4 * (k % 2))
				var straw := Color(0.62, 0.58, 0.3).darkened(0.08 * (k % 3))
				var a := basis * Vector3(0.12, 0, -0.06)
				var c := basis * Vector3(0.12, 0, 0.06)
				var tip := basis * Vector3(0.38, 0.95 - 0.1 * (k % 3), 0)
				kit.add_triangle(a, tip, c, straw)
	var mesh := kit.commit(MeshKit.vertex_color_material(0.9, false, double))
	_meshes[kind] = mesh
	return mesh


## Sommets d'une boule low-poly de rayon 1 (pointe, deux couronnes de six, fond),
## un peu irrégulière.
static func blob_points(irregular: float, seed_value: int) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pts := PackedVector3Array([Vector3(0, 1.0 + rng.randf_range(-irregular, irregular), 0)])
	for ring in 2:
		var y := 0.45 if ring == 0 else -0.3
		var r := 0.89 if ring == 0 else 0.95
		for k in 6:
			var a := TAU * (k + 0.5 * ring) / 6.0
			var jitter := 1.0 + rng.randf_range(-irregular, irregular)
			pts.append(Vector3(cos(a) * r * jitter, y + rng.randf_range(-irregular, irregular) * 0.3, sin(a) * r * jitter))
	pts.append(Vector3(0, -0.75, 0))
	return pts


## Boule low-poly (24 facettes, teinte qui varie un peu d'une facette à l'autre).
static func _add_blob(kit: MeshKit, xform: Transform3D, color: Color, seed_value: int, irregular := 0.12) -> void:
	var pts := blob_points(irregular, seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31
	var top := xform * pts[0]
	var bottom := xform * pts[13]
	for k in 6:
		var a0 := xform * pts[1 + k]
		var a1 := xform * pts[1 + (k + 1) % 6]
		var b0 := xform * pts[7 + k]
		var b1 := xform * pts[7 + (k + 1) % 6]
		kit.add_triangle(top, a0, a1, color.lightened(rng.randf_range(0.0, 0.1)))
		kit.add_triangle(a0, b0, a1, color.darkened(rng.randf_range(0.0, 0.1)))
		kit.add_triangle(a1, b0, b1, color.darkened(rng.randf_range(0.0, 0.12)))
		kit.add_triangle(bottom, b1, b0, color.darkened(0.2))


# --- Rochers ------------------------------------------------------------------------

func _build_rocks() -> void:
	var groups := {}
	for rock in map.rocks:
		var zone := map.zone_at(rock.position.x, rock.position.z)
		var volcanic := zone != null and zone.id == &"volcan"
		var key := [volcanic, b._chunk_of(rock.position)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(rock)
	var points := blob_points(0.18, 41)
	for key: Array in groups:
		var list: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rock_mesh(key[0])
		mm.instance_count = list.size()
		for i in list.size():
			var rock: IslandMap.Rock = list[i]
			var xform := rock_transform(rock)
			mm.set_instance_transform(i, xform)
			var scaled := PackedVector3Array()
			for p in points:
				scaled.append(xform * p)
			_collide_convex(scaled, rock.position, Surfaces.Type.CONCRETE, "Rochers")
		var instance := MultiMeshInstance3D.new()
		instance.name = "Rochers_%d_%d" % [key[1].x, key[1].y]
		instance.multimesh = mm
		instance.visibility_range_end = VIS_ROCK
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(instance)


static func rock_transform(rock: IslandMap.Rock) -> Transform3D:
	var basis := Basis(Vector3.UP, rock.yaw) * Basis.from_scale(Vector3(rock.radius, rock.radius * rock.squash, rock.radius))
	return Transform3D(basis, rock.position)


static func rock_mesh(volcanic: bool) -> ArrayMesh:
	var key := &"rocher_volcan" if volcanic else &"rocher"
	if _meshes.has(key):
		return _meshes[key]
	var kit := MeshKit.new()
	_add_blob(kit, Transform3D.IDENTITY, ROCK_DARK if volcanic else ROCK_LIGHT, 41, 0.18)
	var mesh := kit.commit(MeshKit.vertex_color_material(0.95))
	_meshes[key] = mesh
	return mesh


# --- Cratère ------------------------------------------------------------------------

func _build_crater() -> void:
	var spot: Dictionary = map.wild_spots.get(Wilds.CRATER, {})
	if spot.is_empty():
		return
	var center: Vector3 = spot["position"]
	# Lave au fond, collée à la cuvette (chaque sommet suit le terrain) : elle
	# rougeoie la nuit.
	var kit := MeshKit.new()
	var segments := 14
	var hot := Color(1.0, 0.45, 0.08)
	var crust := Color(0.35, 0.08, 0.03)
	var radii := [0.0, 6.0, 14.0]
	var ring := func(r: float, a: float) -> Vector3:
		var p := center + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = _ground(p) + 0.3
		return p
	for k in segments:
		var a0 := TAU * k / segments
		var a1 := TAU * (k + 1) / segments
		var c0: Vector3 = ring.call(0.0, a0)
		var m0: Vector3 = ring.call(radii[1], a0)
		var m1: Vector3 = ring.call(radii[1], a1)
		var p0: Vector3 = ring.call(radii[2], a0)
		var p1: Vector3 = ring.call(radii[2], a1)
		kit.add_triangle(c0, m1, m0, hot)
		kit.add_quad(m0, m1, p1, p0, hot.lerp(crust, 0.45 if k % 2 == 0 else 0.7))
	var lava := MeshInstance3D.new()
	lava.name = "Lave"
	lava.mesh = kit.commit(MeshKit.vertex_color_material(0.4, true))
	lava.visibility_range_end = 2500.0
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lava.add_to_group(IslandBuilder.STREET_LIGHTS)
	node.add_child(lava)
	# Le panache, visible de toute l'île, et une fumerolle sur le bord.
	var plume := smoke(34, 20.0, Color(0.66, 0.64, 0.62, 0.55), Vector2(10.0, 36.0), Vector2(6.0, 8.0), 6.0)
	plume.name = "Panache"
	plume.position = center + Vector3(0, 2.0, 0)
	node.add_child(plume)
	var vent := smoke(10, 6.0, Color(0.85, 0.85, 0.8, 0.4), Vector2(3.0, 9.0), Vector2(1.5, 2.5), 8.0)
	vent.name = "Fumerolle"
	var side := L.VOLCANO_CENTER + Vector2(L.CRATER_RADIUS * 0.55, -L.CRATER_RADIUS * 0.3)
	vent.position = Vector3(side.x, map.height_at(side.x, side.y) + 0.5, side.y)
	node.add_child(vent)


## Fumée qui monte (préparée au chargement : rien n'est compilé en jeu).
## `size` : taille d'une bouffée au départ et à la fin (m), `speed` : vitesse
## de départ (m/s), `spread` : ouverture du jet (degrés).
static func smoke(amount: int, lifetime: float, color: Color, size: Vector2, speed: Vector2, spread: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	# Un peu de vent : le panache penche.
	pm.gravity = Vector3(0.22, 0.25, 0.1)
	pm.damping_min = 0.05
	pm.damping_max = 0.15
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = size.x * 0.4
	pm.scale_min = size.y
	pm.scale_max = size.y * 1.25
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, clampf(size.x / size.y, 0.05, 1.0)))
	curve.add_point(Vector2(1.0, 1.0))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex
	var ramp := Gradient.new()
	ramp.set_color(0, Color(color, 0.0))
	ramp.set_color(1, Color(color, 0.0))
	ramp.add_point(0.12, color)
	ramp.add_point(0.6, Color(color, color.a * 0.6))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = smoke_material()
	p.draw_pass_1 = quad
	var reach := speed.y * lifetime + size.y
	p.visibility_aabb = AABB(Vector3(-reach, -size.y, -reach), Vector3(reach * 2.0, reach + size.y * 2.0, reach * 2.0))
	return p


static var _smoke_mat: ShaderMaterial


## Bouffée ronde et douce, tournée vers la caméra, assombrie la nuit.
static func smoke_material() -> ShaderMaterial:
	if _smoke_mat == null:
		_smoke_mat = ShaderMaterial.new()
		_smoke_mat.shader = SMOKE_SHADER
	return _smoke_mat


# --- Carrière -------------------------------------------------------------------------

func _build_quarry() -> void:
	var spot: Dictionary = map.wild_spots.get(Wilds.QUARRY, {})
	if spot.is_empty():
		return
	var center: Vector3 = spot["position"]
	var yaw: float = spot["yaw"]
	var basis := Basis(Vector3.UP, yaw)
	_excavator(center + basis * Vector3(-7, 0, 5), yaw + 0.7)
	_dumper(center + basis * Vector3(8, 0, -6), yaw - 0.4)
	var piles := [[Vector3(-16, 0, -12), 5.5, 3.2, Color(0.55, 0.52, 0.48)], [Vector3(15, 0, 10), 6.5, 3.8, Color(0.72, 0.6, 0.42)],
			[Vector3(-12, 0, 16), 4.0, 2.4, Color(0.5, 0.47, 0.44)], [Vector3(2, 0, 18), 3.5, 2.0, Color(0.7, 0.58, 0.4)]]
	for pile: Array in piles:
		var at: Vector3 = center + basis * (pile[0] as Vector3)
		_pile(at, pile[1], pile[2], pile[3])
	# La baraque du chantier au bord, côté piste, et l'enseigne.
	var hut_at := center + basis * Vector3(10, 0, -L.QUARRY_RADIUS * 0.82)
	_hut(hut_at, yaw)
	var sign_at := center + basis * Vector3(-4, 0, -L.QUARRY_RADIUS * 0.9)
	sign_at.y = _ground(sign_at)
	var kit := _kit(sign_at)
	var right := basis.x
	for side: float in [-1.0, 1.0]:
		var post := sign_at + right * side * 2.2
		kit.add_box(Vector3(0.18, 3.2, 0.18), Transform3D(basis, post + Vector3(0, 1.6, 0)), WOOD)
	kit.add_box(Vector3(5.2, 1.4, 0.12), Transform3D(basis, sign_at + Vector3(0, 2.7, 0)), Color(0.9, 0.8, 0.2))
	_label("CANTERA HERMANOS PEDRUSCO", 0.42, Transform3D(Basis(Vector3.UP, yaw + PI), sign_at + Vector3(0, 2.95, 0) - basis.z * 0.08),
			DARK, Color(0.9, 0.8, 0.2), 120.0)
	_label("PROHIBIDO EL PASO · SALVO CAMIONES Y CABRAS", 0.22, Transform3D(Basis(Vector3.UP, yaw + PI), sign_at + Vector3(0, 2.4, 0) - basis.z * 0.08),
			DARK, Color(0.9, 0.8, 0.2), 60.0)


func _excavator(at: Vector3, yaw: float) -> void:
	at.y = _ground(at)
	var basis := Basis(Vector3.UP, yaw)
	var kit := _kit(at)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.9, 0.9, 4.2), Transform3D(basis, at + basis * Vector3(side * 1.3, 0.45, 0)), TIRE)
	kit.add_box(Vector3(3.2, 1.3, 3.4), Transform3D(basis, at + basis * Vector3(0, 1.55, 0.2)), MACHINE)
	kit.add_box(Vector3(1.3, 1.5, 1.4), Transform3D(basis, at + basis * Vector3(0.8, 2.95, -0.8)), MACHINE)
	kit.add_box(Vector3(1.32, 0.8, 1.0), Transform3D(basis, at + basis * Vector3(0.8, 3.15, -0.85)), DARK)
	# Flèche, bras et godet, posé par terre devant.
	var boom := Basis(Vector3.RIGHT, 0.55)
	kit.add_box(Vector3(0.5, 0.5, 4.0), Transform3D(basis * boom, at + basis * Vector3(-0.6, 3.2, -2.6)), MACHINE)
	var arm := Basis(Vector3.RIGHT, -0.9)
	kit.add_box(Vector3(0.4, 0.4, 3.0), Transform3D(basis * arm, at + basis * Vector3(-0.6, 2.6, -5.3)), MACHINE)
	kit.add_box(Vector3(1.2, 0.8, 0.9), Transform3D(basis, at + basis * Vector3(-0.6, 0.6, -6.3)), Color(0.35, 0.33, 0.3))
	_collide_box(Vector3(3.4, 2.4, 4.2), Transform3D(basis, at + Vector3(0, 1.2, 0)))


func _dumper(at: Vector3, yaw: float) -> void:
	at.y = _ground(at)
	var basis := Basis(Vector3.UP, yaw)
	var kit := _kit(at)
	for x: float in [-1.3, 1.3]:
		for z: float in [-1.8, 1.9]:
			kit.add_cylinder(0.9, 0.9, 0.7, 8, Transform3D(basis * Basis(Vector3.BACK, PI * 0.5), at + basis * Vector3(x, 0.9, z)), TIRE)
	kit.add_box(Vector3(2.4, 0.5, 5.0), Transform3D(basis, at + basis * Vector3(0, 1.4, 0)), DARK)
	kit.add_box(Vector3(2.7, 1.4, 3.2), Transform3D(basis, at + basis * Vector3(0, 2.3, 0.9)), MACHINE)
	kit.add_box(Vector3(2.0, 1.4, 1.4), Transform3D(basis, at + basis * Vector3(0, 2.3, -1.6)), MACHINE)
	kit.add_box(Vector3(2.02, 0.6, 1.0), Transform3D(basis, at + basis * Vector3(0, 2.6, -1.7)), DARK)
	_collide_box(Vector3(2.8, 3.0, 5.2), Transform3D(basis, at + Vector3(0, 1.5, 0)))


## Tas conique (gravier, sable) : on peut grimper dessus.
func _pile(at: Vector3, radius: float, height: float, color: Color) -> void:
	at.y = _ground(at) - 0.3
	var kit := _kit(at)
	var segments := 7
	var pts := PackedVector3Array()
	var top := at + Vector3(0, height, 0)
	for k in segments:
		var a0 := TAU * k / segments
		var a1 := TAU * (k + 1) / segments
		var p0 := at + Vector3(cos(a0) * radius, 0, sin(a0) * radius)
		var p1 := at + Vector3(cos(a1) * radius, 0, sin(a1) * radius)
		kit.add_triangle(top, p1, p0, color.darkened(0.06 * (k % 3)))
		pts.append(p0)
	pts.append(top)
	_collide_convex(pts, at, Surfaces.Type.GRAVEL)


## Baraque de chantier (un conteneur avec une porte et une fenêtre).
func _hut(at: Vector3, yaw: float) -> void:
	at.y = _ground(at)
	var basis := Basis(Vector3.UP, yaw)
	var kit := _kit(at)
	kit.add_box(Vector3(6.0, 2.6, 2.6), Transform3D(basis, at + Vector3(0, 1.2, 0)), Color(0.85, 0.45, 0.15))
	kit.add_box(Vector3(0.9, 2.0, 0.06), Transform3D(basis, at + basis * Vector3(-1.6, 1.0, -1.32)), Color(0.3, 0.2, 0.12))
	kit.add_box(Vector3(1.4, 0.8, 0.06), Transform3D(basis, at + basis * Vector3(1.2, 1.6, -1.32)), Color(0.2, 0.3, 0.38))
	_collide_box(Vector3(6.0, 2.6, 2.6), Transform3D(basis, at + Vector3(0, 1.2, 0)))


func _label(text: String, height: float, at: Transform3D, color: Color, outline: Color, reach: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = height / (96.0 * 0.72)
	label.modulate = color
	label.outline_size = 10
	label.outline_modulate = outline
	label.shaded = false
	label.double_sided = false
	label.visibility_range_end = reach
	label.transform = at
	node.add_child(label)


# --- Cascade ------------------------------------------------------------------------

func _build_waterfall() -> void:
	var spot: Dictionary = map.wild_spots.get(Wilds.WATERFALL, {})
	if spot.is_empty():
		return
	var pool: Vector3 = spot["position"]
	var basis := Basis(Vector3.UP, spot["yaw"])
	# −Z local : vers le bas de la pente (le bassin, les visiteurs) ; +Z : la pente.
	var level := pool.y + 0.15
	var radius := Wilds.POOL_RADIUS
	var fall := Wilds.FALL_SIZE
	var back := pool + basis * Vector3(0, 0, radius + 2.0)
	var kit := _kit(pool)
	# Falaise : des blocs empilés, un peu en désordre.
	for row in 4:
		for col in 3:
			var size := Vector3(fall.x / 3.0 + _rng.randf_range(0.3, 1.2), fall.y / 4.0 + _rng.randf_range(0.2, 0.9), 4.5 + _rng.randf_range(0.0, 1.5))
			var x := (col - 1) * fall.x / 3.0 + _rng.randf_range(-0.3, 0.3)
			var y := level - 1.0 + (row + 0.5) * fall.y / 4.0
			var z := _rng.randf_range(-0.4, 0.4) + row * 0.35
			var tilt := Basis(Vector3.UP, _rng.randf_range(-0.12, 0.12)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.06, 0.06))
			kit.add_box(size, Transform3D(basis * tilt, back + basis * Vector3(x, y - pool.y, z)),
					ROCK_DARK.lightened(_rng.randf_range(0.0, 0.15)))
	_collide_box(Vector3(fall.x + 1.0, fall.y + 1.0, 5.0), Transform3D(basis, back + Vector3(0, level - pool.y + fall.y * 0.5 - 0.5, 0)))
	# Gros rochers sur les côtés et en haut : la falaise devient un éboulis, pas un bloc.
	var boulders := [
		[Vector3(-fall.x * 0.5 - 2.2, 1.5, 0.5), 3.6], [Vector3(fall.x * 0.5 + 2.4, 1.2, 0.3), 3.8],
		[Vector3(-fall.x * 0.5 - 1.2, 6.0, 1.2), 3.0], [Vector3(fall.x * 0.5 + 1.0, 5.5, 1.4), 3.2],
		[Vector3(-fall.x * 0.5 - 4.8, 0.2, 2.0), 2.6], [Vector3(fall.x * 0.5 + 5.0, 0.0, 2.2), 2.8],
		[Vector3(-3.2, fall.y - 0.6, 1.6), 2.6], [Vector3(3.4, fall.y - 0.8, 1.4), 2.8], [Vector3(0.0, fall.y + 0.2, 3.2), 2.4],
	]
	var points := blob_points(0.18, 43)
	for i in boulders.size():
		var spec: Array = boulders[i]
		var r: float = spec[1]
		var local: Vector3 = spec[0]
		var at := back + basis * Vector3(local.x, level - pool.y + local.y, local.z)
		var xform := Transform3D(basis * Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3(r, r * 0.75, r)), at)
		_add_blob(kit, xform, ROCK_DARK.lightened(_rng.randf_range(0.0, 0.12)), 43, 0.18)
		var scaled := PackedVector3Array()
		for q in points:
			scaled.append(xform * q)
		_collide_convex(scaled, at)
	# Rideau d'eau devant la falaise : il tombe droit, puis s'évase vers le bassin.
	var water := MeshKit.new()
	water.with_uv = true
	var face := radius + 2.0 - 2.25 - 0.2
	var half := 1.7
	var top_y := level + fall.y - 0.6
	var mid_y := level + 2.5
	var rows := [[top_y, face, half, 0.0], [mid_y, face - 0.4, half * 1.15, 0.8], [level, face - 1.3, half * 1.5, 1.0]]
	for i in 2:
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		var a := pool + basis * Vector3(-r0[2], r0[0] - pool.y, r0[1])
		var bb := pool + basis * Vector3(r0[2], r0[0] - pool.y, r0[1])
		var c := pool + basis * Vector3(r1[2], r1[0] - pool.y, r1[1])
		var d := pool + basis * Vector3(-r1[2], r1[0] - pool.y, r1[1])
		water.add_quad(a, bb, c, d, Color.WHITE, Vector2(0, r0[3]), Vector2(1, r0[3]), Vector2(1, r1[3]), Vector2(0, r1[3]))
	_water_instance(water, "Cascade", 1.6, Vector2(23.0, 3.0), 0.85)
	# Bassin : un disque d'eau (UV.y = rayon : les rides s'écartent) et un
	# rebord de pierres là où le terrain descend sous l'eau.
	var disc := MeshKit.new()
	disc.with_uv = true
	var segments := 14
	var center := Vector3(pool.x, level, pool.z)
	for k in segments:
		var a0 := TAU * k / segments
		var a1 := TAU * (k + 1) / segments
		var p0 := center + Vector3(cos(a0) * radius, 0, sin(a0) * radius)
		var p1 := center + Vector3(cos(a1) * radius, 0, sin(a1) * radius)
		disc.add_triangle(center, p1, p0, Color.WHITE, Vector2(float(k) / segments, 0.0), Vector2(float(k + 1) / segments, 1.0), Vector2(float(k) / segments, 1.0))
	_water_instance(disc, "Bassin", -0.25, Vector2(14.0, 4.0), 0.8)
	var stones := 16
	for k in stones:
		var a := TAU * (k + 0.5) / stones
		var p := center + Vector3(cos(a) * (radius + 0.3), 0, sin(a) * (radius + 0.3))
		var h := _ground(p)
		if h > level + 0.3:
			continue
		# Une pierre ronde qui va du sol (enfoncée) jusqu'au-dessus de l'eau.
		var top := level + 0.35 + _rng.randf_range(0.0, 0.3)
		var tall := (top - h + 0.4) / 1.75
		var stone_basis := Basis(Vector3.UP, -a + PI * 0.5)
		var stone := Basis.from_scale(Vector3(radius * PI / stones + 0.35, tall, 0.75))
		kit.add_box(Vector3(radius * TAU / stones, top - h - 0.2, 0.5), Transform3D(stone_basis, Vector3(p.x, (top + h) * 0.5 - 0.2, p.z)), ROCK_LIGHT.darkened(0.25))
		_add_blob(kit, Transform3D(stone_basis * stone, Vector3(p.x, h - 0.4 + tall * 0.75, p.z)), ROCK_LIGHT.darkened(_rng.randf_range(0.0, 0.2)), 50 + k, 0.15)
		var wall := Vector3(radius * TAU / stones + 0.4, top - h + 0.4, 0.9)
		_collide_box(wall, Transform3D(stone_basis, Vector3(p.x, (top + h - 0.4) * 0.5, p.z)))
	var mist := smoke(10, 3.0, Color(1, 1, 1, 0.35), Vector2(1.5, 4.0), Vector2(0.6, 1.4), 50.0)
	mist.name = "Brume"
	mist.position = pool + basis * Vector3(0, level - pool.y + 0.4, face - 1.6)
	node.add_child(mist)


func _water_instance(kit: MeshKit, instance_name: String, flow: float, streaks: Vector2, opacity: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = WATERFALL_SHADER
	m.set_shader_parameter(&"flow", flow)
	m.set_shader_parameter(&"streaks", streaks)
	m.set_shader_parameter(&"opacity", opacity)
	var instance := MeshInstance3D.new()
	instance.name = instance_name
	instance.mesh = kit.commit(m)
	instance.visibility_range_end = VIS_SITE
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(instance)


# --- Cabane de l'ermite -----------------------------------------------------------------

func _build_cabin() -> void:
	var spot: Dictionary = map.wild_spots.get(Wilds.CABIN, {})
	if spot.is_empty():
		return
	var at: Vector3 = spot["position"]
	var yaw: float = spot["yaw"]
	var basis := Basis(Vector3.UP, yaw)
	var size := Wilds.CABIN_SIZE
	var kit := _kit(at)
	var low := INF
	var high := -INF
	for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var p := at + basis * Vector3(corner.x * size.x * 0.5, 0, corner.z * size.z * 0.5)
		low = minf(low, _ground(p))
		high = maxf(high, _ground(p))
	var base := low - 0.3
	var wall_h := high + size.y - base
	var mid := base + wall_h * 0.5
	var t := 0.15
	# Murs en planches : le fond, les côtés, et la façade autour de la porte (−Z).
	var walls := [
		[Vector3(size.x, wall_h, t), Vector3(0, 0, size.z * 0.5)],
		[Vector3(t, wall_h, size.z), Vector3(-size.x * 0.5, 0, 0)],
		[Vector3(t, wall_h, size.z), Vector3(size.x * 0.5, 0, 0)],
		[Vector3(size.x * 0.5 - 0.55, wall_h, t), Vector3(-(size.x * 0.25 + 0.275), 0, -size.z * 0.5)],
		[Vector3(size.x * 0.5 - 0.55, wall_h, t), Vector3(size.x * 0.25 + 0.275, 0, -size.z * 0.5)],
	]
	for wall: Array in walls:
		var xform := Transform3D(basis, at + basis * (wall[1] as Vector3) + Vector3(0, mid - at.y, 0))
		kit.add_box(wall[0], xform, WOOD.darkened(_rng.randf_range(0.0, 0.15)))
		_collide_box(wall[0], xform, Surfaces.Type.WOOD)
	# Au-dessus de la porte.
	var lintel_h := wall_h - (high + 2.1 - base)
	kit.add_box(Vector3(1.1, lintel_h, t), Transform3D(basis, at + basis * Vector3(0, 0, -size.z * 0.5) + Vector3(0, high + 2.1 + lintel_h * 0.5 - at.y, 0)), WOOD)
	# Plancher qui suit le terrain (pas de marche à monter).
	var floor_kit := kit
	var fl := PackedVector3Array()
	for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
		var p := at + basis * Vector3(corner.x * (size.x * 0.5 - t), 0, corner.z * (size.z * 0.5 - t))
		p.y = _ground(p) + 0.04
		fl.append(p)
	floor_kit.add_quad(fl[0], fl[1], fl[2], fl[3], PLANK.darkened(0.2))
	# Toit de tôle rouillée, à deux pans, qui déborde.
	var roof_y := high + size.y
	var ridge := size.x * 0.5 * tan(0.32)
	for side: float in [-1.0, 1.0]:
		var slope := Basis(Vector3.BACK, -side * 0.32)
		kit.add_box(Vector3(size.x * 0.5 / cos(0.32) + 0.5, 0.08, size.z + 1.0),
				Transform3D(basis * slope, at + basis * Vector3(side * size.x * 0.25, 0, 0) + Vector3(0, roof_y + ridge * 0.5 + 0.05 - at.y, 0)),
				RUST.lightened(0.05 if side > 0 else 0.0))
	# Pignons (triangles de planches sous le toit), devant et derrière.
	for end_z: float in [-1.0, 1.0]:
		var z := end_z * size.z * 0.5
		var l := at + basis * Vector3(-size.x * 0.5, 0, z)
		var r := at + basis * Vector3(size.x * 0.5, 0, z)
		var top := at + basis * Vector3(0, 0, z)
		l.y = roof_y
		r.y = roof_y
		top.y = roof_y + ridge
		StreetInfraBuilder._quad(kit, l, r, top, top, basis.z * end_z, WOOD.darkened(0.1))
	# Dedans : une table, un tabouret, une caisse (le magot), un hamac.
	var inside := func(local: Vector3) -> Vector3:
		var p := at + basis * local
		p.y = _ground(p)
		return p
	var table: Vector3 = inside.call(Vector3(-1.2, 0, 0.9))
	kit.add_box(Vector3(1.2, 0.08, 0.8), Transform3D(basis, table + Vector3(0, 0.75, 0)), PLANK)
	kit.add_box(Vector3(1.0, 0.72, 0.6), Transform3D(basis, table + Vector3(0, 0.36, 0)), WOOD.darkened(0.25))
	var crate: Vector3 = spot.get("stash", inside.call(Wilds.CABIN_STASH))
	kit.add_box(Vector3(0.9, 0.6, 0.7), Transform3D(basis, crate + Vector3(0, 0.3, 0)), Color(0.45, 0.33, 0.18))
	var hammock_a: Vector3 = inside.call(Vector3(-2.3, 0, -0.6))
	var hammock_b: Vector3 = inside.call(Vector3(2.3, 0, -0.6))
	StreetInfraBuilder._bar(kit, hammock_a + Vector3(0, 1.5, 0), (hammock_a + hammock_b) * 0.5 + Vector3(0, 0.75, 0), 0.25, Color(0.75, 0.3, 0.2))
	StreetInfraBuilder._bar(kit, (hammock_a + hammock_b) * 0.5 + Vector3(0, 0.75, 0), hammock_b + Vector3(0, 1.5, 0), 0.25, Color(0.2, 0.5, 0.6))
	# Le panneau, sur la porte.
	var door := at + basis * Vector3(1.1, 0, -size.z * 0.5 - 0.1)
	door.y = high + 1.7
	_label("PROPIEDAD PRIVADA", 0.2, Transform3D(Basis(Vector3.UP, spot["yaw"] + PI), door), Color(0.85, 0.1, 0.1), DARK, 25.0)
	_label("se dispara a los curiosos (y a los gatos)", 0.11, Transform3D(Basis(Vector3.UP, spot["yaw"] + PI), door - Vector3(0, 0.22, 0)), WHITE, DARK, 15.0)


# --- Sauts uniques ------------------------------------------------------------------

func _add_jump(j: IslandMap.Jump) -> void:
	var c := j.corners()
	var kit := _kit(j.position)
	var planks := 8
	for k in planks:
		var t0 := float(k) / planks
		var t1 := float(k + 1) / planks
		var p0 := c[0].lerp(c[4], t0)
		var p1 := c[1].lerp(c[5], t0)
		var p2 := c[1].lerp(c[5], t1)
		var p3 := c[0].lerp(c[4], t1)
		var color := PLANK if k % 2 == 0 else PLANK.darkened(0.12)
		if k == planks - 1:
			color = Color(0.95, 0.78, 0.1)
		StreetInfraBuilder._quad(kit, p0 + Vector3.UP * 0.02, p1 + Vector3.UP * 0.02, p2 + Vector3.UP * 0.02, p3 + Vector3.UP * 0.02, Vector3.UP, color)
	# Flancs et face avant.
	var right := j.right()
	StreetInfraBuilder._quad(kit, c[0], c[2], c[4], c[4], -right, WOOD)
	StreetInfraBuilder._quad(kit, c[1], c[3], c[5], c[5], right, WOOD)
	StreetInfraBuilder._quad(kit, c[2], c[3], c[5], c[4], j.forward, WOOD.darkened(0.2))
	# Deux piles de pneus à l'arrière : un indice, de loin.
	for side: float in [-1.0, 1.0]:
		var p := (c[0] if side < 0.0 else c[1]) - right * side * -0.9 - j.forward * 0.8
		p.y = _ground(p)
		for k in 3:
			kit.add_cylinder(0.42, 0.42, 0.28, 8, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.14 + k * 0.28, 0)), TIRE)
	var pts := PackedVector3Array(c)
	for i in 4:
		pts.append(c[i] - Vector3(0, 0.6, 0))
	_collide_convex(pts, j.position, Surfaces.Type.WOOD, "Tremplins")


# --- Rallye -------------------------------------------------------------------------

func _build_rally() -> void:
	var count := map.rally_gates.size()
	for i in count:
		var gate := map.rally_gates[i]
		var right := Vector3(-gate.along.z, 0, gate.along.x)
		var half := gate.half_width + 1.4
		var pl := gate.position - right * half
		var pr := gate.position + right * half
		pl.y = _ground(pl)
		pr.y = _ground(pr)
		var big := i == 0 or i == count - 1
		var top := maxf(pl.y, pr.y) + (5.6 if big else 4.8)
		var kit := _kit(gate.position)
		var orient := StreetInfraBuilder._oriented(gate.along)
		for p: Vector3 in [pl, pr]:
			var post := Vector3(0.3, top - p.y, 0.3)
			var xform := Transform3D(orient, Vector3(p.x, (top + p.y) * 0.5, p.z))
			kit.add_box(post, xform, Color(0.85, 0.12, 0.12))
			_collide_box(post, xform)
		# Bannière à damier.
		var squares := 12
		var band := 1.2 if big else 0.8
		for k in squares:
			for row in 2:
				var center := pl.lerp(pr, (k + 0.5) / squares)
				center.y = top - 0.15 - band * (row + 0.5) * 0.5
				var color := DARK if (k + row) % 2 == 0 else WHITE
				kit.add_box(Vector3(half * 2.0 / squares, band * 0.5, 0.08), Transform3D(orient, center), color)
		if big:
			var mid := (pl + pr) * 0.5
			mid.y = top + 0.75
			var face := Transform3D(StreetInfraBuilder._oriented(-gate.along), mid)
			kit.add_box(Vector3(half * 2.0, 1.1, 0.1), Transform3D(orient, mid), Color(0.95, 0.78, 0.1))
			_label("RALLYE DEL VOLCÁN · SALIDA" if i == 0 else "RALLYE DEL VOLCÁN · META", 0.6, face.translated_local(Vector3(0, 0, 0.08)),
					Color(0.85, 0.1, 0.1), WHITE, 250.0)
