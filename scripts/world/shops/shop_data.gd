class_name ShopData
extends Resource
## Une boutique ou un stand : enseigne, couleurs, horaires, articles.
## Les fichiers sont dans data/shops/ (un par enseigne) ; l'île en place
## plusieurs exemplaires (voir IslandLayout.SHOPS).

## Supérette (petit magasin de plain-pied), stand de nourriture (sur le
## trottoir), station-service (la supérette avec des pompes devant), armurerie
## ou boutique de vêtements (mode) : les murs de la supérette, aménagés autrement
## (StoreFittings).
@export_enum("superette", "stand", "station", "armurerie", "mode") var kind := "stand"
@export var display_name := ""
## Texte de l'enseigne lumineuse.
@export var sign_text := ""
@export var sign_color := Color(1.0, 0.3, 0.7)
## Couleur principale (murs du magasin, caisse du stand, auvent).
@export var color := Color(0.9, 0.5, 0.2)
## Heures d'ouverture [ouverture, fermeture) ; (0, 24) : toujours ouvert.
@export var hours := Vector2(8, 21)
## Ce que dit le vendeur quand on arrive.
@export var greeting := ""
@export var items: Array[ShopItem] = []
## Braquage express : ce qu'il y a dans la caisse ($, avant le bonus du
## quartier). (0, 0) : on ne braque pas cette boutique.
@export var robbery_cash := Vector2i(0, 0)
## Ce que dit le vendeur qu'on ne braque pas, quand on le vise.
@export var refuse_line := ""
## Vend les mêmes articles que cette enseigne (les armureries, comme Paco).
@export var stock_of: StringName = &""


func can_be_robbed() -> bool:
	return robbery_cash.y > 0


func is_open(hour: float) -> bool:
	if hours.x <= 0.0 and hours.y >= 24.0:
		return true
	return hour >= hours.x and hour < hours.y


## « fermé (ouvre à 8 h) ».
func closed_text() -> String:
	return "%s : fermé (ouvre à %d h)" % [display_name, int(hours.x)]


static var _cache := {}


## Charge data/shops/<id>.tres (mis en cache).
static func find(id: StringName) -> ShopData:
	if not _cache.has(id):
		var data := load("res://data/shops/%s.tres" % id) as ShopData
		if data and data.stock_of != &"" and data.items.is_empty():
			data.items = find(data.stock_of).items
		_cache[id] = data
	return _cache[id]
