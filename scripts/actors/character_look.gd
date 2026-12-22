class_name CharacterLook
extends RefCounted
## Apparence d'un personnage : silhouette (corps, vêtements, coiffure...) et
## couleurs. La silhouette choisit le maillage (partagé entre tous ceux qui ont
## la même), les couleurs remplissent une ligne de la palette.
##
## `random()` tire une apparence crédible selon le « style » du quartier :
## débardeurs et casquettes au ghetto, costumes pastel chez les riches,
## maillots à la plage. Années 80 oblige : permanentes, mulets, moustaches.

enum Slot { SKIN, HAIR, TOP, BOTTOM, SHOES, HAT, DARK, EXTRA, GOLD, WHITE }
const SLOT_COUNT := 10

## Motif du haut, peint par shaders/character.gdshader avec la seconde couleur
## (Slot.EXTRA) : rayures marines, bande sur la poitrine, imprimé coucher de
## soleil, éclair, bicolore, carreaux, cravate, insigne, bandes réfléchissantes.
enum Motif { NONE, STRIPES, BAND, SUNSET, BOLT, SPLIT, CHECKS, TIE, BADGE, REFLECTIVE }
var motif := Motif.NONE

## homme, femme, costaud.
var body := &"homme"
## nu, debardeur, tshirt, hawai, chemise, veste, crop.
var top := &"tshirt"
## pantalon, short, jupe.
var bottom := &"pantalon"
## chauve, court, mulet, long, queue, afro, chignon, permanente.
var hair := &"court"
## "" (aucun), casquette, panama.
var hat := &""
var glasses := false
var mustache := false
var chain := false
var earrings := false
## Une couleur par case (Slot).
var colors := PackedColorArray()
## Taille relative (1 = 1,75 m environ).
var height := 1.0

const SKIN_TONES: Array[Color] = [
	Color(0.96, 0.8, 0.66), Color(0.9, 0.72, 0.56), Color(0.82, 0.6, 0.43),
	Color(0.7, 0.48, 0.32), Color(0.56, 0.37, 0.24), Color(0.42, 0.27, 0.17),
	Color(0.32, 0.2, 0.13),
]
const HAIR_COLORS: Array[Color] = [
	Color(0.07, 0.05, 0.04), Color(0.07, 0.05, 0.04), Color(0.18, 0.11, 0.06),
	Color(0.32, 0.2, 0.1), Color(0.5, 0.18, 0.07),
]
const BLOND := Color(0.88, 0.74, 0.42)
const GREY_HAIR := Color(0.62, 0.62, 0.6)
## Couleurs vives des années 80 (fluo, pastel).
const NEON: Array[Color] = [
	Color(1.0, 0.22, 0.6), Color(0.1, 0.78, 0.74), Color(0.55, 0.28, 0.82),
	Color(1.0, 0.85, 0.2), Color(1.0, 0.55, 0.12), Color(0.3, 0.85, 0.35),
	Color(0.2, 0.55, 1.0),
]
const PASTEL: Array[Color] = [
	Color(0.98, 0.72, 0.8), Color(0.62, 0.82, 0.96), Color(0.68, 0.95, 0.82),
	Color(0.96, 0.92, 0.66), Color(0.82, 0.72, 0.95), Color(0.95, 0.95, 0.93),
]
const PLAIN: Array[Color] = [
	Color(0.93, 0.93, 0.9), Color(0.12, 0.12, 0.14), Color(0.5, 0.5, 0.52),
	Color(0.7, 0.18, 0.15), Color(0.2, 0.3, 0.55), Color(0.4, 0.45, 0.25),
	Color(0.75, 0.68, 0.5),
]
const DENIM: Array[Color] = [Color(0.22, 0.32, 0.58), Color(0.35, 0.45, 0.68), Color(0.15, 0.2, 0.35)]
## Tenues de travail (dockers, mécanos).
const WORK_TOPS: Array[Color] = [Color(0.9, 0.45, 0.08), Color(0.2, 0.3, 0.55), Color(0.85, 0.82, 0.75), Color(0.55, 0.15, 0.1)]
const WORK_PANTS: Array[Color] = [Color(0.18, 0.25, 0.45), Color(0.25, 0.28, 0.3)]
const DARK_PANTS: Array[Color] = [Color(0.12, 0.12, 0.14), Color(0.3, 0.3, 0.33), Color(0.32, 0.24, 0.16), Color(0.75, 0.68, 0.5)]
const SHOE_COLORS: Array[Color] = [
	Color(0.95, 0.95, 0.95), Color(0.1, 0.08, 0.07), Color(0.4, 0.25, 0.14), Color(0.9, 0.9, 0.88),
]
const SWIM: Array[Color] = [
	Color(1.0, 0.25, 0.45), Color(0.1, 0.6, 0.9), Color(1.0, 0.8, 0.1), Color(0.15, 0.7, 0.4),
	Color(0.95, 0.4, 0.1), Color(0.1, 0.1, 0.12),
]


