class_name DiscoPlan
extends InteriorPlan
## La discothèque Saturno : vestiaire, piste lumineuse, boule à facettes,
## cabine du DJ, bar et carré VIP.

const HALF := 11.0
const DEPTH := 22.0
const TOP := 5.6
const LOBBY := 4.5
const FLOOR_FROM := Vector2(-4.0, 8.0)
const TILE := 1.6

const BLACK := Color(0.2, 0.16, 0.28)
const VELVET := Color(0.5, 0.05, 0.25)
const GOLD := Color(0.95, 0.72, 0.3)
const NEON := [Color(1.0, 0.2, 0.65), Color(0.15, 0.7, 1.0), Color(1.0, 0.7, 0.15), Color(0.45, 0.2, 1.0), Color(0.15, 0.95, 0.55)]


func _init() -> void:
	kind = LandmarkModel.DISCO
	title = "Saturno"
	wainscot = Color(0.42, 0.05, 0.22, 1.0)
	lamp_tint = Color(0.92, 0.66, 1.0)
	add_room("Vestiaire", Rect2(-HALF, 0.0, HALF * 2.0, LOBBY))
	add_room("Piste", Rect2(-HALF, LOBBY, HALF * 2.0, DEPTH - LOBBY), 0.0, TOP)
	spots["piste"] = Vector3(0.0, 0.0, 12.0)
	spots["bar"] = Vector3(-7.4, 0.0, 12.0)
	spots["vip"] = Vector3(8.0, 0.0, 17.0)
	spots["dj"] = Vector3(0.0, 0.0, 17.6)
	music = &"italo"
	var P := CharacterVisual.Pose
	people = [
		[Vector3(-1.8, 0.0, 10.2), 0.4, P.DANCE, &"plage"],
		[Vector3(1.6, 0.0, 9.6), -0.8, P.DANCE, &"ghetto"],
		[Vector3(2.4, 0.0, 13.0), 2.0, P.DANCE, &"riche"],
		[Vector3(-2.6, 0.0, 13.6), 3.0, P.DANCE, &""],
		[Vector3(0.4, 0.0, 14.4), PI, P.DANCE, &"ghetto"],
		[Vector3(0.0, 0.6, 20.4), 0.0, P.DANCE, &"ghetto"],
		[Vector3(-9.9, 0.0, 11.0), -PI * 0.5, P.NONE, &"affaires"],
		[Vector3(-7.6, 0.0, 14.2), PI * 0.5, P.TALK, &"riche"],
		[Vector3(9.9, 0.0, 10.4), PI * 0.5, P.SIT, &"riche"],
		[Vector3(9.9, 0.0, 16.4), PI * 0.5, P.SIT, &"plage"],
		[Vector3(-8.0, 0.0, 3.2), 0.0, P.NONE, &"affaires"],
		[Vector3(2.6, 0.0, 3.9), 0.0, P.IDLE_LOOK, &"securite"],
	]


## Sous la marquise, tout contre la porte : le comptoir du business
## (Businesses) est juste devant.
func outside_door() -> Vector3:
	return Vector3(0.0, 0.0, ServiceModel.facade_z(kind) - 0.45)


func build(kit: InteriorKit) -> void:
	var D := InteriorKit
	kit.slab(Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), 0.0, BLACK)
	kit.ceiling(Rect2(-HALF, 0.0, HALF * 2.0, LOBBY), D.CEILING, BLACK)
	kit.ceiling(Rect2(-HALF, LOBBY, HALF * 2.0, DEPTH - LOBBY), TOP, BLACK.darkened(0.4))
	kit.wall(Vector2(-HALF, 0.0), Vector2(HALF, 0.0), 0.0, D.CEILING, BLACK.lightened(0.1), [D.door(HALF, D.DOUBLE_DOOR)])
	kit.panel(Vector3(0.0, 1.1, -0.3), Vector2(2.6, 2.4), Vector3.BACK, VELVET)
	kit.wall(Vector2(-HALF, LOBBY), Vector2(HALF, LOBBY), 0.0, TOP, BLACK.lightened(0.1), [[HALF, 3.4, 2.6]])
	kit.wall(Vector2(-HALF, DEPTH), Vector2(HALF, DEPTH), 0.0, TOP, BLACK.lightened(0.1))
	kit.wall(Vector2(-HALF, 0.0), Vector2(-HALF, DEPTH), 0.0, TOP, BLACK.lightened(0.1))
	kit.wall(Vector2(HALF, 0.0), Vector2(HALF, DEPTH), 0.0, TOP, BLACK.lightened(0.1))
	_lobby(kit)
	_dance_floor(kit)
	_bar(kit)
	_booths(kit)
	_stage(kit)


