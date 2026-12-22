class_name MissionCatalog
extends RefCounted
## Toutes les missions (data/missions/) et les donneurs de missions.
##
## Les fichiers sont listés ici (comme VehicleCatalog) : un jeu exporté ne
## sait pas lister fiablement ses dossiers.

const PATHS: Array[String] = [
	"res://data/missions/fredo_1.tres",
	"res://data/missions/chucho_1.tres",
	"res://data/missions/chatarra_1.tres",
	"res://data/missions/fredo_2.tres",
	"res://data/missions/chucho_2.tres",
	"res://data/missions/chatarra_2.tres",
	"res://data/missions/morue_1.tres",
	"res://data/missions/chucho_3.tres",
	# Acte 2 : le port.
	"res://data/missions/morue_2.tres",
	"res://data/missions/leboeuf_1.tres",
	"res://data/missions/morue_3.tres",
	"res://data/missions/morue_4.tres",
	"res://data/missions/morue_5.tres",
	"res://data/missions/leboeuf_2.tres",
	"res://data/missions/morue_6.tres",
	"res://data/missions/morue_7.tres",
	"res://data/missions/morue_8.tres",
	"res://data/missions/chucho_4.tres",
	# Acte 3 : les braquages (J8).
	"res://data/missions/chucho_5.tres",
	"res://data/missions/fredo_3.tres",
	"res://data/missions/chatarra_3.tres",
	"res://data/missions/chucho_6.tres",
	"res://data/missions/chucho_7.tres",
	# Intérieurs : un coup par bâtiment visitable.
	"res://data/missions/fredo_4.tres",
	"res://data/missions/leboeuf_3.tres",
	"res://data/missions/chatarra_4.tres",
	"res://data/missions/morue_9.tres",
	# Acte 3 : l'élection du Maire Probité (Les Affaires 5/6).
	"res://data/missions/probite_1.tres",
	"res://data/missions/probite_2.tres",
	"res://data/missions/probite_3.tres",
	"res://data/missions/probite_4.tres",
	# Cabines 4/6 : les donneurs du coin (Mamie Paulette, le Prophète).
	"res://data/missions/paulette_1.tres",
	"res://data/missions/paulette_2.tres",
	"res://data/missions/paulette_3.tres",
	"res://data/missions/prophete_1.tres",
	"res://data/missions/prophete_2.tres",
	"res://data/missions/prophete_3.tres",
	"res://data/missions/pecheur_1.tres",
	"res://data/missions/pecheur_2.tres",
	"res://data/missions/pecheur_3.tres",
	"res://data/missions/caddie_1.tres",
	"res://data/missions/caddie_2.tres",
	"res://data/missions/caddie_3.tres",
	"res://data/missions/notaire_1.tres",
	"res://data/missions/notaire_2.tres",
	"res://data/missions/notaire_3.tres",
	"res://data/missions/pilar_1.tres",
	# Acte 4 : Les Hauts.
	"res://data/missions/enzo_1.tres",
	"res://data/missions/enzo_2.tres",
	"res://data/missions/enzo_3.tres",
	"res://data/missions/enzo_4.tres",
	# Acte 4 (4/6) : l'équipe de braquage, et la fête à préparer.
	"res://data/missions/fredo_5.tres",
	"res://data/missions/chatarra_5.tres",
	"res://data/missions/leboeuf_4.tres",
	"res://data/missions/chucho_8.tres",
	"res://data/missions/chucho_9.tres",
	# Acte 4 (5/6) : la fête sur La Dolce Mafia.
	"res://data/missions/chucho_10.tres",
]

## Le Maire Probité élu (dernière mission de l'élection) : amendes et zone
## de recherche de la police réduites.
const MAYOR_FLAG := "mission_probite_4"
const MAYOR_FINE := 0.5
const MAYOR_ZONE := 0.8

## Rangs de Marisol (un par acte : HISTOIRE.md), GameState.flags["rang"].
const RANKS: Array[String] = ["Petite frappe", "Soldat", "Lieutenant", "Capo", "Marraine"]
const RANK_FLAG := "rang"

