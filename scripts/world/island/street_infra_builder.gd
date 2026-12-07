class_name StreetInfraBuilder
extends RefCounted
## Maillages des équipements de la rue (voir StreetInfra), fusionnés par morceau
## de carte pour garder peu d'appels de dessin : marquages au sol (passages
## piétons, parkings), structures (murets, poteaux de grillage, panneaux), mailles
## du grillage (shader), câbles et lampes des panneaux. Les feux et les poteaux
## électriques sont du mobilier (PropMeshes).

const PAINT := Color(0.9, 0.9, 0.86)
const ASPHALT := Color(0.22, 0.22, 0.23)
const POST := Color(0.5, 0.52, 0.53)
const WIRE := Color(0.05, 0.05, 0.05)
const FRAME := Color(0.24, 0.25, 0.27)
const LAMP := Color(1.0, 0.9, 0.7)
const SIGN_BLUE := Color(0.12, 0.3, 0.75)
## Hauteur des marquages au-dessus de la chaussée (le carrefour est à +0,035).
const MARK_LIFT := 0.05

const VIS_MARKS := 260.0
const VIS_SOLID := 420.0
const VIS_NET := 200.0
const VIS_WIRES := 240.0

var b: IslandBuilder
var map: IslandMap
var node := Node3D.new()
## Morceau → {"marks", "solid", "net", "wires", "glow"} : MeshKit.
var _kits := {}
var _lot_faces := {}
## Corps des collisions, un par morceau de carte.
var _bodies := {}
var _shapes: Array[Shape3D] = []


static func build(builder: IslandBuilder) -> void:
	var s := StreetInfraBuilder.new()
	s._run(builder)


func _run(builder: IslandBuilder) -> void:
	b = builder
	map = builder.map
	node.name = "Equipements"
	b.root.add_child(node)
	for c in map.crossings:
		_add_crossing(c)
	for cable in map.cables:
		_add_cable(cable)
	for bb in map.billboards:
		_add_billboard(bb)
	for lot in map.lots:
		_add_lot(lot)
	for fence in map.fences:
		if fence.kind == &"muret":
			_add_wall(fence)
		else:
			_add_wire_fence(fence)
	for chunk: Vector2i in _bodies:
		(_bodies[chunk] as StaticBody3D).set_meta(&"shapes", _shapes)
	_commit()


func _kit(at: Vector3, part: String) -> MeshKit:
	var chunk := b._chunk_of(at)
	if not _kits.has(chunk):
		_kits[chunk] = {}
	if not _kits[chunk].has(part):
		_kits[chunk][part] = MeshKit.new()
	return _kits[chunk][part]


func _commit() -> void:
	var specs := {
		"marks": [MeshKit.vertex_color_material(0.9), VIS_MARKS, "Marquages"],
		"solid": [MeshKit.vertex_color_material(0.8), VIS_SOLID, "Structures"],
		"net": [LandmarkModel.chain_link_material(), VIS_NET, "Grillages"],
		"wires": [MeshKit.vertex_color_material(0.6), VIS_WIRES, "Cables"],
		"glow": [MeshKit.vertex_color_material(0.4, true), VIS_SOLID, "Lampes"],
	}
	for chunk: Vector2i in _kits:
		for part: String in _kits[chunk]:
			var spec: Array = specs[part]
			var instance := MeshInstance3D.new()
			instance.name = "%s_%d_%d" % [spec[2], chunk.x, chunk.y]
			instance.mesh = (_kits[chunk][part] as MeshKit).commit(spec[0])
			instance.visibility_range_end = spec[1]
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part == "glow":
				instance.add_to_group(IslandBuilder.STREET_LIGHTS)
			node.add_child(instance)
	if not _lot_faces.is_empty():
		var lots := b._new_body("Parkings", null, Surfaces.Type.ASPHALT)
		for chunk: Vector2i in _lot_faces:
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(_lot_faces[chunk])
			var holder := CollisionShape3D.new()
			holder.shape = shape
			lots.add_child(holder)


# --- Aides -------------------------------------------------------------------------

## Quadrilatère dont la face visible regarde du côté `want`.
static func _quad(kit: MeshKit, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, want: Vector3, color: Color) -> void:
	if (p2 - p0).cross(p1 - p0).dot(want) < 0.0:
		kit.add_quad(p0, p3, p2, p1, color)
	else:
		kit.add_quad(p0, p1, p2, p3, color)


