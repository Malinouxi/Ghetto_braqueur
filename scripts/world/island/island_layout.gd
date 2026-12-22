class_name IslandLayout
extends RefCounted
## Plan de Puerto Ghetto, dessiné à la main : côte, quartiers, routes, lieux.
##
## Coordonnées en mètres dans le plan horizontal : x vers l'est, z vers le sud
## (le nord est donc vers les z négatifs, comme l'axe « avant » de Godot).
## Tout le reste (relief, bâtiments, voitures garées, palmiers, radar) en est
## déduit par IslandGenerator. Pour modifier l'île, on modifie ce fichier.
##
##                               N ↑
##        AÉRODROME          VOLCAN ET JUNGLE
##        PORT    GHETTO    PALMIERS    LES HAUTS
##                     CENTRE-VILLE   GOLF   MARINA
##               GRANDE PLAGE                      ◊ îlot

## Taille d'une maille de la grille du terrain (m).
const CELL := 8.0
## Coin nord-ouest de la grille et nombre de mailles (multiples de CHUNK_CELLS).
const GRID_ORIGIN := Vector2(-1600.0, -1400.0)
const GRID_CELLS := Vector2i(448, 352)
## Le terrain est découpé en morceaux de 32 × 32 mailles (256 m).
const CHUNK_CELLS := 32
const SEED := 1980

## Contour de l'île principale (sens horaire vu de dessus), avec la baie du
## port à l'ouest et le bassin de la marina au sud-est.
## (Tableau non typé de tableaux de Vector2, converti à l'usage par
## `coast_polygons()` : en Godot 4.7, une constante Array[PackedVector2Array]
## écrite avec des tableaux littéraux se relit remplie de zéros.)
const COAST := [
	[
		Vector2(-1300, -1000), Vector2(-1100, -1090), Vector2(-800, -1110), Vector2(-560, -1098),
		# Côte sauvage du nord et de l'est (jalon « Relief ») : des caps et des
		# calanques, les falaises de `Relief`. D'ouest en est :
		Vector2(-475, -1118), Vector2(-430, -1160), Vector2(-388, -1156), Vector2(-366, -1100),
		Vector2(-346, -1052), Vector2(-338, -1004), Vector2(-315, -994), Vector2(-294, -1008), Vector2(-290, -1060),
		Vector2(-304, -1108), Vector2(-268, -1160), Vector2(-214, -1172), Vector2(-182, -1134),
		# La calanque du pont : l'eau passe sous la corniche.
		Vector2(-150, -1112), Vector2(-140, -1040), Vector2(-150, -968), Vector2(-142, -910), Vector2(-124, -898),
		Vector2(-106, -914), Vector2(-104, -968), Vector2(-96, -1040), Vector2(-84, -1108),
		Vector2(-52, -1156), Vector2(10, -1172), Vector2(62, -1146), Vector2(84, -1102),
		# Le cap de la grotte : son entaille est couverte par CoastBuilder.
		Vector2(132, -1118), Vector2(186, -1146), Vector2(186, -1070), Vector2(214, -1070), Vector2(214, -1146),
		Vector2(262, -1150), Vector2(296, -1116), Vector2(338, -1084), Vector2(368, -1018),
		Vector2(388, -982), Vector2(418, -988), Vector2(424, -1052), Vector2(446, -1108),
		Vector2(492, -1148), Vector2(558, -1160), Vector2(592, -1116), Vector2(604, -1056),
		Vector2(628, -1014), Vector2(662, -990), Vector2(700, -998), Vector2(718, -1046),
		Vector2(762, -1062), Vector2(822, -1040), Vector2(842, -986), Vector2(846, -920),
		Vector2(836, -866), Vector2(850, -824), Vector2(884, -828), Vector2(906, -878), Vector2(940, -930),
		Vector2(1002, -944), Vector2(1048, -900), Vector2(1044, -838), Vector2(1008, -776),
		Vector2(986, -722), Vector2(1000, -682), Vector2(1034, -684), Vector2(1076, -738),
		Vector2(1136, -768), Vector2(1188, -738), Vector2(1200, -680), Vector2(1178, -604),
		Vector2(1164, -540), Vector2(1180, -500), Vector2(1214, -506), Vector2(1250, -548),
		Vector2(1308, -536), Vector2(1346, -480), Vector2(1342, -400), Vector2(1298, -336),
		Vector2(1262, -270), Vector2(1270, -226), Vector2(1302, -218), Vector2(1334, -246),
		Vector2(1362, -204), Vector2(1364, -140), Vector2(1340, -70), Vector2(1310, -10),
		Vector2(1278, 40), Vector2(1280, 82), Vector2(1322, 104), Vector2(1350, 140), Vector2(1346, 205),
		Vector2(1312, 262), Vector2(1290, 330), Vector2(1260, 400),
		# Bassin de la marina (entrée à l'est, entre deux jetées).
		# (Le mur ouest du bassin passe sous la dalle du quai, à 4 m du bord de
		# l'esplanade, et dépasse ses deux bouts : la grille de 8 m reste à terre.)
		Vector2(1200, 470), Vector2(1100, 440), Vector2(950, 430), Vector2(884, 474),
		Vector2(884, 566), Vector2(950, 610), Vector2(1150, 620), Vector2(1210, 560),
		Vector2(1260, 640), Vector2(1150, 760), Vector2(900, 850), Vector2(600, 900),
		Vector2(300, 930), Vector2(-100, 940), Vector2(-500, 910), Vector2(-850, 830),
		Vector2(-1050, 720), Vector2(-1200, 520), Vector2(-1260, 320),
		# Baie du port, ouverte vers l'ouest.
		Vector2(-1270, 100), Vector2(-1080, 90), Vector2(-1050, 0), Vector2(-1050, -200),
		Vector2(-1080, -290), Vector2(-1270, -280),
		Vector2(-1320, -500), Vector2(-1320, -760),
	],
	# L'îlot des contrebandiers, au large du sud-est, avec sa crique à l'ouest
	# (J7 : le ponton y part du fond, cap à l'ouest).
	[
		Vector2(1840, 1120), Vector2(1800, 1210), Vector2(1700, 1260), Vector2(1590, 1230),
		Vector2(1584, 1214), Vector2(1630, 1208), Vector2(1646, 1182), Vector2(1634, 1150),
		Vector2(1568, 1140),
		Vector2(1560, 1120), Vector2(1600, 1020), Vector2(1700, 980), Vector2(1800, 1030),
	],
]