## Donneurs : nom affiché, lieu (près duquel il se tient), position dans le
## repère du lieu (−Z : vers la rue), couleur des répliques et de l'icône.
const GIVERS := {
	&"fredo": {
		"name": "Tío Fredo", "place": "Garage de Tío Fredo", "offset": Vector3(-4.5, 0.0, 2.5),
		"color": Color(1.0, 0.8, 0.25),
	},
	&"chucho": {
		"name": "Chucho", "place": "Planque (Ghetto)", "offset": Vector3(-2.6, 0.0, 0.4),
		"color": Color(0.45, 0.9, 1.0),
	},
	&"chatarra": {
		"name": "Don Chatarra", "place": "Casse du Ferrailleur", "offset": Vector3(-3.0, 0.0, 1.5),
		"color": Color(0.75, 1.0, 0.45),
	},
	&"morue": {
		"name": "Capitaine Morue", "place": "Port", "offset": Vector3(-3.5, 0.0, 1.0),
		"color": Color(0.7, 0.8, 1.0),
	},
	# Acte 2 : le flic ripou, devant son commissariat.
	&"leboeuf": {
		"name": "Commissaire Lebœuf", "place": "Commissariat", "offset": Vector3(2.2, 0.0, -3.2),
		"color": Color(1.0, 0.55, 0.35),
	},
	# Acte 3 : le maire en campagne, sur les marches de sa mairie.
	&"probite": {
		"name": "Maire Probité", "place": "Mairie", "offset": Vector3(3.0, 0.0, -1.5),
		"color": Color(0.95, 0.9, 0.55),
	},
	# Cabines 4/6 : la mamie des Palmiers et ses vendettas de voisinage.
	&"paulette": {
		"name": "Mamie Paulette", "place": "Quartier des Palmiers", "offset": Vector3(3.5, 0.0, 8.5),
		"color": Color(0.85, 0.7, 1.0),
	},
	# Cabines 4/6 : frère Ezequiel, sur sa caisse du parking du centre-ville.
	&"prophete": {
		"name": "Le Prophète du parking", "place": "Centre-ville", "offset": Vector3(-8.5, 0.0, 9.5),
		"color": Color(1.0, 0.95, 0.4),
	},
	# Cabines 5/6 : Aristide, le pêcheur qui cite Sénèque, sur le quai des pontons.
	&"pecheur": {
		"name": "Le Pêcheur Philosophe", "place": "Pontons", "offset": Vector3(-4.0, 0.0, -22.0),
		"color": Color(0.5, 0.85, 1.0),
	},
	# Cabines 5/6 : Ramón, le caddie du club, devant le club-house.
	&"caddie": {
		"name": "Le Caddie", "place": "Golf", "offset": Vector3(19.0, 0.0, 17.0),
		"color": Color(0.55, 1.0, 0.55),
	},
	# Cabines 6/6 : maître Cornelius Plumeau, notaire, ses « contrats » au centre-ville.
	&"notaire": {
		"name": "Le Notaire", "place": "Centre-ville", "offset": Vector3(8.5, 0.0, -9.5),
		"color": Color(0.8, 0.8, 0.95),
	},
	# Cabines 6/6 : Doña Pilar, la cheffe du food truck de la plage.
	&"pilar": {
		"name": "Doña Pilar", "place": "Food truck Cubano", "offset": Vector3(3.5, 0.0, -2.0),
		"color": Color(1.0, 0.6, 0.3),
	},
	# Acte 4 : Enzo Fortuna, le fils du Don, devant le casino, près de sa décapotable.
	&"enzo": {
		"name": "Enzo Fortuna", "place": "Casino Le Flamant Rose", "offset": Vector3(5.2, 0.0, 1.0),
		"color": Color(1.0, 0.62, 0.85),
	},
}
## Ceux qui parlent sans donner de missions.
const SPEAKERS := {
	&"kevin": {"name": "Le Grand Kévin", "color": Color(0.35, 0.75, 1.0)},
	&"client": {"name": "Client", "color": Color(0.85, 0.85, 0.8)},
	&"patient": {"name": "Patient", "color": Color(0.95, 0.75, 0.75)},
	# Acte 2 : la chef des Barracudas, par radio.
	&"barracuda": {"name": "La Barracuda", "color": Color(0.25, 0.9, 0.85)},
	# Acte 3 : le vieux bijoutier de la Joyería Oro Puro.
	&"bijoutier": {"name": "Señor Ortega", "color": Color(1.0, 0.85, 0.4)},
	# Fin de l'acte 3 : le parrain de l'île, au téléphone.
	&"fortuna": {"name": "Don Fortuna", "color": Color(1.0, 0.5, 0.75)},
	&"gorille": {"name": "Le garde du corps", "color": Color(0.75, 0.75, 0.8)},
	# Cabines 4/6 : le voisin de Mamie Paulette, et la présidente du club rival.
	&"voisin": {"name": "Monsieur Gomez", "color": Color(0.7, 0.85, 0.6)},
	&"bridge": {"name": "Doña Remedios", "color": Color(0.95, 0.65, 0.8)},
	&"debiteur": {"name": "Le Docteur Bunker", "color": Color(0.85, 0.85, 0.6)},
	&"rick": {"name": "Rick Sueur", "color": Color(1.0, 0.3, 0.7)},
	&"ladrillo": {"name": "Don Ladrillo", "color": Color(0.95, 0.75, 0.3)},
	&"douanes": {"name": "Radio des douanes", "color": Color(0.6, 0.8, 1.0)},
	&"paparazzi": {"name": "Un paparazzi", "color": Color(0.95, 0.9, 0.7)},
	&"serveur": {"name": "Le serveur", "color": Color(0.85, 0.85, 0.9)},
	&"critique": {"name": "Gaston Fourchette", "color": Color(0.9, 0.9, 0.9)},
	# Acte 4 (4/6) : l'équipe de braquage, et les gens du yacht.
	&"concha": {"name": "Concha", "color": Color(1.0, 0.78, 0.3)},
	&"luz": {"name": "Luz", "color": Color(0.35, 1.0, 0.75)},
	&"mudo": {"name": "El Mudo", "color": Color(0.8, 0.78, 0.6)},
	&"garde": {"name": "Un garde du yacht", "color": Color(0.8, 0.8, 0.85)},
	&"cuistot": {"name": "Le cuistot", "color": Color(1.0, 0.85, 0.7)},
	# Les Affaires : le gérant d'un business et un Requin qui le rackette.
	&"gerant": {"name": "Le gérant", "color": Color(0.95, 0.85, 0.6)},
	&"requin": {"name": "Un Requin", "color": Color(0.3, 0.7, 1.0)},
	# L'élection : le candidat adverse et un fonctionnaire honnête.
	&"limpio": {"name": "Honorato Limpio", "color": Color(0.7, 0.9, 1.0)},
	&"fonctionnaire": {"name": "Un fonctionnaire", "color": Color(0.8, 0.8, 0.85)},
	# Cabines (1/6) : la voix au bout du fil d'une cabine qui sonne.
	&"voix": {"name": "Une voix au téléphone", "color": Color(0.75, 0.95, 0.7)},
}
## Couleur des répliques de l'héroïne.
const MARISOL_COLOR := Color(1.0, 0.45, 0.7)


