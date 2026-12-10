class_name MissionGiver
extends Node3D
## Un donneur de missions planté devant chez lui (Tío Fredo au garage...).
## Quand il a une mission à proposer : une icône flottante au-dessus de sa
## tête (taille constante à l'écran, elle rebondit, visible jusqu'à ICON_RANGE)
## et un halo au sol. À moins de TALK_RANGE, le bouton Action devient
## « Parler à ... ».

const TALK_RANGE := 2.8
const ICON_RANGE := 80.0
## Hauteur de l'icône, et sa taille à l'écran (fraction de la distance).
const ICON_HEIGHT := 2.6
const ICON_SCALE := 0.045

var id: StringName
var display_name := ""
var color := Color.WHITE
var visual: CharacterVisual
## Une mission à proposer (l'icône est visible).
var available := false
## Déjà vu de près : reste affiché sur la carte.
var discovered := false

var _icon: Node3D
var _halo: MeshInstance3D
var _time := 0.0


func setup(giver_id: StringName, xform: Transform3D) -> void:
	id = giver_id
	var info: Dictionary = MissionCatalog.GIVERS[giver_id]
	display_name = info["name"]
	color = info["color"]
	transform = xform
	name = "Donneur_%s" % giver_id


func _ready() -> void:
	visual = CharacterVisual.new()
	visual.name = "Visuel"
	add_child(visual)
	visual.setup(MissionCatalog.look(id))
	# On ne traverse pas le donneur (et les voitures le contournent mal : tant pis).
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	add_child(body)
	_icon = Node3D.new()
	_icon.name = "Icone"
	var mesh := MeshInstance3D.new()
	mesh.mesh = icon_mesh(color)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_icon.add_child(mesh)
	add_child(_icon)
	_halo = MeshInstance3D.new()
	_halo.mesh = MissionMarker.ring_mesh()
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.scale = Vector3(1.1, 1.0, 1.1)
	_halo.visibility_range_end = ICON_RANGE
	add_child(_halo)
	set_available(available)


func set_available(value: bool) -> void:
	available = value
	if _icon:
		_icon.visible = value
		_halo.visible = value


## Devant lui, là où l'on se tient pour lui parler.
func talk_spot() -> Vector3:
	return global_transform * Vector3(0.0, 0.0, -1.4)


func is_near(at: Vector3) -> bool:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length() < TALK_RANGE \
			and absf(at.y - global_position.y) < 2.0


## Il parle (pose de discussion) ou se tait.
func set_talking(talking: bool) -> void:
	visual.set_pose(CharacterVisual.Pose.TALK if talking else CharacterVisual.Pose.NONE)


func _process(delta: float) -> void:
	_time += delta
	visual.animate(delta, 0.0)
	if not available:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var distance := camera.global_position.distance_to(global_position)
	_icon.visible = distance < ICON_RANGE
	if not _icon.visible:
		return
	# Taille constante à l'écran (sans descendre sous la taille réelle de près).
	var s := maxf(distance * ICON_SCALE, 0.5)
	_icon.scale = Vector3.ONE * s
	_icon.position.y = ICON_HEIGHT + s * 0.6 + sin(_time * 2.6) * 0.12 * s
	# Toujours de face (seulement autour de la verticale).
	var to_camera := camera.global_position - _icon.global_position
	_icon.global_rotation = Vector3(0.0, atan2(to_camera.x, to_camera.z), 0.0)


## Icône des missions : un losange et un point d'exclamation, cerclés de
## sombre pour se lire sur le ciel comme sur les façades.
static func icon_mesh(tint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var dark := Color(0.08, 0.05, 0.1)
	var diamond: Array[Vector2] = [Vector2(0, 1.0), Vector2(0.8, 0), Vector2(0, -1.0), Vector2(-0.8, 0)]
	for k in 2:
		var grow := 1.18 if k == 0 else 1.0
		var z := -0.02 if k == 0 else 0.0
		var c := dark if k == 0 else tint
		var p: Array[Vector3] = []
		for v in diamond:
			p.append(Vector3(v.x * grow, v.y * grow, z))
		kit.add_quad(p[0], p[1], p[2], p[3], c)
	kit.add_box(Vector3(0.18, 0.75, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0.02)), dark)
	kit.add_box(Vector3(0.18, 0.18, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, -0.45, 0.02)), dark)
	return kit.commit(CombatFx._glow_material())
