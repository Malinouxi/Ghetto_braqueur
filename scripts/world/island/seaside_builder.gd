class_name SeasideBuilder
extends RefCounted
## Maillages et collisions de la plage et de la marina (voir Seaside),
## fusionnés par morceau de carte et par partie (MeshKit), comme DocksBuilder :
## - « gros » (La Dolce Mafia, capitainerie, yachts) : visibles de loin ;
## - « plage » (promenade, postes, paillotes, pontons, bateaux) ;
## - « petit » (tabourets, bittes, taquets, bouteilles) : de près, sans ombres ;
## - « lueurs » (hublots, vitres, feux) : allumées la nuit (STREET_LIGHTS).
## Voiliers et yachts sont du décor (on monte dessus) ; hors-bords et vedettes
## sont de vrais bateaux (J7), posés par Moorings, comme les jet-skis de la
## location (dont on construit ici le stand).

const L := preload("res://scripts/world/island/island_layout.gd")

const VIS_BIG := 1500.0
const VIS_MID := 600.0
const VIS_SMALL := 150.0
const VIS_LABEL := 200.0

const WOOD := Color(0.6, 0.45, 0.3)
const WOOD_DARK := Color(0.36, 0.25, 0.16)
const DECK_GREY := Color(0.55, 0.5, 0.44)
const STRAW := Color(0.78, 0.64, 0.36)
const CONCRETE := Color(0.62, 0.61, 0.58)
const QUAY_WALL := Color(0.42, 0.41, 0.38)
const WHITE := Color(0.95, 0.95, 0.93)
const DARK := Color(0.08, 0.08, 0.09)
const GLASS := Color(0.1, 0.16, 0.22)
const STEEL := Color(0.62, 0.63, 0.65)
const RED := Color(0.85, 0.1, 0.08)
const YELLOW := Color(0.95, 0.78, 0.1)
const GOLD := Color(0.85, 0.65, 0.2)
const TEAK := Color(0.62, 0.42, 0.24)
const LAMP := Color(1.0, 0.85, 0.55)
const NAVY := Color(0.08, 0.14, 0.3)
## Cabanes des maîtres-nageurs : couleurs de Miami.
const TOWER_COLORS := [Color(0.98, 0.6, 0.7), Color(0.45, 0.85, 0.85), Color(0.98, 0.85, 0.35),
		Color(0.65, 0.8, 0.98), Color(0.75, 0.95, 0.6), Color(0.98, 0.7, 0.4)]
const BOTTLES := [Color(0.2, 0.55, 0.2), Color(0.55, 0.3, 0.1), Color(0.85, 0.85, 0.8), Color(0.7, 0.15, 0.15), Color(0.95, 0.7, 0.1)]

var b: IslandBuilder
var map: IslandMap
var node := Node3D.new()
## Morceau → partie → MeshKit.
var _kits := {}
var _bodies := {}
var _shapes: Array[Shape3D] = []
var _rng := RandomNumberGenerator.new()


static func build(builder: IslandBuilder) -> void:
	if builder.map.beach.is_empty() and builder.map.marina.is_empty():
		return
	var s := SeasideBuilder.new()
	s._run(builder)


func _run(builder: IslandBuilder) -> void:
	b = builder
	map = builder.map
	_rng.seed = L.SEED + 107
	node.name = "PlageMarina"
	b.root.add_child(node)
	if map.beach.has("promenade"):
		_build_promenade()
	for i in map.beach.get("towers", []).size():
		_build_tower(map.beach["towers"][i], TOWER_COLORS[i % TOWER_COLORS.size()])
	for bar: Dictionary in map.beach.get("paillotes", []):
		_build_paillote(bar)
	if map.beach.has("rental"):
		_build_rental(map.beach["rental"])
	if not map.marina.is_empty():
		_build_quay()
		for pontoon: Dictionary in map.marina["pontoons"]:
			_build_pontoon(pontoon)
		for boat: Dictionary in map.marina["boats"]:
			_build_boat(boat)
		_build_office(map.marina["office"])
		_build_mafia(map.marina["mafia"])
		for ladder: Dictionary in map.ladders:
			if ladder.get("site") == &"marina" or ladder.get("site") == &"mafia":
				DocksBuilder.ladder_mesh(_kit(ladder["position"], "small"), ladder, STEEL)
	for prefix: String in _bodies:
		for chunk: Vector2i in _bodies[prefix]:
			(_bodies[prefix][chunk] as StaticBody3D).set_meta(&"shapes", _shapes)
	_commit()


func _kit(at: Vector3, part := "mid") -> MeshKit:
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
			instance.name = "Mer_%s_%d_%d" % [part, chunk.x, chunk.y]
			var glow := part == "glow"
			instance.mesh = (_kits[chunk][part] as MeshKit).commit(
					MeshKit.vertex_color_material(0.4, true) if glow else MeshKit.vertex_color_material(0.8))
			match part:
				"big", "glow":
					instance.visibility_range_end = VIS_BIG
				"small":
					instance.visibility_range_end = VIS_SMALL
				_:
					instance.visibility_range_end = VIS_MID
			if part == "small" or glow:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if glow:
				instance.add_to_group(IslandBuilder.STREET_LIGHTS)
			node.add_child(instance)


func _body(at: Vector3, surface: int) -> StaticBody3D:
	var prefix := "Mer_collisions_%d" % surface
	if not _bodies.has(prefix):
		_bodies[prefix] = {}
	return b.chunk_body(_bodies[prefix], prefix, b._chunk_of(at), surface)


func _collide_box(size: Vector3, xform: Transform3D, surface := Surfaces.Type.CONCRETE) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(_body(xform.origin, surface).get_rid(), shape.get_rid(), xform)


