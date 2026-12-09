class_name DocksBuilder
extends RefCounted
## Maillages et collisions du port et de l'aérodrome (voir Docks), fusionnés par
## morceau de carte et par partie (MeshKit), comme WildsBuilder :
## - « gros » (grues, cargo, tour de contrôle) : visibles de loin, avec ombres ;
## - « parc » (dalle du quai, conteneurs, caisses, avions) : avec ombres ;
## - « petit » (bittes, chariot, balises, manche à air) : de près, sans ombres ;
## - « lueurs » (lampes, hublots, vitres de la tour) : allumées la nuit
##   (groupe STREET_LIGHTS).
## Le panneau de la liste d'export n'a pas de texte : ExportList l'écrit.

const L := preload("res://scripts/world/island/island_layout.gd")

const VIS_BIG := 1500.0
const VIS_YARD := 650.0
const VIS_SMALL := 180.0
const VIS_LABEL := 260.0

const CONCRETE := Color(0.42, 0.41, 0.38)
const QUAY_WALL := Color(0.3, 0.29, 0.27)
const YELLOW := Color(0.85, 0.65, 0.08)
const DARK := Color(0.08, 0.08, 0.09)
const RUBBER := Color(0.05, 0.05, 0.05)
const STEEL := Color(0.35, 0.36, 0.37)
const WHITE := Color(0.92, 0.92, 0.9)
const WOOD := Color(0.5, 0.36, 0.21)
const GLASS := Color(0.12, 0.18, 0.22)
const LAMP := Color(1.0, 0.85, 0.55)
const RED_LAMP := Color(1.0, 0.15, 0.1)
const CRANE_COLORS := [Color(0.78, 0.15, 0.08), Color(0.88, 0.62, 0.06)]
const HULL_LOW := Color(0.42, 0.08, 0.06)
const HULL_HIGH := Color(0.07, 0.11, 0.18)
const DECK := Color(0.28, 0.16, 0.11)
const PLANE_STRIPES := [Color(0.75, 0.1, 0.08), Color(0.1, 0.25, 0.6), Color(0.1, 0.45, 0.3), Color(0.85, 0.5, 0.05)]

var b: IslandBuilder
var map: IslandMap
var node := Node3D.new()
## Morceau → partie → MeshKit.
var _kits := {}
var _bodies := {}
var _shapes: Array[Shape3D] = []
var _rng := RandomNumberGenerator.new()


static func build(builder: IslandBuilder) -> void:
	if builder.map.port.is_empty() and builder.map.airfield.is_empty():
		return
	var d := DocksBuilder.new()
	d._run(builder)


func _run(builder: IslandBuilder) -> void:
	b = builder
	map = builder.map
	_rng.seed = L.SEED + 101
	node.name = "PortAerodrome"
	b.root.add_child(node)
	if not map.port.is_empty():
		_build_quay()
		_build_boxes()
		for i in map.port["cranes"].size():
			_build_crane(map.port["cranes"][i], CRANE_COLORS[i % CRANE_COLORS.size()])
		_build_ship(map.port["ship"])
		_build_gangway(map.port["gangway"])
		_build_forklift(map.port["forklift"])
		_build_export(map.port["export"], map.port["board"])
		if map.port.has("booth"):
			_build_booth()
		for ladder: Dictionary in map.ladders:
			if ladder.get("site") == &"port":
				ladder_mesh(_kit(ladder["position"], "small"), ladder, STEEL.lightened(0.2))
	if not map.airfield.is_empty():
		for plane: Dictionary in map.airfield["planes"]:
			if plane["kind"] == &"bimoteur":
				_build_twin(plane["position"], plane["yaw"])
			else:
				_build_light_plane(plane["position"], plane["yaw"])
		_build_tower(map.airfield["tower"])
		_build_windsock(map.airfield["windsock"])
		for p: Vector3 in map.airfield["lights"]:
			_runway_light(p)
	for prefix: String in _bodies:
		for chunk: Vector2i in _bodies[prefix]:
			(_bodies[prefix][chunk] as StaticBody3D).set_meta(&"shapes", _shapes)
	_commit()


func _kit(at: Vector3, part := "yard") -> MeshKit:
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
			instance.name = "Port_%s_%d_%d" % [part, chunk.x, chunk.y]
			var glow := part == "glow"
			instance.mesh = (_kits[chunk][part] as MeshKit).commit(
					MeshKit.vertex_color_material(0.4, true) if glow else MeshKit.vertex_color_material(0.8))
			match part:
				"big", "glow":
					instance.visibility_range_end = VIS_BIG
				"small":
					instance.visibility_range_end = VIS_SMALL
				_:
					instance.visibility_range_end = VIS_YARD
			if part == "small" or glow:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if glow:
				instance.add_to_group(IslandBuilder.STREET_LIGHTS)
			node.add_child(instance)


func _body(at: Vector3, surface: int) -> StaticBody3D:
	var prefix := "Port_collisions_%d" % surface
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


## Échelle de quai (J7) : deux montants contre le mur, des barreaux tous les
## 30 cm du pied au bord, et deux mains courantes qui dépassent du quai.
static func ladder_mesh(kit: MeshKit, ladder: Dictionary, color: Color) -> void:
	var top: Vector3 = ladder["position"]
	var out: Vector3 = ladder["out"]
	var bottom: float = ladder["bottom"]
	var side := Vector3.UP.cross(out).normalized()
	var face := top + out * 0.12
	for s: float in [-0.24, 0.24]:
		var rail := face + side * s
		beam(kit, Vector3(rail.x, bottom, rail.z), Vector3(rail.x, top.y + 0.85, rail.z), 0.05, color)
		# La main courante repart vers le quai pour qu'on s'y tienne en passant le bord.
		beam(kit, Vector3(rail.x, top.y + 0.85, rail.z), rail - out * 0.5 + Vector3.UP * 0.85, 0.05, color)
		beam(kit, rail - out * 0.5 + Vector3.UP * 0.85, rail - out * 0.5, 0.05, color)
	var y := bottom + 0.2
	while y < top.y - 0.1:
		beam(kit, face - side * 0.24 + Vector3.UP * (y - top.y), face + side * 0.24 + Vector3.UP * (y - top.y), 0.04, color)
		y += 0.3