## Quartiers, peints dans l'ordre (le dernier l'emporte). Ce qui n'est couvert
## par aucun polygone est la « campagne ». Les polygones débordent sur la mer
## pour que l'altitude du quartier aille jusqu'au rivage.
const ZONE_DEFAULT := &"campagne"
const ZONES: Array[Dictionary] = [
	{"id": &"volcan", "polygon": [Vector2(-480, -1400), Vector2(1100, -1400), Vector2(1500, -800),
		Vector2(1150, -560), Vector2(700, -420), Vector2(-150, -400), Vector2(-480, -640)]},
	{"id": &"aerodrome", "polygon": [Vector2(-1600, -1400), Vector2(-480, -1400), Vector2(-480, -760), Vector2(-1600, -760)]},
	{"id": &"port", "polygon": [Vector2(-1600, -760), Vector2(-860, -760), Vector2(-860, 140), Vector2(-1600, 140)]},
	{"id": &"ghetto", "polygon": [Vector2(-860, -420), Vector2(-390, -420), Vector2(-390, 210), Vector2(-480, 210),
		Vector2(-480, 650), Vector2(-1600, 650), Vector2(-1600, 140), Vector2(-860, 140)]},
	{"id": &"moyen", "polygon": [Vector2(-390, -420), Vector2(430, -420), Vector2(430, 210), Vector2(-390, 210)]},
	{"id": &"centre", "polygon": [Vector2(-480, 210), Vector2(430, 210), Vector2(430, 650), Vector2(-480, 650)]},
	{"id": &"plage", "polygon": [Vector2(-1600, 650), Vector2(760, 650), Vector2(760, 1450), Vector2(-1600, 1450)]},
	{"id": &"riche", "polygon": [Vector2(430, -420), Vector2(700, -420), Vector2(1150, -560), Vector2(1600, -560),
		Vector2(1600, 330), Vector2(800, 330), Vector2(800, 210), Vector2(430, 210)]},
	{"id": &"golf", "polygon": [Vector2(430, 210), Vector2(800, 210), Vector2(800, 650), Vector2(430, 650)]},
	{"id": &"marina", "polygon": [Vector2(800, 330), Vector2(1600, 330), Vector2(1600, 950), Vector2(760, 950),
		Vector2(760, 650), Vector2(800, 650)]},
	{"id": &"ilot", "polygon": [Vector2(1500, 950), Vector2(1950, 950), Vector2(1950, 1400), Vector2(1500, 1400)]},
]

## Le volcan : cône avec un cratère, au centre-nord de l'île.
const VOLCANO_CENTER := Vector2(250, -760)
const VOLCANO_RADIUS := 400.0
const VOLCANO_HEIGHT := 160.0
const CRATER_RADIUS := 70.0
const CRATER_DEPTH := 30.0

## Tout-terrain (J6), habillé par Wilds. La carrière : une cuvette boueuse
## dans la brousse, à l'écart de la Piste de la Brousse.
const QUARRY_CENTER := Vector2(-620, -680)
const QUARRY_RADIUS := 50.0
const QUARRY_DEPTH := 7.0
## La cascade, sur le flanc est du volcan (visible de la Piste de la Jungle),
## et la cabane cachée de l'ermite, dans la jungle près d'une crique au nord-est.
const WATERFALL_AT := Vector2(520, -690)
const CABIN_AT := Vector2(650, -950)
## Rallye du Volcan : tronçons de piste parcourus dans l'ordre (de, vers).
## Départ au pied de la Piste du Volcan, montée jusqu'au carrefour de la
## jungle, descente dans la jungle, arrivée par la Piste des Hauts.
const RALLY_ROUTE := [[&"m_n2", &"v_1"], [&"v_1", &"v_2"], [&"v_2", &"v_3"], [&"v_3", &"j_1"], [&"j_1", &"m_n4"]]
## Le départ est à cette distance du début du premier tronçon, l'arrivée à
## celle-ci de la fin du dernier (m).
const RALLY_TRIM := Vector2(140.0, 60.0)

## Port (J6) : quai droit sur la rive est de la baie (bord à x = PORT_QUAY_X),
## du nord au sud (PORT_QUAY_Z), terre-plein de PORT_APRON m de large derrière,
## aplani à PORT_LEVEL. Le cargo est amarré le long du quai.
const PORT_QUAY_X := -1050.0
const PORT_QUAY_Z := Vector2(-198.0, -8.0)
const PORT_APRON := 54.0
const PORT_LEVEL := 2.6
## Aérodrome : aire des avions au sud de la piste (x, z du coin nord-ouest, taille).
const AIRFIELD_APRON := Rect2(-1095.0, -938.0, 115.0, 52.0)
## Plage (J6) : promenade de bois le long du Boulevard du Front de Mer, côté
## mer, à PROMENADE_OFFSET m de son axe (derrière les immeubles), de x =
## PROMENADE_X.x à PROMENADE_X.y.
const PROMENADE_ROAD := "Boulevard du Front de Mer"
const PROMENADE_OFFSET := 57.0
const PROMENADE_X := Vector2(-760.0, 690.0)
## Marina (J6) : quai droit sur la rive ouest du bassin (bord à x =
## MARINA_QUAY_X, de MARINA_QUAY_Z.x à .y), esplanade aplanie à MARINA_LEVEL
## depuis MARINA_FROM_X ; les pontons partent du quai vers l'est. Le yacht du
## parrain, La Dolce Mafia, mouille au large de l'entrée du bassin.
const MARINA_QUAY_X := 880.0
const MARINA_QUAY_Z := Vector2(482.0, 558.0)
const MARINA_FROM_X := 842.0
const MARINA_LEVEL := 3.0
const MAFIA_YACHT_AT := Vector2(1420.0, 520.0)
## L'Îlot des Contrebandiers (J7, Islet) : colline du phare (centre, rayon,
## hauteur, rayon du plateau du sommet), fond de la crique (le ponton en part
## vers l'ouest).
const ISLET_HILL := Vector2(1745.0, 1095.0)
const ISLET_HILL_RADIUS := 85.0
const ISLET_HILL_HEIGHT := 20.0
const ISLET_HILL_TOP := 10.0
const ISLET_COVE := Vector2(1640.0, 1180.0)
## Boucle des bateaux au large (J7, SeaTraffic) : à plus de 120 m des côtes,
## à 90 m de La Dolce Mafia et à 330 m de l'Îlot (x, z ; lissée en jeu).
const SEA_ROUTE: Array[Vector2] = [
	Vector2(1600, -80), Vector2(1590, 130), Vector2(1560, 340), Vector2(1510, 550), Vector2(1420, 740),
	Vector2(1290, 900), Vector2(1110, 1010), Vector2(910, 1090), Vector2(720, 1140), Vector2(530, 1170),
	Vector2(350, 1190), Vector2(170, 1210), Vector2(0, 1210), Vector2(-170, 1210), Vector2(-350, 1190),
	Vector2(-520, 1160), Vector2(-710, 1120), Vector2(-890, 1060), Vector2(-1070, 980), Vector2(-1240, 860),
	Vector2(-1360, 710), Vector2(-1430, 520), Vector2(-1440, 320), Vector2(-1400, 120), Vector2(-1380, -80),
	Vector2(-1420, -290), Vector2(-1490, -510), Vector2(-1530, -730), Vector2(-1500, -950), Vector2(-1380, -1130),
	Vector2(-1190, -1250), Vector2(-970, -1310), Vector2(-750, -1330), Vector2(-540, -1330), Vector2(-350, -1330),
	Vector2(-170, -1330), Vector2(0, -1330), Vector2(170, -1330), Vector2(340, -1330), Vector2(520, -1310),
	Vector2(690, -1260), Vector2(860, -1190), Vector2(1030, -1100), Vector2(1180, -980), Vector2(1320, -840),
	Vector2(1430, -670), Vector2(1520, -480), Vector2(1570, -280),
]