func _collide_convex(points: PackedVector3Array, at: Vector3, surface := Surfaces.Type.CONCRETE) -> void:
	var local := PackedVector3Array()
	for p in points:
		local.append(p - at)
	var shape := ConvexPolygonShape3D.new()
	shape.points = local
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(_body(at, surface).get_rid(), shape.get_rid(), Transform3D(Basis.IDENTITY, at))


func _label(text: String, height: float, at: Transform3D, color: Color, outline: Color, reach := VIS_LABEL) -> Label3D:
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
	return label


## Boîte dans un repère local (`xf` : position et cap de l'objet).
static func _box(kit: MeshKit, xf: Transform3D, size: Vector3, center: Vector3, color: Color) -> void:
	kit.add_box(size, Transform3D(xf.basis, xf * center), color)


# --- Plage --------------------------------------------------------------------------

## Promenade de bois : un caisson par tronçon (planches en travers, bordures),
## posé sur le sable ; collision en bois.
func _build_promenade() -> void:
	var points: PackedVector3Array = map.beach["promenade"]
	var half := Seaside.PROMENADE_WIDTH * 0.5
	for i in range(1, points.size()):
		var a := points[i - 1]
		var c := points[i]
		var mid := (a + c) * 0.5
		var dir := c - a
		var length := dir.length()
		var z := dir / length
		var x := Vector3.UP.cross(z).normalized()
		var y := z.cross(x)
		var basis := Basis(x, y, z)
		var kit := _kit(mid)
		var thick := 0.45
		kit.add_box(Vector3(Seaside.PROMENADE_WIDTH, thick, length + 0.05), Transform3D(basis, mid - y * thick * 0.5), WOOD)
		# Joints des planches et bordures plus sombres.
		var t := 0.75
		while t < length:
			var p := a + z * t + y * 0.005
			kit.add_quad(p - x * (half - 0.25) - z * 0.04, p + x * (half - 0.25) - z * 0.04,
					p + x * (half - 0.25) + z * 0.04, p - x * (half - 0.25) + z * 0.04, WOOD_DARK)
			t += 1.5
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.25, 0.08, length + 0.05), Transform3D(basis, mid + x * side * (half - 0.12) + y * 0.04), WOOD_DARK)
		_collide_box(Vector3(Seaside.PROMENADE_WIDTH, thick, length + 0.1), Transform3D(basis, mid - y * thick * 0.5), Surfaces.Type.WOOD)


## Poste de maître-nageur (−Z vers la mer) : cabane de couleur sur pilotis,
## rampe à l'arrière, drapeau, bouée.
func _build_tower(tower: Dictionary, color: Color) -> void:
	var at: Vector3 = tower["position"]
	var xf := Transform3D(Basis(Vector3.UP, tower["yaw"]), at)
	var kit := _kit(at)
	var floor_y := 2.3
	for lx: float in [-1.1, 1.1]:
		for lz: float in [-1.1, 1.1]:
			_box(kit, xf, Vector3(0.16, floor_y + 0.4, 0.16), Vector3(lx, (floor_y - 0.4) * 0.5, lz), WHITE)
			_collide_box(Vector3(0.2, floor_y, 0.2), Transform3D(xf.basis, xf * Vector3(lx, floor_y * 0.5 - 0.2, lz)), Surfaces.Type.WOOD)
		# Croix de contreventement.
		DocksBuilder.beam(kit, xf * Vector3(lx, 0.0, -1.1), xf * Vector3(lx, floor_y - 0.2, 1.1), 0.08, WHITE)
	# Plancher : la cabane à l'arrière, la vigie devant (garde-corps), la
	# rampe arrive sur le côté de la vigie.
	_box(kit, xf, Vector3(2.8, 0.15, 3.4), Vector3(0, floor_y, -0.3), WOOD)
	_collide_box(Vector3(2.8, 0.25, 3.4), Transform3D(xf.basis, xf * Vector3(0, floor_y - 0.05, -0.3)), Surfaces.Type.WOOD)
	_box(kit, xf, Vector3(2.4, 1.9, 1.4), Vector3(0, floor_y + 1.0, 0.7), color)
	_collide_box(Vector3(2.4, 1.9, 1.4), Transform3D(xf.basis, xf * Vector3(0, floor_y + 1.0, 0.7)), Surfaces.Type.WOOD)
	_box(kit, xf, Vector3(0.9, 1.7, 0.05), Vector3(0.5, floor_y + 0.9, -0.02), color.darkened(0.3))
	_box(kit, xf, Vector3(0.8, 0.6, 0.05), Vector3(-0.6, floor_y + 1.35, -0.02), GLASS)
	for side: float in [-1.0, 1.0]:
		_box(kit, xf, Vector3(0.05, 0.6, 0.8), Vector3(side * 1.22, floor_y + 1.35, 0.7), GLASS)
	# Toit en pente, qui déborde au-dessus de la vigie.
	var roof := Transform3D(xf.basis * Basis(Vector3.RIGHT, -0.15), xf * Vector3(0, floor_y + 2.15, -0.2))
	kit.add_box(Vector3(3.0, 0.12, 3.2), roof, WHITE)
	for side: float in [-1.0, 1.0]:
		_box(kit, xf, Vector3(0.08, 1.9, 0.08), Vector3(side * 1.3, floor_y + 1.0, -1.9), WHITE)
	# Garde-corps de la vigie (devant et côté gauche ; la rampe à droite).
	_box(kit, xf, Vector3(2.8, 0.06, 0.06), Vector3(0, floor_y + 0.9, -1.98), WHITE)
	_box(kit, xf, Vector3(0.06, 0.06, 2.0), Vector3(-1.38, floor_y + 0.9, -1.0), WHITE)
	for gx: float in [-0.45, 0.45]:
		_box(kit, xf, Vector3(0.06, 0.9, 0.06), Vector3(gx, floor_y + 0.45, -1.98), WHITE)
	# Rampe sur le côté droit, de la vigie au sable.
	var top := xf * Vector3(1.4, floor_y + 0.05, -1.0)
	var foot := xf * Vector3(5.6, 0.05, -1.0)
	var dir := (foot - top).normalized()
	var rx := Vector3.UP.cross(dir).normalized()
	var basis := Basis(rx, dir.cross(rx), dir)
	var length := top.distance_to(foot)
	kit.add_box(Vector3(1.0, 0.1, length), Transform3D(basis, (top + foot) * 0.5), WOOD)
	for side: float in [-0.5, 0.5]:
		DocksBuilder.beam(kit, top + rx * side + Vector3.UP * 0.9, foot + rx * side + Vector3.UP * 0.9, 0.05, WHITE)
	_collide_box(Vector3(1.0, 0.25, length + 0.4), Transform3D(basis, (top + foot) * 0.5 - basis.y * 0.08), Surfaces.Type.WOOD)
	# Mât et drapeau (rouge et jaune : baignade surveillée), bouée orange.
	var small := _kit(at, "small")
	var mast := xf * Vector3(1.3, 0.0, -1.9)
	small.add_cylinder(0.04, 0.04, 6.0, 5, Transform3D(Basis.IDENTITY, mast + Vector3(0, 3.0, 0)), WHITE)
	small.add_quad(mast + Vector3(0, 5.9, 0), mast + xf.basis * Vector3(0.9, 5.9, 0), mast + xf.basis * Vector3(0.9, 5.3, 0),
			mast + Vector3(0, 5.3, 0), RED)
	small.add_quad(mast + Vector3(0, 5.3, 0), mast + xf.basis * Vector3(0.9, 5.3, 0), mast + xf.basis * Vector3(0.9, 4.7, 0),
			mast + Vector3(0, 4.7, 0), YELLOW)
	small.add_cylinder(0.32, 0.32, 0.12, 8, Transform3D(xf.basis * Basis(Vector3.RIGHT, PI * 0.5), xf * Vector3(-1.25, floor_y + 1.2, 0.3)),
			Color(1.0, 0.45, 0.05))


