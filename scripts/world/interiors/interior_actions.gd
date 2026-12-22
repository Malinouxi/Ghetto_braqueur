class_name InteriorActions
extends RefCounted
## Ce qu'on peut faire dans les intérieurs (InteriorPlan.actions : identifiant,
## bouton, position) : dormir et s'habiller à la planque, se faire recoudre à
## l'hôpital, se confesser à l'église, reprendre ses armes aux scellés.

const RANGE := 1.6
const CARE_PRICE := 60
const CONFESSION_PRICE := 100
## Jour de la dernière confession qui a compté.
const CONFESSION_FLAG := "confession_jour"
## Ses armes confisquées à l'arrestation : {arme: munitions}.
const SEIZED_FLAG := "scelles"
## Étoiles de l'alarme des scellés.
const SEIZED_STARS := 2

const SINS: Array[String] = [
	"« Encore vous. Trois Ave, et rendez le ciboire. »",
	"« Dieu pardonne. Le sergent, je m'en occupe : il chante dans ma chorale. »",
	"« Combien de voitures ? ... Cette semaine ? ... Mon enfant. »",
]


## Ce qu'elle peut faire là où elle est : [identifiant, bouton], ou [].
static func near(p: Vector3) -> Array:
	if not Interiors.inside or Interiors.here == null or not is_instance_valid(Interiors.here):
		return []
	var it := Interiors.here
	for a: Array in it.plan.actions:
		var at := it.to_world(a[2])
		if Vector2(p.x - at.x, p.z - at.z).length() < RANGE and absf(p.y - at.y) < 1.2:
			return [a[0], a[1]]
	return []


## Le fait. Renvoie ce qu'il faut lui dire ("" : rien).
static func act(id: StringName) -> String:
	match id:
		&"dormir":
			if Hideout.current:
				Hideout.current.sleep()
			return ""
		&"armoire":
			EventBus.wardrobe_opened.emit()
			return ""
		&"soins":
			return care()
		&"confession":
			return confess()
		&"scelles":
			return take_seized()
	return ""


static func care() -> String:
	if GameState.health >= GameState.MAX_HEALTH:
		return "« Vous n'avez rien. C'est louche. Revenez saignante. »"
	if not GameState.spend(CARE_PRICE):
		return "« Pas de liquide, pas de fil. » (%d $)" % CARE_PRICE
	GameState.heal(GameState.MAX_HEALTH)
	return "Recousue. L'infirmière a gardé la balle : elle collectionne."


## Une fois par jour : une étoile de moins.
static func confess() -> String:
	if int(GameState.flags.get(CONFESSION_FLAG, 0)) == GameState.day:
		return "« Un pardon par jour, ma fille. Même Lui a des quotas. »"
	if GameState.wanted.stars <= 0:
		return "« Personne ne vous cherche. Revenez avec un vrai péché. »"
	if not GameState.spend(CONFESSION_PRICE):
		return "« Le tronc est vide, votre âme aussi. » (%d $)" % CONFESSION_PRICE
	GameState.flags[CONFESSION_FLAG] = GameState.day
	GameState.wanted.drop_star(&"confession")
	return SINS[GameState.day % SINS.size()] + " Une étoile de moins."


## L'arrestation confisque : les armes vont aux scellés du commissariat (avec
## celles qui y étaient déjà).
static func seize(arsenal: Arsenal) -> void:
	var kept: Dictionary = (GameState.flags.get(SEIZED_FLAG, {}) as Dictionary).duplicate()
	for id in arsenal.owned:
		if id == Arsenal.FISTS:
			continue
		kept[String(id)] = int(kept.get(String(id), 0)) + arsenal.clip_ammo(id) + arsenal.reserve_ammo(id)
	if not kept.is_empty():
		GameState.flags[SEIZED_FLAG] = kept


static func has_seized() -> bool:
	return not (GameState.flags.get(SEIZED_FLAG, {}) as Dictionary).is_empty()


## Elle reprend tout ; l'alarme sonne et les agents la visent.
static func take_seized() -> String:
	if not has_seized():
		return "Rien à toi ici. Juste onze grille-pain et la cassette de quelqu'un."
	var kept: Dictionary = GameState.flags[SEIZED_FLAG]
	GameState.flags.erase(SEIZED_FLAG)
	for name: Variant in kept:
		GameState.arsenal.give(StringName(str(name)), int(kept[name]))
	var it := Interiors.here
	if it and is_instance_valid(it):
		if it.guards:
			it.guards.provoke()
		for i in SEIZED_STARS - GameState.wanted.stars:
			GameState.wanted.add_star(Interiors.surface(it.global_position))
	return "Tes armes ! Et l'alarme. Évidemment, l'alarme."
