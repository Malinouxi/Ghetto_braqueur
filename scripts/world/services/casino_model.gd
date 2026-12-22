class_name CasinoModel
extends RefCounted
## Le casino-hôtel *Le Flamant Rose* de Don Fortuna (Acte 4, 1/6) : une tour
## rose à néons posée sur une grande salle de jeu où l'on entre (plancher par
## `LandmarkModel.floor_rect`, comme la banque) : roulette, tables de cartes,
## machines à sous, bar, et le coin restaurant où attend Enzo.
##
## Repère de LandmarkModel : plancher en y = 0, la rue vers −Z.

const SIZE := Vector3(34.0, 24.0, 34.0)
const COURTYARD := 10.0
## Hauteur sous plafond de la salle, dessus du rez-de-chaussée.
const CEILING := 5.5
const HALL_TOP := 7.4
## Profondeur du perron, sous la marquise.
const PORCH := 3.0
const DOOR := 2.0

const PINK := Color(0.98, 0.62, 0.74)
const PALE := Color(0.99, 0.88, 0.88)
## Murs du rez-de-chaussée : assez pâles pour que les flamants se détachent.
const WALLS := Color(1.0, 0.93, 0.86)
const GOLD := Color(0.92, 0.74, 0.32)
const FELT := Color(0.06, 0.38, 0.22)
const CARPET := Color(0.5, 0.06, 0.16)
## Saturées : la lueur de la nuit éclaircit déjà.
const NEON_PINK := Color(1.0, 0.04, 0.32)
const NEON_CYAN := Color(0.03, 0.6, 0.9)
const BULB := Color(1.0, 0.88, 0.5)

## Table de la roulette (centre), et là où l'on mise, côté rue.
const ROULETTE := Vector3(-8.5, 0.0, 1.0)
const ROULETTE_SPOT := Vector3(-8.5, 0.0, -0.75)
## Tables de cartes.
const CARDS: Array[Vector3] = [Vector3(-10.5, 0.0, 7.0), Vector3(-5.8, 0.0, 9.5)]
## Tables du restaurant ; la première est celle d'Enzo.
const DINNERS: Array[Vector3] = [Vector3(10.0, 0.0, 11.5), Vector3(5.8, 0.0, 13.6), Vector3(13.6, 0.0, 14.4), Vector3(6.6, 0.0, 9.0)]
## Lumières chaudes de la salle (sous le plafond).
const LAMPS: Array[Vector3] = [Vector3(-9.0, 4.4, 1.5), Vector3(-7.0, 4.4, 11.0), Vector3(9.5, 4.4, 0.5), Vector3(9.0, 4.4, 11.0)]
## Machines à sous : contre le mur de droite, de ce z, une tous les...
const SLOTS_FROM := -4.6
const SLOTS_STEP := 1.35
const SLOTS := 9


## La chaise d'Enzo (il regarde la rue), et la place en face de lui.
static func enzo_seat() -> Vector3:
	return DINNERS[0] + Vector3(0.0, 0.0, 1.15)


static func dinner_spot() -> Vector3:
	return DINNERS[0] + Vector3(0.0, 0.0, -1.5)


## Là où Enzo gare sa décapotable, au bord du tapis : [position, cap].
static func car_spot() -> Array:
	return [Vector3(9.5, 0.0, -SIZE.z * 0.5 + 4.6), PI * 0.5]


## Employés et clients : [position, cap (0 : vers +Z), pose, genre].
static func points() -> Array:
	var none := CharacterVisual.Pose.NONE
	var talk := CharacterVisual.Pose.TALK
	var out := [
		[ROULETTE + Vector3(0.0, 0.0, 1.45), PI, none, &"croupier"],
		[ROULETTE + Vector3(-1.7, 0.0, -1.35), 0.0, none, &"joueur"],
		[ROULETTE + Vector3(1.8, 0.0, -1.35), -0.2, talk, &"joueur"],
		[Vector3(-8.0, 0.0, 14.9), PI, none, &"croupier"],
		[Vector3(-6.0, 0.0, 12.6), 0.0, talk, &"joueur"],
	]
	for t in CARDS:
		out.append([t + Vector3(0.0, 0.0, 1.2), PI, none, &"croupier"])
		out.append([t + Vector3(0.5, 0.0, -1.3), 0.0, none, &"joueur"])
	for i: int in [1, 4, 7]:
		out.append([Vector3(SIZE.x * 0.5 - 1.95, 0.0, SLOTS_FROM + i * SLOTS_STEP), PI * 0.5, none, &"joueur"])
	return out