## Paillote (−Z vers la promenade) : poteaux, toit de paille en pyramide, comptoir,
## étagère à bouteilles, tabourets bas et deux tables basses.
func _build_paillote(bar: Dictionary) -> void:
	var at: Vector3 = bar["position"]
	var xf := Transform3D(Basis(Vector3.UP, bar["yaw"]), at)
	var kit := _kit(at)
	var small := _kit(at, "small")
	for px: float in [-2.6, 2.6]:
		for pz: float in [-2.6, 2.6]:
			_box(kit, xf, Vector3(0.18, 2.8, 0.18), Vector3(px, 1.3, pz), WOOD_DARK)
			_collide_box(Vector3(0.2, 2.6, 0.2), Transform3D(xf.basis, xf * Vector3(px, 1.3, pz)), Surfaces.Type.WOOD)
	# Toit : quatre pans de paille et une frange.
	var apex := xf * Vector3(0, 4.6, 0)
	var corners: Array[Vector3] = [xf * Vector3(-3.5, 2.5, -3.5), xf * Vector3(3.5, 2.5, -3.5), xf * Vector3(3.5, 2.5, 3.5), xf * Vector3(-3.5, 2.5, 3.5)]
	for i in 4:
		var c0 := corners[i]
		var c1 := corners[(i + 1) % 4]
		kit.add_triangle(apex, c0, c1, STRAW)
		kit.add_triangle(apex, c1, c0, STRAW.darkened(0.35))
		DocksBuilder.beam(kit, c0, c1, 0.25, STRAW.darkened(0.15))
	kit.add_cylinder(0.25, 0.0, 0.6, 5, Transform3D(Basis.IDENTITY, apex + Vector3.UP * 0.25), STRAW.darkened(0.2))
	# Comptoir (côté promenade), dessus plus clair ; étagère au fond.
	_box(kit, xf, Vector3(4.0, 0.95, 0.6), Vector3(0, 0.48, -1.5), WOOD)
	_box(kit, xf, Vector3(4.2, 0.08, 0.8), Vector3(0, 0.99, -1.5), WOOD.lightened(0.2))
	_collide_box(Vector3(4.0, 1.0, 0.6), Transform3D(xf.basis, xf * Vector3(0, 0.5, -1.5)), Surfaces.Type.WOOD)
	_box(kit, xf, Vector3(3.0, 1.8, 0.4), Vector3(0, 0.9, 1.6), WOOD_DARK)
	_collide_box(Vector3(3.0, 1.8, 0.4), Transform3D(xf.basis, xf * Vector3(0, 0.9, 1.6)), Surfaces.Type.WOOD)
	for row in 2:
		for i in 9:
			var color: Color = BOTTLES[(i + row * 3) % BOTTLES.size()]
			_box(small, xf, Vector3(0.1, 0.32, 0.1), Vector3(-1.2 + i * 0.3, 1.0 + row * 0.55, 1.33), color)
	# Tabourets et tables basses (assis à la hauteur d'un banc).
	for seat: Vector3 in Seaside.bar_seats():
		small.add_cylinder(0.22, 0.2, 0.42, 6, Transform3D(xf.basis, xf * Vector3(seat.x, 0.21, seat.z)), WOOD_DARK)
	for table: Vector2 in Seaside.bar_tables():
		small.add_cylinder(0.08, 0.08, 0.5, 5, Transform3D(xf.basis, xf * Vector3(table.x, 0.25, table.y)), WOOD_DARK)
		small.add_cylinder(0.5, 0.5, 0.06, 8, Transform3D(xf.basis, xf * Vector3(table.x, 0.53, table.y)), WOOD)
		# Un parasol de paille au-dessus.
		small.add_cylinder(0.04, 0.04, 2.2, 4, Transform3D(xf.basis, xf * Vector3(table.x, 1.1, table.y)), WOOD_DARK)
		small.add_cylinder(1.3, 0.05, 0.5, 8, Transform3D(xf.basis, xf * Vector3(table.x, 2.3, table.y)), STRAW)
	# L'enseigne, sur le pan côté promenade.
	_label(bar["name"], 0.55, Transform3D(xf.basis * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.5), xf * Vector3(0, 3.0, -3.0)),
			Color(1.0, 0.9, 0.3), Color(0.35, 0.12, 0.05), 120.0)


