class_name IslandMap
extends RefCounted
## L'île générée : grilles (altitude, quartier, sol, distance à la côte) et
## tout ce qui a été placé (routes, carrefours, bâtiments, places de parking,
## palmiers, lieux nommés). Toutes les questions du jeu passent par ici :
## « quelle altitude ? », « quel quartier ? », « quel sol sous la roue ? ».
##
## La grille est faite de sommets espacés de `cell` mètres ; chaque maille est
## coupée en deux triangles selon la diagonale (i + 1, j) → (i, j + 1) : c'est
## celle du HeightMapShape3D de Jolt (vérifié par un test), reprise par le
## maillage affiché.

## Index de quartier réservé à la mer.
const SEA := 0
## Rayon du mélange des quartiers à leurs frontières (mixed_zone_at), en m.
const MIX_RADIUS := 90.0
## Cases de l'index des chaussées (m) et marge autour de chaque segment.
const ROAD_CELL := 16.0
const ROAD_MARGIN := 3.0
## La chaussée affichée est un peu au-dessus de son tracé (voir IslandBuilder).
const ROAD_LIFT := 0.02
## Bordure des chaussées (m) : le trottoir qu'on voit fait partie du maillage
## de la route, en pente douce du bord de l'asphalte jusqu'à SHOULDER_EDGE
## au-dessus du terrain (enfoncé de ROAD_SINK sous les routes).
const SHOULDER := 1.6
const SHOULDER_EDGE := 0.03

## Toits des bâtiments.
const ROOF_FLAT := 0
const ROOF_PARAPET := 1
const ROOF_PITCHED := 2
## Couronnements (jalon « Monde », BuildingMassing) : pyramide, dôme, flèche
## (pyramide élancée et mât), sheds industriels en dents de scie.
const ROOF_PYRAMID := 3
const ROOF_DOME := 4
const ROOF_SPIRE := 5
const ROOF_SAWTOOTH := 6
## Détails d'un bâtiment (Building.details).
const DETAIL_BALCONIES := 1
const DETAIL_FIRE_ESCAPE := 2
const DETAIL_WALL_AC := 4
const DETAIL_ROOF_AC := 8
const DETAIL_WATER_TANK := 16
const DETAIL_ANTENNA := 32
const DETAIL_STAIRWELL := 64
const DETAIL_DISH := 128
## Marquise au-dessus de la porte d'entrée (centre-ville, beaux quartiers).
const DETAIL_MARQUEE := 256
## Kit architectural (jalon « Monde », étape 2) : groupes de climatisation,
## hélisurface décorative, mât radio en treillis (sur les toits) ; tuyauteries
## en façade, cheminée d'usine, quai de chargement à volets roulants, silos
## (industrie).
const DETAIL_HVAC := 512
const DETAIL_HELIPAD := 1024
const DETAIL_MAST := 2048
const DETAIL_PIPES := 4096
const DETAIL_CHIMNEY := 8192
const DETAIL_DOCK := 16384
const DETAIL_SILOS := 32768
## Grille des fenêtres dessinées par shaders/building.gdshader (à garder égales).
const FLOOR_HEIGHT := 3.2
const WINDOW_SPACING := 3.6

var origin := Vector2.ZERO
var cell := 8.0
## Nombre de sommets en x et en z.
var width := 0
var depth := 0
var heights := PackedFloat32Array()
## Distance signée au rivage (m) : positive sur terre, négative en mer.
var coast := PackedFloat32Array()
## 0 = mer, sinon index + 1 dans `zones`.
var zone_ids := PackedByteArray()
var surfaces := PackedByteArray()
var zones: Array[ZoneData] = []

