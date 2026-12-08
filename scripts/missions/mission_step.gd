class_name MissionStep
extends Resource
## Une étape de mission, réutilisable (aller à, voler, livrer...). Les
## sous-classes sont dans scripts/missions/steps/.
##
## Déroulé : `begin()` une fois, puis `tick()` à chaque image de physique
## jusqu'à DONE ou FAILED (raison dans `run.fail_reason`), puis `finish()`.

enum Result { RUNNING, DONE, FAILED }

## Consigne affichée (ex. « Vole la Vendetta Turbo »).
@export var text := ""
## Répliques au début de l'étape (« qui|texte »).
@export var lines := PackedStringArray()
## On reprend ici après un échec (« Réessayer »).
@export var checkpoint := false


func begin(_run: MissionRun) -> void:
	pass


func tick(_run: MissionRun, _delta: float) -> Result:
	return Result.DONE


func finish(_run: MissionRun) -> void:
	pass


## Consigne du moment (peut changer : « Sème les flics d'abord ! »).
func objective(_run: MissionRun) -> String:
	return text


## Où aller (GPS, radar, repère au sol) ; Vector3.INF : nulle part.
func target(_run: MissionRun) -> Vector3:
	return Vector3.INF


## Rayon du repère au sol (0 : une flèche au-dessus d'un véhicule).
func target_radius(_run: MissionRun) -> float:
	return 0.0