## Location de jet-skis (−Z vers la mer) : comptoir, parasol rayé, panneau
## avec le prix (côté promenade), gilets de sauvetage sur un portant.
func _build_rental(rental: Dictionary) -> void:
	var at: Vector3 = rental["position"]
	var xf := Transform3D(Basis(Vector3.UP, rental["yaw"]), at)
	var kit := _kit(at)
	var small := _kit(at, "small")
	_box(kit, xf, Vector3(2.6, 1.0, 0.6), Vector3(0, 0.5, -0.6), WHITE)
	_box(kit, xf, Vector3(2.62, 0.35, 0.02), Vector3(0, 0.55, -0.29), Color(0.98, 0.45, 0.65))
	_box(kit, xf, Vector3(2.8, 0.08, 0.8), Vector3(0, 1.02, -0.6), WOOD.lightened(0.2))
	_collide_box(Vector3(2.6, 1.05, 0.6), Transform3D(xf.basis, xf * Vector3(0, 0.52, -0.6)), Surfaces.Type.WOOD)
	# Parasol au-dessus du loueur.
	small.add_cylinder(0.05, 0.05, 2.6, 5, Transform3D(xf.basis, xf * Vector3(0.9, 1.3, -1.5)), WHITE)
	for k in 8:
		var a0 := TAU * k / 8.0
		var a1 := TAU * (k + 1) / 8.0
		var top := xf * Vector3(0.9, 2.95, -1.5)
		small.add_triangle(top, xf * Vector3(0.9 + cos(a1) * 1.9, 2.45, -1.5 + sin(a1) * 1.9),
				xf * Vector3(0.9 + cos(a0) * 1.9, 2.45, -1.5 + sin(a0) * 1.9), RED if k % 2 == 0 else WHITE)
		small.add_triangle(top, xf * Vector3(0.9 + cos(a0) * 1.9, 2.45, -1.5 + sin(a0) * 1.9),
				xf * Vector3(0.9 + cos(a1) * 1.9, 2.45, -1.5 + sin(a1) * 1.9), (RED if k % 2 == 0 else WHITE).darkened(0.3))
	# Panneau sur deux poteaux, lisible de la promenade.
	for px: float in [-1.0, 1.0]:
		_box(kit, xf, Vector3(0.1, 2.6, 0.1), Vector3(px * 1.4, 1.3, 0.1), WOOD_DARK)
	_box(kit, xf, Vector3(3.0, 0.7, 0.06), Vector3(0, 2.3, 0.1), Color(0.1, 0.45, 0.7))
	_label("LOCATION JET-SKI · %d $" % int(rental["price"]), 0.32, Transform3D(xf.basis, xf * Vector3(0, 2.3, 0.15)),
			WHITE, NAVY, 120.0)
	# Gilets de sauvetage sur un portant.
	_box(small, xf, Vector3(1.4, 0.05, 0.05), Vector3(-1.9, 1.4, -1.0), STEEL)
	for k in 4:
		_box(small, xf, Vector3(0.3, 0.45, 0.12), Vector3(-2.4 + k * 0.33, 1.1, -1.0), Color(1.0, 0.45, 0.05))
	for px: float in [-2.55, -1.25]:
		_box(small, xf, Vector3(0.05, 1.4, 0.05), Vector3(px, 0.7, -1.0), STEEL)


# --- Marina -----------------------------------------------------------------------

## Le quai : une dalle qui couvre la pente du terrain jusqu'à l'eau, son mur,
## des défenses et les bittes d'amarrage.
func _build_quay() -> void:
	var level: float = map.marina["level"]
	var edge: float = L.MARINA_QUAY_X + Seaside.QUAY_EDGE
	var x0: float = L.MARINA_QUAY_X - 4.0
	var z_range: Vector2 = L.MARINA_QUAY_Z
	var top := level + 0.05
	var z0 := z_range.x - 2.0
	var z1 := z_range.y + 2.0
	var center := Vector3((x0 + edge) * 0.5, top, (z0 + z1) * 0.5)
	var kit := _kit(center)
	var bottom := Seaside.MARINA_WATER_DEPTH - 0.5
	kit.add_box(Vector3(edge - x0, top - bottom, z1 - z0), Transform3D(Basis.IDENTITY, Vector3((x0 + edge) * 0.5, (top + bottom) * 0.5, (z0 + z1) * 0.5)), CONCRETE)
	DocksBuilder.flat(kit, edge - 0.45, z0, edge - 0.1, z1, top + 0.01, WHITE)
	_collide_box(Vector3(edge - x0, top - bottom, z1 - z0), Transform3D(Basis.IDENTITY, Vector3((x0 + edge) * 0.5, (top + bottom) * 0.5, (z0 + z1) * 0.5)))
	var small := _kit(center, "small")
	var z := z0 + 4.0
	while z < z1:
		small.add_box(Vector3(0.3, 1.4, 0.8), Transform3D(Basis.IDENTITY, Vector3(edge + 0.15, level - 0.6, z)), DARK)
		z += 10.0
	for p: Vector3 in map.marina["bollards"]:
		small.add_cylinder(0.18, 0.14, 0.45, 8, Transform3D(Basis.IDENTITY, Vector3(p.x, top + 0.22, p.z)), DARK)
		small.add_cylinder(0.24, 0.24, 0.08, 8, Transform3D(Basis.IDENTITY, Vector3(p.x, top + 0.48, p.z)), DARK)


