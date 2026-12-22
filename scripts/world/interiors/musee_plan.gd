class_name MuseePlan
extends InteriorPlan
## Le Musée d'Art et d'Histoire, dedans (musée Beaux-Arts, circuit en boucle
## autour d'un atrium) :
## - rez-de-chaussée : atrium sous verrière (billetterie, boutique), galerie A
##   à l'ouest (sculptures et or précolombiens, vitrines), salle centrale au
##   fond (le Masque d'or, derrière ses lasers), galerie B à l'est (peintures),
##   bureau du conservateur ;
## - sous-sol, par l'escalier de service (porte « PRIVÉ ») : couloir, salle de
##   sécurité (écrans des caméras), réserves, quai de chargement et son rideau
##   qui donne sur la rue de derrière (on peut y entrer et en sortir).

const HALF := 20.0
const DEPTH := 28.0
const ATRIUM := 8.0
const ATRIUM_DEPTH := 14.0
const BACK_ROW := 22.0
const CEILING := 5.0
const ATRIUM_TOP := 10.0
const BASEMENT := -4.5
## Escalier de service : de STAIR_TOP (rez-de-chaussée) à STAIR_BOTTOM (sous-sol).
const STAIR_X := -18.8
const STAIR_TOP := 22.8
const STAIR_BOTTOM := 29.8
const STAIR_EDGE := -17.6
const BASE_FRONT := 28.0
const BASE_BACK := 44.0
const DOCK_X := 4.0
const DOCK_EAST := 16.0
const CORRIDOR := 33.0

const STONE := Color(0.88, 0.85, 0.78)
const WHITE := Color(0.95, 0.94, 0.9)
const PARQUET := Color(0.6, 0.42, 0.25)
const MARBLE := Color(0.86, 0.84, 0.8)
const DARK := Color(0.2, 0.18, 0.2)
const GOLD := Color(1.0, 0.78, 0.25)
const RED := Color(0.62, 0.08, 0.12)
const CONCRETE := Color(0.5, 0.5, 0.5)
const CONCRETE_DARK := Color(0.36, 0.36, 0.38)
const SKY := Color(0.6, 0.8, 1.0)
const LASER := Color(1.0, 0.05, 0.05)


