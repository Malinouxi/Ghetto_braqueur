class_name WeaponData
extends Resource
## Une arme : poings, batte, pistolet... Les fichiers sont dans data/weapons/
## (un par arme, voir WeaponCatalog).

@export var id: StringName = &""
@export var display_name := ""
## Nom court, en capitales (HUD).
@export var short_name := ""
## Corps à corps (poings, batte) : pas de munitions, portée de bras.
@export var melee := false
## Dégâts par coup (ou par plomb pour le fusil à pompe). Un passant a 35 à 60 points de vie.
@export var damage := 10.0
## Portée (m) : allonge pour le corps à corps, portée utile pour une arme à feu.
@export var reach := 1.5
## Temps minimal entre deux coups ou deux tirs (s).
@export var interval := 0.5
## Balles par chargeur (0 : arme de corps à corps).
@export var clip_size := 0
@export var reload_time := 1.2
## Projectiles par tir (fusil à pompe : une gerbe de plombs).
@export var pellets := 1
## Dispersion du tir (degrés, demi-angle du cône).
@export var spread_deg := 1.0
## Pose de l'héroïne quand elle s'en sert (CharacterVisual.Pose).
@export var pose := 15
## Rayon (m) dans lequel les passants entendent le coup.
@export var noise_radius := 50.0
## Corps à corps : chance de mettre la victime à terre.
@export var knockdown := 0.0
## Vitesse donnée au corps quand il tombe (m/s).
@export var knockback := 2.0
## Corps à corps qui assomme sans tuer (rouleau à pâtisserie, Cabines 4/6) :
## le passant tombe, reste à terre tant de secondes, puis se relève.
@export var stun := 0.0
## Tire aussi à la nage et sous l'eau (fusil-harpon, Cabines 5/6) ; sa
## `knockdown` cloue la victime au sol.
@export var underwater := false
## Son synthétisé (CombatSounds).
@export var sound: StringName = &"pistolet"
## Prix chez le vendeur, munitions données avec l'arme, prix d'un paquet de munitions.
@export var price := 0
@export var ammo_pack := 0
@export var ammo_price := 0
## Ce qu'on appelle ses munitions (boutique) : « balles », « roquettes »...
@export var ammo_word := "balles"
## Avec un silencieux (WeaponMods) : le tir n'est un délit que s'il est vu.
@export var silenced := false

@export_group("Armes lourdes")
## Projectile tiré au lieu d'une balle (Projectile) : &"roquette" (tout
## droit, explose au contact) ou &"grenade" (lancée en cloche, rebondit,
## explose au bout de sa mèche). Vide : une balle.
@export var projectile: StringName = &""
## Vitesse de départ du projectile (m/s).
@export var projectile_speed := 0.0
## Rayon de l'explosion du projectile (m) ; cocktail Molotov (&"molotov",
## lancé en cloche, se brise au premier contact) : rayon de la flaque de feu.
@export var blast_radius := 7.0
## Lance-flammes : un jet de feu continu au lieu de balles (`damage` à chaque
## `interval` dans un cône de `spread_deg`, jusqu'à `reach`) qui met le feu.
@export var flame := false
## Le canon doit tourner ce temps-là (s, gâchette tenue) avant de tirer (minigun).
@export var spin_up := 0.0
## Vitesse à pied quand elle tire (1 : normale).
@export var fire_slow := 1.0


func is_gun() -> bool:
	return not melee


## Dégâts à `distance` (m) : pleins jusqu'à la moitié de la portée, puis la
## moitié seulement au bout.
func damage_at(distance: float) -> float:
	if melee:
		return damage
	var t := clampf((distance / maxf(reach, 0.1) - 0.5) * 2.0, 0.0, 1.0)
	return damage * lerpf(1.0, 0.5, t)
