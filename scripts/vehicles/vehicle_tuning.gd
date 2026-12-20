class_name VehicleTuning
extends RefCounted
## Pièces montées chez Tío Fredo (Bitume 3/6) : moteur, pneus, freins,
## suspension, blindage, hydrauliques, nitro (4/6). `apply` rend une COPIE des données du
## véhicule (les .tres sont partagés par toutes les voitures du même modèle).
## `to_dict`/`from_dict` : pour le garage de la planque (sauvegarde).

const ENGINE := &"moteur"
const TIRES := &"pneus"
const BRAKES := &"freins"
const SUSPENSION := &"suspension"
const ARMOR := &"blindage"
const HYDRAULICS := &"hydrauliques"
const NITRO := &"nitro"
const PARTS: Array[StringName] = [ENGINE, TIRES, BRAKES, SUSPENSION, ARMOR, HYDRAULICS, NITRO]

## Moteur, niveaux 1 à 3 : puissance et force motrice ×, vitesse de pointe ×.
const ENGINE_POWER: Array[float] = [1.0, 1.12, 1.25, 1.4]
const ENGINE_TOP: Array[float] = [1.0, 1.06, 1.12, 1.2]
const ENGINE_PRICES: Array[int] = [0, 800, 2000, 4500]
## Pneus : -1 = d'origine, sinon Surfaces.Tire.
const TIRE_PRICE := 300
## Freins, niveaux 1 et 2.
const BRAKE_FORCE: Array[float] = [1.0, 1.2, 1.45]
const BRAKE_PRICES: Array[int] = [0, 500, 1200]
## Suspension : 0 d'origine, 1 sport (raide, moins de roulis), 2 rehaussée
## (plus de débattement, plus souple : pour le volcan et les pistes).
const SUSPENSION_SPORT := 1
const SUSPENSION_RAISED := 2
const SUSPENSION_PRICE := 600
## Blindage, niveaux 1 et 2 : part des dégâts absorbée en plus, masse ×.
const ARMOR_ADD: Array[float] = [0.0, 0.3, 0.6]
const ARMOR_MASS: Array[float] = [1.0, 1.08, 1.15]
const ARMOR_PRICES: Array[int] = [0, 3000, 6000]
const HYDRAULICS_PRICE := 1500
## Nitro (Bitume 4/6) : trois charges qui reviennent seules (`Nitro`).
const NITRO_PRICE := 2500
## Le blindage ne dépasse pas ça (rien n'est indestructible).
const MAX_ARMOR := 0.85

var engine := 0
var tires := -1
var brakes := 0
var suspension := 0
var armor := 0
var hydraulics := false
var nitro := false


## Rien de monté ?
func is_stock() -> bool:
	return engine == 0 and tires < 0 and brakes == 0 and suspension == 0 and armor == 0 and not hydraulics \
			and not nitro


## Les données du véhicule avec les pièces montées (copie de `base`).
func apply(base: VehicleData) -> VehicleData:
	var d := base.duplicate() as VehicleData
	d.power_kw = base.power_kw * ENGINE_POWER[engine]
	d.max_drive_force = base.max_drive_force * ENGINE_POWER[engine]
	d.top_speed_kmh = base.top_speed_kmh * ENGINE_TOP[engine]
	if tires >= 0:
		d.tire = tires as Surfaces.Tire
	d.brake_force = base.brake_force * BRAKE_FORCE[brakes]
	match suspension:
		SUSPENSION_SPORT:
			d.suspension_frequency = base.suspension_frequency * 1.3
			d.suspension_damping = minf(base.suspension_damping * 1.2, 0.9)
			d.anti_roll = base.anti_roll * 1.4
			d.stability = minf(base.stability + 0.15, 1.0)
		SUSPENSION_RAISED:
			d.suspension_rest = base.suspension_rest * 1.3
			d.suspension_frequency = base.suspension_frequency * 0.85
			d.anti_roll = base.anti_roll * 0.9
	d.armor = minf(base.armor + ARMOR_ADD[armor], MAX_ARMOR)
	d.mass = base.mass * ARMOR_MASS[armor]
	return d


## Peut-on la préparer ? (vide : oui ; sinon la réplique de Fredo)
static func refusal(data: VehicleData) -> String:
	if data.is_police():
		return "Préparer une voiture de police ? Pour qu'elle te rattrape plus vite ?"
	if data.is_service():
		return "Un camion de la mairie ? Je ne touche pas aux affaires de l'État, moi."
	if data.is_boat() or data.is_aircraft():
		return "Je suis garagiste, petite. Pas marin, pas aviateur."
	return ""


## Pièce qu'on ne peut pas monter sur ce véhicule (vide : on peut).
static func part_refusal(data: VehicleData, part: StringName) -> String:
	if data.two_wheels() and (part == ARMOR or part == HYDRAULICS):
		return "Des plaques de blindage sur une moto ? Tu veux faire de la plongée ?" if part == ARMOR \
				else "Des hydrauliques sur une moto. Tu me prends pour un artiste de cirque ?"
	return ""