## Courses de rue la nuit (Bitume 6/6, StreetRace) : départ, points de
## passage et arrivée (x, z ; recalés sur la route la plus proche, le parcours
## suit les rues entre eux), mise, niveau des rivaux (0 à 2).
const STREET_RACES: Array[Dictionary] = [
	{"name": "Carrera del Ghetto", "start": Vector2(-720, 280), "via": [Vector2(-560, 160)],
		"finish": Vector2(-50, 420), "bet": 100, "level": 0},
	{"name": "Carrera del Puerto", "start": Vector2(-930, -60), "via": [Vector2(-560, 160)],
		"finish": Vector2(-50, -100), "bet": 500, "level": 1},
	{"name": "Carrera del Malecón", "start": Vector2(-150, 783), "via": [],
		"finish": Vector2(816, 420), "bet": 2000, "level": 2},
]

## Tour de l'île en bateau (J7, BoatRace) : portes à une centaine de mètres
## des côtes (la baie du port et le bassin de la marina coupés), dans le sens
## inverse des aiguilles d'une montre vu de dessus ; la première est le départ
## et l'arrivée, à la sortie de la marina (x, z).
const BOAT_RACE: Array[Vector2] = [
	Vector2(1344, 586), Vector2(1237, 810), Vector2(997, 920), Vector2(738, 978), Vector2(475, 1012),
	Vector2(210, 1032), Vector2(-56, 1038), Vector2(-322, 1023), Vector2(-585, 992), Vector2(-844, 933),
	Vector2(-1082, 815), Vector2(-1253, 614), Vector2(-1348, 367), Vector2(-1368, 103), Vector2(-1369, -163),
	Vector2(-1405, -426), Vector2(-1419, -690), Vector2(-1403, -956), Vector2(-1237, -1137), Vector2(-981, -1197),
	Vector2(-716, -1203), Vector2(-450, -1184), Vector2(-186, -1245), Vector2(78, -1255), Vector2(341, -1245),
	Vector2(601, -1235), Vector2(846, -1130), Vector2(1068, -1000), Vector2(1240, -810), Vector2(1395, -600),
	Vector2(1437, -430), Vector2(1450, -192), Vector2(1440, 73), Vector2(1388, 333),
]

## Circuit des Anneaux (J7, AirRace) : départ au bout ouest de la piste,
## puis les anneaux dans l'ordre (x, hauteur au-dessus du plus haut du sol et
## des toits dessous, z) : côte nord, Les Hauts, golf, marina, au ras de la
## Grande Plage, côte ouest, au nord de la piste pour finir (pas dessus : on
## ne la voit pas en premier au départ).
const AIR_RACE_START := Vector2(-1150, -960)
const AIR_RACE: Array[Vector3] = [
	Vector3(-380, 16, -1000), Vector3(-20, 30, -1060), Vector3(450, 30, -1120), Vector3(1000, 30, -760),
	Vector3(1150, 30, -250), Vector3(860, 30, -85), Vector3(640, 25, 292), Vector3(980, 30, 520),
	Vector3(600, 20, 1000), Vector3(150, 15, 860), Vector3(-400, 15, 860), Vector3(-850, 25, 650),
	Vector3(-1150, 30, 300), Vector3(-1300, 30, -90), Vector3(-1350, 30, -600), Vector3(-1050, 20, -1050),
]

## Tremplins flottants (J7, SeaJumps) : [x, z, cap en degrés (0 : vers −Z,
## 90 : vers +X)], là où l'eau est assez profonde devant et derrière : trois
## devant la Grande Plage, un dans la crique de l'Îlot, un sur la côte nord, un
## sur la côte est. (Tableau non typé : voir COAST.)
const SEA_JUMPS := [
	[-680.0, 918.0, 90.0], [-150.0, 970.0, 90.0], [330.0, 975.0, -90.0],
	[1520.0, 1175.0, 0.0], [-600.0, -1140.0, -90.0], [1425.0, -80.0, 180.0],
]

## Types de routes : demi-largeur (m), surface, lissage du profil (m), marquage.
const ROAD_TYPES := {
	&"avenue": {"half_width": 6.5, "surface": Surfaces.Type.ASPHALT, "smooth": 120.0, "lines": 2, "buildings": true},
	&"route": {"half_width": 5.0, "surface": Surfaces.Type.ASPHALT, "smooth": 150.0, "lines": 1, "buildings": true},
	&"rue": {"half_width": 4.5, "surface": Surfaces.Type.ASPHALT, "smooth": 80.0, "lines": 1, "buildings": true},
	&"piste": {"half_width": 3.0, "surface": Surfaces.Type.DIRT, "smooth": 70.0, "lines": 0, "buildings": false},
	&"piste_avion": {"half_width": 15.0, "surface": Surfaces.Type.CONCRETE, "smooth": 200.0, "lines": 1, "buildings": false},
	# Jalon « Monde » : deux fois deux voies, en grande partie sur un viaduc.
	&"voie_rapide": {"half_width": 6.5, "surface": Surfaces.Type.ASPHALT, "smooth": 120.0, "lines": 2, "buildings": false},
}

