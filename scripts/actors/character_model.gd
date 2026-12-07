class_name CharacterModel
extends RefCounted
## Fabrique les maillages des personnages et gère leur palette de couleurs.
##
## Un maillage par silhouette (CharacterLook.mesh_key), partagé et mis en
## cache. Chaque sommet porte dans sa couleur la case de palette, l'os auquel
## il appartient et une nuance : voir shaders/character.gdshader, qui anime les
## membres. Les couleurs de chaque personnage sont une ligne de la texture
## palette : un seul matériau pour toute la foule.

const SHADER := preload("res://shaders/character.gdshader")
const PALETTE_ROWS := 256
## Ligne réservée à l'héroïne.
const PLAYER_ROW := 0

enum Bone { PELVIS, TORSO, HEAD, ARM_L, FOREARM_L, ARM_R, FOREARM_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R }

const SKIN := CharacterLook.Slot.SKIN
const HAIR := CharacterLook.Slot.HAIR
const TOP := CharacterLook.Slot.TOP
const BOTTOM := CharacterLook.Slot.BOTTOM
const SHOES := CharacterLook.Slot.SHOES
const HAT := CharacterLook.Slot.HAT
const DARK := CharacterLook.Slot.DARK
const EXTRA := CharacterLook.Slot.EXTRA
const GOLD := CharacterLook.Slot.GOLD

static var _meshes := {}
static var _material: ShaderMaterial
static var _palette_image: Image
static var _palette_texture: ImageTexture
static var _free_rows: Array[int] = []


## Matériau partagé par tous les personnages.
static func material() -> ShaderMaterial:
	if _material == null:
		_palette_image = Image.create(16, PALETTE_ROWS, false, Image.FORMAT_RGBA8)
		_palette_image.fill(Color.MAGENTA)
		_palette_texture = ImageTexture.create_from_image(_palette_image)
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"palette", _palette_texture)
		for row in range(PALETTE_ROWS - 1, PLAYER_ROW, -1):
			_free_rows.append(row)
	return _material


## Réserve une ligne de palette et y écrit les couleurs. Renvoie la ligne.
static func allocate_row(look: CharacterLook) -> int:
	material()
	var row: int = _free_rows.pop_back() if not _free_rows.is_empty() else randi_range(1, PALETTE_ROWS - 1)
	write_row(row, look)
	return row


static func write_row(row: int, look: CharacterLook) -> void:
	material()
	for slot in look.colors.size():
		_palette_image.set_pixel(slot, row, look.colors[slot])
	_palette_texture.update(_palette_image)


static func free_row(row: int) -> void:
	if row > PLAYER_ROW and not _free_rows.has(row):
		_free_rows.append(row)


static func free_row_count() -> int:
	return _free_rows.size()


## Maillage de la silhouette (mis en cache).
static func mesh_for(look: CharacterLook) -> ArrayMesh:
	var key := look.mesh_key()
	if not _meshes.has(key):
		_meshes[key] = build_mesh(look)
	return _meshes[key]


static func _c(slot: int, bone: int, shade := 0.5) -> Color:
	return Color(slot / 255.0, bone / 255.0, shade, 1.0)


static func _at(x: float, y: float, z: float, basis := Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, Vector3(x, y, z))