## Barre de section carrée `thick` entre deux points.
static func _bar(kit: MeshKit, from: Vector3, to: Vector3, thick: float, color: Color) -> void:
	var d := to - from
	var length := d.length()
	if length < 0.001:
		return
	var z := d / length
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	kit.add_box(Vector3(thick, thick, length), Transform3D(Basis(x, y, z), (from + to) * 0.5), color)


## Boîte posée sur le terrain, orientée le long de `dir` (horizontal).
static func _oriented(dir: Vector3) -> Basis:
	var z := Vector3(dir.x, 0, dir.z).normalized()
	return Basis(Vector3.UP.cross(z), Vector3.UP, z)


func _collide(size: Vector3, xform: Transform3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_shapes.append(shape)
	var body := b.chunk_body(_bodies, "Equipements_collisions", b._chunk_of(xform.origin), Surfaces.Type.CONCRETE)
	PhysicsServer3D.body_add_shape(body.get_rid(), shape.get_rid(), xform)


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


# --- Passages piétons ----------------------------------------------------------------

func _add_crossing(c: IslandMap.Crossing) -> void:
	var kit := _kit(c.position, "marks")
	var along := Vector3(c.along.x, 0, c.along.y)
	var right := Vector3(-c.along.y, 0, c.along.x)
	var base := c.position + Vector3(0, IslandBuilder.ROAD_LIFT + MARK_LIFT, 0)
	var half := c.depth * 0.5
	var rise := c.slope * half
	# Bandes de 50 cm tous les 1,1 m, sur toute la largeur.
	var n := floori((c.half_width * 2.0 - 0.4) / 1.1)
	for k in n:
		var o := (k - (n - 1) * 0.5) * 1.1
		var a := base + right * (o - 0.25)
		var e := base + right * (o + 0.25)
		_quad(kit, a - along * half - Vector3(0, rise, 0), a + along * half + Vector3(0, rise, 0),
				e + along * half + Vector3(0, rise, 0), e - along * half - Vector3(0, rise, 0), Vector3.UP, PAINT)
	# Ligne d'arrêt sur la voie qui arrive (à droite de qui roule vers le carrefour).
	var at := base + along * c.stop_line + Vector3(0, c.slope * c.stop_line, 0)
	var lane_in := -right
	var p0 := at + lane_in * 0.15
	var p1 := at + lane_in * (c.half_width - 0.3)
	var t := along * 0.22
	_quad(kit, p0 - t, p0 + t, p1 + t, p1 - t, Vector3.UP, PAINT)


# --- Câbles -------------------------------------------------------------------------

func _add_cable(cable: IslandMap.Cable) -> void:
	var kit := _kit((cable.a + cable.b) * 0.5, "wires")
	var r := 0.03 if cable.thick else 0.02
	var d := cable.b - cable.a
	var side := Vector3(d.x, 0, d.z).cross(Vector3.UP).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var segments := 6 if cable.sag > 0.4 else 3
	var rings: Array[PackedVector3Array] = []
	for k in segments + 1:
		var c := StreetInfra.cable_point(cable.a, cable.b, cable.sag, float(k) / segments)
		var ring := PackedVector3Array()
		for a: float in [PI * 0.5, PI * 7.0 / 6.0, PI * 11.0 / 6.0]:
			ring.append(c + (side * cos(a) + Vector3.UP * sin(a)) * r)
		rings.append(ring)
	for k in segments:
		var mid := StreetInfra.cable_point(cable.a, cable.b, cable.sag, (k + 0.5) / segments)
		for f in 3:
			var p0 := rings[k][f]
			var p1 := rings[k][(f + 1) % 3]
			var p2 := rings[k + 1][(f + 1) % 3]
			var p3 := rings[k + 1][f]
			_quad(kit, p0, p1, p2, p3, (p0 + p2) * 0.5 - mid, WIRE)


# --- Panneaux publicitaires ----------------------------------------------------------

func _add_billboard(bb: IslandMap.Billboard) -> void:
	var xf := Transform3D(Basis(Vector3.UP, bb.yaw), bb.position)
	var kit := _kit(bb.position, "solid")
	var glow := _kit(bb.position, "glow")
	var ad: Array = StreetInfra.ADS[bb.ad]
	var lift := bb.lift
	var hx := StreetInfra.BILLBOARD_LEGS * 0.5
	var mesh := MeshKit.new()
	var lamps := MeshKit.new()
	# Pieds en poutrelles, enfoncés dans le terrain.
	for x: float in [-hx, hx]:
		var h := lift + 0.5 + bb.drop
		mesh.add_box(Vector3(0.3, h, 0.3), Transform3D(Basis.IDENTITY, Vector3(x, lift + 0.5 - h * 0.5, 0.1)), FRAME)
		mesh.add_box(Vector3(0.5, 0.25, 0.5), Transform3D(Basis.IDENTITY, Vector3(x, 0.1, 0.1)), FRAME.lightened(0.2))
		_collide(Vector3(0.3, h, 0.3), xf * Transform3D(Basis.IDENTITY, Vector3(x, lift + 0.5 - h * 0.5, 0.1)))
	# Cadre, affiche et liserés.
	var cy := lift + 1.7
	mesh.add_box(Vector3(7.4, 3.4, 0.16), Transform3D(Basis.IDENTITY, Vector3(0, cy, 0.08)), FRAME)
	mesh.add_box(Vector3(7.0, 3.0, 0.04), Transform3D(Basis.IDENTITY, Vector3(0, cy, -0.02)), ad[2])
	var trim: Color = ad[3]
	mesh.add_box(Vector3(7.0, 0.1, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, cy + 1.25, -0.03)), trim)
	mesh.add_box(Vector3(7.0, 0.1, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, cy - 1.25, -0.03)), trim)
	# Passerelle et trois lampes sur potences.
	mesh.add_box(Vector3(7.0, 0.06, 0.7), Transform3D(Basis.IDENTITY, Vector3(0, lift - 0.15, -0.4)), FRAME.lightened(0.15))
	for x: float in [-2.4, 0.0, 2.4]:
		mesh.add_box(Vector3(0.06, 0.06, 1.0), Transform3D(Basis.IDENTITY, Vector3(x, cy + 1.75, -0.45)), FRAME)
		mesh.add_box(Vector3(0.45, 0.12, 0.25), Transform3D(Basis.IDENTITY, Vector3(x, cy + 1.72, -0.95)), FRAME)
		lamps.add_box(Vector3(0.38, 0.04, 0.2), Transform3D(Basis.IDENTITY, Vector3(x, cy + 1.65, -0.95)), LAMP)
	kit.append(mesh, xf)
	glow.append(lamps, xf)
	var brand: String = ad[0]
	var slogan: String = ad[1]
	var face := Basis(Vector3.UP, bb.yaw + PI)
	_label(brand, minf(0.95, 6.6 / (brand.length() * 0.62)), Transform3D(face, xf * Vector3(0, cy + 0.45, -0.06)),
			ad[3], (ad[2] as Color).darkened(0.5), 260.0)
	_label(slogan, minf(0.4, 6.6 / (slogan.length() * 0.6)), Transform3D(face, xf * Vector3(0, cy - 0.7, -0.06)),
			ad[3], (ad[2] as Color).darkened(0.5), 140.0)


