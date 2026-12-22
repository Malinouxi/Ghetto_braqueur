class_name PlanquePlan
extends InteriorPlan
## La planque : en bas la laverie de Chucho, en haut le studio où elle dort,
## se change et range ce qu'on ne range nulle part ailleurs.

const HALF := 5.5
const DEPTH := 10.5
const STORY := 3.2
const UPPER := 3.5
const STAIR_X := 4.45
const STAIR_EDGE := 3.45
const STAIR_FROM := 2.6
const STAIR_TO := 8.6

const PINK := Color(0.93, 0.55, 0.66)
const MINT := Color(0.6, 0.85, 0.77)
const WHITE := Color(0.92, 0.93, 0.94)
const WOOD := Color(0.5, 0.31, 0.18)
const YELLOW := Color(1.0, 0.8, 0.3)


func _init() -> void:
	kind = LandmarkModel.PLANQUE
	title = "Laverie de Chucho"
	wainscot = Color(0.35, 0.62, 0.58, 0.75)
	lamp_tint = Color(1.0, 0.93, 0.84)
	entry = Vector3(0.0, 0.0, 2.6)
	add_room("Laverie", Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), 0.0, STORY)
	add_room("Studio", Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), UPPER, STORY)
	spots["laverie"] = Vector3(0.0, 0.0, 5.0)
	spots["lit"] = Vector3(-3.0, UPPER, 7.6)
	spots["armoire"] = Vector3(0.6, UPPER, 9.0)
	spots["cuisine"] = Vector3(-4.2, UPPER, 1.6)
	actions = [[&"dormir", Hideout.HINT, spots["lit"]], [&"armoire", "S'habiller", spots["armoire"]]]
	var P := CharacterVisual.Pose
	people = [
		[Vector3(0.9, 0.0, 6.0), 0.0, P.SIT, &""],
		[Vector3(-3.4, 0.0, 4.2), PI, P.IDLE_HIPS, &"ghetto"],
	]


## La porte vitrée de la laverie, à l'autre bout de la façade (celle du
## studio reste la planque : dormir sans monter l'escalier).
func outside_door() -> Vector3:
	return Vector3(LandmarkModel.PLANQUE_SHOP_DOOR, 0.0, ServiceModel.facade_z(kind) - 0.9)


func build(kit: InteriorKit) -> void:
	_shell(kit)
	_laundry(kit)
	_studio(kit)


func _shell(kit: InteriorKit) -> void:
	var D := InteriorKit
	var tiles := Rect2(-HALF, 0.0, HALF * 2.0, DEPTH)
	kit.slab(tiles, 0.0, Color(0.8, 0.82, 0.8))
	for i in 11:
		for j in 10:
			if (i + j) % 2 == 0:
				kit.box(Vector3(1.0, 0.012, 1.0), Vector3(-HALF + 0.5 + i, 0.007, 0.5 + j), InteriorKit.tagged(MINT.darkened(0.25), InteriorKit.TAG_FLOOR))
	var boards := Color(0.55, 0.35, 0.2)
	kit.slab(Rect2(-HALF, 0.0, HALF + STAIR_EDGE, DEPTH), UPPER, boards)
	kit.slab(Rect2(STAIR_EDGE, 0.0, HALF - STAIR_EDGE, STAIR_FROM), UPPER, boards)
	kit.slab(Rect2(STAIR_EDGE, STAIR_TO, HALF - STAIR_EDGE, DEPTH - STAIR_TO), UPPER, boards)
	kit.ceiling(tiles, UPPER + STORY, Color(0.9, 0.86, 0.8))
	for y: float in [0.0, UPPER]:
		var tint := WHITE.lerp(MINT, 0.3) if y == 0.0 else PINK.lightened(0.25)
		var h := UPPER if y == 0.0 else STORY
		kit.wall(Vector2(-HALF, 0.0), Vector2(HALF, 0.0), y, h, tint, [D.door(HALF, 1.8)] if y == 0.0 else [])
		kit.wall(Vector2(-HALF, DEPTH), Vector2(HALF, DEPTH), y, h, tint)
		kit.wall(Vector2(-HALF, 0.0), Vector2(-HALF, DEPTH), y, h, tint)
		kit.wall(Vector2(HALF, 0.0), Vector2(HALF, DEPTH), y, h, tint)
	kit.daylight(Vector3(0.0, 1.1, -0.45), Vector2(2.0, 2.3), Vector3.BACK, WHITE)
	kit.stairs(Vector3(STAIR_X, 0.0, STAIR_FROM), Vector3(STAIR_X, UPPER, STAIR_TO), 1.8, WOOD, YELLOW)
	kit.wall(Vector2(STAIR_EDGE, STAIR_FROM + 1.4), Vector2(STAIR_EDGE, STAIR_TO), 0.0, UPPER - 0.3, MINT)
	kit.railing(Vector3(STAIR_EDGE, UPPER, STAIR_FROM), Vector3(STAIR_EDGE, UPPER, STAIR_TO), WOOD)
	kit.railing(Vector3(STAIR_EDGE, UPPER, STAIR_FROM), Vector3(HALF, UPPER, STAIR_FROM), WOOD)
	kit.lamp(Vector2(-2.0, 3.0), STORY, Vector2(1.8, 0.3), Color(0.9, 1.0, 1.0))
	kit.lamp(Vector2(-2.0, 7.4), STORY, Vector2(1.8, 0.3), Color(0.9, 1.0, 1.0))