static func build_mesh(look: CharacterLook) -> ArrayMesh:
	var kit := MeshKit.new()
	var female := look.body == &"femme"
	var heavy := look.body == &"costaud"
	var long_sleeves := look.top == &"chemise" or look.top == &"veste"
	var short_sleeves := look.top == &"tshirt" or look.top == &"hawai"
	var bare_top := look.top == &"nu"
	var skirt := look.bottom == &"jupe"
	var shorts := look.bottom == &"short"

	# --- Jambes ---
	for side: float in [-1.0, 1.0]:
		var thigh := Bone.THIGH_L if side < 0.0 else Bone.THIGH_R
		var shin := Bone.SHIN_L if side < 0.0 else Bone.SHIN_R
		var thigh_slot := SKIN if skirt else BOTTOM
		var shin_slot := BOTTOM if look.bottom == &"pantalon" else SKIN
		var leg_w := 0.135 if female else 0.15
		kit.add_frustum(Vector2(0.12, 0.13), Vector2(leg_w, 0.16), 0.5, 0.93, _c(thigh_slot, thigh), side * 0.09)
		if shorts:
			# Bas du short un peu plus large.
			kit.add_frustum(Vector2(0.135, 0.145), Vector2(0.14, 0.15), 0.56, 0.62, _c(BOTTOM, thigh, 0.42), side * 0.09)
		kit.add_frustum(Vector2(0.09, 0.1), Vector2(0.115, 0.12), 0.08, 0.51, _c(shin_slot, shin), side * 0.095)
		kit.add_box(Vector3(0.11, 0.085, 0.25), _at(side * 0.095, 0.0425, -0.045), _c(SHOES, shin))
		kit.add_box(Vector3(0.115, 0.022, 0.255), _at(side * 0.095, 0.011, -0.045), _c(SHOES, shin, 0.3))

	# --- Bassin ---
	var hip_w := 0.33 if female else (0.38 if heavy else 0.31)
	kit.add_box(Vector3(hip_w, 0.2, 0.21), _at(0, 0.93, 0), _c(BOTTOM, Bone.PELVIS))
	if skirt:
		kit.add_frustum(Vector2(0.42, 0.32), Vector2(hip_w + 0.01, 0.22), 0.52, 1.0, _c(BOTTOM, Bone.PELVIS))
	elif not female:
		kit.add_box(Vector3(hip_w + 0.01, 0.035, 0.22), _at(0, 1.0, 0), _c(SHOES, Bone.PELVIS, 0.4))

	# --- Torse ---
	var torso_slot := SKIN if bare_top else TOP
	var waist := Vector2(0.3, 0.19)
	var chest := Vector2(0.38, 0.21)
	var shoulders := 0.44
	if female:
		waist = Vector2(0.26, 0.17)
		chest = Vector2(0.32, 0.19)
		shoulders = 0.38
	elif heavy:
		waist = Vector2(0.4, 0.3)
		chest = Vector2(0.43, 0.25)
		shoulders = 0.48
	if look.top == &"crop":
		# Ventre à l'air.
		kit.add_frustum(waist, waist.lerp(chest, 0.3), 1.0, 1.13, _c(SKIN, Bone.TORSO))
		kit.add_frustum(waist.lerp(chest, 0.3) + Vector2(0.01, 0.01), chest, 1.13, 1.44, _c(TOP, Bone.TORSO))
	else:
		kit.add_frustum(waist, chest, 1.0, 1.44, _c(torso_slot, Bone.TORSO))
	var shoulder_slot := SKIN if (bare_top or look.top == &"debardeur" or look.top == &"crop") else TOP
	kit.add_box(Vector3(shoulders, 0.08, chest.y - 0.01), _at(0, 1.405, 0), _c(shoulder_slot, Bone.TORSO))
	if look.top == &"debardeur" or look.top == &"crop":
		# Bretelles.
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.05, 0.085, chest.y + 0.004), _at(side * 0.09, 1.41, 0), _c(TOP, Bone.TORSO))
	if female:
		kit.add_box(Vector3(0.27, 0.11, 0.07), _at(0, 1.3, -chest.y * 0.5 - 0.01), _c(torso_slot if look.top != &"nu" else TOP, Bone.TORSO))
	if heavy:
		kit.add_box(Vector3(0.32, 0.22, 0.1), _at(0, 1.13, -waist.y * 0.5 - 0.02), _c(torso_slot, Bone.TORSO))
	var front := func(y: float) -> float:
		return -lerpf(waist.y, chest.y, clampf((y - 1.0) / 0.44, 0.0, 1.0)) * 0.5
	if look.top == &"veste":
		# Échancrure de la veste sur le tee-shirt (style Miami Vice).
		kit.add_frustum(Vector2(0.03, 0.02), Vector2(0.13, 0.02), 1.16, 1.43, _c(EXTRA, Bone.TORSO), 0.0, front.call(1.3) - 0.003)
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.05, 0.22, 0.02), _at(side * 0.085, 1.3, front.call(1.3) - 0.008, Basis(Vector3.BACK, side * 0.25)), _c(TOP, Bone.TORSO, 0.42))
	if look.top == &"hawai":
		# Fleurs sur la chemise.
		var spots := [Vector2(-0.1, 1.08), Vector2(0.08, 1.15), Vector2(-0.04, 1.27), Vector2(0.11, 1.33), Vector2(-0.12, 1.38), Vector2(0.02, 1.05)]
		for spot: Vector2 in spots:
			kit.add_box(Vector3(0.05, 0.05, 0.012), _at(spot.x, spot.y, front.call(spot.y) - 0.004), _c(EXTRA, Bone.TORSO))
			kit.add_box(Vector3(0.05, 0.05, 0.012), _at(-spot.x, spot.y + 0.03, -front.call(spot.y) + 0.004), _c(EXTRA, Bone.TORSO))
	if look.top == &"chemise":
		kit.add_box(Vector3(0.12, 0.03, 0.02), _at(0, 1.43, front.call(1.43) - 0.005), _c(TOP, Bone.TORSO, 0.4))
	kit.add_box(Vector3(0.1, 0.1, 0.1), _at(0, 1.48, 0), _c(SKIN, Bone.TORSO))
	if look.chain:
		kit.add_box(Vector3(0.15, 0.02, 0.02), _at(0, 1.44, front.call(1.44) - 0.002), _c(GOLD, Bone.TORSO))
		kit.add_box(Vector3(0.035, 0.045, 0.015), _at(0, 1.39, front.call(1.39) - 0.008), _c(GOLD, Bone.TORSO))

	# --- Bras ---
	var arm_x := 0.25 if heavy else (0.215 if female else 0.225)
	for side: float in [-1.0, 1.0]:
		var upper := Bone.ARM_L if side < 0.0 else Bone.ARM_R
		var lower := Bone.FOREARM_L if side < 0.0 else Bone.FOREARM_R
		var x := side * arm_x
		var thick := 0.085 if female else 0.1
		if long_sleeves:
			kit.add_frustum(Vector2(thick - 0.01, thick - 0.01), Vector2(thick, thick), 1.16, 1.44, _c(TOP, upper), x)
			kit.add_frustum(Vector2(thick - 0.02, thick - 0.015), Vector2(thick - 0.01, thick - 0.01), 0.94, 1.17, _c(TOP, lower), x)
		else:
			var sleeve := TOP if short_sleeves else SKIN
			kit.add_frustum(Vector2(thick - 0.015, thick - 0.015), Vector2(thick - 0.008, thick - 0.008), 1.16, 1.3, _c(SKIN, upper), x)
			kit.add_frustum(Vector2(thick + 0.005, thick + 0.005), Vector2(thick + 0.01, thick + 0.01), 1.29, 1.44, _c(sleeve, upper), x)
			kit.add_frustum(Vector2(thick - 0.025, thick - 0.02), Vector2(thick - 0.015, thick - 0.015), 0.94, 1.17, _c(SKIN, lower), x)
		kit.add_box(Vector3(0.065, 0.1, 0.085), _at(x, 0.885, -0.005), _c(SKIN, lower))

	# --- Tête ---
	var y0 := 1.51
	var y1 := 1.74 if female else 1.76
	var head0 := Vector2(0.16, 0.18) if female else Vector2(0.17, 0.19)
	var head1 := Vector2(0.19, 0.21) if female else Vector2(0.2, 0.22)
	kit.add_frustum(head0, head1, y0, y1, _c(SKIN, Bone.HEAD))
	var face := func(y: float) -> float:
		return -lerpf(head0.y, head1.y, clampf((y - y0) / (y1 - y0), 0.0, 1.0)) * 0.5
	var half_w := head1.x * 0.5
	var eye_y := y0 + (y1 - y0) * 0.6
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.034, 0.03, 0.02), _at(side * 0.047, eye_y, face.call(eye_y) - 0.002), _c(DARK, Bone.HEAD))
		kit.add_box(Vector3(0.05, 0.013, 0.016), _at(side * 0.048, eye_y + 0.035, face.call(eye_y + 0.035) - 0.002), _c(HAIR, Bone.HEAD))
	kit.add_box(Vector3(0.03, 0.05, 0.03), _at(0, eye_y - 0.035, face.call(eye_y - 0.035) - 0.01), _c(SKIN, Bone.HEAD, 0.44))
	kit.add_box(Vector3(0.06, 0.012, 0.012), _at(0, y0 + 0.055, face.call(y0 + 0.055) - 0.001), _c(SKIN, Bone.HEAD, 0.28))
	if look.mustache:
		kit.add_box(Vector3(0.085, 0.024, 0.016), _at(0, y0 + 0.077, face.call(y0 + 0.077) - 0.005), _c(HAIR, Bone.HEAD))
	if look.glasses:
		kit.add_box(Vector3(0.18, 0.045, 0.02), _at(0, eye_y, face.call(eye_y) - 0.01), _c(DARK, Bone.HEAD, 0.6))
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.01, 0.014, 0.19), _at(side * (half_w + 0.004), eye_y + 0.01, 0.0), _c(DARK, Bone.HEAD, 0.6))
	if look.earrings:
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.018, 0.045, 0.018), _at(side * (half_w + 0.006), y0 + 0.07, 0.0), _c(GOLD, Bone.HEAD))
	_add_hair(kit, look.hair, y1, half_w, head1.y)
	_add_hat(kit, look.hat, y1)

	var mesh := kit.commit(material())
	# Les membres bougent hors de la boîte au repos (couché, bras levés...).
	mesh.custom_aabb = AABB(Vector3(-1.2, -0.3, -1.4), Vector3(2.4, 2.6, 2.8))
	return mesh


