class_name MairiePlan
extends InteriorPlan
## La mairie de Puerto Ghetto, dedans (plan d'hôtel de ville néoclassique,
## symétrique) :
## - rez-de-chaussée : hall d'honneur sur deux niveaux (guichets, portiques
##   détecteurs de métaux), archives et cadastre à l'ouest (rayonnages, couloir
##   étroit), salle des mariages à l'est ;
## - grand escalier double au fond du hall, jusqu'au palier de l'étage ;
## - étage : galeries au-dessus du hall, secrétariat à l'ouest, antichambre
##   et bureau du maire à l'est (coin, fenêtre sur la place, coffre derrière
##   le portrait).

const UPPER := 4.5
const TOP := 9.0
const HALF := 15.0
const DEPTH := 24.0
## Le hall (x ±HALL), les volées (de FLIGHT_START à FLIGHT_END), le palier.
const HALL := 6.0
const GALLERY := 4.0
const FLIGHT_START := 15.0
const FLIGHT_END := 22.0

const CREAM := Color(0.93, 0.88, 0.76)
const MARBLE := Color(0.9, 0.87, 0.8)
const MARBLE_DARK := Color(0.28, 0.27, 0.3)
const WOOD := Color(0.42, 0.26, 0.15)
const WOOD_LIGHT := Color(0.62, 0.44, 0.26)
const CARPET := Color(0.62, 0.08, 0.1)
const BRASS := Color(0.85, 0.66, 0.25)
const PAPER := Color(0.88, 0.84, 0.7)
const GREEN := Color(0.1, 0.5, 0.25)
const SKY := Color(0.55, 0.75, 1.0)
const CEILING_COLOR := Color(0.95, 0.93, 0.88)


func _init() -> void:
	kind = LandmarkModel.MAIRIE
	title = "Mairie"
	add_room("Hall d'honneur", Rect2(-HALL, 0.0, HALL * 2.0, DEPTH), 0.0, TOP)
	add_room("Archives et cadastre", Rect2(-HALF, 0.0, HALF - HALL, DEPTH))
	add_room("Salle des mariages", Rect2(HALL, 0.0, HALF - HALL, DEPTH))
	add_room("Secrétariat", Rect2(-HALF, 0.0, HALF - HALL, DEPTH), UPPER, TOP - UPPER)
	add_room("Bureau du maire", Rect2(HALL, 0.0, HALF - HALL, FLIGHT_START), UPPER, TOP - UPPER)
	add_room("Antichambre", Rect2(HALL, FLIGHT_START, HALF - HALL, DEPTH - FLIGHT_START), UPPER, TOP - UPPER)
	add_room("Galerie", Rect2(-HALL, 0.0, HALL - GALLERY, FLIGHT_START), UPPER, TOP - UPPER)
	add_room("Galerie", Rect2(GALLERY, 0.0, HALL - GALLERY, FLIGHT_START), UPPER, TOP - UPPER)
	add_room("Palier", Rect2(-HALL, FLIGHT_END, HALL * 2.0, DEPTH - FLIGHT_END), UPPER, TOP - UPPER)
	spots["coffre"] = Vector3(HALF - 0.9, UPPER, 7.5)
	spots["bureau"] = Vector3(10.5, UPPER, 8.0)
	spots["archives"] = Vector3(-13.5, 0.0, 22.0)
	spots["guichet"] = Vector3(0.0, 0.0, 9.0)
	spots["palier"] = Vector3(0.0, UPPER, 23.0)
	# Vigiles : aux portiques, sur le palier, devant l'antichambre du maire.
	guards = [
		[Vector3(4.2, 0.0, 4.6), 0.0],
		[Vector3(3.0, UPPER, 23.6), 0.0],
		[Vector3(12.0, UPPER, 17.5), 0.0],
	]
	# Guichetiers, vigile des portiques, visiteurs, secrétaires.
	people = [
		[Vector3(-2.2, 0.0, 11.2), 0.0, CharacterVisual.Pose.NONE, &"affaires"],
		[Vector3(2.2, 0.0, 11.2), 0.0, CharacterVisual.Pose.NONE, &"affaires"],
		[Vector3(-1.8, 0.0, 8.8), PI, CharacterVisual.Pose.NONE, &""],
		[Vector3(-12.0, UPPER, 5.2), PI, CharacterVisual.Pose.SIT, &"affaires"],
		[Vector3(-9.0, UPPER, 10.4), PI, CharacterVisual.Pose.SIT, &"affaires"],
		[Vector3(10.5, 0.0, 21.5), 0.0, CharacterVisual.Pose.NONE, &"affaires"],
		[Vector3(9.9, 0.0, 14.0), PI, CharacterVisual.Pose.SIT, &""],
		[Vector3(11.65, 0.0, 14.0), PI, CharacterVisual.Pose.SIT, &""],
	]