## Ronds-points (jalon « Monde ») : nœud → rayon extérieur de l'anneau (m).
## Deux croisements de l'Avenida Central (Palmiers, Les Hauts) et le bas du
## Boulevard du Volcan sur le Front de Mer (loin des bâtiments publics).
const ROUNDABOUTS := {&"m_a4": 15.0, &"r_a1": 15.0, &"plage_2": 15.0}
## Largeur de l'anneau autour de l'îlot central (m).
const RING_WIDTH := 7.5
## Voie rapide surélevée (jalon « Monde ») : hauteur libre sous le tablier au
## croisement d'une autre route (m), pente des rampes, longueur du tablier de
## part et d'autre d'un croisement (m).
const VIADUCT_CLEARANCE := 6.5
const VIADUCT_GRADE := 0.075
const VIADUCT_PLATEAU := 70.0

## Carrefours et points de passage des routes.
const NODES := {
	# Route de la corniche (tour de l'île).
	&"port_n": Vector2(-1050, -640), &"port_c": Vector2(-930, -320), &"port_m": Vector2(-930, -150),
	&"port_50": Vector2(-930, 50), &"port_s": Vector2(-930, 250), &"ghetto_sw": Vector2(-1020, 430),
	&"plage_w": Vector2(-780, 700), &"plage_g": Vector2(-560, 740), &"plage_1": Vector2(-350, 770),
	&"plage_2": Vector2(-50, 790), &"plage_3": Vector2(250, 790), &"plage_4": Vector2(580, 770),
	&"marina_w": Vector2(790, 660), &"marina_n": Vector2(820, 380), &"riche_se": Vector2(1150, 300),
	&"riche_e": Vector2(1200, 0), &"riche_ne": Vector2(1120, -330), &"jungle_e": Vector2(900, -620),
	&"volcan_ne": Vector2(580, -900), &"cap_n": Vector2(150, -1000), &"aero_e": Vector2(-450, -930),
	&"aero_s": Vector2(-800, -800),
	# Aérodrome.
	&"rw_w": Vector2(-1180, -960), &"rw_m": Vector2(-800, -960), &"rw_e": Vector2(-620, -960),
	# Avenida Central, d'ouest en est.
	&"g_a1": Vector2(-750, -150), &"g_a2": Vector2(-560, -150), &"m_a0": Vector2(-380, -150),
	&"m_a1": Vector2(-200, -150), &"m_a2": Vector2(-50, -150), &"m_a3": Vector2(100, -150),
	&"m_a4": Vector2(350, -150), &"r_a1": Vector2(600, -120), &"r_a2": Vector2(900, -80),
	# Ghetto et quartier des Palmiers.
	&"g_n1": Vector2(-750, -300), &"g_n2": Vector2(-560, -300), &"m_n0": Vector2(-380, -300),
	&"m_n1": Vector2(-200, -300), &"m_n2": Vector2(-50, -300), &"m_n3": Vector2(100, -300), &"m_n4": Vector2(350, -300),
	&"g_c1": Vector2(-750, 50), &"g_c2": Vector2(-560, 50), &"m_c0": Vector2(-380, 50), &"m_c1": Vector2(-200, 50),
	&"m_c2": Vector2(-50, 50), &"m_c3": Vector2(100, 50), &"m_c4": Vector2(350, 50),
	&"g_s1": Vector2(-750, 280), &"g_s2": Vector2(-560, 280),
	&"g_t1": Vector2(-750, 450), &"g_t2": Vector2(-560, 450),
	# Centre-ville (grille).
	&"d_00": Vector2(-350, 280), &"d_10": Vector2(-200, 280), &"d_20": Vector2(-50, 280), &"d_30": Vector2(100, 280), &"d_40": Vector2(250, 280),
	&"d_01": Vector2(-350, 420), &"d_11": Vector2(-200, 420), &"d_21": Vector2(-50, 420), &"d_31": Vector2(100, 420), &"d_41": Vector2(250, 420),
	&"d_02": Vector2(-350, 560), &"d_12": Vector2(-200, 560), &"d_22": Vector2(-50, 560), &"d_32": Vector2(100, 560), &"d_42": Vector2(250, 560),
	# Golf et Les Hauts.
	&"golf_w": Vector2(450, 300), &"golf_c": Vector2(680, 290), &"r_c1": Vector2(560, 150),
	&"r_n1": Vector2(650, -350), &"r_n2": Vector2(900, -400), &"r_s1": Vector2(950, 150),
	&"r_v1": Vector2(1050, -180), &"r_v2": Vector2(1100, 130),
	# Volcan et jungle.
	&"v_s": Vector2(-50, -430), &"v_1": Vector2(-120, -650), &"v_2": Vector2(30, -880),
	&"v_3": Vector2(300, -930), &"v_4": Vector2(430, -760), &"v_5": Vector2(340, -600),
	&"v_top": Vector2(190, -660), &"j_1": Vector2(700, -600), &"j_2": Vector2(560, -780), &"j_s": Vector2(450, -470),
	&"j_w0": Vector2(-700, -560), &"j_w1": Vector2(-300, -720),
	# Port (J6) : impasse le long du terre-plein du quai.
	&"q_1": Vector2(-990, -150), &"q_2": Vector2(-990, -40),
	# Marina (J6) : la rue qui descend de la corniche au quai des yachts.
	&"mq_1": Vector2(846, 430), &"mq_2": Vector2(853, 474), &"mq_3": Vector2(853, 564),
	# Voie rapide (jalon « Monde ») : à travers Les Hauts, du bout de la Calle
	# de las Palmas à la Corniche du nord-est, par-dessus l'Avenida Central.
	&"vr_1": Vector2(720, 90), &"vr_2": Vector2(860, -160), &"vr_3": Vector2(1040, -255),
	# Rues du jalon « Rues » : elles coupent en deux les grands pâtés du ghetto
	# et des Palmiers (de 200 m de côté à une centaine). Calle de la Siesta
	# (z = −20) d'ouest en est.
	&"s_0": Vector2(-750, -20), &"x_m": Vector2(-655, -20), &"s_2": Vector2(-560, -20),
	&"s_3": Vector2(-380, -20), &"p1_m": Vector2(-290, -20), &"s_5": Vector2(-200, -20),
	&"p2_m": Vector2(-125, -20), &"s_7": Vector2(-50, -20), &"p3_m": Vector2(25, -20),
	&"s_9": Vector2(100, -20), &"p4_m": Vector2(225, -20), &"s_11": Vector2(350, -20),
	# Calle del Tiburón (x = −655), du nord au sud du ghetto.
	&"x_d": Vector2(-655, -300), &"x_a": Vector2(-655, -150), &"x_c": Vector2(-655, 50),
	&"x_h": Vector2(-655, 165), &"x_s": Vector2(-655, 280), &"x_e": Vector2(-655, 365),
	&"x_t": Vector2(-655, 450),
	# Pasaje de la Sardina (z = 165) et Calle de los Mangos (z = 365).
	&"h_0": Vector2(-750, 165), &"t_0": Vector2(-750, 365), &"t_2": Vector2(-560, 365),
	# Rues des Palmiers, de la Rue des Docks à la Calle de las Palmas (la
	# Calle de la Guayaba jusqu'au Paseo de la Iglesia).
	&"p1_n": Vector2(-290, -300), &"p1_a": Vector2(-290, -150), &"p1_c": Vector2(-290, 50),
	&"p2_n": Vector2(-125, -300), &"p2_a": Vector2(-125, -150), &"p2_c": Vector2(-125, 50),
	&"p3_n": Vector2(25, -300), &"p3_a": Vector2(25, -150), &"p3_c": Vector2(25, 50),
	&"p4_n": Vector2(225, -300), &"p4_a": Vector2(225, -150), &"p4_c": Vector2(225, 50),
	# Calle del Gallo (x = −470), de la Rue des Docks à la Rue de la Laverie
	# (c_3 sur sa ligne droite de g_t2 à d_01) : le pâté de la planque coupé
	# en deux, à l'écart de sa porte et du garage de Fredo.
	&"c_n": Vector2(-470, -300), &"c_a": Vector2(-470, -150), &"c_m": Vector2(-470, -20),
	&"c_0": Vector2(-470, 50), &"c_1": Vector2(-470, 165), &"c_2": Vector2(-470, 280),
	&"c_3": Vector2(-470, 450.0 - 30.0 * 90.0 / 210.0),
	# Paseo de la Iglesia (z = 165), entre les Palmiers et le centre-ville.
	&"b_0": Vector2(-365, 165), &"b_2": Vector2(-200, 165), &"b_3": Vector2(-50, 165),
	&"b_4": Vector2(100, 165), &"p4_b": Vector2(225, 165), &"b_5": Vector2(300, 165),
	# Calle del Sol (z ≈ 575), du bas du ghetto à la Rue de la Banque.
	&"f_0": Vector2(-765, 575), &"f_1": Vector2(-560, 575),
	# Jalon « Relief » : la montée en lacets du mirador, dans la boucle du Chemin
	# des Villas (hm_0 sur sa ligne droite), et les pistes des caps (cw_0, ce_0
	# et cn_0 sur des lignes droites de la corniche).
	&"hm_0": Vector2(625, -235), &"hm_1": Vector2(690, -222), &"hm_2": Vector2(748, -196), &"hm_3": Vector2(752, -238),
	&"hm_4": Vector2(692, -272), &"hm_5": Vector2(700, -316), &"hm_6": Vector2(768, -304), &"hm_7": Vector2(808, -268),
	&"cw_0": Vector2(-225, -930.0 - 70.0 * 225.0 / 600.0), &"cw_1": Vector2(-232, -1020), &"cw_2": Vector2(-222, -1110),
	&"cn_0": Vector2(1010, -475), &"cn_1": Vector2(1090, -570), &"cn_2": Vector2(1128, -680),
	&"ce_0": Vector2(1160, -165), &"ce_1": Vector2(1230, -158), &"ce_2": Vector2(1312, -165),
}