static func signs() -> Array:
	var fz := LandmarkModel.facade_z(LandmarkModel.CASINO)
	return [
		["EL FLAMENCO ROSA", Vector3(0.0, 6.35, fz - PORCH - 0.12), 1.0, NEON_PINK],
		["CASINO · HOTEL · LAVANDERÍA (DE TODO)", Vector3(0.0, 5.45, fz - PORCH - 0.12), 0.32, NEON_CYAN],
		["LA CASA SIEMPRE GANA", Vector3(0.0, 4.1, fz - 0.28), 0.3, BULB],
		["RULETA", Vector3(ROULETTE.x, 3.75, 3.4), 0.45, NEON_PINK],
		["RESTAURANTE", Vector3(9.8, 3.75, 16.5), 0.45, NEON_CYAN],
		["BAR", Vector3(-8.0, 3.75, 16.5), 0.45, NEON_CYAN],
	]


static func build(parts: Dictionary) -> void:
	_shell(parts)
	_facade(parts)
	_tower(parts)
	_hall(parts)


# --- Bâtiment -------------------------------------------------------------------------

static func _shell(parts: Dictionary) -> void:
	var kit: MeshKit = parts["main"]
	var g: float = parts["ground"]
	var wall := LandmarkModel.WALL
	var fz := LandmarkModel.facade_z(LandmarkModel.CASINO)
	var back := SIZE.z * 0.5
	var hx := SIZE.x * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	# Soubassement et plancher de damier rose.
	LandmarkModel._box(kit, Vector3(SIZE.x + 0.2, -g - 0.08, depth + 0.2), Vector3(0, (g - 0.08) * 0.5, cz), LandmarkModel.CONCRETE)
	LandmarkModel._shape(parts, Vector3(SIZE.x, -g, depth), Vector3(0, g * 0.5, cz))
	var nx := 10
	var nz := 7
	for i in nx:
		for j in nz:
			var tile := Vector3(SIZE.x / nx, 0.09, depth / nz)
			LandmarkModel._box(kit, tile, Vector3(-hx + tile.x * (i + 0.5), -0.045, fz + tile.z * (j + 0.5)),
					Color(0.36, 0.08, 0.17) if (i + j) % 2 == 0 else Color(0.44, 0.13, 0.22))
	# Le tapis rouge, son galon doré de chaque côté.
	LandmarkModel._box(kit, Vector3(3.0, 0.06, depth - 6.4), Vector3(0, 0.03, cz - 3.0), CARPET)
	for side: float in [-1.0, 1.0]:
		LandmarkModel._box(kit, Vector3(0.18, 0.06, depth - 6.4), Vector3(side * 1.6, 0.03, cz - 3.0), GOLD.darkened(0.25))
	# Murs, plafond, toit du rez-de-chaussée.
	LandmarkModel._wall_x(parts, -hx, hx, fz, HALL_TOP, WALLS, Vector2(-DOOR, DOOR), 3.4)
	LandmarkModel._wall_x(parts, -hx, hx, back - wall * 0.5, HALL_TOP, WALLS, Vector2.INF, 0.0)
	for side: float in [-1.0, 1.0]:
		LandmarkModel._solid(parts, Vector3(wall, HALL_TOP, depth), Vector3(side * (hx - wall * 0.5), HALL_TOP * 0.5, cz), WALLS)
		# Lambris clair à l'intérieur.
		LandmarkModel._box(kit, Vector3(0.05, 1.1, depth - 0.8), Vector3(side * (hx - wall - 0.03), 0.55, cz), PALE)
	LandmarkModel._solid(parts, Vector3(SIZE.x - 0.1, HALL_TOP - CEILING, depth - 0.1), Vector3(0, (HALL_TOP + CEILING) * 0.5, cz), PALE)
	LandmarkModel._box(kit, Vector3(SIZE.x + 0.5, 0.35, depth + 0.5), Vector3(0, HALL_TOP + 0.17, cz), PALE)