func _init() -> void:
	colors.resize(SLOT_COUNT)
	colors[Slot.DARK] = Color(0.06, 0.05, 0.06)
	colors[Slot.GOLD] = Color(0.95, 0.75, 0.25)
	colors[Slot.WHITE] = Color(0.95, 0.95, 0.93)
	colors[Slot.EXTRA] = Color(0.95, 0.95, 0.93)
	colors[Slot.HAT] = Color(0.9, 0.2, 0.2)


## Clé du maillage : tous les personnages de même silhouette le partagent.
func mesh_key() -> String:
	return "%s/%s/%s/%s/%s/%d%d%d%d" % [body, top, bottom, hair, hat,
			int(glasses), int(mustache), int(chain), int(earrings)]


## Marisol « La Chispa » Vega : crop top rose, jean, queue de cheval, lunettes.
static func marisol() -> CharacterLook:
	var l := CharacterLook.new()
	l.body = &"femme"
	l.top = &"crop"
	l.bottom = &"pantalon"
	l.hair = &"queue"
	l.glasses = true
	l.earrings = true
	l.height = 0.97
	l.colors[Slot.SKIN] = Color(0.78, 0.56, 0.4)
	l.colors[Slot.HAIR] = Color(0.09, 0.05, 0.04)
	l.colors[Slot.TOP] = Color(1.0, 0.25, 0.55)
	l.colors[Slot.BOTTOM] = Color(0.24, 0.34, 0.6)
	l.colors[Slot.SHOES] = Color(0.96, 0.96, 0.96)
	l.colors[Slot.HAT] = Color(1.0, 0.25, 0.55)
	return l


