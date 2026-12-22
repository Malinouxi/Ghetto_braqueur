class_name EcolePlan
extends InteriorPlan
## L'École publique nº 3, dedans (plan en « U » autour du préau) :
## - rez-de-chaussée : hall et loge du concierge, salle de permanence,
##   infirmerie, vestiaires (et leur sortie sur le côté), long couloir bordé de
##   casiers, cantine et cuisines, préau, gymnase sur deux niveaux (gradins) ;
## - étage, par l'escalier du hall : salle des professeurs, bureau du
##   proviseur, salles de classe, bibliothèque, laboratoire de chimie (et ses
##   bonbonnes de gaz).

const HALF := 24.0
const DEPTH := 30.0
const UPPER := 3.8
const STORY := 3.5
const GYM_TOP := 7.3
## Couloir (de CORRIDOR à CORRIDOR_END), rangée du fond (jusqu'à BACK_UP à l'étage).
const CORRIDOR := 8.0
const CORRIDOR_END := 11.0
const BACK_UP := 20.0
const CANTEEN_END := 24.0
const GYM_X := 4.0
## Escalier du hall : à STAIR_X, de STAIR_FROM (rez-de-chaussée) à STAIR_TO (étage).
const STAIR_X := -3.0
const STAIR_FROM := 1.2
const STAIR_TO := 7.6
const STAIR_EDGE := -2.0

const WALL := Color(0.95, 0.88, 0.62)
const WALL_LOW := Color(0.25, 0.55, 0.4)
const TILE := Color(0.78, 0.76, 0.7)
const TILE_DARK := Color(0.45, 0.5, 0.48)
const LOCKER := Color(0.2, 0.42, 0.7)
const WOOD := Color(0.62, 0.44, 0.26)
const GYM_FLOOR := Color(0.75, 0.55, 0.32)
const CHALK := Color(0.12, 0.25, 0.18)
const CEILING_COLOR := Color(0.93, 0.93, 0.9)
const RED := Color(0.85, 0.15, 0.12)
const SKY := Color(0.6, 0.8, 1.0)