## Poutre de section carrée `thick` de `a` à `c`.
static func beam(kit: MeshKit, a: Vector3, c: Vector3, thick: float, color: Color) -> void:
	var dir := c - a
	var length := dir.length()
	if length < 0.01:
		return
	var z := dir / length
	var x := Vector3.UP.cross(z)
	x = Vector3.RIGHT if x.length() < 0.01 else x.normalized()
	var y := z.cross(x)
	kit.add_box(Vector3(thick, thick, length), Transform3D(Basis(x, y, z), (a + c) * 0.5), color)


## Quadrilatère horizontal (vu de dessus), de (x0, z0) à (x1, z1), à l'altitude y.
static func flat(kit: MeshKit, x0: float, z0: float, x1: float, z1: float, y: float, color: Color) -> void:
	kit.add_quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), color)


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


# --- Quai --------------------------------------------------------------------------

## Dalle du terre-plein, mur du quai (avec son bord jaune et ses défenses),
## bittes d'amarrage et mâts d'éclairage.
func _build_quay() -> void:
	var level: float = map.port["level"]
	var x0: float = L.PORT_QUAY_X - 0.8
	var x1: float = L.PORT_QUAY_X + L.PORT_APRON - 0.5
	var z_range: Vector2 = L.PORT_QUAY_Z
	var top := level + 0.05
	# Dalle en tranches (une par morceau de carte traversé), un peu épaisse
	# pour que ses bords se voient là où le terrain descend.
	var z := z_range.x
	while z < z_range.y - 0.01:
		var z_end := minf(z + 40.0, z_range.y)
		var kit := _kit(Vector3(x0, level, (z + z_end) * 0.5))
		kit.add_box(Vector3(x1 - x0, 1.2, z_end - z), Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, top - 0.6, (z + z_end) * 0.5)), CONCRETE)
		# Bande jaune au bord du quai, joints de la dalle.
		flat(kit, x0 + 0.1, z, x0 + 0.5, z_end, top + 0.01, YELLOW)
		var joint := z + 10.0
		while joint < z_end:
			flat(kit, x0 + 0.6, joint - 0.05, x1, joint + 0.05, top + 0.008, CONCRETE.darkened(0.25))
			joint += 10.0
		# Mur du quai, jusqu'au fond.
		var wall := _kit(Vector3(x0, level, (z + z_end) * 0.5), "big")
		wall.add_box(Vector3(0.6, top - Docks.QUAY_DEPTH, z_end - z),
				Transform3D(Basis.IDENTITY, Vector3(x0 + 0.3, (top + Docks.QUAY_DEPTH) * 0.5, (z + z_end) * 0.5)), QUAY_WALL)
		z = z_end
	# Le bord du quai : le terrain y descend vers l'eau, la dalle le couvre.
	_collide_box(Vector3(5.0, 5.0, z_range.y - z_range.x), Transform3D(Basis.IDENTITY,
			Vector3(x0 + 2.5, top - 2.5, (z_range.x + z_range.y) * 0.5)))
	# Défenses en caoutchouc contre le mur.
	z = z_range.x + 6.0
	while z < z_range.y:
		var kit := _kit(Vector3(x0, level, z), "small")
		kit.add_box(Vector3(0.5, 2.2, 1.0), Transform3D(Basis.IDENTITY, Vector3(x0 - 0.2, level - 1.0, z)), RUBBER)
		z += 12.0
	for p: Vector3 in map.port["bollards"]:
		var kit := _kit(p, "small")
		kit.add_cylinder(0.22, 0.18, 0.55, 8, Transform3D(Basis.IDENTITY, Vector3(p.x, top + 0.27, p.z)), DARK)
		kit.add_cylinder(0.3, 0.3, 0.1, 8, Transform3D(Basis.IDENTITY, Vector3(p.x, top + 0.6, p.z)), DARK)
	for p: Vector3 in map.port["masts"]:
		_mast(Vector3(p.x, top, p.z))


func _mast(at: Vector3) -> void:
	var kit := _kit(at, "big")
	kit.add_cylinder(0.35, 0.18, 18.0, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 9.0, 0)), STEEL)
	kit.add_box(Vector3(2.6, 0.3, 1.0), Transform3D(Basis.IDENTITY, at + Vector3(0, 18.0, 0)), STEEL)
	var glow := _kit(at, "glow")
	for side: float in [-0.8, 0.0, 0.8]:
		glow.add_box(Vector3(0.6, 0.12, 0.8), Transform3D(Basis.IDENTITY, at + Vector3(side, 17.82, 0)), LAMP)
	_collide_box(Vector3(0.6, 18.0, 0.6), Transform3D(Basis.IDENTITY, at + Vector3(0, 9.0, 0)))


# --- Conteneurs et caisses ------------------------------------------------------

func _build_boxes() -> void:
	# Collisions : une boîte par pile (les conteneurs d'une pile sont alignés).
	var stacks := {}
	for box in map.boxes:
		if box.kind == &"conteneur":
			_container(box)
			var key := Vector2i(roundi(box.position.x * 10.0), roundi(box.position.z * 10.0))
			if stacks.has(key):
				var s: Array = stacks[key]
				s[1] = minf(s[1], box.position.y)
				s[2] = maxf(s[2], box.top())
			else:
				stacks[key] = [box, box.position.y, box.top()]
		else:
			_crate(box)
			_collide_box(box.size, box.transform(), Surfaces.Type.WOOD)
	for key: Vector2i in stacks:
		var s: Array = stacks[key]
		var box: IslandMap.Box = s[0]
		var size := Vector3(box.size.x, s[2] - s[1], box.size.z)
		_collide_box(size, Transform3D(Basis(Vector3.UP, box.yaw), Vector3(box.position.x, (s[1] + s[2]) * 0.5, box.position.z)),
				Surfaces.Type.CONCRETE)