func build(kit: InteriorKit) -> void:
	_shell(kit)
	_hall(kit)
	_stairs(kit)
	_archives(kit)
	_weddings(kit)
	_secretariat(kit)
	_mayor(kit)


## Murs extérieurs, planchers, plafonds, cloisons.
func _shell(kit: InteriorKit) -> void:
	var D := InteriorKit
	# Sol du hall en damier de marbre, parquet ailleurs.
	for i in 6:
		for j in 8:
			var c := MARBLE if (i + j) % 2 == 0 else MARBLE_DARK
			kit.box(Vector3(2.0, 0.1, 2.0), Vector3(-HALL + 1.0 + i * 2.0, -0.05, 1.0 + j * 2.0), c)
	kit.shape(Vector3(HALF * 2.0, 0.4, DEPTH), Vector3(0.0, -0.2, DEPTH * 0.5))
	kit.box(Vector3(HALL * 2.0, 0.1, DEPTH - 16.0), Vector3(0.0, -0.05, 20.0), MARBLE)
	for side: float in [-1.0, 1.0]:
		var x := side * (HALL + HALF) * 0.5
		kit.box(Vector3(HALF - HALL, 0.1, DEPTH), Vector3(x, -0.05, DEPTH * 0.5), WOOD_LIGHT)
	# Façade : grande porte, fenêtres hautes (le jour derrière).
	var front_openings := [[HALF, D.DOUBLE_DOOR + 0.6, 3.2]]
	for x: float in [3.5, 8.0, 12.5]:
		front_openings.append(D.window(HALF - x, 1.6, UPPER + 1.0, UPPER + 3.2))
		front_openings.append(D.window(HALF + x, 1.6, UPPER + 1.0, UPPER + 3.2))
	for x: float in [10.5, 12.5]:
		front_openings.append(D.window(HALF + x, 1.2, 1.2, 3.2))
		front_openings.append(D.window(HALF - x, 1.2, 1.2, 3.2))
	kit.wall(Vector2(-HALF, 0.0), Vector2(HALF, 0.0), 0.0, TOP, CREAM, front_openings)
	for o: Array in front_openings:
		var x := -HALF + float(o[0])
		var sill: float = o[3] if o.size() > 3 else 0.0
		var top: float = o[2]
		kit.panel(Vector3(x, (sill + top) * 0.5, -0.4), Vector2(float(o[1]) + 0.2, top - sill + 0.2), Vector3.BACK, SKY, true)
	kit.wall(Vector2(-HALF, DEPTH), Vector2(HALF, DEPTH), 0.0, TOP, CREAM)
	kit.wall(Vector2(-HALF, 0.0), Vector2(-HALF, DEPTH), 0.0, TOP, CREAM)
	kit.wall(Vector2(HALF, 0.0), Vector2(HALF, DEPTH), 0.0, TOP, CREAM)
	# Cloisons du hall : une porte vers chaque aile en bas ; en haut, l'aile
	# donne sur la galerie et sur le palier.
	for side: float in [-1.0, 1.0]:
		var x := side * HALL
		kit.wall(Vector2(x, 0.0), Vector2(x, DEPTH), 0.0, UPPER, CREAM, [[8.0, D.DOUBLE_DOOR, 3.0]])
		kit.wall(Vector2(x, 0.0), Vector2(x, DEPTH), UPPER, TOP - UPPER, CREAM, [D.door(8.0), D.door(23.0)])
	# Planchers de l'étage et plafonds.
	for side: float in [-1.0, 1.0]:
		var wing := Rect2(minf(side * HALL, side * HALF), 0.0, HALF - HALL, DEPTH)
		kit.slab(wing, UPPER, WOOD_LIGHT)
		var gallery := Rect2(minf(side * GALLERY, side * HALL), 0.0, HALL - GALLERY, FLIGHT_START)
		kit.slab(gallery, UPPER, MARBLE)
		kit.railing(Vector3(side * GALLERY, UPPER, 0.3), Vector3(side * GALLERY, UPPER, FLIGHT_START), BRASS, WOOD)
		kit.railing(Vector3(side * HALL, UPPER, FLIGHT_START), Vector3(side * GALLERY, UPPER, FLIGHT_START), BRASS, WOOD)
	kit.slab(Rect2(-HALL, FLIGHT_END, HALL * 2.0, DEPTH - FLIGHT_END), UPPER, CARPET)
	kit.railing(Vector3(-GALLERY, UPPER, FLIGHT_END), Vector3(GALLERY, UPPER, FLIGHT_END), BRASS, WOOD)
	kit.ceiling(Rect2(-HALF, 0.0, HALF * 2.0, DEPTH), TOP, CEILING_COLOR)
	# Plafonniers et lustres.
	for side: float in [-1.0, 1.0]:
		for z: float in [4.0, 12.0, 20.0]:
			kit.lamp(Vector2(side * 10.5, z), UPPER - 0.3)
			kit.lamp(Vector2(side * 10.5, z), TOP)
		kit.lamp(Vector2(side * 5.0, 8.0), TOP)
	kit.chandelier(Vector3(0.0, 6.6, 7.0), 1.4, BRASS)
	kit.chandelier(Vector3(0.0, 6.6, 18.0), 1.0, BRASS)


