class_name BasePlan
extends InteriorPlan
## Le bunker de la base militaire Punta Pólvora (jalon « Intérieurs »), sous
## l'enclos : on y descend par le monte-charge de la cabine de béton.
## - niveau −1 : cabine du monte-charge, sas de sécurité (guérite, portes
##   blindées), couloir ; à gauche le poste de commandement (table des
##   opérations, écrans radar, pupitres) et la salle des cartes ; à droite
##   l'armurerie, le dortoir et le bureau du général ;
## - niveau −2, par le grand escalier au bout du couloir : le hangar secret
##   (deux blindés, le prototype XR-86 sous sa bâche, caisses, pont roulant)
##   et la rampe qui remonte au hangar 2 de la cour (on entre et sort par là).

const LOWER := -6.0
const CEILING := 3.5
## Demi-largeur du couloir.
const AISLE := 1.75
const LIFT_DEPTH := 5.0
const SAS_END := 10.0
const WING := 18.0
const EAST := 15.75
const PC_END := 22.0
const ARMORY_END := 18.0
const DORM_END := 24.0
const UPPER_END := 30.0
## Escalier du hangar : de STAIR_TOP (niveau −1) à STAIR_FOOT (niveau −2).
const STAIR_TOP := 24.0
const STAIR_FOOT := 33.6
const HANGAR_FRONT := 34.0
const HANGAR_BACK := 62.0
const HANGAR_HALF := 20.0

const CONCRETE := Color(0.52, 0.53, 0.5)
const CONCRETE_DARK := Color(0.36, 0.37, 0.36)
const FLOOR_GREEN := Color(0.3, 0.36, 0.3)
const OLIVE := Color(0.33, 0.38, 0.24)
const OLIVE_DARK := Color(0.2, 0.24, 0.15)
const STEEL := Color(0.55, 0.57, 0.6)
const DARK := Color(0.1, 0.1, 0.12)
const YELLOW := Color(0.95, 0.78, 0.1)
const RED := Color(0.8, 0.1, 0.08)
const SCREEN := Color(0.15, 0.9, 0.35)
const WOOD := Color(0.45, 0.32, 0.2)
const NEON := Color(0.85, 1.0, 0.9)