## Un conteneur : la caisse, des nervures sur les flancs, les portes au bout.
func _container(box: IslandMap.Box) -> void:
	container_mesh(_kit(box.position), box.transform(), box.size, box.color)


static func container_mesh(kit: MeshKit, xform: Transform3D, size: Vector3, color: Color) -> void:
	kit.add_box(size, xform, color)
	var h := size * 0.5
	var rib := color.darkened(0.25)
	# Nervures : des bandes plus sombres, un peu en relief sur les flancs.
	var n := 9
	for i in n:
		var z := -h.z + size.z * (i + 0.5) / n
		for side: float in [-1.0, 1.0]:
			var x := side * (h.x + 0.02)
			var a := xform * Vector3(x, -h.y + 0.15, z - 0.3)
			var c := xform * Vector3(x, h.y - 0.15, z + 0.3)
			var lo := xform * Vector3(x, -h.y + 0.15, z + 0.3)
			var hi := xform * Vector3(x, h.y - 0.15, z - 0.3)
			if side > 0.0:
				kit.add_quad(a, lo, c, hi, rib)
			else:
				kit.add_quad(a, hi, c, lo, rib)
	# Portes (+Z local) : deux battants et leurs barres de fermeture.
	var door := color.darkened(0.15)
	kit.add_quad(xform * Vector3(-h.x + 0.08, -h.y + 0.1, h.z + 0.02), xform * Vector3(-h.x + 0.08, h.y - 0.1, h.z + 0.02),
			xform * Vector3(h.x - 0.08, h.y - 0.1, h.z + 0.02), xform * Vector3(h.x - 0.08, -h.y + 0.1, h.z + 0.02), door)
	for x: float in [-0.75, -0.35, 0.35, 0.75]:
		kit.add_box(Vector3(0.05, size.y - 0.3, 0.05), Transform3D(xform.basis, xform * Vector3(x, 0.0, h.z + 0.05)), STEEL)


func _crate(box: IslandMap.Box) -> void:
	var kit := _kit(box.position)
	var xform := box.transform()
	kit.add_box(box.size, xform, box.color)
	var h := box.size * 0.5
	var slat := box.color.darkened(0.3)
	# Planches en croix sur deux faces.
	for side: float in [-1.0, 1.0]:
		var face := xform.basis.z * side * (h.z + 0.02)
		beam(kit, xform * Vector3(-h.x + 0.08, -h.y + 0.08, 0) + face, xform * Vector3(h.x - 0.08, h.y - 0.08, 0) + face, 0.08, slat)
		beam(kit, xform * Vector3(-h.x + 0.08, 0, 0) + face, xform * Vector3(h.x - 0.08, 0, 0) + face, 0.08, slat)


# --- Grues portiques ---------------------------------------------------------------

## Grue portique : quatre pieds sur les rails, la poutre au-dessus du quai qui
## avance au-dessus du cargo, la salle des machines à l'arrière, le chariot et
## son palonnier.
func _build_crane(center: Vector3, color: Color) -> void:
	var kit := _kit(center, "big")
	var level := center.y
	var sea_x: float = L.PORT_QUAY_X + Docks.CRANE_RAILS.x
	var land_x: float = L.PORT_QUAY_X + Docks.CRANE_RAILS.y
	var half := Docks.CRANE_GAUGE * 0.5
	var top := level + Docks.CRANE_HEIGHT
	for x: float in [sea_x, land_x]:
		# Rail au sol.
		flat(kit, x - 0.3, L.PORT_QUAY_Z.x, x + 0.3, L.PORT_QUAY_Z.y, level + 0.07, STEEL.darkened(0.3))
		for dz: float in [-half, half]:
			var foot := Vector3(x, level, center.z + dz)
			kit.add_box(Vector3(1.6, 1.4, 3.2), Transform3D(Basis.IDENTITY, foot + Vector3(0, 0.7, 0)), DARK)
			kit.add_box(Vector3(1.2, top - level - 1.4, 1.2), Transform3D(Basis.IDENTITY, foot + Vector3(0, (top - level + 1.4) * 0.5, 0)), color)
			_collide_box(Vector3(1.6, top - level, 3.2), Transform3D(Basis.IDENTITY, foot + Vector3(0, (top - level) * 0.5, 0)), Surfaces.Type.CONCRETE)
		# Entretoises le long du quai (haut et milieu), une croix entre les deux.
		for y: float in [top - 0.6, level + 13.0]:
			kit.add_box(Vector3(1.0, 1.0, half * 2.0 + 1.2), Transform3D(Basis.IDENTITY, Vector3(x, y, center.z)), color)
		beam(kit, Vector3(x, level + 13.0, center.z - half), Vector3(x, top - 0.6, center.z + half), 0.5, color)
		beam(kit, Vector3(x, level + 13.0, center.z + half), Vector3(x, top - 0.6, center.z - half), 0.5, color)
	# Poutre en deux longerons, de l'arrière (machines) jusqu'au-dessus du cargo.
	var back_x := land_x + 14.0
	var tip_x: float = L.PORT_QUAY_X - Docks.SHIP_GAP - Docks.SHIP_BEAM - 4.0
	for dz: float in [-1.8, 1.8]:
		kit.add_box(Vector3(back_x - tip_x, 2.0, 0.8), Transform3D(Basis.IDENTITY, Vector3((back_x + tip_x) * 0.5, top + 1.0, center.z + dz)), color)
	var x := tip_x + 3.0
	while x < back_x:
		kit.add_box(Vector3(0.3, 0.3, 3.6), Transform3D(Basis.IDENTITY, Vector3(x, top + 1.9, center.z)), color)
		x += 6.0
	# Portiques sur les pieds, pylône et haubans jusqu'au bout de la poutre.
	for xx: float in [sea_x, land_x]:
		kit.add_box(Vector3(1.2, 1.2, half * 2.0 + 1.2), Transform3D(Basis.IDENTITY, Vector3(xx, top + 0.6, center.z)), color)
	var apex := Vector3(sea_x + 4.0, top + 13.0, center.z)
	for dz: float in [-1.8, 1.8]:
		beam(kit, Vector3(sea_x, top + 2.0, center.z + dz), apex, 0.7, color)
		beam(kit, Vector3(land_x, top + 2.0, center.z + dz), apex, 0.7, color)
		beam(kit, apex, Vector3(tip_x + 1.0, top + 2.0, center.z + dz), 0.25, STEEL)
		beam(kit, apex, Vector3(back_x - 1.0, top + 2.0, center.z + dz), 0.25, STEEL)
	# Salle des machines et contrepoids à l'arrière.
	kit.add_box(Vector3(9.0, 4.0, 6.0), Transform3D(Basis.IDENTITY, Vector3(back_x - 5.0, top + 4.0, center.z)), WHITE.darkened(0.1))
	kit.add_box(Vector3(9.1, 0.4, 6.1), Transform3D(Basis.IDENTITY, Vector3(back_x - 5.0, top + 6.1, center.z)), color)
	# Chariot, cabine du grutier, câbles et palonnier au-dessus du cargo.
	var trolley := Vector3(L.PORT_QUAY_X - 9.0, top - 0.2, center.z)
	kit.add_box(Vector3(4.0, 1.6, 4.6), Transform3D(Basis.IDENTITY, trolley), STEEL)
	kit.add_box(Vector3(2.4, 2.2, 2.4), Transform3D(Basis.IDENTITY, trolley + Vector3(1.5, -2.0, 2.6)), WHITE)
	kit.add_box(Vector3(2.42, 1.0, 2.42), Transform3D(Basis.IDENTITY, trolley + Vector3(1.5, -1.8, 2.6)), GLASS)
	var hook_y := level + 14.0
	for dz: float in [-1.0, 1.0]:
		beam(kit, trolley + Vector3(0, -0.8, dz), Vector3(trolley.x, hook_y + 0.4, center.z + dz), 0.08, DARK)
	kit.add_box(Vector3(2.6, 0.5, 12.4), Transform3D(Basis.IDENTITY, Vector3(trolley.x, hook_y, center.z)), YELLOW)
	# Lampes sous la poutre.
	var glow := _kit(center, "glow")
	for lx: float in [sea_x - 6.0, land_x - 6.0]:
		glow.add_box(Vector3(1.0, 0.15, 1.0), Transform3D(Basis.IDENTITY, Vector3(lx, top - 0.05, center.z)), LAMP)
	glow.add_box(Vector3(0.4, 0.4, 0.4), Transform3D(Basis.IDENTITY, apex + Vector3(0, 0.5, 0)), RED_LAMP)


