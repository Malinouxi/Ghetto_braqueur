class_name Outfits
extends RefCounted
## Les tenues de Marisol (boutiques de vêtements) : achetées une fois, à elle
## pour toujours (`flags["tenues"]`), portées tout de suite (`flags["tenue"]`).
##
## Incognito : se changer pendant qu'on est recherchée, hors de la vue des
## policiers, fait perdre sa trace à la police : elle cherche l'ancienne
## tenue. Celle-ci est « grillée » jusqu'au lendemain (`flags["tenues_grillees"]`) :
## la remettre ne trompe personne.

const DEFAULT := &"chispa"
const FLAG := "tenue"
const OWNED_FLAG := "tenues"
const BURNED_FLAG := "tenues_grillees"

## id : [nom, prix, mot de la vendeuse].
const CATALOG := {
	&"chispa": ["La Chispa (la tienne)", 0, "« Le rose, c'est toi. C'est aussi ton avis de recherche. »"],
	&"docker": ["Bleu de docker", 90, "« Sent le poisson, tient dix ans. Personne ne regarde un docker. »"],
	&"survet": ["Survêtement « Relámpago »", 70, "« Pour courir. Ou pour avoir l'air d'avoir couru. »"],
	&"abuela": ["Robe d'abuelita", 60, "« Avec le chignon gris offert. Elles voient tout et on ne les voit jamais. »"],
	&"bureau": ["Tailleur de bureau", 320, "« Avec ça, on te laisse entrer partout. Et on te demande un café. »"],
	&"disco": ["Combinaison disco", 380, "« 1978 a appelé : gardez-la. »"],
	&"rockeuse": ["Blouson de rockeuse", 290, "« Le mulet n'est pas compris. Si, en fait, il l'est. »"],
	&"touriste": ["Touriste en détresse", 110, "« Chemise à fleurs, panama, coup de soleil. On va te vendre des montres. »"],
	&"maillot": ["Maillot et paréo", 80, "« Où tu ranges le pistolet, ce n'est pas mon affaire. »"],
	&"sauveteuse": ["Maîtresse-nageuse", 140, "« Si quelqu'un se noie, regarde ailleurs. »"],
	&"miami": ["Costume Miami blanc", 1200, "« Les manches se retroussent, ma chère. Se retroussent ! »"],
	&"diva": ["Diva de telenovela", 1500, "« Une perruque platine. Pleurez sur commande et tout est pardonné. »"],
	&"golf": ["Golfeuse du dimanche", 650, "« Ce pantalon devrait être un délit. Il est en promotion. »"],
	# Pas en vente : donnée par « La serveuse » (Acte 4, 4/6).
	&"serveuse": ["Serveuse « La Gamba Feliz »", 0, "« Le sourire est en supplément. »"],
}


## Données par une mission, jamais en vente.
const GIFTS: Array[StringName] = [&"serveuse"]


static func current() -> StringName:
	var id := StringName(str(GameState.flags.get(FLAG, DEFAULT)))
	return id if CATALOG.has(id) else DEFAULT


static func owned() -> Array[StringName]:
	var out: Array[StringName] = [DEFAULT]
	for id: Variant in GameState.flags.get(OWNED_FLAG, []):
		var name := StringName(str(id))
		if CATALOG.has(name) and not out.has(name):
			out.append(name)
	return out


static func has(id: StringName) -> bool:
	return owned().has(id)


static func display_name(id: StringName) -> String:
	return CATALOG[id][0] if CATALOG.has(id) else ""


static func price(id: StringName) -> int:
	return 0 if has(id) else int(CATALOG[id][1])


## La tenue est sur l'avis de recherche aujourd'hui ?
static func is_burned(id: StringName) -> bool:
	var burned: Variant = GameState.flags.get(BURNED_FLAG, {})
	return burned is Dictionary and int((burned as Dictionary).get(String(id), 0)) == GameState.day


