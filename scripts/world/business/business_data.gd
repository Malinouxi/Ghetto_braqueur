class_name BusinessData
extends Resource
## Un business à vendre (Les Affaires 1/6) : un bâtiment de l'île
## (`building`, genre de LandmarkModel), son prix, ce qu'il met chaque jour
## dans sa caisse et son avantage. Liste : Businesses.PATHS.

@export var id := &""
@export var display_name := ""
## Genre du bâtiment (LandmarkModel.ARCADE...) : le premier de ce genre.
@export var building := &""
@export var price := 1000
## Ce que le business met dans sa caisse chaque jour (à partir du lendemain
## de l'achat).
@export var income := 100
## La caisse ne dépasse pas tant de jours de rapport.
@export var cap_days := 3
## Avantage (Businesses.PERK_...), et sa description pour le joueur.
@export var perk := &""
@export var perk_text := ""
## Panneau tant qu'il n'est pas à elle (« SE VENDE »...).
@export var sale_sign := "SE VENDE"
## Ce que dit l'ancien patron en lui tendant les clés.
@export var sold_line := ""