# --- Cargo -------------------------------------------------------------------------

## Le cargo amarré : coque effilée à la proue (nord), château et cheminée à la
## poupe, conteneurs sur le pont. Le pont se visite (passerelle depuis le quai).
func _build_ship(ship: Dictionary) -> void:
	var at: Vector3 = ship["position"]
	var length: float = ship["length"]
	var beam_w: float = ship["beam"]
	var deck: float = ship["deck"]
	var half := length * 0.5
	var w := beam_w * 0.5
	var kit := _kit(at, "big")
	# Couples (z local, demi-largeur au pont) de la proue à la poupe.
	var stations := [[-half, 0.4], [-half + 6.0, w * 0.55], [-half + 14.0, w * 0.88], [-half + 22.0, w],
			[half - 10.0, w], [half - 4.0, w * 0.93], [half, w * 0.78]]
	var keel := -4.0
	var waterline := 1.4
	var hull_points := PackedVector3Array()
	for i in range(1, stations.size()):
		var s0: Array = stations[i - 1]
		var s1: Array = stations[i]
		var z0: float = s0[0]
		var z1: float = s1[0]
		var w0: float = s0[1]
		var w1: float = s1[1]
		# Bas de coque (sous la ligne de flottaison, rouge), haut (bleu nuit).
		kit.add_hexahedron(_hull_ring(at, z0, z1, w0 * 0.75, w1 * 0.75, w0, w1, keel, waterline), HULL_LOW)
		kit.add_hexahedron(_hull_ring(at, z0, z1, w0, w1, w0, w1, waterline, deck), HULL_HIGH)
		# Pont, liston blanc, pavois.
		kit.add_quad(at + Vector3(-w0, deck + 0.02, z0), at + Vector3(w0, deck + 0.02, z0),
				at + Vector3(w1, deck + 0.02, z1), at + Vector3(-w1, deck + 0.02, z1), DECK)
		for side: float in [-1.0, 1.0]:
			var a := at + Vector3(side * w0, deck - 0.6, z0)
			var c := at + Vector3(side * w1, deck - 0.6, z1)
			beam(kit, a + Vector3(side * 0.06, 0, 0), c + Vector3(side * 0.06, 0, 0), 0.2, WHITE)
			beam(kit, a + Vector3(0, 1.4, 0), c + Vector3(0, 1.4, 0), 0.25, HULL_HIGH)
		for p: Vector3 in [Vector3(-w0, deck, z0), Vector3(w0, deck, z0), Vector3(-w1, deck, z1), Vector3(w1, deck, z1)]:
			hull_points.append(at + p)
	hull_points.append(at + Vector3(-w * 0.75, 0.0, -half + 22.0))
	hull_points.append(at + Vector3(w * 0.75, 0.0, -half + 22.0))
	hull_points.append(at + Vector3(-w * 0.7, 0.0, half - 4.0))
	hull_points.append(at + Vector3(w * 0.7, 0.0, half - 4.0))
	_collide_convex(hull_points, at, Surfaces.Type.CONCRETE)
	# Château à la poupe : quatre étages de hublots, passerelle et ailerons.
	var house_z := half - 13.0
	var house := Vector3(at.x, deck, at.z + house_z)
	kit.add_box(Vector3(beam_w - 3.0, 11.0, 9.0), Transform3D(Basis.IDENTITY, house + Vector3(0, 5.5, 0)), WHITE)
	kit.add_box(Vector3(beam_w + 1.0, 2.6, 5.0), Transform3D(Basis.IDENTITY, house + Vector3(0, 12.3, -1.0)), WHITE)
	kit.add_box(Vector3(beam_w + 1.02, 0.9, 0.1), Transform3D(Basis.IDENTITY, house + Vector3(0, 12.6, -3.52)), GLASS)
	_collide_box(Vector3(beam_w - 3.0, 13.6, 9.0), Transform3D(Basis.IDENTITY, house + Vector3(0, 6.8, 0)), Surfaces.Type.CONCRETE)
	var glow := _kit(at, "glow")
	for floor_i in 4:
		var y := 1.6 + floor_i * 2.6
		var x := -w + 2.5
		while x < w - 2.0:
			glow.add_box(Vector3(0.5, 0.5, 0.04), Transform3D(Basis.IDENTITY, house + Vector3(x, y, -4.52)), LAMP)
			x += 1.4
		for side: float in [-1.0, 1.0]:
			var z := -3.0
			while z < 4.0:
				glow.add_box(Vector3(0.04, 0.5, 0.5), Transform3D(Basis.IDENTITY, house + Vector3(side * (w - 1.48), y, z)), LAMP)
				z += 2.0
	# Cheminée aux couleurs de la compagnie, mât et feu de mât.
	var funnel := house + Vector3(0, 11.0, 3.0)
	kit.add_box(Vector3(3.4, 7.0, 4.0), Transform3D(Basis.IDENTITY, funnel + Vector3(0, 3.5, 0)), Color(0.9, 0.55, 0.08))
	kit.add_box(Vector3(3.45, 1.2, 4.05), Transform3D(Basis.IDENTITY, funnel + Vector3(0, 4.5, 0)), DARK)
	kit.add_box(Vector3(3.45, 0.6, 4.05), Transform3D(Basis.IDENTITY, funnel + Vector3(0, 6.8, 0)), DARK)
	var mast := Vector3(at.x, deck, at.z - half + 8.0)
	kit.add_cylinder(0.25, 0.15, 12.0, 6, Transform3D(Basis.IDENTITY, mast + Vector3(0, 6.0, 0)), WHITE)
	glow.add_box(Vector3(0.35, 0.35, 0.35), Transform3D(Basis.IDENTITY, mast + Vector3(0, 12.2, 0)), LAMP)
	# Conteneurs sur le pont : baies de 12 m, piles de 1 à 3.
	# Quatre de front : la passerelle arrive à côté, côté quai.
	var across := int((beam_w - 6.0) / (Docks.CONTAINER.x + 0.1))
	var bay_z := -half + 22.0
	while bay_z + Docks.CONTAINER.z < house_z - 6.0:
		for i in across:
			var x := -(across - 1) * 0.5 * (Docks.CONTAINER.x + 0.1) + i * (Docks.CONTAINER.x + 0.1)
			var count := 1 + _rng.randi() % 3
			for level_n in count:
				var c_at := Vector3(at.x + x, deck + level_n * Docks.CONTAINER.y, at.z + bay_z + Docks.CONTAINER.z * 0.5)
				var color: Color = Docks.CONTAINER_COLORS[_rng.randi() % Docks.CONTAINER_COLORS.size()]
				container_mesh(_kit(c_at), Transform3D(Basis.IDENTITY, c_at + Vector3.UP * Docks.CONTAINER.y * 0.5),
						Docks.CONTAINER, color)
			var stack_h := count * Docks.CONTAINER.y
			_collide_box(Vector3(Docks.CONTAINER.x, stack_h, Docks.CONTAINER.z), Transform3D(Basis.IDENTITY,
					Vector3(at.x + x, deck + stack_h * 0.5, at.z + bay_z + Docks.CONTAINER.z * 0.5)), Surfaces.Type.CONCRETE)
		bay_z += Docks.CONTAINER.z + 0.6
	# Le nom : à la proue (des deux bords) et à la poupe.
	var name: String = ship["name"]
	for side: float in [-1.0, 1.0]:
		var bow_w := w * 0.88 + 0.1
		_label(name, 1.3, Transform3D(Basis(Vector3.UP, side * PI * 0.5), at + Vector3(side * bow_w, deck - 1.6, -half + 15.0)),
				WHITE, HULL_HIGH, 400.0)
	_label(name + "\nPUERTO GHETTO", 1.0, Transform3D(Basis.IDENTITY, at + Vector3(0, deck - 2.0, half + 0.05)), WHITE, HULL_HIGH, 300.0)