func _init() -> void:
	wainscot = Color(0.2, 0.25, 0.17, 1.0)
	kind = LandmarkModel.BASE
	title = "Bunker"
	add_room("Monte-charge", Rect2(-2.5, 0.0, 5.0, LIFT_DEPTH), 0.0, CEILING)
	add_room("Sas de sécurité", Rect2(-3.0, LIFT_DEPTH, 6.0, SAS_END - LIFT_DEPTH), 0.0, CEILING)
	add_room("Couloir", Rect2(-AISLE, SAS_END, AISLE * 2.0, STAIR_TOP - SAS_END), 0.0, CEILING)
	add_room("Poste de commandement", Rect2(-WING, SAS_END, WING - AISLE, PC_END - SAS_END), 0.0, CEILING)
	add_room("Salle des cartes", Rect2(-WING, PC_END, WING - AISLE, UPPER_END - PC_END), 0.0, CEILING)
	add_room("Armurerie", Rect2(AISLE, SAS_END, EAST - AISLE, ARMORY_END - SAS_END), 0.0, CEILING)
	add_room("Dortoir", Rect2(AISLE, ARMORY_END, EAST - AISLE, DORM_END - ARMORY_END), 0.0, CEILING)
	add_room("Bureau du général", Rect2(AISLE, DORM_END, EAST - AISLE, UPPER_END - DORM_END), 0.0, CEILING)
	add_room("Escalier du hangar", Rect2(-AISLE, STAIR_TOP, AISLE * 2.0, HANGAR_FRONT - STAIR_TOP), LOWER, CEILING - LOWER)
	add_room("Hangar secret", Rect2(-HANGAR_HALF, HANGAR_FRONT, HANGAR_HALF * 2.0, HANGAR_BACK - HANGAR_FRONT), LOWER, CEILING - LOWER)
	spots["sas"] = Vector3(0.0, 0.0, 7.5)
	spots["commandement"] = Vector3(-10.0, 0.0, 13.0)
	spots["cartes"] = Vector3(-10.0, 0.0, 24.5)
	spots["armurerie"] = Vector3(8.5, 0.0, 14.0)
	spots["dortoir"] = Vector3(8.5, 0.0, 21.0)
	spots["general"] = Vector3(8.5, 0.0, 27.0)
	spots["coffre_general"] = Vector3(EAST - 1.3, 0.0, 28.5)
	spots["hangar"] = Vector3(0.0, LOWER, 40.0)
	spots["prototype"] = Vector3(0.0, LOWER, 48.5)
	spots["rampe"] = Vector3(0.0, LOWER, HANGAR_BACK - 3.0)
	# La rampe du hangar secret remonte au hangar 2 de la cour.
	portals.append({"name": "Rampe du hangar", "inside": Vector3(0.0, LOWER, HANGAR_BACK - 1.0),
			"facing": Vector3.FORWARD,
			"outside": LandmarkModel.base_hangar_door(), "out_facing": Vector3.FORWARD})
	# Soldats en alerte : on lui tire dessus dès qu'on la voit.
	guard_kind = &"soldat"
	guards = [
		[Vector3(2.2, 0.0, 8.8), 0.0],
		[Vector3(-0.8, 0.0, 21.0), 0.0],
		[Vector3(-5.0, 0.0, 20.5), PI * 0.5],
		[Vector3(12.5, 0.0, 16.8), PI * 0.5],
		[Vector3(-6.0, LOWER, 38.0), 0.0],
		[Vector3(6.0, LOWER, 38.0), 0.0],
		[Vector3(5.0, LOWER, 58.0), 0.0],
	]
	people = [
		[Vector3(-2.4, 0.0, 9.3), -PI * 0.5, CharacterVisual.Pose.NONE, &"soldat"],
		[Vector3(-13.0, 0.0, 11.6), 0.0, CharacterVisual.Pose.SIT, &"soldat"],
		[Vector3(-16.0, 0.0, 11.6), 0.0, CharacterVisual.Pose.SIT, &"soldat"],
		[Vector3(-8.5, 0.0, 18.2), 0.0, CharacterVisual.Pose.NONE, &"soldat"],
		[Vector3(-13.2, 0.0, 16.0), -PI * 0.5, CharacterVisual.Pose.TALK, &"soldat"],
		[Vector3(-6.0, 0.0, 27.5), -PI * 0.5, CharacterVisual.Pose.NONE, &"soldat"],
		[Vector3(9.0, 0.0, 11.5), 0.0, CharacterVisual.Pose.NONE, &"soldat"],
		[Vector3(8.5, 0.0, 20.0), PI * 0.5, CharacterVisual.Pose.NONE, &"soldat"],
		[Vector3(10.5, 0.0, 28.4), 0.0, CharacterVisual.Pose.SIT, &"soldat"],
		[Vector3(-7.0, LOWER, 44.0), PI * 0.5, CharacterVisual.Pose.NONE, &"docker"],
		[Vector3(4.6, LOWER, 49.0), PI * 0.5, CharacterVisual.Pose.NONE, &"soldat"],
	]


## On descend par la cabine du monte-charge, au milieu de la cour.
func origin_local() -> Vector3:
	return Vector3(0.0, 0.0, LandmarkModel.BASE_LIFT_Z)


func outside_door() -> Vector3:
	return Vector3(0.0, 0.0, LandmarkModel.BASE_LIFT_Z - 1.2)


## Deux niveaux sous terre : −1 (le haut) et −2 (le hangar).
func floor_name(level: int) -> String:
	var list := floors()
	if level < 0 or level >= list.size():
		return ""
	return "niveau −%d" % (list.size() - level)


func build(kit: InteriorKit) -> void:
	_shell(kit)
	_lift_and_sas(kit)
	_command(kit)
	_east_wing(kit)
	_hangar(kit)


