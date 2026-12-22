class_name EglisePlan
extends InteriorPlan
## L'église San Judas : la nef, ses colonnes et ses vitraux, l'autel, le
## confessionnal (l'absolution a un tarif) et la sacristie.

const HALF := 7.0
const DEPTH := 28.0
const TOP := 9.0
const SACRISTY := 12.5

const STONE := Color(0.82, 0.77, 0.66)
const FLOOR := Color(0.62, 0.59, 0.53)
const WOOD := Color(0.36, 0.2, 0.1)
const GOLD := Color(0.95, 0.72, 0.25)
const RED := Color(0.6, 0.06, 0.09)
const GLASS := [Color(0.85, 0.12, 0.2), Color(0.1, 0.35, 0.85), Color(0.95, 0.7, 0.15), Color(0.1, 0.6, 0.35), Color(0.9, 0.3, 0.65)]


func _init() -> void:
	kind = LandmarkModel.EGLISE
	title = "Église San Judas"
	wainscot = Color(0.45, 0.4, 0.33, 0.8)
	lamp_tint = Color(1.0, 0.9, 0.74)
	add_room("Nef", Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), 0.0, TOP)
	add_room("Sacristie", Rect2(HALF, 20.0, SACRISTY - HALF, DEPTH - 20.0))
	spots["autel"] = Vector3(0.0, 0.0, 21.0)
	spots["confessionnal"] = Vector3(-4.9, 0.0, 16.5)
	spots["sacristie"] = Vector3(9.6, 0.0, 24.0)
	spots["tronc"] = Vector3(4.6, 0.0, 2.2)
	actions = [[&"confession", "Se confesser (%d $ dans le tronc)" % InteriorActions.CONFESSION_PRICE, spots["confessionnal"]]]
	var P := CharacterVisual.Pose
	people = [
		[Vector3(0.0, 0.36, 23.6), 0.0, P.TALK, &"affaires"],
		[Vector3(-2.8, 0.0, 8.0), PI, P.SIT, &""],
		[Vector3(2.2, 0.0, 9.6), PI, P.SIT, &"riche"],
		[Vector3(3.2, 0.0, 9.6), PI, P.SIT, &"riche"],
		[Vector3(-2.0, 0.0, 14.4), PI, P.SIT, &"ghetto"],
		[Vector3(5.4, 0.0, 18.8), PI * 0.5, P.NONE, &""],
	]


func build(kit: InteriorKit) -> void:
	_shell(kit)
	_nave(kit)
	_choir(kit)
	_sacristy(kit)


func _shell(kit: InteriorKit) -> void:
	var D := InteriorKit
	kit.slab(Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), 0.0, FLOOR)
	kit.slab(Rect2(HALF, 20.0, SACRISTY - HALF, DEPTH - 20.0), 0.0, Color(0.5, 0.33, 0.2))
	kit.ceiling(Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), TOP, WOOD.lightened(0.15))
	kit.ceiling(Rect2(HALF, 20.0, SACRISTY - HALF, DEPTH - 20.0), D.CEILING, STONE)
	kit.wall(Vector2(-HALF, 0.0), Vector2(HALF, 0.0), 0.0, TOP, STONE, [[HALF, 2.6, 2.9]])
	kit.daylight(Vector3(0.0, 1.4, -0.45), Vector2(2.6, 2.8), Vector3.BACK, WOOD)
	kit.wall(Vector2(-HALF, DEPTH), Vector2(HALF, DEPTH), 0.0, TOP, STONE)
	kit.wall(Vector2(-HALF, 0.0), Vector2(-HALF, DEPTH), 0.0, TOP, STONE)
	kit.wall(Vector2(HALF, 0.0), Vector2(HALF, DEPTH), 0.0, TOP, STONE, [D.door(24.0)])
	kit.wall(Vector2(HALF, 20.0), Vector2(SACRISTY, 20.0), 0.0, D.CEILING, STONE)
	kit.wall(Vector2(HALF, DEPTH), Vector2(SACRISTY, DEPTH), 0.0, D.CEILING, STONE)
	kit.wall(Vector2(SACRISTY, 20.0), Vector2(SACRISTY, DEPTH), 0.0, D.CEILING, STONE)
	# Charpente : fermes en bois, d'une colonne à l'autre.
	for i in 6:
		var z := 3.0 + i * 4.4
		kit.box(Vector3(HALF * 2.0, 0.35, 0.3), Vector3(0.0, TOP - 1.3, z), WOOD)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.25, 0.25, 4.0), Vector3(side * 1.9, TOP - 0.75, z), WOOD, false, Basis(Vector3.UP, side * PI * 0.5) * Basis(Vector3.RIGHT, -0.28))
			if i < 5:
				kit.column(Vector3(side * 5.0, 0.0, z), 0.32, TOP - 1.4, STONE.lightened(0.1))
			# Vitraux entre les colonnes, à carreaux de couleur.
			if i < 5:
				_window(kit, Vector3(side * (HALF - 0.17), 4.6, z + 2.2), Vector3(-side, 0.0, 0.0), i + (3 if side > 0 else 0))


