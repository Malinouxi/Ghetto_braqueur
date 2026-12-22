class_name CommissariatPlan
extends InteriorPlan
## Le commissariat central : accueil, bureau de Lebœuf, interrogatoire, salle
## des inspecteurs, scellés (ses armes confisquées y dorment), cellules et
## vestiaire. On y entre libre ; on peut aussi en sortir comme ça.

const HALF := 11.0
const FRONT := 9.0
const MIDDLE := 17.0
const DEPTH := 24.0
const EVIDENCE_X := 4.0
const CELL_Z := 19.4

const WALL := Color(0.8, 0.82, 0.78)
const TILE := Color(0.62, 0.64, 0.66)
const BLUE := Color(0.14, 0.22, 0.42)
const WOOD := Color(0.42, 0.27, 0.16)
const METAL := Color(0.42, 0.45, 0.48)
const YELLOW := Color(1.0, 0.8, 0.25)


func _init() -> void:
	kind = ServiceModel.COMMISSARIAT
	title = "Commissariat"
	wainscot = Color(0.12, 0.19, 0.34, 1.0)
	lamp_tint = Color(0.94, 1.0, 0.95)
	add_room("Accueil", Rect2(-5.0, 0.0, 10.0, FRONT))
	add_room("Interrogatoire", Rect2(-HALF, 0.0, HALF - 5.0, FRONT))
	add_room("Bureau du commissaire", Rect2(5.0, 0.0, HALF - 5.0, FRONT))
	add_room("Salle des inspecteurs", Rect2(-HALF, FRONT, HALF + EVIDENCE_X, MIDDLE - FRONT))
	add_room("Scellés", Rect2(EVIDENCE_X, FRONT, HALF - EVIDENCE_X, MIDDLE - FRONT))
	add_room("Cellules", Rect2(-HALF, MIDDLE, HALF + 2.0, DEPTH - MIDDLE))
	add_room("Vestiaire", Rect2(2.0, MIDDLE, HALF - 2.0, DEPTH - MIDDLE))
	spots["accueil"] = Vector3(0.0, 0.0, 4.6)
	spots["leboeuf"] = Vector3(8.0, 0.0, 2.6)
	spots["interrogatoire"] = Vector3(-8.0, 0.0, 6.6)
	spots["scelles"] = Vector3(8.6, 0.0, 13.0)
	spots["cellules"] = Vector3(-4.0, 0.0, 18.3)
	actions = [[&"scelles", "Fouiller les scellés", spots["scelles"]]]
	guard_kind = &"policier"
	guards = [[Vector3(-3.9, 0.0, 2.2), -PI * 0.5], [Vector3(2.6, 0.0, 15.6), 0.0], [Vector3(0.6, 0.0, 18.2), PI * 0.5]]
	var P := CharacterVisual.Pose
	people = [
		[Vector3(-1.2, 0.0, 7.2), 0.0, P.NONE, &"policier"],
		[Vector3(1.4, 0.0, 7.2), 0.0, P.PHONE, &"policier"],
		[Vector3(4.45, 0.0, 2.0), PI * 0.5, P.SIT, &"ghetto"],
		[Vector3(4.45, 0.0, 4.0), PI * 0.5, P.SIT, &""],
		[Vector3(-8.0, 0.0, 3.1), PI, P.SIT, &"ghetto"],
		[Vector3(-8.0, 0.0, 5.45), 0.0, P.SIT, &"affaires"],
		[Vector3(-8.6, 0.0, 12.05), 0.0, P.SIT, &"affaires"],
		[Vector3(-4.6, 0.0, 12.05), 0.0, P.SIT, &"policier"],
		[Vector3(-4.6, 0.0, 15.65), 0.0, P.SIT, &"affaires"],
		[Vector3(-0.6, 0.0, 12.9), PI * 0.5, P.TALK, &"policier"],
		[Vector3(-9.4, 0.0, 23.2), 0.0, P.SIT, &"ghetto"],
		[Vector3(-5.6, 0.0, 21.0), 0.0, P.NONE, &"ghetto"],
		[Vector3(-0.6, 0.0, 22.6), 0.0, P.DANCE, &"plage"],
	]


