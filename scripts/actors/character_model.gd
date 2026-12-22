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
	# Le motif du haut voyage dans l'alpha de la seconde couleur.
	_palette_image.set_pixel(EXTRA, row, Color(look.colors[EXTRA], 1.0 - look.motif / 255.0))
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


## Matière d'une pièce (alpha de la couleur du sommet : 1 − numéro / 255) : le
## shader y peint visage, mèches, coutures, boutons ou motif du tissu.
enum Kind { PLAIN, FACE_MAN, FACE_WOMAN, HAIR, SKIN, PANTS, TSHIRT, HAWAI, SHIRT, JACKET, TANK, SKIRT, SHOE, CROP, BELTED }


static func _c(slot: int, bone: int, shade := 0.5, kind := Kind.PLAIN) -> Color:
	return Color(slot / 255.0, bone / 255.0, shade, 1.0 - kind / 255.0)


static func _at(x: float, y: float, z: float, basis := Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, Vector3(x, y, z))


## Volume arrondi à huit pans posé sur des anneaux [y, largeur, profondeur, x, z]
## (du bas vers le haut), éclairé comme une surface lisse. `square` : 0,41 = rond,
## plus = plus carré. `caps` : 1 = fermé en bas, 2 = en haut, 3 = les deux.
static func _loft(kit: MeshKit, rings: Array, color: Color, caps := 3, square := 0.52) -> void:
	var corners: Array[Vector2] = [Vector2(square, -1), Vector2(1, -square), Vector2(1, square), Vector2(square, 1),
			Vector2(-square, 1), Vector2(-1, square), Vector2(-1, -square), Vector2(-square, -1)]
	var count := rings.size()
	var points: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for r in count:
		var ring: Array = rings[r]
		# Pente du volume autour de cet anneau (pour incliner la normale).
		var below: Array = rings[maxi(r - 1, 0)]
		var above: Array = rings[mini(r + 1, count - 1)]
		var rise := maxf(above[0] - below[0], 0.001)
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		for c in corners:
			p.append(Vector3(ring[3] + c.x * ring[1] * 0.5, ring[0], ring[4] + c.y * ring[2] * 0.5))
			var out := Vector2(c.x / maxf(ring[1], 0.01), c.y / maxf(ring[2], 0.01)).normalized()
			var low := Vector2(below[3] + c.x * below[1] * 0.5, below[4] + c.y * below[2] * 0.5)
			var high := Vector2(above[3] + c.x * above[1] * 0.5, above[4] + c.y * above[2] * 0.5)
			n.append(Vector3(out.x, clampf(-(high - low).dot(out) / rise, -2.0, 2.0), out.y).normalized())
		points.append(p)
		normals.append(n)
	for r in count - 1:
		for k in 8:
			var m := (k + 1) % 8
			_tri(kit, points[r][k], points[r + 1][m], points[r + 1][k], normals[r][k], normals[r + 1][m], normals[r + 1][k], color)
			_tri(kit, points[r][k], points[r][m], points[r + 1][m], normals[r][k], normals[r][m], normals[r + 1][m], color)
	for end: int in [0, 1]:
		if caps & (end + 1) == 0:
			continue
		var p := points[0 if end == 0 else count - 1]
		var up := Vector3.DOWN if end == 0 else Vector3.UP
		for k in range(1, 7):
			_tri(kit, p[0], p[k], p[k + 1], up, up, up, color)


## Un triangle avec ses normales, tourné du bon côté (sens horaire vu de dehors).
static func _tri(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, color: Color) -> void:
	var face := (c - a).cross(b - a)
	if face.length_squared() < 1e-14:
		return
	if face.dot(na + nb + nc) < 0.0:
		kit.vertices.append_array([a, c, b])
		kit.normals.append_array([na, nc, nb])
	else:
		kit.vertices.append_array([a, b, c])
		kit.normals.append_array([na, nb, nc])
	kit.colors.append_array([color, color, color])


