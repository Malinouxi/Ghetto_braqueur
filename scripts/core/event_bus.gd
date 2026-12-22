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

## Une balle touche le décor ou un véhicule (pas une personne) en `position` ;
## `direction` : sens du tir. Les vitres s'en servent pour éclater.
signal bullet_hit(position: Vector3, direction: Vector3, collider: Object)

## Le joueur vient d'apparaître (début de partie, réapparition).
signal player_spawned(player: Node3D)

## Demande de réapparition du joueur au point de départ (menu de debug, chute hors du monde).
signal respawn_requested

## Les réglages ont changé et ont été appliqués.
signal settings_changed

## Le joueur monte dans un véhicule / en descend.
signal vehicle_entered(vehicle: Node3D)
signal vehicle_exited(vehicle: Node3D)
## Un véhicule saute (son épave brûle : les pompiers viennent, Emergencies).
signal vehicle_exploded(vehicle: Node3D)
## Passagère (quelqu'un conduit pour elle) ou de nouveau au volant.
signal seat_changed(passenger: bool)
## Une dépanneuse accroche (vrai) ou lâche (faux) une voiture.
signal tow_changed(truck: Node3D, towing: bool)

## Propose une astuce (`Tutorial.TIPS`) : affichée une fois par partie.
signal tip_requested(id: StringName)

## Texte de l'action possible à proximité (« Voler : Sedanita GL »), vide s'il n'y en a pas.
signal interaction_hint_changed(text: String)

## Menu de debug : faire apparaître un véhicule du catalogue devant le joueur.
signal vehicle_spawn_requested(index: int)

## L'île est générée et construite ; le jeu peut commencer.
signal island_ready(map: RefCounted)

## Le joueur entre dans un autre quartier (ZoneData, ou null en mer).
signal zone_changed(zone: Resource)

## Menu de debug : se téléporter à un lieu nommé de l'île.
signal teleport_requested(landmark: String)

## Bref message affiché au centre de l'écran (« Plouf ! »).
signal toast_requested(text: String)

## La destination ou l'itinéraire du GPS a changé.
signal gps_changed

## L'héroïne s'adresse au comptoir d'une boutique (ShopSite) : le menu d'achat s'ouvre.
signal shop_opened(site: Node3D)
## Devant l'armoire de la planque : ShopMenu montre ses tenues.
signal wardrobe_opened
## Le menu d'achat est refermé ; `ate` : elle a acheté de quoi manger.
signal shop_closed(ate: bool)

## L'héroïne est blessée (`amount` points de vie) par `cause` (« voiture », « chute »...).
signal player_hurt(amount: float, cause: String)
## L'héroïne est morte ; elle se réveille à la planque quelques secondes plus tard.
signal player_died(cause: String)
## Missions (J5) : un donneur propose sa mission (MissionData, MissionGiver).
signal mission_offered(data: Resource, giver: Node3D)
signal mission_started(data: Resource)
## Consigne du moment (vide : aucune).
signal mission_objective(text: String)
## Une réplique (qui, couleur, texte) ; texte vide : plus personne ne parle.
signal dialogue_line(who: String, color: Color, text: String)
signal mission_passed(data: Resource, reward: int)
## Mission ratée (le HUD propose Réessayer / Abandonner).
signal mission_failed(reason: String)
## Mission abandonnée.
signal mission_ended
## Le bipeur sonne (Les Affaires 2/6) : numéro et message (Pager).
signal pager_message(number: String, text: String)

## Arrêtée en voiture à l'atelier de Tío Fredo (Workshop, Vehicle) : le menu s'ouvre.
signal workshop_opened(workshop: Node3D, vehicle: Node3D)
## Une boutique braquée (sac plein ou alarme) : ce qu'elle a emporté.
signal shop_robbed(site: Node3D, cash: int)

## La partie vient d'être sauvegardée (`ok` : l'écriture a réussi).
signal game_saved(ok: bool)

## La police lui passe les menottes (elle ressort ensuite du commissariat).
signal player_arrested
## L'héroïne entre dans l'eau (elle nage) ou en sort (J7).
signal player_swimming(swimming: bool)
## Une grenade a explosé sous l'eau (Cabines 5/6 : la pêche à la dynamite).
signal underwater_blast(position: Vector3, radius: float)

## Elle entre dans un intérieur (Interior) ou en sort (jalon « Intérieurs »).
signal interior_entered(interior: Node3D)
signal interior_exited(interior: Node3D)

@warning_ignore_restore("unused_signal")