func _init() -> void:
	wainscot = Color(0.16, 0.38, 0.27, 1.0)
	kind = LandmarkModel.ECOLE
	title = "École"
	add_room("Hall", Rect2(-4.0, 0.0, 8.0, CORRIDOR))
	add_room("Loge du concierge", Rect2(4.0, 0.0, 4.0, CORRIDOR))
	add_room("Infirmerie", Rect2(8.0, 0.0, 6.0, CORRIDOR))
	add_room("Vestiaires", Rect2(14.0, 0.0, 10.0, CORRIDOR))
	add_room("Salle de permanence", Rect2(-HALF, 0.0, HALF - 4.0, CORRIDOR))
	add_room("Couloir des casiers", Rect2(-HALF, CORRIDOR, HALF * 2.0, CORRIDOR_END - CORRIDOR))
	add_room("Cantine", Rect2(-HALF, CORRIDOR_END, HALF - 4.0, CANTEEN_END - CORRIDOR_END))
	add_room("Cuisines", Rect2(-HALF, CANTEEN_END, HALF - 4.0, DEPTH - CANTEEN_END))
	add_room("Préau", Rect2(-4.0, CORRIDOR_END, 8.0, DEPTH - CORRIDOR_END))
	add_room("Gymnase", Rect2(GYM_X, CORRIDOR_END, HALF - GYM_X, DEPTH - CORRIDOR_END), 0.0, GYM_TOP)
	add_room("Salle des professeurs", Rect2(-HALF, 0.0, 10.0, CORRIDOR), UPPER)
	add_room("Bureau du proviseur", Rect2(-14.0, 0.0, 10.0, CORRIDOR), UPPER)
	add_room("Salle 101", Rect2(STAIR_EDGE, 0.0, 6.0, CORRIDOR), UPPER)
	add_room("Laboratoire de chimie", Rect2(GYM_X, 0.0, 12.0, CORRIDOR), UPPER)
	add_room("Salle 102", Rect2(16.0, 0.0, 8.0, CORRIDOR), UPPER)
	add_room("Couloir de l'étage", Rect2(-HALF, CORRIDOR, HALF * 2.0, CORRIDOR_END - CORRIDOR), UPPER)
	add_room("Couloir de l'étage", Rect2(-4.0, STAIR_TO, 2.0, CORRIDOR - STAIR_TO), UPPER)
	add_room("Salle 103", Rect2(-HALF, CORRIDOR_END, 10.0, BACK_UP - CORRIDOR_END), UPPER)
	add_room("Salle 104", Rect2(-14.0, CORRIDOR_END, 10.0, BACK_UP - CORRIDOR_END), UPPER)
	add_room("Bibliothèque", Rect2(-4.0, CORRIDOR_END, 8.0, BACK_UP - CORRIDOR_END), UPPER)
	spots["proviseur"] = Vector3(-9.0, UPPER, 3.0)
	spots["labo"] = Vector3(10.0, UPPER, 5.5)
	spots["bonbonnes"] = Vector3(14.5, UPPER, 1.2)
	spots["cantine"] = Vector3(-14.0, 0.0, 17.0)
	spots["gymnase"] = Vector3(14.0, 0.0, 22.0)
	spots["vestiaires"] = Vector3(19.0, 0.0, 4.0)
	spots["casiers"] = Vector3(-12.0, 0.0, 9.5)
	# Sortie latérale des vestiaires, sur le côté est du bâtiment.
	var s := LandmarkModel.size_of(kind)
	var fz := LandmarkModel.facade_z(kind)
	portals.append({"name": "Vestiaires", "inside": Vector3(HALF - 0.8, 0.0, 4.0), "facing": Vector3.LEFT,
			"outside": Vector3(s.x * 0.5 + 1.4, 0.0, (fz + s.z * 0.5) * 0.5), "out_facing": Vector3.RIGHT})
	# Le surveillant général (armé : c'est Puerto Ghetto).
	guards = [[Vector3(2.5, 0.0, 6.5), 0.0]]
	people = [
		[Vector3(6.0, 0.0, 4.5), 0.0, CharacterVisual.Pose.SIT, &""],
		[Vector3(-19.0, 0.0, 14.85), 0.0, CharacterVisual.Pose.SIT, &"ghetto"],
		[Vector3(-10.0, 0.0, 16.6), PI, CharacterVisual.Pose.SIT, &"ghetto"],
		[Vector3(-19.0, 0.0, 28.0), PI, CharacterVisual.Pose.NONE, &"affaires"],
		[Vector3(-8.0, 0.0, 9.5), PI * 0.5, CharacterVisual.Pose.NONE, &"ghetto"],
		[Vector3(-9.0, 0.0, 9.6), -PI * 0.5, CharacterVisual.Pose.TALK, &"ghetto"],
		[Vector3(12.0, 0.0, 24.0), PI * 0.25, CharacterVisual.Pose.NONE, &"sauveteur"],
		[Vector3(-9.0, UPPER, 5.3), 0.0, CharacterVisual.Pose.SIT, &"affaires"],
		[Vector3(-19.0, UPPER, 18.8), 0.0, CharacterVisual.Pose.NONE, &"affaires"],
		[Vector3(-20.0, UPPER, 5.3), 0.0, CharacterVisual.Pose.SIT, &"affaires"],
		[Vector3(10.0, UPPER, 3.9), PI, CharacterVisual.Pose.NONE, &""],
	]


func build(kit: InteriorKit) -> void:
	_shell(kit)
	_ground(kit)
	_gym(kit)
	_upper(kit)