## Hall d'honneur : portiques, cordons, banque d'accueil, drapeaux, bustes.
func _hall(kit: InteriorKit) -> void:
	# Portiques détecteurs de métaux (on passe dedans).
	for x: float in [-1.4, 1.4]:
		for side: float in [-0.45, 0.45]:
			kit.box(Vector3(0.12, 2.2, 0.6), Vector3(x + side, 1.1, 3.0), Color(0.75, 0.76, 0.78), true)
		kit.box(Vector3(1.02, 0.18, 0.6), Vector3(x, 2.29, 3.0), Color(0.75, 0.76, 0.78))
		kit.lights.add_box(Vector3(0.16, 0.08, 0.1), Transform3D(Basis.IDENTITY, Vector3(x, 2.42, 2.72)), Color(0.2, 1.0, 0.3) * 1.5)
	# Cordons qui guident vers les portiques.
	for x: float in [-3.2, -2.4, 2.4, 3.2]:
		kit.box(Vector3(0.08, 0.95, 0.08), Vector3(x, 0.47, 3.0), BRASS)
	for x: float in [-2.8, 2.8]:
		kit.box(Vector3(0.8, 0.05, 0.05), Vector3(x, 0.85, 3.0), CARPET)
	# Banque d'accueil (deux guichets), vitres hygiaphone.
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * 2.2, 0.55, 10.4)
		kit.box(Vector3(3.0, 1.1, 0.7), c, WOOD, true)
		kit.box(Vector3(3.1, 0.06, 0.8), c + Vector3(0, 0.58, 0), MARBLE)
		kit.glass.add_box(Vector3(2.8, 0.8, 0.04), Transform3D(Basis.IDENTITY, c + Vector3(0, 1.05, 0.2)), Color(0.75, 0.85, 0.9))
		kit.box(Vector3(0.3, 0.25, 0.3), c + Vector3(side * 0.8, 0.72, 0.1), Color(0.2, 0.2, 0.22))
	kit.sign("ACCUEIL · INFORMATIONS", Vector3(0.0, 2.6, 10.6), 0.3, BRASS, Vector3.FORWARD)
	kit.sign("RECEPCIÓN · ATTENTE : 3 À 5 SEMAINES", Vector3(0.0, 2.25, 10.6), 0.14, CREAM, Vector3.FORWARD)
	# Drapeaux de Puerto Ghetto sur des hampes, bustes de maires.
	for side: float in [-1.0, 1.0]:
		var pole := Vector3(side * 4.8, 0.0, 14.0)
		kit.box(Vector3(0.08, 3.4, 0.08), pole + Vector3(0, 1.7, 0), BRASS)
		for i in 3:
			var c: Color = [GREEN, Color(0.97, 0.97, 0.95), Color(0.85, 0.15, 0.15)][i]
			kit.box(Vector3(0.04, 0.4, 1.4), pole + Vector3(0, 3.1 - i * 0.4, -0.75), c)
		var bust := Vector3(side * 5.2, 0.0, 6.0)
		kit.box(Vector3(0.6, 1.2, 0.6), bust + Vector3(0, 0.6, 0), MARBLE, true)
		kit.box(Vector3(0.36, 0.42, 0.3), bust + Vector3(0, 1.42, 0), Color(0.55, 0.45, 0.3))
		kit.box(Vector3(0.24, 0.3, 0.26), bust + Vector3(0, 1.8, 0), Color(0.55, 0.45, 0.3))
		# Bancs d'attente.
		kit.box(Vector3(0.5, 0.45, 2.4), Vector3(side * 5.3, 0.22, 9.0), WOOD, true)
	# Portrait géant du maire au fond, sous le palier.
	kit.painting(Vector3(0.0, 2.4, DEPTH - 0.2), Vector2(2.4, 3.0), Vector3.FORWARD, Color(0.35, 0.3, 0.45), BRASS)
	kit.sign("DON GONZALO PESCADO · MAIRE DEPUIS 1971 · RÉÉLU À 104 %", Vector3(0.0, 0.62, DEPTH - 0.35), 0.13, BRASS, Vector3.FORWARD)
	kit.sign("MAIRIE DE PUERTO GHETTO", Vector3(0.0, 7.6, 0.3), 0.5, BRASS, Vector3.BACK)