## Machine à laver à hublot ; face vers −Z.
func _washer(kit: InteriorKit, at: Vector3, yaw: float, color: Color, suds: Color) -> void:
	kit.part(at, yaw, Vector3(0.78, 1.0, 0.7), Vector3(0, 0.5, 0), color)
	kit.part(at, yaw, Vector3(0.7, 0.14, 0.02), Vector3(0, 0.9, -0.355), color.darkened(0.35))
	kit.part(at, yaw, Vector3(0.1, 0.07, 0.03), Vector3(0.24, 0.9, -0.37), YELLOW)
	var turn := Basis(Vector3.UP, yaw)
	var lying := turn * Basis(Vector3.RIGHT, PI * 0.5)
	kit.main.add_cylinder(0.27, 0.27, 0.05, 12, Transform3D(lying, at + turn * Vector3(0, 0.47, -0.36)), InteriorKit.STEEL)
	kit.main.add_cylinder(0.2, 0.2, 0.03, 12, Transform3D(lying, at + turn * Vector3(0, 0.47, -0.385)), suds)
	kit.part(at, yaw + 0.4, Vector3(0.18, 0.1, 0.02), Vector3(0.03, 0.42, -0.4), suds.lightened(0.4))
	kit.solid(at, yaw, Vector3(0.78, 1.0, 0.7))


func _laundry(kit: InteriorKit) -> void:
	var suds := [Color(0.35, 0.55, 0.8), Color(0.85, 0.35, 0.55), Color(0.3, 0.6, 0.5), Color(0.6, 0.1, 0.12)]
	for i in 9:
		_washer(kit, Vector3(-HALF + 0.5, 0.0, 1.2 + i * 0.85), -PI * 0.5, WHITE, suds[i % 4] if i != 6 else suds[3])
	# Séchoirs superposés au fond.
	for i in 7:
		var x := -3.9 + i * 0.95
		_washer(kit, Vector3(x, 0.0, DEPTH - 0.5), 0.0, Color(0.95, 0.8, 0.45), Color(0.25, 0.22, 0.25))
		_washer(kit, Vector3(x, 1.02, DEPTH - 0.5), 0.0, Color(0.95, 0.8, 0.45), suds[(i + 1) % 3])
	# Tables à plier, paniers, linge.
	kit.table(Vector3(-0.6, 0.0, 4.4), 0.0, Vector3(3.0, 0.9, 1.0), MINT, WHITE)
	for i in 5:
		kit.box(Vector3(0.36, 0.06 + 0.05 * (i % 3), 0.3), Vector3(-1.7 + i * 0.5, 0.95, 4.4), [PINK, WHITE, YELLOW, MINT.darkened(0.3), Color(0.3, 0.45, 0.8)][i])
	kit.box(Vector3(0.7, 0.5, 0.5), Vector3(1.6, 0.25, 2.9), Color(0.3, 0.5, 0.85), true)
	kit.box(Vector3(0.6, 0.16, 0.4), Vector3(1.6, 0.55, 2.9), WHITE)
	for i in 4:
		kit.chair(Vector3(0.9 - i * 0.6, 0.0, 6.2), 0.0, [PINK, YELLOW, MINT.darkened(0.2), PINK][i])
	kit.plant(Vector3(-4.6, 0.0, 9.0), 1.5)
	kit.vending(Vector3(2.3, 0.0, 0.62), PI, Color(0.2, 0.5, 0.75))
	kit.clock(Vector3(-HALF + 0.17, 2.4, 5.0), Vector3.RIGHT)
	kit.poster(Vector3(-2.6, 1.8, 0.17), Vector2(0.9, 1.2), Vector3.BACK, YELLOW, Color(0.8, 0.2, 0.4))
	kit.sign("LAVANDERÍA BURBUJAS", Vector3(-0.5, 2.8, DEPTH - 0.2), 0.3, Color(0.9, 0.3, 0.5), Vector3.FORWARD)
	kit.sign("SANG : CYCLE FROID · PAS DE QUESTIONS", Vector3(-0.5, 2.45, DEPTH - 0.2), 0.14, Color(0.2, 0.4, 0.4), Vector3.FORWARD)
	kit.sign("STUDIO · PRIVÉ (ESSUIE TES PIEDS)", Vector3(STAIR_EDGE - 0.17, 2.4, 6.0), 0.1, Color(0.3, 0.2, 0.2), Vector3.LEFT)