func _shell(kit: InteriorKit) -> void:
	var D := InteriorKit
	# Sols : carrelage partout, parquet du gymnase ; plancher de l'étage avec la
	# trémie de l'escalier, plafonds.
	kit.slab(Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), 0.0, TILE)
	for i in 16:
		kit.box(Vector3(3.0, 0.02, CORRIDOR_END - CORRIDOR), Vector3(-HALF + 1.5 + i * 3.0, 0.01, (CORRIDOR + CORRIDOR_END) * 0.5), TILE if i % 2 == 0 else TILE_DARK)
	kit.box(Vector3(HALF - GYM_X, 0.03, DEPTH - CORRIDOR_END), Vector3((GYM_X + HALF) * 0.5, 0.015, (CORRIDOR_END + DEPTH) * 0.5), GYM_FLOOR)
	var upper_front := Rect2(-HALF, 0.0, HALF * 2.0, CORRIDOR_END)
	kit.slab(Rect2(-HALF, 0.0, HALF + STAIR_X - 0.9, CORRIDOR_END), UPPER, TILE)
	kit.slab(Rect2(STAIR_EDGE, 0.0, HALF - STAIR_EDGE, CORRIDOR_END), UPPER, TILE)
	kit.slab(Rect2(-4.0, 0.0, 2.0, STAIR_FROM), UPPER, TILE)
	kit.slab(Rect2(-4.0, STAIR_TO, 2.0, CORRIDOR_END - STAIR_TO), UPPER, TILE)
	kit.slab(Rect2(-HALF, CORRIDOR_END, HALF + GYM_X, BACK_UP - CORRIDOR_END), UPPER, TILE)
	kit.ceiling(Rect2(-HALF, CORRIDOR_END, HALF + GYM_X, DEPTH - CORRIDOR_END), STORY, CEILING_COLOR)
	kit.ceiling(upper_front, UPPER + STORY, CEILING_COLOR)
	kit.ceiling(Rect2(-HALF, CORRIDOR_END, HALF + GYM_X, BACK_UP - CORRIDOR_END), UPPER + STORY, CEILING_COLOR)
	kit.ceiling(Rect2(GYM_X, CORRIDOR_END, HALF - GYM_X, DEPTH - CORRIDOR_END), GYM_TOP, CEILING_COLOR)
	# Murs extérieurs (deux niveaux), porte d'entrée, sortie des vestiaires.
	var windows := [[HALF, 2.6, 2.6]]
	for x: float in [-20.0, -16.0, -10.0, -6.0, 10.0, 18.0, 22.0]:
		windows.append(D.window(HALF + x, 1.6, 1.0, 2.6))
	kit.wall(Vector2(-HALF, 0.0), Vector2(HALF, 0.0), 0.0, STORY, WALL, windows)
	var up_windows := []
	for x: float in [-21.0, -17.0, -11.0, -7.0, 1.0, 7.0, 13.0, 20.0]:
		up_windows.append(D.window(HALF + x, 1.8, 1.0, 2.6))
	kit.wall(Vector2(-HALF, 0.0), Vector2(HALF, 0.0), UPPER - 0.3, STORY + 0.3, WALL, up_windows)
	for o: Array in windows + up_windows:
		var x := -HALF + float(o[0])
		var sill: float = o[3] if o.size() > 3 else 0.0
		var top: float = o[2]
		var y0 := sill if o in windows else UPPER - 0.3 + sill
		kit.panel(Vector3(x, y0 + (top - sill) * 0.5, -0.4), Vector2(float(o[1]) + 0.2, top - sill + 0.2), Vector3.BACK, SKY, true)
	kit.wall(Vector2(-HALF, DEPTH), Vector2(HALF, DEPTH), 0.0, GYM_TOP, WALL)
	kit.wall(Vector2(-HALF, 0.0), Vector2(-HALF, DEPTH), 0.0, GYM_TOP, WALL)
	kit.wall(Vector2(HALF, 0.0), Vector2(HALF, DEPTH), 0.0, GYM_TOP, WALL, [[4.0, 2.0, D.DOOR_HEIGHT]])
	kit.panel(Vector3(HALF + 0.4, 1.1, 4.0), Vector2(2.2, 2.4), Vector3.LEFT, SKY, true)