## Apparence au hasard selon le style : ghetto, moyen, riche, plage, affaires.
static func random(style: StringName, rng: RandomNumberGenerator) -> CharacterLook:
	var l := CharacterLook.new()
	var female := rng.randf() < 0.5
	l.body = &"femme" if female else (&"costaud" if rng.randf() < 0.18 else &"homme")
	l.height = rng.randf_range(0.94, 1.05) * (0.96 if female else 1.0)
	var older := rng.randf() < 0.2
	l.colors[Slot.SKIN] = _pick(rng, SKIN_TONES)
	l.colors[Slot.HAIR] = GREY_HAIR if older else _pick(rng, HAIR_COLORS)
	l.colors[Slot.SHOES] = _pick(rng, SHOE_COLORS)
	l.colors[Slot.EXTRA] = _pick(rng, PASTEL)
	if female:
		l.hair = _pick_name(rng, [&"long", &"queue", &"chignon", &"permanente", &"permanente", &"court"])
		l.earrings = rng.randf() < 0.5
	else:
		l.hair = _pick_name(rng, [&"court", &"court", &"mulet", &"afro", &"chauve" if older else &"court"])
		l.mustache = rng.randf() < 0.3
	match style:
		&"ghetto":
			l.top = _pick_name(rng, [&"debardeur", &"tshirt", &"tshirt", &"hawai"] if not female else [&"debardeur", &"tshirt", &"crop"])
			l.bottom = _pick_name(rng, [&"pantalon", &"short", &"short"] if not female else [&"pantalon", &"short", &"jupe"])
			l.colors[Slot.TOP] = _faded(_pick(rng, NEON + PLAIN), rng)
			l.colors[Slot.BOTTOM] = _pick(rng, DENIM + DARK_PANTS)
			l.chain = not female and rng.randf() < 0.35
			if not female and rng.randf() < 0.35:
				l.hat = &"casquette"
				l.colors[Slot.HAT] = _pick(rng, NEON + PLAIN)
		&"riche":
			l.top = _pick_name(rng, [&"veste", &"veste", &"chemise", &"hawai"] if not female else [&"chemise", &"tshirt", &"veste"])
			l.bottom = &"jupe" if female and rng.randf() < 0.6 else &"pantalon"
			l.colors[Slot.TOP] = _pick(rng, PASTEL)
			l.colors[Slot.BOTTOM] = _pick(rng, PASTEL + [Color(0.95, 0.94, 0.9)])
			l.colors[Slot.EXTRA] = _pick(rng, NEON)
			l.glasses = rng.randf() < 0.5
			l.chain = rng.randf() < 0.3
			if not female and rng.randf() < 0.3:
				l.hat = &"panama"
				l.colors[Slot.HAT] = Color(0.93, 0.88, 0.72)
		&"plage":
			if female:
				l.top = _pick_name(rng, [&"crop", &"crop", &"debardeur"])
				l.bottom = &"short"
			else:
				l.top = _pick_name(rng, [&"nu", &"nu", &"hawai", &"debardeur"])
				l.bottom = &"short"
			l.colors[Slot.TOP] = _pick(rng, SWIM + NEON)
			l.colors[Slot.BOTTOM] = _pick(rng, SWIM)
			l.colors[Slot.SHOES] = l.colors[Slot.SKIN].darkened(0.1)
			l.glasses = rng.randf() < 0.5
			if rng.randf() < 0.25:
				l.hat = &"casquette" if rng.randf() < 0.6 else &"panama"
				l.colors[Slot.HAT] = _pick(rng, NEON)
		&"docker":
			# Dockers et mécanos : bleu de travail, débardeur, casquette.
			l.top = _pick_name(rng, [&"debardeur", &"tshirt", &"tshirt"])
			l.bottom = &"pantalon"
			l.colors[Slot.TOP] = _pick(rng, WORK_TOPS)
			l.colors[Slot.BOTTOM] = _pick(rng, WORK_PANTS)
			l.colors[Slot.SHOES] = Color(0.25, 0.18, 0.1)
			if rng.randf() < 0.5:
				l.hat = &"casquette"
				l.colors[Slot.HAT] = _pick(rng, WORK_TOPS)
		&"policier":
			# Uniforme de la police : chemise bleu ciel, pantalon et casquette
			# bleu marine (PoliceUnits.cop_look, et les scènes d'Emergencies).
			l.top = &"chemise"
			l.bottom = &"pantalon"
			l.hat = &"casquette"
			l.chain = false
			l.earrings = false
			if l.hair in [&"long", &"permanente", &"afro"]:
				l.hair = &"chignon" if l.body == &"femme" else &"court"
			l.glasses = rng.randf() < 0.35
			l.colors[Slot.TOP] = Color(0.55, 0.7, 0.9)
			l.colors[Slot.BOTTOM] = Color(0.1, 0.13, 0.28)
			l.colors[Slot.HAT] = Color(0.1, 0.13, 0.28)
			l.colors[Slot.SHOES] = Color(0.06, 0.06, 0.07)
		&"eboueur":
			# Éboueurs (jalon « Vie ») : combinaison vert sapin, gilet orange fluo.
			l.top = &"tshirt"
			l.bottom = &"pantalon"
			l.colors[Slot.TOP] = Color(1.0, 0.5, 0.05)
			l.colors[Slot.BOTTOM] = Color(0.12, 0.35, 0.2)
			l.colors[Slot.SHOES] = Color(0.12, 0.1, 0.08)
			if rng.randf() < 0.6:
				l.hat = &"casquette"
				l.colors[Slot.HAT] = Color(0.12, 0.35, 0.2)
		&"pompier":
			# Pompiers : veste sable à bandes, pantalon sable, casque rouge.
			l.top = &"chemise"
			l.bottom = &"pantalon"
			l.colors[Slot.TOP] = Color(0.78, 0.66, 0.38)
			l.colors[Slot.BOTTOM] = Color(0.72, 0.6, 0.34)
			l.colors[Slot.SHOES] = Color(0.08, 0.08, 0.08)
			l.hat = &"casquette"
			l.colors[Slot.HAT] = Color(0.85, 0.08, 0.06)
		&"ambulancier":
			# Ambulanciers : blouse blanche, pantalon blanc, baskets blanches.
			l.top = &"chemise"
			l.bottom = &"pantalon"
			l.colors[Slot.TOP] = Color(0.96, 0.96, 0.94)
			l.colors[Slot.BOTTOM] = Color(0.92, 0.92, 0.9)
			l.colors[Slot.SHOES] = Color(0.96, 0.96, 0.96)
			l.glasses = rng.randf() < 0.15
		&"sauveteur":
			# Maîtres-nageurs : tout en rouge, lunettes de soleil.
			l.top = &"debardeur" if female else _pick_name(rng, [&"nu", &"nu", &"debardeur"])
			l.bottom = &"short"
			l.colors[Slot.TOP] = Color(0.88, 0.1, 0.08)
			l.colors[Slot.BOTTOM] = Color(0.88, 0.1, 0.08)
			l.colors[Slot.SHOES] = l.colors[Slot.SKIN].darkened(0.1)
			l.glasses = rng.randf() < 0.8
			if rng.randf() < 0.4:
				l.hat = &"casquette"
				l.colors[Slot.HAT] = Color(0.95, 0.8, 0.1)
		&"golfeur":
			# Golfeurs : polo pastel, pantalon criard, casquette ou visière blanche.
			l.top = &"tshirt" if rng.randf() < 0.6 else &"chemise"
			l.bottom = &"jupe" if female and rng.randf() < 0.4 else (&"short" if rng.randf() < 0.25 else &"pantalon")
			l.colors[Slot.TOP] = _pick(rng, PASTEL + [Color(0.98, 0.98, 0.96)])
			l.colors[Slot.BOTTOM] = _pick(rng, [Color(0.95, 0.55, 0.15), Color(0.9, 0.2, 0.25), Color(0.35, 0.75, 0.4),
					Color(0.98, 0.85, 0.3), Color(0.95, 0.94, 0.9), Color(0.55, 0.7, 0.95)])
			l.colors[Slot.SHOES] = Color(0.97, 0.97, 0.95)
			l.glasses = rng.randf() < 0.35
			if rng.randf() < 0.7:
				l.hat = &"casquette"
				l.colors[Slot.HAT] = Color(0.97, 0.97, 0.95) if rng.randf() < 0.6 else _pick(rng, PASTEL)
		&"marin":
			# Marins de la marina : blanc et bleu marine, casquette de capitaine.
			l.top = _pick_name(rng, [&"tshirt", &"chemise", &"debardeur"])
			l.bottom = _pick_name(rng, [&"short", &"pantalon"])
			l.colors[Slot.TOP] = _pick(rng, [Color(0.95, 0.95, 0.93), Color(0.95, 0.95, 0.93), Color(0.1, 0.15, 0.35)])
			l.colors[Slot.BOTTOM] = _pick(rng, [Color(0.1, 0.15, 0.35), Color(0.95, 0.95, 0.93)])
			l.colors[Slot.SHOES] = Color(0.9, 0.9, 0.88)
			if rng.randf() < 0.5:
				l.hat = &"casquette"
				l.colors[Slot.HAT] = Color(0.95, 0.95, 0.93)
		&"affaires":
			l.top = _pick_name(rng, [&"chemise", &"chemise", &"veste"])
			l.bottom = &"jupe" if female and rng.randf() < 0.5 else &"pantalon"
			l.colors[Slot.TOP] = _pick(rng, [Color(0.95, 0.95, 0.93), Color(0.7, 0.82, 0.95), Color(0.3, 0.32, 0.38), Color(0.55, 0.5, 0.45)])
			l.colors[Slot.BOTTOM] = _pick(rng, DARK_PANTS)
			l.colors[Slot.SHOES] = Color(0.1, 0.08, 0.07)
			l.glasses = rng.randf() < 0.2
		_:
			l.top = _pick_name(rng, [&"tshirt", &"tshirt", &"chemise", &"hawai", &"debardeur"] if not female else [&"tshirt", &"crop", &"chemise"])
			l.bottom = _pick_name(rng, [&"pantalon", &"short"] if not female else [&"pantalon", &"jupe", &"short"])
			l.colors[Slot.TOP] = _pick(rng, NEON + PASTEL + PLAIN)
			l.colors[Slot.BOTTOM] = _pick(rng, DENIM + DARK_PANTS + PASTEL)
			l.glasses = rng.randf() < 0.25
			if rng.randf() < 0.15:
				l.hat = &"casquette"
				l.colors[Slot.HAT] = _pick(rng, NEON + PLAIN)
	if l.top == &"nu":
		l.colors[Slot.TOP] = l.colors[Slot.SKIN]
	l.motif = _motif_for(style, l)
	return l