static func _facade(parts: Dictionary) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var glass: MeshKit = parts["glass"]
	var g: float = parts["ground"]
	var fz := LandmarkModel.facade_z(LandmarkModel.CASINO)
	var hx := SIZE.x * 0.5
	var ff := fz - LandmarkModel.WALL * 0.5
	# Grandes baies cernées d'or, bandeaux de néon.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var x := side * (5.2 + k * 4.2)
			LandmarkModel._box(kit, Vector3(3.3, 4.0, 0.08), Vector3(x, 2.7, ff - 0.04), GOLD)
			glass.add_box(Vector3(3.0, 3.7, 0.05), Transform3D(Basis.IDENTITY, Vector3(x, 2.7, ff - 0.1)), LandmarkModel.GLASS)
			lights.add_box(Vector3(3.0, 0.2, 0.04), Transform3D(Basis.IDENTITY, Vector3(x, 4.35, ff - 0.14)), BULB)
	for k in 2:
		lights.add_box(Vector3(SIZE.x + 0.1, 0.1, 0.08), Transform3D(Basis.IDENTITY, Vector3(0, 5.35 + k * 1.5, ff - 0.08)), NEON_PINK if k == 0 else NEON_CYAN)
	# Marquise à ampoules sur quatre colonnes, perron.
	var mz := fz - PORCH * 0.5
	LandmarkModel._solid(parts, Vector3(15.0, 2.0, PORCH), Vector3(0, 6.0, mz), Color(0.3, 0.06, 0.2))
	LandmarkModel._box(kit, Vector3(15.3, 0.14, PORCH + 0.2), Vector3(0, 7.05, mz), GOLD)
	LandmarkModel._box(kit, Vector3(15.3, 0.14, PORCH + 0.2), Vector3(0, 4.95, mz), GOLD)
	for i in 21:
		var x := -7.4 + i * 0.74
		for y: float in [4.84, 7.18]:
			lights.add_box(Vector3(0.14, 0.14, 0.14), Transform3D(Basis.IDENTITY, Vector3(x, y, fz - PORCH - 0.02)), BULB)
	for x: float in [-6.6, -3.2, 3.2, 6.6]:
		kit.add_cylinder(0.24, 0.24, 4.9, 10, Transform3D(Basis.IDENTITY, Vector3(x, 2.45, fz - PORCH + 0.45)), GOLD)
		LandmarkModel._shape(parts, Vector3(0.45, 4.9, 0.45), Vector3(x, 2.45, fz - PORCH + 0.45))
	LandmarkModel._solid(parts, Vector3(15.0, -g, PORCH), Vector3(0, g * 0.5, mz), PALE.darkened(0.1))
	LandmarkModel._box(kit, Vector3(3.0, 0.06, PORCH), Vector3(0, 0.03, mz), CARPET)
	LandmarkModel._steps(parts, 15.0, fz - PORCH)
	# Porte : deux battants vitrés ouverts vers la salle.
	LandmarkModel._box(kit, Vector3(4.6, 0.3, 0.55), Vector3(0, 3.55, fz), GOLD)
	for side: float in [-1.0, 1.0]:
		LandmarkModel._box(kit, Vector3(0.25, 3.4, 0.55), Vector3(side * (DOOR + 0.12), 1.7, fz), GOLD)
		glass.add_box(Vector3(0.05, 3.0, 1.8), Transform3D(Basis.IDENTITY, Vector3(side * (DOOR - 0.08), 1.5, fz + 1.1)), LandmarkModel.GLASS)
	# Deux flamants de plâtre montent la garde dans la cour.
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (hx - 2.6), 0.0, fz - 3.2)
		LandmarkModel._solid(parts, Vector3(1.5, 0.8 - g, 1.5), at + Vector3(0, (0.8 + g) * 0.5, 0), PALE)
		GolfBuilder.flamingo(kit, Transform3D(Basis(Vector3.UP, side * 0.5), at + Vector3(0, 0.8, 0)), 3.0)