## Ponton flottant : platelage sur flotteurs, catways, taquets, bornes
## lumineuses, et la passerelle qui descend du quai.
func _build_pontoon(pontoon: Dictionary) -> void:
	var pz: float = pontoon["z"]
	var x0: float = pontoon["from"]
	var x1: float = pontoon["to"]
	var deck := Seaside.PONTOON_DECK
	var w := Seaside.PONTOON_WIDTH
	var mid := Vector3((x0 + x1) * 0.5, deck, pz)
	var kit := _kit(mid)
	var small := _kit(mid, "small")
	var glow := _kit(mid, "glow")
	kit.add_box(Vector3(x1 - x0, 0.3, w), Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, deck - 0.15, pz)), DECK_GREY)
	_collide_box(Vector3(x1 - x0, 0.4, w), Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, deck - 0.2, pz)), Surfaces.Type.WOOD)
	var x := x0 + 1.0
	while x < x1:
		DocksBuilder.flat(kit, x - 0.03, pz - w * 0.5 + 0.1, x + 0.03, pz + w * 0.5 - 0.1, deck + 0.005, DECK_GREY.darkened(0.3))
		x += 1.2
	x = x0 + 3.0
	while x < x1:
		kit.add_box(Vector3(2.4, 0.5, w - 0.4), Transform3D(Basis.IDENTITY, Vector3(x, deck - 0.5, pz)), DARK)
		x += 6.0
	for side: float in pontoon["sides"]:
		for cx: float in pontoon["catways"]:
			var cz := pz + side * (w * 0.5 + Seaside.CATWAY_LENGTH * 0.5)
			kit.add_box(Vector3(Seaside.CATWAY_WIDTH, 0.25, Seaside.CATWAY_LENGTH), Transform3D(Basis.IDENTITY, Vector3(cx, deck - 0.15, cz)), DECK_GREY)
			_collide_box(Vector3(Seaside.CATWAY_WIDTH, 0.3, Seaside.CATWAY_LENGTH), Transform3D(Basis.IDENTITY, Vector3(cx, deck - 0.17, cz)), Surfaces.Type.WOOD)
			small.add_box(Vector3(0.3, 0.1, 0.12), Transform3D(Basis.IDENTITY, Vector3(cx, deck + 0.05, pz + side * (w * 0.5 - 0.15))), STEEL)
			small.add_box(Vector3(0.3, 0.1, 0.12), Transform3D(Basis.IDENTITY, Vector3(cx, deck - 0.0, cz + side * (Seaside.CATWAY_LENGTH * 0.5 - 0.3))), STEEL)
	# Bornes lumineuses tous les 18 m, sur les deux bords en quinconce.
	x = x0 + 6.0
	var flip := 1.0
	while x < x1 - 1.0:
		var post := Vector3(x, deck, pz + flip * (w * 0.5 - 0.2))
		small.add_box(Vector3(0.22, 0.8, 0.22), Transform3D(Basis.IDENTITY, post + Vector3(0, 0.4, 0)), WHITE)
		glow.add_box(Vector3(0.24, 0.12, 0.24), Transform3D(Basis.IDENTITY, post + Vector3(0, 0.72, 0)), LAMP)
		flip = -flip
		x += 18.0
	# Passerelle du quai au ponton : rampe à garde-corps.
	var ends: Array = pontoon["gangway"]
	var low: Vector3 = ends[1]
	var high: Vector3 = ends[0]
	high.y += 0.05
	var dir := (low - high).normalized()
	var rx := Vector3.UP.cross(dir).normalized()
	var basis := Basis(rx, dir.cross(rx), dir)
	var length := low.distance_to(high)
	var center := (low + high) * 0.5
	kit.add_box(Vector3(1.6, 0.12, length), Transform3D(basis, center), STEEL)
	for side: float in [-1.0, 1.0]:
		var off := rx * side * 0.8
		DocksBuilder.beam(kit, high + off + Vector3.UP, low + off + Vector3.UP, 0.06, WHITE)
		for t: float in [0.0, 0.33, 0.66, 1.0]:
			var p := high.lerp(low, t) + off
			DocksBuilder.beam(kit, p, p + Vector3.UP, 0.05, WHITE)
	_collide_box(Vector3(1.6, 0.3, length + 0.6), Transform3D(basis, center - basis.y * 0.1), Surfaces.Type.CONCRETE)