func _init() -> void:
	wainscot = Color(0.3, 0.27, 0.27, 1.0)
	kind = LandmarkModel.MUSEE
	title = "Musée"
	add_room("Atrium", Rect2(-ATRIUM, 0.0, ATRIUM * 2.0, ATRIUM_DEPTH), 0.0, ATRIUM_TOP)
	add_room("Galerie A · Or des Incas", Rect2(-HALF, 0.0, HALF - ATRIUM, BACK_ROW), 0.0, CEILING)
	add_room("Salle du Masque d'or", Rect2(-ATRIUM, ATRIUM_DEPTH, ATRIUM * 2.0, DEPTH - ATRIUM_DEPTH), 0.0, CEILING)
	add_room("Galerie B · Peintures", Rect2(ATRIUM, 0.0, HALF - ATRIUM, BACK_ROW), 0.0, CEILING)
	add_room("Couloir de service", Rect2(-HALF, BACK_ROW, HALF - ATRIUM, DEPTH - BACK_ROW), 0.0, CEILING)
	add_room("Bureau du conservateur", Rect2(ATRIUM, BACK_ROW, HALF - ATRIUM, DEPTH - BACK_ROW), 0.0, CEILING)
	add_room("Couloir du sous-sol", Rect2(-HALF, BASE_FRONT, DOCK_X + HALF, CORRIDOR - BASE_FRONT), BASEMENT)
	add_room("Salle de sécurité", Rect2(-HALF, CORRIDOR, 14.0, BASE_BACK - CORRIDOR), BASEMENT)
	add_room("Réserves", Rect2(-6.0, CORRIDOR, DOCK_X + 6.0, BASE_BACK - CORRIDOR), BASEMENT)
	add_room("Quai de chargement", Rect2(DOCK_X, BASE_FRONT, DOCK_EAST - DOCK_X, BASE_BACK - BASE_FRONT), BASEMENT)
	spots["masque"] = Vector3(0.0, 0.0, 21.0)
	spots["devant_masque"] = Vector3(0.0, 0.0, 16.5)
	spots["socle"] = Vector3(0.0, 0.0, 19.6)
	spots["securite"] = Vector3(-13.0, BASEMENT, 40.0)
	spots["quai"] = Vector3(10.0, BASEMENT, 36.0)
	spots["service"] = Vector3(-14.0, 0.0, 24.5)
	spots["reserves"] = Vector3(-1.0, BASEMENT, 39.0)
	# Vitrines de la galerie A (or précolombien) : les points devant chacune.
	for i in cases().size():
		spots["vitrine_%d" % i] = cases()[i] + Vector3(1.3, 0.0, 0.0)
	# La porte du quai : dehors, derrière le musée, rideau métallique.
	var s := LandmarkModel.size_of(kind)
	portals.append({"name": "Quai de chargement", "inside": Vector3(DOCK_EAST - 0.8, BASEMENT, 36.0),
			"facing": Vector3.LEFT,
			"outside": Vector3(LandmarkModel.MUSEUM_DOCK_X, 0.0, s.z * 0.5 + 1.4), "out_facing": Vector3.BACK})
	# Vigiles : atrium, devant le masque, quai de chargement.
	guards = [
		[Vector3(-4.5, 0.0, 12.0), 0.0],
		[Vector3(4.5, 0.0, 16.5), 0.0],
		[Vector3(10.0, BASEMENT, 31.5), PI * 0.5],
	]
	people = [
		[Vector3(-5.0, 0.0, 6.2), 0.0, CharacterVisual.Pose.NONE, &"affaires"],
		[Vector3(6.6, 0.0, 5.0), PI * 0.5, CharacterVisual.Pose.NONE, &"affaires"],
		[Vector3(-14.0, 0.0, 9.0), PI * 0.5, CharacterVisual.Pose.NONE, &"riche"],
		[Vector3(-15.5, 0.0, 15.0), -PI * 0.5, CharacterVisual.Pose.NONE, &""],
		[Vector3(14.0, 0.0, 14.0), -PI * 0.5, CharacterVisual.Pose.SIT, &"riche"],
		[Vector3(16.5, 0.0, 4.0), -PI * 0.5, CharacterVisual.Pose.NONE, &"riche"],
		[Vector3(1.5, 0.0, 17.0), PI, CharacterVisual.Pose.NONE, &""],
		[Vector3(-13.0, BASEMENT, 41.2), PI, CharacterVisual.Pose.SIT, &"vigile"],
		[Vector3(9.0, BASEMENT, 40.0), PI * 0.5, CharacterVisual.Pose.NONE, &"docker"],
	]


## Vitrines de la galerie A (repère de l'intérieur, au sol) : deux rangées.
static func cases() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for z: float in [4.0, 10.0, 16.0]:
		for x: float in [-17.0, -12.5]:
			out.append(Vector3(x, 0.0, z))
	return out


func build(kit: InteriorKit) -> void:
	_shell(kit)
	_atrium(kit)
	_gallery_a(kit)
	_mask_room(kit)
	_gallery_b(kit)
	_back_rooms(kit)
	_basement(kit)