func build(kit: InteriorKit) -> void:
	_shell(kit)
	_front(kit)
	_office(kit)
	_back(kit)


func _shell(kit: InteriorKit) -> void:
	var D := InteriorKit
	var h := D.CEILING
	kit.slab(Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), 0.0, TILE)
	kit.ceiling(Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), h, Color(0.85, 0.86, 0.84))
	kit.wall(Vector2(-HALF, 0.0), Vector2(HALF, 0.0), 0.0, h, WALL, [D.door(HALF, D.DOUBLE_DOOR)])
	kit.daylight(Vector3(0.0, 1.1, -0.45), Vector2(2.6, 2.3), Vector3.BACK, BLUE)
	kit.wall(Vector2(-HALF, DEPTH), Vector2(HALF, DEPTH), 0.0, h, WALL)
	kit.wall(Vector2(-HALF, 0.0), Vector2(-HALF, DEPTH), 0.0, h, WALL)
	kit.wall(Vector2(HALF, 0.0), Vector2(HALF, DEPTH), 0.0, h, WALL)
	kit.wall(Vector2(-5.0, 0.0), Vector2(-5.0, FRONT), 0.0, h, WALL)
	kit.wall(Vector2(5.0, 0.0), Vector2(5.0, FRONT), 0.0, h, WALL, [D.window(3.0, 3.0, 1.1, 2.2), D.door(7.4)])
	kit.wall(Vector2(-HALF, FRONT), Vector2(HALF, FRONT), 0.0, h, WALL, [D.door(3.0), D.door(13.4)])
	kit.wall(Vector2(EVIDENCE_X, FRONT), Vector2(EVIDENCE_X, MIDDLE), 0.0, h, WALL, [D.door(4.0)])
	kit.wall(Vector2(-HALF, MIDDLE), Vector2(HALF, MIDDLE), 0.0, h, WALL, [D.door(9.0), D.door(14.0, 1.2)])
	kit.wall(Vector2(2.0, MIDDLE), Vector2(2.0, DEPTH), 0.0, h, WALL)
	for at: Vector2 in [Vector2(0, 2.4), Vector2(0, 6.4), Vector2(-8, 4.4), Vector2(8, 3.0), Vector2(-7.5, 12.6), Vector2(-1.5, 12.6), Vector2(7.5, 13.0), Vector2(-8, 18.2), Vector2(-2, 18.2), Vector2(6.5, 20.5)]:
		kit.lamp(at, h, Vector2(1.6, 0.35), Color(0.9, 1.0, 0.92))


