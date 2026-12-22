class_name StoreFittings
extends RefCounted
## L'aménagement des magasins d'après la 1.9, dans les murs de la supérette
## (ShopModel._build_store) : l'armurerie (vitrine à pistolets, râteliers,
## stand de tir, caisses de munitions) et la boutique de vêtements (portants,
## cabines d'essayage, miroirs, mannequins en vitrine).
##
## Repère : celui de ShopModel (plancher en y = 0, la façade en −Z).

const ARMORY_BUY := Vector3(1.4, 0.0, 0.75)
const ARMORY_VENDOR := Vector3(1.4, 0.0, 3.0)
## Dos du comptoir de l'armurerie, et cloison du stand de tir.
const COUNTER_Z := 1.75
const LANE_X := -3.2

const WALNUT := Color(0.36, 0.23, 0.14)
const PEG := Color(0.55, 0.45, 0.32)
const OLIVE := Color(0.33, 0.36, 0.22)
const BRASS := Color(0.85, 0.66, 0.25)
const STEEL := Color(0.62, 0.64, 0.66)
const DARK := Color(0.1, 0.09, 0.12)
const PAPER := Color(0.93, 0.9, 0.82)
const CHROME := Color(0.8, 0.8, 0.84)

## Mannequins de la vitrine (repère du magasin), le regard vers la rue.
const MANNEQUINS: Array[Vector3] = [Vector3(-4.7, 0.25, -4.15), Vector3(-3.0, 0.25, -4.15), Vector3(-1.3, 0.25, -4.15)]


## Les deux couleurs du damier.
static func tiles(kind: StringName) -> Array[Color]:
	match kind:
		ShopModel.ARMORY:
			return [Color(0.4, 0.3, 0.21), Color(0.34, 0.25, 0.17)]
		ShopModel.CLOTHES:
			return [Color(0.95, 0.93, 0.92), Color(0.93, 0.62, 0.74)]
	return [ShopModel.WHITE, Color(0.16, 0.15, 0.2)]


## Clients : [position, cap].
static func customers(kind: StringName) -> Array:
	if kind == ShopModel.ARMORY:
		return [[Vector3(-4.5, 0, -1.75), PI], [Vector3(4.6, 0, -0.6), -PI * 0.5]]
	return [[Vector3(-2.35, 0, 0.6), PI * 0.5], [Vector3(-4.85, 0, 1.6), PI * 0.5], [Vector3(0.1, 0, 0.2), PI * 0.5]]


## Écriteaux du dedans : [texte, position, hauteur des lettres, couleur].
static func signs(kind: StringName, data: ShopData) -> Array:
	if kind == ShopModel.ARMORY:
		return [
			["ARMAS · MUNICIÓN · CONSEJOS", Vector3(1.2, 3.62, 4.6), 0.26, data.sign_color.lightened(0.15)],
			["STAND DE TIR", Vector3(-4.5, 2.95, -1.3), 0.24, Color(1.0, 0.85, 0.3)],
		]
	return [
		["PROBADORES · CABINES", Vector3(-0.4, 2.75, 3.05), 0.22, data.sign_color.lightened(0.2)],
		["REBAJAS : −50 % SUR LES DEUX PRIX", Vector3(-0.4, 3.35, 4.6), 0.2, PAPER],
	]


# --- Armurerie -----------------------------------------------------------------