## L'hôtel au-dessus : tour rose à ailettes et flamant de néon.
static func _tower(parts: Dictionary) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var w := 26.0
	var z0 := -1.0
	var z1 := 15.5
	var depth := z1 - z0
	var top := SIZE.y - 2.0
	var h := top - HALL_TOP
	var cz := (z0 + z1) * 0.5
	LandmarkModel._solid(parts, Vector3(w, h, depth), Vector3(0, HALL_TOP + h * 0.5, cz), PINK)
	LandmarkModel._box(kit, Vector3(w + 0.8, 0.4, depth + 0.8), Vector3(0, top + 0.2, cz), PALE)
	LandmarkModel._box(kit, Vector3(9.0, 1.4, 6.0), Vector3(0, top + 1.1, cz), PALE)
	lights.add_box(Vector3(w + 0.9, 0.12, 0.1), Transform3D(Basis.IDENTITY, Vector3(0, top + 0.2, z0 - 0.45)), NEON_CYAN)
	for level in 4:
		var y := HALL_TOP + 1.4 + level * 3.4
		for side: float in [-1.0, 1.0]:
			var x0 := 4.6 if side > 0.0 else -12.2
			LandmarkModel._window_row(parts, x0, x0 + 7.6, y, 1.7, z0, 2.5, 1.7, 3)
			LandmarkModel._box(kit, Vector3(8.0, 0.14, 0.7), Vector3(side * 8.4, y - 0.35, z0 - 0.35), PALE)
			LandmarkModel._box(kit, Vector3(8.0, 0.5, 0.05), Vector3(side * 8.4, y - 0.05, z0 - 0.68), PALE)
			# Fenêtres des pignons.
			for k in 4:
				var at := Vector3(side * (w * 0.5 + 0.02), y + 0.85, z0 + 2.4 + k * 3.9)
				LandmarkModel._box(kit, Vector3(0.05, 1.95, 2.0), at, LandmarkModel.WHITE)
				var lit := (k + level) % 3 == 0
				(lights if lit else parts["glass"] as MeshKit).add_box(Vector3(0.05, 1.7, 1.75), Transform3D(Basis.IDENTITY, at + Vector3(side * 0.03, 0, 0)),
						LandmarkModel.WINDOW_LIT if lit else LandmarkModel.GLASS)
	for x: float in [-3.6, 3.6]:
		LandmarkModel._box(kit, Vector3(0.35, h + 1.6, 0.8), Vector3(x, HALL_TOP + (h + 1.6) * 0.5, z0 - 0.4), PALE)
	# Le flamant de néon, au milieu : panneau sombre, traits roses.
	LandmarkModel._box(kit, Vector3(6.6, h - 1.0, 0.12), Vector3(0, HALL_TOP + h * 0.5, z0 - 0.06), Color(0.16, 0.05, 0.14))
	var o := Vector3(0.0, HALL_TOP + 1.2, z0 - 0.22)
	var strokes := [
		[NEON_PINK, [Vector2(0.3, 0.0), Vector2(0.3, 5.0), Vector2(-1.5, 5.6), Vector2(-2.2, 6.9), Vector2(-1.2, 7.8), Vector2(0.6, 7.6),
			Vector2(1.5, 6.6), Vector2(1.3, 5.4), Vector2(0.3, 5.0)]],
		[NEON_PINK, [Vector2(1.5, 6.6), Vector2(2.2, 7.9), Vector2(1.6, 9.2), Vector2(0.6, 10.2), Vector2(0.9, 11.2), Vector2(1.9, 11.3), Vector2(2.3, 10.7)]],
		[BULB, [Vector2(2.3, 10.7), Vector2(2.6, 9.8), Vector2(2.0, 10.4)]],
		[NEON_PINK, [Vector2(0.3, 5.0), Vector2(-0.6, 3.2), Vector2(0.3, 2.6)]],
		[NEON_CYAN, [Vector2(-2.4, 0.0), Vector2(-1.2, 0.35), Vector2(0.0, 0.0), Vector2(1.2, 0.35), Vector2(2.4, 0.0)]],
	]
	for s: Array in strokes:
		var pts: Array = s[1]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			LandmarkModel._bar(lights, o + Vector3(-a.x, a.y, 0), o + Vector3(-b.x, b.y, 0), 0.16, s[0])


# --- La salle ---------------------------------------------------------------------------