func _shell(kit: InteriorKit) -> void:
	var D := InteriorKit
	# Sol : marbre dans l'atrium et la salle du masque, parquet dans les galeries,
	# avec le trou de l'escalier de service.
	kit.slab(Rect2(-HALF, 0.0, HALF * 2.0, STAIR_TOP), 0.0, PARQUET)
	kit.slab(Rect2(STAIR_EDGE, STAIR_TOP, HALF - STAIR_EDGE, DEPTH - STAIR_TOP), 0.0, CONCRETE)
	kit.box(Vector3(ATRIUM * 2.0, 0.04, DEPTH), Vector3(0.0, 0.02, DEPTH * 0.5), MARBLE)
	for i in 4:
		kit.box(Vector3(ATRIUM * 2.0 - 2.0 * i, 0.05, 0.3), Vector3(0.0, 0.03, 2.0 + i * 3.0), Color(0.7, 0.55, 0.3))
	# Murs extérieurs.
	kit.wall(Vector2(-HALF, 0.0), Vector2(HALF, 0.0), 0.0, ATRIUM_TOP, STONE, [[HALF, 3.0, 3.6]])
	kit.panel(Vector3(0.0, 1.8, -0.4), Vector2(3.2, 3.8), Vector3.BACK, SKY, true)
	kit.wall(Vector2(-HALF, DEPTH), Vector2(HALF, DEPTH), 0.0, CEILING, STONE)
	kit.wall(Vector2(-HALF, 0.0), Vector2(-HALF, DEPTH), 0.0, CEILING, STONE)
	kit.wall(Vector2(HALF, 0.0), Vector2(HALF, DEPTH), 0.0, CEILING, STONE)
	# Cloisons de l'atrium (hautes), des galeries, de la rangée du fond.
	for side: float in [-1.0, 1.0]:
		var x := side * ATRIUM
		kit.wall(Vector2(x, 0.0), Vector2(x, ATRIUM_DEPTH), 0.0, ATRIUM_TOP, WHITE, [[7.0, 3.0, 3.6]])
		kit.wall(Vector2(x, ATRIUM_DEPTH), Vector2(x, DEPTH), 0.0, CEILING, WHITE, [[4.0, 3.0, 3.6]])
		var x0 := side * HALF
		kit.wall(Vector2(minf(x, x0), BACK_ROW), Vector2(maxf(x, x0), BACK_ROW), 0.0, CEILING, WHITE, [D.door(6.0)])
	kit.wall(Vector2(-ATRIUM, ATRIUM_DEPTH), Vector2(ATRIUM, ATRIUM_DEPTH), 0.0, ATRIUM_TOP, WHITE, [[ATRIUM, 4.0, 3.8]])
	# Plafonds : galeries et fond à CEILING, verrière de l'atrium.
	kit.ceiling(Rect2(-HALF, 0.0, HALF - ATRIUM, DEPTH), CEILING, WHITE)
	kit.ceiling(Rect2(ATRIUM, 0.0, HALF - ATRIUM, DEPTH), CEILING, WHITE)
	kit.ceiling(Rect2(-ATRIUM, ATRIUM_DEPTH, ATRIUM * 2.0, DEPTH - ATRIUM_DEPTH), CEILING, WHITE)
	kit.ceiling(Rect2(-ATRIUM, 0.0, ATRIUM * 2.0, ATRIUM_DEPTH), ATRIUM_TOP + 0.6, SKY * 0.9)
	kit.lights.add_box(Vector3(ATRIUM * 2.0 - 0.6, 0.05, ATRIUM_DEPTH - 0.6), Transform3D(Basis.IDENTITY, Vector3(0.0, ATRIUM_TOP + 0.55, ATRIUM_DEPTH * 0.5)), SKY * 1.2)
	for i in 5:
		var x := -ATRIUM + 1.6 + i * 3.2
		kit.box(Vector3(0.15, 0.3, ATRIUM_DEPTH), Vector3(x, ATRIUM_TOP + 0.35, ATRIUM_DEPTH * 0.5), Color(0.3, 0.32, 0.35))
	for z: float in [3.0, 7.0, 11.0]:
		kit.box(Vector3(ATRIUM * 2.0, 0.3, 0.15), Vector3(0.0, ATRIUM_TOP + 0.35, z), Color(0.3, 0.32, 0.35))
	for side: float in [-1.0, 1.0]:
		for z: float in [4.0, 11.0, 18.0]:
			kit.lamp(Vector2(side * 14.0, z), CEILING, Vector2(3.0, 0.4))
	kit.lamp(Vector2(0.0, 21.0), CEILING, Vector2(2.0, 2.0))