## Tube de néon de `a` à `b`.
func _tube(kit: InteriorKit, a: Vector3, b: Vector3, color: Color) -> void:
	var size := (b - a).abs() + Vector3(0.05, 0.05, 0.05)
	kit.lights.add_box(size, Transform3D(Basis.IDENTITY, (a + b) * 0.5), color)


func _lobby(kit: InteriorKit) -> void:
	kit.rug(Vector3(0.0, 0.0, 2.6), Vector2(3.0, 4.2), Color(0.6, 0.05, 0.12), GOLD)
	kit.counter(Vector3(-8.0, 0.0, 2.3), 0.0, Vector3(4.4, 1.1, 0.7), VELVET, GOLD.darkened(0.2))
	for i in 9:
		kit.box(Vector3(0.1, 1.0, 0.45), Vector3(-9.8 + i * 0.42, 1.5, 4.05), [Color(0.2, 0.2, 0.25), Color(0.75, 0.6, 0.35), Color(0.8, 0.2, 0.4), Color(0.9, 0.9, 0.9)][i % 4])
	kit.box(Vector3(4.2, 0.04, 0.04), Vector3(-8.1, 2.05, 4.05), GOLD)
	kit.sign("VESTIAIRE · 2 $ LA VESTE, 5 $ LE REVOLVER", Vector3(-8.0, 2.7, 4.32), 0.14, GOLD, Vector3.FORWARD)
	kit.sofa(Vector3(8.4, 0.0, 3.8), 0.0, 3.2, VELVET)
	kit.plant(Vector3(5.6, 0.0, 3.8), 2.0, GOLD.darkened(0.3))
	kit.plant(Vector3(-2.9, 0.0, 0.8), 2.0, GOLD.darkened(0.3))
	_tube(kit, Vector3(-1.8, 2.7, LOBBY - 0.2), Vector3(1.8, 2.7, LOBBY - 0.2), NEON[0])
	for side: float in [-1.0, 1.0]:
		_tube(kit, Vector3(side * 1.85, 0.1, LOBBY - 0.2), Vector3(side * 1.85, 2.7, LOBBY - 0.2), NEON[0])
	kit.sign("SATURNO", Vector3(0.0, 3.05, LOBBY - 0.2), 0.36, Color(1.0, 0.5, 0.85), Vector3.FORWARD)
	for x: float in [-7.5, 0.0, 7.5]:
		kit.lamp(Vector2(x, 2.4), InteriorKit.CEILING, Vector2(0.7, 0.4), Color(1.0, 0.7, 0.8))


