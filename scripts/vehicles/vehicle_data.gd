class_name VehicleData
extends Resource
## Caractéristiques d'un modèle de véhicule terrestre.
##
## Les valeurs servent le fun avant la simulation : un véhicule se règle ici,
## sans toucher au code. Voir docs/PLAN.md, § 5.1.

enum Drivetrain { FWD, RWD, AWD }

@export var display_name := "Véhicule"
## 0 = pauvre, 1 = moyen, 2 = riche, 3 = spécial (tout-terrain, service...).
@export_range(0, 3) var wealth_tier := 1
## Faux : décor seulement, l'héroïne ne peut pas le prendre.
@export var drivable := true

@export_group("Carrosserie")
## Style du modèle : sedan, wagon, sport, offroad, police, van (camionnette),
## tow (dépanneuse, qui remorque), taxi ; deux-roues : moto, cross
## (moto-cross), scooter ; engins ouverts : quad, buggy, golfcart (voiturette) ;
## services (jalon « Vie ») : garbage (camion poubelle), fire (pompiers), ambulance.
@export var body_style: StringName = &"sedan"
## Retours (4/5) : silhouette du modèle Blender (`models/sources/cars.py`)
## quand elle diffère du style (bug, deuche, cuatro, mini, ds, hatch, combi,
## mehari) ; le jeu ne s'en sert pas, le style décide de tout le reste. Pour
## un aéronef, la cellule (`models/sources/aircraft.py`) et ses cotes
## (HeliModel.SPECS, PlaneModel.SPECS).
@export var shape: StringName = &""
@export var body_color := Color(0.8, 0.8, 0.8)
## Couleurs de la société (dépanneuse) : la peinture du quartier ne s'applique pas.
@export var livery := false
## Engin de la police sans être une voiture de police (le quad de la plage) :
## gyrophare, ni revendu ni repeint, ni demandé à l'export.
@export var police := false
## Sportive de riche : volée sur sa place de parking, elle hurle et fait
## clignoter ses feux (CarAlarm).
@export var alarm := false
## Largeur, hauteur, longueur de la caisse (m).
@export var body_size := Vector3(1.75, 0.62, 4.5)
@export var ground_clearance := 0.3
@export var cabin_size := Vector3(1.6, 0.52, 2.1)
## Décalage de l'habitacle vers l'arrière (+) ou l'avant (-).
@export var cabin_offset_z := 0.2

@export_group("Masse")
@export var mass := 1200.0
## Hauteur du centre de gravité au-dessus du sol (bas = plus stable).
@export var center_of_mass_height := 0.42
## Blindage (J8) : part des dégâts (chocs, balles) qu'il arrête, de 0 à 1.
@export_range(0.0, 1.0) var armor := 0.0

@export_group("Moteur")
@export var power_kw := 110.0
## Force de traction maximale aux roues (N) : la « patate » au démarrage.
@export var max_drive_force := 7000.0
@export var top_speed_kmh := 175.0
@export var reverse_speed_kmh := 30.0
@export var drivetrain: Drivetrain = Drivetrain.FWD
@export var gear_count := 5
@export var idle_rpm := 850.0
@export var redline_rpm := 6000.0
## Sert au son du moteur.
@export var cylinders := 4
## Frein moteur quand on lâche l'accélérateur (N).
@export var engine_brake := 900.0

@export_group("Freins et direction")
@export var brake_force := 14000.0
@export var handbrake_force := 6000.0
@export var max_steer_deg := 34.0
## Vitesse de braquage des roues (rad/s).
@export var steer_rate := 3.2
## Part du braquage gardée à haute vitesse (plus stable).
@export var high_speed_steer := 0.35

@export_group("Roues et suspension")
@export var wheel_radius := 0.33
@export var wheel_width := 0.22
@export var wheelbase := 2.6
@export var track_width := 1.5
## Débattement de la suspension (m).
@export var suspension_rest := 0.3
## Fréquence propre (Hz) : plus haut = plus ferme.
@export var suspension_frequency := 1.8
## Taux d'amortissement (0 = rebondit, 1 = très amorti).
@export var suspension_damping := 0.45
## Barre antiroulis (N par mètre d'écart de compression).
@export var anti_roll := 14000.0

@export_group("Adhérence et assistances")
@export var tire: Surfaces.Tire = Surfaces.Tire.ROAD
## Multiplicateur global d'adhérence (arcade).
@export var grip := 1.25
## Réactivité latérale des pneus (0 à 1).
@export var lateral_response := 0.55
## Adhérence latérale gardée à l'arrière au frein à main (dérapages).
@export var handbrake_grip := 0.3
## Aide à la stabilité en lacet (0 = aucune).
@export var stability := 0.5
## Contrôle de l'assiette en l'air (sauts).
@export var air_control := 1.0
## Appui aérodynamique (colle à la route à haute vitesse).
@export var downforce := 0.5