## Rez-de-chaussée : hall, loge, cloisons du couloir, cantine, cuisines, préau.
func _ground(kit: InteriorKit) -> void:
	var D := InteriorKit
	var h := STORY
	# Cloisons de la rangée de devant (z 0 à CORRIDOR).
	kit.wall(Vector2(-4.0, 0.0), Vector2(-4.0, CORRIDOR), 0.0, h, WALL)
	kit.wall(Vector2(4.0, 0.0), Vector2(4.0, CORRIDOR), 0.0, h, WALL, [D.window(2.5, 2.0, 1.0, 2.0), D.door(6.0)])
	kit.wall(Vector2(8.0, 0.0), Vector2(8.0, CORRIDOR), 0.0, h, WALL)
	kit.wall(Vector2(14.0, 0.0), Vector2(14.0, CORRIDOR), 0.0, h, WALL)
	kit.wall(Vector2(-HALF, CORRIDOR), Vector2(-4.0, CORRIDOR), 0.0, h, WALL, [D.door(10.0, D.DOUBLE_DOOR)])
	kit.wall(Vector2(4.0, CORRIDOR), Vector2(HALF, CORRIDOR), 0.0, h, WALL, [D.door(1.5), D.door(7.0), D.door(15.0)])
	# Cloisons de la rangée du fond.
	kit.wall(Vector2(-HALF, CORRIDOR_END), Vector2(-4.0, CORRIDOR_END), 0.0, h, WALL, [D.door(10.0, D.DOUBLE_DOOR)])
	kit.wall(Vector2(-4.0, CORRIDOR_END), Vector2(4.0, CORRIDOR_END), 0.0, h, WALL, [D.door(4.0, 3.2)])
	kit.wall(Vector2(-4.0, CORRIDOR_END), Vector2(-4.0, DEPTH), 0.0, h, WALL, [D.door(8.0)])
	kit.wall(Vector2(-HALF, CANTEEN_END), Vector2(-4.0, CANTEEN_END), 0.0, h, WALL, [D.door(5.0)])
	# Loge : guichet vitré, bureau, tableau des clés.
	kit.desk(Vector3(6.0, 0.0, 3.7), 0.0, 2.2, WOOD, false)
	kit.box(Vector3(0.05, 0.8, 1.4), Vector3(7.8, 1.6, 4.0), Color(0.5, 0.35, 0.2))
	for i in 8:
		kit.box(Vector3(0.04, 0.12, 0.05), Vector3(7.75, 1.3 + (i / 4) * 0.4, 3.5 + (i % 4) * 0.3), Color(0.85, 0.8, 0.3))
	kit.sign("CONCIERGE · SONNEZ (IL NE VIENDRA PAS)", Vector3(3.8, 2.6, 2.5), 0.12, CHALK, Vector3.LEFT)
	# Hall : panneau d'affichage, coupe des sports, banc.
	kit.panel(Vector3(3.8, 1.6, 6.8), Vector2(1.6, 1.0), Vector3.LEFT, Color(0.6, 0.45, 0.3))
	kit.bench(Vector3(3.5, 0.0, 2.0), PI * 0.5, 2.0, WOOD)
	kit.plant(Vector3(-3.4, 0.0, 0.8), 1.8)
	kit.clock(Vector3(0.0, 2.95, CORRIDOR_END - 0.18), Vector3.FORWARD)
	for i in 4:
		kit.poster(Vector3(-3.83, 1.75, 1.8 + i * 1.2), Vector2(0.8, 1.05), Vector3.RIGHT, [Color(0.95, 0.85, 0.4), Color(0.5, 0.75, 0.9), Color(0.95, 0.6, 0.6), Color(0.7, 0.85, 0.6)][i], [RED, CHALK, Color(0.25, 0.3, 0.6), RED][i])
	kit.sign("ESCUELA PÚBLICA Nº 3 · « LE SAVOIR, C'EST LE POUVOIR (D'ACHAT) »", Vector3(0.0, 2.9, 0.25), 0.15, CHALK, Vector3.BACK)
	# Couloir : casiers des deux côtés.
	for x in range(-23, 24, 1):
		var fx := float(x) + 0.5
		if absf(fx) < 4.6 or absf(fx + 14.0) < 1.6:
			continue
		for side: float in [CORRIDOR + 0.42, CORRIDOR_END - 0.42]:
			if side < 9.0 and (absf(fx - 5.5) < 1.0 or absf(fx - 11.0) < 1.0 or absf(fx - 19.0) < 1.0):
				continue
			if side > 10.0 and absf(fx - 14.0) < 1.6:
				continue
			kit.lockers(Vector3(fx, 0.0, side), PI if side < 9.0 else 0.0, 2, LOCKER if x % 3 != 0 else LOCKER.darkened(0.2))
	for x: float in [-18.0, -10.0, 0.0, 10.0, 18.0]:
		kit.lamp(Vector2(x, 9.5), STORY, Vector2(1.6, 0.3))
	# Salle de permanence : tables et chaises.
	for i in 6:
		var at := Vector3(-20.0 + (i % 3) * 5.0, 0.0, 2.8 + (i / 3) * 3.0)
		kit.table(at, 0.0, Vector3(1.4, 0.72, 0.7), WOOD, InteriorKit.STEEL)
		for x: float in [-0.35, 0.35]:
			kit.chair(at + Vector3(x, 0, 0.62), 0.0, WOOD)
	kit.lamp(Vector2(-14.0, 4.0), STORY, Vector2(1.6, 0.3))
	kit.lamp(Vector2(0.0, 4.0), STORY, Vector2(1.6, 0.3))
	# Infirmerie : lit, armoire à pharmacie.
	kit.bed(Vector3(11.0, 0.0, 2.0), PI * 0.5, Vector2(0.9, 2.0), Color(0.55, 0.75, 0.7), InteriorKit.STEEL)
	kit.box(Vector3(0.8, 1.6, 0.4), Vector3(9.0, 0.8, 0.5), Color(0.95, 0.95, 0.95), true)
	kit.box(Vector3(0.3, 0.08, 0.04), Vector3(9.0, 1.4, 0.72), RED)
	kit.box(Vector3(0.08, 0.3, 0.04), Vector3(9.0, 1.4, 0.72), RED)
	kit.lamp(Vector2(11.0, 4.0), STORY, Vector2(1.6, 0.3))
	# Vestiaires : bancs, casiers, douches.
	for z: float in [2.5, 5.5]:
		kit.bench(Vector3(19.0, 0.0, z), 0.0, 6.0, WOOD, false)
	kit.lockers(Vector3(18.0, 0.0, 0.45), PI, 14, Color(0.75, 0.5, 0.25))
	kit.lamp(Vector2(19.0, 4.0), STORY, Vector2(1.6, 0.3))
	kit.sign("SORTIE · VESTIAIRES", Vector3(HALF - 0.2, 2.5, 4.0), 0.14, Color(0.2, 0.8, 0.3), Vector3.LEFT)
	# Cantine : longues tables, comptoir du self, plateaux.
	for row in 3:
		for col in 2:
			var c := Vector3(-19.0 + col * 9.0, 0.0, 14.0 + row * 3.4)
			kit.table(c, 0.0, Vector3(6.0, 0.74, 1.0), Color(0.85, 0.6, 0.3), InteriorKit.STEEL)
			for side: float in [-1.0, 1.0]:
				kit.bench(c + Vector3(0, 0, side * 0.85), 0.0, 5.6, Color(0.7, 0.45, 0.2), false)
			for k in 4:
				kit.box(Vector3(0.4, 0.03, 0.3), c + Vector3(-2.2 + k * 1.45, 0.76, 0.0), Color(0.3, 0.55, 0.85))
	kit.counter(Vector3(-14.0, 0.0, CANTEEN_END - 0.9), 0.0, Vector3(10.0, 1.0, 0.8), Color(0.6, 0.62, 0.65), Color(0.8, 0.82, 0.84))
	for i in 6:
		kit.box(Vector3(1.1, 0.04, 0.5), Vector3(-17.8 + i * 1.5, 1.02, CANTEEN_END - 0.85), [Color(0.7, 0.4, 0.15), Color(0.4, 0.55, 0.2), Color(0.85, 0.75, 0.45), Color(0.55, 0.2, 0.15)][i % 4])
	kit.glass.add_box(Vector3(9.8, 0.5, 0.05), Transform3D(Basis.IDENTITY, Vector3(-14.0, 1.4, CANTEEN_END - 1.1)), Color(0.8, 0.9, 0.95))
	kit.sign("CANTINE · AUJOURD'HUI : SURPRISE", Vector3(-14.0, 2.6, CORRIDOR_END + 0.2), 0.18, RED, Vector3.BACK)
	for z: float in [14.0, 20.0]:
		for x: float in [-19.0, -10.0]:
			kit.lamp(Vector2(x, z), STORY, Vector2(1.6, 0.3))
	# Cuisines : fourneaux, marmites, chambre froide.
	kit.box(Vector3(4.0, 0.9, 1.0), Vector3(-19.0, 0.45, DEPTH - 0.8), Color(0.75, 0.76, 0.78), true)
	for x: float in [-20.0, -18.0]:
		kit.main.add_cylinder(0.4, 0.4, 0.5, 10, Transform3D(Basis.IDENTITY, Vector3(x, 1.15, DEPTH - 0.8)), Color(0.6, 0.6, 0.62))
	kit.box(Vector3(2.2, 2.4, 2.0), Vector3(-6.0, 1.2, 28.5), Color(0.85, 0.88, 0.9), true)
	kit.box(Vector3(3.0, 0.9, 0.9), Vector3(-12.0, 0.45, 27.0), Color(0.75, 0.76, 0.78), true)
	kit.lamp(Vector2(-14.0, 27.0), STORY, Vector2(1.6, 0.3))
	# Préau : panier de basket, marelle peinte, bancs.
	kit.box(Vector3(0.16, 3.0, 0.16), Vector3(0.0, 1.5, DEPTH - 0.6), Color(0.16, 0.16, 0.18), true)
	kit.box(Vector3(1.6, 1.0, 0.06), Vector3(0.0, 3.0, DEPTH - 0.8), Color(0.97, 0.97, 0.95))
	for i in 6:
		kit.box(Vector3(0.8, 0.02, 0.8), Vector3(0.0, 0.02, 14.0 + i * 0.9), Color(1.0, 1.0, 1.0) if i % 2 == 0 else Color(0.95, 0.85, 0.2))
	kit.lamp(Vector2(0.0, 16.0), STORY, Vector2(1.6, 0.3))
	kit.lamp(Vector2(0.0, 25.0), STORY, Vector2(1.6, 0.3))
	# Escalier du hall, rampe côté hall.
	kit.stairs(Vector3(STAIR_X, 0.0, STAIR_FROM), Vector3(STAIR_X, UPPER, STAIR_TO), 1.8, TILE_DARK, Color(0.9, 0.75, 0.1))
	kit.wall(Vector2(STAIR_EDGE, STAIR_FROM + 1.2), Vector2(STAIR_EDGE, STAIR_TO), 0.0, UPPER + 1.0, WALL)