# --- Parkings -----------------------------------------------------------------------

func _add_lot(lot: IslandMap.ParkingLot) -> void:
	var xf := lot.transform()
	var kit := _kit(lot.position, "marks")
	var hx := lot.size.x * 0.5
	var hz := lot.size.y * 0.5
	var nx := ceili(lot.size.x / 2.0)
	var nz := ceili(lot.size.y / 2.0)
	var grid: Array[PackedVector3Array] = []
	for j in nz + 1:
		var row := PackedVector3Array()
		for i in nx + 1:
			var w := xf * Vector3(lerpf(-hx, hx, float(i) / nx), 0, lerpf(-hz, hz, float(j) / nz))
			row.append(Vector3(w.x, map.height_at(w.x, w.z) + StreetInfra.LOT_LIFT, w.z))
		grid.append(row)
	var chunk := b._chunk_of(lot.position)
	if not _lot_faces.has(chunk):
		_lot_faces[chunk] = PackedVector3Array()
	var faces: PackedVector3Array = _lot_faces[chunk]
	for j in nz:
		for i in nx:
			var p0 := grid[j][i]
			var p1 := grid[j][i + 1]
			var p2 := grid[j + 1][i + 1]
			var p3 := grid[j + 1][i]
			var shade := ASPHALT.lightened(0.04 * float((i * 7 + j * 3) % 3))
			_quad(kit, p0, p1, p2, p3, Vector3.UP, shade)
			faces.append_array([p0, p1, p2, p0, p2, p3])
	_lot_faces[chunk] = faces
	# Lignes des places, butées de roues.
	var stalls := StreetInfra.lot_stalls(lot)
	var depth := StreetInfra.STALL.y
	var solid := _kit(lot.position, "solid")
	for k in stalls.size() + 1:
		var x := (stalls[0] - StreetInfra.STALL.x * 0.5) + k * StreetInfra.STALL.x
		var pts: Array[Vector3] = []
		for z: float in [hz - depth, hz - depth * 0.5, hz - 0.3]:
			var w := xf * Vector3(x, 0, z)
			pts.append(Vector3(w.x, map.height_at(w.x, w.z) + StreetInfra.LOT_LIFT + 0.03, w.z))
		var across := xf.basis * Vector3(0.06, 0, 0)
		for m in 2:
			_quad(kit, pts[m] - across, pts[m + 1] - across, pts[m + 1] + across, pts[m] + across, Vector3.UP, PAINT)
	for x in stalls:
		var w := xf * Vector3(x, 0, hz - 0.8)
		var g := map.height_at(w.x, w.z) + StreetInfra.LOT_LIFT
		solid.add_box(Vector3(1.4, 0.14, 0.2), Transform3D(xf.basis, Vector3(w.x, g + 0.05, w.z)), Color(0.75, 0.74, 0.7))
	# Panneau « P » et nom, à l'entrée côté gauche.
	var foot := xf * Vector3(-hx + 0.6, 0, -hz + 0.6)
	var g := map.height_at(foot.x, foot.z)
	var sign_xf := Transform3D(xf.basis, Vector3(foot.x, g, foot.z))
	var mesh := MeshKit.new()
	mesh.add_cylinder(0.06, 0.06, 3.9, 6, Transform3D(Basis.IDENTITY, Vector3(0, 1.75, 0)), POST)
	mesh.add_box(Vector3(1.0, 1.0, 0.08), Transform3D(Basis.IDENTITY, Vector3(0, 3.3, -0.06)), SIGN_BLUE)
	mesh.add_box(Vector3(2.6, 0.55, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.9, 2.35, -0.06)), Color(0.96, 0.95, 0.9))
	solid.append(mesh, sign_xf)
	_collide(Vector3(0.15, 3.7, 0.15), sign_xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.85, 0)))
	var face := Basis(Vector3.UP, lot.yaw + PI)
	_label("P", 0.75, Transform3D(face, sign_xf * Vector3(0, 3.3, -0.11)), Color.WHITE, SIGN_BLUE.darkened(0.4), 160.0)
	_label(lot.name, minf(0.3, 2.4 / (lot.name.length() * 0.6)), Transform3D(face, sign_xf * Vector3(0.9, 2.42, -0.1)),
			Color(0.1, 0.12, 0.3), Color(1, 1, 1, 0), 90.0)
	_label("$1 LA HORA · NO NOS HACEMOS RESPONSABLES", 0.07, Transform3D(face, sign_xf * Vector3(0.9, 2.2, -0.1)),
			Color(0.5, 0.1, 0.1), Color(1, 1, 1, 0), 40.0)