const ROADS: Array[Dictionary] = [
	{"name": "Route de la Corniche", "type": &"route", "nodes": [
		&"port_n", &"port_c", &"port_m", &"port_50", &"port_s", &"ghetto_sw", &"plage_w"]},
	{"name": "Boulevard du Front de Mer", "type": &"avenue", "nodes": [
		&"plage_w", &"plage_g", &"plage_1", &"plage_2", &"plage_3", &"plage_4", &"marina_w"]},
	{"name": "Route de la Corniche", "type": &"route", "nodes": [
		&"marina_w", &"marina_n", &"riche_se", &"riche_e", &"ce_0", &"riche_ne", &"cn_0", &"jungle_e", &"volcan_ne",
		&"cap_n", &"cw_0", &"aero_e", &"aero_s", &"port_n"]},
	{"name": "Piste d'envol", "type": &"piste_avion", "nodes": [&"rw_w", &"rw_m", &"rw_e"]},
	{"name": "Chemin de l'Aérodrome", "type": &"rue", "nodes": [&"aero_s", &"rw_m"]},
	{"name": "Avenida Central", "type": &"avenue", "nodes": [
		&"port_m", &"g_a1", &"x_a", &"g_a2", &"c_a", &"m_a0", &"p1_a", &"m_a1", &"p2_a", &"m_a2", &"p3_a", &"m_a3", &"p4_a", &"m_a4", &"r_a1", &"r_a2", &"riche_e"]},
	{"name": "Rue des Docks", "type": &"rue", "nodes": [
		&"port_c", &"g_n1", &"x_d", &"g_n2", &"c_n", &"m_n0", &"p1_n", &"m_n1", &"p2_n", &"m_n2", &"p3_n", &"m_n3", &"p4_n", &"m_n4"]},
	{"name": "Calle de las Palmas", "type": &"rue", "nodes": [
		&"port_50", &"g_c1", &"x_c", &"g_c2", &"c_0", &"m_c0", &"p1_c", &"m_c1", &"p2_c", &"m_c2", &"p3_c", &"m_c3", &"p4_c", &"m_c4", &"r_c1"]},
	{"name": "Avenue du Flamant Rose", "type": &"avenue", "nodes": [
		&"port_s", &"g_s1", &"x_s", &"g_s2", &"c_2", &"d_00", &"d_10", &"d_20", &"d_30", &"d_40", &"golf_w", &"golf_c"]},
	{"name": "Rue de la Laverie", "type": &"rue", "nodes": [
		&"ghetto_sw", &"g_t1", &"x_t", &"g_t2", &"c_3", &"d_01", &"d_11", &"d_21", &"d_31", &"d_41"]},
	{"name": "Rue de la Banque", "type": &"rue", "nodes": [&"d_02", &"d_12", &"d_22", &"d_32", &"d_42"]},
	{"name": "Rue du Garage", "type": &"rue", "nodes": [&"g_n1", &"g_a1", &"s_0", &"g_c1", &"h_0", &"g_s1", &"t_0", &"g_t1", &"f_0", &"plage_w"]},
	{"name": "Rue de la Mamie", "type": &"rue", "nodes": [&"g_n2", &"g_a2", &"s_2", &"g_c2", &"g_s2", &"t_2", &"g_t2", &"f_1", &"plage_g"]},
	{"name": "Rue du Marché", "type": &"rue", "nodes": [&"m_n0", &"m_a0", &"s_3", &"m_c0", &"b_0", &"d_00", &"d_01", &"d_02", &"plage_1"]},
	{"name": "Rue de l'Arcade", "type": &"rue", "nodes": [&"m_n1", &"m_a1", &"s_5", &"m_c1", &"b_2", &"d_10", &"d_11", &"d_12"]},
	{"name": "Boulevard du Volcan", "type": &"avenue", "nodes": [
		&"m_n2", &"m_a2", &"s_7", &"m_c2", &"b_3", &"d_20", &"d_21", &"d_22", &"plage_2"]},
	{"name": "Rue du Vidéo-Club", "type": &"rue", "nodes": [&"m_n3", &"m_a3", &"s_9", &"m_c3", &"b_4", &"d_30", &"d_31", &"d_32"]},
	{"name": "Rue de la Mairie", "type": &"rue", "nodes": [&"m_n4", &"m_a4", &"s_11", &"m_c4", &"b_5", &"d_40", &"d_41", &"d_42", &"plage_3"]},
	{"name": "Chemin des Villas", "type": &"rue", "nodes": [&"r_a1", &"hm_0", &"r_n1", &"r_n2", &"riche_ne"]},
	{"name": "Allée des Millionnaires", "type": &"rue", "nodes": [&"r_a2", &"r_s1", &"riche_se"]},
	{"name": "Allée du Golf", "type": &"rue", "nodes": [&"r_a1", &"r_c1", &"golf_c", &"marina_n"]},
	{"name": "Impasse Fortuna", "type": &"rue", "nodes": [&"r_a2", &"r_v1"]},
	{"name": "Impasse du Yacht", "type": &"rue", "nodes": [&"r_s1", &"r_v2"]},
	{"name": "Piste du Volcan", "type": &"piste", "nodes": [&"m_n2", &"v_s", &"v_1", &"v_2", &"v_3", &"v_4", &"v_5", &"v_top"]},
	{"name": "Piste du Cap", "type": &"piste", "nodes": [&"v_2", &"cap_n"]},
	{"name": "Piste de la Jungle", "type": &"piste", "nodes": [&"jungle_e", &"j_1", &"j_2", &"v_3"]},
	{"name": "Piste des Hauts", "type": &"piste", "nodes": [&"m_n4", &"j_s", &"j_1"]},
	{"name": "Piste de la Brousse", "type": &"piste", "nodes": [&"port_n", &"j_w0", &"j_w1", &"v_1"]},
	{"name": "Piste de l'Aérodrome", "type": &"piste", "nodes": [&"aero_e", &"j_w1"]},
	# Port (J6) : impasse nue le long du terre-plein (ni immeubles ni mobilier).
	{"name": "Impasse du Cargo", "type": &"rue", "nodes": [&"port_m", &"q_1", &"q_2"], "bare": true},
	# Marina (J6) : descente nue de la corniche au quai, le long de l'esplanade.
	{"name": "Quai des Yachts", "type": &"rue", "nodes": [&"marina_n", &"mq_1", &"mq_2", &"mq_3"], "bare": true},
	# Jalon « Monde » : la voie rapide, nue elle aussi (ni trottoirs ni façades),
	# sur un viaduc. Ajoutée en dernier : les autres routes gardent leur numéro.
	{"name": "Autopista del Sol", "type": &"voie_rapide", "nodes": [&"r_c1", &"vr_1", &"vr_2", &"vr_3", &"riche_ne"],
			"bare": true, "elevated": true},
	# Jalon « Rues » : les rues qui coupent les grands pâtés, ajoutées à la
	# suite (les croisements sont des nœuds insérés dans les rues d'avant).
	# `added` : boutiques et services se placent comme si elles n'étaient pas
	# là (IslandGenerator._build_legacy), ils ne bougent pas.
	{"name": "Calle de la Siesta", "type": &"rue", "added": true, "nodes": [
		&"s_0", &"x_m", &"s_2", &"c_m", &"s_3", &"p1_m", &"s_5", &"p2_m", &"s_7", &"p3_m", &"s_9", &"p4_m", &"s_11"]},
	{"name": "Calle del Tiburón", "type": &"rue", "added": true, "nodes": [
		&"x_d", &"x_a", &"x_m", &"x_c", &"x_h", &"x_s", &"x_e", &"x_t"]},
	{"name": "Pasaje de la Sardina", "type": &"rue", "added": true, "nodes": [&"h_0", &"x_h"]},
	{"name": "Calle de los Mangos", "type": &"rue", "added": true, "nodes": [&"t_0", &"x_e", &"t_2"]},
	{"name": "Calle del Loro", "type": &"rue", "added": true, "nodes": [&"p1_n", &"p1_a", &"p1_m", &"p1_c"]},
	{"name": "Calle de la Piña", "type": &"rue", "added": true, "nodes": [&"p2_n", &"p2_a", &"p2_m", &"p2_c"]},
	{"name": "Calle del Coco", "type": &"rue", "added": true, "nodes": [&"p3_n", &"p3_a", &"p3_m", &"p3_c"]},
	{"name": "Calle de la Guayaba", "type": &"rue", "added": true, "nodes": [&"p4_n", &"p4_a", &"p4_m", &"p4_c", &"p4_b"]},
	{"name": "Calle del Gallo", "type": &"rue", "added": true, "nodes": [&"c_n", &"c_a", &"c_m", &"c_0", &"c_1", &"c_2", &"c_3"]},
	{"name": "Paseo de la Iglesia", "type": &"rue", "added": true, "nodes": [&"c_1", &"b_0", &"b_2", &"b_3", &"b_4", &"p4_b", &"b_5"]},
	{"name": "Calle del Sol", "type": &"rue", "added": true, "nodes": [&"f_0", &"f_1", &"d_02"]},
	# Jalon « Relief » : la route en lacets du mirador (`climbs` : le relief ne
	# s'efface pas devant elle, elle le gravit) et les pistes des caps.
	{"name": "Subida del Mirador", "type": &"rue", "added": true, "bare": true, "climbs": true, "nodes": [
		&"hm_0", &"hm_1", &"hm_2", &"hm_3", &"hm_4", &"hm_5", &"hm_6", &"hm_7"]},
	{"name": "Piste du Cap Loco", "type": &"piste", "added": true, "nodes": [&"cw_0", &"cw_1", &"cw_2"]},
	{"name": "Piste de Punta Brava", "type": &"piste", "added": true, "nodes": [&"cn_0", &"cn_1", &"cn_2"]},
	{"name": "Piste du Cap Este", "type": &"piste", "added": true, "nodes": [&"ce_0", &"ce_1", &"ce_2"]},
]