## Piste : dalles allumées de couleur, boule à facettes, projecteurs.
func _dance_floor(kit: InteriorKit) -> void:
	for i in 5:
		for j in 5:
			var at := Vector3(FLOOR_FROM.x + (i + 0.5) * TILE, 0.03, FLOOR_FROM.y + (j + 0.5) * TILE)
			var c: Color = NEON[(i * 2 + j * 3) % NEON.size()]
			kit.lights.add_box(Vector3(TILE - 0.1, 0.05, TILE - 0.1), Transform3D(Basis.IDENTITY, at), c * 0.42)
	kit.box(Vector3(TILE * 5.0 + 0.3, 0.03, TILE * 5.0 + 0.3), Vector3(0.0, 0.015, FLOOR_FROM.y + TILE * 2.5), Color(0.6, 0.6, 0.65))
	var ball := Vector3(0.0, 4.2, 12.0)
	kit.box(Vector3(0.03, 1.2, 0.03), ball + Vector3(0, 0.9, 0), InteriorKit.STEEL)
	for row in 7:
		var lat := -PI * 0.5 + PI * (row + 0.5) / 7.0
		var n := maxi(int(14.0 * cos(lat)), 4)
		for k in n:
			var a := TAU * k / n
			var out := Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat))
			var basis := Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.95 else Vector3.RIGHT)
			var lit := (row * 3 + k * 5) % 4 == 0
			(kit.lights if lit else kit.main).add_box(Vector3(0.22, 0.22, 0.06), Transform3D(basis, ball + out * 0.5), Color(0.9, 0.9, 1.0) if lit else Color(0.5, 0.52, 0.62))
	kit.lamps.append([ball, 0.95, 4.5])
	# Rampe de projecteurs.
	for z: float in [8.5, 15.5]:
		kit.box(Vector3(9.0, 0.12, 0.12), Vector3(0.0, TOP - 0.7, z), InteriorKit.STEEL)
		for i in 6:
			var x := -3.8 + i * 1.5
			kit.main.add_cylinder(0.2, 0.14, 0.4, 8, Transform3D(Basis.IDENTITY, Vector3(x, TOP - 1.0, z)), InteriorKit.INK)
			kit.lights.add_cylinder(0.17, 0.17, 0.03, 8, Transform3D(Basis.IDENTITY, Vector3(x, TOP - 1.21, z)), NEON[i % 5])
	# Éclats de la boule sur les murs.
	for k in 26:
		var side := -1.0 if k % 2 else 1.0
		var at := Vector3(side * (HALF - 0.17), 1.6 + fmod(k * 1.37, 3.6), LOBBY + 1.0 + fmod(k * 3.71, 15.5))
		kit.panel(at, Vector2(0.16, 0.12), Vector3(-side, 0.0, 0.0), Color(0.6, 0.55, 0.8), true)
	for k in 4:
		var y := 4.4 + k * 0.22
		_tube(kit, Vector3(-HALF + 0.2, y, LOBBY + 0.4), Vector3(-HALF + 0.2, y, DEPTH - 0.4), NEON[k % 5])
		_tube(kit, Vector3(HALF - 0.2, y, LOBBY + 0.4), Vector3(HALF - 0.2, y, DEPTH - 0.4), NEON[k % 5])


func _bar(kit: InteriorKit) -> void:
	kit.counter(Vector3(-8.8, 0.0, 12.0), PI * 0.5, Vector3(7.0, 1.12, 0.7), VELVET, Color(0.15, 0.13, 0.18))
	_tube(kit, Vector3(-8.38, 0.2, 8.6), Vector3(-8.38, 0.2, 15.4), NEON[1])
	for i in 6:
		var at := Vector3(-7.8, 0.0, 9.2 + i * 1.1)
		kit.main.add_cylinder(0.04, 0.04, 0.72, 6, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.36, 0)), InteriorKit.STEEL)
		kit.main.add_cylinder(0.22, 0.2, 0.1, 10, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.76, 0)), VELVET.lightened(0.1))
		kit.main.add_cylinder(0.2, 0.2, 0.03, 10, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.02, 0)), InteriorKit.STEEL)
	# Mur de bouteilles rétroéclairé.
	kit.panel(Vector3(-HALF + 0.17, 1.9, 12.0), Vector2(6.4, 1.9), Vector3.RIGHT, Color(0.25, 0.1, 0.35), true)
	for row in 3:
		kit.box(Vector3(0.3, 0.05, 6.4), Vector3(-HALF + 0.34, 1.12 + row * 0.6, 12.0), Color(0.5, 0.5, 0.58))
		for i in 18:
			var h := 0.26 + 0.05 * ((i * 7 + row) % 4)
			var c: Color = [Color(0.6, 0.3, 0.08), Color(0.1, 0.45, 0.2), Color(0.75, 0.75, 0.7), Color(0.6, 0.08, 0.12), Color(0.15, 0.3, 0.7)][(i * 3 + row) % 5]
			kit.box(Vector3(0.1, h, 0.1), Vector3(-HALF + 0.36, 1.15 + row * 0.6 + h * 0.5, 9.0 + i * 0.35), c)
	kit.sign("BARRA · LE COCO EST FACULTATIF, LE RHUM NON", Vector3(-HALF + 0.22, 3.2, 12.0), 0.16, Color(0.4, 0.9, 1.0), Vector3.RIGHT)


