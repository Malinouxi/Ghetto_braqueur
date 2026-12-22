class_name HopitalPlan
extends InteriorPlan
## L'hôpital : accueil et salle d'attente, pharmacie, radiologie, salle commune
## et bloc opératoire. L'infirmière recoud contre du liquide.

const HALF := 12.0
const FRONT := 9.0
const BACK := 12.0
const DEPTH := 22.0
const WARD_X := 2.0

const WALL := Color(0.86, 0.9, 0.88)
const TILE := Color(0.78, 0.82, 0.82)
const GREEN := Color(0.3, 0.62, 0.54)
const WHITE := Color(0.93, 0.94, 0.94)
const RED := Color(0.85, 0.12, 0.12)
const METAL := Color(0.62, 0.66, 0.69)


func _init() -> void:
	kind = ServiceModel.HOPITAL
	title = "Hôpital"
	wainscot = Color(0.26, 0.5, 0.45, 1.0)
	lamp_tint = Color(0.95, 1.0, 1.0)
	add_room("Accueil", Rect2(-6.0, 0.0, 12.0, FRONT))
	add_room("Pharmacie", Rect2(-HALF, 0.0, HALF - 6.0, FRONT))
	add_room("Radiologie", Rect2(6.0, 0.0, HALF - 6.0, FRONT))
	add_room("Couloir des brancards", Rect2(-HALF, FRONT, HALF * 2.0, BACK - FRONT))
	add_room("Salle commune", Rect2(-HALF, BACK, HALF + WARD_X, DEPTH - BACK))
	add_room("Bloc opératoire", Rect2(WARD_X, BACK, HALF - WARD_X, DEPTH - BACK))
	spots["accueil"] = Vector3(0.0, 0.0, 5.0)
	spots["pharmacie"] = Vector3(-9.0, 0.0, 5.4)
	spots["bloc"] = Vector3(7.0, 0.0, 14.6)
	spots["salle"] = Vector3(-5.0, 0.0, 17.0)
	actions = [[&"soins", "Se faire recoudre (%d $)" % InteriorActions.CARE_PRICE, spots["accueil"]]]
	var P := CharacterVisual.Pose
	people = [
		[Vector3(-0.8, 0.0, 7.4), 0.0, P.NONE, &"ambulancier"],
		[Vector3(1.3, 0.0, 7.4), 0.0, P.PHONE, &"ambulancier"],
		[Vector3(-5.35, 0.0, 2.1), -PI * 0.5, P.SIT, &"ghetto"],
		[Vector3(-5.35, 0.0, 4.5), -PI * 0.5, P.SIT, &""],
		[Vector3(5.35, 0.0, 3.3), PI * 0.5, P.SIT, &"plage"],
		[Vector3(-9.8, 0.0, 7.7), 0.0, P.NONE, &"affaires"],
		[Vector3(-9.0, 0.0, 14.8), PI, P.TALK, &"ambulancier"],
		[Vector3(-10.2, 0.62, 20.2), 0.0, P.LIE, &"ghetto"],
		[Vector3(-4.6, 0.62, 20.2), 0.0, P.LIE, &""],
		[Vector3(-10.2, 0.62, 13.8), PI, P.LIE, &"docker"],
		[Vector3(7.0, 0.98, 17.0), 0.0, P.LIE, &"riche"],
		[Vector3(5.8, 0.0, 17.0), -PI * 0.5, P.NONE, &"ambulancier"],
		[Vector3(8.2, 0.0, 17.4), PI * 0.5, P.SWING, &"ambulancier"],
		[Vector3(9.0, 0.0, 6.0), PI, P.NONE, &"touriste"],
	]


func build(kit: InteriorKit) -> void:
	_shell(kit)
	_front(kit)
	_ward(kit)
	_theatre(kit)