var roads: Array[Road] = []
var junctions: Array[Junction] = []
var buildings: Array[Building] = []
var parking: Array[ParkingSpot] = []
var palms: Array[Transform3D] = []
## Mobilier urbain et décor (bancs, cabines, lampadaires, serviettes...).
var props: Array[Prop] = []
## Endroits où les PNJ s'arrêtent faire quelque chose (s'asseoir, bronzer...).
var scenario_points: Array[ScenarioPoint] = []
## Lieux nommés : {"name", "position" (Vector3), "yaw"}.
var landmarks: Array[Dictionary] = []
## Supérettes et stands de nourriture.
var shops: Array[Shop] = []
## Commissariat, hôpital.
var services: Array[Service] = []
## Boutiques de décor au rez-de-chaussée des immeubles (vitrine, auvent, enseigne).
var storefronts: Array[Storefront] = []
## Équipements de la rue (voir StreetInfra) : passages piétons, câbles
## électriques, panneaux publicitaires, parkings, grillages et murets.
var crossings: Array[Crossing] = []
var cables: Array[Cable] = []
var billboards: Array[Billboard] = []
var lots: Array[ParkingLot] = []
var fences: Array[Fence] = []
## Tout-terrain (J6, Wilds) : végétation, rochers, tremplins des sauts uniques,
## lieux (WILD_* : position, cap) et portes du rallye.
var plants: Array[Plant] = []
var rocks: Array[Rock] = []
var jumps: Array[Jump] = []
var wild_spots := {}
var rally_gates: Array[RallyGate] = []
## Côte sauvage (jalon « Relief », WildCoast) : grotte et magot, miradors,
## campements des criques.
var wild_coast := {}
## Variation du sol par sommet (0 à 255 : herbe sèche, mousse...), tirée d'un bruit.
var tint := PackedByteArray()
## Port et aérodrome (J6, voir Docks) : boîtes posées (conteneurs, caisses),
## et le reste par lieu dans `port` / `airfield` (grues, cargo, avions...).
var boxes: Array[Box] = []
var port := {}
var airfield := {}
## Plage et marina (J6, voir Seaside) : promenade, postes de maîtres-nageurs,
## paillotes, boucle des policiers à quad ; quai, pontons, bateaux amarrés,
## capitainerie, La Dolce Mafia.
var beach := {}
var marina := {}
## Golf du Flamant Rose (J6, GolfCourse) : trous (départ, green, drapeau,
## bunkers), club-house.
var golf := {}
## L'Îlot des Contrebandiers (J7, Islet) : "jetty" {from, to, width}, "boat"
## {position, yaw, file}, "shack" {position, yaw}, "stash", "crates" (Box),
## "lighthouse" {position}, "guards", "guard_yaws".
var islet := {}
## Hélistations (J7, Helipads) : {"site", "position", "yaw", "radius", "heli",
## "painted"}.
## Les autres appareils posés sur l'île (voir Helipads._more_spots) : {"position",
## "yaw", "file", "afloat" (sur l'eau)}.
var aircraft_spots: Array[Dictionary] = []
var helipads: Array[Dictionary] = []
## Jardins de devant clos d'un muret (StreetInfra) et villas des Hauts (Villas :
## piscine, transats, portail, vigile).
var gardens: Array[Garden] = []
var villas: Array[Dictionary] = []
## Pavillons des Palmiers (Villas) : boîte aux lettres, flamants en plastique.
var pavilions: Array[Dictionary] = []
## Échelles pour sortir de la mer (J7) : quais du port et de la marina, poupe
## de La Dolce Mafia. {"position" : haut, au bord ; "out" : vers l'eau ;
## "bottom" : altitude du pied}.
var ladders: Array[Dictionary] = []
## Bassins au pied des quais (J7) : {"rect" : Rect2 (x, z), "depth" : fond}.
## La grille de 8 m du terrain y fait une pente là où il y a un mur : la nage
## et la flottaison y lisent ce fond-là (Sea.floor_at).
var basins: Array[Dictionary] = []
## La collection (Cabines 2/6, Collectibles) : cassettes pirates
## ({"position", "where"}) et flamants de Don Fortuna.
var cassettes: Array[Dictionary] = []
var fortuna_flamingos: Array[Transform3D] = []
## Chantiers sur les avenues (jalon « Monde ») : `Roadworks.Site`.
var roadworks: Array = []
var graph := RoadGraph.new()

## Segments de chaussée (et carrefours) rangés par case, construit à la demande.
var _road_index := {}
## Tablier des viaducs (jalon « Monde »), rangé comme `_road_index`.
var _deck_index := {}


## Un tronçon de route entre deux carrefours, échantillonné tous les ~4 m.
class Road:
	extends RefCounted
	## En deçà, la rampe repose sur un remblai (terrain aplani comme sous une route).
	const RAISED_FROM := 1.5
	var name := ""
	var type: StringName
	var half_width := 4.5
	var surface: Surfaces.Type = Surfaces.Type.ASPHALT
	var lines := 1
	## Points du milieu de la chaussée, à l'altitude de la chaussée.
	var points := PackedVector3Array()
	## Distance cumulée de chaque point depuis le début.
	var distances := PackedFloat32Array()
	## Longueur à retirer au début et à la fin (recouverte par un carrefour).
	var trim_start := 0.0
	var trim_end := 0.0
	var from_node: StringName
	var to_node: StringName
	## Route nue (l'impasse du port) : ni immeubles, ni mobilier, ni poteaux le
	## long, et les boutiques et services ne s'y installent pas.
	var bare := false
	## Voie rapide (jalon « Monde ») : par endroits sur un viaduc. `lift` :
	## hauteur de la chaussée au-dessus du profil qu'elle aurait au sol, par point.
	var elevated := false
	var lift := PackedFloat32Array()
	## Route au sol qui passe un pont (jalon « Relief », `IslandLayout.BRIDGES`) :
	## `lift` n'est pas nul sur sa portée, et le tablier compte comme le sol.
	var bridge := false
	## Rue ajoutée au jalon « Rues » (`added` du plan) : on s'y gare deux fois
	## moins que sur les grandes rues.
	var added := false

	## Le point `i` est sur le viaduc (le terrain n'est pas aplani dessous).
	func raised(i: int) -> bool:
		return i >= 0 and i < lift.size() and lift[i] > RAISED_FROM

	func length() -> float:
		return distances[distances.size() - 1] if distances.size() > 0 else 0.0

	## Identifiant stable du tronçon (graine des tirages faits le long).
	func key() -> int:
		return ("%s|%s|%s" % [name, from_node, to_node]).hash()