## Grand escalier double, tapis rouge.
func _stairs(kit: InteriorKit) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * (HALL - 1.0)
		kit.stairs(Vector3(x, 0.0, FLIGHT_START), Vector3(x, UPPER, FLIGHT_END), 1.8, CARPET, BRASS)
		# Limon côté hall (pas de chute) : un mur bas qui monte avec les marches.
		var inner := side * (HALL - 2.0)
		kit.wall(Vector2(inner, FLIGHT_START + 1.6), Vector2(inner, FLIGHT_END), 0.0, UPPER + 1.0, WOOD)
		kit.box(Vector3(0.5, 1.3, 0.5), Vector3(inner, 0.65, FLIGHT_START + 0.6), MARBLE, true)
		kit.box(Vector3(0.2, 0.5, 0.2), Vector3(inner, 1.5, FLIGHT_START + 0.6), BRASS)


## Archives et cadastre : rayonnages serrés, couloir étroit le long du hall.
func _archives(kit: InteriorKit) -> void:
	var colors: Array[Color] = [Color(0.6, 0.5, 0.3), Color(0.35, 0.4, 0.55), Color(0.55, 0.28, 0.22), PAPER]
	for i in 7:
		var z := 2.0 + i * 3.0
		var shelf := Vector3(-11.0, 1.3, z)
		kit.box(Vector3(6.4, 2.6, 0.7), shelf, Color(0.4, 0.42, 0.45), true)
		for k in 4:
			kit.box(Vector3(6.2, 0.36, 0.74), shelf + Vector3(0, -0.9 + k * 0.62, 0), colors[(i + k) % colors.size()])
	kit.box(Vector3(1.6, 0.8, 0.8), Vector3(-11.0, 0.4, 22.8), WOOD, true)
	kit.box(Vector3(0.5, 0.15, 0.4), Vector3(-11.0, 0.88, 22.8), PAPER)
	kit.sign("ARCHIVES · CADASTRE", Vector3(-5.8, 3.2, 8.0), 0.22, BRASS, Vector3.RIGHT)
	kit.sign("ARCHIVES · CADASTRE", Vector3(-6.2, 3.2, 8.0), 0.22, BRASS, Vector3.LEFT)
	kit.sign("SILENCE · LES DOSSIERS DORMENT", Vector3(-14.8, 3.0, 12.0), 0.2, CREAM, Vector3.RIGHT)