func _shell(kit: InteriorKit) -> void:
	var D := InteriorKit
	var h := D.CEILING
	kit.slab(Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), 0.0, TILE)
	kit.ceiling(Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), h, WHITE)
	kit.wall(Vector2(-HALF, 0.0), Vector2(HALF, 0.0), 0.0, h, WALL, [D.door(HALF, D.DOUBLE_DOOR)])
	kit.daylight(Vector3(0.0, 1.1, -0.45), Vector2(2.6, 2.3), Vector3.BACK, GREEN)
	kit.wall(Vector2(-HALF, DEPTH), Vector2(HALF, DEPTH), 0.0, h, WALL)
	kit.wall(Vector2(-HALF, 0.0), Vector2(-HALF, DEPTH), 0.0, h, WALL)
	kit.wall(Vector2(HALF, 0.0), Vector2(HALF, DEPTH), 0.0, h, WALL)
	for side: float in [-1.0, 1.0]:
		kit.wall(Vector2(side * 6.0, 0.0), Vector2(side * 6.0, FRONT), 0.0, h, WALL)
		kit.daylight(Vector3(side * 4.0, 1.8, 0.17), Vector2(1.8, 1.2), Vector3.BACK, WHITE)
		kit.radiator(Vector3(side * 4.0, 0.45, 0.16), 1.5, Vector3.BACK)
	kit.wall(Vector2(-HALF, FRONT), Vector2(HALF, FRONT), 0.0, h, WALL, [D.door(3.0), D.door(HALF - 4.6), D.door(HALF + 4.6), D.door(21.0)])
	kit.wall(Vector2(-HALF, BACK), Vector2(HALF, BACK), 0.0, h, WALL, [D.door(7.0, D.DOUBLE_DOOR), D.door(19.0, D.DOUBLE_DOOR)])
	kit.wall(Vector2(WARD_X, BACK), Vector2(WARD_X, DEPTH), 0.0, h, WALL)
	# Lignes de couleur au sol du couloir : les urgences en rouge.
	kit.box(Vector3(HALF * 2.0 - 0.4, 0.012, 0.12), Vector3(0.0, 0.007, 10.3), RED)
	kit.box(Vector3(HALF * 2.0 - 0.4, 0.012, 0.12), Vector3(0.0, 0.007, 10.6), GREEN)
	for at: Vector2 in [Vector2(-3, 3), Vector2(3, 3), Vector2(0, 7), Vector2(-9, 4.5), Vector2(9, 4.5), Vector2(-8, 10.5), Vector2(0, 10.5), Vector2(8, 10.5), Vector2(-8.5, 17), Vector2(-1.8, 17), Vector2(4.4, 20), Vector2(10, 14)]:
		kit.lamp(at, h, Vector2(1.6, 0.35), Color(0.92, 1.0, 1.0))


func _cross(kit: InteriorKit, center: Vector3, size: float, normal: Vector3) -> void:
	kit.panel(center, Vector2(size, size * 0.32), normal, RED)
	kit.panel(center, Vector2(size * 0.32, size), normal, RED)