static func _hall(parts: Dictionary) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var back := SIZE.z * 0.5
	var hx := SIZE.x * 0.5 - LandmarkModel.WALL
	for x: float in [-3.6, 3.6]:
		for z: float in [-1.5, 5.0, 11.5]:
			kit.add_cylinder(0.32, 0.32, CEILING, 10, Transform3D(Basis.IDENTITY, Vector3(x, CEILING * 0.5, z)), GOLD)
			LandmarkModel._shape(parts, Vector3(0.6, CEILING, 0.6), Vector3(x, CEILING * 0.5, z))
	# Lustres.
	for x: float in [-9.5, 0.0, 9.5]:
		for z: float in [-2.5, 5.0, 12.5]:
			lights.add_cylinder(0.9, 0.5, 0.25, 10, Transform3D(Basis.IDENTITY, Vector3(x, CEILING - 0.55, z)), BULB)
			kit.add_cylinder(0.95, 0.95, 0.06, 10, Transform3D(Basis.IDENTITY, Vector3(x, CEILING - 0.4, z)), GOLD)
			LandmarkModel._box(kit, Vector3(0.05, 0.4, 0.05), Vector3(x, CEILING - 0.2, z), GOLD)
	_roulette_table(parts)
	# Tables de cartes : demi-lune de feutre.
	for t in CARDS:
		kit.add_cylinder(1.25, 1.25, 0.08, 14, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.7)), t + Vector3(0, 0.92, 0)), GOLD.darkened(0.3))
		kit.add_cylinder(1.12, 1.12, 0.04, 14, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.66)), t + Vector3(0, 0.97, 0)), FELT)
		kit.add_cylinder(0.3, 0.45, 0.9, 8, Transform3D(Basis.IDENTITY, t + Vector3(0, 0.45, 0)), LandmarkModel.WOOD.darkened(0.4))
		LandmarkModel._shape(parts, Vector3(2.3, 1.0, 1.5), t + Vector3(0, 0.5, 0))
		for k in 4:
			LandmarkModel._box(kit, Vector3(0.14, 0.01, 0.2), t + Vector3(-0.5 + k * 0.32, 1.0, -0.25), Color.WHITE)
	# Machines à sous, dos au mur.
	var colors := [Color(0.8, 0.12, 0.2), Color(0.95, 0.7, 0.15), Color(0.2, 0.35, 0.85)]
	for i in SLOTS:
		var at := Vector3(hx - 0.45, 0.0, SLOTS_FROM + i * SLOTS_STEP)
		LandmarkModel._solid(parts, Vector3(0.75, 1.9, 0.95), at + Vector3(0, 0.95, 0), colors[i % 3])
		LandmarkModel._box(kit, Vector3(0.35, 0.1, 0.9), at + Vector3(-0.45, 0.85, 0), GOLD)
		lights.add_box(Vector3(0.04, 0.4, 0.7), Transform3D(Basis.IDENTITY, at + Vector3(-0.39, 1.25, 0)), Color(1.0, 0.97, 0.85))
		for r in 3:
			LandmarkModel._box(kit, Vector3(0.03, 0.22, 0.16), at + Vector3(-0.42, 1.25, -0.22 + r * 0.22), colors[(i + r) % 3])
		lights.add_box(Vector3(0.4, 0.22, 0.8), Transform3D(Basis.IDENTITY, at + Vector3(-0.1, 2.0, 0)), NEON_PINK if i % 2 else NEON_CYAN)
		LandmarkModel._box(kit, Vector3(0.05, 0.45, 0.05), at + Vector3(-0.35, 1.35, 0.52), LandmarkModel.STEEL)
		kit.add_cylinder(0.24, 0.24, 0.6, 8, Transform3D(Basis.IDENTITY, at + Vector3(-1.05, 0.3, 0)), CARPET)
	# Bar au fond à gauche : comptoir, étagères de bouteilles.
	var bar := Vector3(-8.5, 0.0, 14.0)
	LandmarkModel._solid(parts, Vector3(10.0, 1.1, 0.7), bar + Vector3(0, 0.55, 0), LandmarkModel.WOOD.darkened(0.35))
	LandmarkModel._box(kit, Vector3(10.2, 0.07, 0.9), bar + Vector3(0, 1.13, 0), GOLD)
	LandmarkModel._solid(parts, Vector3(9.0, 2.6, 0.4), Vector3(bar.x, 1.3, back - 0.65), LandmarkModel.WOOD.darkened(0.5))
	for shelf in 3:
		lights.add_box(Vector3(8.8, 0.04, 0.05), Transform3D(Basis.IDENTITY, Vector3(bar.x, 1.0 + shelf * 0.6, back - 0.88)), NEON_CYAN)
		for k in 16:
			kit.add_cylinder(0.06, 0.05, 0.32, 5, Transform3D(Basis.IDENTITY, Vector3(bar.x - 4.1 + k * 0.55, 1.2 + shelf * 0.6, back - 0.95)),
					[Color(0.2, 0.5, 0.25), Color(0.7, 0.4, 0.1), Color(0.85, 0.85, 0.9)][(k + shelf) % 3])
	for k in 5:
		kit.add_cylinder(0.22, 0.22, 0.75, 8, Transform3D(Basis.IDENTITY, bar + Vector3(-3.6 + k * 1.8, 0.38, -0.95)), CARPET)
	# Restaurant : nappes blanches, bougies, chaises.
	for t in DINNERS:
		kit.add_cylinder(0.8, 0.85, 0.74, 12, Transform3D(Basis.IDENTITY, t + Vector3(0, 0.37, 0)), Color(0.96, 0.94, 0.9))
		LandmarkModel._shape(parts, Vector3(1.3, 0.8, 1.3), t + Vector3(0, 0.4, 0))
		kit.add_cylinder(0.04, 0.04, 0.2, 6, Transform3D(Basis.IDENTITY, t + Vector3(0, 0.84, 0)), Color(0.85, 0.1, 0.15))
		lights.add_box(Vector3(0.05, 0.08, 0.05), Transform3D(Basis.IDENTITY, t + Vector3(0, 0.98, 0)), BULB)
		for side: float in [-1.0, 1.0]:
			kit.add_cylinder(0.2, 0.2, 0.02, 10, Transform3D(Basis.IDENTITY, t + Vector3(0, 0.76, side * 0.45)), Color(0.8, 0.84, 0.9))
			LandmarkModel._box(kit, Vector3(0.5, 0.45, 0.5), t + Vector3(0, 0.23, side * 1.15), CARPET)
			LandmarkModel._box(kit, Vector3(0.5, 0.6, 0.08), t + Vector3(0, 0.72, side * 1.42), CARPET)
	# Le portrait du Don, qui surveille tout le monde.
	var face := Vector3(0.0, 3.0, back - LandmarkModel.WALL - 0.08)
	LandmarkModel._box(kit, Vector3(2.8, 3.4, 0.1), face, GOLD)
	LandmarkModel._box(kit, Vector3(2.4, 3.0, 0.06), face + Vector3(0, 0, -0.06), Color(0.2, 0.1, 0.18))
	LandmarkModel._box(kit, Vector3(1.5, 1.2, 0.05), face + Vector3(0, -0.9, -0.1), Color(0.93, 0.92, 0.9))
	LandmarkModel._box(kit, Vector3(0.75, 0.95, 0.05), face + Vector3(0, 0.25, -0.12), Color(0.85, 0.65, 0.52))
	LandmarkModel._box(kit, Vector3(0.85, 0.25, 0.05), face + Vector3(0, 0.78, -0.14), LandmarkModel.STEEL)
	LandmarkModel._box(kit, Vector3(0.4, 0.08, 0.05), face + Vector3(0, 0.08, -0.16), LandmarkModel.STEEL)
	LandmarkModel._box(kit, Vector3(0.22, 0.5, 0.05), face + Vector3(0.95, -0.2, -0.1), GolfBuilder.FLAMINGO)