## Atrium : billetterie, boutique, tête colossale, bannière.
func _atrium(kit: InteriorKit) -> void:
	# Billetterie (à gauche en entrant).
	kit.counter(Vector3(-5.0, 0.0, 5.4), 0.0, Vector3(3.0, 1.12, 0.8), RED.darkened(0.3), MARBLE)
	kit.computer(Vector3(-5.8, 1.12, 5.4), 0.0)
	kit.sign("BILLETTERIE · ENTRÉE 2 $ · SORTIE 5 $", Vector3(-5.0, 2.2, 5.0), 0.16, GOLD, Vector3.FORWARD)
	# Boutique : présentoirs, cartes postales, peluches de lama.
	for z: float in [3.0, 6.5]:
		kit.shelves(Vector3(7.2, 0.0, z), PI * 0.5, Vector3(2.4, 1.6, 0.6), Color(0.45, 0.3, 0.2), [GOLD, Color(0.95, 0.9, 0.8), Color(0.9, 0.4, 0.5), Color(0.4, 0.7, 0.9)])
	kit.sign("BOUTIQUE · LAMAS EN PELUCHE", Vector3(7.75, 2.4, 5.0), 0.16, GOLD, Vector3.LEFT)
	# Tête colossale (copie, dit l'étiquette).
	var head := Vector3(0.0, 0.0, 9.0)
	kit.box(Vector3(2.2, 0.9, 2.2), head + Vector3(0, 0.45, 0), MARBLE, true)
	kit.box(Vector3(1.8, 2.0, 1.6), head + Vector3(0, 1.9, 0), Color(0.42, 0.4, 0.36), true)
	kit.box(Vector3(1.9, 0.4, 1.7), head + Vector3(0, 3.0, 0), Color(0.38, 0.36, 0.33))
	for side: float in [-0.45, 0.45]:
		kit.box(Vector3(0.4, 0.18, 0.1), head + Vector3(side, 2.25, -0.82), Color(0.25, 0.24, 0.22))
	kit.box(Vector3(0.35, 0.4, 0.2), head + Vector3(0, 1.9, -0.86), Color(0.38, 0.36, 0.33))
	kit.box(Vector3(0.8, 0.14, 0.1), head + Vector3(0, 1.45, -0.82), Color(0.25, 0.24, 0.22))
	kit.sign("TÊTE COLOSSALE (COPIE · L'ORIGINALE EST CHEZ LE MAIRE)", head + Vector3(0, 0.6, -1.12), 0.1, DARK, Vector3.FORWARD)
	# Grande bannière suspendue.
	kit.box(Vector3(5.0, 3.0, 0.05), Vector3(0.0, 7.4, ATRIUM_DEPTH - 0.4), RED)
	kit.sign("EL ORO DE LOS INCAS", Vector3(0.0, 7.9, ATRIUM_DEPTH - 0.45), 0.45, GOLD, Vector3.FORWARD)
	kit.sign("JUSQU'AU 31 DÉCEMBRE (OU JUSQU'AU VOL)", Vector3(0.0, 7.1, ATRIUM_DEPTH - 0.45), 0.16, WHITE, Vector3.FORWARD)
	for side: float in [-1.0, 1.0]:
		kit.plant(Vector3(side * 6.5, 0.0, 12.5), 2.8)
		kit.column(Vector3(side * 5.2, 0.0, ATRIUM_DEPTH - 0.8), 0.36, ATRIUM_TOP, MARBLE)
		kit.column(Vector3(side * 5.2, 0.0, 1.2), 0.36, ATRIUM_TOP, MARBLE)
	kit.sign("MUSÉE D'ART ET D'HISTOIRE DE PUERTO GHETTO", Vector3(0.0, 6.2, 0.3), 0.32, GOLD, Vector3.BACK)


## Galerie A : vitrines de bijoux d'or, statues, vases.
func _gallery_a(kit: InteriorKit) -> void:
	for at in cases():
		kit.box(Vector3(1.2, 1.0, 1.2), at + Vector3(0, 0.5, 0), DARK, true)
		kit.glass.add_box(Vector3(1.1, 0.8, 1.1), Transform3D(Basis.IDENTITY, at + Vector3(0, 1.4, 0)), Color(0.8, 0.9, 0.95))
		_jewel(kit, at + Vector3(0, 1.04, 0), int(at.x + at.z * 3.0))
		kit.box(Vector3(0.5, 0.05, 0.4), at + Vector3(0, 1.02, 0), RED)
	# Statues sur socles le long du mur ouest.
	for z: float in [2.0, 7.0, 13.0, 19.0]:
		var at := Vector3(-HALF + 1.0, 0.0, z)
		kit.box(Vector3(0.9, 1.0, 0.9), at + Vector3(0, 0.5, 0), MARBLE, true)
		_idol(kit, at + Vector3.UP * 1.0, int(z) % 3)
	# Vases sur le mur de l'atrium.
	for z: float in [3.0, 11.0]:
		_vase(kit, Vector3(-ATRIUM - 0.9, 0.0, z))
	kit.sign("ARTE PRECOLOMBINO · NO TOCAR · NO LAMER", Vector3(-14.0, 3.6, 0.2), 0.2, GOLD, Vector3.BACK)