func _front(kit: InteriorKit) -> void:
	kit.counter(Vector3(0.0, 0.0, 6.6), 0.0, Vector3(5.4, 1.1, 0.7), GREEN, WHITE)
	kit.computer(Vector3(-1.9, 1.1, 6.6), 0.0)
	kit.telephone(Vector3(1.0, 1.1, 6.6), 0.0, RED)
	_cross(kit, Vector3(0.0, 2.45, FRONT - 0.17), 0.9, Vector3.FORWARD)
	kit.sign("HOSPITAL SANTA MORFINA", Vector3(0.0, 3.1, FRONT - 0.18), 0.26, GREEN.darkened(0.3), Vector3.FORWARD)
	kit.sign("URGENCES : 6 H D'ATTENTE · URGENCES PAYÉES : 6 MIN", Vector3(0.0, 1.75, FRONT - 0.18), 0.12, RED, Vector3.FORWARD)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			kit.chair(Vector3(side * 5.45, 0.0, 1.5 + i * 0.8 + (0.6 if side < 0 else 0.0)), side * PI * 0.5, Color(0.9, 0.5, 0.2))
		kit.plant(Vector3(side * 5.3, 0.0, 0.7), 1.8, WHITE)
	kit.table(Vector3(-3.2, 0.0, 2.9), 0.0, Vector3(1.0, 0.42, 0.7), Color(0.5, 0.34, 0.2), METAL)
	for i in 3:
		kit.box(Vector3(0.24, 0.02, 0.32), Vector3(-3.4 + i * 0.22, 0.44 + i * 0.015, 2.9), [RED, Color(0.95, 0.8, 0.3), Color(0.4, 0.6, 0.9)][i], false, Basis(Vector3.UP, i * 0.5))
	kit.clock(Vector3(5.84, 2.6, 5.4), Vector3.LEFT)
	kit.poster(Vector3(-5.84, 1.9, 6.6), Vector2(0.8, 1.1), Vector3.RIGHT, WHITE, GREEN)
	kit.vending(Vector3(5.45, 0.0, 6.6), PI * 0.5, Color(0.15, 0.4, 0.75))
	# Pharmacie : comptoir, rayons pleins.
	kit.counter(Vector3(-9.8, 0.0, 6.8), 0.0, Vector3(3.2, 1.05, 0.6), WHITE, GREEN)
	var pills := [WHITE, Color(0.9, 0.35, 0.35), Color(0.35, 0.6, 0.85), Color(0.95, 0.8, 0.35), GREEN]
	kit.shelves(Vector3(-HALF + 0.42, 0.0, 3.2), -PI * 0.5, Vector3(5.0, 2.2, 0.45), WHITE, pills)
	kit.shelves(Vector3(-6.45, 0.0, 3.0), PI * 0.5, Vector3(4.4, 2.2, 0.45), WHITE, pills)
	kit.sign("PHARMACIE · ORDONNANCES FAITES SUR PLACE", Vector3(-9.0, 2.7, 0.18), 0.13, GREEN.darkened(0.2), Vector3.BACK)
	kit.lights.add_box(Vector3(0.7, 0.22, 0.05), Transform3D(Basis.IDENTITY, Vector3(-9.0, 2.2, 0.2)), Color(0.1, 0.9, 0.35))
	kit.lights.add_box(Vector3(0.22, 0.7, 0.05), Transform3D(Basis.IDENTITY, Vector3(-9.0, 2.2, 0.2)), Color(0.1, 0.9, 0.35))
	# Radiologie : appareil, négatoscope et ses radios.
	kit.table(Vector3(9.0, 0.0, 3.4), 0.0, Vector3(2.4, 0.8, 0.9), WHITE, METAL)
	kit.box(Vector3(0.24, 2.7, 0.24), Vector3(9.0, 1.35, 4.3), METAL, true)
	kit.box(Vector3(0.6, 0.4, 0.9), Vector3(9.0, 2.2, 3.7), WHITE)
	kit.main.add_cylinder(0.16, 0.24, 0.3, 10, Transform3D(Basis.IDENTITY, Vector3(9.0, 1.9, 3.5)), METAL)
	kit.panel(Vector3(HALF - 0.17, 1.8, 3.6), Vector2(2.6, 1.1), Vector3.LEFT, METAL.darkened(0.4))
	for i in 3:
		kit.panel(Vector3(HALF - 0.2, 1.8, 2.8 + i * 0.8), Vector2(0.7, 0.95), Vector3.LEFT, Color(0.3, 0.45, 0.55), true)
		for k in 5:
			kit.panel(Vector3(HALF - 0.23, 1.5 + k * 0.14, 2.8 + i * 0.8), Vector2(0.4 - absf(k - 2) * 0.07, 0.04), Vector3.LEFT, WHITE, true)
	kit.sign("NE RESPIREZ PLUS. VRAIMENT.", Vector3(9.0, 2.7, 0.18), 0.14, RED, Vector3.BACK)
	kit.desk(Vector3(7.2, 0.0, 7.4), PI, 1.6, METAL, true)
	# Brancards du couloir.
	for x: float in [-3.0, 11.0]:
		kit.bed(Vector3(x, 0.0, 11.4), PI * 0.5, Vector2(0.75, 1.9), GREEN, METAL)
	kit.extinguisher(Vector3(-HALF + 0.3, 0.0, 10.0))


## Salle commune : deux rangées de lits, rideaux, potences.
func _ward(kit: InteriorKit) -> void:
	for i in 5:
		var x := -10.2 + i * 2.8
		if i > 4:
			continue
		var cover: Color = [GREEN, Color(0.55, 0.7, 0.85), Color(0.85, 0.75, 0.55)][i % 3]
		kit.bed(Vector3(x, 0.0, DEPTH - 1.3), 0.0, Vector2(1.0, 2.1), cover, METAL)
		_drip(kit, Vector3(x + 0.75, 0.0, DEPTH - 0.6))
		kit.box(Vector3(0.45, 0.6, 0.4), Vector3(x - 0.85, 0.3, DEPTH - 0.5), WHITE, true)
		kit.box(Vector3(0.1, 0.2, 0.1), Vector3(x - 0.85, 0.7, DEPTH - 0.5), Color(0.5, 0.8, 0.95))
		kit.panel(Vector3(x, 1.0, DEPTH - 2.42), Vector2(0.3, 0.38), Vector3.FORWARD, WHITE)
		if i < 4:
			_curtain(kit, Vector3(x + 1.4, 0.0, DEPTH - 1.3))
		if i != 2 and i != 1:
			kit.bed(Vector3(x, 0.0, BACK + 1.3), PI, Vector2(1.0, 2.1), cover.darkened(0.1), METAL)
	for x: float in [-8.8, -3.2]:
		kit.daylight(Vector3(x, 2.1, DEPTH - 0.17), Vector2(1.8, 1.1), Vector3.FORWARD, WHITE)
	kit.sign("SALLE COMMUNE · LES LITS SONT NUMÉROTÉS, LES DRAPS AUSSI", Vector3(-5.0, 2.9, BACK + 0.18), 0.13, GREEN.darkened(0.3), Vector3.BACK)