func _shell(kit: InteriorKit) -> void:
	var D := InteriorKit
	var h := CEILING
	# Planchers : niveau −1 avec le trou de l'escalier, niveau −2 dessous.
	kit.slab(Rect2(-WING, 0.0, WING + EAST, STAIR_TOP), 0.0, FLOOR_GREEN)
	kit.slab(Rect2(-WING, STAIR_TOP, WING - AISLE, UPPER_END - STAIR_TOP), 0.0, FLOOR_GREEN)
	kit.slab(Rect2(AISLE, STAIR_TOP, EAST - AISLE, UPPER_END - STAIR_TOP), 0.0, FLOOR_GREEN)
	kit.slab(Rect2(-HANGAR_HALF, STAIR_TOP, HANGAR_HALF * 2.0, HANGAR_BACK - STAIR_TOP), LOWER, CONCRETE_DARK)
	kit.ceiling(Rect2(-HANGAR_HALF, 0.0, HANGAR_HALF * 2.0, HANGAR_BACK), h, CONCRETE_DARK)
	# Monte-charge et sas : murs latéraux, portes.
	kit.wall(Vector2(-2.5, 0.0), Vector2(2.5, 0.0), 0.0, h, STEEL, [[2.5, 2.2, 2.4]])
	kit.wall(Vector2(-2.5, 0.0), Vector2(-2.5, LIFT_DEPTH), 0.0, h, STEEL)
	kit.wall(Vector2(2.5, 0.0), Vector2(2.5, LIFT_DEPTH), 0.0, h, STEEL)
	kit.wall(Vector2(-3.0, LIFT_DEPTH), Vector2(3.0, LIFT_DEPTH), 0.0, h, CONCRETE, [[3.0, 2.2, 2.4]])
	kit.wall(Vector2(-3.0, LIFT_DEPTH), Vector2(-3.0, SAS_END), 0.0, h, CONCRETE)
	kit.wall(Vector2(3.0, LIFT_DEPTH), Vector2(3.0, SAS_END), 0.0, h, CONCRETE)
	# Mur du fond du sas et façades des ailes, porte blindée sur le couloir.
	kit.wall(Vector2(-WING, SAS_END), Vector2(EAST, SAS_END), 0.0, h, CONCRETE, [[WING, AISLE * 2.0, 2.6]])
	# Ailes : murs extérieurs et fond.
	kit.wall(Vector2(-WING, SAS_END), Vector2(-WING, UPPER_END), 0.0, h, CONCRETE)
	kit.wall(Vector2(EAST, SAS_END), Vector2(EAST, UPPER_END), 0.0, h, CONCRETE)
	kit.wall(Vector2(-WING, UPPER_END), Vector2(-AISLE, UPPER_END), 0.0, h, CONCRETE)
	kit.wall(Vector2(AISLE, UPPER_END), Vector2(EAST, UPPER_END), 0.0, h, CONCRETE)
	# Couloir : portes des pièces.
	kit.wall(Vector2(-AISLE, SAS_END), Vector2(-AISLE, STAIR_TOP), 0.0, h, CONCRETE,
			[[3.0, D.DOUBLE_DOOR, D.DOOR_HEIGHT], [13.0, D.DOOR_WIDTH, D.DOOR_HEIGHT]])
	kit.wall(Vector2(AISLE, SAS_END), Vector2(AISLE, STAIR_TOP), 0.0, h, CONCRETE,
			[D.door(5.8), D.door(10.0)])
	# Cloisons des ailes.
	kit.wall(Vector2(-WING, PC_END), Vector2(-AISLE, PC_END), 0.0, h, CONCRETE, [D.door(13.0)])
	kit.wall(Vector2(AISLE, ARMORY_END), Vector2(EAST, ARMORY_END), 0.0, h, CONCRETE)
	kit.wall(Vector2(AISLE, DORM_END), Vector2(EAST, DORM_END), 0.0, h, CONCRETE, [D.door(6.5)])
	# Bureau du général : porte depuis le dortoir seulement (secret défense).
	# Cage de l'escalier, du niveau −2 au plafond.
	for side: float in [-1.0, 1.0]:
		kit.wall(Vector2(side * AISLE, STAIR_TOP), Vector2(side * AISLE, HANGAR_FRONT), LOWER, h - LOWER, CONCRETE)
	# Hangar : murs de 9,5 m, ouverture de l'escalier, la rampe au fond.
	kit.wall(Vector2(-HANGAR_HALF, HANGAR_FRONT), Vector2(HANGAR_HALF, HANGAR_FRONT), LOWER, h - LOWER, CONCRETE,
			[[HANGAR_HALF, AISLE * 2.0, h - LOWER - 0.01]])
	kit.wall(Vector2(-HANGAR_HALF, HANGAR_FRONT), Vector2(-HANGAR_HALF, HANGAR_BACK), LOWER, h - LOWER, CONCRETE)
	kit.wall(Vector2(HANGAR_HALF, HANGAR_FRONT), Vector2(HANGAR_HALF, HANGAR_BACK), LOWER, h - LOWER, CONCRETE)
	kit.wall(Vector2(-HANGAR_HALF, HANGAR_BACK), Vector2(HANGAR_HALF, HANGAR_BACK), LOWER, h - LOWER, CONCRETE)
	kit.stairs(Vector3(0.0, LOWER, STAIR_FOOT), Vector3(0.0, 0.0, STAIR_TOP), AISLE * 2.0 - 0.1, CONCRETE, YELLOW)
	# Néons du niveau −1.
	for z: float in [12.0, 16.0, 20.0]:
		kit.lamp(Vector2(0.0, z), h, Vector2(0.3, 1.6), NEON)
	for at: Vector2 in [Vector2(-13.0, 13.0), Vector2(-6.0, 13.0), Vector2(-13.0, 19.0), Vector2(-6.0, 19.0),
			Vector2(-10.0, 26.0), Vector2(8.5, 14.0), Vector2(8.5, 21.0), Vector2(8.5, 27.0)]:
		kit.lamp(at, h, Vector2(1.6, 0.3), NEON)
	kit.lamp(Vector2(0.0, 2.5), h, Vector2(1.0, 1.0), NEON)
	kit.lamp(Vector2(0.0, 7.5), h, Vector2(1.6, 0.3), NEON)
	kit.lamp(Vector2(0.0, 29.0), h, Vector2(0.3, 1.6), NEON)