## Idole de pierre assise : coiffe, pectoral, genoux.
func _idol(kit: InteriorKit, at: Vector3, kind_no: int) -> void:
	var stone: Color = [Color(0.5, 0.42, 0.32), Color(0.42, 0.44, 0.4), Color(0.58, 0.4, 0.3)][kind_no]
	kit.box(Vector3(0.6, 0.3, 0.55), at + Vector3(0, 0.15, 0), stone.darkened(0.15))
	kit.main.add_cylinder(0.3, 0.22, 0.75, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.65, 0)), stone)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.42, 0.2, 0.18), at + Vector3(0.12, 0.38, side * 0.2), stone)
		kit.box(Vector3(0.14, 0.5, 0.14), at + Vector3(0.08, 0.72, side * 0.3), stone.darkened(0.08))
		kit.box(Vector3(0.03, 0.06, 0.09), at + Vector3(0.18, 1.24, side * 0.08), Color(0.12, 0.1, 0.08))
	kit.box(Vector3(0.34, 0.34, 0.34), at + Vector3(0, 1.2, 0), stone)
	kit.box(Vector3(0.08, 0.1, 0.08), at + Vector3(0.19, 1.16, 0), stone.darkened(0.1))
	for k in 5:
		kit.box(Vector3(0.08, 0.34 + 0.08 * (2 - absi(k - 2)), 0.1), at + Vector3(-0.05, 1.54, (k - 2) * 0.13), stone.lightened(0.08 * (k % 2)))
	kit.main.add_cylinder(0.13, 0.13, 0.04, 10, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), at + Vector3(0.26, 0.85, 0)), GOLD)


## Une pièce d'orfèvrerie : couronne, soleil, lama ou coupe.
func _jewel(kit: InteriorKit, at: Vector3, seed_no: int) -> void:
	match absi(seed_no) % 4:
		0:
			for i in 9:
				var a := TAU * i / 9.0
				kit.box(Vector3(0.1, 0.16 + 0.08 * (i % 2), 0.02), at + Vector3(sin(a) * 0.16, 0.12, cos(a) * 0.16), GOLD, false, Basis(Vector3.UP, a))
		1:
			kit.main.add_cylinder(0.13, 0.13, 0.04, 12, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + Vector3(0, 0.24, 0)), GOLD)
			for i in 12:
				var turn := Basis(Vector3.BACK, TAU * i / 12.0)
				kit.box(Vector3(0.03, 0.1, 0.03), at + Vector3(0, 0.24, 0) + turn * Vector3(0, 0.19, 0), GOLD, false, turn)
		2:
			kit.box(Vector3(0.3, 0.12, 0.12), at + Vector3(0, 0.2, 0), GOLD)
			kit.box(Vector3(0.07, 0.24, 0.08), at + Vector3(0.14, 0.34, 0), GOLD)
			kit.box(Vector3(0.14, 0.07, 0.08), at + Vector3(0.18, 0.45, 0), GOLD)
			for x: float in [-0.11, 0.11]:
				kit.box(Vector3(0.04, 0.16, 0.1), at + Vector3(x, 0.08, 0), GOLD)
		_:
			kit.main.add_cylinder(0.09, 0.03, 0.12, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.06, 0)), GOLD)
			kit.main.add_cylinder(0.04, 0.16, 0.2, 10, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.22, 0)), GOLD)


func _vase(kit: InteriorKit, at: Vector3) -> void:
	kit.box(Vector3(0.7, 0.9, 0.7), at + Vector3(0, 0.45, 0), MARBLE, true)
	kit.main.add_cylinder(0.22, 0.32, 0.7, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.25, 0)), Color(0.7, 0.35, 0.2))
	kit.main.add_cylinder(0.32, 0.15, 0.35, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.77, 0)), Color(0.7, 0.35, 0.2))