static func armory(parts: Dictionary, data: ShopData, step: float) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var glass: MeshKit = parts["glass"]
	var hx := ShopModel.SUPERETTE_SIZE.x * 0.5
	var hz := ShopModel.SUPERETTE_SIZE.z * 0.5
	var back := hz - ShopModel.WALL
	var side := hx - ShopModel.WALL
	# Lambris de noyer au bas des murs.
	_box(kit, Vector3(side * 2.0, 1.0, 0.04), Vector3(0, 0.5, back - 0.02), WALNUT)
	for s: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.04, 1.0, back * 2.0), Vector3(s * (side - 0.02), 0.5, 0), WALNUT)
	# Comptoir-vitrine : socle, pistolets sur du velours, plateau de verre.
	var length := 6.6
	var cx := 1.35
	_box(kit, Vector3(length, 0.62, 0.7), Vector3(cx, 0.31, COUNTER_Z), WALNUT)
	_box(kit, Vector3(length - 0.1, 0.03, 0.62), Vector3(cx, 0.64, COUNTER_Z), Color(0.5, 0.05, 0.1))
	_box(glass, Vector3(length, 0.38, 0.04), Vector3(cx, 0.83, COUNTER_Z - 0.33), Color(0.7, 0.85, 0.9))
	for i in 5:
		_box(kit, Vector3(0.05, 0.4, 0.05), Vector3(cx - length * 0.5 + length * i / 4.0, 0.83, COUNTER_Z - 0.32), BRASS)
	_box(kit, Vector3(length + 0.1, 0.05, 0.3), Vector3(cx, 1.05, COUNTER_Z + 0.22), WALNUT.lightened(0.12))
	_box(glass, Vector3(length + 0.1, 0.03, 0.5), Vector3(cx, 1.05, COUNTER_Z - 0.15), Color(0.7, 0.85, 0.9))
	_box(lights, Vector3(length - 0.3, 0.02, 0.03), Vector3(cx, 1.02, COUNTER_Z - 0.28), Color(1.0, 0.9, 0.7))
	ShopModel._shape(parts, Vector3(length, 1.1, 0.75), Vector3(cx, 0.55, COUNTER_Z))
	# Retour du comptoir jusqu'au mur : on ne passe pas derrière.
	ShopModel._solid(parts, Vector3(side - 4.65, 1.08, 0.7), Vector3((side + 4.65) * 0.5, 0.54, COUNTER_Z), WALNUT)
	# Couchées sur le velours, à plat (le dessus de l'arme vers la rue).
	var flat := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)
	var small: Array = [&"pistolet", &"pistolet_or", &"pm", &"pistolet", &"grenade", &"pistolet_or", &"pm"]
	for i in small.size():
		_gun(kit, small[i], Transform3D(flat.scaled(Vector3.ONE * 1.35), Vector3(cx - 2.7 + i * 0.9, 0.7, COUNTER_Z - 0.02)))
	# Caisse enregistreuse et clochette.
	_box(kit, Vector3(0.45, 0.3, 0.4), Vector3(3.6, 1.24, COUNTER_Z + 0.1), DARK)
	_box(lights, Vector3(0.3, 0.09, 0.02), Vector3(3.6, 1.32, COUNTER_Z - 0.11), Color(0.3, 1.0, 0.4))
	kit.add_cylinder(0.06, 0.02, 0.06, 8, Transform3D(Basis.IDENTITY, Vector3(0.3, 1.1, COUNTER_Z - 0.1)), BRASS)
	# Râtelier : panneau perforé éclairé, les longues armes en rang.
	_box(kit, Vector3(7.4, 2.15, 0.06), Vector3(1.6, 2.15, back - 0.05), PEG)
	for k in 3:
		_box(kit, Vector3(7.4, 0.04, 0.03), Vector3(1.6, 1.5 + k * 0.62, back - 0.09), PEG.darkened(0.25))
	_box(lights, Vector3(7.0, 0.05, 0.12), Vector3(1.6, 3.2, back - 0.2), Color(1.0, 0.92, 0.75))
	var rack: Array = [
		[&"pompe", -1.1, 2.78], [&"fusil_chasse", 0.75, 2.78], [&"harpon", 2.7, 2.78], [&"batte", 4.6, 2.5],
		[&"roquettes", -0.6, 2.05], [&"lance_flammes", 1.6, 2.1], [&"minigun", 3.5, 2.1],
		[&"pm", -1.5, 1.45], [&"pistolet", -0.6, 1.45], [&"pompe", 0.9, 1.45], [&"fusil_chasse", 2.8, 1.45], [&"pm", 4.4, 1.45],
	]
	for slot: Array in rack:
		_gun(kit, slot[0], Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 1.45), Vector3(float(slot[1]) + 0.35, slot[2], back - 0.16)))
	# Meuble bas derrière le vendeur : tiroirs et boîtes de balles.
	_box(kit, Vector3(7.2, 0.95, 0.4), Vector3(1.6, 0.48, back - 0.22), WALNUT.darkened(0.2))
	for i in 12:
		_box(kit, Vector3(0.5, 0.2, 0.02), Vector3(-1.65 + i * 0.59, 0.72, back - 0.43), WALNUT)
		_box(kit, Vector3(0.1, 0.03, 0.03), Vector3(-1.65 + i * 0.59, 0.72, back - 0.45), BRASS)
	# Stand de tir : cloison vitrée, pas de tir, deux cibles éclairées.
	var lane_from := -0.9
	var lane_mid := (lane_from + back) * 0.5
	_box(kit, Vector3(0.14, 1.1, back - lane_from), Vector3(LANE_X, 0.55, lane_mid), data.color.darkened(0.3))
	_box(glass, Vector3(0.05, 1.3, back - lane_from), Vector3(LANE_X, 1.75, lane_mid), Color(0.65, 0.8, 0.85))
	_box(kit, Vector3(0.14, 0.12, back - lane_from), Vector3(LANE_X, 2.45, lane_mid), data.color.darkened(0.3))
	ShopModel._shape(parts, Vector3(0.16, 2.5, back - lane_from), Vector3(LANE_X, 1.25, lane_mid))
	var lane_width := side + LANE_X
	var lane_cx := (LANE_X - side) * 0.5
	ShopModel._solid(parts, Vector3(lane_width, 1.0, 0.5), Vector3(lane_cx, 0.5, lane_from), WALNUT)
	_box(kit, Vector3(lane_width, 0.04, 0.56), Vector3(lane_cx, 1.02, lane_from), OLIVE)
	ShopModel._shape(parts, Vector3(lane_width, 2.5, 0.2), Vector3(lane_cx, 1.25, lane_from + 0.15))
	_gun(kit, &"pistolet", Transform3D(flat.scaled(Vector3.ONE * 1.2), Vector3(lane_cx + 0.5, 1.07, lane_from)))
	for k in 6:
		kit.add_cylinder(0.012, 0.012, 0.03, 5, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(lane_cx - 0.9 + k * 0.11, 1.05, lane_from - 0.1 + (k % 3) * 0.06)), BRASS)
	_box(kit, Vector3(lane_width - 0.1, 2.6, 0.12), Vector3(lane_cx, 1.3, back - 0.1), Color(0.2, 0.2, 0.22))
	_box(lights, Vector3(lane_width - 0.4, 0.06, 0.1), Vector3(lane_cx, 2.7, back - 0.35), Color(1.0, 0.95, 0.8))
	for x: float in [lane_cx - 0.6, lane_cx + 0.6]:
		_target(kit, Vector3(x, 1.5, back - 0.2))
	# Étagères à munitions contre le mur de droite, caisses vertes par terre.
	for level in 4:
		_box(kit, Vector3(0.42, 0.04, 3.6), Vector3(side - 0.24, 0.35 + level * 0.55, -1.6), WALNUT)
	for z: float in [-3.4, -1.6, 0.2]:
		_box(kit, Vector3(0.42, 2.05, 0.05), Vector3(side - 0.24, 1.02, z), WALNUT.darkened(0.2))
	ShopModel._shape(parts, Vector3(0.5, 2.0, 3.7), Vector3(side - 0.24, 1.0, -1.6))
	var colors: Array[Color] = [Color(0.75, 0.15, 0.1), OLIVE, Color(0.85, 0.7, 0.25), Color(0.25, 0.3, 0.45)]
	for level in 4:
		for i in 9:
			if (level * 5 + i * 3) % 7 == 0:
				continue
			var c := colors[(level * 2 + i / 2) % colors.size()]
			_box(kit, Vector3(0.3, 0.2 + 0.06 * (i % 3), 0.3), Vector3(side - 0.26, 0.48 + level * 0.55 + 0.03 * (i % 3), -3.2 + i * 0.4), c)
			_box(kit, Vector3(0.01, 0.06, 0.2), Vector3(side - 0.415, 0.48 + level * 0.55, -3.2 + i * 0.4), PAPER)
	for spot: Array in [[Vector3(-5.2, 0, -3.9), 0.0], [Vector3(-4.2, 0, -4.1), 0.2], [Vector3(-5.1, 0.42, -3.95), 0.35]]:
		_ammo_crate(kit, spot[0], spot[1])
	ShopModel._shape(parts, Vector3(2.0, 0.9, 0.9), Vector3(-4.7, 0.45, -4.0))
	# Gilet pare-balles sur un buste, dans la vitrine de droite.
	_vest(parts, Vector3(4.4, 0.0, -4.0), Color(0.2, 0.22, 0.25))
	_vest(parts, Vector3(-2.6, 0.0, -4.0), OLIVE)
	# Tapis, tête de crocodile au mur (Paco dit que c'est son ex-associé).
	_box(kit, Vector3(3.4, 0.015, 2.2), Vector3(1.4, 0.014, 0.1), Color(0.45, 0.1, 0.12))
	_box(kit, Vector3(3.0, 0.017, 1.8), Vector3(1.4, 0.015, 0.1), Color(0.6, 0.2, 0.16))
	var croc := Vector3(side - 0.1, 2.9, -1.6)
	_box(kit, Vector3(0.06, 0.6, 0.7), croc, WALNUT)
	_box(kit, Vector3(0.8, 0.14, 0.34), croc + Vector3(-0.42, 0.06, 0), Color(0.25, 0.4, 0.2))
	_box(kit, Vector3(0.74, 0.08, 0.3), croc + Vector3(-0.38, -0.12, 0), Color(0.3, 0.46, 0.24))
	for k in 6:
		_box(kit, Vector3(0.03, 0.05, 0.03), croc + Vector3(-0.25 - k * 0.1, -0.04, 0.12), PAPER)
	for z: float in [-0.1, 0.1]:
		_box(kit, Vector3(0.1, 0.08, 0.08), croc + Vector3(-0.15, 0.17, z), Color(0.95, 0.8, 0.2))
	_outside(parts, data, step, true)