## Tranche de coque entre deux couples : demi-largeurs en bas (b) et en haut (t).
func _hull_ring(at: Vector3, z0: float, z1: float, b0: float, b1: float, t0: float, t1: float, y0: float, y1: float) -> Array[Vector3]:
	return [at + Vector3(-b0, y0, z0), at + Vector3(b0, y0, z0), at + Vector3(-t0, y1, z0), at + Vector3(t0, y1, z0),
			at + Vector3(-b1, y0, z1), at + Vector3(b1, y0, z1), at + Vector3(-t1, y1, z1), at + Vector3(t1, y1, z1)]


## Passerelle du quai au pont : rampe à garde-corps.
func _build_gangway(ends: Array) -> void:
	var low: Vector3 = ends[0]
	var high: Vector3 = ends[1]
	low.y += 0.05
	var kit := _kit(low, "big")
	var dir := (high - low).normalized()
	var x := Vector3.UP.cross(dir).normalized()
	var y := dir.cross(x)
	var basis := Basis(x, y, dir)
	var length := low.distance_to(high)
	var mid := (low + high) * 0.5
	kit.add_box(Vector3(1.4, 0.12, length), Transform3D(basis, mid), STEEL)
	for side: float in [-1.0, 1.0]:
		var off := x * side * 0.7
		beam(kit, low + off + Vector3.UP, high + off + Vector3.UP, 0.06, WHITE)
		var t := 0.0
		while t <= 1.0:
			var p := low.lerp(high, t) + off
			beam(kit, p, p + Vector3.UP, 0.05, WHITE)
			t += 0.25
	_collide_box(Vector3(1.4, 0.3, length + 0.6), Transform3D(basis, mid - y * 0.1), Surfaces.Type.CONCRETE)
	# Palier sur le pont.
	kit.add_box(Vector3(2.0, 0.1, 2.0), Transform3D(Basis.IDENTITY, high + dir * 0.8), STEEL)