## Achète (si besoin) et enfile la tenue. Renvoie le mot de la vendeuse ou ce
## qui se passe, "" si pas assez d'argent.
static func buy_and_wear(id: StringName) -> String:
	if not CATALOG.has(id):
		return ""
	var fresh := not has(id)
	if fresh:
		if not GameState.spend(price(id)):
			return ""
		var list: Array = (GameState.flags.get(OWNED_FLAG, []) as Array).duplicate()
		list.append(String(id))
		GameState.flags[OWNED_FLAG] = list
	var said := wear(id)
	return said if not said.is_empty() else (CATALOG[id][2] as String)


## La police oublie cette tenue (uniforme propre, sorti du pressing).
static func clean(id: StringName) -> void:
	var burned: Dictionary = (GameState.flags.get(BURNED_FLAG, {}) as Dictionary).duplicate()
	burned.erase(String(id))
	GameState.flags[BURNED_FLAG] = burned


## Une tenue offerte : à elle (sans la porter).
static func give(id: StringName) -> void:
	if not CATALOG.has(id) or has(id):
		return
	var list: Array = (GameState.flags.get(OWNED_FLAG, []) as Array).duplicate()
	list.append(String(id))
	GameState.flags[OWNED_FLAG] = list


## Enfile une tenue à elle. Renvoie ce qu'il se passe avec la police, ou "".
static func wear(id: StringName) -> String:
	var before := current()
	if id == before or not has(id):
		return "Tu la portes déjà." if id == before else ""
	GameState.flags[FLAG] = String(id)
	GameState.outfit_changed.emit(id)
	var wanted := GameState.wanted
	if not wanted.is_wanted():
		return ""
	var burned: Dictionary = (GameState.flags.get(BURNED_FLAG, {}) as Dictionary).duplicate()
	var known := is_burned(id)
	burned[String(before)] = GameState.day
	GameState.flags[BURNED_FLAG] = burned
	if wanted.seen:
		burned[String(id)] = GameState.day
		return "Un flic t'a vue te changer. Raté."
	if known:
		return "Cette tenue est déjà sur l'avis de recherche. Trouve autre chose."
	wanted.clear(&"deguisee")
	return "Incognito ! Les flics cherchent toujours l'autre."