## Cabine du monte-charge (boutons, grillage) et sas (guérite, détecteur).
func _lift_and_sas(kit: InteriorKit) -> void:
	kit.panel(Vector3(2.45, 1.3, 1.0), Vector2(0.3, 0.6), Vector3.LEFT, DARK)
	for k in 3:
		kit.panel(Vector3(2.42, 1.1 + k * 0.18, 1.0), Vector2(0.1, 0.1), Vector3.LEFT, [SCREEN, YELLOW, RED][k], true)
	kit.sign("NIVEAU −1 · CHARGE MAX 2 T (OU 1 GÉNÉRAL)", Vector3(0.0, 2.7, 0.2), 0.14, YELLOW, Vector3.BACK)
	for k in 6:
		kit.box(Vector3(0.05, CEILING, 0.05), Vector3(-2.3, CEILING * 0.5, 0.5 + k * 0.8), STEEL.darkened(0.3))
		kit.box(Vector3(0.05, CEILING, 0.05), Vector3(2.3, CEILING * 0.5, 0.5 + k * 0.8), STEEL.darkened(0.3))
	# Bandes jaunes et noires au sol de la porte blindée.
	for k in 8:
		kit.box(Vector3(0.4, 0.02, 0.4), Vector3(-AISLE + 0.2 + k * 0.45, 0.02, SAS_END - 0.3), YELLOW if k % 2 == 0 else DARK)
	# Guérite vitrée du planton.
	kit.box(Vector3(1.4, 1.0, 2.0), Vector3(-2.2, 0.5, 7.5), OLIVE_DARK, true)
	kit.glass.add_box(Vector3(0.05, 1.0, 2.0), Transform3D(Basis.IDENTITY, Vector3(-1.5, 1.5, 7.5)), Color(0.7, 0.85, 0.8))
	kit.box(Vector3(0.6, 0.4, 0.5), Vector3(-2.2, 1.2, 7.0), DARK)
	kit.panel(Vector3(-1.89, 1.2, 7.0), Vector2(0.4, 0.3), Vector3.RIGHT, SCREEN, true)
	# Portique de détection, côté droit.
	for z: float in [6.8, 8.2]:
		kit.box(Vector3(0.2, 2.3, 0.2), Vector3(1.8, 1.15, z), STEEL, true)
	kit.box(Vector3(0.2, 0.25, 1.6), Vector3(1.8, 2.4, 7.5), STEEL)
	kit.sign("CONTRÔLE · ARMES INTERDITES (SAUF LES NÔTRES)", Vector3(0.0, 2.8, SAS_END - 0.2), 0.14, YELLOW, Vector3.FORWARD)
	# Porte blindée ouverte, plaquée contre le mur.
	kit.box(Vector3(0.3, 2.5, AISLE * 2.0), Vector3(AISLE + 0.4, 1.25, SAS_END + 1.9), STEEL.darkened(0.2), true)
	kit.box(Vector3(0.1, 0.5, 0.5), Vector3(AISLE + 0.2, 1.3, SAS_END + 1.9), YELLOW)