## Un bateau amarré (proue vers −Z local, flottant à y = 0). Pas ceux qu'on
## pilote (Seaside.DRIVABLE) : Moorings les pose.
func _build_boat(boat: Dictionary) -> void:
	var at: Vector3 = boat["position"]
	var size: Vector3 = boat["size"]
	var kind: StringName = boat["kind"]
	if Seaside.DRIVABLE.has(kind):
		return
	var xf := Transform3D(Basis(Vector3.UP, boat["yaw"]), at)
	var big := kind == &"yacht"
	var kit := _kit(at, "big" if big else "mid")
	var small := _kit(at, "small")
	var glow := _kit(at, "glow")
	var length := size.x
	var beam_w := size.y * 0.5
	var deck := size.z
	var stripe: Color = boat["stripe"]
	var hull := WHITE if kind != &"voilier" or stripe.v > 0.5 else NAVY
	# Coque : de la poupe (large) à l'étrave (pointue, relevée).
	var stations := [[-length * 0.5, beam_w * 0.08, beam_w * 0.02, deck * 0.7], [-length * 0.2, beam_w * 0.85, beam_w * 0.45, -0.5],
			[length * 0.5, beam_w, beam_w * 0.7, -0.4]]
	for i in range(1, stations.size()):
		var s0: Array = stations[i - 1]
		var s1: Array = stations[i]
		kit.add_hexahedron(_section(xf, s0[0], s1[0], s0[2], s1[2], s0[1], s1[1], s0[3], s1[3], deck), hull)
		# Liston de couleur sous le pont.
		for side: float in [-1.0, 1.0]:
			DocksBuilder.beam(kit, xf * Vector3(side * (float(s0[1]) + 0.03), deck - 0.25, s0[0]),
					xf * Vector3(side * (float(s1[1]) + 0.03), deck - 0.25, s1[0]), 0.16, stripe)
	var deck_color := TEAK if big or kind == &"voilier" else WHITE.darkened(0.05)
	kit.add_quad(xf * Vector3(-beam_w * 0.08, deck + 0.01, -length * 0.5), xf * Vector3(beam_w * 0.08, deck + 0.01, -length * 0.5),
			xf * Vector3(beam_w * 0.85, deck + 0.01, -length * 0.2), xf * Vector3(-beam_w * 0.85, deck + 0.01, -length * 0.2), deck_color)
	kit.add_quad(xf * Vector3(-beam_w * 0.85, deck + 0.01, -length * 0.2), xf * Vector3(beam_w * 0.85, deck + 0.01, -length * 0.2),
			xf * Vector3(beam_w, deck + 0.01, length * 0.5), xf * Vector3(-beam_w, deck + 0.01, length * 0.5), deck_color)
	_collide_box(Vector3(size.y * 0.85, deck + 0.5, length * 0.75), Transform3D(xf.basis, xf * Vector3(0, (deck - 0.5) * 0.5, length * 0.1)), Surfaces.Type.WOOD)
	match kind:
		&"hors_bord":
			_box(kit, xf, Vector3(0.8, 0.8, 0.6), Vector3(0, deck + 0.4, 0.0), WHITE)
			kit.add_box(Vector3(0.9, 0.45, 0.04), Transform3D(xf.basis * Basis(Vector3.RIGHT, -0.5), xf * Vector3(0, deck + 0.95, -0.35)), GLASS)
			_box(kit, xf, Vector3(1.7, 0.45, 0.7), Vector3(0, deck + 0.22, 1.6), stripe.lightened(0.3))
			_box(kit, xf, Vector3(0.45, 1.0, 0.45), Vector3(0, deck - 0.1, length * 0.5 + 0.2), DARK)
		&"vedette":
			_box(kit, xf, Vector3(size.y - 0.8, 1.2, 3.4), Vector3(0, deck + 0.6, -0.4), WHITE)
			_box(kit, xf, Vector3(size.y - 0.78, 0.45, 3.0), Vector3(0, deck + 0.8, -0.4), GLASS)
			_box(kit, xf, Vector3(size.y - 1.2, 0.08, 1.8), Vector3(0, deck + 1.9, 0.6), WHITE)
			for side: float in [-1.0, 1.0]:
				_box(small, xf, Vector3(0.05, 0.7, 0.05), Vector3(side * (size.y * 0.5 - 0.65), deck + 1.55, 0.6), STEEL)
			_box(kit, xf, Vector3(0.6, 0.6, 0.06), Vector3(0, deck + 1.55, -1.2), WHITE)
			_collide_box(Vector3(size.y - 0.8, 1.2, 3.4), Transform3D(xf.basis, xf * Vector3(0, deck + 0.6, -0.4)), Surfaces.Type.WOOD)
			glow.add_box(Vector3(size.y - 0.76, 0.12, 0.6), Transform3D(xf.basis, xf * Vector3(0, deck + 0.8, 0.9)), LAMP)
		&"voilier":
			_box(kit, xf, Vector3(size.y - 1.0, 0.55, 3.6), Vector3(0, deck + 0.27, -0.2), WHITE)
			_box(kit, xf, Vector3(size.y - 0.98, 0.18, 3.0), Vector3(0, deck + 0.35, -0.2), GLASS)
			var mast := xf * Vector3(0, deck, -1.6)
			kit.add_cylinder(0.09, 0.06, 13.0, 5, Transform3D(xf.basis, mast + Vector3.UP * 6.5), STEEL)
			DocksBuilder.beam(kit, mast + Vector3.UP * 12.9, xf * Vector3(0, deck + 0.1, -length * 0.5 + 0.2), 0.03, STEEL)
			DocksBuilder.beam(kit, mast + Vector3.UP * 12.9, xf * Vector3(0, deck + 0.3, length * 0.5 - 0.3), 0.03, STEEL)
			var boom_end := xf * Vector3(0, deck + 1.5, 2.8)
			DocksBuilder.beam(kit, mast + Vector3.UP * 1.5, boom_end, 0.1, STEEL)
			DocksBuilder.beam(kit, mast + Vector3.UP * 1.72, boom_end + Vector3.UP * 0.18, 0.32, stripe if stripe.v < 0.5 else NAVY)
			glow.add_box(Vector3(0.15, 0.15, 0.15), Transform3D(xf.basis, mast + Vector3.UP * 13.1), LAMP)
		&"yacht":
			_box(kit, xf, Vector3(size.y - 0.8, 1.9, length * 0.5), Vector3(0, deck + 0.95, -0.4), WHITE)
			_box(kit, xf, Vector3(size.y - 0.78, 0.7, length * 0.46), Vector3(0, deck + 1.1, -0.4), GLASS)
			_box(kit, xf, Vector3(size.y - 1.6, 1.4, length * 0.3), Vector3(0, deck + 2.6, 0.2), WHITE)
			_box(kit, xf, Vector3(size.y - 1.58, 0.5, length * 0.26), Vector3(0, deck + 2.7, 0.2), GLASS)
			_box(kit, xf, Vector3(size.y - 1.4, 0.1, length * 0.36), Vector3(0, deck + 3.35, 0.8), WHITE)
			# Arceau radar et plateforme de bain.
			for side: float in [-1.0, 1.0]:
				DocksBuilder.beam(kit, xf * Vector3(side * 1.4, deck + 3.3, 1.8), xf * Vector3(side * 0.9, deck + 4.6, 2.4), 0.15, WHITE)
			_box(kit, xf, Vector3(2.0, 0.15, 0.3), Vector3(0, deck + 4.65, 2.4), WHITE)
			_box(kit, xf, Vector3(size.y * 0.9, 0.15, 1.2), Vector3(0, 0.35, length * 0.5 + 0.55), TEAK)
			_collide_box(Vector3(size.y - 0.8, 3.3, length * 0.5), Transform3D(xf.basis, xf * Vector3(0, deck + 1.65, -0.4)), Surfaces.Type.WOOD)
			for side: float in [-1.0, 1.0]:
				glow.add_box(Vector3(0.04, 0.3, length * 0.4), Transform3D(xf.basis, xf * Vector3(side * (size.y * 0.5 - 0.37), deck + 1.1, -0.4)), LAMP)
			if not String(boat["name"]).is_empty():
				_label(boat["name"], 0.45, Transform3D(xf.basis, xf * Vector3(0, deck - 0.45, length * 0.5 + 0.02)), NAVY, WHITE, 90.0)


