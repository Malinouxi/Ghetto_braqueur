extends Node
## Bus d'événements global.
##
## Les systèmes (police, PNJ, missions, HUD...) communiquent par ces signaux
## sans se connaître directement. Un crime est émis ici ; la police, les témoins
## et les missions l'écoutent chacun de leur côté.

@warning_ignore_start("unused_signal")

## Un stimulus perceptible par les PNJ (coup de feu, explosion, accident...).
signal stimulus_emitted(kind: StringName, position: Vector3, radius: float, source: Node)

## Un délit commis. Le système de police décide s'il a été vu.
signal crime_committed(kind: StringName, position: Vector3, severity: int, offender: Node)

## Le joueur vient d'apparaître (début de partie, réapparition).
signal player_spawned(player: Node3D)

## Demande de réapparition du joueur au point de départ (menu de debug, chute hors du monde).
signal respawn_requested

## Les réglages ont changé et ont été appliqués.
signal settings_changed

## Le joueur monte dans un véhicule / en descend.
signal vehicle_entered(vehicle: Node3D)
signal vehicle_exited(vehicle: Node3D)

## Texte de l'action possible à proximité (« Voler : Sedanita GL »), vide s'il n'y en a pas.
signal interaction_hint_changed(text: String)

## Menu de debug : faire apparaître un véhicule du catalogue devant le joueur.
signal vehicle_spawn_requested(index: int)

@warning_ignore_restore("unused_signal")