## Salle centrale : le Masque d'or sous cloche, lasers, cordons.
func _mask_room(kit: InteriorKit) -> void:
	var at: Vector3 = spots["masque"]
	kit.box(Vector3(1.4, 1.1, 1.4), at + Vector3(0, 0.55, 0), DARK, true)
	kit.glass.add_box(Vector3(1.0, 1.0, 1.0), Transform3D(Basis.IDENTITY, at + Vector3(0, 1.6, 0)), Color(0.8, 0.9, 0.95))
	kit.lights.add_box(Vector3(0.5, 0.6, 0.12), Transform3D(Basis.IDENTITY, at + Vector3(0, 1.5, 0)), GOLD * 1.3)
	kit.box(Vector3(0.12, 0.08, 0.04), at + Vector3(-0.12, 1.6, -0.07), DARK)
	kit.box(Vector3(0.12, 0.08, 0.04), at + Vector3(0.12, 1.6, -0.07), DARK)
	# Barrière de lasers (allumés) autour du socle, sur des poteaux.
	var r := 2.6
	for corner in 4:
		var c := at + Vector3(r if corner & 1 else -r, 0.0, r if corner & 2 else -r)
		kit.box(Vector3(0.15, 1.3, 0.15), c + Vector3(0, 0.65, 0), Color(0.25, 0.25, 0.28))
	for h: float in [0.4, 0.8, 1.2]:
		for side: float in [-1.0, 1.0]:
			kit.lights.add_box(Vector3(r * 2.0, 0.02, 0.02), Transform3D(Basis.IDENTITY, at + Vector3(0, h, side * r)), LASER * 2.0)
			kit.lights.add_box(Vector3(0.02, 0.02, r * 2.0), Transform3D(Basis.IDENTITY, at + Vector3(side * r, h, 0)), LASER * 2.0)
	kit.sign("LE MASQUE D'OR DE TUPAC PESCADO", at + Vector3(0, 0.75, -0.72), 0.12, GOLD, Vector3.FORWARD)
	kit.sign("PROTÉGÉ PAR LASER · ALARME RELIÉE AU COMMISSARIAT", Vector3(0.0, 3.4, DEPTH - 0.2), 0.18, WHITE, Vector3.FORWARD)
	# Bancs face au masque.
	for side: float in [-1.0, 1.0]:
		kit.bench(Vector3(side * 4.5, 0.0, 17.0), PI, 2.4, Color(0.35, 0.25, 0.18), false)
		kit.column(Vector3(side * 6.6, 0.0, DEPTH - 0.8), 0.3, CEILING, MARBLE)


## Galerie B : tableaux aux murs, bancs.
func _gallery_b(kit: InteriorKit) -> void:
	var i := 0
	for z: float in [3.0, 8.0, 13.0, 18.0]:
		kit.canvas(Vector3(HALF - 0.18, 2.3, z), Vector2(2.4, 1.6), Vector3.LEFT, i, GOLD)
		i += 1
	for z: float in [17.0]:
		kit.canvas(Vector3(ATRIUM + 0.18, 2.3, z), Vector2(2.4, 1.6), Vector3.RIGHT, i, GOLD)
		i += 1
	for x: float in [11.0, 16.0]:
		kit.canvas(Vector3(x, 2.3, 0.18), Vector2(2.0, 1.4), Vector3.BACK, i, GOLD)
		i += 1
		kit.canvas(Vector3(x, 2.3, BACK_ROW - 0.18), Vector2(2.0, 1.4), Vector3.FORWARD, i, GOLD)
		i += 1
	for z: float in [6.0, 14.0]:
		kit.bench(Vector3(14.0, 0.0, z), PI * 0.5, 2.4, Color(0.35, 0.25, 0.18), false)
	kit.sign("« AUTOPORTRAIT AU FLAMANT » · ANONYME, 1983", Vector3(HALF - 0.25, 1.25, 8.0), 0.1, DARK, Vector3.LEFT)
	kit.sign("PEINTURE · DE GOYA À TONTON PACO", Vector3(14.0, 3.6, 0.2), 0.2, GOLD, Vector3.BACK)