static func load_all() -> Array[MissionData]:
	var out: Array[MissionData] = []
	for path in PATHS:
		var data := load(path) as MissionData
		if data:
			out.append(data)
		else:
			push_warning("Mission illisible : %s" % path)
	return out


static func mayor_elected() -> bool:
	return bool(GameState.flags.get(MAYOR_FLAG, false))


static func speaker_name(who: StringName) -> String:
	if who == &"marisol":
		return "Marisol"
	if SPEAKERS.has(who):
		return SPEAKERS[who]["name"]
	return GIVERS[who]["name"] if GIVERS.has(who) else String(who).capitalize()


## Rang actuel (index dans RANKS).
static func rank() -> int:
	return int(GameState.flags.get(RANK_FLAG, 0))


static func rank_name() -> String:
	return RANKS[clampi(rank(), 0, RANKS.size() - 1)]


static func speaker_color(who: StringName) -> Color:
	if who == &"marisol":
		return MARISOL_COLOR
	if SPEAKERS.has(who):
		return SPEAKERS[who]["color"]
	return GIVERS[who]["color"] if GIVERS.has(who) else Color(0.9, 0.9, 0.9)


## Apparence des donneurs.
static func look(id: StringName) -> CharacterLook:
	var l := CharacterLook.new()
	var S := CharacterLook.Slot
	match id:
		&"fredo":
			# Garagiste-receleur : débardeur taché, bleu de travail, moustache grise.
			l.body = &"costaud"
			l.top = &"debardeur"
			l.hair = &"chauve"
			l.mustache = true
			l.height = 0.97
			l.colors[S.SKIN] = Color(0.7, 0.5, 0.36)
			l.colors[S.HAIR] = CharacterLook.GREY_HAIR
			l.colors[S.TOP] = Color(0.85, 0.82, 0.72)
			l.colors[S.BOTTOM] = Color(0.18, 0.27, 0.48)
			l.colors[S.SHOES] = Color(0.12, 0.1, 0.08)
		&"chucho":
			# Le cousin : chemise hawaïenne, mulet, chaîne en « or ».
			l.top = &"hawai"
			l.bottom = &"short"
			l.hair = &"mulet"
			l.chain = true
			l.glasses = true
			l.colors[S.SKIN] = Color(0.78, 0.56, 0.4)
			l.colors[S.HAIR] = Color(0.09, 0.05, 0.04)
			l.colors[S.TOP] = Color(0.1, 0.78, 0.74)
			l.colors[S.BOTTOM] = Color(0.95, 0.95, 0.9)
			l.colors[S.SHOES] = Color(0.95, 0.95, 0.95)
		&"chatarra":
			# Le receleur de la casse : veste de cuir, panama, chaîne, ventre.
			l.body = &"costaud"
			l.top = &"veste"
			l.hair = &"court"
			l.hat = &"panama"
			l.glasses = true
			l.mustache = true
			l.chain = true
			l.height = 0.94
			l.colors[S.SKIN] = Color(0.6, 0.42, 0.29)
			l.colors[S.HAIR] = CharacterLook.GREY_HAIR
			l.colors[S.TOP] = Color(0.32, 0.18, 0.1)
			l.colors[S.BOTTOM] = Color(0.75, 0.68, 0.5)
			l.colors[S.SHOES] = Color(0.4, 0.25, 0.14)
			l.colors[S.HAT] = Color(0.92, 0.88, 0.72)
		&"morue":
			# Le contrebandier : casquette de capitaine, marinière, barbe grise.
			l.body = &"costaud"
			l.top = &"tshirt"
			l.hair = &"court"
			l.hat = &"casquette"
			l.mustache = true
			l.height = 1.02
			l.colors[S.SKIN] = Color(0.88, 0.66, 0.52)
			l.colors[S.HAIR] = CharacterLook.GREY_HAIR
			l.colors[S.TOP] = Color(0.92, 0.92, 0.95)
			l.colors[S.BOTTOM] = Color(0.12, 0.16, 0.3)
			l.colors[S.SHOES] = Color(0.1, 0.08, 0.07)
			l.colors[S.HAT] = Color(0.1, 0.14, 0.3)
		&"leboeuf":
			# Le commissaire ripou : chemise d'uniforme tendue sur le ventre,
			# moustache, lunettes d'aviateur, casquette de la police.
			l.body = &"costaud"
			l.top = &"chemise"
			l.hair = &"court"
			l.hat = &"casquette"
			l.glasses = true
			l.mustache = true
			l.height = 1.0
			l.colors[S.SKIN] = Color(0.9, 0.68, 0.55)
			l.colors[S.HAIR] = Color(0.25, 0.16, 0.08)
			l.colors[S.TOP] = Color(0.55, 0.68, 0.85)
			l.colors[S.BOTTOM] = Color(0.12, 0.15, 0.28)
			l.colors[S.SHOES] = Color(0.05, 0.05, 0.05)
			l.colors[S.HAT] = Color(0.12, 0.15, 0.28)
		&"probite":
			# Le maire en campagne : costume crème, cheveux laqués, moustache
			# de dentifrice.
			l.body = &"costaud"
			l.top = &"chemise"
			l.hair = &"court"
			l.mustache = true
			l.height = 1.03
			l.colors[S.SKIN] = Color(0.92, 0.72, 0.6)
			l.colors[S.HAIR] = Color(0.18, 0.12, 0.08)
			l.colors[S.TOP] = Color(0.95, 0.92, 0.82)
			l.colors[S.BOTTOM] = Color(0.92, 0.9, 0.8)
			l.colors[S.SHOES] = Color(0.5, 0.3, 0.15)
		&"paulette":
			# La mamie : permanente bleutée, gilet lilas, jupe plissée, lunettes.
			l.body = &"femme"
			l.top = &"chemise"
			l.bottom = &"jupe"
			l.hair = &"permanente"
			l.glasses = true
			l.earrings = true
			l.height = 0.9
			l.colors[S.SKIN] = Color(0.93, 0.76, 0.66)
			l.colors[S.HAIR] = Color(0.72, 0.76, 0.9)
			l.colors[S.TOP] = Color(0.75, 0.62, 0.9)
			l.colors[S.BOTTOM] = Color(0.35, 0.3, 0.45)
			l.colors[S.SHOES] = Color(0.3, 0.2, 0.15)
		&"prophete":
			# Frère Ezequiel : tunique blanche, barbe (la moustache), sandales.
			l.top = &"chemise"
			l.hair = &"long"
			l.mustache = true
			l.chain = true
			l.height = 1.02
			l.colors[S.SKIN] = Color(0.7, 0.5, 0.36)
			l.colors[S.HAIR] = CharacterLook.GREY_HAIR
			l.colors[S.TOP] = Color(0.95, 0.94, 0.88)
			l.colors[S.BOTTOM] = Color(0.9, 0.88, 0.8)
			l.colors[S.SHOES] = Color(0.55, 0.38, 0.2)
		&"pecheur":
			# Le Pêcheur Philosophe : ciré jaune, bonnet, barbe blanche.
			l.body = &"costaud"
			l.top = &"veste"
			l.hair = &"court"
			l.hat = &"casquette"
			l.mustache = true
			l.height = 0.98
			l.colors[S.SKIN] = Color(0.82, 0.6, 0.45)
			l.colors[S.HAIR] = CharacterLook.GREY_HAIR
			l.colors[S.TOP] = Color(1.0, 0.82, 0.1)
			l.colors[S.BOTTOM] = Color(1.0, 0.82, 0.1)
			l.colors[S.SHOES] = Color(0.15, 0.2, 0.15)
			l.colors[S.HAT] = Color(0.75, 0.15, 0.12)
		&"caddie":
			# Le Caddie : polo vert, visière, short à carreaux, chaussettes hautes.
			l.top = &"tshirt"
			l.bottom = &"short"
			l.hair = &"court"
			l.hat = &"casquette"
			l.height = 0.97
			l.colors[S.SKIN] = Color(0.66, 0.45, 0.32)
			l.colors[S.HAIR] = Color(0.1, 0.07, 0.05)
			l.colors[S.TOP] = Color(0.25, 0.65, 0.3)
			l.colors[S.BOTTOM] = Color(0.85, 0.75, 0.45)
			l.colors[S.SHOES] = Color(0.95, 0.95, 0.95)
			l.colors[S.HAT] = Color(0.97, 0.97, 0.95)
		&"notaire":
			# Le Notaire : costume noir trois pièces, lunettes, moustache fine.
			l.top = &"veste"
			l.hair = &"court"
			l.glasses = true
			l.mustache = true
			l.height = 0.95
			l.colors[S.SKIN] = Color(0.9, 0.78, 0.68)
			l.colors[S.HAIR] = CharacterLook.GREY_HAIR
			l.colors[S.TOP] = Color(0.1, 0.1, 0.12)
			l.colors[S.BOTTOM] = Color(0.1, 0.1, 0.12)
			l.colors[S.SHOES] = Color(0.05, 0.05, 0.05)
		&"pilar":
			# Doña Pilar : tablier blanc, chignon, boucles d'oreilles en or.
			l.body = &"femme"
			l.top = &"chemise"
			l.bottom = &"jupe"
			l.hair = &"chignon"
			l.earrings = true
			l.height = 0.92
			l.colors[S.SKIN] = Color(0.72, 0.5, 0.36)
			l.colors[S.HAIR] = Color(0.12, 0.08, 0.06)
			l.colors[S.TOP] = Color(0.97, 0.97, 0.95)
			l.colors[S.BOTTOM] = Color(0.85, 0.2, 0.15)
			l.colors[S.SHOES] = Color(0.3, 0.2, 0.15)
		&"fortuna":
			# Don Salvatore Fortuna : costume blanc cassé, chemise rose flamant,
			# panama, moustache blanche, ventre d'opéra.
			l.body = &"costaud"
			l.top = &"veste"
			l.hair = &"court"
			l.hat = &"panama"
			l.mustache = true
			l.chain = true
			l.height = 0.96
			l.colors[S.SKIN] = Color(0.86, 0.64, 0.5)
			l.colors[S.HAIR] = Color(0.9, 0.9, 0.88)
			l.colors[S.TOP] = Color(1.0, 0.56, 0.7)
			l.colors[S.BOTTOM] = Color(0.95, 0.93, 0.86)
			l.colors[S.SHOES] = Color(0.97, 0.97, 0.95)
			l.colors[S.HAT] = Color(0.97, 0.95, 0.88)
		&"enzo":
			# Enzo Fortuna : costume blanc, chemise rose, brushing, lunettes de
			# soleil (même la nuit), chaîne en or.
			l.top = &"veste"
			l.hair = &"mulet"
			l.glasses = true
			l.chain = true
			l.height = 1.03
			l.colors[S.SKIN] = Color(0.86, 0.62, 0.46)
			l.colors[S.HAIR] = Color(0.22, 0.12, 0.06)
			l.colors[S.TOP] = Color(0.98, 0.72, 0.84)
			l.colors[S.BOTTOM] = Color(0.97, 0.96, 0.93)
			l.colors[S.SHOES] = Color(0.97, 0.96, 0.93)
	return l
