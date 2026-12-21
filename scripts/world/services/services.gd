class_name Services
extends Node3D
## Le commissariat, l'hôpital et les autres bâtiments publics ou industriels
## (IslandMap.services), construits au chargement : bâtiment, enseignes, et
## deux voitures de patrouille garées dans la cour du commissariat (on peut
## les voler... à ses risques).

const PATROL_CAR := preload("res://data/vehicles/patrulla.tres")

var map: IslandMap
## Quartiers simplifiés vus de loin (IslandBuilder.far) : de loin, une boîte.
var far: FarDistricts
## Voitures garées devant le commissariat.
var parked: Array[Vehicle] = []


func _ready() -> void:
	var counts := {}
	for svc in map.services:
		var variant: int = counts.get(svc.kind, 0)
		counts[svc.kind] = variant + 1
		_build(svc, variant)


## `variant` : numéro du bâtiment parmi ceux du même genre (entrepôt 1, 2...).
func _build(svc: IslandMap.Service, variant: int) -> void:
	var root := Node3D.new()
	root.name = ("%s_%d" % [svc.kind, variant]) if svc.name.is_empty() else svc.name.validate_node_name()
	root.transform = svc.transform()
	add_child(root)
	var landmark := LandmarkModel.has_kind(svc.kind)
	var built := LandmarkModel.build(svc.kind, svc.foundation, variant) if landmark 			else ServiceModel.build(svc.kind, svc.foundation)
	var mesh := MeshInstance3D.new()
	mesh.mesh = built["mesh"]
	mesh.visibility_range_end = 700.0 if landmark else 600.0
	mesh.add_to_group(IslandBuilder.STREET_LIGHTS)
	mesh.set_instance_shader_parameter(&"lights_on", 1.0 if DayNight.night > 0.3 else 0.0)
	root.add_child(mesh)
	if far:
		# Jusqu'à ce que son carré simplifié prenne le relais.
		mesh.visibility_range_end = FarDistricts.DETAIL_END
		far.attach_at(mesh, svc.position)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	for pair: Array in built["shapes"]:
		var cs := CollisionShape3D.new()
		cs.shape = pair[0]
		cs.transform = pair[1]
		body.add_child(cs)
	var signs := LandmarkModel.signs(svc.kind, variant) if landmark else ServiceModel.signs(svc.kind)
	var facade_width := (LandmarkModel.size_of(svc.kind) if landmark else ServiceModel.size_of(svc.kind)).x
	for sign: Array in signs:
		var label := Label3D.new()
		var text: String = sign[0]
		label.text = text
		label.font_size = 96
		# Hauteur des lettres : environ 0,7 font_size × pixel_size.
		label.pixel_size = float(sign[2]) / (96.0 * 0.72)
		label.modulate = sign[3]
		label.outline_size = 14
		# Jamais plus large que la façade (Retours 1/5).
		SignFit.fit(label, facade_width - 1.0)
		label.outline_modulate = Color(0.05, 0.05, 0.1)
		label.shaded = false
		label.double_sided = false
		# Les petits textes ne se lisent que de près : on ne les dessine pas de loin.
		label.visibility_range_end = clampf(float(sign[2]) * 400.0, 80.0, 320.0)
		label.position = sign[1]
		label.rotation.y = PI
		root.add_child(label)
	if svc.kind == LandmarkModel.BANQUE:
		add_child(BankVault.create(svc.transform()))
	if svc.kind == LandmarkModel.BANQUE or svc.kind == LandmarkModel.BIJOUTERIE:
		add_child(HeistSite.create(svc))
	for spot in ServiceModel.parking_spots(svc.kind):
		var xf := svc.transform() * spot
		var at := xf.origin
		at.y = map.ground_at(at.x, at.z) + 0.6
		var v := Vehicle.create(PATROL_CAR)
		v.transform = Transform3D(xf.basis, at)
		add_child(v)
		parked.append(v)