# --- Grillages et murets ------------------------------------------------------------

func _add_wire_fence(fence: IslandMap.Fence) -> void:
	var mid := (fence.a + fence.b) * 0.5
	var kit := _kit(mid, "solid")
	var net := _kit(mid, "net")
	var flat := Vector3(fence.b.x - fence.a.x, 0, fence.b.z - fence.a.z)
	var length := flat.length()
	if length < 0.5:
		return
	var n := maxi(ceili(length / 2.5), 1)
	var h := fence.height
	var outward := Vector3.UP.cross(flat / length)
	var posts: Array[Vector3] = []
	for k in n + 1:
		var p := fence.a.lerp(fence.b, float(k) / n)
		posts.append(Vector3(p.x, map.height_at(p.x, p.z), p.z))
	for k in n + 1:
		var p := posts[k]
		kit.add_cylinder(0.04, 0.04, h + 0.4, 6, Transform3D(Basis.IDENTITY, p + Vector3(0, (h - 0.4) * 0.5, 0)), POST)
		if fence.kind == &"barbele":
			_bar(kit, p + Vector3(0, h, 0), p + Vector3(0, h + 0.45, 0) + outward * 0.25, 0.035, POST.darkened(0.3))
	for k in n:
		var p := posts[k]
		var q := posts[k + 1]
		_bar(kit, p + Vector3(0, h, 0), q + Vector3(0, h, 0), 0.045, POST)
		_quad(net, p + Vector3(0, -0.05, 0), p + Vector3(0, h, 0), q + Vector3(0, h, 0), q + Vector3(0, -0.05, 0), outward, Color.WHITE)
		if fence.kind == &"barbele":
			for f: float in [0.15, 0.3, 0.45]:
				var o := Vector3(0, h + f, 0) + outward * (f / 0.45 * 0.25)
				_bar(kit, p + o, q + o, 0.015, Color(0.25, 0.24, 0.22))
	var low := minf(fence.a.y, fence.b.y)
	var high := maxf(fence.a.y, fence.b.y)
	var size := Vector3(0.12, high - low + h, length)
	_collide(size, Transform3D(_oriented(flat), Vector3(mid.x, low + size.y * 0.5, mid.z)))