## Son apparence dans la tenue `id`.
static func look(id: StringName) -> CharacterLook:
	var l := CharacterLook.marisol()
	var S := CharacterLook.Slot
	var M := CharacterLook.Motif
	match id:
		&"docker":
			_dress(l, &"tshirt", &"pantalon", Color(0.2, 0.3, 0.55), Color(0.18, 0.25, 0.45), Color(0.25, 0.18, 0.1))
			_cap(l, &"casquette", Color(0.9, 0.45, 0.08))
			l.glasses = false
			l.motif = M.REFLECTIVE
			l.colors[S.EXTRA] = Color(0.92, 0.95, 0.75)
		&"survet":
			_dress(l, &"tshirt", &"pantalon", Color(0.1, 0.35, 0.8), Color(0.1, 0.35, 0.8), Color(0.96, 0.96, 0.96))
			_cap(l, &"casquette", Color(0.95, 0.95, 0.93))
			l.motif = M.BOLT
			l.colors[S.EXTRA] = Color(1.0, 0.85, 0.2)
		&"abuela":
			_dress(l, &"chemise", &"jupe", Color(0.55, 0.42, 0.6), Color(0.3, 0.25, 0.32), Color(0.2, 0.15, 0.12))
			l.hair = &"chignon"
			l.colors[S.HAIR] = CharacterLook.GREY_HAIR
			l.motif = M.CHECKS
			l.colors[S.EXTRA] = Color(0.85, 0.78, 0.7)
		&"bureau":
			_dress(l, &"veste", &"jupe", Color(0.32, 0.36, 0.48), Color(0.25, 0.28, 0.38), Color(0.08, 0.07, 0.08))
			l.hair = &"chignon"
			l.colors[S.EXTRA] = Color(0.95, 0.95, 0.93)
		&"disco":
			_dress(l, &"debardeur", &"pantalon", Color(0.95, 0.75, 0.2), Color(0.95, 0.75, 0.2), Color(0.95, 0.95, 0.95))
			l.hair = &"afro"
			l.chain = true
			l.motif = M.BAND
			l.colors[S.EXTRA] = Color(1.0, 0.4, 0.75)
		&"rockeuse":
			_dress(l, &"veste", &"pantalon", Color(0.09, 0.08, 0.1), Color(0.12, 0.12, 0.15), Color(0.07, 0.06, 0.06))
			l.hair = &"mulet"
			l.colors[S.HAIR] = Color(0.6, 0.1, 0.12)
			l.colors[S.EXTRA] = Color(0.85, 0.15, 0.2)
		&"touriste":
			_dress(l, &"hawai", &"short", Color(0.1, 0.7, 0.72), Color(0.9, 0.85, 0.7), Color(0.55, 0.38, 0.22))
			_cap(l, &"panama", Color(0.93, 0.88, 0.72))
			l.hair = &"long"
			l.colors[S.HAIR] = Color(0.5, 0.3, 0.14)
			l.colors[S.EXTRA] = Color(1.0, 0.55, 0.25)
		&"maillot":
			_dress(l, &"crop", &"jupe", Color(1.0, 0.8, 0.1), Color(0.15, 0.65, 0.75), l.colors[S.SKIN].darkened(0.1))
			l.hair = &"long"
		&"sauveteuse":
			_dress(l, &"debardeur", &"short", Color(0.88, 0.1, 0.08), Color(0.88, 0.1, 0.08), l.colors[S.SKIN].darkened(0.1))
			_cap(l, &"casquette", Color(0.95, 0.8, 0.1))
		&"miami":
			_dress(l, &"veste", &"pantalon", Color(0.96, 0.95, 0.92), Color(0.96, 0.95, 0.92), Color(0.9, 0.86, 0.8))
			_cap(l, &"panama", Color(0.96, 0.95, 0.92))
			l.hair = &"court"
			l.colors[S.EXTRA] = Color(0.2, 0.8, 0.8)
		&"diva":
			_dress(l, &"debardeur", &"jupe", Color(0.75, 0.05, 0.15), Color(0.75, 0.05, 0.15), Color(0.95, 0.75, 0.25))
			l.hair = &"permanente"
			l.colors[S.HAIR] = CharacterLook.BLOND.lightened(0.2)
			l.chain = true
		&"golf":
			_dress(l, &"tshirt", &"pantalon", Color(0.98, 0.72, 0.8), Color(0.35, 0.75, 0.4), Color(0.97, 0.97, 0.95))
			_cap(l, &"casquette", Color(0.97, 0.97, 0.95))
			l.motif = M.STRIPES
			l.colors[S.EXTRA] = Color(0.95, 0.95, 0.93)
		&"serveuse":
			# Chemisier blanc, gilet et jupe noirs, chignon, nœud papillon.
			_dress(l, &"veste", &"jupe", Color(0.1, 0.09, 0.11), Color(0.1, 0.09, 0.11), Color(0.06, 0.05, 0.06))
			l.hair = &"chignon"
			l.earrings = false
			l.colors[S.EXTRA] = Color(0.97, 0.97, 0.96)
	return l


static func _dress(l: CharacterLook, top: StringName, bottom: StringName, c_top: Color, c_bottom: Color, c_shoes: Color) -> void:
	l.top = top
	l.bottom = bottom
	l.colors[CharacterLook.Slot.TOP] = c_top
	l.colors[CharacterLook.Slot.BOTTOM] = c_bottom
	l.colors[CharacterLook.Slot.SHOES] = c_shoes


static func _cap(l: CharacterLook, hat: StringName, color: Color) -> void:
	l.hat = hat
	l.colors[CharacterLook.Slot.HAT] = color


## La même tenue sur un mannequin de vitrine (tout blanc, chauve).
static func mannequin(id: StringName) -> CharacterLook:
	var l := look(id)
	l.hair = &"chauve"
	l.glasses = false
	l.earrings = false
	l.height = 1.0
	l.colors[CharacterLook.Slot.SKIN] = Color(0.9, 0.88, 0.85)
	l.colors[CharacterLook.Slot.HAIR] = Color(0.9, 0.88, 0.85)
	return l