## Gymnase : terrain, paniers, gradins.
func _gym(kit: InteriorKit) -> void:
	var D := InteriorKit
	kit.wall(Vector2(GYM_X, CORRIDOR_END), Vector2(GYM_X, DEPTH), 0.0, GYM_TOP, WALL, [[3.0, D.DOUBLE_DOOR, 2.6]])
	kit.wall(Vector2(GYM_X, CORRIDOR_END), Vector2(HALF, CORRIDOR_END), 0.0, GYM_TOP, WALL, [[10.0, D.DOUBLE_DOOR, 2.6]])
	var cz := (CORRIDOR_END + DEPTH) * 0.5
	var cx := (GYM_X + HALF) * 0.5
	# Lignes du terrain.
	kit.box(Vector3(0.08, 0.02, DEPTH - CORRIDOR_END - 2.0), Vector3(cx, 0.04, cz), Color(1, 1, 1))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(HALF - GYM_X - 2.0, 0.02, 0.08), Vector3(cx, 0.04, cz + side * (DEPTH - CORRIDOR_END - 2.0) * 0.5), Color(1, 1, 1))
	kit.main.add_cylinder(2.0, 2.0, 0.02, 16, Transform3D(Basis.IDENTITY, Vector3(cx, 0.035, cz)), Color(0.9, 0.35, 0.15))
	# Paniers aux deux bouts (le long de x).
	for side: float in [-1.0, 1.0]:
		var at := Vector3(cx + side * (HALF - GYM_X - 1.2) * 0.5, 0.0, cz)
		kit.box(Vector3(0.06, 1.05, 1.8), at + Vector3(0, 3.3, 0), Color(0.97, 0.97, 0.95))
		kit.box(Vector3(0.6, 0.04, 0.6), at + Vector3(-side * 0.35, 3.0, 0), Color(0.95, 0.4, 0.1))
		kit.box(Vector3(0.2, 3.9, 0.2), at + Vector3(side * 0.3, 1.95, 0), Color(0.2, 0.2, 0.22), true)
	# Gradins le long du mur du fond.
	for i in 4:
		kit.box(Vector3(HALF - GYM_X - 4.0, 0.45 * (i + 1), 0.8), Vector3(cx, 0.225 * (i + 1), DEPTH - 0.6 - (3 - i) * 0.8), Color(0.3, 0.45, 0.75), true)
	kit.sign("LOS TIBURONES · CAMPEONES 1979 (SEULE ANNÉE)", Vector3(cx, 5.6, DEPTH - 0.2), 0.3, RED, Vector3.FORWARD)
	for z: float in [15.0, 21.0, 27.0]:
		for x: float in [9.0, 19.0]:
			kit.lamp(Vector2(x, z), GYM_TOP, Vector2(1.0, 1.0))