static func _roulette_table(parts: Dictionary) -> void:
	var kit: MeshKit = parts["main"]
	var t := ROULETTE
	var wood := LandmarkModel.WOOD.darkened(0.35)
	LandmarkModel._solid(parts, Vector3(4.4, 0.9, 1.7), t + Vector3(0, 0.45, 0), wood)
	LandmarkModel._box(kit, Vector3(4.6, 0.08, 1.9), t + Vector3(0, 0.92, 0), GOLD.darkened(0.2))
	LandmarkModel._box(kit, Vector3(4.3, 0.03, 1.6), t + Vector3(0, 0.97, 0), FELT)
	# Le tapis de mise : 36 cases rouges et noires.
	for n in range(1, 37):
		var col := (n - 1) / 3
		var row := (n - 1) % 3
		LandmarkModel._box(kit, Vector3(0.17, 0.01, 0.3), t + Vector3(-0.35 + col * 0.19, 0.99, 0.35 - row * 0.33),
				Color(0.75, 0.08, 0.1) if RouletteGame.is_red(n) else Color(0.06, 0.06, 0.07))
	# La roue : cuvette de bois, couronne de cases, cône doré.
	var wheel := t + Vector3(-1.4, 1.0, 0.0)
	kit.add_cylinder(0.68, 0.6, 0.14, 20, Transform3D(Basis.IDENTITY, wheel + Vector3(0, 0.05, 0)), wood.lightened(0.15))
	for k in 37:
		var a := TAU * k / 37.0
		var n := RouletteGame.WHEEL[k]
		var c := Color(0.05, 0.5, 0.2) if n == 0 else (Color(0.8, 0.08, 0.1) if RouletteGame.is_red(n) else Color(0.05, 0.05, 0.06))
		kit.add_box(Vector3(0.08, 0.02, 0.16), Transform3D(Basis(Vector3.UP, a), wheel + Vector3(sin(a), 0.0, cos(a)) * 0.5 + Vector3(0, 0.13, 0)), c)
	kit.add_cylinder(0.36, 0.08, 0.14, 12, Transform3D(Basis.IDENTITY, wheel + Vector3(0, 0.18, 0)), GOLD)