## Accueil, interrogatoire, bureau de Lebœuf.
func _front(kit: InteriorKit) -> void:
	kit.rug(Vector3(0.0, 0.0, 3.0), Vector2(3.0, 4.2), Color(0.14, 0.18, 0.3), YELLOW)
	kit.counter(Vector3(0.0, 0.0, 6.4), 0.0, Vector3(6.4, 1.1, 0.7), BLUE.lightened(0.1), Color(0.75, 0.72, 0.65))
	kit.computer(Vector3(-2.2, 1.1, 6.4), 0.0)
	kit.telephone(Vector3(0.6, 1.1, 6.4), 0.0, Color(0.1, 0.1, 0.12))
	kit.box(Vector3(0.12, 0.1, 0.12), Vector3(-0.4, 1.15, 6.2), YELLOW)
	kit.sign("ACCUEIL · PRENEZ UN TICKET (IL N'Y EN A PLUS)", Vector3(0.0, 0.72, 6.0), 0.13, Color.WHITE, Vector3.FORWARD)
	kit.sign("POLICÍA DE PUERTO GHETTO", Vector3(0.0, 2.95, FRONT - 0.2), 0.3, YELLOW, Vector3.FORWARD)
	kit.sign("PROTÉGER · SERVIR · ENCAISSER", Vector3(0.0, 2.55, FRONT - 0.2), 0.15, BLUE, Vector3.FORWARD)
	# Avis de recherche derrière l'accueil : le sien au milieu.
	for i in 6:
		var x := -4.3 + i * 0.95
		kit.poster(Vector3(x, 1.7, FRONT - 0.17), Vector2(0.62, 0.86), Vector3.FORWARD, Color(0.88, 0.82, 0.64), Color(0.9, 0.2, 0.5) if i == 3 else Color(0.25, 0.2, 0.18))
	kit.sign("SE BUSCA", Vector3(-1.45, 2.0, FRONT - 0.26), 0.08, Color.WHITE, Vector3.FORWARD)
	for z: float in [2.0, 4.0]:
		kit.bench(Vector3(4.55, 0.0, z), PI * 0.5, 1.7, WOOD)
	kit.bench(Vector3(-4.55, 0.0, 4.4), -PI * 0.5, 2.4, WOOD)
	kit.plant(Vector3(4.4, 0.0, 0.6), 1.7)
	kit.plant(Vector3(-4.4, 0.0, 0.6), 1.7)
	kit.clock(Vector3(-4.84, 2.6, 3.2), Vector3.RIGHT)
	kit.vending(Vector3(-4.45, 0.0, 7.6), -PI * 0.5, Color(0.75, 0.1, 0.1))
	# Interrogatoire : la table, la lampe dans les yeux, la glace sans tain.
	kit.table(Vector3(-8.0, 0.0, 4.3), 0.0, Vector3(1.8, 0.76, 0.9), METAL, METAL.darkened(0.3))
	kit.chair(Vector3(-8.0, 0.0, 3.05), PI, METAL.darkened(0.3))
	kit.chair(Vector3(-8.0, 0.0, 5.55), 0.0, METAL.darkened(0.3))
	kit.box(Vector3(0.05, 0.4, 0.05), Vector3(-7.4, 0.96, 4.4), D_BLACK)
	kit.lights.add_box(Vector3(0.22, 0.12, 0.22), Transform3D(Basis.IDENTITY, Vector3(-7.4, 1.2, 4.3)), Color(1.0, 0.95, 0.7))
	kit.box(Vector3(0.28, 0.14, 0.05), Vector3(-8.5, 0.84, 4.4), Color(0.25, 0.25, 0.28))
	kit.panel(Vector3(-HALF + 0.17, 1.65, 4.3), Vector2(2.8, 1.2), Vector3.RIGHT, METAL.darkened(0.4))
	kit.panel(Vector3(-HALF + 0.2, 1.65, 4.3), Vector2(2.6, 1.0), Vector3.RIGHT, Color(0.12, 0.16, 0.2))
	kit.sign("GLACE SANS TAIN · NE PAS FAIRE COUCOU", Vector3(-HALF + 0.25, 2.45, 4.3), 0.1, YELLOW, Vector3.RIGHT)
	kit.radiator(Vector3(-8.0, 0.45, 0.16), 1.6, Vector3.BACK)
	kit.bin(Vector3(-5.6, 0.0, 0.7))
	# Bureau du commissaire Lebœuf : grand bureau, coupes, coffre, canapé.
	kit.rug(Vector3(8.0, 0.0, 4.0), Vector2(4.0, 3.4), Color(0.45, 0.1, 0.1), YELLOW)
	kit.desk(Vector3(8.0, 0.0, 4.2), 0.0, 2.4, WOOD, false, Color(0.35, 0.1, 0.08))
	kit.box(Vector3(0.36, 0.1, 0.36), Vector3(7.4, 0.84, 4.2), Color(0.95, 0.6, 0.75))
	for i in 4:
		kit.main.add_cylinder(0.11, 0.11, 0.05, 8, Transform3D(Basis.IDENTITY, Vector3(7.3 + (i % 2) * 0.2, 0.92, 4.1 + (i / 2) * 0.2)), Color(0.75, 0.45, 0.2))
	kit.shelves(Vector3(9.8, 0.0, FRONT - 0.42), 0.0, Vector3(2.0, 2.2, 0.42), WOOD, [Color(0.6, 0.2, 0.15), Color(0.2, 0.3, 0.5), Color(0.75, 0.65, 0.4)])
	kit.sofa(Vector3(HALF - 0.65, 0.0, 4.6), PI * 0.5, 2.2, Color(0.32, 0.17, 0.1))
	kit.painting(Vector3(HALF - 0.17, 2.1, 4.6), Vector2(1.2, 0.9), Vector3.LEFT, Color(0.9, 0.55, 0.35), YELLOW)
	kit.box(Vector3(0.8, 0.9, 0.7), Vector3(6.0, 0.45, 0.6), Color(0.22, 0.26, 0.24), true)
	kit.box(Vector3(0.18, 0.18, 0.06), Vector3(6.0, 0.55, 0.97), YELLOW)
	kit.daylight(Vector3(8.6, 1.75, 0.17), Vector2(2.4, 1.2), Vector3.BACK, WOOD)
	for i in 9:
		kit.box(Vector3(2.4, 0.03, 0.05), Vector3(8.6, 1.25 + i * 0.13, 0.26), Color(0.8, 0.78, 0.7))
	kit.sign("COMMISSAIRE LEBŒUF · DONS EN LIQUIDE", Vector3(4.82, 2.6, 7.4), 0.12, YELLOW, Vector3.LEFT)


