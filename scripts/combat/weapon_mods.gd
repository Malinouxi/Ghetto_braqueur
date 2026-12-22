class_name WeaponMods
extends RefCounted
## Modifications des armes (armureries) : silencieux, chargeur long, viseur,
## canon long, poignée. Montées pour de bon sur une arme (Arsenal.mods), elles
## changent une copie de ses données (`apply`), jamais le fichier .tres, et se
## voient sur l'arme (WeaponModel). Même principe que VehicleTuning.

const SILENCER := &"silencieux"
const MAGAZINE := &"chargeur"
const SIGHT := &"viseur"
const BARREL := &"canon"
const GRIP := &"poignee"

## Dans l'ordre du menu : [nom, effet affiché, prix de base, mot du vendeur].
const PARTS := {
	SILENCER: ["Silencieux", "les coups ne s'entendent qu'à 9 m, dégâts −10 %", 220,
			"« Discret comme un curé. Enfin, plus discret que le nôtre. »"],
	MAGAZINE: ["Chargeur long", "moitié plus de munitions par chargeur", 160,
			"« Plus de balles, moins de conversation. »"],
	SIGHT: ["Viseur", "tirs deux fois plus groupés", 180,
			"« Avec ça, même Cousin Kiko toucherait un bus. À l'arrêt. »"],
	BARREL: ["Canon long", "portée +35 %, dégâts +10 %", 260,
			"« Tu tires d'ici, il tombe là-bas. La poste devrait en prendre. »"],
	GRIP: ["Poignée rapide", "recharge −35 %, cadence +10 %", 140,
			"« Du caoutchouc de compétition. Ça tient même avec du sang. »"],
}
## Les armes qu'on peut modifier, et leurs pièces.
const FITS := {
	&"pistolet": [SILENCER, MAGAZINE, SIGHT, BARREL, GRIP],
	&"pistolet_or": [SILENCER, MAGAZINE, SIGHT, BARREL, GRIP],
	&"pm": [SILENCER, MAGAZINE, SIGHT, BARREL, GRIP],
	&"pompe": [MAGAZINE, SIGHT, BARREL, GRIP],
	&"fusil_chasse": [SIGHT, BARREL, GRIP],
	&"minigun": [MAGAZINE, SIGHT],
}
## Rayon (m) où l'on entend une arme avec silencieux.
const SILENCED_NOISE := 9.0


static func parts_for(weapon: StringName) -> Array:
	return FITS.get(weapon, [])


static func fits(weapon: StringName, part: StringName) -> bool:
	return parts_for(weapon).has(part)


## Prix d'une pièce : plus cher sur une arme chère.
static func price(weapon: StringName, part: StringName) -> int:
	var data := WeaponCatalog.find(weapon)
	if data == null or not PARTS.has(part):
		return 0
	return roundi((float(PARTS[part][2]) + data.price * 0.12) / 10.0) * 10


## Une copie de `base` avec les pièces `parts` montées (`base` si aucune).
static func apply(base: WeaponData, parts: Array) -> WeaponData:
	if base == null or parts.is_empty():
		return base
	var w := base.duplicate() as WeaponData
	for part: StringName in parts:
		match part:
			SILENCER:
				w.silenced = true
				w.noise_radius = SILENCED_NOISE
				w.damage *= 0.9
				w.sound = &"silencieux"
			MAGAZINE:
				w.clip_size = ceili(w.clip_size * 1.5)
			SIGHT:
				w.spread_deg *= 0.5
			BARREL:
				w.reach *= 1.35
				w.damage *= 1.1
			GRIP:
				w.reload_time *= 0.65
				w.interval *= 0.9
	return w


## Achète et monte une pièce. Renvoie ce que dit le vendeur, "" si ça ne se
## peut pas (pas l'arme, déjà montée, pas assez d'argent).
static func buy(weapon: StringName, part: StringName) -> String:
	var arsenal := GameState.arsenal
	if not arsenal.has(weapon) or not fits(weapon, part) or arsenal.has_mod(weapon, part):
		return ""
	if not GameState.spend(price(weapon, part)):
		return ""
	arsenal.add_mod(weapon, part)
	return PARTS[part][3]
