extends Node
## État de la partie en cours : argent, vie de l'héroïne, effets en cours,
## armes et munitions, avis de recherche.
##
## Sauvegarde : SaveGame (versionnée, JSON dans user://).

signal money_changed(amount: int)
## La vie change (0 à MAX_HEALTH). `delta` < 0 : blessure.
signal health_changed(value: float, delta: float)
## Gilet pare-balles : ce qu'il peut encore encaisser.
signal armor_changed(value: float)
## Elle s'est changée (Outfits).
signal outfit_changed(id: StringName)
## « Plein d'énergie » (sprint plus rapide) : secondes restantes, 0 = fini.
signal energy_changed(seconds: float)

const MAX_HEALTH := 100.0
const START_MONEY := 60
## Bonus de vitesse au sprint quand on a mangé un truc qui réveille.
const ENERGY_SPRINT := 1.2
## Part de l'argent laissée à l'hôpital (ou au voisin) quand on meurt.
const DEATH_COST := 0.1
## Arrêtée : amende (part de l'argent, au moins ARREST_MIN_FINE s'il y a de
## quoi payer) et armes confisquées.
const ARREST_COST := 0.15
const ARREST_MIN_FINE := 25

## Gilet pare-balles : usure au plus, part des coups qu'il prend.
const MAX_ARMOR := 100.0
const ARMOR_SHARE := 0.75

var money: int = START_MONEY:
	set(value):
		money = maxi(value, 0)
		money_changed.emit(money)

var health := MAX_HEALTH
var energy := 0.0
## Gilet pare-balles (armureries) : encaisse ARMOR_SHARE des coups jusqu'à
## son usure. 0 : pas de gilet.
var armor := 0.0:
	set(value):
		armor = clampf(value, 0.0, MAX_ARMOR)
		armor_changed.emit(armor)
## Armes et munitions de l'héroïne.
var arsenal := Arsenal.new()
## Étoiles et zone de recherche de la police.
var wanted := Wanted.new()
## Jour de la partie (1 au début), avancé à minuit par DayNight.
var day := 1
## Progression (missions faites, lieux découverts...) : clé → valeur simple
## (texte, nombre, booléen), sauvegardée telle quelle.
var flags := {}


## Repart de zéro (début de partie, tests).
func new_game() -> void:
	money = START_MONEY
	health = MAX_HEALTH
	energy = 0.0
	armor = 0.0
	day = 1
	flags.clear()
	outfit_changed.emit(Outfits.DEFAULT)
	arsenal.reset()
	wanted.clear(&"debug")
	health_changed.emit(health, 0.0)
	energy_changed.emit(0.0)


func _process(delta: float) -> void:
	if energy > 0.0:
		var before := ceili(energy)
		energy = maxf(energy - delta, 0.0)
		if ceili(energy) != before:
			energy_changed.emit(energy)


func add_money(amount: int) -> void:
	money += amount


func can_afford(price: int) -> bool:
	return money >= price


## Retire `price` si le joueur peut payer. Renvoie `true` si l'achat a eu lieu.
func spend(price: int) -> bool:
	if not can_afford(price):
		return false
	money -= price
	return true


func is_dead() -> bool:
	return health <= 0.0


## Blesse l'héroïne ; renvoie vrai si ce coup la tue.
func damage(amount: float) -> bool:
	if amount <= 0.0 or is_dead():
		return false
	var before := health
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, health - before)
	return health <= 0.0


## Le gilet encaisse une part du coup et s'use d'autant ; renvoie ce qui passe.
func absorb(amount: float) -> float:
	if armor <= 0.0 or amount <= 0.0:
		return amount
	var soaked := minf(amount * ARMOR_SHARE, armor)
	armor -= soaked
	return amount - soaked


func heal(amount: float) -> void:
	if amount <= 0.0 or is_dead():
		return
	var before := health
	health = minf(health + amount, MAX_HEALTH)
	if health != before:
		health_changed.emit(health, health - before)


func add_energy(seconds: float) -> void:
	if seconds <= 0.0:
		return
	energy = minf(energy + seconds, 300.0)
	energy_changed.emit(energy)


## Multiplicateur de vitesse au sprint.
func sprint_bonus() -> float:
	return ENERGY_SPRINT if energy > 0.0 else 1.0


## Réveil après la mort : vie pleine, effets perdus, une part de l'argent en moins.
## Renvoie la somme perdue.
func revive() -> int:
	var lost := ceili(money * DEATH_COST)
	# Le Maire Probité élu (Les Affaires 5/6) : l'hôpital à moitié prix.
	if MissionCatalog.mayor_elected():
		lost = ceili(lost * MissionCatalog.MAYOR_FINE)
	money -= lost
	health = MAX_HEALTH
	energy = 0.0
	armor = 0.0
	health_changed.emit(health, 0.0)
	energy_changed.emit(0.0)
	return lost


## Sortie du commissariat : amende, armes confisquées (il reste les poings),
## plus d'avis de recherche. Renvoie l'amende payée.
func arrest() -> int:
	var fine := mini(maxi(ceili(money * ARREST_COST), ARREST_MIN_FINE), money)
	# Le Maire Probité élu (Les Affaires 5/6) : les amendes de moitié.
	if MissionCatalog.mayor_elected():
		fine = ceili(fine * MissionCatalog.MAYOR_FINE)
	money -= fine
	InteriorActions.seize(arsenal)
	arsenal.confiscate()
	armor = 0.0
	wanted.clear(&"arretee")
	return fine


## Prix d'un article. Une arme : son prix (WeaponData.price), ou celui des
## munitions quand on l'a déjà.
func item_price(item: ShopItem) -> int:
	var weapon := WeaponCatalog.find(item.weapon) if item.weapon != &"" else null
	if weapon:
		return weapon.ammo_price if arsenal.has(item.weapon) else weapon.price
	return item.price


## Achat d'un article : paye et applique ses effets (vie, énergie, arme et
## munitions). Faux si pas assez d'argent.
func buy(item: ShopItem) -> bool:
	# Un gilet au moins aussi bon sur le dos : elle garde son argent.
	if item.armor > 0.0 and armor >= item.armor:
		return false
	if not spend(item_price(item)):
		return false
	heal(item.heal)
	add_energy(item.energy_s)
	armor = maxf(armor, item.armor)
	var weapon := WeaponCatalog.find(item.weapon) if item.weapon != &"" else null
	if weapon:
		# Une arme neuve passe en main ; des munitions, non.
		arsenal.give(item.weapon, weapon.ammo_pack, not arsenal.has(item.weapon))
	return true
