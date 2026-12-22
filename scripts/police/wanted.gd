class_name Wanted
extends RefCounted
## Avis de recherche : chaleur, étoiles (0 à 5) et zone de recherche.
##
## Un délit ne compte que s'il est signalé : un témoin a fini son appel depuis
## une cabine, ou un policier l'a vu. C'est `report()`. Les étoiles
## montent d'un coup avec la gravité du délit (coups de feu : deux étoiles), et
## peu à peu avec la chaleur accumulée (une série de délits).
##
## La police cherche autour de la dernière position connue : la zone de
## recherche (cercle rouge sur le radar). Pour la semer, il faut en sortir et
## ne plus être vue pendant quelques secondes.

## Le nombre d'étoiles change.
signal stars_changed(stars: int, previous: int)
## Plus personne ne la cherche : `reason` = &"semee", &"morte", &"arretee",
## &"pot_de_vin" (Lebœuf, acte 2), &"deguisee" (Outfits), &"debug".
signal cleared(reason: StringName)

const MAX_STARS := 5
## Délits : [étoiles d'un coup, chaleur ajoutée]. Inconnu : sa gravité.
## Étoiles à -1 : une étoile de plus que maintenant (tuer un policier).
const CRIMES := {
	&"menace": [1, 0.5],
	&"agression": [1, 1.0],
	&"racket": [1, 1.0],
	&"braquage_voiture": [1, 1.0],
	&"vol_voiture": [1, 1.0],
	&"vol_bateau": [1, 1.0],
	&"braquage_bateau": [1, 1.0],
	&"pieton_renverse": [1, 1.5],
	&"coups_de_feu": [2, 2.0],
	&"tir_silencieux": [2, 2.0],
	&"meurtre": [2, 3.0],
	&"braquage_express": [1, 2.0],
	&"braquage": [2, 3.0],
	&"policier_agresse": [1, 2.0],
	&"policier_tue": [-1, 5.0],
	# Course de rue vue par un policier (Bitume 6/6).
	&"course_de_rue": [1, 1.0],
}
## Chaleur à partir de laquelle on a 1, 2, 3, 4, 5 étoiles.
const HEAT_FOR_STARS := [0.1, 4.0, 10.0, 20.0, 35.0]
## Rayon de la zone de recherche selon les étoiles (m).
const ZONE_RADIUS := [0.0, 70.0, 90.0, 120.0, 150.0, 190.0]
## Temps à passer hors de la zone sans être vue pour semer la police (s).
const ESCAPE_TIME := [0.0, 10.0, 14.0, 18.0, 24.0, 30.0]

var stars := 0
var heat := 0.0
var zone_center := Vector3.ZERO
var zone_radius := 0.0
## La police la voit en ce moment : la zone la suit, rien ne redescend.
var seen := false
## Elle est hors de la zone de recherche (mis à jour par `step()`).
var outside := false
## Temps passé hors de la zone sans être vue (s).
var hidden_time := 0.0
## Dernier délit signalé.
var last_crime := &""


## Un délit `kind` est signalé ; elle a été vue en `at`. Renvoie le nombre
## d'étoiles gagnées.
func report(kind: StringName, at: Vector3, severity := 1) -> int:
	var rule: Array = CRIMES.get(kind, [severity, float(severity)])
	heat += float(rule[1])
	last_crime = kind
	var before := stars
	var at_least := int(rule[0]) if int(rule[0]) >= 0 else maxi(stars + 1, 2)
	_set_stars(mini(maxi(maxi(stars, at_least), stars_for_heat(heat)), MAX_STARS))
	_spotted(at)
	return stars - before


## Nombre d'étoiles que vaut une chaleur.
static func stars_for_heat(value: float) -> int:
	var n := 0
	for threshold: float in HEAT_FOR_STARS:
		if value >= threshold:
			n += 1
	return n


## Une étoile de plus (menu de debug), vue en `at`.
func add_star(at: Vector3) -> void:
	var n := mini(stars + 1, MAX_STARS)
	heat = maxf(heat, HEAT_FOR_STARS[n - 1])
	_set_stars(n)
	_spotted(at)


## La police (ou un témoin) la voit en `at` : la zone se recentre.
func _spotted(at: Vector3) -> void:
	zone_center = at
	hidden_time = 0.0
	outside = false


## Chaque image : la zone suit l'héroïne si on la voit ; sinon, le temps passé
## hors de la zone s'accumule jusqu'à la semer.
func step(delta: float, player_position: Vector3) -> void:
	if stars <= 0:
		return
	if seen:
		_spotted(player_position)
		return
	outside = is_outside(player_position)
	if outside:
		hidden_time += delta
		if hidden_time >= escape_time():
			clear(&"semee")
	else:
		# Revenir dans la zone remet le compteur à zéro (pas d'un coup).
		hidden_time = maxf(hidden_time - delta * 2.0, 0.0)


func is_outside(p: Vector3) -> bool:
	return stars > 0 and Vector2(p.x - zone_center.x, p.z - zone_center.z).length() > zone_radius


func escape_time() -> float:
	return ESCAPE_TIME[stars]


## Secondes restantes avant de la semer (si elle reste cachée hors de la zone).
func time_left() -> float:
	return maxf(escape_time() - hidden_time, 0.0)


func is_wanted() -> bool:
	return stars > 0


func clear(reason: StringName) -> void:
	var had := stars
	heat = 0.0
	seen = false
	outside = false
	hidden_time = 0.0
	_set_stars(0)
	if had > 0:
		cleared.emit(reason)


## Une étoile de moins (l'alibi du Saturno, Les Affaires 1/6) : la chaleur
## redescend au seuil de l'étoile d'en dessous ; à une étoile, plus personne
## ne la cherche.
func drop_star(reason: StringName) -> void:
	if stars <= 1:
		clear(reason)
		return
	heat = minf(heat, HEAT_FOR_STARS[stars - 2])
	_set_stars(stars - 1)


func _set_stars(n: int) -> void:
	if n == stars:
		return
	var before := stars
	stars = n
	zone_radius = ZONE_RADIUS[stars]
	# Le Maire Probité élu (Les Affaires 5/6) : la police cherche moins large.
	if MissionCatalog.mayor_elected():
		zone_radius *= MissionCatalog.MAYOR_ZONE
	stars_changed.emit(stars, before)