## Salle des mariages : rangées de chaises, table, arche fleurie.
func _weddings(kit: InteriorKit) -> void:
	for row in 5:
		for seat in 6:
			var x := 7.6 + seat * 1.15 + (0.6 if seat >= 3 else 0.0)
			if x > 14.2:
				continue
			var z := 6.0 + row * 2.0
			kit.box(Vector3(0.5, 0.45, 0.5), Vector3(x, 0.22, z), Color(0.95, 0.95, 0.93))
			kit.box(Vector3(0.5, 0.5, 0.08), Vector3(x, 0.7, z + 0.22), Color(0.95, 0.95, 0.93))
	kit.box(Vector3(4.0, 0.8, 1.0), Vector3(10.5, 0.4, 20.5), WOOD, true)
	kit.box(Vector3(4.1, 0.04, 1.1), Vector3(10.5, 0.82, 20.5), Color(0.97, 0.97, 0.95))
	# Arche de fleurs roses.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.25, 3.0, 0.25), Vector3(10.5 + side * 2.4, 1.5, 22.6), Color(1.0, 0.55, 0.75))
	kit.box(Vector3(5.0, 0.35, 0.3), Vector3(10.5, 3.1, 22.6), Color(1.0, 0.55, 0.75))
	kit.painting(Vector3(HALF - 0.2, 2.2, 12.0), Vector2(2.0, 1.4), Vector3.LEFT, Color(0.95, 0.5, 0.6), BRASS)
	kit.sign("SALLE DES MARIAGES", Vector3(5.8, 3.2, 8.0), 0.22, BRASS, Vector3.LEFT)
	kit.sign("SALLE DES MARIAGES", Vector3(6.2, 3.2, 8.0), 0.22, BRASS, Vector3.RIGHT)
	kit.sign("DIVORCES : SORTIE ARRIÈRE", Vector3(10.5, 3.0, DEPTH - 0.2), 0.18, CREAM, Vector3.FORWARD)


## Secrétariat : bureaux, machines à écrire, classeurs.
func _secretariat(kit: InteriorKit) -> void:
	for row in 3:
		for col in 2:
			var c := Vector3(-12.0 + col * 3.0, UPPER, 6.0 + row * 5.2)
			kit.box(Vector3(1.6, 0.75, 0.8), c + Vector3(0, 0.37, 0), WOOD_LIGHT, true)
			kit.box(Vector3(0.45, 0.16, 0.35), c + Vector3(0, 0.83, 0), Color(0.3, 0.32, 0.3))
			kit.box(Vector3(0.6, 0.3, 0.05), c + Vector3(0.45, 0.9, 0.25), PAPER)
	for z: float in [1.5, 3.0, 20.0, 21.5]:
		kit.box(Vector3(0.6, 1.4, 1.2), Vector3(-HALF + 0.5, UPPER + 0.7, z), Color(0.5, 0.52, 0.48), true)
	kit.box(Vector3(0.9, 1.6, 0.6), Vector3(-7.0, UPPER + 0.8, 1.0), Color(0.2, 0.4, 0.75), true)
	kit.sign("CAFÉ : 1 $ · FERMÉ", Vector3(-7.0, UPPER + 1.8, 1.32), 0.12, CREAM, Vector3.BACK)
	kit.sign("SECRÉTARIAT", Vector3(-5.8, UPPER + 2.6, 23.0), 0.2, BRASS, Vector3.RIGHT)


