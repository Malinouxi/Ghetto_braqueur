class_name MissionMarker
extends Node3D
## Repère d'objectif : un anneau lumineux au sol (de la taille de la zone à
## atteindre) et une flèche qui rebondit au-dessus. Sur un véhicule, seule
## la flèche reste, au-dessus du toit.

const COLOR := Color(1.0, 0.85, 0.15)

var _ring: MeshInstance3D
var _arrow: MeshInstance3D
var _time := 0.0
var _height := 3.0


func _ready() -> void:
	_ring = MeshInstance3D.new()
	_ring.mesh = ring_mesh()
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_arrow = MeshInstance3D.new()
	_arrow.mesh = arrow_mesh(COLOR)
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arrow)
	visible = false


## Au sol en `at` (rayon `radius`), ou au-dessus d'un véhicule (`radius` 0).
func show_at(at: Vector3, radius: float) -> void:
	visible = true
	global_position = at
	_ring.visible = radius > 0.0
	if radius > 0.0:
		_ring.scale = Vector3(radius, 1.0, radius)
	_height = 3.0 if radius > 0.0 else 2.6


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_arrow.position.y = _height + sin(_time * 3.0) * 0.25
	_arrow.rotation.y = _time * 1.5


## Anneau de rayon 1 (on l'agrandit), épais de quelques centimètres.
static func ring_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var n := 32
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var o0 := Vector3(cos(a0), 0.08, sin(a0))
		var o1 := Vector3(cos(a1), 0.08, sin(a1))
		kit.add_quad(o0 * Vector3(0.88, 1, 0.88), o1 * Vector3(0.88, 1, 0.88), o1, o0, COLOR)
	return kit.commit(CombatFx._glow_material())


## Flèche pointée vers le bas (pyramide sur une tige).
static func arrow_mesh(color: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.add_box(Vector3(0.22, 0.6, 0.22), Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0)), color)
	var tip := Vector3(0, -0.3, 0)
	var corners: Array[Vector3] = [Vector3(-0.4, 0.25, -0.4), Vector3(0.4, 0.25, -0.4), Vector3(0.4, 0.25, 0.4), Vector3(-0.4, 0.25, 0.4)]
	for i in 4:
		kit.add_triangle(corners[i], corners[(i + 1) % 4], tip, color.darkened(0.15 * (i % 2)))
	kit.add_quad(corners[0], corners[1], corners[2], corners[3], color)
	return kit.commit(CombatFx._glow_material())