## Bord avant (z) du volume à la hauteur `y` : pour poser un bijou, un revers.
static func _front(rings: Array, y: float) -> float:
	for r in rings.size() - 1:
		if y <= rings[r + 1][0]:
			var t := clampf((y - rings[r][0]) / (rings[r + 1][0] - rings[r][0]), 0.0, 1.0)
			return lerpf(rings[r][4] - rings[r][2] * 0.5, rings[r + 1][4] - rings[r + 1][2] * 0.5, t)
	var last: Array = rings[-1]
	return last[4] - last[2] * 0.5


static func _top_kind(top: StringName) -> int:
	match top:
		&"nu":
			return Kind.SKIN
		&"hawai":
			return Kind.HAWAI
		&"chemise":
			return Kind.SHIRT
		&"veste":
			return Kind.JACKET
		&"debardeur":
			return Kind.TANK
		&"crop":
			return Kind.CROP
	return Kind.TSHIRT


static func build_mesh(look: CharacterLook) -> ArrayMesh:
	var kit := MeshKit.new()
	var female := look.body == &"femme"
	var heavy := look.body == &"costaud"
	var long_sleeves := look.top == &"chemise" or look.top == &"veste"
	var short_sleeves := look.top == &"tshirt" or look.top == &"hawai"
	var bare_top := look.top == &"nu"
	var skirt := look.bottom == &"jupe"
	var shorts := look.bottom == &"short"
	var cloth := _top_kind(look.top)

	# --- Jambes ---
	for side: float in [-1.0, 1.0]:
		var thigh := Bone.THIGH_L if side < 0.0 else Bone.THIGH_R
		var shin := Bone.SHIN_L if side < 0.0 else Bone.SHIN_R
		var leg_w := 0.15 if female else (0.18 if heavy else 0.16)
		var x := side * 0.09
		var s := side * 0.095
		if skirt:
			_loft(kit, [[0.49, 0.105, 0.115, s, 0.0], [0.7, 0.13, 0.14, x, 0.0]], _c(SKIN, thigh, 0.5, Kind.SKIN), 1)
		elif shorts:
			_loft(kit, [[0.49, 0.105, 0.115, s, 0.0], [0.6, 0.12, 0.13, x, 0.0]], _c(SKIN, thigh, 0.5, Kind.SKIN), 1)
			_loft(kit, [[0.57, 0.155, 0.17, x, 0.0], [0.93, leg_w, 0.185, x, 0.0]], _c(BOTTOM, thigh, 0.5, Kind.PANTS), 1)
		else:
			_loft(kit, [[0.48, 0.125, 0.135, s, 0.0], [0.72, 0.145, 0.16, x, 0.0], [0.93, leg_w, 0.185, x, 0.0]],
					_c(BOTTOM, thigh, 0.5, Kind.PANTS), 1)
		if look.bottom == &"pantalon":
			# Un peu évasé en bas : années 80, pattes comprises.
			_loft(kit, [[0.055, 0.128, 0.15, s, 0.005], [0.3, 0.118, 0.13, s, 0.004], [0.52, 0.124, 0.133, s, 0.0]],
					_c(BOTTOM, shin, 0.5, Kind.PANTS), 2)
		else:
			# Mollet rebondi, cheville fine.
			_loft(kit, [[0.07, 0.07, 0.08, s, 0.008], [0.33, 0.105, 0.125, s, 0.014], [0.51, 0.1, 0.11, s, 0.0]],
					_c(SKIN, shin, 0.5, Kind.SKIN), 2)
		_loft(kit, [[0.0, 0.112, 0.268, s, -0.045], [0.062, 0.1, 0.225, s, -0.032], [0.1, 0.085, 0.11, s, 0.018]],
				_c(SHOES, shin, 0.5, Kind.SHOE))

	# --- Bassin ---
	var hip_w := 0.335 if female else (0.4 if heavy else 0.325)
	var hip_d := 0.2 if female else (0.27 if heavy else 0.195)
	var waist := Vector2(0.255, 0.17) if female else (Vector2(0.4, 0.3) if heavy else Vector2(0.3, 0.19))
	if skirt:
		_loft(kit, [[0.52, 0.43, 0.33, 0.0, 0.0], [0.84, hip_w + 0.02, hip_d + 0.02, 0.0, 0.0], [1.02, waist.x + 0.015, waist.y + 0.015, 0.0, 0.0]],
				_c(BOTTOM, Bone.PELVIS, 0.5, Kind.SKIRT))
	else:
		_loft(kit, [[0.835, hip_w * 0.45, hip_d * 0.6, 0.0, 0.0], [0.925, hip_w, hip_d, 0.0, 0.0], [1.02, waist.x + 0.012, waist.y + 0.012, 0.0, 0.0]],
				_c(BOTTOM, Bone.PELVIS, 0.5, Kind.PANTS if female or bare_top else Kind.BELTED), 2)

	# --- Torse ---
	var rings: Array
	if female:
		rings = [[1.0, 0.255, 0.17, 0.0, 0.0], [1.13, 0.245, 0.165, 0.0, 0.0], [1.285, 0.315, 0.245, 0.0, -0.028], [1.4, 0.355, 0.175, 0.0, 0.0], [1.455, 0.24, 0.13, 0.0, 0.005]]
	elif heavy:
		rings = [[1.0, 0.4, 0.3, 0.0, 0.0], [1.12, 0.43, 0.38, 0.0, -0.035], [1.28, 0.44, 0.31, 0.0, -0.015], [1.4, 0.46, 0.24, 0.0, 0.0], [1.46, 0.3, 0.16, 0.0, 0.005]]
	else:
		rings = [[1.0, 0.3, 0.19, 0.0, 0.0], [1.12, 0.315, 0.195, 0.0, 0.0], [1.3, 0.385, 0.235, 0.0, -0.006], [1.4, 0.41, 0.195, 0.0, 0.0], [1.46, 0.27, 0.14, 0.0, 0.005]]
	if bare_top:
		_loft(kit, rings, _c(SKIN, Bone.TORSO, 0.5, Kind.SKIN))
	else:
		# Débardeur et crop top : le shader y peint la peau (épaules, ventre).
		_loft(kit, rings, _c(TOP, Bone.TORSO, 0.5, cloth), 2)
	if look.top == &"veste":
		# Échancrure de la veste sur le tee-shirt (style Miami Vice).
		var tilt := atan2(_front(rings, 1.18) - _front(rings, 1.4), 0.22)
		kit.add_frustum(Vector2(0.03, 0.02), Vector2(0.12, 0.02), -0.13, 0.13, _c(EXTRA, Bone.TORSO), 0.0, 0.0,
				_at(0, 1.29, (_front(rings, 1.18) + _front(rings, 1.4)) * 0.5 - 0.006, Basis(Vector3.RIGHT, tilt)))
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.045, 0.24, 0.02), _at(side * 0.072, 1.3, (_front(rings, 1.18) + _front(rings, 1.4)) * 0.5 - 0.01,
					Basis(Vector3.RIGHT, tilt) * Basis(Vector3.BACK, side * 0.25)), _c(TOP, Bone.TORSO, 0.4))
	if look.top == &"chemise" or look.top == &"hawai":
		# Col à pointes.
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.075, 0.045, 0.02), _at(side * 0.043, 1.448, -0.068, Basis(Vector3.BACK, side * 0.45) * Basis(Vector3.RIGHT, -0.35)), _c(TOP, Bone.TORSO, 0.56))
	_loft(kit, [[1.42, 0.115, 0.12, 0.0, 0.008], [1.55, 0.095, 0.105, 0.0, 0.004]], _c(SKIN, Bone.TORSO, 0.43), 0)
	if look.chain:
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.085, 0.013, 0.014), _at(side * 0.035, 1.425, _front(rings, 1.425) - 0.001, Basis(Vector3.BACK, side * 0.7)), _c(GOLD, Bone.TORSO))
		kit.add_box(Vector3(0.035, 0.045, 0.015), _at(0, 1.375, _front(rings, 1.375) - 0.012), _c(GOLD, Bone.TORSO))

	# --- Bras ---
	var arm_x := 0.25 if heavy else (0.205 if female else 0.225)
	var thick := 0.08 if female else (0.115 if heavy else 0.1)
	for side: float in [-1.0, 1.0]:
		var upper := Bone.ARM_L if side < 0.0 else Bone.ARM_R
		var lower := Bone.FOREARM_L if side < 0.0 else Bone.FOREARM_R
		var x := side * arm_x
		if long_sleeves:
			_loft(kit, [[1.14, thick, thick, x, 0.0], [1.34, thick + 0.018, thick + 0.022, x, 0.0], [1.425, thick - 0.005, thick, x - side * 0.012, 0.0], [1.45, thick * 0.5, thick * 0.6, x - side * 0.03, 0.0]],
					_c(TOP, upper, 0.5, cloth), 1)
			_loft(kit, [[0.935, thick - 0.012, thick - 0.008, x, 0.0], [1.18, thick, thick, x, 0.0]], _c(TOP, lower, 0.5, cloth))
		else:
			# Sous une manche courte, le haut du bras est caché.
			var arm := [[1.14, thick - 0.018, thick - 0.018, x, 0.0], [1.3, thick, thick + 0.004, x, 0.0], [1.4, thick, thick + 0.002, x - side * 0.008, 0.0], [1.44, thick * 0.45, thick * 0.6, x - side * 0.03, 0.0]]
			_loft(kit, arm.slice(0, 2) if short_sleeves else arm, _c(SKIN, upper, 0.5, Kind.SKIN), 1)
			if short_sleeves:
				_loft(kit, [[1.265, thick + 0.03, thick + 0.034, x, 0.0], [1.4, thick + 0.016, thick + 0.022, x, 0.0], [1.455, thick * 0.55, thick * 0.7, x - side * 0.03, 0.0]],
						_c(TOP, upper, 0.5, cloth))
			_loft(kit, [[0.93, thick - 0.034, thick - 0.03, x, 0.0], [1.1, thick - 0.012, thick - 0.01, x, 0.0], [1.18, thick - 0.018, thick - 0.018, x, 0.0]],
					_c(SKIN, lower, 0.5, Kind.SKIN), 2)
		# Main : paume, doigts repliés, pouce vers l'avant.
		_loft(kit, [[0.835, 0.04, 0.062, x, -0.012], [0.895, 0.05, 0.085, x, -0.005], [0.945, 0.045, 0.055, x, 0.0]], _c(SKIN, lower, 0.5, Kind.SKIN), 1)
		kit.add_box(Vector3(0.024, 0.055, 0.024), _at(x - side * 0.012, 0.888, -0.052, Basis(Vector3.RIGHT, 0.35)), _c(SKIN, lower, 0.47))

	# --- Tête ---
	var y0 := 1.51
	var y1 := 1.74 if female else 1.76
	var width := 0.19 if female else 0.2
	var depth := 0.215 if female else 0.225
	var jaw := 0.09 if female else 0.125
	var skull := [[y0, jaw, 0.12, 0.0, -0.038], [y0 + 0.045, width - (0.045 if female else 0.025), depth - 0.03, 0.0, -0.01],
			[y0 + 0.12, width, depth, 0.0, 0.0], [y1 - 0.04, width, depth, 0.0, 0.0], [y1 + 0.005, width * 0.82, depth * 0.82, 0.0, 0.0]]
	_loft(kit, skull, _c(SKIN, Bone.HEAD, 0.5, Kind.FACE_WOMAN if female else Kind.FACE_MAN), 3, 0.56)
	var half_w := width * 0.5
	var eye_y := EYE_WOMAN if female else EYE_MAN
	# Nez : arête et ailes. Yeux, sourcils et bouche sont peints par le shader.
	var nose := 0.026 if female else 0.034
	kit.add_frustum(Vector2(nose, 0.036), Vector2(nose * 0.55, 0.012), eye_y - 0.055, eye_y + 0.012, _c(SKIN, Bone.HEAD, 0.485), 0.0, -depth * 0.5 - 0.004)
	var ears := not look.hair in [&"long", &"permanente", &"afro"]
	for side: float in ([-1.0, 1.0] if ears else []):
		kit.add_box(Vector3(0.018, 0.05, 0.034), _at(side * (half_w + 0.003), eye_y - 0.015, 0.012), _c(SKIN, Bone.HEAD, 0.46))
	if look.mustache:
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.05, 0.022, 0.018), _at(side * 0.022, eye_y - 0.068, -depth * 0.5 - 0.002, Basis(Vector3.BACK, -side * 0.22)), _c(HAIR, Bone.HEAD, 0.5, Kind.HAIR))
	if look.glasses:
		# Deux verres, un pont, des branches.
		for side: float in [-1.0, 1.0]:
			kit.add_frustum(Vector2(0.058, 0.014), Vector2(0.078, 0.014), eye_y - 0.028, eye_y + 0.022, _c(DARK, Bone.HEAD, 0.62), side * 0.045, -depth * 0.5 - 0.009)
			kit.add_box(Vector3(0.008, 0.012, depth * 0.55), _at(side * (half_w + 0.004), eye_y + 0.012, -depth * 0.25), _c(DARK, Bone.HEAD, 0.6))
		kit.add_box(Vector3(0.17, 0.01, 0.016), _at(0, eye_y + 0.018, -depth * 0.5 - 0.011), _c(GOLD, Bone.HEAD))
	if look.earrings:
		for side: float in [-1.0, 1.0]:
			kit.add_box(Vector3(0.012, 0.05, 0.03), _at(side * (half_w + 0.012), eye_y - 0.066, 0.008), _c(GOLD, Bone.HEAD))
	_add_hair(kit, look.hair, y1, half_w, depth, look.hat != &"")
	_add_hat(kit, look.hat, y1)

	var mesh := kit.commit(material())
	# Les membres bougent hors de la boîte au repos (couché, bras levés...).
	mesh.custom_aabb = AABB(Vector3(-1.2, -0.3, -1.4), Vector3(2.4, 2.6, 2.8))
	return mesh