## Vitrail : cadre de plomb, carreaux de couleur, arc en haut, tache de
## couleur au sol.
func _window(kit: InteriorKit, at: Vector3, normal: Vector3, seed_no: int) -> void:
	kit.panel(at, Vector2(1.7, 4.0), normal, Color(0.12, 0.1, 0.1))
	for row in 6:
		for col in 3:
			var c: Color = GLASS[(row * 2 + col * 3 + seed_no) % GLASS.size()]
			var w := 0.44 if row < 5 else 0.32
			var side := Vector3.UP.cross(normal)
			kit.panel(at + normal * 0.03 + Vector3.UP * (-1.6 + row * 0.62) + side * (col - 1) * (w + 0.06), Vector2(w, 0.54), normal, c * 0.8, true)
	kit.lamps.append([at + normal * 2.4, 0.4, 2.8])
	for k in 3:
		var c: Color = GLASS[(seed_no + k * 2) % GLASS.size()]
		kit.box(Vector3(0.9, 0.012, 0.4), Vector3(at.x, 0.008, at.z - 0.5 + k * 0.5) + normal * 2.6, FLOOR.lerp(c, 0.45))


func _nave(kit: InteriorKit) -> void:
	kit.box(Vector3(1.8, 0.02, 20.0), Vector3(0.0, 0.012, 10.6), RED)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.08, 0.022, 20.0), Vector3(side * 0.84, 0.013, 10.6), GOLD)
	for row in 7:
		for side: float in [-1.0, 1.0]:
			kit.bench(Vector3(side * 2.75, 0.0, 4.9 + row * 1.6), PI, 3.0, WOOD.lightened(0.08))
	kit.chandelier(Vector3(0.0, 5.6, 8.0), 1.1, GOLD.darkened(0.25))
	kit.chandelier(Vector3(0.0, 5.6, 16.0), 1.1, GOLD.darkened(0.25))
	# Bénitiers et tronc à l'entrée.
	kit.column(Vector3(-4.6, 0.0, 2.2), 0.18, 0.95, STONE)
	kit.main.add_cylinder(0.42, 0.25, 0.2, 10, Transform3D(Basis.IDENTITY, Vector3(-4.6, 1.02, 2.2)), STONE.lightened(0.15))
	kit.main.add_cylinder(0.34, 0.34, 0.02, 10, Transform3D(Basis.IDENTITY, Vector3(-4.6, 1.13, 2.2)), Color(0.3, 0.55, 0.7))
	kit.box(Vector3(0.45, 1.1, 0.45), Vector3(5.6, 0.55, 2.0), WOOD, true)
	kit.box(Vector3(0.2, 0.02, 0.04), Vector3(5.6, 1.11, 2.0), GOLD)
	kit.sign("TRONC · DIEU VOUS VOIT, LE CURÉ COMPTE", Vector3(5.6, 0.8, 1.76), 0.06, GOLD, Vector3.FORWARD)
	# Confessionnal.
	var at := Vector3(-6.2, 0.0, 16.5)
	kit.box(Vector3(1.1, 2.6, 3.0), at + Vector3(0, 1.3, 0), WOOD, true)
	kit.box(Vector3(1.3, 0.16, 3.2), at + Vector3(0, 2.66, 0), WOOD.darkened(0.3))
	kit.box(Vector3(0.05, 0.7, 0.16), at + Vector3(0.5, 3.05, 0), GOLD)
	kit.box(Vector3(0.05, 0.16, 0.5), at + Vector3(0.5, 3.15, 0), GOLD)
	for k in 3:
		var z := -1.0 + k * 1.0
		kit.box(Vector3(0.06, 1.9, 0.78), at + Vector3(0.56, 1.15, z), WOOD.darkened(0.45))
		if k != 1:
			for f in 5:
				kit.box(Vector3(0.06, 1.7, 0.1), at + Vector3(0.6 + 0.02 * (f % 2), 1.2, z - 0.28 + f * 0.14), RED.lightened(0.05 * (f % 2)))
	kit.lights.add_box(Vector3(0.05, 0.12, 0.12), Transform3D(Basis.IDENTITY, at + Vector3(0.6, 2.35, 0)), Color(0.1, 1.0, 0.3))
	kit.sign("CONFESSIONS · FORFAIT WEEK-END", at + Vector3(0.68, 2.5, 0), 0.1, GOLD, Vector3.RIGHT)
	# Saint Judas, patron des causes perdues, et ses cierges.
	_saint(kit, Vector3(6.2, 0.0, 18.8))
	kit.sign("IGLESIA DE SAN JUDAS · PATRON DES CAUSES PERDUES", Vector3(0.0, 4.2, 0.18), 0.24, GOLD, Vector3.BACK)


