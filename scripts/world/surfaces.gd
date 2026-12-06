class_name Surfaces
extends RefCounted
## Types de surface et adhérence des pneus.
##
## Formule (voir docs/PLAN.md, § 5.1) :
## adhérence = surface × affinité[pneu][surface] × facteur_pluie × état_du_pneu
##
## Les collisions statiques portent leur surface dans la métadonnée `surface`
## (valeur de `Type`). Les valeurs servent le fun, pas la simulation.

enum Type { ASPHALT, CONCRETE, DIRT, GRAVEL, GRASS, SAND, MUD, WOOD }
enum Tire { ROAD, SPORT, OFFROAD }

const META_KEY := &"surface"

const NAMES := {
	Type.ASPHALT: "Asphalte",
	Type.CONCRETE: "Béton",
	Type.DIRT: "Terre",
	Type.GRAVEL: "Gravier",
	Type.GRASS: "Herbe",
	Type.SAND: "Sable",
	Type.MUD: "Boue",
	Type.WOOD: "Bois",
}

## Adhérence de base, pneus route, temps sec.
const GRIP := {
	Type.ASPHALT: 1.0,
	Type.CONCRETE: 0.9,
	Type.DIRT: 0.65,
	Type.GRAVEL: 0.55,
	Type.GRASS: 0.5,
	Type.SAND: 0.4,
	Type.MUD: 0.35,
	Type.WOOD: 0.8,
}

## Coefficient de résistance au roulement (le sable freine, la boue enlise).
## Réglé pour qu'une sportive rame dans la boue sans rester bloquée.
const ROLLING_RESISTANCE := {
	Type.ASPHALT: 0.012,
	Type.CONCRETE: 0.015,
	Type.DIRT: 0.03,
	Type.GRAVEL: 0.035,
	Type.GRASS: 0.04,
	Type.SAND: 0.06,
	Type.MUD: 0.08,
	Type.WOOD: 0.02,
}

## Surfaces meubles : poussière, projections, pas de traces de gomme.
const LOOSE: Array[Type] = [Type.DIRT, Type.GRAVEL, Type.GRASS, Type.SAND, Type.MUD]

## Multiplicateur d'adhérence selon le type de pneu.
const TIRE_AFFINITY := {
	Tire.ROAD: {
		Type.ASPHALT: 1.0, Type.CONCRETE: 1.0, Type.WOOD: 1.0,
		Type.DIRT: 0.8, Type.GRAVEL: 0.8, Type.GRASS: 0.8, Type.SAND: 0.7, Type.MUD: 0.6,
	},
	Tire.SPORT: {
		Type.ASPHALT: 1.15, Type.CONCRETE: 1.1, Type.WOOD: 1.0,
		Type.DIRT: 0.65, Type.GRAVEL: 0.65, Type.GRASS: 0.6, Type.SAND: 0.6, Type.MUD: 0.5,
	},
	Tire.OFFROAD: {
		Type.ASPHALT: 0.9, Type.CONCRETE: 0.9, Type.WOOD: 0.9,
		Type.DIRT: 1.1, Type.GRAVEL: 1.1, Type.GRASS: 1.1, Type.SAND: 1.2, Type.MUD: 1.3,
	},
}

## Perte d'adhérence maximale sous la pluie, pour les surfaces lisses.
const WET_PENALTY := {
	Type.ASPHALT: 0.3,
	Type.CONCRETE: 0.3,
	Type.WOOD: 0.35,
	Type.DIRT: 0.15,
	Type.GRAVEL: 0.05,
	Type.GRASS: 0.15,
	Type.SAND: 0.0,
	Type.MUD: 0.05,
}

## Couleurs du niveau de test (aide visuelle).
const DEBUG_COLORS := {
	Type.ASPHALT: Color(0.32, 0.32, 0.35),
	Type.CONCRETE: Color(0.6, 0.6, 0.58),
	Type.DIRT: Color(0.55, 0.38, 0.22),
	Type.GRAVEL: Color(0.5, 0.48, 0.45),
	Type.GRASS: Color(0.3, 0.55, 0.22),
	Type.SAND: Color(0.9, 0.8, 0.55),
	Type.MUD: Color(0.3, 0.2, 0.12),
	Type.WOOD: Color(0.6, 0.42, 0.25),
}


## Adhérence finale d'un pneu sur une surface.
## `wetness` : 0 = sec, 1 = trempé. `tire_condition` : 1 = neuf, 0 = crevé.
static func grip(surface: Type, tire: Tire, wetness: float = 0.0, tire_condition: float = 1.0) -> float:
	var base: float = GRIP[surface]
	var affinity: float = TIRE_AFFINITY[tire][surface]
	var penalty: float = WET_PENALTY[surface]
	var wet_factor := 1.0 - penalty * clampf(wetness, 0.0, 1.0)
	var condition := lerpf(0.3, 1.0, clampf(tire_condition, 0.0, 1.0))
	return base * affinity * wet_factor * condition


static func is_loose(surface: Type) -> bool:
	return surface in LOOSE


## Surface au point touché par un rayon : le terrain de l'île répond selon
## l'endroit (méthode `surface_at`), les autres objets par leur métadonnée.
static func from_hit(collider: Object, position: Vector3) -> Type:
	if collider != null and collider.has_method(&"surface_at"):
		return collider.call(&"surface_at", position)
	return from_collider(collider)


## Surface d'un objet touché par un rayon (asphalte par défaut).
static func from_collider(collider: Object) -> Type:
	if collider != null and collider.has_meta(META_KEY):
		return collider.get_meta(META_KEY) as Type
	return Type.ASPHALT