## Ponts (jalon « Relief ») : [centre, demi-portée (m)] sur une route au sol. Le
## profil passe tout droit au-dessus du vide, le terrain reste creusé dessous ;
## dessiné par ViaductBuilder.
const BRIDGES := [
	[Vector2(-126, -968), 44.0],
]

## Lieux nommés (téléportation du menu de debug, missions plus tard).
## La position est sur une route ; `heading` est la direction du regard.
const LANDMARKS: Array[Dictionary] = [
	{"name": "Planque (Ghetto)", "at": Vector2(-560, 160), "heading": Vector2(0, -1)},
	{"name": "Centre-ville", "at": Vector2(-50, 420), "heading": Vector2(0, -1)},
	{"name": "Grande Plage", "at": Vector2(-150, 783), "heading": Vector2(1, 0)},
	{"name": "Port", "at": Vector2(-930, -60), "heading": Vector2(0, -1)},
	{"name": "Quartier des Palmiers", "at": Vector2(-50, -100), "heading": Vector2(1, 0)},
	{"name": "Les Hauts", "at": Vector2(860, -85), "heading": Vector2(1, 0)},
	{"name": "Golf", "at": Vector2(640, 292), "heading": Vector2(1, 0)},
	{"name": "Marina", "at": Vector2(816, 420), "heading": Vector2(0, 1)},
	{"name": "Sommet du volcan", "at": Vector2(265, -630), "heading": Vector2(-1, 0)},
	{"name": "Aérodrome", "at": Vector2(-1100, -960), "heading": Vector2(1, 0)},
	## Le repaire des Requins du Bitume (acte 1), rue du ghetto.
	{"name": "QG des Requins", "at": Vector2(-720, 280), "heading": Vector2(1, 0)},
	## Le quai du cargo (J6) : la liste d'export de Don Chatarra.
	{"name": "Quai du cargo", "at": Vector2(-990, -110), "heading": Vector2(-1, 0)},
	## Les pontons de la marina (J6), au bout du Quai des Yachts.
	{"name": "Pontons", "at": Vector2(853, 520), "heading": Vector2(1, 0)},
]