## Tranche de coque entre deux couples (z0 → z1) : demi-largeurs en bas (b)
## et au pont (t), fond à y0 / y1, pont à `deck`.
static func _section(xf: Transform3D, z0: float, z1: float, b0: float, b1: float, t0: float, t1: float,
		y0: float, y1: float, deck: float) -> Array[Vector3]:
	return [xf * Vector3(-b0, y0, z0), xf * Vector3(b0, y0, z0), xf * Vector3(-t0, deck, z0), xf * Vector3(t0, deck, z0),
			xf * Vector3(-b1, y1, z1), xf * Vector3(b1, y1, z1), xf * Vector3(-t1, deck, z1), xf * Vector3(t1, deck, z1)]


## Capitainerie : bâtiment blanc à liseré bleu, vigie vitrée, mât et pavillon.
func _build_office(office: Dictionary) -> void:
	var at: Vector3 = office["position"]
	var size: Vector3 = office["size"]
	var xf := Transform3D(Basis(Vector3.UP, office["yaw"]), at)
	var kit := _kit(at, "big")
	var glow := _kit(at, "glow")
	_box(kit, xf, size, Vector3(0, size.y * 0.5, 0), WHITE)
	_box(kit, xf, Vector3(size.x + 0.3, 0.35, size.z + 0.3), Vector3(0, size.y + 0.17, 0), NAVY)
	_box(kit, xf, Vector3(size.x + 0.02, 0.25, size.z + 0.02), Vector3(0, 3.0, 0), NAVY)
	_collide_box(size, Transform3D(xf.basis, xf * Vector3(0, size.y * 0.5, 0)))
	# Fenêtres sur les quatre faces (allumées la nuit).
	for floor_i in 2:
		var y := 1.6 + floor_i * 2.9
		for i in 4:
			var x := -size.x * 0.5 + 1.6 + i * (size.x - 3.2) / 3.0
			for side: float in [-1.0, 1.0]:
				_box(kit, xf, Vector3(1.2, 1.1, 0.04), Vector3(x, y, side * (size.z * 0.5 + 0.01)), GLASS)
				glow.add_box(Vector3(1.0, 0.9, 0.02), Transform3D(xf.basis, xf * Vector3(x, y, side * (size.z * 0.5 + 0.03))), LAMP.darkened(0.2))
		for side: float in [-1.0, 1.0]:
			_box(kit, xf, Vector3(0.04, 1.1, 1.4), Vector3(side * (size.x * 0.5 + 0.01), y, 0), GLASS)
	# Porte côté rue (ouest).
	_box(kit, xf, Vector3(0.05, 2.2, 1.6), Vector3(-size.x * 0.5 - 0.02, 1.1, 0), NAVY)
	# Vigie vitrée sur le toit, côté bassin.
	var tower := Vector3(size.x * 0.5 - 2.0, size.y, 0)
	_box(kit, xf, Vector3(3.2, 2.6, 3.2), tower + Vector3(0, 1.3, 0), WHITE)
	_box(kit, xf, Vector3(3.22, 1.4, 3.22), tower + Vector3(0, 1.6, 0), GLASS)
	_box(kit, xf, Vector3(3.8, 0.25, 3.8), tower + Vector3(0, 2.72, 0), NAVY)
	glow.add_box(Vector3(3.24, 0.3, 3.24), Transform3D(xf.basis, xf * (tower + Vector3(0, 1.4, 0))), LAMP)
	# Mât et pavillon de Puerto Ghetto.
	var mast := xf * Vector3(-size.x * 0.5 + 1.0, size.y, -size.z * 0.5 + 1.0)
	var small := _kit(at, "small")
	small.add_cylinder(0.06, 0.05, 7.0, 5, Transform3D(Basis.IDENTITY, mast + Vector3.UP * 3.5), WHITE)
	var flag := [Color(0.95, 0.4, 0.6), Color(0.2, 0.75, 0.8), Color(0.95, 0.4, 0.6)]
	for i in 3:
		var y0 := 6.9 - i * 0.35
		small.add_quad(mast + Vector3(0, y0, 0), mast + Vector3(1.5, y0, 0), mast + Vector3(1.5, y0 - 0.35, 0), mast + Vector3(0, y0 - 0.35, 0), flag[i])
		small.add_quad(mast + Vector3(1.5, y0, 0), mast + Vector3(0, y0, 0), mast + Vector3(0, y0 - 0.35, 0), mast + Vector3(1.5, y0 - 0.35, 0), flag[i])
	_label("CAPITAINERIE", 0.9, Transform3D(xf.basis * Basis(Vector3.UP, -PI * 0.5), xf * Vector3(-size.x * 0.5 - 0.05, 3.6, 0)), NAVY, WHITE, 220.0)
	_label("CAPITAINERIE", 0.9, Transform3D(xf.basis * Basis(Vector3.UP, PI * 0.5), xf * Vector3(size.x * 0.5 + 0.05, 3.6, 0)), NAVY, WHITE, 220.0)