func _drip(kit: InteriorKit, at: Vector3) -> void:
	kit.box(Vector3(0.03, 1.9, 0.03), at + Vector3(0, 0.95, 0), METAL)
	kit.box(Vector3(0.4, 0.04, 0.4), at + Vector3(0, 0.03, 0), METAL)
	kit.box(Vector3(0.16, 0.26, 0.06), at + Vector3(0, 1.72, 0), Color(0.75, 0.15, 0.15))


func _curtain(kit: InteriorKit, at: Vector3) -> void:
	kit.box(Vector3(0.03, 0.03, 2.3), at + Vector3(0, 2.25, 0), METAL)
	for k in 9:
		kit.box(Vector3(0.05 + 0.03 * (k % 2), 1.8, 0.14), at + Vector3(0.0, 1.32, 0.2 + k * 0.1), Color(0.55, 0.78, 0.74).lightened(0.12 * (k % 2)))


## Bloc : la table, la lampe ronde, le chariot, un peu trop de rouge.
func _theatre(kit: InteriorKit) -> void:
	var at := Vector3(7.0, 0.0, 17.0)
	kit.box(Vector3(0.5, 0.7, 0.8), at + Vector3(0, 0.35, 0), METAL, true)
	kit.box(Vector3(0.8, 0.14, 2.1), at + Vector3(0, 0.82, 0), GREEN, true)
	kit.box(Vector3(0.05, 0.7, 0.05), at + Vector3(0, 3.1, 0), METAL)
	kit.main.add_cylinder(0.75, 0.45, 0.2, 14, Transform3D(Basis.IDENTITY, at + Vector3(0, 2.7, 0)), WHITE)
	for i in 6:
		var a := TAU * i / 6.0
		kit.lights.add_cylinder(0.14, 0.14, 0.03, 8, Transform3D(Basis.IDENTITY, at + Vector3(cos(a) * 0.45, 2.58, sin(a) * 0.45)), Color(1.0, 1.0, 0.9))
	kit.lamps.append([at + Vector3(0, 2.6, 0), 1.3, 3.0])
	kit.table(at + Vector3(2.6, 0.0, -0.2), PI * 0.5, Vector3(1.4, 0.9, 0.55), METAL, METAL.darkened(0.3))
	for i in 7:
		kit.box(Vector3(0.28, 0.02, 0.03), at + Vector3(2.6, 0.92, -0.75 + i * 0.17), Color(0.85, 0.88, 0.9))
	kit.box(Vector3(0.5, 0.12, 0.08), at + Vector3(2.6, 0.98, 0.42), Color(0.9, 0.45, 0.1))
	# Moniteur cardiaque.
	kit.box(Vector3(0.5, 1.1, 0.45), at + Vector3(-2.4, 0.55, 1.4), METAL, true)
	kit.box(Vector3(0.55, 0.42, 0.4), at + Vector3(-2.4, 1.32, 1.4), WHITE)
	kit.lights.add_box(Vector3(0.42, 0.28, 0.02), Transform3D(Basis.IDENTITY, at + Vector3(-2.4, 1.33, 1.19)), Color(0.02, 0.2, 0.08))
	for k in 7:
		kit.lights.add_box(Vector3(0.05, 0.02 if k != 3 else 0.18, 0.01), Transform3D(Basis.IDENTITY, at + Vector3(-2.56 + k * 0.055, 1.32, 1.175)), Color(0.2, 1.0, 0.4))
	_drip(kit, at + Vector3(-0.9, 0, 1.1))
	for p: Array in [[0.9, 0.9, 0.5], [1.3, -0.6, 0.3], [-0.8, -1.2, 0.36], [1.7, 1.5, 0.2]]:
		kit.main.add_cylinder(p[2], p[2], 0.012, 9, Transform3D(Basis.IDENTITY, at + Vector3(p[0], 0.008, p[1])), Color(0.5, 0.04, 0.04))
	kit.lockers(Vector3(HALF - 0.4, 0.0, 18.6), PI * 0.5, 8, WHITE.darkened(0.12))
	kit.counter(Vector3(6.6, 0.0, DEPTH - 0.5), 0.0, Vector3(6.0, 0.95, 0.6), WHITE, METAL)
	kit.box(Vector3(0.9, 0.06, 0.4), Vector3(5.6, 0.96, DEPTH - 0.5), METAL.darkened(0.4))
	kit.sign("BLOC · TAUX DE RÉUSSITE : OUI", Vector3(7.0, 2.7, DEPTH - 0.18), 0.18, GREEN.darkened(0.3), Vector3.FORWARD)