## Hauteur des yeux (les mêmes dans shaders/character.gdshader).
const EYE_WOMAN := 1.645
const EYE_MAN := 1.655


static func _add_hair(kit: MeshKit, style: StringName, y1: float, half_w: float, depth: float, under_hat: bool) -> void:
	var hair := _c(HAIR, Bone.HEAD, 0.5, Kind.HAIR)
	var back_z := depth * 0.5
	var w := half_w * 2.0
	# Calotte : bas sur la nuque, haut sur le front ; aplatie sous un chapeau.
	var cap := func(volume: float) -> void:
		var top := 0.008 if under_hat else volume
		_loft(kit, [[y1 - 0.055, w + 0.018, depth * 0.96, 0.0, 0.012], [y1 - 0.005, w + 0.024, depth + 0.02, 0.0, 0.004], [y1 + top, w * 0.72, depth * 0.72, 0.0, 0.012]], hair)
		_loft(kit, [[y1 - 0.17, w * 0.8, depth * 0.35, 0.0, back_z * 0.68], [y1 - 0.04, w + 0.016, depth * 0.62, 0.0, back_z * 0.42]], hair, 1)
	match style:
		&"court":
			cap.call(0.045)
			for side: float in [-1.0, 1.0]:
				# Pattes.
				kit.add_box(Vector3(0.012, 0.075, 0.035), _at(side * (half_w + 0.002), y1 - 0.08, -0.018), hair)
		&"mulet":
			cap.call(0.055)
			_loft(kit, [[y1 - 0.32, w * 0.7, 0.05, 0.0, back_z + 0.012], [y1 - 0.2, w * 0.98, 0.075, 0.0, back_z], [y1 - 0.05, w, 0.09, 0.0, back_z - 0.02]], hair, 1)
		&"long":
			cap.call(0.05)
			_loft(kit, [[y1 - 0.38, w * 0.9, 0.05, 0.0, back_z + 0.018], [y1 - 0.2, w + 0.045, 0.09, 0.0, back_z], [y1 - 0.03, w + 0.02, 0.1, 0.0, back_z - 0.02]], hair, 1)
			for side: float in [-1.0, 1.0]:
				_loft(kit, [[y1 - 0.3, 0.03, depth * 0.35, side * (half_w + 0.01), 0.045], [y1 - 0.12, 0.036, depth * 0.55, side * (half_w + 0.012), 0.02], [y1 - 0.02, 0.02, depth * 0.6, side * (half_w + 0.004), 0.01]], hair, 1)
		&"queue":
			cap.call(0.035)
			_loft(kit, [[y1 - 0.34, 0.03, 0.035, 0.0, back_z + 0.075], [y1 - 0.22, 0.085, 0.085, 0.0, back_z + 0.09], [y1 - 0.08, 0.075, 0.08, 0.0, back_z + 0.065], [y1 - 0.02, 0.05, 0.06, 0.0, back_z + 0.02]], hair)
			_loft(kit, [[y1 - 0.055, 0.078, 0.07, 0.0, back_z + 0.028], [y1 - 0.015, 0.07, 0.07, 0.0, back_z + 0.02]], _c(HAT, Bone.HEAD))
		&"afro":
			_loft(kit, [[y1 - 0.13, w + 0.03, depth * 0.62, 0.0, 0.06], [y1 - 0.055, 0.31, 0.285, 0.0, 0.032], [y1 + 0.05, 0.325, 0.32, 0.0, 0.012], [y1 + (0.06 if under_hat else 0.14), 0.19, 0.19, 0.0, 0.015]], hair)
		&"chignon":
			cap.call(0.035)
			_loft(kit, [[y1 - 0.02, 0.06, 0.06, 0.0, back_z + 0.005], [y1 + 0.03, 0.115, 0.115, 0.0, back_z + 0.01], [y1 + 0.075, 0.06, 0.06, 0.0, back_z + 0.005]], hair)
		&"permanente":
			# Permanente : du volume partout, frange bouffante.
			_loft(kit, [[y1 - 0.27, 0.25, 0.13, 0.0, 0.075], [y1 - 0.17, 0.33, 0.19, 0.0, 0.055], [y1 - 0.055, 0.315, 0.225, 0.0, 0.038], [y1 + 0.02, 0.285, 0.275, 0.0, 0.008], [y1 + (0.02 if under_hat else 0.085), 0.17, 0.18, 0.0, 0.012]], hair)
		&"chauve":
			_loft(kit, [[y1 - 0.15, w * 0.85, depth * 0.4, 0.0, back_z * 0.62], [y1 - 0.06, w + 0.014, depth * 0.6, 0.0, back_z * 0.44]], hair)