class Junction:
	extends RefCounted
	var node: StringName
	var position := Vector3.ZERO
	var radius := 6.0
	## Feux tricolores (TrafficSignals) : décalage du cycle (< 0 : pas de feux),
	## axe des voies du groupe 0, et feux en panne (orange clignotant).
	var signal_offset := -1.0
	var signal_axis := Vector2.RIGHT
	var signal_broken := false
	## Rond-point (jalon « Monde ») : rayon de l'îlot central (0 : carrefour
	## ordinaire). On tourne autour, l'îlot à gauche.
	var island := 0.0

	func has_signals() -> bool:
		return signal_offset >= 0.0

	func is_roundabout() -> bool:
		return island > 0.0

	## Rayon de la trajectoire des voitures sur l'anneau.
	func ring_lane() -> float:
		return island + (radius - island) * 0.45

	## Groupe de feux d'une branche (`away` : direction qui s'éloigne du carrefour).
	func signal_group(away: Vector2) -> int:
		return 0 if absf(away.dot(signal_axis)) > 0.7 else 1


class Building:
	extends RefCounted
	## Centre de la base (au niveau le plus bas du terrain dessous).
	var position := Vector3.ZERO
	## Largeur (le long de la route), hauteur totale, profondeur.
	var size := Vector3.ONE
	var yaw := 0.0
	var color := Color.WHITE
	var window_size := 0.5
	var zone_index := 0
	## Côté de la façade sur rue : +1 (Z local), -1 (-Z local), 0 si inconnu.
	var front := 0.0
	## 0 : donne sur la rue ; 1, 2... : rangées derrière (au fond des ruelles).
	var row := 0
	## Toit : ROOF_FLAT, ROOF_PARAPET (rebord, toit-terrasse) ou ROOF_PITCHED (tuiles, tôle).
	var roof := ROOF_FLAT
	var roof_color := Color(0.6, 0.3, 0.22)
	## Détails construits avec le bâtiment (DETAIL_*, combinables).
	var details := 0
	## Graine des détails (position des climatiseurs, des réservoirs...).
	var detail_seed := 0
	## Gradin (jalon « Monde ») : index du bâtiment sur le toit duquel il est
	## posé (-1 : posé au sol), et altitude de la grille des fenêtres (celle
	## du pied de l'immeuble, pour que les étages se suivent).
	var base := -1
	var floor_y := 0.0
	## Emprise locale (centre x, z et taille) de ce qui est posé sur le toit
	## (un gradin) : rien d'autre n'y est mis. Taille nulle : rien.
	var upper := Rect2()
	## Toit gardé vide : un hélicoptère y attend (Helipads).
	var kept_clear := false

	## Altitude d'où partent les étages (grille des fenêtres du shader).
	func window_floor() -> float:
		return floor_y if base >= 0 else position.y

	## Hauteur de la base au-dessus de la grille des étages (0 au sol).
	func lift() -> float:
		return position.y - window_floor()

	## Nombre d'étages complets au-dessus du rez-de-chaussée (fenêtres du shader).
	func floors() -> int:
		return maxi(int((size.y - 1.0 - FLOOR_HEIGHT * 0.85) / FLOOR_HEIGHT), 0)

	func transform() -> Transform3D:
		var r := Basis(Vector3.UP, yaw)
		var b := Basis(r.x * size.x, r.y * size.y, r.z * size.z)
		return Transform3D(b, position + Vector3(0, size.y * 0.5, 0))


## Objet de décor posé au sol.
class Prop:
	extends RefCounted
	## lampadaire, banc, cabine, arret_bus, poubelle, bouche_incendie, serviette, parasol.
	var kind: StringName
	var position := Vector3.ZERO
	## Le « devant » de l'objet est son axe -Z (un banc regarde la rue).
	var yaw := 0.0
	var zone_index := 0
	## Feu tricolore : (décalage du cycle, groupe) ; groupe 2 = en panne.
	var traffic_signal := Vector2.ZERO
	## Feu tricolore : son carrefour (index dans `junctions`), ou -1.
	var junction := -1