## Bureau du maire (coin avant est) et son antichambre.
func _mayor(kit: InteriorKit) -> void:
	var D := InteriorKit
	kit.wall(Vector2(HALL, FLIGHT_START), Vector2(HALF, FLIGHT_START), UPPER, TOP - UPPER, CREAM, [D.door(4.5, D.DOUBLE_DOOR)])
	kit.box(Vector3(HALF - HALL - 0.4, 0.02, FLIGHT_START - 0.4), Vector3((HALL + HALF) * 0.5, UPPER + 0.01, FLIGHT_START * 0.5), CARPET)
	# Grand bureau, fauteuil, drapeaux, globe, bar.
	var desk := Vector3(10.5, UPPER, 5.0)
	kit.box(Vector3(3.2, 0.8, 1.4), desk + Vector3(0, 0.4, 0), WOOD, true)
	kit.box(Vector3(3.3, 0.05, 1.5), desk + Vector3(0, 0.82, 0), Color(0.1, 0.3, 0.2))
	kit.box(Vector3(0.9, 1.4, 0.8), desk + Vector3(0, 0.7, -1.4), Color(0.35, 0.06, 0.08), true)
	kit.box(Vector3(0.3, 0.2, 0.2), desk + Vector3(-1.1, 0.95, 0.3), BRASS)
	for side: float in [-1.0, 1.0]:
		var pole := desk + Vector3(side * 2.2, 0.0, -1.8)
		kit.box(Vector3(0.07, 2.6, 0.07), pole + Vector3(0, 1.3, 0), BRASS)
		kit.box(Vector3(0.9, 0.6, 0.03), pole + Vector3(0.45 * side, 2.2, 0), GREEN if side < 0 else Color(0.85, 0.15, 0.15))
	kit.box(Vector3(0.5, 1.0, 1.6), Vector3(HALF - 0.6, UPPER + 0.5, 12.5), WOOD, true)
	for i in 4:
		kit.box(Vector3(0.1, 0.32, 0.1), Vector3(HALF - 0.6, UPPER + 1.16, 11.9 + i * 0.35), [Color(0.6, 0.35, 0.1), Color(0.2, 0.5, 0.2), Color(0.8, 0.75, 0.6), Color(0.5, 0.1, 0.1)][i])
	# Le portrait qui cache le coffre (côté est).
	kit.painting(Vector3(HALF - 0.18, UPPER + 1.7, 7.5), Vector2(1.4, 1.8), Vector3.LEFT, Color(0.9, 0.7, 0.35), BRASS)
	kit.sign("MAIRE", desk + Vector3(0, 0.9, 0.76), 0.12, BRASS, Vector3.BACK)
	# Antichambre : canapé, plantes, huissier.
	kit.box(Vector3(2.6, 0.5, 0.9), Vector3(10.5, UPPER + 0.25, 23.2), Color(0.35, 0.06, 0.08), true)
	kit.box(Vector3(2.6, 0.6, 0.25), Vector3(10.5, UPPER + 0.75, 23.6), Color(0.35, 0.06, 0.08))
	for x: float in [7.2, 14.0]:
		kit.box(Vector3(0.6, 0.6, 0.6), Vector3(x, UPPER + 0.3, 16.0), Color(0.55, 0.3, 0.2), true)
		kit.box(Vector3(0.9, 1.0, 0.9), Vector3(x, UPPER + 1.1, 16.0), Color(0.2, 0.55, 0.25))
	kit.sign("CABINET DU MAIRE · SUR RENDEZ-VOUS (JAMAIS)", Vector3(10.5, UPPER + 2.6, FLIGHT_START + 0.2), 0.14, BRASS, Vector3.BACK)