## Boutiques, près des lieux nommés : supérettes (un petit magasin à la place
## d'un immeuble) et stands de nourriture (au bord du trottoir).
## `id` : fichier data/shops/<id>.tres ; `distance` : distance visée au lieu (m).
const SHOPS: Array[Dictionary] = [
	{"id": &"super24", "kind": &"superette", "near": "Planque (Ghetto)", "distance": 45.0},
	{"id": &"tacos_loco", "kind": &"stand", "near": "Planque (Ghetto)", "distance": 22.0},
	{"id": &"super24", "kind": &"superette", "near": "Centre-ville", "distance": 55.0},
	{"id": &"frita", "kind": &"stand", "near": "Centre-ville", "distance": 25.0},
	{"id": &"super24", "kind": &"superette", "near": "Quartier des Palmiers", "distance": 50.0},
	{"id": &"coco_loco", "kind": &"stand", "near": "Grande Plage", "distance": 25.0},
	{"id": &"coco_loco", "kind": &"stand", "near": "Grande Plage", "distance": 150.0},
	{"id": &"paradiso", "kind": &"stand", "near": "Marina", "distance": 30.0},
	# Marchand d'armes (J4), à la fin : les boutiques d'avant ne bougent pas.
	{"id": &"paco", "kind": &"armurerie", "near": "Planque (Ghetto)", "distance": 90.0},
	# Stations-service (Ville dense), braquables comme les supérettes.
	{"id": &"flamingo", "kind": &"station", "near": "Quartier des Palmiers", "distance": 170.0},
	{"id": &"flamingo", "kind": &"station", "near": "Port", "distance": 260.0},
	# Une boutique dans chaque quartier (J6), à la fin : les autres ne bougent
	# pas. `zone` : le quartier où elle doit être (pas chez le voisin).
	{"id": &"morue", "kind": &"stand", "near": "Port", "distance": 40.0, "zone": &"port"},
	{"id": &"caviar", "kind": &"superette", "near": "Les Hauts", "distance": 70.0, "zone": &"riche"},
	{"id": &"dix_neuf", "kind": &"stand", "near": "Golf", "distance": 80.0, "zone": &"golf"},
	{"id": &"piste", "kind": &"stand", "near": "Aérodrome", "distance": 310.0, "zone": &"aerodrome"},
	{"id": &"volcan", "kind": &"station", "near": "Sommet du volcan", "distance": 450.0, "zone": &"volcan"},
]

## Magasins d'après la 1.9 (armureries, vêtements) : placés après les services
## (tirage à part), pour que rien d'avant ne bouge. `at` : leur place connue,
## essayée d'abord (jalon « Relief » : une rue de plus ne les déplace plus).
const STORES: Array[Dictionary] = [
	{"id": &"coronel", "kind": &"armurerie", "near": "Centre-ville", "distance": 280.0, "zone": &"centre", "at": Vector2(191, 294)},
	{"id": &"anzuelo", "kind": &"armurerie", "near": "Port", "distance": 200.0, "zone": &"port", "at": Vector2(-943, -261)},
	{"id": &"dinamita", "kind": &"armurerie", "near": "Quartier des Palmiers", "distance": 230.0, "zone": &"moyen", "at": Vector2(174, -164)},
	{"id": &"safari", "kind": &"armurerie", "near": "Les Hauts", "distance": 200.0, "zone": &"riche", "at": Vector2(1047, -163)},
	{"id": &"trapos", "kind": &"mode", "near": "Planque (Ghetto)", "distance": 160.0, "zone": &"ghetto", "at": Vector2(-400, 178)},
	{"id": &"flamenca", "kind": &"mode", "near": "Centre-ville", "distance": 120.0, "zone": &"centre", "at": Vector2(-64, 540)},
	{"id": &"sirena", "kind": &"mode", "near": "Grande Plage", "distance": 90.0, "at": Vector2(-240, 792)},
	{"id": &"fortuna_mode", "kind": &"mode", "near": "Les Hauts", "distance": 110.0, "zone": &"riche", "at": Vector2(752, -114)},
]