## Passage piéton en travers d'une branche de carrefour (bandes blanches) et
## ligne d'arrêt sur la voie qui arrive. Repère : milieu du passage, au niveau
## de la chaussée ; `along` = direction de la route (qui s'éloigne du carrefour).
class Crossing:
	extends RefCounted
	var position := Vector3.ZERO
	var along := Vector2.RIGHT
	var half_width := 4.0
	var depth := 3.0
	## Pente de la chaussée le long de `along` (m par m).
	var slope := 0.0
	## Ligne d'arrêt : distance au milieu du passage (côté opposé au carrefour).
	var stop_line := 2.0


## Fil électrique ou téléphonique tendu entre deux points, avec sa flèche (m).
class Cable:
	extends RefCounted
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var sag := 0.6
	var thick := false


## Panneau publicitaire sur deux pieds. Repère : sol entre les pieds, l'affiche
## regarde -Z (la rue).
class Billboard:
	extends RefCounted
	var position := Vector3.ZERO
	var yaw := 0.0
	## Hauteur du bas de l'affiche au-dessus du sol (le plus haut des deux pieds).
	var lift := 3.0
	## Affiche : index dans StreetInfra.ADS.
	var ad := 0
	## Profondeur des pieds sous `position` (terrain en pente).
	var drop := 0.3
	var zone_index := 0


## Parking à ciel ouvert : asphalte posé sur le terrain, places marquées au
## fond. Repère : centre, l'entrée (sans clôture) du côté -Z, face à la rue.
class ParkingLot:
	extends RefCounted
	var position := Vector3.ZERO
	var yaw := 0.0
	## Largeur (le long de la rue) et profondeur.
	var size := Vector2(24, 15)
	var name := ""
	var zone_index := 0

	func transform() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw), position)


## Clôture ou muret en ligne droite, posé sur le terrain de `a` à `b`.
class Fence:
	extends RefCounted
	## grillage, barbele (grillage surmonté de barbelés), muret.
	var kind: StringName = &"grillage"
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var height := 2.2
	var color := Color(0.85, 0.82, 0.74)


## Jardin de devant clos d'un muret avec portillon (StreetInfra).
class Garden:
	extends RefCounted
	## La maison (index dans `buildings`).
	var building := -1
	## Milieu du portillon, au sol.
	var gate := Vector3.ZERO
	## Profondeur (de la façade au muret) et demi-largeur (m).
	var depth := 0.0
	var half_width := 0.0
	var wall_height := 1.8
	var wall_color := Color.WHITE

	## Repère du jardin : origine au centre de la maison (au niveau du sol),
	## X le long de la rue, +Z vers la rue (la façade en z = demi-profondeur
	## de la maison, le muret en z = demi-profondeur + `depth`).
	func frame(house: Building) -> Transform3D:
		var basis := Basis(Vector3.UP, house.yaw + (PI if house.front < 0.0 else 0.0))
		return Transform3D(basis, Vector3(house.position.x, 0.0, house.position.z))


## Plante hors des villes (Wilds) : arbre, buisson, fougère, arbuste, herbes.
class Plant:
	extends RefCounted
	var kind: StringName
	var position := Vector3.ZERO
	var yaw := 0.0
	var scale := 1.0


## Rocher (boule low-poly enfoncée dans le sol, collision convexe).
class Rock:
	extends RefCounted
	## Centre de la sphère (sous le sol d'une partie du rayon).
	var position := Vector3.ZERO
	var radius := 1.0
	var yaw := 0.0
	## Aplatissement (hauteur / rayon).
	var squash := 0.7


## Tremplin d'un saut unique : un plan incliné en bois posé sur le terrain.
## Repère : milieu du bord haut (la lèvre) ; on y monte dans le sens `forward`.
class Jump:
	extends RefCounted
	var position := Vector3.ZERO
	var forward := Vector3.FORWARD
	var length := 7.0
	var width := 3.6
	var height := 1.5
	## Altitude du terrain sous les quatre coins : arrière gauche, arrière
	## droit, avant gauche, avant droit (le plan incliné suit le relief).
	var ground := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var zone_index := 0
	## Tremplin de falaise (WildCoast) : plus large et plus haut ; `sea` : le saut
	## finit dans l'eau, et il compte.
	var cliff := false
	var sea := false

	func right() -> Vector3:
		return Vector3(-forward.z, 0.0, forward.x)

	## Les six coins du coin de bois : [arrière gauche, arrière droit (au sol),
	## avant gauche, avant droit (au sol), lèvre gauche, lèvre droite].
	func corners() -> PackedVector3Array:
		var r := right() * width * 0.5
		var back := position - forward * length
		return PackedVector3Array([
			Vector3(back.x - r.x, ground[0], back.z - r.z), Vector3(back.x + r.x, ground[1], back.z + r.z),
			Vector3(position.x - r.x, ground[2], position.z - r.z), Vector3(position.x + r.x, ground[3], position.z + r.z),
			Vector3(position.x - r.x, ground[2] + height, position.z - r.z),
			Vector3(position.x + r.x, ground[3] + height, position.z + r.z)])