## Banquettes, tables basses, carré VIP derrière son cordon.
func _booths(kit: InteriorKit) -> void:
	for i in 3:
		var z := 7.4 + i * 4.5
		kit.sofa(Vector3(HALF - 0.65, 0.0, z + 1.5), PI * 0.5, 3.0, VELVET)
		kit.main.add_cylinder(0.5, 0.5, 0.05, 12, Transform3D(Basis.IDENTITY, Vector3(9.0, 0.6, z + 1.5)), Color(0.15, 0.13, 0.18))
		kit.main.add_cylinder(0.05, 0.05, 0.6, 6, Transform3D(Basis.IDENTITY, Vector3(9.0, 0.3, z + 1.5)), GOLD)
		kit.shape(Vector3(0.9, 0.6, 0.9), Vector3(9.0, 0.3, z + 1.5))
		kit.lights.add_box(Vector3(0.1, 0.14, 0.1), Transform3D(Basis.IDENTITY, Vector3(9.0, 0.7, z + 1.5)), Color(1.0, 0.5, 0.3))
		kit.lamps.append([Vector3(8.8, 1.4, z + 1.5), 0.45, 1.8])
	for z: float in [15.2, 18.6]:
		kit.main.add_cylinder(0.05, 0.05, 1.0, 6, Transform3D(Basis.IDENTITY, Vector3(6.9, 0.5, z)), GOLD)
		kit.main.add_cylinder(0.09, 0.09, 0.08, 8, Transform3D(Basis.IDENTITY, Vector3(6.9, 1.02, z)), GOLD)
	kit.box(Vector3(0.06, 0.06, 2.0), Vector3(6.9, 0.85, 17.6), Color(0.7, 0.05, 0.15))
	kit.sign("CARRÉ VIP · VERY IMPORTANT PESCADO", Vector3(HALF - 0.22, 2.6, 17.9), 0.14, GOLD, Vector3.LEFT)


## Estrade du DJ, platines, enceintes, Saturne en néon.
func _stage(kit: InteriorKit) -> void:
	kit.box(Vector3(8.0, 0.6, 3.2), Vector3(0.0, 0.3, DEPTH - 1.7), BLACK.darkened(0.3), true)
	_tube(kit, Vector3(-4.0, 0.55, DEPTH - 3.33), Vector3(4.0, 0.55, DEPTH - 3.33), NEON[0])
	kit.box(Vector3(2.8, 1.05, 0.8), Vector3(0.0, 1.12, DEPTH - 2.5), VELVET, true)
	for k in 7:
		kit.lights.add_box(Vector3(0.24, 0.1 + 0.1 * ((k * 5) % 7), 0.02), Transform3D(Basis.IDENTITY, Vector3(-1.05 + k * 0.35, 0.85 + 0.05 * ((k * 5) % 7), DEPTH - 2.92)), NEON[k % 5])
	for x: float in [-0.75, 0.75]:
		kit.box(Vector3(0.7, 0.08, 0.6), Vector3(x, 1.68, DEPTH - 2.5), InteriorKit.STEEL)
		kit.main.add_cylinder(0.24, 0.24, 0.03, 14, Transform3D(Basis.IDENTITY, Vector3(x, 1.74, DEPTH - 2.5)), InteriorKit.INK)
		kit.main.add_cylinder(0.08, 0.08, 0.035, 8, Transform3D(Basis.IDENTITY, Vector3(x, 1.745, DEPTH - 2.5)), Color(0.9, 0.3, 0.3))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 5.2, 0.0, DEPTH - 1.2)
		kit.box(Vector3(1.5, 3.2, 1.2), at + Vector3(0, 1.6, 0), InteriorKit.INK.lightened(0.05), true)
		for k in 3:
			var turn := Basis(Vector3.RIGHT, PI * 0.5)
			kit.main.add_cylinder(0.5, 0.5, 0.05, 14, Transform3D(turn, at + Vector3(0, 0.6 + k * 1.0, -0.62)), Color(0.32, 0.32, 0.36))
			kit.main.add_cylinder(0.2, 0.2, 0.08, 10, Transform3D(turn, at + Vector3(0, 0.6 + k * 1.0, -0.64)), Color(0.65, 0.65, 0.7))
	# Saturne : la planète et son anneau.
	var planet := Vector3(0.0, 3.9, DEPTH - 0.25)
	kit.lights.add_cylinder(0.8, 0.8, 0.06, 18, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), planet), Color(1.0, 0.45, 0.15))
	for k in 22:
		var a := TAU * k / 22.0
		var p := Basis(Vector3.BACK, 0.3) * Vector3(cos(a) * 1.7, sin(a) * 0.42, 0.0)
		kit.lights.add_box(Vector3(0.34, 0.07, 0.05), Transform3D(Basis(Vector3.BACK, 0.3 + atan2(cos(a) * 0.42, -sin(a) * 1.7)), planet + p + Vector3(0, 0, -0.08)), NEON[0])