## Motif du haut selon le quartier et la tenue. Tiré de la taille du personnage,
## pas de `rng` : les autres tirages de l'île ne bougent pas.
static func _motif_for(style: StringName, l: CharacterLook) -> int:
	var pick := absi(hash(l.height)) % 100
	match style:
		&"policier":
			return Motif.BADGE
		&"eboueur", &"pompier":
			l.colors[Slot.EXTRA] = Color(0.92, 0.95, 0.75)
			return Motif.REFLECTIVE
		&"ambulancier", &"sauveteur", &"docker":
			return Motif.NONE
		&"marin":
			l.colors[Slot.EXTRA] = Color(0.1, 0.15, 0.35) if l.colors[Slot.TOP].v > 0.6 else Color(0.95, 0.95, 0.93)
			return Motif.STRIPES
		&"affaires":
			if l.top == &"chemise" and l.body != &"femme":
				l.colors[Slot.EXTRA] = [Color(0.55, 0.08, 0.1), Color(0.1, 0.14, 0.35), Color(0.75, 0.15, 0.45), Color(0.12, 0.35, 0.3)][pick % 4]
				return Motif.TIE
			return Motif.NONE
	match l.top:
		&"tshirt":
			return [Motif.STRIPES, Motif.BAND, Motif.SUNSET, Motif.BOLT, Motif.SPLIT, Motif.NONE][pick % 6]
		&"chemise":
			return Motif.CHECKS if pick < 40 else (Motif.STRIPES if pick < 55 else Motif.NONE)
		&"debardeur":
			return [Motif.STRIPES, Motif.BAND, Motif.NONE][pick % 3]
	return Motif.NONE


static func _pick(rng: RandomNumberGenerator, list: Array) -> Color:
	return list[rng.randi() % list.size()]


static func _pick_name(rng: RandomNumberGenerator, list: Array) -> StringName:
	return list[rng.randi() % list.size()]


## Vêtements délavés (ghetto).
static func _faded(c: Color, rng: RandomNumberGenerator) -> Color:
	return c.lerp(Color(0.6, 0.58, 0.55), rng.randf_range(0.15, 0.45))