## Boîte posée (conteneur, caisse) : `position` = milieu de la face du bas.
class Box:
	extends RefCounted
	var kind: StringName
	var position := Vector3.ZERO
	var size := Vector3.ONE
	var yaw := 0.0
	var color := Color.WHITE

	func transform() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw), position + Vector3.UP * size.y * 0.5)

	func top() -> float:
		return position.y + size.y


## Porte du rallye : au milieu de la piste, `along` = sens de la course.
class RallyGate:
	extends RefCounted
	var position := Vector3.ZERO
	var along := Vector3.FORWARD
	var half_width := 3.0


## Place qu'un PNJ peut occuper : il s'y tient (pieds à `position`, regard
## vers -Z tourné de `yaw`) dans la pose `pose` (CharacterVisual.Pose).
class ScenarioPoint:
	extends RefCounted
	## banc, arret_bus, cabine, serviette...
	var kind: StringName
	var position := Vector3.ZERO
	var yaw := 0.0
	var pose := 0
	var zone_index := 0
	## Boutique du point (index dans `shops`), ou -1 : on n'y va qu'aux heures d'ouverture.
	var shop := -1
	## À l'intérieur d'un bâtiment : on n'y vient pas à pied depuis le trottoir
	## (on y est déjà en arrivant) et on ressort par `exit`.
	var indoor := false
	var exit := Vector3.ZERO


## Une boutique : supérette (à la place d'un immeuble) ou stand de nourriture
## (au bord du trottoir). Plan et modèle : voir ShopModel.
class Shop:
	extends RefCounted
	## Enseigne : data/shops/<id>.tres.
	var id: StringName
	var kind: StringName
	## Centre, au niveau du plancher ; la façade (-Z local) regarde la rue.
	var position := Vector3.ZERO
	var yaw := 0.0
	## Profondeur du soubassement sous le plancher et hauteur de la marche
	## devant la porte (terrain en pente).
	var foundation := 0.3
	var step := 0.0
	var zone_index := 0
	## Lieu nommé près duquel elle a été placée.
	var landmark := ""

	func transform() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw), position)

	## Le point (x, z) est-il sur son plancher (supérette, station) ?
	func covers(x: float, z: float) -> bool:
		if not ShopModel.has_store(kind):
			return false
		var local := transform().affine_inverse() * Vector3(x, position.y, z)
		var half := ShopModel.SUPERETTE_SIZE * 0.5
		return absf(local.x) <= half.x and absf(local.z) <= half.z


## Service public (commissariat, hôpital) : un bâtiment au fond, une cour
## devant (sur le terrain) qui donne sur la rue. Repère : centre de l'emprise,
## plancher du bâtiment en y = 0, la rue vers -Z.
class Service:
	extends RefCounted
	var kind: StringName
	var name := ""
	var position := Vector3.ZERO
	var yaw := 0.0
	## Profondeur du soubassement sous le plancher (terrain en pente).
	var foundation := 0.3
	var zone_index := 0
	## Dans la cour, devant la porte : c'est là qu'on ressort (on regarde la rue).
	var exit := Vector3.ZERO
	## Plancher où l'on marche (x, z locaux ; vide : on n'entre pas). Banque,
	## bijouterie (J8).
	var floor_rect := Rect2()

	func transform() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw), position)

	## Où l'on réapparaît : devant la porte, face à la rue.
	func exit_transform() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw), exit)


## Vitrine de décor au pied d'un immeuble. Repère : sol au milieu de la vitrine,
## façade en z = 0, la rue vers -Z.
class Storefront:
	extends RefCounted
	var position := Vector3.ZERO
	var yaw := 0.0
	var width := 6.0
	var name := ""
	var awning := Color.WHITE
	var neon := Color.WHITE
	var zone_index := 0
	## Index de l'immeuble dans `buildings`.
	var building := -1


class ParkingSpot:
	extends RefCounted
	var position := Vector3.ZERO
	var yaw := 0.0
	var zone_index := 0
	## Longueur de la place (m) : le long du trottoir, il y a de la marge ; une
	## case de parking est trop courte pour une dépanneuse.
	var length := 8.0
	## Modèle imposé (voiturettes du golf), sinon tiré dans le quartier.
	var model := &""


