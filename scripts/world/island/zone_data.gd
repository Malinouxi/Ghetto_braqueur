class_name ZoneData
extends Resource
## Un quartier de l'île : relief, sol, bâtiments, voitures garées, police.
##
## La richesse pilote ce qu'on voit : bâtiments, couleurs et modèles des
## voitures garées, et plus tard PNJ, trafic et vitesse de la police.

@export var id: StringName
@export var display_name := ""
## 0 = misère, 1 = opulence.
@export_range(0.0, 1.0) var wealth := 0.5
## Couleur sur le radar et la carte.
@export var map_color := Color(0.5, 0.5, 0.5)

@export_group("Relief et sol")
## Altitude moyenne du quartier (m).
@export var base_height := 4.0
## Largeur de la pente entre la mer et l'altitude du quartier (m) : grande pour
## une plage douce, petite pour une falaise ou un quai.
@export var beach_width := 40.0
## Amplitude des bosses (m).
@export var relief := 1.0
@export var ground: Surfaces.Type = Surfaces.Type.GRASS
## Teinte du sol (herbe grillée du ghetto, gazon des riches...).
@export var ground_color := Color(0.4, 0.58, 0.28)
## Le bord de mer de ce quartier est une plage de sable.
@export var sandy_shore := true

@export_group("Bâtiments")
## Probabilité de construire sur chaque terrain le long des routes.
@export_range(0.0, 1.0) var building_chance := 0.0
## Largeur de façade, profondeur et hauteur (min, max) en mètres.
@export var building_width := Vector2(10, 20)
@export var building_depth := Vector2(10, 16)
@export var building_height := Vector2(4, 9)
## Espace entre deux bâtiments (min, max).
@export var building_gap := Vector2(2, 6)
## Retrait par rapport au bord de la route.
@export var building_setback := 3.0
## Probabilité qu'un bâtiment soit une tour (hauteur × 2 à 3).
@export_range(0.0, 1.0) var tower_chance := 0.0
@export var building_colors := PackedColorArray([Color(0.8, 0.78, 0.72)])
## Largeur relative des fenêtres (0 = aucune) ; ghetto : petites, riches : baies.
@export_range(0.0, 1.0) var window_size := 0.5
## Rangées d'immeubles derrière celles qui donnent sur la rue (0 : aucune).
@export_range(0, 3) var back_rows := 0
## Probabilité de bâtir chaque emplacement d'une rangée arrière.
@export_range(0.0, 1.0) var back_row_chance := 0.0
## Largeur des ruelles entre deux rangées (min, max).
@export var alley_width := Vector2(3.0, 5.0)
## Cœur des pâtés de maisons (loin des rues) : probabilité de bâtir chaque
## emplacement libre (environ tous les 14 m).
@export_range(0.0, 1.0) var infill_chance := 0.0
## Toits en pente (tuiles, tôle) sur les bâtiments bas (au plus 3 étages).
@export_range(0.0, 1.0) var pitched_roof_chance := 0.0
@export var roof_colors := PackedColorArray([Color(0.62, 0.3, 0.22)])
## Toits plats à rebord (toit-terrasse) plutôt que nus.
@export_range(0.0, 1.0) var parapet_chance := 0.6
## Façades : balcons, escaliers de secours, climatiseurs aux fenêtres.
@export_range(0.0, 1.0) var balcony_chance := 0.0
@export_range(0.0, 1.0) var fire_escape_chance := 0.0
@export_range(0.0, 1.0) var wall_ac_chance := 0.0
## Encombrement des toits plats : climatiseurs, réservoirs, antennes, paraboles.
@export_range(0.0, 1.0) var roof_clutter := 0.4
## Réservoirs d'eau en bois sur les toits (ghetto, centre-ville).
@export_range(0.0, 1.0) var water_tank_chance := 0.0

