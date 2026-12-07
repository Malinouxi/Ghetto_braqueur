class_name ShopSite
extends Node3D
## Une boutique dans le monde : modèle, collisions, enseigne lumineuse,
## vendeur, et le comptoir où l'héroïne achète (un repère du groupe
## COUNTER_GROUP qu'elle cherche autour d'elle).

const COUNTER_GROUP := &"shop_counter"
## Distance (m) en dessous de laquelle le vendeur est animé.
const ACTIVE_RANGE := 70.0
## Lumière intérieure de la supérette (une lampe de plus à dessiner : seulement de près).
const LIGHT_RANGE := 45.0
## Rayon autour du repère du comptoir dans lequel on peut acheter.
const BUY_RADIUS := 1.4

var shop: IslandMap.Shop
var index := -1
var data: ShopData
var vendor: CharacterVisual
var counter: Marker3D

var _mesh: MeshInstance3D
var _sign: Label3D
var _light: OmniLight3D
var _open := true
var _talking := false


func setup(new_shop: IslandMap.Shop, shop_index: int, vendor_look: CharacterLook) -> void:
	shop = new_shop
	index = shop_index
	data = ShopData.find(shop.id)
	name = "%s_%d" % [shop.id, index]
	transform = shop.transform()
	var kind := shop.kind
	var built := ShopModel.build(data, shop.foundation, shop.step, index * 7919 + 13)

	_mesh = MeshInstance3D.new()
	_mesh.mesh = built["mesh"]
	_mesh.visibility_range_end = 450.0
	add_child(_mesh)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for pair: Array in built["shapes"]:
		var cs := CollisionShape3D.new()
		cs.shape = pair[0]
		cs.transform = pair[1]
		body.add_child(cs)

	_sign = Label3D.new()
	_sign.text = data.sign_text
	_sign.shaded = false
	_sign.double_sided = false
	_sign.outline_size = 10
	_sign.visibility_range_end = 300.0
	if kind == ShopModel.SUPERETTE:
		_sign.font_size = 96
		_sign.pixel_size = minf(0.0095, 6.6 / (data.sign_text.length() * 0.62 * 96.0))
		_sign.position = Vector3(0.0, 3.55, -ShopModel.SUPERETTE_SIZE.z * 0.5 - 0.15)
	else:
		_sign.font_size = 64
		_sign.pixel_size = minf(0.0055, 2.45 / (data.sign_text.length() * 0.62 * 64.0))
		_sign.position = Vector3(0.0, 3.0, -0.9)
	# Le texte d'un Label3D se lit depuis +Z : on le tourne vers la rue.
	_sign.rotation.y = PI
	add_child(_sign)

	vendor = CharacterVisual.new()
	vendor.name = "Vendeur"
	add_child(vendor)
	vendor.setup(vendor_look)
	vendor.position = ShopModel.vendor_spot(kind)
	vendor.rotation.y = ShopModel.vendor_yaw(kind)

	counter = Marker3D.new()
	counter.name = "Comptoir"
	counter.position = ShopModel.buy_spot(kind)
	counter.add_to_group(COUNTER_GROUP)
	counter.set_meta(&"site", self)
	add_child(counter)

	if kind == ShopModel.SUPERETTE:
		_light = OmniLight3D.new()
		_light.position = Vector3(0.0, 3.5, 0.3)
		_light.omni_range = 9.5
		_light.light_energy = 1.3
		_light.light_color = Color(0.9, 1.0, 0.95)
		_light.shadow_enabled = false
		_light.visible = false
		add_child(_light)
	_open = not data.is_open(DayNight.clock)
	_apply_open(not _open)


func is_open() -> bool:
	return data.is_open(DayNight.clock)


## Texte de l'invite quand l'héroïne est au comptoir.
func hint_text() -> String:
	return "Acheter : %s" % data.display_name if is_open() else data.closed_text()


func update(delta: float, distance: float) -> void:
	var open := is_open()
	if open != _open:
		_apply_open(open)
	if _light:
		_light.visible = distance < LIGHT_RANGE
	vendor.visible = open and distance < ACTIVE_RANGE
	if vendor.visible:
		# Il fait la causette quand l'héroïne est au comptoir.
		var talking := distance < 6.0
		if talking != _talking:
			_talking = talking
			vendor.set_pose(CharacterVisual.Pose.TALK if talking else CharacterVisual.Pose.NONE)
		vendor.animate(delta, 0.0)


func _apply_open(open: bool) -> void:
	_open = open
	_sign.modulate = data.sign_color if open else data.sign_color.darkened(0.75)
	_sign.outline_modulate = data.sign_color.darkened(0.55) if open else Color(0, 0, 0, 0.6)
	# Néons, frigos, ampoules et braises : allumés seulement quand c'est ouvert.
	_mesh.set_instance_shader_parameter(&"lights_on", 1.0 if open else 0.0)
	vendor.visible = open