static func _add_hat(kit: MeshKit, hat: StringName, y1: float) -> void:
	var color := _c(HAT, Bone.HEAD)
	match hat:
		&"casquette":
			_loft(kit, [[y1 - 0.025, 0.225, 0.245, 0.0, 0.0], [y1 + 0.03, 0.23, 0.25, 0.0, 0.0], [y1 + 0.075, 0.13, 0.15, 0.0, 0.005]], color)
			_loft(kit, [[y1 - 0.027, 0.17, 0.16, 0.0, -0.145], [y1 - 0.008, 0.17, 0.15, 0.0, -0.135]], _c(HAT, Bone.HEAD, 0.42))
		&"panama":
			_loft(kit, [[y1 - 0.02, 0.37, 0.39, 0.0, 0.0], [y1 - 0.004, 0.35, 0.37, 0.0, 0.0]], color)
			_loft(kit, [[y1 - 0.005, 0.225, 0.245, 0.0, 0.0], [y1 + 0.025, 0.222, 0.242, 0.0, 0.0]], _c(DARK, Bone.HEAD), 0)
			_loft(kit, [[y1 + 0.02, 0.215, 0.235, 0.0, 0.0], [y1 + 0.1, 0.185, 0.2, 0.0, 0.0], [y1 + 0.115, 0.13, 0.15, 0.0, 0.0]], color, 2)
