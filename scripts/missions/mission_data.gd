class_name MissionData
extends Resource
## Une mission : qui la donne, sa présentation, ses étapes (MissionStep),
## sa récompense. Fichiers dans data/missions/, listés dans MissionCatalog.
##
## Les répliques s'écrivent « qui|texte » (qui : un donneur de
## MissionCatalog.GIVERS ou « marisol »).

@export var id: StringName
@export var title := ""
## Donneur (MissionCatalog.GIVERS).
@export var giver: StringName
## Acte de l'histoire (0 : mission annexe).
@export var act := 1
## Ce qu'il dit pour la proposer (panneau Accepter / Plus tard).
@export_multiline var pitch := ""
## Répliques une fois la mission acceptée, puis à la fin.
@export var intro := PackedStringArray()
@export var outro := PackedStringArray()
## Étapes, dans l'ordre (MissionStep).
@export var steps: Array = []
@export var reward := 0
## Récompense annoncée dans la proposition, si ce n'est pas la vraie (un
## piège : acte 2) ; 0 : `reward`.
@export var promised := 0
## Pendant la mission, Lebœuf ne répond pas (Bribe) : sa réplique de répondeur.
@export var no_bribe := ""
## Missions à avoir faites avant (identifiants).
@export var requires: Array[StringName] = []
## Job répétable (« taxi », « livraison ») : construit par Jobs, sans
## progression de l'histoire. Vide : mission de l'histoire.
@export var job: StringName
## Rang atteint en la réussissant (MissionCatalog.RANKS ; 0 : pas de promotion).
@export var promotes := 0
## Faux : ratée, pas de « Réessayer » (un raid sur ses affaires) : la
## mission s'arrête et `mission_ended` est émis, la raison en toast.
@export var retry := true
## Faux : pas de bandeau du titre au départ (le bipeur l'annonce déjà).
@export var start_banner := true
## Heures où le donneur la propose (début, fin ; fin < début : la nuit).
@export var hours := Vector2(0.0, 24.0)


func flag() -> String:
	return "mission_%s" % id


func is_done() -> bool:
	return bool(GameState.flags.get(flag(), false))


func is_unlocked() -> bool:
	for other in requires:
		if not GameState.flags.get("mission_%s" % other, false):
			return false
	return true


## Proposée à cette heure ?
func open_at(hour: float) -> bool:
	if hours.x <= hours.y:
		return hour >= hours.x and hour < hours.y
	return hour >= hours.x or hour < hours.y