@export_group("Architecture")
## Jalon « Monde » (BuildingMassing) : immeubles en gradins. Part des
## immeubles d'au moins `setback_floors` étages qui portent un ou deux étages
## en retrait (terrasse côté rue), comme les tours des années 30.
@export_range(0.0, 1.0) var setback_chance := 0.0
@export var setback_floors := 5
## Part des toits plats des immeubles hauts (au moins `setback_floors`
## étages) coiffés d'un couronnement, tiré dans `crown_styles` : « pyramide »,
## « dome », « fleche ».
@export_range(0.0, 1.0) var crown_chance := 0.0
@export var crown_styles := PackedStringArray(["pyramide"])
## Part des bâtiments bas et larges (au plus 3 étages, 14 m de façade) couverts
## de sheds en dents de scie (port, aérodrome).
@export_range(0.0, 1.0) var sawtooth_chance := 0.0
## Part des immeubles sur rue dont la porte a une marquise (auvent plat sur
## deux poteaux, éclairé par en dessous la nuit).
@export_range(0.0, 1.0) var marquee_chance := 0.0
## Kit architectural (étape 2), parts des immeubles concernés : groupes de
## climatisation sur les toits plats des immeubles hauts, hélisurface sur les
## tours (au moins `HELIPAD_FLOORS` étages, toit plat), mât radio en treillis ;
## tuyauteries en façade, cheminée d'usine (sur les sheds), quai de
## chargement à l'arrière, silos.
@export_range(0.0, 1.0) var hvac_chance := 0.0
@export_range(0.0, 1.0) var helipad_chance := 0.0
@export_range(0.0, 1.0) var mast_chance := 0.0
@export_range(0.0, 1.0) var pipes_chance := 0.0
@export_range(0.0, 1.0) var chimney_chance := 0.0
@export_range(0.0, 1.0) var loading_dock_chance := 0.0
@export_range(0.0, 1.0) var silo_chance := 0.0

@export_group("Voitures garées")
## Probabilité d'une place occupée tous les ~12 m de trottoir.
@export_range(0.0, 1.0) var parking_chance := 0.0
## Poids de chaque modèle du catalogue (nom du fichier .tres sans extension).
@export var vehicle_weights := {}
@export var vehicle_colors := PackedColorArray()

@export_group("Décor")
## Palmiers le long des routes, tous les ~15 m.
@export_range(0.0, 1.0) var palm_chance := 0.0
## Néons (refonte « Rétro », NeonSigns) : probabilité qu'un bâtiment sur rue
## porte une enseigne, ses mots (lettres A à Z, 7 au plus), ses couleurs.
@export_range(0.0, 1.0) var neon_signs := 0.0
@export var neon_words := PackedStringArray()
@export var neon_colors := PackedColorArray([Color(1.0, 0.2, 0.6), Color(0.1, 0.9, 1.0)])
## Part des lettres en mauvais état (qui grésillent ou sont mortes).
@export_range(0.0, 1.0) var neon_broken := 0.0
## Rubans de néon le long du toit des bâtiments hauts sur rue (hôtels).
@export_range(0.0, 1.0) var neon_strips := 0.0
## Teinte de la lumière des lampadaires au sol (sodium orange au ghetto).
@export var lamp_tint := Color(1.0, 0.72, 0.4)
## Spots colorés au pied des palmiers, la nuit (couleurs des néons).
@export_range(0.0, 1.0) var palm_spots := 0.0

@export_group("Vie des rues")
## Piétons pour 100 m de trottoir, en journée.
@export var pedestrian_density := 0.0
## Styles des passants (voir CharacterLook.random) : ghetto, moyen, riche,
## plage, affaires. Tiré au hasard pour chaque passant.
@export var pedestrian_styles := PackedStringArray(["moyen"])
## Part des passants encore dehors la nuit (0 à 1).
@export_range(0.0, 1.0) var night_life := 0.3
## Voitures en circulation pour 100 m de route, en journée.
@export var traffic_density := 0.0
## Mobilier urbain (bancs, cabines, lampadaires, arrêts de bus) : 0 = aucun.
@export_range(0.0, 1.0) var furniture := 0.0
## Ce qu'un passant a dans les poches ($, min et max) : on le ramasse s'il est renversé.
@export var pocket_money := Vector2i(2, 12)