# --- Engins et équipements --------------------------------------------------------

## Chariot élévateur (décor) : caisse, mât, fourche chargée d'une palette.
func _build_forklift(spot: Dictionary) -> void:
	var at: Vector3 = spot["position"]
	var basis := Basis(Vector3.UP, spot["yaw"])
	var kit := _kit(at, "small")
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.8, 0.8]:
			kit.add_cylinder(0.35, 0.35, 0.3, 8, Transform3D(basis * Basis(Vector3.BACK, PI * 0.5), at + basis * Vector3(x, 0.35, z)), RUBBER)
	kit.add_box(Vector3(1.3, 0.9, 2.4), Transform3D(basis, at + basis * Vector3(0, 0.85, 0.1)), YELLOW)
	kit.add_box(Vector3(1.2, 0.7, 0.8), Transform3D(basis, at + basis * Vector3(0, 1.0, 1.2)), DARK)
	for x: float in [-0.55, 0.55]:
		for z: float in [-0.5, 0.7]:
			kit.add_box(Vector3(0.06, 1.2, 0.06), Transform3D(basis, at + basis * Vector3(x, 1.9, z)), DARK)
	kit.add_box(Vector3(1.2, 0.06, 1.3), Transform3D(basis, at + basis * Vector3(0, 2.5, 0.1)), DARK)
	for x: float in [-0.45, 0.45]:
		kit.add_box(Vector3(0.12, 3.2, 0.12), Transform3D(basis, at + basis * Vector3(x, 1.6, -1.15)), STEEL)
		kit.add_box(Vector3(0.12, 0.06, 1.1), Transform3D(basis, at + basis * Vector3(x, 0.75, -1.75)), STEEL)
	kit.add_box(Vector3(1.1, 0.15, 1.1), Transform3D(basis, at + basis * Vector3(0, 0.85, -1.8)), WOOD)
	kit.add_box(Vector3(1.0, 0.8, 1.0), Transform3D(basis, at + basis * Vector3(0, 1.32, -1.8)), Color(0.55, 0.4, 0.22))
	_collide_box(Vector3(1.4, 2.6, 3.6), Transform3D(basis, at + basis * Vector3(0, 1.3, -0.4)), Surfaces.Type.CONCRETE)


## Emplacement d'export peint sur le quai et le panneau de Don Chatarra.
func _build_export(spot: Dictionary, board: Dictionary) -> void:
	var at: Vector3 = spot["position"]
	var size: Vector2 = spot["size"]
	var kit := _kit(at)
	var y := at.y + 0.07
	var x0 := at.x - size.x * 0.5
	var x1 := at.x + size.x * 0.5
	var z0 := at.z - size.y * 0.5
	var z1 := at.z + size.y * 0.5
	flat(kit, x0, z0, x1, z0 + 0.3, y, YELLOW)
	flat(kit, x0, z1 - 0.3, x1, z1, y, YELLOW)
	flat(kit, x0, z0, x0 + 0.3, z1, y, YELLOW)
	flat(kit, x1 - 0.3, z0, x1, z1, y, YELLOW)
	var z := z0 + 1.0
	while z < z1 - 0.5:
		flat(kit, x0 + 0.6, z, x1 - 0.6, z + 0.2, y, YELLOW.darkened(0.2))
		z += 1.4
	# « EXPORT » peint par terre, lisible en arrivant de l'impasse (vers l'ouest).
	_label("EXPORT", 1.6, Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5),
			Vector3(at.x + size.x * 0.5 - 1.2, y + 0.02, at.z)), YELLOW, DARK, 120.0)
	# Panneau : deux poteaux et un tableau noir, face à l'impasse.
	var b_at: Vector3 = board["position"]
	var basis := Basis(Vector3.UP, board["yaw"])
	var bk := _kit(b_at, "small")
	for side: float in [-2.1, 2.1]:
		bk.add_box(Vector3(0.15, 4.4, 0.15), Transform3D(basis, b_at + basis * Vector3(side, 2.2, -0.1)), STEEL)
	bk.add_box(Vector3(4.8, 2.4, 0.12), Transform3D(basis, b_at + basis * Vector3(0, 3.0, -0.12)), DARK)
	bk.add_box(Vector3(4.9, 0.12, 0.2), Transform3D(basis, b_at + basis * Vector3(0, 4.25, -0.12)), YELLOW)
	_collide_box(Vector3(4.8, 4.3, 0.3), Transform3D(basis, b_at + basis * Vector3(0, 2.15, -0.12)), Surfaces.Type.CONCRETE)


## Guérite des vigiles et barrière à l'entrée de l'impasse.
func _build_booth() -> void:
	var at: Vector3 = map.port["booth"]
	var kit := _kit(at, "small")
	kit.add_box(Vector3(2.4, 2.5, 2.4), Transform3D(Basis.IDENTITY, at + Vector3(0, 1.25, 0)), WHITE.darkened(0.15))
	kit.add_box(Vector3(2.8, 0.2, 2.8), Transform3D(Basis.IDENTITY, at + Vector3(0, 2.6, 0)), Color(0.15, 0.25, 0.45))
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.05, 0.9, 1.6), Transform3D(Basis.IDENTITY, at + Vector3(side * 1.21, 1.6, 0)), GLASS)
	_collide_box(Vector3(2.4, 2.6, 2.4), Transform3D(Basis.IDENTITY, at + Vector3(0, 1.3, 0)))
	_label("SEGURIDAD · PUERTO GHETTO", 0.22, Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(1.23, 2.25, 0)), WHITE, DARK, 60.0)


# --- Aérodrome -------------------------------------------------------------------