## Graphe routier pour le GPS : les carrefours sont les points, chaque tronçon
## est une arête dont le coût est sa vraie longueur.
class RoadGraph:
	extends AStar2D
	var node_ids := {}
	var lengths := {}
	## Clé "a:b" (a < b) → points du tronçon de a vers b (PackedVector2Array).
	var polylines := {}
	## Ronds-points (jalon « Monde ») : centre (x, z) → rayon de la voie de
	## l'anneau. Un itinéraire en fait le tour, l'îlot à gauche.
	var rings := {}

	func key(a: int, b: int) -> String:
		return "%d:%d" % [mini(a, b), maxi(a, b)]

	func _compute_cost(from_id: int, to_id: int) -> float:
		return lengths.get(key(from_id, to_id), get_point_position(from_id).distance_to(get_point_position(to_id)))

	## Point du réseau le plus proche : {"key", "low", "high" (identifiants
	## des deux bouts), "index" (segment), "point", "to_low", "to_high"
	## (distances le long de la route jusqu'à chaque bout)}.
	func snap(p: Vector2) -> Dictionary:
		var best := {}
		var best_d2 := INF
		for k: String in polylines:
			var line: PackedVector2Array = polylines[k]
			for i in line.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
				var d2 := q.distance_squared_to(p)
				if d2 < best_d2:
					best_d2 = d2
					best = {"key": k, "index": i, "point": q}
		if best.is_empty():
			return best
		var ends := (best["key"] as String).split(":")
		best["low"] = ends[0].to_int()
		best["high"] = ends[1].to_int()
		var line: PackedVector2Array = polylines[best["key"]]
		var along := 0.0
		for i in best["index"]:
			along += line[i].distance_to(line[i + 1])
		along += line[best["index"]].distance_to(best["point"])
		var total := 0.0
		for i in line.size() - 1:
			total += line[i].distance_to(line[i + 1])
		best["to_low"] = along
		best["to_high"] = total - along
		return best

	## Morceau de tronçon entre le point accroché et l'un de ses bouts,
	## dans le sens point → bout.
	func _partial(s: Dictionary, toward_low: bool) -> PackedVector2Array:
		var line: PackedVector2Array = polylines[s["key"]]
		var out := PackedVector2Array([s["point"]])
		if toward_low:
			for i in range(s["index"], -1, -1):
				out.append(line[i])
		else:
			for i in range(s["index"] + 1, line.size()):
				out.append(line[i])
		return out

	func _path_cost(ids: PackedInt64Array) -> float:
		var cost := 0.0
		for i in range(1, ids.size()):
			cost += _compute_cost(ids[i - 1], ids[i])
		return cost

	## Itinéraire routier entre deux positions (plan horizontal x, z) : on
	## rejoint la route la plus proche, on suit le réseau, et on finit sur la
	## route la plus proche de l'arrivée.
	func route(from: Vector2, to: Vector2) -> PackedVector2Array:
		var result := PackedVector2Array()
		var s := snap(from)
		var e := snap(to)
		if s.is_empty() or e.is_empty():
			return result
		if s["key"] == e["key"]:
			# Même tronçon : on le suit directement d'un point à l'autre.
			var line: PackedVector2Array = polylines[s["key"]]
			result.append(s["point"])
			if s["index"] < e["index"]:
				for i in range(s["index"] + 1, e["index"] + 1):
					result.append(line[i])
			elif s["index"] > e["index"]:
				for i in range(s["index"], e["index"], -1):
					result.append(line[i])
			result.append(e["point"])
			return result
		var best_cost := INF
		var best_ids := PackedInt64Array()
		var best_start := true
		var best_end := true
		for start_low in [true, false]:
			var a: int = s["low"] if start_low else s["high"]
			var cost_a: float = s["to_low"] if start_low else s["to_high"]
			for end_low in [true, false]:
				var b: int = e["low"] if end_low else e["high"]
				var cost_b: float = e["to_low"] if end_low else e["to_high"]
				var ids := get_id_path(a, b)
				if ids.is_empty():
					continue
				var cost := cost_a + _path_cost(ids) + cost_b
				if cost < best_cost:
					best_cost = cost
					best_ids = ids
					best_start = start_low
					best_end = end_low
		if best_ids.is_empty():
			return result
		result.append_array(_partial(s, best_start))
		for i in range(1, best_ids.size()):
			var line: PackedVector2Array = polylines.get(key(best_ids[i - 1], best_ids[i]), PackedVector2Array())
			if line.is_empty():
				result.append(get_point_position(best_ids[i]))
				continue
			# Les points sont rangés du plus petit identifiant au plus grand.
			if best_ids[i - 1] > best_ids[i]:
				line = line.duplicate()
				line.reverse()
			result.append_array(line.slice(1))
		var tail := _partial(e, best_end)
		tail.reverse()
		result.append_array(tail.slice(1))
		return around_rings(result)

	## L'itinéraire contourne l'îlot des ronds-points : les points dans
	## l'anneau sont remplacés par un arc (sens de la circulation : l'îlot à
	## gauche, l'angle atan2(z, x) diminue).
	func around_rings(line: PackedVector2Array) -> PackedVector2Array:
		if rings.is_empty() or line.size() < 3:
			return line
		var out := line
		for c: Vector2 in rings:
			var r: float = rings[c]
			var first := -1
			var last := -1
			for i in out.size():
				if out[i].distance_to(c) < r * 1.15:
					if first < 0:
						first = i
					last = i
			if first <= 0 or last >= out.size() - 1:
				continue
			var a_in := (out[first - 1] - c).angle()
			var a_out := (out[last + 1] - c).angle()
			var sweep := fposmod(a_in - a_out, TAU)
			if sweep < 0.2:
				sweep += TAU
			var arc := PackedVector2Array()
			var steps := maxi(ceili(sweep / 0.4), 2)
			for k in steps + 1:
				arc.append(c + Vector2.from_angle(a_in - sweep * k / steps) * r)
			var next := out.slice(0, first)
			next.append_array(arc)
			next.append_array(out.slice(last + 1))
			out = next
		return out

	## Longueur d'une polyligne (m).
	static func length_of(line: PackedVector2Array) -> float:
		var total := 0.0
		for i in range(1, line.size()):
			total += line[i - 1].distance_to(line[i])
		return total