## Étage : salles de classe, labo, profs, proviseur, bibliothèque.
func _upper(kit: InteriorKit) -> void:
	var D := InteriorKit
	var y := UPPER
	var h := STORY
	# Cloisons de devant et du fond.
	for x: float in [-14.0, -4.0, GYM_X, 16.0]:
		kit.wall(Vector2(x, 0.0), Vector2(x, CORRIDOR), y, h, WALL)
	kit.wall(Vector2(STAIR_EDGE, 0.0), Vector2(STAIR_EDGE, STAIR_TO), y, h, WALL)
	kit.wall(Vector2(-HALF, CORRIDOR), Vector2(-4.0, CORRIDOR), y, h, WALL, [D.door(5.0), D.door(15.0)])
	kit.wall(Vector2(STAIR_EDGE, CORRIDOR), Vector2(HALF, CORRIDOR), y, h, WALL, [D.door(3.0), D.door(12.0), D.door(22.0)])
	kit.wall(Vector2(-HALF, CORRIDOR_END), Vector2(GYM_X, CORRIDOR_END), y, h, WALL, [D.door(5.0), D.door(15.0), D.door(24.0)])
	kit.wall(Vector2(-HALF, BACK_UP), Vector2(GYM_X, BACK_UP), y, h, WALL)
	for x: float in [-14.0, -4.0]:
		kit.wall(Vector2(x, CORRIDOR_END), Vector2(x, BACK_UP), y, h, WALL)
	for x: float in [-18.0, -10.0, 0.0, 10.0, 18.0]:
		kit.lamp(Vector2(x, 9.5), y + h, Vector2(1.6, 0.3))
	# Salles de classe : tableau, bureaux en rangées, bureau du maître.
	var classes := [Rect2(STAIR_EDGE, 0.0, 6.0, CORRIDOR), Rect2(16.0, 0.0, 8.0, CORRIDOR),
			Rect2(-HALF, CORRIDOR_END, 10.0, BACK_UP - CORRIDOR_END), Rect2(-14.0, CORRIDOR_END, 10.0, BACK_UP - CORRIDOR_END)]
	for rect: Rect2 in classes:
		var front_z := rect.end.y - 0.18 if rect.position.y > 1.0 else rect.position.y + 0.18
		var normal := Vector3.FORWARD if rect.position.y > 1.0 else Vector3.BACK
		var c := rect.get_center()
		var board := Vector2(minf(rect.size.x - 1.6, 4.0), 1.2)
		kit.panel(Vector3(c.x, y + 1.6, front_z), board + Vector2(0.14, 0.14), normal, WOOD)
		kit.panel(Vector3(c.x, y + 1.6, front_z) + normal * 0.02, board, normal, CHALK)
		for k in 4:
			kit.panel(Vector3(c.x - board.x * 0.12 * (k % 2), y + 1.95 - k * 0.22, front_z) + normal * 0.035, Vector2(board.x * (0.7 - 0.14 * (k % 3)), 0.05), normal, Color(0.85, 0.88, 0.85))
		var rows := 2 if rect.size.y < 9.0 else 3
		for r in rows:
			for k in maxi(int(rect.size.x / 2.2) - 1, 1):
				var at := Vector3(rect.position.x + 1.6 + k * 2.2, y, c.y + (r - (rows - 1) * 0.5) * 1.8)
				var turn := 0.0 if normal == Vector3.BACK else PI
				kit.table(at, 0.0, Vector3(1.0, 0.7, 0.6), WOOD, InteriorKit.STEEL)
				kit.chair(at + Vector3(0, 0, 0.5 if turn == 0.0 else -0.5), turn, Color(0.85, 0.5, 0.2))
		kit.lamp(c, y + h, Vector2(1.6, 0.3))
	# Salle des professeurs : grande table, machine à café, casiers.
	kit.table(Vector3(-19.0, y, 4.0), 0.0, Vector3(6.0, 0.75, 1.6), WOOD, WOOD.darkened(0.3))
	for i in 4:
		kit.chair(Vector3(-21.2 + i * 1.45, y, 2.8), PI, Color(0.3, 0.35, 0.5))
		kit.chair(Vector3(-21.2 + i * 1.45, y, 5.2), 0.0, Color(0.3, 0.35, 0.5))
	kit.box(Vector3(0.5, 0.5, 0.4), Vector3(-23.4, y + 1.0, 1.0), Color(0.2, 0.2, 0.22), true)
	kit.box(Vector3(0.6, 0.9, 0.5), Vector3(-23.4, y + 0.45, 1.0), Color(0.5, 0.5, 0.52), true)
	kit.sign("SALLE DES PROFESSEURS · GRÈVE LUNDI", Vector3(-19.0, y + 2.6, CORRIDOR - 0.2), 0.14, CHALK, Vector3.FORWARD)
	kit.lamp(Vector2(-19.0, 4.0), y + h, Vector2(1.6, 0.3))
	# Bureau du proviseur : bureau, fauteuil, armoire, coupes.
	kit.desk(Vector3(-9.0, y, 4.4), 0.0, 2.4, Color(0.42, 0.26, 0.15), false, Color(0.15, 0.15, 0.18))
	for x: float in [-9.7, -8.3]:
		kit.chair(Vector3(x, y, 2.2), PI, Color(0.5, 0.15, 0.12))
	kit.shelves(Vector3(-5.2, y, 0.5), PI, Vector3(1.8, 2.0, 0.45), Color(0.42, 0.26, 0.15), [RED, CHALK, Color(0.75, 0.65, 0.4)])
	kit.rug(Vector3(-9.0, y, 3.6), Vector2(4.0, 3.6), Color(0.45, 0.1, 0.1), Color(0.9, 0.7, 0.3))
	for i in 3:
		kit.box(Vector3(0.18, 0.3, 0.18), Vector3(-5.6 + i * 0.6, y + 2.15, 0.5), Color(1.0, 0.8, 0.3))
	kit.sign("PROVISEUR · M. FÉRULE", Vector3(-9.0, y + 2.6, CORRIDOR - 0.2), 0.14, CHALK, Vector3.FORWARD)
	kit.lamp(Vector2(-9.0, 3.0), y + h, Vector2(1.6, 0.3))
	# Laboratoire de chimie : paillasses, bonbonnes de gaz, hotte.
	for z: float in [2.4, 5.4]:
		kit.box(Vector3(8.0, 0.9, 1.0), Vector3(10.0, y + 0.45, z), Color(0.2, 0.22, 0.25), true)
		for k in 4:
			kit.glass.add_box(Vector3(0.12, 0.3, 0.12), Transform3D(Basis.IDENTITY, Vector3(7.5 + k * 1.6, y + 1.05, z)), Color(0.5, 1.0, 0.6))
	for i in 4:
		kit.main.add_cylinder(0.18, 0.18, 1.3, 8, Transform3D(Basis.IDENTITY, Vector3(15.3, y + 0.65, 1.0 + i * 0.5)), RED)
	kit.box(Vector3(2.0, 1.0, 1.0), Vector3(5.5, y + 2.8, 0.6), Color(0.7, 0.72, 0.75))
	kit.sign("DANGER · GAZ INFLAMMABLE · NE PAS FUMER (SAUF LE PROF)", Vector3(15.6, y + 2.4, 3.0), 0.12, RED, Vector3.LEFT)
	kit.lamp(Vector2(10.0, 4.0), y + h, Vector2(1.6, 0.3))
	# Bibliothèque : rayonnages.
	for i in 3:
		kit.shelves(Vector3(0.0, y, 13.0 + i * 2.4), 0.0, Vector3(6.0, 2.0, 0.5), Color(0.45, 0.3, 0.2), [RED, CHALK, Color(0.75, 0.65, 0.4), Color(0.25, 0.35, 0.6), Color(0.85, 0.5, 0.2)], true)
	kit.lamp(Vector2(0.0, 16.0), y + h, Vector2(1.6, 0.3))