@export_group("Bateau")
## Bateaux (J7, voir Boat) : l'origine est à la ligne de flottaison ; la coque
## descend à `ground_clearance` (négatif : le tirant d'eau), le pont est à
## `ground_clearance + body_size.y`. `max_drive_force` = poussée de l'hélice.
## Vitesse de lacet à fond de barre (rad/s), atteinte vers TURN_FULL_SPEED.
@export var turn_rate := 1.0
## Le nez se lève en prenant de la vitesse (0 à 1 : coque qui déjauge).
@export var planing := 0.5
## Dérive : vitesse de côté gommée par seconde (grand = sur des rails).
@export var side_grip := 2.0
## Gîte dans les virages (rad au plus).
@export var bank := 0.3
## Figures en l'air (jet-ski) : tonneaux et saltos comptés à l'arrivée.
@export var tricks := false

@export_group("Aéronef")
## Hélicoptères et avions (J7, voir Helicopter et Airplane) : l'origine est au
## sol sous l'appareil (patins, roues), la cabine commence à
## `ground_clearance`. `top_speed_kmh` : vitesse de pointe à plat ;
## `turn_rate` : vitesse de lacet au plus (rad/s).
## Vitesse de montée (m/s) ; la descente en prend 80 % (hélicoptère).
@export var climb_rate := 8.0
## Inclinaison au plus (rad) : l'hélicoptère penche là où il accélère, l'avion
## dans les virages.
@export var max_tilt := 0.38
## Accélération à plat au plus (m/s²) ; l'avion : la poussée à plein gaz.
@export var max_accel := 7.0
## Avion : vitesse de décrochage (km/h ; en dessous, l'aile ne porte plus son
## poids) et envergure (m).
@export var stall_speed_kmh := 80.0
@export var wingspan := 11.0
## Rayon du rotor principal (m) et hauteur de son moyeu au-dessus des patins.
@export var rotor_radius := 4.0
@export var rotor_height := 2.75
## Couleur des bandes et du dessous (la peinture est `body_color`).
@export var accent_color := Color(0.1, 0.1, 0.12)


## Deux-roues : moto, moto-cross, scooter (penchés dans les virages, le
## pilote passe par-dessus le guidon au gros choc).
const TWO_WHEELS: Array[StringName] = [&"moto", &"cross", &"scooter"]
## Engins sans habitacle ni vitres : on voit (et on éjecte) le pilote.
const OPEN_STYLES: Array[StringName] = [&"moto", &"cross", &"scooter", &"quad", &"buggy", &"golfcart"]
## Bateaux (J7) : jet-ski, hors-bord « cigarette », bateau de pêche, vedette.
const BOAT_STYLES: Array[StringName] = [&"jetski", &"cigarette", &"fishing", &"cruiser"]
## Aéronefs (J7) : l'hélicoptère et l'avion léger.
const AIR_STYLES: Array[StringName] = [&"heli", &"avion"]


## Véhicules des services de la ville (jalon « Vie ») : camion poubelle,
## camion de pompiers, ambulance. Pas dans la circulation ordinaire ni à
## l'export ; ils ont leur propre tournée.
const SERVICE_STYLES: Array[StringName] = [&"garbage", &"fire", &"ambulance", &"mixer"]


func is_service() -> bool:
	return body_style in SERVICE_STYLES


## Pompiers et ambulance : gyrophare et sirène.
func is_emergency() -> bool:
	return body_style == &"fire" or body_style == &"ambulance"


## Un véhicule de la police (voiture de patrouille ou quad de la plage).
func is_police() -> bool:
	return police or body_style == &"police"


func two_wheels() -> bool:
	return body_style in TWO_WHEELS


## À califourchon (pose RIDE) : les deux-roues, le quad et le jet-ski.
func straddled() -> bool:
	return two_wheels() or body_style == &"quad" or body_style == &"jetski"


## Sans carrosserie fermée ni vitres (les bateaux aussi : on voit le pilote).
func is_open() -> bool:
	return body_style in OPEN_STYLES or is_boat()


## Un bateau (J7) : il flotte, ne roule pas (voir Boat).
func is_boat() -> bool:
	return body_style in BOAT_STYLES


## Un aéronef (J7) : il vole (voir Helicopter).
func is_aircraft() -> bool:
	return body_style in AIR_STYLES


func is_heli() -> bool:
	return body_style == &"heli"


func is_plane() -> bool:
	return body_style == &"avion"


## Un avion à réaction : pas d'hélice, un autre bruit.
func is_jet() -> bool:
	return is_plane() and shape == &"jet"


## Un avion sur flotteurs (voir Seaplane) : on y monte aussi à la nage.
func has_floats() -> bool:
	return is_plane() and shape == &"hydravion"