const D_BLACK := Color(0.07, 0.07, 0.09)


## Salle des inspecteurs, scellés.
func _office(kit: InteriorKit) -> void:
	for col in 3:
		for row in 2:
			if col == 2 and row == 1:
				continue
			kit.desk(Vector3(-8.6 + col * 4.0, 0.0, 11.2 + row * 3.6), 0.0, 1.8, Color(0.5, 0.48, 0.4), true)
	for i in 4:
		kit.cabinet(Vector3(-HALF + 0.42, 0.0, 10.4 + i * 0.55), -PI * 0.5, Color(0.42, 0.45, 0.4))
	# Tableau de liège de l'enquête : photos reliées par des fils rouges.
	var board := Vector3(-HALF + 0.17, 1.75, 14.6)
	kit.panel(board, Vector2(3.0, 1.5), Vector3.RIGHT, Color(0.55, 0.38, 0.22))
	for i in 8:
		kit.panel(board + Vector3(0.04, 0.4 - (i / 4) * 0.7, -1.1 + (i % 4) * 0.72), Vector2(0.3, 0.38), Vector3.RIGHT, Color(0.9, 0.88, 0.8) if i != 5 else Color(1.0, 0.35, 0.6))
	kit.panel(board + Vector3(0.05, 0.05, 0.0), Vector2(2.2, 0.02), Vector3.RIGHT, Color(0.85, 0.08, 0.08))
	kit.sign("SUSPECTE N° 1 : LA ROSE", board + Vector3(0.1, 0.92, 0.0), 0.12, YELLOW, Vector3.RIGHT)
	kit.vending(Vector3(-0.4, 0.0, MIDDLE - 0.55), 0.0, Color(0.1, 0.25, 0.6))
	kit.table(Vector3(-0.8, 0.0, 9.6), 0.0, Vector3(1.6, 0.85, 0.6), WOOD, D_BLACK)
	kit.box(Vector3(0.3, 0.42, 0.3), Vector3(-1.2, 1.06, 9.6), Color(0.15, 0.15, 0.17))
	for i in 5:
		kit.main.add_cylinder(0.12, 0.12, 0.06, 8, Transform3D(Basis.IDENTITY, Vector3(-0.8 + (i % 3) * 0.26, 0.89, 9.5 + (i / 3) * 0.25)), Color(0.85, 0.5, 0.45) if i % 2 else Color(0.7, 0.42, 0.18))
	kit.sign("BEIGNETS : 1 PAR AFFAIRE RÉSOLUE (STOCK INTACT)", Vector3(-0.8, 1.9, FRONT + 0.17), 0.09, BLUE, Vector3.BACK)
	kit.extinguisher(Vector3(3.7, 0.0, 9.3))
	kit.clock(Vector3(EVIDENCE_X - 0.17, 2.7, 11.2), Vector3.LEFT)
	# Scellés : rayonnages, cage, table, les armes confisquées.
	var goods := [Color(0.62, 0.48, 0.3), Color(0.7, 0.62, 0.45), Color(0.25, 0.3, 0.35), Color(0.5, 0.2, 0.16)]
	for z: float in [10.6, 15.4]:
		kit.shelves(Vector3(7.6, 0.0, z), PI if z < 12.0 else 0.0, Vector3(4.6, 2.3, 0.6), METAL, goods)
	kit.table(Vector3(9.7, 0.0, 13.0), PI * 0.5, Vector3(2.6, 0.9, 0.9), METAL, METAL.darkened(0.3))
	for i in 4:
		kit.box(Vector3(0.5, 0.05, 0.08), Vector3(9.7, 0.94, 12.1 + i * 0.5), D_BLACK, false, Basis(Vector3.UP, 0.4 * i))
	kit.box(Vector3(0.55, 0.18, 0.4), Vector3(9.8, 0.98, 14.0), Color(0.92, 0.9, 0.85))
	kit.sign("SCELLÉS · NE PAS SE SERVIR (LES GARS, SÉRIEUX)", Vector3(EVIDENCE_X - 0.18, 2.55, 13.0), 0.11, YELLOW, Vector3.LEFT)