func _saint(kit: InteriorKit, at: Vector3) -> void:
	kit.box(Vector3(0.9, 1.1, 0.9), at + Vector3(0, 0.55, 0), STONE, true)
	kit.main.add_cylinder(0.36, 0.2, 1.3, 9, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.75, 0)), Color(0.2, 0.5, 0.35))
	kit.box(Vector3(0.24, 0.28, 0.24), at + Vector3(0, 2.52, 0), Color(0.75, 0.55, 0.4))
	kit.main.add_cylinder(0.3, 0.3, 0.03, 14, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), at + Vector3(0.18, 2.6, 0)), GOLD)
	kit.box(Vector3(0.5, 0.75, 1.5), at + Vector3(-0.8, 0.37, 0), Color(0.15, 0.13, 0.13), true)
	for i in 14:
		var p := at + Vector3(-0.95 + (i % 2) * 0.24, 0.75, -0.65 + (i / 2) * 0.21)
		var h := 0.1 + 0.05 * ((i * 5) % 4)
		kit.box(Vector3(0.05, h, 0.05), p + Vector3(0, h * 0.5, 0), Color(0.92, 0.88, 0.76))
		kit.lights.add_box(Vector3(0.03, 0.07, 0.03), Transform3D(Basis.IDENTITY, p + Vector3(0, h + 0.05, 0)), Color(1.0, 0.7, 0.2))
	kit.lamps.append([at + Vector3(-1.2, 1.2, 0), 0.7, 1.6])


