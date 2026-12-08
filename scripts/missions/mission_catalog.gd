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
]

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


static func speaker_name(who: StringName) -> String:
	if who == &"marisol":
		return "Marisol"
	return GIVERS[who]["name"] if GIVERS.has(who) else String(who).capitalize()


static func speaker_color(who: StringName) -> Color:
	if who == &"marisol":
		return MARISOL_COLOR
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
	return l