## Cellules et vestiaire.
func _back(kit: InteriorKit) -> void:
	var h := InteriorKit.CEILING
	for i in 3:
		var x := -HALF + i * 4.33
		if i > 0:
			kit.wall(Vector2(x, CELL_Z), Vector2(x, DEPTH), 0.0, h, WALL.darkened(0.2))
		# Celle du milieu est restée ouverte.
		kit.bars(Vector2(x, CELL_Z), Vector2(x + 4.33, CELL_Z), 0.0, h, [3.2, 1.2] if i == 1 else [])
		kit.box(Vector3(1.9, 0.1, 0.7), Vector3(x + 1.3, 0.42, DEPTH - 0.55), METAL, false)
		kit.box(Vector3(1.8, 0.12, 0.64), Vector3(x + 1.3, 0.52, DEPTH - 0.55), Color(0.5, 0.45, 0.35))
		kit.shape(Vector3(1.9, 0.5, 0.7), Vector3(x + 1.3, 0.25, DEPTH - 0.55))
		kit.main.add_cylinder(0.2, 0.24, 0.42, 8, Transform3D(Basis.IDENTITY, Vector3(x + 3.7, 0.21, DEPTH - 0.5)), Color(0.85, 0.87, 0.88))
		kit.box(Vector3(0.4, 0.4, 0.14), Vector3(x + 3.7, 0.62, DEPTH - 0.24), Color(0.85, 0.87, 0.88))
		# Bâtons des jours comptés au mur.
		for k in 9:
			kit.panel(Vector3(x + 1.6 + k * 0.1, 1.7, DEPTH - 0.16), Vector2(0.02, 0.24), Vector3.FORWARD, Color(0.25, 0.25, 0.27))
		kit.lamp(Vector2(x + 2.2, 21.8), h, Vector2(0.6, 0.3), Color(1.0, 0.9, 0.65))
	kit.sign("CHUCHO ÉTAIT LÀ (1982, 83, 84, 85)", Vector3(-4.4, 2.2, DEPTH - 0.17), 0.12, Color(0.3, 0.28, 0.3), Vector3.FORWARD)
	kit.sign("CELLULES · 40 $ LA NUIT, PETIT DÉJEUNER NON COMPRIS", Vector3(-6.0, 2.75, MIDDLE - 0.17), 0.11, YELLOW, Vector3.FORWARD)
	kit.lockers(Vector3(6.6, 0.0, DEPTH - 0.4), 0.0, 14, BLUE.lightened(0.15))
	kit.lockers(Vector3(HALF - 0.4, 0.0, 20.0), PI * 0.5, 8, BLUE.lightened(0.15))
	kit.bench(Vector3(6.4, 0.0, 20.8), 0.0, 3.6, WOOD, false)
	kit.poster(Vector3(5.0, 1.8, MIDDLE + 0.17), Vector2(0.9, 1.2), Vector3.BACK, Color(0.9, 0.85, 0.7), BLUE)
	kit.sign("RAPPEL : TIRER D'ABORD, VISER ENSUITE", Vector3(7.8, 2.4, MIDDLE + 0.17), 0.12, BLUE, Vector3.BACK)