## Rangée du fond : couloir de service (porte PRIVÉ, escalier) et bureau du
## conservateur.
func _back_rooms(kit: InteriorKit) -> void:
	kit.sign("PRIVÉ · PERSONNEL UNIQUEMENT", Vector3(-14.0, 2.5, BACK_ROW - 0.2), 0.16, RED, Vector3.FORWARD)
	kit.stairs(Vector3(STAIR_X, BASEMENT, STAIR_BOTTOM), Vector3(STAIR_X, 0.0, STAIR_TOP), 2.2, CONCRETE_DARK)
	kit.railing(Vector3(STAIR_EDGE, 0.0, STAIR_TOP + 0.3), Vector3(STAIR_EDGE, 0.0, DEPTH - 0.2), Color(0.85, 0.7, 0.1))
	for z: float in [23.5, 25.5]:
		kit.box(Vector3(1.2, 1.2, 1.2), Vector3(-10.0, 0.6, z), Color(0.6, 0.45, 0.28), true)
	kit.lamp(Vector2(-14.0, 25.0), CEILING)
	# Bureau du conservateur.
	kit.desk(Vector3(14.0, 0.0, 25.3), 0.0, 2.4, Color(0.4, 0.26, 0.15), true)
	kit.shelves(Vector3(9.8, 0.0, 25.0), -PI * 0.5, Vector3(3.0, 2.3, 0.45), Color(0.4, 0.26, 0.15), [RED, GOLD, DARK, Color(0.3, 0.4, 0.3)])
	kit.rug(Vector3(14.0, 0.0, 25.0), Vector2(4.0, 3.0), Color(0.5, 0.12, 0.12), GOLD)
	kit.painting(Vector3(HALF - 0.18, 2.3, 25.0), Vector2(1.6, 1.0), Vector3.LEFT, Color(0.9, 0.85, 0.3), GOLD)
	kit.lamp(Vector2(14.0, 25.0), CEILING)
	kit.sign("CONSERVATEUR · DR. ALVARO MOMIA", Vector3(14.0, 2.5, BACK_ROW + 0.2), 0.13, GOLD, Vector3.BACK)