## Vraie arme (WeaponModel), posée ou accrochée.
static func _gun(kit: MeshKit, id: StringName, xf: Transform3D) -> void:
	var gun := WeaponModel.kit_of(id)
	if gun:
		kit.append(gun, xf)


## Silhouette de tir : papier, bonhomme noir, impacts.
static func _target(kit: MeshKit, at: Vector3) -> void:
	_box(kit, Vector3(0.8, 1.2, 0.02), at, PAPER)
	_box(kit, Vector3(0.24, 0.28, 0.022), at + Vector3(0, 0.36, -0.002), DARK)
	_box(kit, Vector3(0.52, 0.62, 0.022), at + Vector3(0, -0.12, -0.002), DARK)
	kit.add_cylinder(0.14, 0.14, 0.026, 12, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + Vector3(0, -0.06, -0.004)), PAPER)
	kit.add_cylinder(0.07, 0.07, 0.03, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + Vector3(0, -0.06, -0.006)), Color(0.85, 0.12, 0.1))
	for k in 5:
		_box(kit, Vector3(0.03, 0.03, 0.024), at + Vector3(-0.2 + (k * 7 % 5) * 0.1, -0.2 + (k * 3 % 5) * 0.13, -0.008), Color(0.55, 0.5, 0.42))