## Niveau de la pièce (pneus : -1 = d'origine, sinon le type).
func level(part: StringName) -> int:
	match part:
		ENGINE: return engine
		TIRES: return tires
		BRAKES: return brakes
		SUSPENSION: return suspension
		ARMOR: return armor
		HYDRAULICS: return 1 if hydraulics else 0
		NITRO: return 1 if nitro else 0
	return 0


## Les choix d'une pièce : [niveau, nom, prix], dans l'ordre de la carte.
static func options(part: StringName) -> Array:
	match part:
		ENGINE:
			return [[1, "Moteur kit « Turbo Habana »", ENGINE_PRICES[1]],
				[2, "Moteur gonflé « Malecón »", ENGINE_PRICES[2]],
				[3, "Moteur de course « Fidel Jeune »", ENGINE_PRICES[3]]]
		TIRES:
			return [[Surfaces.Tire.ROAD, "Pneus route", TIRE_PRICE],
				[Surfaces.Tire.SPORT, "Pneus sport (asphalte)", TIRE_PRICE],
				[Surfaces.Tire.OFFROAD, "Pneus tout-terrain (sable, boue)", TIRE_PRICE]]
		BRAKES:
			return [[1, "Freins renforcés", BRAKE_PRICES[1]], [2, "Freins de course", BRAKE_PRICES[2]]]
		SUSPENSION:
			return [[SUSPENSION_SPORT, "Suspension sport", SUSPENSION_PRICE],
				[SUSPENSION_RAISED, "Suspension rehaussée", SUSPENSION_PRICE]]
		ARMOR:
			return [[1, "Blindage léger", ARMOR_PRICES[1]], [2, "Blindage lourd", ARMOR_PRICES[2]]]
		HYDRAULICS:
			return [[1, "Hydrauliques de lowrider", HYDRAULICS_PRICE]]
		NITRO:
			return [[1, "Nitro « Cohete » (3 charges)", NITRO_PRICE]]
	return []


## Le prochain choix proposé pour une pièce : [niveau, nom, prix], ou [] si
## tout est monté. Pneus et suspension : le suivant dans la liste (on fait le
## tour des types).
func next_option(part: StringName, base: VehicleData) -> Array:
	var opts := options(part)
	if opts.is_empty():
		return []
	var current := level(part)
	if part == TIRES:
		var now := current if current >= 0 else int(base.tire)
		for i in opts.size():
			if int(opts[i][0]) == now:
				return opts[(i + 1) % opts.size()]
		return opts[0]
	if part == SUSPENSION:
		for i in opts.size():
			if int(opts[i][0]) == current:
				return opts[(i + 1) % opts.size()]
		return opts[0]
	for opt: Array in opts:
		if int(opt[0]) > current:
			return opt
	return []


## Monte le niveau `value` de la pièce.
func set_level(part: StringName, value: int) -> void:
	match part:
		ENGINE: engine = clampi(value, 0, 3)
		TIRES: tires = clampi(value, -1, Surfaces.Tire.OFFROAD)
		BRAKES: brakes = clampi(value, 0, 2)
		SUSPENSION: suspension = clampi(value, 0, 2)
		ARMOR: armor = clampi(value, 0, 2)
		HYDRAULICS: hydraulics = value > 0
		NITRO: nitro = value > 0


## Ce qu'ont coûté les pièces montées.
func value() -> int:
	var total := ENGINE_PRICES[engine] + BRAKE_PRICES[brakes] + ARMOR_PRICES[armor]
	if tires >= 0:
		total += TIRE_PRICE
	if suspension > 0:
		total += SUSPENSION_PRICE
	if hydraulics:
		total += HYDRAULICS_PRICE
	if nitro:
		total += NITRO_PRICE
	return total


func duplicate_tuning() -> VehicleTuning:
	return from_dict(to_dict())


func to_dict() -> Dictionary:
	return {"moteur": engine, "pneus": tires, "freins": brakes, "suspension": suspension,
		"blindage": armor, "hydrauliques": hydraulics, "nitro": nitro}


static func from_dict(d: Dictionary) -> VehicleTuning:
	var t := VehicleTuning.new()
	t.engine = clampi(int(d.get("moteur", 0)), 0, 3)
	t.tires = clampi(int(d.get("pneus", -1)), -1, Surfaces.Tire.OFFROAD)
	t.brakes = clampi(int(d.get("freins", 0)), 0, 2)
	t.suspension = clampi(int(d.get("suspension", 0)), 0, 2)
	t.armor = clampi(int(d.get("blindage", 0)), 0, 2)
	t.hydraulics = bool(d.get("hydrauliques", false))
	t.nitro = bool(d.get("nitro", false))
	return t