static func _add_hair(kit: MeshKit, style: StringName, y1: float, half_w: float, depth: float) -> void:
	var hair := _c(HAIR, Bone.HEAD)
	var back_z := depth * 0.5
	var cap := func() -> void:
		kit.add_box(Vector3(half_w * 2.0 + 0.015, 0.055, depth + 0.015), _at(0, y1 + 0.017, 0.0), hair)
		kit.add_box(Vector3(half_w * 2.0 + 0.01, 0.14, 0.04), _at(0, y1 - 0.08, back_z), hair)
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.02, 0.07, depth * 0.75), _at(side * (half_w + 0.004), y1 - 0.045, depth * 0.1), hair)
	match style:
		&"court":
			cap.call()
		&"mulet":
			cap.call()
			kit.add_box(Vector3(half_w * 1.9, 0.25, 0.045), _at(0, y1 - 0.17, back_z + 0.012), hair)
		&"long":
			cap.call()
			kit.add_box(Vector3(half_w * 2.0 + 0.02, 0.36, 0.05), _at(0, y1 - 0.18, back_z + 0.005), hair)
			for side: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.03, 0.25, depth * 0.7), _at(side * (half_w + 0.012), y1 - 0.12, depth * 0.12), hair)
			kit.add_box(Vector3(half_w * 2.0, 0.04, 0.03), _at(0, y1 - 0.02, -depth * 0.5 - 0.005), hair)
		&"queue":
			cap.call()
			var tilt := Basis(Vector3.RIGHT, -0.35)
			var top := Vector3(0, y1 - 0.04, back_z + 0.02)
			kit.add_box(Vector3(0.065, 0.26, 0.065), Transform3D(tilt, top + tilt * Vector3(0, -0.13, 0)), hair)
			kit.add_box(Vector3(0.08, 0.035, 0.08), _at(0, y1 - 0.045, back_z + 0.03), _c(HAT, Bone.HEAD))
			kit.add_box(Vector3(half_w * 2.0, 0.035, 0.03), _at(0, y1 - 0.015, -depth * 0.5 - 0.005), hair)
		&"afro":
			kit.add_frustum(Vector2(0.29, 0.3), Vector2(0.26, 0.27), y1 - 0.1, y1 + 0.12, hair, 0.0, 0.025)
			kit.add_box(Vector3(0.25, 0.12, 0.06), _at(0, y1 - 0.13, back_z + 0.01), hair)
		&"chignon":
			cap.call()
			kit.add_box(Vector3(0.1, 0.09, 0.1), _at(0, y1 + 0.02, back_z - 0.01), hair)
		&"permanente":
			kit.add_frustum(Vector2(0.3, depth + 0.06), Vector2(0.25, depth + 0.03), y1 - 0.22, y1 + 0.07, hair, 0.0, 0.04)
			kit.add_box(Vector3(half_w * 2.0, 0.05, 0.04), _at(0, y1 - 0.015, -depth * 0.5 - 0.005), hair)
		&"chauve":
			for side: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.025, 0.05, depth * 0.6), _at(side * (half_w + 0.004), y1 - 0.08, depth * 0.15), hair)
			kit.add_box(Vector3(half_w * 2.0, 0.05, 0.03), _at(0, y1 - 0.08, back_z + 0.005), hair)


static func _add_hat(kit: MeshKit, hat: StringName, y1: float) -> void:
	var color := _c(HAT, Bone.HEAD)
	match hat:
		&"casquette":
			kit.add_box(Vector3(0.23, 0.07, 0.245), _at(0, y1 + 0.025, 0.0), color)
			kit.add_box(Vector3(0.18, 0.016, 0.11), _at(0, y1 + 0.0, -0.165), color)
		&"panama":
			kit.add_box(Vector3(0.36, 0.016, 0.36), _at(0, y1 + 0.005, 0.0), color)
			kit.add_frustum(Vector2(0.22, 0.22), Vector2(0.19, 0.19), y1, y1 + 0.11, color)
			kit.add_box(Vector3(0.225, 0.025, 0.225), _at(0, y1 + 0.025, 0.0), _c(DARK, Bone.HEAD))