## Poste de commandement et salle des cartes.
func _command(kit: InteriorKit) -> void:
	# Table des opérations : l'île en relief, petits drapeaux.
	var table := Vector3(-10.0, 0.0, 16.0)
	kit.box(Vector3(5.0, 0.9, 3.0), table + Vector3(0, 0.45, 0), OLIVE_DARK, true)
	kit.lights.add_box(Vector3(4.6, 0.04, 2.6), Transform3D(Basis.IDENTITY, table + Vector3(0, 0.92, 0)), Color(0.25, 0.4, 0.6))
	kit.box(Vector3(2.6, 0.1, 1.6), table + Vector3(-0.2, 0.97, 0.1), Color(0.4, 0.55, 0.3))
	kit.box(Vector3(0.6, 0.35, 0.6), table + Vector3(0.4, 1.12, -0.1), Color(0.45, 0.35, 0.25))
	for k in 5:
		kit.box(Vector3(0.04, 0.3, 0.04), table + Vector3(-1.2 + k * 0.55, 1.15, -0.5 + (k % 2) * 0.8), RED)
	# Pupitres et écrans radar le long du mur avant.
	for k in 5:
		var x := -16.0 + k * 3.0
		if absf(x + AISLE) < 1.2:
			continue
		kit.counter(Vector3(x, 0.0, SAS_END + 0.5), PI, Vector3(2.4, 0.8, 0.9), CONCRETE_DARK, STEEL)
		kit.office_chair(Vector3(x, 0.0, SAS_END + 1.5), 0.0, OLIVE_DARK)
		kit.box(Vector3(2.4, 0.9, 0.3), Vector3(x, 1.25, SAS_END + 0.2), DARK)
		kit.panel(Vector3(x - 0.55, 1.3, SAS_END + 0.36), Vector2(0.8, 0.6), Vector3.BACK, SCREEN * 0.6, true)
		kit.panel(Vector3(x + 0.55, 1.3, SAS_END + 0.36), Vector2(0.8, 0.6), Vector3.BACK, Color(0.1, 0.3, 0.12), true)
		for b in 4:
			kit.lights.add_box(Vector3(0.08, 0.04, 0.08), Transform3D(Basis.IDENTITY, Vector3(x - 0.6 + b * 0.4, 0.82, SAS_END + 0.6)), [RED, YELLOW, SCREEN, RED][b])
	# Grand écran radar rond au mur ouest, horloges du monde.
	kit.panel(Vector3(-WING + 0.2, 2.0, 16.0), Vector2(3.0, 2.2), Vector3.RIGHT, Color(0.04, 0.12, 0.06), true)
	for r in 3:
		kit.panel(Vector3(-WING + 0.25, 2.0, 16.0), Vector2(0.9 + r * 0.8, 0.04), Vector3.RIGHT, SCREEN, true)
	kit.panel(Vector3(-WING + 0.26, 2.0, 16.0), Vector2(0.04, 2.0), Vector3.RIGHT, SCREEN, true)
	for k in 3:
		kit.panel(Vector3(-WING + 0.2, 3.0, 12.5 + k * 1.0), Vector2(0.6, 0.3), Vector3.RIGHT, DARK)
	kit.sign("PUERTO GHETTO · MOSCOU · WASHINGTON", Vector3(-WING + 0.25, 3.35, 13.5), 0.1, YELLOW, Vector3.RIGHT)
	kit.sign("POSTE DE COMMANDEMENT · DEFCON 4 (DEPUIS 1962)", Vector3(-10.0, 2.9, PC_END - 0.2), 0.16, YELLOW, Vector3.FORWARD)
	kit.panel(Vector3(-4.0, 2.3, PC_END - 0.2), Vector2(1.0, 0.5), Vector3.FORWARD, RED, true)
	# Salle des cartes : cartes punaisées, classeurs, table à dessin.
	kit.painting(Vector3(-10.0, 1.9, UPPER_END - 0.2), Vector2(5.0, 2.0), Vector3.FORWARD, Color(0.75, 0.8, 0.65), WOOD)
	kit.painting(Vector3(-WING + 0.2, 1.9, 26.0), Vector2(3.0, 1.6), Vector3.RIGHT, Color(0.55, 0.7, 0.85), WOOD)
	for k in 4:
		for j in 2:
			kit.cabinet(Vector3(-3.75 - k * 1.0 + j * 0.5, 0.0, PC_END + 0.45), PI, OLIVE)
	kit.table(Vector3(-10.0, 0.0, 26.0), 0.0, Vector3(3.0, 0.9, 1.6), WOOD, WOOD.darkened(0.3))
	kit.box(Vector3(2.6, 0.03, 1.4), Vector3(-10.0, 0.92, 26.0), Color(0.9, 0.88, 0.8))
	kit.sign("OPÉRATION « IGUANE ROSE » · TOP SECRET", Vector3(-10.0, 3.1, UPPER_END - 0.25), 0.14, RED, Vector3.FORWARD)