## Services publics (J4), placés comme les boutiques près d'un lieu nommé :
## on ressort du commissariat après une arrestation et de l'hôpital après
## être morte. `name` : nom du lieu (carte, téléportation).
const SERVICES: Array[Dictionary] = [
	{"kind": &"commissariat", "name": "Commissariat", "near": "Centre-ville", "distance": 95.0},
	{"kind": &"hopital", "name": "Hôpital", "near": "Centre-ville", "distance": 170.0},
	# Bâtiments publics et industriels (Ville dense), à la suite : le
	# commissariat et l'hôpital ne bougent pas. Sans nom : pas un lieu du GPS.
	{"kind": &"mairie", "name": "Mairie", "near": "Centre-ville", "distance": 140.0},
	{"kind": &"poste", "name": "Poste", "near": "Centre-ville", "distance": 220.0},
	{"kind": &"caserne", "name": "Caserne des pompiers", "near": "Centre-ville", "distance": 300.0},
	{"kind": &"eglise", "name": "Église San Judas", "near": "Quartier des Palmiers", "distance": 110.0},
	{"kind": &"ecole", "name": "École", "near": "Quartier des Palmiers", "distance": 200.0},
	{"kind": &"garage", "name": "Garage de Tío Fredo", "near": "Planque (Ghetto)", "distance": 70.0},
	{"kind": &"casse", "name": "Casse du Ferrailleur", "near": "Port", "distance": 180.0},
	{"kind": &"dechetterie", "name": "Déchetterie", "near": "Port", "distance": 320.0},
	{"kind": &"entrepot", "name": "Entrepôts", "near": "Port", "distance": 90.0},
	{"kind": &"entrepot", "name": "", "near": "Port", "distance": 150.0},
	{"kind": &"entrepot", "name": "", "near": "Port", "distance": 230.0},
	# Les hangars bordent la piste d'envol (`roads` : genres de routes permis).
	{"kind": &"hangar", "name": "Hangars", "near": "Aérodrome", "distance": 170.0, "roads": [&"piste_avion"]},
	{"kind": &"hangar", "name": "", "near": "Aérodrome", "distance": 260.0, "roads": [&"piste_avion"]},
	# La planque (J5) : la laverie de Chucho, au bout de la rue. Sans nom : le
	# lieu « Planque (Ghetto) » est déplacé devant sa porte.
	{"kind": &"planque", "name": "", "near": "Planque (Ghetto)", "distance": 12.0},
	# Le centre commercial des Palmiers (J6), à la suite : rien ne bouge avant.
	{"kind": &"centre_commercial", "name": "Plaza Las Palmeras", "near": "Quartier des Palmiers", "distance": 140.0},
	# Braquages (J8), à la suite : rien ne bouge avant.
	{"kind": &"banque", "name": "Banque Centrale", "near": "Centre-ville", "distance": 60.0},
	{"kind": &"bijouterie", "name": "Bijouterie Oro Puro", "near": "Centre-ville", "distance": 250.0},
	# Les Affaires (1/6), à la suite : les business à vendre (BusinessData).
	# `street` : seulement le long de cette rue.
	{"kind": &"arcade", "name": "Arcade Galaxia", "near": "Centre-ville", "distance": 200.0, "street": "Rue de l'Arcade"},
	{"kind": &"videoclub", "name": "VHS Paradiso", "near": "Centre-ville", "distance": 200.0, "street": "Rue du Vidéo-Club"},
	{"kind": &"disco", "name": "Discothèque Saturno", "near": "Centre-ville", "distance": 250.0},
	{"kind": &"foodtruck", "name": "Food truck Cubano", "near": "Grande Plage", "distance": 70.0},
	# Intérieurs (jalon « Intérieurs »), à la suite : rien ne bouge avant.
	{"kind": &"musee", "name": "Musée d'Art et d'Histoire", "near": "Centre-ville", "distance": 300.0},
	{"kind": &"base_militaire", "name": "Base militaire Punta Pólvora", "near": "Aérodrome", "distance": 260.0},
	# Acte 4, à la suite : le casino-hôtel de Don Fortuna, sur la grande avenue
	# des Hauts (celle du Flamant Rose est trop en pente, ou prise par le golf).
	{"kind": &"casino", "name": "Casino Le Flamant Rose", "near": "Les Hauts", "distance": 140.0, "street": "Avenida Central"},
]

## Territoires (Les Affaires 3/6) : les secteurs du ghetto, du port et du
## centre-ville, des rectangles (x, z, largeur, profondeur) tracés sur les
## rues ; `gang` : à qui ils sont au début (&"chispa" : à elle, la rue de la
## planque). Non typé exprès (voir PropMeshes.TOWELS).
const TURFS := [
	{"name": "Chez Chucho", "rect": Rect2(-655, 50, 265, 190), "gang": &"chispa"},
	{"name": "Los Bloques", "rect": Rect2(-860, -420, 205, 370), "gang": &"requins"},
	{"name": "La Avenida", "rect": Rect2(-655, -420, 265, 470), "gang": &"requins"},
	{"name": "Las Cuadras", "rect": Rect2(-860, -50, 205, 290), "gang": &"requins"},
	{"name": "El Cuartel", "rect": Rect2(-1000, 240, 520, 280), "gang": &"requins"},
	{"name": "Los Muelles", "rect": Rect2(-1300, -760, 440, 300), "gang": &"barracudas"},
	{"name": "Los Almacenes", "rect": Rect2(-1300, -460, 440, 300), "gang": &"barracudas"},
	{"name": "El Carguero", "rect": Rect2(-1300, -160, 440, 300), "gang": &"barracudas"},
	{"name": "Plaza Mayor", "rect": Rect2(-480, 240, 355, 180), "gang": &"requins"},
	{"name": "Las Galerías", "rect": Rect2(-125, 240, 555, 180), "gang": &"barracudas"},
	{"name": "Calle del Arcade", "rect": Rect2(-480, 420, 355, 230), "gang": &"requins"},
	{"name": "La Banca", "rect": Rect2(-125, 420, 555, 230), "gang": &"barracudas"},
]

## Golf du Flamant Rose (J6, GolfCourse) : six trous au sud de l'Avenue du
## Flamant Rose, chacun [départ, green] ; le club-house au bout de l'avenue,
## face à elle.
const GOLF_HOLES := [
	[Vector2(578, 350), Vector2(478, 405)],
	[Vector2(470, 448), Vector2(482, 568)],
	[Vector2(515, 612), Vector2(650, 618)],
	[Vector2(692, 596), Vector2(752, 488)],
	[Vector2(738, 442), Vector2(652, 375)],
	[Vector2(612, 418), Vector2(572, 528)],
]
const GOLF_CLUBHOUSE := Vector2(626, 326)

## Polygones de la côte, convertis.
static func coast_polygons() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for polygon: Array in COAST:
		out.append(PackedVector2Array(polygon))
	return out