## Avionnette à aile haute (nez vers −Z local).
func _build_light_plane(at: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var kit := _kit(at)
	var stripe: Color = PLANE_STRIPES[_rng.randi() % PLANE_STRIPES.size()]
	var body := WHITE
	kit.add_box(Vector3(1.2, 1.3, 4.2), Transform3D(basis, at + basis * Vector3(0, 1.45, -0.6)), body)
	kit.add_box(Vector3(1.22, 0.25, 4.22), Transform3D(basis, at + basis * Vector3(0, 1.25, -0.6)), stripe)
	kit.add_box(Vector3(1.0, 0.65, 1.6), Transform3D(basis, at + basis * Vector3(0, 2.05, -1.0)), GLASS)
	# Queue effilée, dérive et empennage.
	kit.add_frustum(Vector2(1.0, 1.0), Vector2(0.3, 0.4), 0.0, 3.4, body, 0.0, 0.0,
			Transform3D(basis * Basis(Vector3.RIGHT, PI * 0.5), at + basis * Vector3(0, 1.6, 1.5)))
	kit.add_box(Vector3(0.1, 1.3, 1.1), Transform3D(basis, at + basis * Vector3(0, 2.3, 4.4)), stripe)
	kit.add_box(Vector3(3.4, 0.08, 0.9), Transform3D(basis, at + basis * Vector3(0, 1.75, 4.5)), body)
	# Aile haute et ses mâts.
	kit.add_box(Vector3(11.0, 0.15, 1.5), Transform3D(basis, at + basis * Vector3(0, 2.45, -1.0)), body)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(1.2, 0.16, 1.52), Transform3D(basis, at + basis * Vector3(side * 4.9, 2.45, -1.0)), stripe)
		beam(kit, at + basis * Vector3(side * 0.55, 1.0, -0.9), at + basis * Vector3(side * 2.8, 2.38, -0.9), 0.06, STEEL)
	# Hélice, moteur, train fixe.
	kit.add_box(Vector3(0.9, 0.8, 0.6), Transform3D(basis, at + basis * Vector3(0, 1.45, -3.0)), DARK)
	kit.add_box(Vector3(1.8, 0.12, 0.05), Transform3D(basis * Basis(Vector3.BACK, 0.4), at + basis * Vector3(0, 1.45, -3.35)), DARK)
	for wheel: Vector3 in [Vector3(-1.0, 0.3, -0.4), Vector3(1.0, 0.3, -0.4), Vector3(0, 0.25, -2.6)]:
		kit.add_cylinder(0.3, 0.3, 0.15, 8, Transform3D(basis * Basis(Vector3.BACK, PI * 0.5), at + basis * wheel), RUBBER)
		beam(kit, at + basis * (wheel + Vector3(0, 0.1, 0)), at + basis * Vector3(wheel.x * 0.4, 1.0, wheel.z), 0.07, STEEL)
	_collide_box(Vector3(1.3, 2.0, 7.6), Transform3D(basis, at + basis * Vector3(0, 1.3, 0.6)), Surfaces.Type.CONCRETE)
	_collide_box(Vector3(11.0, 0.3, 1.5), Transform3D(basis, at + basis * Vector3(0, 2.45, -1.0)), Surfaces.Type.CONCRETE)