func setup(grid_origin: Vector2, cell_size: float, cells: Vector2i) -> void:
	origin = grid_origin
	cell = cell_size
	width = cells.x + 1
	depth = cells.y + 1
	var n := width * depth
	heights.resize(n)
	coast.resize(n)
	zone_ids.resize(n)
	surfaces.resize(n)


func index(i: int, j: int) -> int:
	return j * width + i


func vertex_position(i: int, j: int) -> Vector2:
	return origin + Vector2(i, j) * cell


func size_meters() -> Vector2:
	return Vector2(width - 1, depth - 1) * cell


## Altitude du terrain (m), interpolée exactement comme les triangles affichés.
func height_at(x: float, z: float) -> float:
	var gx := (x - origin.x) / cell
	var gz := (z - origin.y) / cell
	if gx < 0.0 or gz < 0.0 or gx >= width - 1 or gz >= depth - 1:
		return -30.0
	var i := int(gx)
	var j := int(gz)
	var u := gx - i
	var v := gz - j
	var k := j * width + i
	var h00 := heights[k]
	var h10 := heights[k + 1]
	var h01 := heights[k + width]
	var h11 := heights[k + width + 1]
	if u + v <= 1.0:
		return h00 + u * (h10 - h00) + v * (h01 - h00)
	return h11 + (1.0 - u) * (h01 - h11) + (1.0 - v) * (h10 - h11)


func _nearest(x: float, z: float) -> int:
	var i := clampi(roundi((x - origin.x) / cell), 0, width - 1)
	var j := clampi(roundi((z - origin.y) / cell), 0, depth - 1)
	return j * width + i


## Index du quartier (0 = mer).
func zone_index_at(x: float, z: float) -> int:
	return zone_ids[_nearest(x, z)]


## Quartier à cet endroit, ou null en mer.
func zone_at(x: float, z: float) -> ZoneData:
	var id := zone_index_at(x, z)
	return zones[id - 1] if id > 0 else null


## D'où vient quelqu'un qu'on croise ici (J6) : près d'une frontière, une
## partie des passants et des voitures vient du quartier voisin. On prend le
## quartier d'un point tiré au hasard à moins de MIX_RADIUS m : à la frontière,
## une personne sur deux environ vient d'à côté, plus du tout à MIX_RADIUS m.
## En mer, ou si le voisin n'a ni passants ni voitures, c'est le quartier d'ici.
func mixed_zone_at(x: float, z: float, rng: RandomNumberGenerator) -> ZoneData:
	var here := zone_at(x, z)
	var angle := rng.randf() * TAU
	var r := sqrt(rng.randf()) * MIX_RADIUS
	var other := zone_at(x + cos(angle) * r, z + sin(angle) * r)
	if here == null or other == null or other.pedestrian_styles.is_empty() or other.vehicle_weights.is_empty():
		return here
	return other


func surface_at(x: float, z: float) -> Surfaces.Type:
	return surfaces[_nearest(x, z)] as Surfaces.Type


func coast_distance_at(x: float, z: float) -> float:
	return coast[_nearest(x, z)]


func is_land(x: float, z: float) -> bool:
	return coast_distance_at(x, z) > 0.0


## Le service de ce genre (&"commissariat", &"hopital"), ou null.
func service(kind: StringName) -> Service:
	for svc in services:
		if svc.kind == kind:
			return svc
	return null


func landmark(name: String) -> Dictionary:
	for l in landmarks:
		if l["name"] == name:
			return l
	return {}


