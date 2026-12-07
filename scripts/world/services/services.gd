class_name Services
extends Node3D
## Le commissariat et l'hôpital (IslandMap.services), construits au
## chargement : bâtiment, enseignes, et deux voitures de patrouille garées
## dans la cour du commissariat (on peut les voler... à ses risques).

const PATROL_CAR := preload("res://data/vehicles/patrulla.tres")

var map: IslandMap
## Voitures garées devant le commissariat.
var parked: Array[Vehicle] = []


func _ready() -> void:
	for svc in map.services:
		_build(svc)


func _build(svc: IslandMap.Service) -> void:
	var root := Node3D.new()
	root.name = svc.name.validate_node_name()
	root.transform = svc.transform()
	add_child(root)
	var built := ServiceModel.build(svc.kind, svc.foundation)
	var mesh := MeshInstance3D.new()
	mesh.mesh = built["mesh"]
	mesh.visibility_range_end = 600.0
	mesh.add_to_group(IslandBuilder.STREET_LIGHTS)
	mesh.set_instance_shader_parameter(&"lights_on", 1.0 if DayNight.night > 0.3 else 0.0)
	root.add_child(mesh)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	for pair: Array in built["shapes"]:
		var cs := CollisionShape3D.new()
		cs.shape = pair[0]
		cs.transform = pair[1]
		body.add_child(cs)
	for sign: Array in ServiceModel.signs(svc.kind):
		var label := Label3D.new()
		var text: String = sign[0]
		label.text = text
		label.font_size = 96
		# Hauteur des lettres : environ 0,7 font_size × pixel_size.
		label.pixel_size = float(sign[2]) / (96.0 * 0.72)
		label.modulate = sign[3]
		label.outline_size = 14
		label.outline_modulate = Color(0.05, 0.05, 0.1)
		label.shaded = false
		label.double_sided = false
		label.visibility_range_end = 320.0
		label.position = sign[1]
		label.rotation.y = PI
		root.add_child(label)
	for spot in ServiceModel.parking_spots(svc.kind):
		var xf := svc.transform() * spot
		var at := xf.origin
		at.y = map.ground_at(at.x, at.z) + 0.6
		var v := Vehicle.create(PATROL_CAR)
		v.transform = Transform3D(xf.basis, at)
		add_child(v)
		parked.append(v)