static func _ammo_crate(kit: MeshKit, at: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.2, 0))
	kit.add_box(Vector3(0.95, 0.4, 0.5), xf, OLIVE)
	for y: float in [-0.12, 0.12]:
		kit.add_box(Vector3(0.97, 0.05, 0.52), xf * Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), OLIVE.darkened(0.3))
	kit.add_box(Vector3(0.4, 0.09, 0.53), xf, Color(0.95, 0.8, 0.2))


## Gilet pare-balles sur un buste de couturière.
static func _vest(parts: Dictionary, at: Vector3, color: Color) -> void:
	var kit: MeshKit = parts["main"]
	kit.add_cylinder(0.2, 0.2, 0.04, 10, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.02, 0)), DARK)
	kit.add_cylinder(0.025, 0.025, 1.0, 6, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.5, 0)), CHROME)
	var body := Transform3D(Basis.IDENTITY, at)
	kit.add_frustum(Vector2(0.34, 0.24), Vector2(0.44, 0.28), 0.95, 1.4, color, 0, 0, body)
	kit.add_frustum(Vector2(0.44, 0.28), Vector2(0.26, 0.2), 1.4, 1.55, color, 0, 0, body)
	kit.add_cylinder(0.06, 0.07, 0.14, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.6, 0)), Color(0.85, 0.75, 0.62))
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.15, 0.13, 0.05), at + Vector3(side * 0.1, 1.05, -0.15), color.darkened(0.25))
		_box(kit, Vector3(0.05, 0.36, 0.04), at + Vector3(side * 0.13, 1.35, -0.14), color.darkened(0.35))
	_box(kit, Vector3(0.24, 0.07, 0.03), at + Vector3(0, 1.24, -0.145), PAPER)
	ShopModel._shape(parts, Vector3(0.4, 1.6, 0.4), at + Vector3(0, 0.8, 0))