## Distance au bord de la chaussée la plus proche (négative : sur l'asphalte)
## et altitude de la chaussée à cet endroit. Exact jusqu'à ROAD_MARGIN mètres
## du bord ; au-delà, renvoie (INF, NAN).
func road_clearance_at(x: float, z: float) -> Vector2:
	if _road_index.is_empty():
		index_roads()
	var p := Vector2(x, z)
	var best := Vector2(INF, NAN)
	for seg: Array in _road_index.get(Vector2i(floori(x / ROAD_CELL), floori(z / ROAD_CELL)), []):
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var a2 := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - a2
		var t := clampf((p - a2).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(a2 + ab * t) - float(seg[2])
		if d < best.x:
			best = Vector2(d, lerpf(a.y, b.y, t) + ROAD_LIFT)
	return best


## Altitude du sol en tenant compte des chaussées (le terrain est un peu
## enfoncé dessous) : pour poser quelqu'un sur la route.
func ground_at(x: float, z: float) -> float:
	var floor_y := shop_floor_at(x, z)
	if not is_nan(floor_y):
		return floor_y
	floor_y = building_floor_at(x, z)
	if not is_nan(floor_y):
		return floor_y
	return walk_height_at(x, z)


## Altitude où l'on marche dehors : le terrain, la chaussée, ou la bordure en
## pente qui sert de trottoir (sans ça, les pieds des passants s'enfonçaient
## de 5 à 15 cm dans le trottoir).
func walk_height_at(x: float, z: float) -> float:
	var h := height_at(x, z)
	var road := road_clearance_at(x, z)
	if road.x <= 0.0:
		return maxf(h, road.y)
	if road.x < SHOULDER:
		var drop := (ROAD_LIFT + IslandGenerator.ROAD_SINK - SHOULDER_EDGE) * road.x / SHOULDER
		return maxf(h, road.y - drop)
	return h


## Altitude du plancher d'un bâtiment où l'on entre (banque, bijouterie) en
## (x, z), ou NAN dehors.
func building_floor_at(x: float, z: float) -> float:
	if _floors.is_empty() and not services.is_empty():
		_floors.append(null)
		for svc in services:
			if svc.floor_rect.size.x > 0.0:
				_floors.append(svc)
	for i in range(1, _floors.size()):
		var svc: Service = _floors[i]
		var dx := x - svc.position.x
		var dz := z - svc.position.z
		if dx * dx + dz * dz > 900.0:
			continue
		var c := cos(svc.yaw)
		var s := sin(svc.yaw)
		# Repère du bâtiment : x' = x·cos − z·sin, z' = x·sin + z·cos.
		var local := Vector2(dx * c - dz * s, dx * s + dz * c)
		if svc.floor_rect.has_point(local):
			return svc.position.y
	return NAN


var _floors: Array = []


## Altitude du plancher de la supérette en (x, z), ou NAN dehors.
func shop_floor_at(x: float, z: float) -> float:
	for shop in shops:
		if absf(shop.position.x - x) < 8.0 and absf(shop.position.z - z) < 8.0 and shop.covers(x, z):
			return shop.position.y
	return NAN


## (Re)construit l'index des chaussées (une fois les routes posées).
func index_roads() -> void:
	_road_index.clear()
	_deck_index.clear()
	for road in roads:
		for i in range(1, road.points.size()):
			# Le tablier d'un viaduc n'est pas le sol : on marche dessous.
			if road.raised(i - 1) or road.raised(i):
				_index_segment(road.points[i - 1], road.points[i], road.half_width + SHOULDER, true)
				# Un pont porte la route et ses trottoirs : c'est le sol.
				if not road.bridge:
					continue
			_index_segment(road.points[i - 1], road.points[i], road.half_width)
	for j in junctions:
		_index_segment(j.position, j.position, j.radius)
	# Jamais vide après coup, même sans route : pas de reconstruction à chaque appel.
	_road_index[Vector2i(1 << 30, 1 << 30)] = []


## Altitude de la chaussée d'un viaduc au-dessus de (x, z), ou NAN.
func deck_above(x: float, z: float) -> float:
	if _road_index.is_empty():
		index_roads()
	var p := Vector2(x, z)
	var best := NAN
	for seg: Array in _deck_index.get(Vector2i(floori(x / ROAD_CELL), floori(z / ROAD_CELL)), []):
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var a2 := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - a2
		var t := clampf((p - a2).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		if p.distance_to(a2 + ab * t) < float(seg[2]):
			var y := lerpf(a.y, b.y, t) + ROAD_LIFT
			best = y if is_nan(best) else maxf(best, y)
	return best


func _index_segment(a: Vector3, b: Vector3, half_width: float, deck := false) -> void:
	var index := _deck_index if deck else _road_index
	var reach := half_width + ROAD_MARGIN
	var lo := Vector2i(floori((minf(a.x, b.x) - reach) / ROAD_CELL), floori((minf(a.z, b.z) - reach) / ROAD_CELL))
	var hi := Vector2i(floori((maxf(a.x, b.x) + reach) / ROAD_CELL), floori((maxf(a.z, b.z) + reach) / ROAD_CELL))
	for cz in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var cell := Vector2i(cx, cz)
			if not index.has(cell):
				index[cell] = []
			index[cell].append([a, b, half_width])