## La Dolce Mafia : le yacht du parrain, au mouillage au large (proue vers −Z
## local). Trois ponts, vitres fumées, liston doré, hélistation à l'arrière.
## (Modèle procédural en attendant celui de Blender, avant l'acte 4.)
func _build_mafia(yacht: Dictionary) -> void:
	var at: Vector3 = yacht["position"]
	var length: float = yacht["length"]
	var w: float = yacht["beam"] * 0.5
	var xf := Transform3D(Basis(Vector3.UP, yacht["yaw"]), at)
	var kit := _kit(at, "big")
	var glow := _kit(at, "glow")
	var deck := Seaside.MAFIA_DECK
	var half := length * 0.5
	var stations := [[-half, w * 0.05, w * 0.02, deck * 0.9], [-half + 12.0, w * 0.9, w * 0.5, -1.8], [half, w, w * 0.8, -1.6]]
	var hull_points := PackedVector3Array()
	for i in range(1, stations.size()):
		var s0: Array = stations[i - 1]
		var s1: Array = stations[i]
		var section := _section(xf, s0[0], s1[0], s0[2], s1[2], s0[1], s1[1], s0[3], s1[3], deck)
		kit.add_hexahedron(section, NAVY.darkened(0.3))
		for p in section:
			hull_points.append(p)
		for side: float in [-1.0, 1.0]:
			DocksBuilder.beam(kit, xf * Vector3(side * (float(s0[1]) + 0.04), deck - 0.5, s0[0]),
					xf * Vector3(side * (float(s1[1]) + 0.04), deck - 0.5, s1[0]), 0.25, GOLD)
	_collide_convex(hull_points, at)
	kit.add_quad(xf * Vector3(-w * 0.05, deck + 0.01, -half), xf * Vector3(w * 0.05, deck + 0.01, -half),
			xf * Vector3(w * 0.9, deck + 0.01, -half + 12.0), xf * Vector3(-w * 0.9, deck + 0.01, -half + 12.0), TEAK)
	kit.add_quad(xf * Vector3(-w * 0.9, deck + 0.01, -half + 12.0), xf * Vector3(w * 0.9, deck + 0.01, -half + 12.0),
			xf * Vector3(w, deck + 0.01, half), xf * Vector3(-w, deck + 0.01, half), TEAK)
	# Superstructure : trois ponts de plus en plus courts, vitres fumées.
	var levels := [[length * 0.6, w * 2.0 - 1.2, -1.0], [length * 0.42, w * 2.0 - 2.4, 0.5], [length * 0.22, w * 2.0 - 3.6, 1.5]]
	var y := deck
	for spec: Array in levels:
		var l_len: float = spec[0]
		var l_w: float = spec[1]
		var l_z: float = spec[2]
		_box(kit, xf, Vector3(l_w, 2.6, l_len), Vector3(0, y + 1.3, l_z), WHITE)
		_box(kit, xf, Vector3(l_w + 0.02, 1.1, l_len - 1.0), Vector3(0, y + 1.45, l_z), GLASS)
		_box(kit, xf, Vector3(l_w + 0.6, 0.15, l_len + 1.0), Vector3(0, y + 2.68, l_z), WHITE)
		for side: float in [-1.0, 1.0]:
			glow.add_box(Vector3(0.04, 0.5, l_len - 2.0), Transform3D(xf.basis, xf * Vector3(side * (l_w * 0.5 + 0.03), y + 1.45, l_z)), LAMP)
		y += 2.75
	# Mât radar, hélistation à la poupe (l'hélico du parrain s'y pose, J7).
	_box(kit, xf, Vector3(0.4, 4.0, 0.4), Vector3(0, y + 2.0, 1.5), WHITE)
	_box(kit, xf, Vector3(3.0, 0.2, 0.3), Vector3(0, y + 3.6, 1.5), WHITE)
	glow.add_box(Vector3(0.3, 0.3, 0.3), Transform3D(xf.basis, xf * Vector3(0, y + 4.1, 1.5)), LAMP)
	var pad := xf * Vector3(0, deck, half - Seaside.MAFIA_PAD)
	var r := Helipads.YACHT_PAD_RADIUS
	kit.add_cylinder(r, r, 0.04, 16, Transform3D(xf.basis, pad), DARK.lightened(0.15))
	kit.add_cylinder(r - 0.5, r - 0.5, 0.05, 16, Transform3D(xf.basis, pad), DARK.lightened(0.15), true, GOLD)
	kit.add_cylinder(r - 0.8, r - 0.8, 0.06, 16, Transform3D(xf.basis, pad), DARK.lightened(0.15))
	for bar: Array in [[Vector3(0.35, 0.07, 2.4), Vector3(-0.7, 0, 0)], [Vector3(0.35, 0.07, 2.4), Vector3(0.7, 0, 0)], [Vector3(1.05, 0.07, 0.35), Vector3.ZERO]]:
		kit.add_box(bar[0], Transform3D(xf.basis, pad + xf.basis * (bar[1] as Vector3)), GOLD)
	# Le nom à la poupe et sur les flancs.
	_label(yacht["name"] + "\nPALERMO · PUERTO GHETTO", 1.0, Transform3D(xf.basis, xf * Vector3(0, deck - 1.4, half + 0.05)), GOLD, DARK, 400.0)
	for side: float in [-1.0, 1.0]:
		_label(yacht["name"], 1.4, Transform3D(xf.basis * Basis(Vector3.UP, side * PI * 0.5), xf * Vector3(side * (w * 0.92 + 0.08), deck - 1.3, -half + 14.0)),
				GOLD, DARK, 500.0)
