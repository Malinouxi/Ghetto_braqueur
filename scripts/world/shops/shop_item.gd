class_name ShopItem
extends Resource
## Un article en vente (boutique ou stand).

@export var display_name := ""
## Prix en dollars.
@export var price := 1
## Points de vie rendus (la vie va de 0 à 100).
@export var heal := 0.0
## Secondes de « plein d'énergie » (sprint plus rapide).
@export var energy_s := 0.0
## Petite phrase affichée après l'achat.
@export var quip := ""
## Arme vendue (WeaponCatalog), ou vide. Le prix est alors celui de l'arme
## (WeaponData.price) ; une fois achetée, l'article ne vend plus que des
## munitions (WeaponData.ammo_price, ammo_pack).
@export var weapon: StringName = &""
## Gilet pare-balles : ce qu'il peut encaisser (0 : pas un gilet).
@export var armor := 0.0
## Tenue vendue (Outfits), ou vide ; son prix est dans Outfits.CATALOG.
@export var outfit: StringName = &""
## Drapeau de GameState.flags qui met l'article en vente (« mission_morue_4 »),
## ou vide : toujours en vente.
@export var unlock := ""


func is_unlocked() -> bool:
	return unlock == "" or bool(GameState.flags.get(unlock, false))
