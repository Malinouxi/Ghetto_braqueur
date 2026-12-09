class_name PartsBuilder
extends RefCounted
## Base des constructeurs de décor (GolfBuilder, VillasBuilder) : maillages
## fusionnés par morceau de carte et par partie (MeshKit), collisions par
## morceau (un corps statique par morceau et par surface, voir
## IslandBuilder.chunk_body). Parties :
## - « ground » : posé sur le terrain, sans ombres ;
## - « big » : visible de loin, avec ombres ;
## - « small » : petits objets, sans ombres ;
## - « glow » : allumé la nuit (groupe IslandBuilder.STREET_LIGHTS).

## Les surfaces posées sur le terrain le dépassent d'autant (m).
const LIFT := 0.05
const VIS_LABEL := 70.0

var b: IslandBuilder
var map: IslandMap
var node := Node3D.new()
## Préfixe des noms : « Golf » donne Golf_small_3_4, Golf_collisions_2.
var prefix := "Decor"
## Distance de disparition par partie (m).
var ranges := {"big": 900.0, "glow": 900.0, "ground": 500.0, "small": 220.0}
var _kits := {}
var _bodies := {}
var _shapes: Array[Shape3D] = []


func _start(builder: IslandBuilder, name_prefix: String) -> void:
	b = builder
	map = builder.map
	prefix = name_prefix
	node.name = name_prefix
	b.root.add_child(node)


## Fusionne les maillages ; les formes restent en vie avec les corps.
func _finish() -> void:
	for p: String in _bodies:
		for chunk: Vector2i in _bodies[p]:
			(_bodies[p][chunk] as StaticBody3D).set_meta(&"shapes", _shapes)
	for chunk: Vector2i in _kits:
		for part: String in _kits[chunk]:
			var instance := MeshInstance3D.new()
			instance.name = "%s_%s_%d_%d" % [prefix, part, chunk.x, chunk.y]
			var glow := part == "glow"
			instance.mesh = (_kits[chunk][part] as MeshKit).commit(
					MeshKit.vertex_color_material(0.4, true) if glow else MeshKit.vertex_color_material(0.85))
			instance.visibility_range_end = ranges.get(part, ranges["small"])
			if part != "big":
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if glow:
				instance.add_to_group(IslandBuilder.STREET_LIGHTS)
			node.add_child(instance)


func _kit(at: Vector3, part := "small") -> MeshKit:
	var chunk := b._chunk_of(at)
	if not _kits.has(chunk):
		_kits[chunk] = {}
	if not _kits[chunk].has(part):
		_kits[chunk][part] = MeshKit.new()
	return _kits[chunk][part]


func _collide_box(size: Vector3, xform: Transform3D, surface := Surfaces.Type.CONCRETE) -> void:
	var name := "%s_collisions_%d" % [prefix, surface]
	if not _bodies.has(name):
		_bodies[name] = {}
	var body := b.chunk_body(_bodies[name], name, b._chunk_of(xform.origin), surface)
	var shape := BoxShape3D.new()
	shape.size = size
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(body.get_rid(), shape.get_rid(), xform)


func _label(text: String, height: float, at: Transform3D, color: Color, outline: Color, reach := VIS_LABEL) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = height / (64.0 * 0.72)
	label.modulate = color
	label.outline_size = 8
	label.outline_modulate = outline
	label.shaded = false
	label.double_sided = false
	label.visibility_range_end = reach
	label.transform = at
	node.add_child(label)
	return label


static func _box(kit: MeshKit, xf: Transform3D, size: Vector3, center: Vector3, color: Color) -> void:
	kit.add_box(size, Transform3D(xf.basis, xf * center), color)


## Point posé sur le terrain (un peu au-dessus).
func _on_ground(p: Vector2, lift := LIFT) -> Vector3:
	return Vector3(p.x, map.height_at(p.x, p.y) + lift, p.y)


## Ellipse posée sur le terrain : anneaux de rayons relatifs `radii` (0 au
## centre), chaque couronne de sa couleur ; demi-axes `size`, grand axe tourné
## de `yaw` (X local).
func _patch(kit: MeshKit, center: Vector2, size: Vector2, yaw: float, radii: Array, colors: Array,
		segments := 24, lift := LIFT) -> void:
	var axis_x := Vector2(cos(yaw), -sin(yaw))
	var axis_z := Vector2(sin(yaw), cos(yaw))
	var rings: Array[PackedVector3Array] = []
	for r: float in radii:
		var ring := PackedVector3Array()
		for i in segments:
			var a := TAU * i / segments
			var q := center + axis_x * cos(a) * size.x * r + axis_z * sin(a) * size.y * r
			ring.append(_on_ground(q, lift))
		rings.append(ring)
	for idx in range(1, rings.size()):
		var color: Color = colors[idx - 1]
		for i in segments:
			var i2 := (i + 1) % segments
			if radii[idx - 1] == 0.0:
				kit.add_triangle(rings[idx - 1][0], rings[idx][i], rings[idx][i2], color)
			else:
				kit.add_quad(rings[idx - 1][i], rings[idx][i], rings[idx][i2], rings[idx - 1][i2], color)


## Rectangle posé sur le terrain (grille de n × n), dans le repère `xf`.
func _flat_rect(kit: MeshKit, xf: Transform3D, size: Vector2, color: Color, n := 3, lift := LIFT * 1.6) -> void:
	var pts := []
	for j in n + 1:
		var row := []
		for i in n + 1:
			var local := Vector3((float(i) / n - 0.5) * size.x, 0.0, (float(j) / n - 0.5) * size.y)
			var w := xf * local
			row.append(_on_ground(Vector2(w.x, w.z), lift))
		pts.append(row)
	for j in n:
		for i in n:
			var p00: Vector3 = pts[j][i]
			var p10: Vector3 = pts[j][i + 1]
			var p01: Vector3 = pts[j + 1][i]
			var p11: Vector3 = pts[j + 1][i + 1]
			# Vers le haut quel que soit le sens du repère.
			var up := (p01 - p00).cross(p10 - p00).y > 0.0
			if up:
				kit.add_quad(p00, p10, p11, p01, color)
			else:
				kit.add_quad(p00, p01, p11, p10, color)