# --- Vêtements -----------------------------------------------------------------

static func clothes(parts: Dictionary, data: ShopData, step: float, rng: RandomNumberGenerator) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var hx := ShopModel.SUPERETTE_SIZE.x * 0.5
	var hz := ShopModel.SUPERETTE_SIZE.z * 0.5
	var back := hz - ShopModel.WALL
	var side := hx - ShopModel.WALL
	var accent := data.sign_color
	# Caisse arrondie à droite de l'entrée (mêmes places qu'à la supérette).
	ShopModel._solid(parts, Vector3(1.0, 1.05, 2.8), Vector3(4.1, 0.525, -2.4), Color(0.95, 0.94, 0.92))
	for k in 7:
		_box(kit, Vector3(0.03, 0.95, 0.06), Vector3(3.585, 0.52, -3.6 + k * 0.4), accent)
	_box(kit, Vector3(1.15, 0.05, 2.95), Vector3(4.1, 1.075, -2.4), accent.darkened(0.15))
	_box(kit, Vector3(0.45, 0.3, 0.45), Vector3(4.25, 1.25, -1.5), Color(0.25, 0.25, 0.28))
	_box(lights, Vector3(0.3, 0.1, 0.02), Vector3(4.25, 1.38, -1.27), Color(0.3, 1.0, 0.4))
	# Sacs de la maison et boîtes à chapeau derrière la caisse.
	_box(kit, Vector3(0.35, 0.05, 2.6), Vector3(side - 0.18, 1.35, -2.4), WALNUT)
	for k in 5:
		var z := -3.4 + k * 0.5
		if k % 2 == 0:
			kit.add_cylinder(0.15, 0.15, 0.18, 10, Transform3D(Basis.IDENTITY, Vector3(side - 0.18, 1.47, z)), accent.lightened(0.3))
		else:
			_box(kit, Vector3(0.14, 0.32, 0.26), Vector3(side - 0.18, 1.54, z), PAPER)
	# Portants chromés, vêtements serrés en dégradé de couleurs.
	var palette: Array[Color] = CharacterLook.NEON + CharacterLook.PASTEL + CharacterLook.PLAIN
	for rail: Array in [[-3.6, -1.6, 2.4], [-1.2, -1.6, 2.4], [1.25, -0.6, 2.0]]:
		_rail(parts, rng, float(rail[0]), float(rail[1]), float(rail[2]), palette)
	# Mur de gauche : casiers de pulls pliés, barre du haut, chaussures.
	for level in 4:
		_box(kit, Vector3(0.42, 0.04, 6.4), Vector3(-side + 0.22, 0.45 + level * 0.5, 0.2), Color(0.97, 0.96, 0.94))
	for k in 5:
		_box(kit, Vector3(0.42, 2.0, 0.04), Vector3(-side + 0.22, 1.0, -3.0 + k * 1.6), Color(0.97, 0.96, 0.94))
	ShopModel._shape(parts, Vector3(0.5, 2.0, 6.5), Vector3(-side + 0.22, 1.0, 0.2))
	for level in 4:
		for i in 12:
			var z := -2.75 + i * 0.53
			var c := palette[rng.randi() % palette.size()]
			if level == 0:
				for foot: float in [-0.06, 0.06]:
					_box(kit, Vector3(0.26, 0.09, 0.09), Vector3(-side + 0.24, 0.1, z + foot), c.darkened(0.2))
			else:
				for fold in 3:
					_box(kit, Vector3(0.32, 0.08, 0.36), Vector3(-side + 0.23, 0.01 + level * 0.5 + fold * 0.09, z), c.darkened(fold * 0.12))
	# Cabines d'essayage au fond : cloisons, rideaux entrouverts, tringle.
	for k in 4:
		ShopModel._solid(parts, Vector3(0.08, 2.4, 1.5), Vector3(-2.65 + k * 1.5, 1.2, back - 0.75), Color(0.97, 0.94, 0.95))
	_box(kit, Vector3(4.6, 0.06, 0.06), Vector3(-0.4, 2.36, back - 1.48), BRASS)
	for k in 3:
		var x0 := -2.6 + k * 1.5
		var wide := 1.35 if k != 1 else 0.55
		for fold in 7:
			_box(kit, Vector3(wide / 7.0, 2.1, 0.06 + 0.05 * (fold % 2)), Vector3(x0 + wide * (fold + 0.5) / 7.0, 1.28, back - 1.48), accent.darkened(0.12 * (fold % 2)))
		if k != 1:
			ShopModel._shape(parts, Vector3(1.4, 2.3, 0.1), Vector3(x0 + 0.7, 1.15, back - 1.48))
	_box(kit, Vector3(1.3, 1.9, 0.03), Vector3(-0.4, 1.2, back - 0.03), Color(0.78, 0.88, 0.93))
	# Grand miroir à ampoules et banquette, à droite des cabines.
	_mirror(kit, lights, Vector3(side - 0.03, 1.35, 1.2), Vector2(1.6, 2.0))
	_mirror(kit, lights, Vector3(side - 0.03, 1.35, 3.4), Vector2(1.2, 2.0))
	ShopModel._solid(parts, Vector3(1.6, 0.42, 0.7), Vector3(3.6, 0.21, 3.6), accent.darkened(0.25))
	_box(kit, Vector3(1.5, 0.1, 0.6), Vector3(3.6, 0.46, 3.6), accent)
	# Podium de la vitrine (les mannequins : ShopSite).
	ShopModel._solid(parts, Vector3(5.6, 0.24, 1.0), Vector3(-2.85, 0.12, -4.2), Color(0.97, 0.96, 0.94))
	_box(lights, Vector3(5.5, 0.05, 0.04), Vector3(-2.85, 0.05, -3.68), accent.lightened(0.3))
	# Tapis rond au milieu.
	kit.add_cylinder(1.3, 1.3, 0.016, 20, Transform3D(Basis.IDENTITY, Vector3(1.4, 0.014, -2.4)), accent.lightened(0.35))
	# Suspensions globes.
	for x: float in [-3.6, -1.2, 1.4]:
		_box(kit, Vector3(0.02, 0.8, 0.02), Vector3(x, 3.8, -1.6), DARK)
		kit.add_cylinder(0.1, 0.1, 0.04, 8, Transform3D(Basis.IDENTITY, Vector3(x, 3.42, -1.6)), BRASS)
		lights.add_cylinder(0.13, 0.2, 0.2, 10, Transform3D(Basis.IDENTITY, Vector3(x, 3.3, -1.6)), Color(1.0, 0.85, 0.7))
	_outside(parts, data, step, false)