## Armurerie (râteliers, caisses), dortoir (lits superposés), bureau du général.
func _east_wing(kit: InteriorKit) -> void:
	# Armurerie : râteliers de fusils le long des murs, caisses de munitions.
	for k in 4:
		var z := SAS_END + 1.2 + k * 1.8
		kit.box(Vector3(0.5, 1.8, 1.5), Vector3(EAST - 0.35, 0.9, z), OLIVE_DARK, true)
		for g in 5:
			kit.box(Vector3(0.08, 1.1, 0.06), Vector3(EAST - 0.62, 1.0, z - 0.6 + g * 0.3), DARK)
	for k in 3:
		kit.box(Vector3(1.0, 0.5, 0.6), Vector3(6.0 + k * 1.2, 0.25, SAS_END + 0.5), OLIVE, true)
		kit.box(Vector3(1.0, 0.5, 0.6), Vector3(6.0 + k * 1.2, 0.75, SAS_END + 0.5), OLIVE.darkened(0.15), true)
	kit.table(Vector3(8.5, 0.0, 15.5), 0.0, Vector3(3.0, 0.9, 1.2), STEEL.darkened(0.2), STEEL.darkened(0.4))
	kit.box(Vector3(0.9, 0.25, 0.3), Vector3(8.0, 1.03, 15.5), DARK)
	kit.box(Vector3(0.5, 0.35, 0.35), Vector3(9.3, 1.07, 15.4), OLIVE)
	kit.sign("ARMURERIE · SIGNEZ LE REGISTRE (OU PAS)", Vector3(8.5, 2.8, SAS_END + 0.2), 0.14, YELLOW, Vector3.BACK)
	# Dortoir : lits superposés et casiers.
	for k in 4:
		var x := 4.0 + k * 3.0
		kit.bed(Vector3(x, 0.0, DORM_END - 1.2), 0.0, Vector2(0.9, 2.0), OLIVE, STEEL)
		kit.box(Vector3(0.9, 0.06, 2.0), Vector3(x, 1.42, DORM_END - 1.2), STEEL)
		kit.box(Vector3(0.86, 0.14, 1.94), Vector3(x, 1.52, DORM_END - 1.2), Color(0.85, 0.84, 0.78))
		kit.box(Vector3(0.9, 0.06, 1.3), Vector3(x, 1.61, DORM_END - 1.5), OLIVE)
		for c: float in [-0.4, 0.4]:
			kit.box(Vector3(0.06, 1.7, 0.06), Vector3(x + c, 0.85, DORM_END - 0.25), STEEL)
		kit.lockers(Vector3(x, 0.0, ARMORY_END + 0.42), PI, 3, OLIVE.lightened(0.1))
	kit.sign("EXTINCTION DES FEUX 21 H · CLAIRON 5 H", Vector3(EAST - 0.2, 2.5, 21.0), 0.14, YELLOW, Vector3.LEFT)
	# Bureau du général : bureau, drapeau, médailles, coffre au mur.
	kit.desk(Vector3(10.5, 0.0, 27.5), 0.0, 2.6, WOOD, false, Color(0.3, 0.1, 0.08))
	kit.rug(Vector3(10.5, 0.0, 26.8), Vector2(4.4, 3.4), Color(0.35, 0.1, 0.1), Color(0.85, 0.66, 0.25))
	kit.sofa(Vector3(5.6, 0.0, 27.4), -PI * 0.5, 2.0, Color(0.25, 0.14, 0.08))
	kit.painting(Vector3(10.5, 2.0, UPPER_END - 0.2), Vector2(1.4, 1.8), Vector3.FORWARD, Color(0.4, 0.3, 0.25), Color(0.85, 0.66, 0.25))
	kit.box(Vector3(0.05, 2.6, 0.05), Vector3(13.5, 1.3, 29.3), Color(0.85, 0.66, 0.25))
	kit.box(Vector3(0.9, 0.6, 0.03), Vector3(13.95, 2.2, 29.3), Color(0.15, 0.4, 0.2))
	kit.box(Vector3(0.8, 0.9, 0.6), Vector3(EAST - 0.45, 0.45, 28.5), STEEL.darkened(0.4), true)
	kit.box(Vector3(0.05, 0.25, 0.25), Vector3(EAST - 0.77, 0.55, 28.5), Color(0.85, 0.66, 0.25))
	kit.sign("BUREAU DU GÉNÉRAL · FRAPPER, ATTENDRE, REPARTIR", Vector3(8.5, 2.9, DORM_END + 0.2), 0.13, YELLOW, Vector3.BACK)