@export_group("Habillage")
## Part des immeubles avec une boutique au rez-de-chaussée (vitrine, auvent, enseigne).
@export_range(0.0, 1.0) var storefront_chance := 0.0
## Enseignes possibles (tirées sans répétition tant qu'il en reste).
@export var storefront_names := PackedStringArray()
## Saleté : tags sur les murs, sacs poubelle, épaves de voitures (0 = propre).
@export_range(0.0, 1.0) var grime := 0.0
## Décor des trottoirs (refonte « Rétro ») : part des vitrines avec un étal
## de fruits, une terrasse de café, un kiosque à journaux.
@export_range(0.0, 1.0) var stall_chance := 0.0
@export_range(0.0, 1.0) var terrace_chance := 0.0
@export_range(0.0, 1.0) var kiosk_chance := 0.0
## Part des immeubles avec du linge qui sèche en façade.
@export_range(0.0, 1.0) var laundry := 0.0
## Vie des trottoirs (jalon « Vie ») : groupes qui discutent, tables de
## dominos, perrons où s'asseoir (part des immeubles), gens adossés aux murs
## (part des immeubles), boombox.
@export_range(0.0, 1.0) var talk_groups := 0.0
@export_range(0.0, 1.0) var domino_tables := 0.0
@export_range(0.0, 1.0) var stoops := 0.0
@export_range(0.0, 1.0) var wall_leaners := 0.0
@export_range(0.0, 1.0) var boomboxes := 0.0
## Ruelles entre deux immeubles sur rue (jalon « Monde ») : part de celles qui
## ont une benne, des palettes ; part de celles qui ont une rampe de planches.
@export_range(0.0, 1.0) var alley_clutter := 0.0
@export_range(0.0, 1.0) var alley_ramps := 0.0

@export_group("Équipements de la rue")
## Part des rues qui ont une ligne électrique (poteaux en bois et câbles) ; 0 :
## réseau enterré (beaux quartiers).
@export_range(0.0, 1.0) var power_lines := 0.0
## Feux tricolores en panne (orange clignotant) : on passe chacun son tour.
@export var broken_signals := false
## Panneaux publicitaires le long des grands axes (0 = aucun).
@export_range(0.0, 1.0) var billboards := 0.0
## Parkings à ciel ouvert dans les terrains libres au bord des rues.
@export_range(0.0, 1.0) var parking_lots := 0.0
## Terrains vagues clôturés au bord des rues (grillage ; avec barbelés si
## `barbed_wire`).
@export_range(0.0, 1.0) var fences := 0.0
@export var barbed_wire := false
## Jardins de devant fermés par un muret (avec un portillon).
@export_range(0.0, 1.0) var garden_walls := 0.0
@export var wall_height := 1.1
@export var wall_colors := PackedColorArray([Color(0.9, 0.86, 0.76)])

@export_group("Police")
## Délai avant l'arrivée des renforts (s) quand on la recherche : lente au
## ghetto, éclair chez les riches. Les patrouilles déjà là réagissent tout de suite.
@export var police_response_s := 12.0
## Voitures de patrouille qui circulent dans le quartier (autour de l'héroïne).
@export var police_patrols := 0
## Policiers qui patrouillent à pied sur les trottoirs.
@export var police_foot := 0


## Tire un modèle de voiture selon les poids du quartier (nom de fichier ou "").
func pick_vehicle(rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for weight: float in vehicle_weights.values():
		total += weight
	if total <= 0.0:
		return ""
	var roll := rng.randf() * total
	for key: String in vehicle_weights:
		roll -= float(vehicle_weights[key])
		if roll <= 0.0:
			return key
	return vehicle_weights.keys().back()


func pick_vehicle_color(rng: RandomNumberGenerator) -> Color:
	if vehicle_colors.is_empty():
		return Color(-1, 0, 0)
	return vehicle_colors[rng.randi() % vehicle_colors.size()]