## Chœur : trois marches, l'autel, le retable doré, le grand vitrail, l'orgue.
func _choir(kit: InteriorKit) -> void:
	for i in 2:
		kit.box(Vector3(9.0 - i * 0.8, 0.18, 6.2 - i * 0.6), Vector3(0.0, 0.09 + i * 0.18, DEPTH - 3.1 + i * 0.3), STONE.lightened(0.12), true)
	kit.box(Vector3(3.2, 0.95, 1.1), Vector3(0.0, 0.83, 25.0), Color(0.92, 0.9, 0.85), true)
	kit.box(Vector3(3.3, 0.05, 1.2), Vector3(0.0, 1.33, 25.0), Color(0.97, 0.96, 0.93))
	kit.box(Vector3(0.9, 0.7, 0.03), Vector3(0.0, 0.98, 24.43), RED)
	kit.box(Vector3(0.08, 0.5, 0.02), Vector3(0.0, 0.98, 24.4), GOLD)
	kit.box(Vector3(0.3, 0.08, 0.02), Vector3(0.0, 1.06, 24.4), GOLD)
	for side: float in [-1.0, 1.0]:
		kit.main.add_cylinder(0.05, 0.05, 0.5, 6, Transform3D(Basis.IDENTITY, Vector3(side * 1.2, 1.6, 25.0)), GOLD)
		kit.lights.add_box(Vector3(0.05, 0.1, 0.05), Transform3D(Basis.IDENTITY, Vector3(side * 1.2, 1.92, 25.0)), Color(1.0, 0.75, 0.3))
		kit.plant(Vector3(side * 3.4, 0.36, 26.6), 1.6, GOLD.darkened(0.3))
	# Retable et croix.
	kit.box(Vector3(4.6, 3.0, 0.4), Vector3(0.0, 1.9, DEPTH - 0.4), GOLD.darkened(0.3))
	for i in 5:
		kit.box(Vector3(0.7, 2.2, 0.06), Vector3(-1.8 + i * 0.9, 1.9, DEPTH - 0.62), GLASS[i].darkened(0.4))
		kit.box(Vector3(0.26, 0.9, 0.06), Vector3(-1.8 + i * 0.9, 1.7, DEPTH - 0.66), GOLD)
		kit.box(Vector3(0.2, 0.22, 0.06), Vector3(-1.8 + i * 0.9, 2.3, DEPTH - 0.66), Color(0.75, 0.55, 0.4))
	kit.box(Vector3(0.22, 2.4, 0.14), Vector3(0.0, 4.75, DEPTH - 0.4), WOOD)
	kit.box(Vector3(1.4, 0.22, 0.14), Vector3(0.0, 5.2, DEPTH - 0.4), WOOD)
	# Rosace.
	for ring in 3:
		var count := 1 if ring == 0 else ring * 8
		for i in count:
			var a := TAU * i / count
			var r := ring * 0.5
			var p := Vector3(cos(a) * r, 7.3 + sin(a) * r, DEPTH - 0.18)
			kit.lights.add_box(Vector3(0.34, 0.34, 0.04), Transform3D(Basis(Vector3.BACK, a), p), (GLASS[(i + ring) % GLASS.size()] as Color) * 0.9)
	kit.lamps.append([Vector3(0.0, 4.0, 24.0), 0.9, 4.0])
	kit.lamps.append([Vector3(0.0, 4.0, 2.5), 0.5, 4.0])
	# Harmonium.
	kit.box(Vector3(0.6, 1.1, 1.5), Vector3(-6.3, 0.55, 21.0), WOOD, true)
	kit.box(Vector3(0.25, 0.05, 1.3), Vector3(-5.92, 0.8, 21.0), Color(0.93, 0.92, 0.88))
	for i in 9:
		kit.main.add_cylinder(0.07, 0.07, 1.4 + 0.2 * (4 - absi(i - 4)), 6, Transform3D(Basis.IDENTITY, Vector3(-6.5, 1.8 + 0.1 * (4 - absi(i - 4)), 20.4 + i * 0.15)), Color(0.75, 0.75, 0.72))


func _sacristy(kit: InteriorKit) -> void:
	kit.lamp(Vector2(9.7, 24.0), InteriorKit.CEILING, Vector2(0.9, 0.5))
	kit.shelves(Vector3(SACRISTY - 0.42, 0.0, 24.0), PI * 0.5, Vector3(3.6, 2.2, 0.45), WOOD, [Color(0.45, 0.08, 0.1), Color(0.75, 0.65, 0.4), Color(0.2, 0.25, 0.2)])
	kit.table(Vector3(9.4, 0.0, 26.8), 0.0, Vector3(2.0, 0.78, 0.8), WOOD, WOOD.darkened(0.3))
	for i in 5:
		kit.box(Vector3(0.09, 0.32, 0.09), Vector3(8.8 + i * 0.28, 0.95, 26.9), Color(0.35, 0.05, 0.1))
	for i in 4:
		kit.box(Vector3(0.3, 0.07 + 0.05 * i, 0.16), Vector3(8.9 + i * 0.33, 0.83, 26.55), Color(0.3, 0.55, 0.3))
	kit.lockers(Vector3(8.6, 0.0, 20.4), PI, 4, WOOD)
	kit.sign("VIN DE MESSE · RÉSERVE STRATÉGIQUE", Vector3(9.6, 2.2, DEPTH - 0.18), 0.1, GOLD, Vector3.FORWARD)