## Un portant : deux pieds, une barre, des vêtements sur cintres.
static func _rail(parts: Dictionary, rng: RandomNumberGenerator, x: float, z0: float, z1: float, palette: Array[Color]) -> void:
	var kit: MeshKit = parts["main"]
	var length := z1 - z0
	for z: float in [z0, z1]:
		_box(kit, Vector3(0.04, 1.6, 0.04), Vector3(x, 0.8, z), CHROME)
		_box(kit, Vector3(0.6, 0.04, 0.06), Vector3(x, 0.03, z), CHROME)
	_box(kit, Vector3(0.04, 0.04, length), Vector3(x, 1.6, (z0 + z1) * 0.5), CHROME)
	ShopModel._shape(parts, Vector3(0.55, 1.6, length + 0.1), Vector3(x, 0.8, (z0 + z1) * 0.5))
	var z := z0 + 0.12
	while z < z1 - 0.1:
		var c := palette[rng.randi() % palette.size()]
		var drop := rng.randf_range(0.65, 1.05)
		var w := rng.randf_range(0.38, 0.48)
		_box(kit, Vector3(0.02, 0.1, 0.02), Vector3(x, 1.56, z), CHROME)
		kit.add_frustum(Vector2(w, 0.05), Vector2(w * 0.95, 0.06), 1.45 - drop, 1.42, c, x, z)
		kit.add_frustum(Vector2(w * 0.95, 0.06), Vector2(0.12, 0.04), 1.42, 1.52, c, x, z)
		if rng.randf() < 0.35:
			_box(kit, Vector3(w + 0.01, 0.07, 0.065), Vector3(x, 1.2 - drop * 0.3, z), c.lightened(0.45))
		z += rng.randf_range(0.11, 0.17)