## Hangar secret : blindés, prototype sous bâche, caisses, pont roulant, rampe.
func _hangar(kit: InteriorKit) -> void:
	var y := LOWER
	var h := CEILING - LOWER
	for x: float in [-14.0, -7.0, 7.0, 14.0]:
		for z: float in [40.0, 48.0, 56.0]:
			kit.lamp(Vector2(x, z), CEILING, Vector2(2.0, 0.4), NEON)
	# Marquages au sol.
	for k in 12:
		kit.box(Vector3(0.2, 0.02, 1.2), Vector3(0.0, y + 0.02, HANGAR_FRONT + 2.0 + k * 2.2), YELLOW)
	for side: float in [-1.0, 1.0]:
		_tank(kit, Vector3(side * 11.0, y, 44.0))
	# Prototype XR-86 « Cucaracha » : voiture volante sous une bâche à moitié tirée.
	var p := Vector3(0.0, y, 52.0)
	kit.box(Vector3(3.0, 0.9, 5.0), p + Vector3(0, 0.75, 0), Color(0.12, 0.13, 0.15), true)
	kit.box(Vector3(1.8, 0.7, 2.2), p + Vector3(0, 1.5, 0.3), Color(0.12, 0.13, 0.15))
	kit.glass.add_box(Vector3(1.7, 0.6, 1.6), Transform3D(Basis.IDENTITY, p + Vector3(0, 1.6, -0.3)), Color(0.3, 0.5, 0.6))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(2.6, 0.12, 1.6), p + Vector3(side * 2.6, 0.9, 0.5), Color(0.18, 0.2, 0.22))
		kit.lights.add_box(Vector3(0.5, 0.3, 0.1), Transform3D(Basis.IDENTITY, p + Vector3(side * 0.9, 0.8, 2.52)), Color(0.3, 0.8, 1.0))
	kit.box(Vector3(3.4, 0.05, 3.0), p + Vector3(0.3, 2.0, 1.4), OLIVE, false, Basis(Vector3.RIGHT, 0.25))
	kit.sign("PROTOTYPE XR-86 « CUCARACHA » · NE PAS DÉMARRER", p + Vector3(0, 0.6, -2.6), 0.16, YELLOW, Vector3.FORWARD)
	# Caisses d'armes empilées contre les murs.
	for k in 6:
		var at := Vector3(-HANGAR_HALF + 1.2, y, HANGAR_FRONT + 4.0 + k * 3.5)
		kit.box(Vector3(1.6, 1.2, 2.2), at + Vector3(0.3, 0.6, 0), OLIVE, true)
		if k % 2 == 0:
			kit.box(Vector3(1.4, 1.0, 2.0), at + Vector3(0.3, 1.7, 0), OLIVE.darkened(0.15), true)
		kit.box(Vector3(1.6, 1.2, 2.2), Vector3(-at.x, y, at.z) + Vector3(-0.3, 0.6, 0), OLIVE.darkened(0.1), true)
	# Pont roulant sous le plafond.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.4, 0.5, HANGAR_BACK - HANGAR_FRONT), Vector3(side * (HANGAR_HALF - 0.4), CEILING - 0.6, (HANGAR_FRONT + HANGAR_BACK) * 0.5), YELLOW)
	kit.box(Vector3(HANGAR_HALF * 2.0, 0.6, 0.6), Vector3(0.0, CEILING - 1.0, 48.0), YELLOW.darkened(0.1))
	kit.box(Vector3(0.6, 0.6, 0.8), Vector3(3.0, CEILING - 1.6, 48.0), DARK)
	kit.box(Vector3(0.05, 3.0, 0.05), Vector3(3.0, CEILING - 3.4, 48.0), DARK)
	# Rampe : grande porte vers le hangar 2 de la cour, lumière du jour en haut.
	kit.box(Vector3(10.0, 6.0, 0.2), Vector3(0.0, y + 3.0, HANGAR_BACK - 0.2), STEEL.darkened(0.25))
	for k in 8:
		kit.box(Vector3(10.0, 0.06, 0.1), Vector3(0.0, y + 0.5 + k * 0.7, HANGAR_BACK - 0.35), STEEL.darkened(0.45))
	kit.panel(Vector3(0.0, y + 6.4, HANGAR_BACK - 0.3), Vector2(10.0, 0.4), Vector3.FORWARD, Color(1.0, 0.85, 0.6), true)
	for k in 10:
		kit.box(Vector3(1.0, 0.03, 0.5), Vector3(-4.5 + k * 1.0, y + 0.03, HANGAR_BACK - 1.8), YELLOW if k % 2 == 0 else DARK)
	kit.sign("RAMPE · HANGAR 2 · SORTIE DES VÉHICULES", Vector3(0.0, y + 7.0, HANGAR_BACK - 0.35), 0.3, YELLOW, Vector3.FORWARD)
	kit.sign("HANGAR SECRET · CE HANGAR N'EXISTE PAS", Vector3(0.0, y + h - 1.6, HANGAR_FRONT + 0.2), 0.3, YELLOW, Vector3.BACK)


## Char léger : caisse, chenilles, tourelle, canon (vers −Z).
func _tank(kit: InteriorKit, at: Vector3) -> void:
	kit.box(Vector3(3.2, 1.0, 6.0), at + Vector3(0, 0.9, 0), OLIVE, true)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.7, 0.9, 6.4), at + Vector3(side * 1.75, 0.45, 0), DARK)
		for k in 5:
			kit.main.add_cylinder(0.35, 0.35, 0.72, 8, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), at + Vector3(side * 1.75, 0.4, -2.4 + k * 1.2)), Color(0.2, 0.2, 0.2))
	kit.main.add_cylinder(1.2, 1.0, 0.8, 10, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.8, 0.4)), OLIVE.darkened(0.1))
	kit.main.add_cylinder(0.12, 0.12, 3.6, 8, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + Vector3(0, 1.85, -2.6)), OLIVE_DARK)
	kit.box(Vector3(0.6, 0.15, 0.6), at + Vector3(0.5, 2.3, 0.8), DARK)