## Sous-sol : couloir, salle de sécurité, réserves, quai de chargement.
func _basement(kit: InteriorKit) -> void:
	var D := InteriorKit
	var b := BASEMENT
	var h := D.CEILING
	kit.slab(Rect2(-HALF, STAIR_TOP, DOCK_EAST + HALF, BASE_BACK - STAIR_TOP), b, CONCRETE)
	kit.ceiling(Rect2(-HALF, BASE_FRONT, DOCK_EAST + HALF, BASE_BACK - BASE_FRONT), b + h, CONCRETE_DARK)
	# Cage de l'escalier, sous le rez-de-chaussée.
	kit.wall(Vector2(STAIR_EDGE, STAIR_TOP), Vector2(STAIR_EDGE, BASE_FRONT), b, -b, CONCRETE)
	kit.wall(Vector2(-HALF, STAIR_TOP), Vector2(STAIR_EDGE, STAIR_TOP), b, -b, CONCRETE)
	kit.wall(Vector2(-HALF, STAIR_TOP), Vector2(-HALF, BASE_BACK), b, -b, CONCRETE)
	# Murs du sous-sol.
	kit.wall(Vector2(STAIR_EDGE, BASE_FRONT), Vector2(DOCK_EAST, BASE_FRONT), b, h, CONCRETE)
	kit.wall(Vector2(-HALF, BASE_BACK), Vector2(DOCK_EAST, BASE_BACK), b, h, CONCRETE)
	kit.wall(Vector2(DOCK_EAST, BASE_FRONT), Vector2(DOCK_EAST, BASE_BACK), b, h, CONCRETE, [[8.0, 4.4, 3.2]])
	kit.wall(Vector2(-HALF, CORRIDOR), Vector2(DOCK_X, CORRIDOR), b, h, CONCRETE, [D.door(7.0), D.door(19.0)])
	kit.wall(Vector2(-6.0, CORRIDOR), Vector2(-6.0, BASE_BACK), b, h, CONCRETE)
	kit.wall(Vector2(DOCK_X, BASE_FRONT), Vector2(DOCK_X, BASE_BACK), b, h, CONCRETE, [[2.5, D.DOUBLE_DOOR, D.DOOR_HEIGHT]])
	for x: float in [-14.0, -4.0, 8.0, 12.0]:
		kit.lamp(Vector2(x, 30.5), b + h, Vector2(1.6, 0.3), Color(0.85, 1.0, 0.9))
	for x: float in [-13.0, -1.0, 10.0]:
		kit.lamp(Vector2(x, 39.0), b + h, Vector2(1.6, 0.3), Color(0.85, 1.0, 0.9))
	kit.sign("SOUS-SOL · SÉCURITÉ · RÉSERVES · QUAI", Vector3(-12.0, b + 2.6, BASE_FRONT + 0.2), 0.16, Color(0.95, 0.8, 0.1), Vector3.BACK)
	# Salle de sécurité : mur d'écrans, pupitre.
	for row in 2:
		for col in 4:
			kit.box(Vector3(1.0, 0.75, 0.4), Vector3(-17.5 + col * 1.2, b + 1.4 + row * 0.85, BASE_BACK - 0.4), DARK)
			kit.panel(Vector3(-17.5 + col * 1.2, b + 1.4 + row * 0.85, BASE_BACK - 0.62), Vector2(0.85, 0.6), Vector3.FORWARD,
					Color(0.12, 0.3 + 0.05 * col, 0.22), true)
	kit.box(Vector3(5.0, 0.8, 0.9), Vector3(-15.7, b + 0.4, 42.2), Color(0.45, 0.45, 0.48), true)
	kit.box(Vector3(0.5, 0.06, 0.3), Vector3(-13.0, b + 0.83, 42.0), Color(0.1, 0.1, 0.1))
	kit.sign("SÉCURITÉ · CAMÉRAS", Vector3(-13.0, b + 2.8, CORRIDOR + 0.2), 0.16, Color(0.95, 0.8, 0.1), Vector3.BACK)
	# Réserves : caisses, tableaux emballés, sarcophage.
	for i in 6:
		var at := Vector3(-4.5 + (i % 3) * 2.6, b, 36.0 + (i / 3) * 4.5)
		kit.box(Vector3(1.6, 1.2 + (i % 2) * 0.6, 1.2), at + Vector3(0, 0.6 + (i % 2) * 0.3, 0), Color(0.62, 0.48, 0.3), true)
	kit.box(Vector3(0.9, 0.7, 2.2), Vector3(2.5, b + 0.35, 42.5), GOLD.darkened(0.3), true)
	kit.box(Vector3(0.7, 0.25, 0.5), Vector3(2.5, b + 0.8, 41.6), GOLD)
	kit.sign("RÉSERVES · INVENTAIRE EN COURS DEPUIS 1962", Vector3(-1.0, b + 2.8, CORRIDOR + 0.2), 0.14, Color(0.95, 0.8, 0.1), Vector3.BACK)
	# Quai : bordure jaune, rideau métallique sur la rue (lumière du jour).
	kit.box(Vector3(0.3, 0.05, BASE_BACK - BASE_FRONT), Vector3(DOCK_EAST - 2.0, b + 0.03, (BASE_FRONT + BASE_BACK) * 0.5), Color(0.95, 0.8, 0.1))
	kit.panel(Vector3(DOCK_EAST + 0.4, b + 1.6, 36.0), Vector2(4.6, 3.4), Vector3.LEFT, Color(1.0, 0.85, 0.6), true)
	for i in 4:
		kit.box(Vector3(0.05, 0.05, 4.4), Vector3(DOCK_EAST + 0.2, b + 3.1 + i * 0.05, 36.0), Color(0.4, 0.42, 0.45))
	for z: float in [30.0, 42.0]:
		kit.box(Vector3(1.2, 1.0, 1.2), Vector3(6.0, b + 0.5, z), Color(0.3, 0.3, 0.6), true)
	kit.sign("QUAI DE CHARGEMENT · LIVRAISONS ET ÉVASIONS", Vector3(DOCK_X + 0.2, b + 2.6, 38.0), 0.15, Color(0.95, 0.8, 0.1), Vector3.RIGHT)