func _studio(kit: InteriorKit) -> void:
	var y := UPPER
	kit.lamp(Vector2(-1.4, 5.0), y + STORY, Vector2(0.7, 0.7), Color(1.0, 0.85, 0.6))
	kit.daylight(Vector3(-2.6, y + 1.7, 0.17), Vector2(1.6, 1.3), Vector3.BACK, WOOD, Color(1.0, 0.75, 0.6))
	kit.daylight(Vector3(1.2, y + 1.25, 0.17), Vector2(1.2, 2.2), Vector3.BACK, WOOD, Color(1.0, 0.75, 0.6))
	# Lit en vrac, chevet, lampe.
	kit.bed(Vector3(-4.4, y, 7.8), -PI * 0.5, Vector2(1.6, 2.0), Color(0.85, 0.2, 0.5), WOOD)
	kit.box(Vector3(0.6, 0.1, 0.9), Vector3(-3.6, y + 0.66, 7.4), Color(0.95, 0.4, 0.65), false, Basis(Vector3.UP, 0.4))
	kit.box(Vector3(0.45, 0.5, 0.45), Vector3(-5.1, y + 0.25, 6.6), WOOD, true)
	kit.lights.add_cylinder(0.16, 0.1, 0.22, 8, Transform3D(Basis.IDENTITY, Vector3(-5.1, y + 0.82, 6.6)), Color(1.0, 0.7, 0.4))
	kit.lamps.append([Vector3(-4.8, y + 0.9, 6.9), 0.55, 1.8])
	# Affiche de concert et néon rose au-dessus du lit.
	kit.poster(Vector3(-HALF + 0.17, y + 1.9, 8.6), Vector2(0.9, 1.2), Vector3.RIGHT, Color(0.15, 0.1, 0.25), Color(1.0, 0.4, 0.75))
	kit.poster(Vector3(-HALF + 0.17, y + 1.9, 7.3), Vector2(0.8, 1.1), Vector3.RIGHT, YELLOW, Color(0.2, 0.35, 0.7))
	kit.lights.add_box(Vector3(1.6, 0.06, 0.05), Transform3D(Basis.IDENTITY, Vector3(-3.6, y + 2.5, DEPTH - 0.19)), Color(1.0, 0.25, 0.65))
	kit.sign("LA CHISPA", Vector3(-3.6, y + 2.15, DEPTH - 0.2), 0.3, Color(1.0, 0.45, 0.8), Vector3.FORWARD)
	# Armoire ouverte : les tenues pendues.
	var a := Vector3(0.6, y, DEPTH - 0.5)
	kit.box(Vector3(2.4, 2.3, 0.06), a + Vector3(0, 1.15, 0.28), WOOD.darkened(0.35))
	kit.box(Vector3(2.4, 0.08, 0.65), a + Vector3(0, 2.28, 0), WOOD)
	kit.box(Vector3(2.4, 0.12, 0.65), a + Vector3(0, 0.06, 0), WOOD)
	for side: float in [-1.2, 1.2]:
		kit.box(Vector3(0.06, 2.3, 0.65), a + Vector3(side, 1.15, 0), WOOD)
		kit.box(Vector3(0.05, 2.2, 0.6), a + Vector3(side * 1.12, 1.15, -0.55), WOOD.lightened(0.08), false, Basis(Vector3.UP, side * 0.35))
	kit.box(Vector3(2.3, 0.03, 0.03), a + Vector3(0, 2.05, 0), InteriorKit.STEEL)
	for i in 10:
		var c: Color = [PINK, WHITE, Color(0.25, 0.3, 0.55), YELLOW, Color(0.1, 0.1, 0.12), MINT, Color(0.8, 0.15, 0.2)][i % 7]
		kit.box(Vector3(0.09, 0.9 + 0.1 * (i % 3), 0.42), a + Vector3(-1.0 + i * 0.22, 1.5 - 0.05 * (i % 3), 0), c)
	for i in 4:
		kit.box(Vector3(0.2, 0.12, 0.3), a + Vector3(-0.8 + i * 0.5, 0.18, -0.05), [Color(0.8, 0.15, 0.2), WHITE, Color(0.1, 0.1, 0.12), YELLOW][i])
	kit.shape(Vector3(2.5, 2.3, 0.7), a + Vector3(0, 1.15, 0))
	# Coin salon : canapé, télé sur une caisse, console, tapis.
	kit.rug(Vector3(-0.6, y, 5.2), Vector2(3.0, 2.4), Color(0.45, 0.16, 0.3), YELLOW)
	kit.sofa(Vector3(-0.6, y, 6.5), 0.0, 2.0, Color(0.8, 0.45, 0.2))
	kit.box(Vector3(1.1, 0.5, 0.5), Vector3(-0.6, y + 0.25, 3.5), Color(0.6, 0.45, 0.28), true)
	kit.box(Vector3(0.8, 0.6, 0.5), Vector3(-0.6, y + 0.8, 3.45), Color(0.3, 0.2, 0.13), true)
	kit.lights.add_box(Vector3(0.52, 0.42, 0.02), Transform3D(Basis.IDENTITY, Vector3(-0.7, y + 0.82, 3.71)), Color(0.2, 0.35, 0.6))
	for side: float in [-0.12, 0.12]:
		kit.box(Vector3(0.015, 0.5, 0.015), Vector3(-0.6 + side, y + 1.3, 3.45), InteriorKit.STEEL, false, Basis(Vector3.BACK, -side * 3.0))
	# Cuisine : évier, plaque, frigo jaune.
	kit.counter(Vector3(-4.0, y, 0.55), PI, Vector3(1.9, 0.92, 0.6), MINT, WHITE)
	kit.box(Vector3(0.5, 0.03, 0.4), Vector3(-4.4, y + 0.94, 0.55), InteriorKit.STEEL.darkened(0.3))
	for i in 3:
		kit.main.add_cylinder(0.13, 0.13, 0.02, 10, Transform3D(Basis.IDENTITY, Vector3(-3.4, y + 0.95 + i * 0.025, 0.5)), WHITE)
	kit.box(Vector3(0.8, 1.7, 0.7), Vector3(-5.0, y + 0.85, 1.6), YELLOW.darkened(0.1), true)
	kit.box(Vector3(0.03, 0.4, 0.04), Vector3(-4.58, y + 1.1, 1.35), InteriorKit.STEEL)
	kit.plant(Vector3(2.9, y, 0.7), 1.6)
	kit.box(Vector3(0.7, 0.35, 0.5), Vector3(2.5, y + 0.175, 9.6), Color(0.2, 0.3, 0.2), true)
	kit.box(Vector3(0.5, 0.06, 0.3), Vector3(2.5, y + 0.38, 9.6), Color(0.35, 0.65, 0.35))
