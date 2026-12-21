class_name ChallengeData
extends Resource
## Un défi des cabines qui sonnent (Cabines 1/6) : une voix au téléphone
## propose un travail court et chronométré. PayphoneCalls.build en fait une
## MissionData (job « cabine ») selon `kind`. Liste : PayphoneCalls.PATHS.

## Genres de défis.
const CARNAGE := &"carnage"
const DEMOLITION := &"demolition"
const TARGET := &"cible"
const FRAGILE := &"fragile"
const RUSH := &"chrono"
const COPS := &"flics"

@export var id := &""
@export var title := ""
@export var kind := &""
## Ce que dit la voix au téléphone (proposition).
@export_multiline var pitch := ""
## Ce qu'elle dit quand c'est fait.
@export var outro := ""
@export var reward := 500
## Temps imparti (s) ; 0 : calculé (distance / `pace` + marge).
@export var time_limit := 90.0
## Combien (gangsters, voitures).
@export var count := 5
## Arme prêtée (et imposée pour un carnage), rendue à la fin.
@export var weapon := &""
@export var ammo := 0
## Bande à abattre (`requins`, `barracudas`).
@export var style := &"requins"
## Carnage : la bande vient au corps à corps (à la batte).
@export var melee := false
## Livraison : la voiture fournie, et l'état sous lequel la marchandise casse.
@export var vehicle: VehicleData
@export var min_health := 0.8
## Destination (livraison, contre la montre) : un lieu nommé parmi `places`,
## à une distance de la cabine comprise dans `distance` (m).
@export var places := PackedStringArray()
@export var distance := Vector2(350.0, 900.0)
## Allure demandée pour le chrono calculé (m/s).
@export var pace := 13.0
## Flics : étoiles à garder.
@export var stars := 3
## Texte de l'objectif (%d : le nombre, %s : le lieu, selon le genre).
@export var objective := ""
## Raison de l'échec quand le temps est écoulé.
@export var late_text := "Trop tard. La voix a raccroché."


## Le record se compte en temps (le plus court) ; faux : en nombre de fois.
func timed_record() -> bool:
	return kind != COPS