## Bimoteur des années 40 (Air Ghetto) : aile basse, deux moteurs, queue sur la roulette.
func _build_twin(at: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var kit := _kit(at)
	var silver := Color(0.7, 0.71, 0.72)
	var red := Color(0.7, 0.1, 0.08)
	# Fuselage en tronçons (cabine, queue effilée qui descend vers la roulette).
	kit.add_box(Vector3(2.6, 2.6, 9.0), Transform3D(basis, at + basis * Vector3(0, 2.9, -2.0)), silver)
	kit.add_box(Vector3(2.62, 0.35, 9.02), Transform3D(basis, at + basis * Vector3(0, 3.0, -2.0)), red)
	kit.add_frustum(Vector2(2.6, 2.6), Vector2(1.6, 1.4), 0.0, 3.0, silver, 0.0, 0.0,
			Transform3D(basis * Basis(Vector3.RIGHT, -PI * 0.5), at + basis * Vector3(0, 2.9, -6.5)))
	kit.add_box(Vector3(2.2, 0.6, 0.9), Transform3D(basis, at + basis * Vector3(0, 3.6, -8.4)), GLASS)
	var tail := Transform3D(basis * Basis(Vector3.RIGHT, PI * 0.5 + 0.08), at + basis * Vector3(0, 2.9, 2.5))
	kit.add_frustum(Vector2(2.6, 2.6), Vector2(0.6, 0.8), 0.0, 8.5, silver, 0.0, 0.0, tail)
	kit.add_box(Vector3(0.18, 3.2, 2.6), Transform3D(basis, at + basis * Vector3(0, 3.8, 10.2)), red)
	kit.add_box(Vector3(9.0, 0.15, 2.2), Transform3D(basis, at + basis * Vector3(0, 2.5, 10.4)), silver)
	# Hublots (allumés la nuit).
	var glow := _kit(at, "glow")
	for side: float in [-1.0, 1.0]:
		for i in 6:
			glow.add_box(Vector3(0.04, 0.45, 0.45), Transform3D(basis, at + basis * Vector3(side * 1.31, 3.3, -4.5 + i * 1.3)), LAMP)
	# Aile basse, moteurs, hélices, train principal.
	kit.add_box(Vector3(29.0, 0.35, 3.6), Transform3D(basis, at + basis * Vector3(0, 1.9, -3.0)), silver)
	for side: float in [-1.0, 1.0]:
		var engine := Vector3(side * 5.2, 2.1, -4.3)
		kit.add_cylinder(0.75, 0.6, 3.4, 10, Transform3D(basis * Basis(Vector3.RIGHT, PI * 0.5), at + basis * engine), silver)
		kit.add_cylinder(0.78, 0.78, 0.5, 10, Transform3D(basis * Basis(Vector3.RIGHT, PI * 0.5), at + basis * (engine + Vector3(0, 0, -1.6))), red)
		kit.add_box(Vector3(3.6, 0.2, 0.06), Transform3D(basis * Basis(Vector3.BACK, side * 0.6), at + basis * (engine + Vector3(0, 0, -1.95))), DARK)
		kit.add_cylinder(0.55, 0.55, 0.35, 10, Transform3D(basis * Basis(Vector3.BACK, PI * 0.5), at + basis * Vector3(side * 5.2, 0.55, -3.6)), RUBBER)
		beam(kit, at + basis * Vector3(side * 5.2, 0.6, -3.6), at + basis * Vector3(side * 5.2, 1.8, -3.9), 0.25, DARK)
		kit.add_box(Vector3(1.2, 0.36, 2.4), Transform3D(basis, at + basis * Vector3(side * 13.4, 1.92, -3.0)), red)
	kit.add_cylinder(0.25, 0.25, 0.15, 8, Transform3D(basis * Basis(Vector3.BACK, PI * 0.5), at + basis * Vector3(0, 0.25, 10.6)), RUBBER)
	beam(kit, at + basis * Vector3(0, 0.3, 10.6), at + basis * Vector3(0, 1.9, 10.2), 0.12, DARK)
	_label("AIR GHETTO", 0.6, Transform3D(basis * Basis(Vector3.UP, PI * 0.5), at + basis * Vector3(1.32, 3.6, -1.0)), red, WHITE, 160.0)
	_label("AIR GHETTO", 0.6, Transform3D(basis * Basis(Vector3.UP, -PI * 0.5), at + basis * Vector3(-1.32, 3.6, -1.0)), red, WHITE, 160.0)
	_collide_box(Vector3(2.6, 2.8, 20.0), Transform3D(basis, at + basis * Vector3(0, 3.0, 0.5)), Surfaces.Type.CONCRETE)
	_collide_box(Vector3(29.0, 0.5, 3.6), Transform3D(basis, at + basis * Vector3(0, 1.9, -3.0)), Surfaces.Type.CONCRETE)
	for side: float in [-1.0, 1.0]:
		_collide_box(Vector3(1.4, 1.6, 4.0), Transform3D(basis, at + basis * Vector3(side * 5.2, 1.2, -4.0)), Surfaces.Type.CONCRETE)


## Tour de contrôle : socle, fût, vigie vitrée (allumée la nuit), antenne.
func _build_tower(spot: Dictionary) -> void:
	var at: Vector3 = spot["position"]
	var kit := _kit(at, "big")
	var shaft := 15.0
	kit.add_box(Vector3(12.0, 4.0, 8.0), Transform3D(Basis.IDENTITY, at + Vector3(0, 1.6, 0)), WHITE.darkened(0.2))
	kit.add_box(Vector3(12.2, 0.3, 8.2), Transform3D(Basis.IDENTITY, at + Vector3(0, 3.7, 0)), Color(0.15, 0.25, 0.45))
	kit.add_box(Vector3(4.5, shaft, 4.5), Transform3D(Basis.IDENTITY, at + Vector3(-3.0, shaft * 0.5, 0)), WHITE.darkened(0.1))
	var cab := at + Vector3(-3.0, shaft, 0)
	kit.add_box(Vector3(7.0, 0.6, 7.0), Transform3D(Basis.IDENTITY, cab + Vector3(0, 0.3, 0)), WHITE)
	kit.add_box(Vector3(7.6, 0.5, 7.6), Transform3D(Basis.IDENTITY, cab + Vector3(0, 3.6, 0)), Color(0.15, 0.25, 0.45))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		kit.add_box(Vector3(0.25, 2.8, 0.25), Transform3D(Basis.IDENTITY, cab + Vector3(corner.x * 3.3, 2.0, corner.y * 3.3)), WHITE)
	var glow := _kit(at, "glow")
	glow.add_box(Vector3(6.4, 2.4, 6.4), Transform3D(Basis.IDENTITY, cab + Vector3(0, 2.0, 0)), Color(0.55, 0.75, 0.7))
	kit.add_cylinder(0.08, 0.05, 6.0, 4, Transform3D(Basis.IDENTITY, cab + Vector3(1.5, 6.8, 1.5)), STEEL)
	glow.add_box(Vector3(0.3, 0.3, 0.3), Transform3D(Basis.IDENTITY, cab + Vector3(1.5, 9.9, 1.5)), RED_LAMP)
	_collide_box(Vector3(12.0, 4.0, 8.0), Transform3D(Basis.IDENTITY, at + Vector3(0, 1.6, 0)))
	_collide_box(Vector3(4.5, shaft + 4.0, 4.5), Transform3D(Basis.IDENTITY, at + Vector3(-3.0, (shaft + 4.0) * 0.5, 0)))
	_label("TORRE DE CONTROL", 0.6, Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(6.05, 2.6, 0)), WHITE, DARK, 200.0)


## Manche à air rayée orange et blanc, gonflée par l'alizé (vers l'ouest).
func _build_windsock(at: Vector3) -> void:
	var kit := _kit(at, "small")
	kit.add_cylinder(0.08, 0.06, 6.0, 6, Transform3D(Basis.IDENTITY, at + Vector3(0, 3.0, 0)), WHITE)
	var along := Basis(Vector3.BACK, PI * 0.5 + 0.15)
	for i in 4:
		var color := Color(0.95, 0.4, 0.05) if i % 2 == 0 else WHITE
		var r0 := 0.45 - i * 0.07
		kit.add_cylinder(r0, r0 - 0.07, 0.6, 8, Transform3D(along, at + Vector3(-0.35 - i * 0.6, 5.85 - i * 0.09, 0)), color, false)
	_collide_box(Vector3(0.3, 6.0, 0.3), Transform3D(Basis.IDENTITY, at + Vector3(0, 3.0, 0)))


func _runway_light(at: Vector3) -> void:
	var kit := _kit(at, "small")
	kit.add_cylinder(0.08, 0.08, 0.35, 5, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.17, 0)), STEEL)
	_kit(at, "glow").add_box(Vector3(0.22, 0.14, 0.22), Transform3D(Basis.IDENTITY, at + Vector3(0, 0.42, 0)), LAMP)
