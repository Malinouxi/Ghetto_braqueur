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