## Miroir au mur de droite, cadre doré à ampoules.
static func _mirror(kit: MeshKit, lights: MeshKit, at: Vector3, size: Vector2) -> void:
	_box(kit, Vector3(0.05, size.y + 0.16, size.x + 0.16), at, BRASS)
	_box(kit, Vector3(0.06, size.y, size.x), at + Vector3(-0.01, 0, 0), Color(0.74, 0.85, 0.92))
	# Reflets peints en biais.
	for k in 2:
		kit.add_box(Vector3(0.062, size.y * 0.8, 0.08 + 0.08 * k), Transform3D(Basis(Vector3.RIGHT, 0.45), at + Vector3(-0.012, 0, -0.2 + k * 0.3)), Color(0.9, 0.96, 1.0))
	for k in 5:
		for s: float in [-1.0, 1.0]:
			_box(lights, Vector3(0.07, 0.07, 0.07), at + Vector3(-0.04, -size.y * 0.4 + k * size.y * 0.2, s * (size.x * 0.5 + 0.05)), Color(1.0, 0.9, 0.7))


# --- Dehors ----------------------------------------------------------------------

## Façade : grilles et caméra de l'armurerie, store rayé et jardinières de la
## boutique de vêtements ; climatiseur sur le toit.
static func _outside(parts: Dictionary, data: ShopData, step: float, bars: bool) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var hz := ShopModel.SUPERETTE_SIZE.z * 0.5
	var front := -hz - 0.03
	var spans: Array = [Vector2(-5.75, 0.3), Vector2(2.7, 5.75)]
	if bars:
		for span: Vector2 in spans:
			var n := int((span.y - span.x) / 0.35)
			for i in n + 1:
				_box(kit, Vector3(0.03, 2.1, 0.03), Vector3(lerpf(span.x, span.y, float(i) / n), 1.65, front - 0.03), DARK)
			for y: float in [0.85, 2.45]:
				_box(kit, Vector3(span.y - span.x, 0.04, 0.03), Vector3((span.x + span.y) * 0.5, y, front - 0.035), DARK)
		# Deux obus de marine peints, de part et d'autre de la porte.
		for x: float in [-0.1, 3.1]:
			kit.add_cylinder(0.16, 0.16, 0.7, 10, Transform3D(Basis.IDENTITY, Vector3(x, 0.35 - step, -hz - 0.45)), OLIVE)
			kit.add_cylinder(0.16, 0.0, 0.35, 10, Transform3D(Basis.IDENTITY, Vector3(x, 0.875 - step, -hz - 0.45)), Color(0.8, 0.15, 0.1))
	else:
		# Store rayé au-dessus de la grande vitrine.
		var n := 12
		for i in n:
			var x0 := lerpf(-5.8, 0.35, float(i) / n)
			var x1 := lerpf(-5.8, 0.35, float(i + 1) / n)
			var p: Array[Vector3] = [
				Vector3(x0, 2.5, front - 1.0), Vector3(x1, 2.5, front - 1.0), Vector3(x0, 2.54, front - 1.0), Vector3(x1, 2.54, front - 1.0),
				Vector3(x0, 2.92, front), Vector3(x1, 2.92, front), Vector3(x0, 2.96, front), Vector3(x1, 2.96, front),
			]
			var c := data.sign_color.darkened(0.05) if i % 2 == 0 else Color(0.97, 0.96, 0.94)
			kit.add_hexahedron(p, c)
			_box(kit, Vector3(x1 - x0, 0.2, 0.03), Vector3((x0 + x1) * 0.5, 2.42, front - 1.0), c)
		for x: float in [-0.2, 3.2]:
			_box(kit, Vector3(0.45, 0.45, 0.45), Vector3(x, 0.22 - step, -hz - 0.4), Color(0.6, 0.32, 0.22))
			kit.add_cylinder(0.1, 0.3, 0.7, 7, Transform3D(Basis.IDENTITY, Vector3(x, 0.78 - step, -hz - 0.4)), Color(0.2, 0.5, 0.25))
	for x: float in [-4.1, 4.1]:
		_box(kit, Vector3(0.05, 0.05, 0.45), Vector3(x, 4.15, -hz - 0.25), DARK)
		_box(kit, Vector3(0.22, 0.12, 0.2), Vector3(x, 4.1, -hz - 0.48), DARK)
		_box(lights, Vector3(0.18, 0.02, 0.16), Vector3(x, 4.035, -hz - 0.48), Color(1.0, 0.9, 0.65))
	var top := ShopModel.SUPERETTE_SIZE.y + 0.3
	_box(kit, Vector3(1.3, 0.9, 1.1), Vector3(-2.5, top + 0.45, 2.0), Color(0.78, 0.78, 0.75))
	kit.add_cylinder(0.4, 0.4, 0.05, 10, Transform3D(Basis.IDENTITY, Vector3(-2.5, top + 0.92, 2.0)), Color(0.25, 0.25, 0.27))


static func _box(kit: MeshKit, size: Vector3, center: Vector3, color: Color) -> void:
	kit.add_box(size, Transform3D(Basis.IDENTITY, center), color)