func _add_wall(fence: IslandMap.Fence) -> void:
	var mid := (fence.a + fence.b) * 0.5
	var kit := _kit(mid, "solid")
	var flat := Vector3(fence.b.x - fence.a.x, 0, fence.b.z - fence.a.z)
	var length := flat.length()
	if length < 0.3:
		return
	var dir := flat / length
	var h := fence.height
	var cap := fence.color.lightened(0.3)
	var ga := map.height_at(fence.a.x, fence.a.z)
	var gb := map.height_at(fence.b.x, fence.b.z)
	# Le mur et son chaperon suivent la pente du terrain.
	_slab(kit, fence.a, fence.b, Vector2(ga - 0.3, gb - 0.3), Vector2(ga + h, gb + h), 0.12, fence.color)
	_slab(kit, fence.a - dir * 0.02, fence.b + dir * 0.02, Vector2(ga + h, gb + h), Vector2(ga + h + 0.07, gb + h + 0.07), 0.16, cap)
	# Piliers aux bouts (et tous les 4 m environ sur les longs murs).
	var basis := _oriented(flat)
	var n := maxi(roundi(length / 4.0), 1) if length > 7.0 else 1
	for k in n + 1:
		var p := fence.a.lerp(fence.b, float(k) / n)
		var g := lerpf(ga, gb, float(k) / n)
		var top := g + h + 0.14
		kit.add_box(Vector3(0.36, top - g + 0.3, 0.36), Transform3D(basis, Vector3(p.x, (top + g - 0.3) * 0.5, p.z)), fence.color.darkened(0.06))
		kit.add_box(Vector3(0.44, 0.08, 0.44), Transform3D(basis, Vector3(p.x, top + 0.04, p.z)), cap)
	# Collision : une boîte inclinée comme le mur.
	var a3 := Vector3(fence.a.x, ga, fence.a.z)
	var b3 := Vector3(fence.b.x, gb, fence.b.z)
	var z := (b3 - a3).normalized()
	var x := Vector3.UP.cross(dir)
	var center := (a3 + b3) * 0.5 + Vector3(0, (h - 0.3) * 0.5, 0)
	_collide(Vector3(0.24, h + 0.3, a3.distance_to(b3)), Transform3D(Basis(x, z.cross(x), z), center))


## Pan de mur de `a` à `b` (positions horizontales) : bas et haut à chaque bout
## (x en `a`, y en `b`), demi-épaisseur `half`.
static func _slab(kit: MeshKit, a: Vector3, b: Vector3, bottom: Vector2, top: Vector2, half: float, color: Color) -> void:
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var side := Vector3.UP.cross(dir)
	var pts: Array[Vector3] = []
	for i in 8:
		var end := b if i & 4 else a
		var heights := top if i & 2 else bottom
		var y := heights.y if i & 4 else heights.x
		pts.append(Vector3(end.x, y, end.z) + side * (half if i & 1 else -half))
	kit.add_hexahedron(pts, color)
