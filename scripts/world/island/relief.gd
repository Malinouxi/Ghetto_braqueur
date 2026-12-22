class_name Relief
extends RefCounted
## Relief de l'île (jalon « Relief »), par-dessus l'altitude des quartiers :
## - `CITY_HILLS` : collines douces que les rues suivent (ghetto, Palmiers, Les
##   Hauts). La même bosse s'ajoute au terrain et au profil des routes, après
##   son lissage : la rue monte, le carrefour est plat, la rue redescend. Elles
##   évitent les boutiques et les bâtiments publics, qui n'ont pas bougé ;
## - `WILD_HILLS` : crêtes et collines raides hors des routes (autour du volcan,
##   de la carrière, derrière les villas), effacées près de chaque route
##   (`_keep` : distance aux routes du plan) ;
## - les ravines du volcan et le barranco qui descend à la calanque du pont ;
## - la côte sauvage du nord et de l'est : plateau relevé, falaises, et des
##   criques de sable au fond des calanques (`COVES`).
## Tout est calculé par tampons locaux (jamais toute la grille par bosse).

const L := preload("res://scripts/world/island/island_layout.gd")

## Collines des villes : [centre, rayons (x, z), hauteur (m)]. Pente maximale
## d'une bosse : 1,57 × hauteur / rayon.
const CITY_HILLS := [
	# Cerro del Tiburón, au nord du ghetto.
	[Vector2(-550, -245), Vector2(200, 210), 17.0],
	# Le bas du ghetto, derrière le QG des Requins.
	[Vector2(-650, 445), Vector2(135, 140), 11.0],
	# Loma del Loro, à l'ouest des Palmiers.
	[Vector2(-300, -190), Vector2(178, 235), 16.0],
	# Alto de la Guayaba : le rond-point de l'Avenida Central est à son sommet.
	[Vector2(355, -150), Vector2(162, 210), 14.0],
	# Les Hauts : la grande colline du Chemin des Villas, et celle du Yacht.
	[Vector2(820, -345), Vector2(270, 225), 24.0],
	[Vector2(1085, 65), Vector2(175, 185), 15.0],
]

## Collines sauvages : [centre, rayons, hauteur, cap de l'ellipse (rad)].
const WILD_HILLS := [
	# Cerro del Mirador, dans la boucle du Chemin des Villas.
	[Vector2(790, -262), Vector2(118, 108), 22.0, 0.0],
	[Vector2(985, -330), Vector2(80, 60), 12.0, 0.5],
	[Vector2(1000, 60), Vector2(75, 70), 9.0, 0.0],
	# Entre le port, la carrière et le volcan.
	[Vector2(-430, -575), Vector2(175, 95), 36.0, 0.25],
	[Vector2(-215, -520), Vector2(95, 80), 22.0, 0.0],
	[Vector2(-560, -790), Vector2(120, 85), 30.0, -0.2],
	[Vector2(-745, -690), Vector2(95, 85), 20.0, 0.0],
	[Vector2(-300, -845), Vector2(120, 75), 32.0, 0.3],
	[Vector2(-740, -465), Vector2(105, 80), 18.0, 0.0],
	[Vector2(-520, -490), Vector2(90, 70), 16.0, 0.0],
	# Entre la jungle et Les Hauts.
	[Vector2(790, -520), Vector2(120, 75), 26.0, 0.4],
	[Vector2(560, -430), Vector2(80, 95), 18.0, 0.0],
	# Têtes des caps du nord et de l'est.
	[Vector2(-400, -1075), Vector2(90, 75), 12.0, 0.0],
	[Vector2(0, -1095), Vector2(90, 70), 14.0, 0.0],
	[Vector2(530, -1075), Vector2(85, 85), 15.0, 0.0],
	[Vector2(790, -985), Vector2(75, 70), 12.0, 0.0],
	[Vector2(975, -850), Vector2(85, 85), 14.0, 0.0],
	[Vector2(1270, -430), Vector2(75, 90), 13.0, 0.0],
	[Vector2(1290, 215), Vector2(60, 80), 8.0, 0.0],
]

## Une colline sauvage (ou une ravine) n'agit pas à moins de KEEP.x m de l'axe
## d'une route, et pleinement au-delà de KEEP.y.
const KEEP := Vector2(16.0, 62.0)
## Lieux posés à la main que les collines sauvages laissent tranquilles :
## [centre, rayon].
const CALM_SPOTS := [
	[Vector2(200, -1064), 22.0], [L.QUARRY_CENTER, 78.0], [L.WATERFALL_AT, 45.0], [L.CABIN_AT, 34.0], [L.VOLCANO_CENTER, 95.0],
]

## Ravines du volcan : nombre, profondeur (m), distances au centre.
const GULLIES := 11
const GULLY_DEPTH := 13.0
const GULLY_FROM := 105.0
const GULLY_TO := 385.0

## Le barranco : du flanc du volcan au fond de la calanque du pont (points,
## demi-largeur du fond, demi-largeur en haut, profondeur).
const BARRANCO: Array[Vector2] = [Vector2(-118, -900), Vector2(-150, -858), Vector2(-160, -815), Vector2(-200, -770)]
const BARRANCO_FLOOR := 5.0
const BARRANCO_TOP := 17.0
const BARRANCO_DEPTH := 15.0

## Côte sauvage : largeur de la pente au rivage (m : presque une maille, une
## falaise), hauteur ajoutée au plateau, jusqu'où elle va vers l'intérieur.
const CLIFF_SHORE := 11.0
const CLIFF_LIFT := 9.0
const CLIFF_INLAND := Vector2(60.0, 230.0)
## Criques de sable au fond des calanques : [centre, rayon, largeur de la plage].
const COVES := [
	[Vector2(-315, -1005), 52.0, 46.0],
	[Vector2(397, -990), 55.0, 46.0],
	[Vector2(860, -835), 50.0, 46.0],
	[Vector2(1015, -690), 50.0, 46.0],
	[Vector2(1192, -508), 45.0, 40.0],
	[Vector2(1282, -230), 45.0, 40.0],
	[Vector2(1290, 60), 55.0, 46.0],
]


## Part de côte sauvage (0 à 1) en `p` : tout le nord à partir de l'aérodrome,
## puis l'est jusqu'aux Hauts, sans la marina.
static func wild_coast(p: Vector2) -> float:
	var north := smoothstep(-540.0, -440.0, p.x) * (1.0 - smoothstep(-860.0, -700.0, p.y))
	var east := smoothstep(880.0, 980.0, p.x) * (1.0 - smoothstep(230.0, 330.0, p.y))
	return maxf(north, east)


## Bosse de 1 au centre à 0 au bord de l'ellipse, tangente à plat aux deux bouts.
static func _bump(p: Vector2, center: Vector2, radii: Vector2, angle := 0.0) -> float:
	var q := (p - center).rotated(-angle) / radii
	var r := q.length()
	return 0.5 + 0.5 * cos(PI * r) if r < 1.0 else 0.0


## Hauteur des collines des villes en `p` : ce qui s'ajoute au profil des routes.
static func city_height(p: Vector2) -> float:
	var h := 0.0
	for hill: Array in CITY_HILLS:
		h += _bump(p, hill[0], hill[1]) * float(hill[2])
	return h


## Ajoute les collines des villes au terrain (effacées au bord de l'eau).
static func add_city_hills(map: IslandMap) -> void:
	for hill: Array in CITY_HILLS:
		var c: Vector2 = hill[0]
		var r: Vector2 = hill[1]
		var box := _cells(map, c, maxf(r.x, r.y))
		for j in range(box.position.y, box.end.y):
			for i in range(box.position.x, box.end.x):
				var k := j * map.width + i
				if map.coast[k] > 0.0:
					map.heights[k] += _bump(map.vertex_position(i, j), c, r) * float(hill[2]) * smoothstep(0.0, 40.0, map.coast[k])


## Ajoute au terrain tout ce qui est hors des routes : collines sauvages,
## ravines, barranco. `chains` : axes des routes du plan (polylignes) que les
## bosses doivent laisser en paix.
static func add_wild(map: IslandMap, chains: Array[PackedVector2Array]) -> void:
	var keep := _road_mask(map, chains)
	for spot: Array in CALM_SPOTS:
		var radius: float = spot[1]
		var box := _cells(map, spot[0], radius + 30.0)
		for j in range(box.position.y, box.end.y):
			for i in range(box.position.x, box.end.x):
				var k := j * map.width + i
				keep[k] *= smoothstep(radius, radius + 30.0, map.vertex_position(i, j).distance_to(spot[0]))
	for hill: Array in WILD_HILLS:
		var c: Vector2 = hill[0]
		var r: Vector2 = hill[1]
		var box := _cells(map, c, maxf(r.x, r.y))
		for j in range(box.position.y, box.end.y):
			for i in range(box.position.x, box.end.x):
				var k := j * map.width + i
				if map.coast[k] > 0.0 and keep[k] > 0.0:
					map.heights[k] += _bump(map.vertex_position(i, j), c, r, hill[3]) * float(hill[2]) \
							* keep[k] * smoothstep(0.0, 26.0, map.coast[k])
	_carve_gullies(map, keep)
	_carve_barranco(map, keep)


## Ravines rayonnantes sur les flancs du volcan (nombre `GULLIES`, tordues par
## la distance au centre).
static func _carve_gullies(map: IslandMap, keep: PackedFloat32Array) -> void:
	var box := _cells(map, L.VOLCANO_CENTER, GULLY_TO)
	for j in range(box.position.y, box.end.y):
		for i in range(box.position.x, box.end.x):
			var k := j * map.width + i
			if keep[k] <= 0.0 or map.coast[k] <= 0.0:
				continue
			var d := map.vertex_position(i, j) - L.VOLCANO_CENTER
			var r := d.length()
			if r <= GULLY_FROM or r >= GULLY_TO:
				continue
			var wave := 0.5 + 0.5 * cos(d.angle() * GULLIES + sin(r * 0.018) * 1.3)
			var depth := GULLY_DEPTH * smoothstep(GULLY_FROM, GULLY_FROM + 70.0, r) * (1.0 - smoothstep(GULLY_TO - 110.0, GULLY_TO, r))
			map.heights[k] -= pow(wave, 2.5) * depth * keep[k] * smoothstep(0.0, 40.0, map.coast[k])


static func _carve_barranco(map: IslandMap, keep: PackedFloat32Array) -> void:
	var lo := BARRANCO[0]
	var hi := BARRANCO[0]
	for p in BARRANCO:
		lo = lo.min(p)
		hi = hi.max(p)
	var box := _cells(map, (lo + hi) * 0.5, maxf(hi.x - lo.x, hi.y - lo.y) * 0.5 + BARRANCO_TOP)
	for j in range(box.position.y, box.end.y):
		for i in range(box.position.x, box.end.x):
			var k := j * map.width + i
			if map.coast[k] <= 0.0:
				continue
			var p := map.vertex_position(i, j)
			var best := INF
			for s in range(1, BARRANCO.size()):
				best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, BARRANCO[s - 1], BARRANCO[s])))
			if best >= BARRANCO_TOP:
				continue
			# Le ravin meurt à son bout amont ; son fond ne passe pas sous la mer.
			var fade := smoothstep(4.0, 40.0, p.distance_to(BARRANCO[BARRANCO.size() - 1])) * keep[k]
			var cut := BARRANCO_DEPTH * (1.0 - smoothstep(BARRANCO_FLOOR, BARRANCO_TOP, best)) * fade
			map.heights[k] = maxf(map.heights[k] - cut, minf(map.heights[k], 1.2))


## Pour chaque sommet, 0 près d'une route, 1 au large (`KEEP`).
static func _road_mask(map: IslandMap, chains: Array[PackedVector2Array]) -> PackedFloat32Array:
	var near := PackedFloat32Array()
	near.resize(map.width * map.depth)
	near.fill(KEEP.y)
	const STEP := 12.0
	for chain in chains:
		for s in range(1, chain.size()):
			var a := chain[s - 1]
			var b := chain[s]
			var count := maxi(ceili(a.distance_to(b) / STEP), 1)
			for n in count:
				var c := a.lerp(b, float(n) / count)
				if not _touches_wild(c):
					continue
				var box := _cells(map, c, KEEP.y)
				for j in range(box.position.y, box.end.y):
					for i in range(box.position.x, box.end.x):
						var k := j * map.width + i
						near[k] = minf(near[k], map.vertex_position(i, j).distance_to(c))
	for k in near.size():
		near[k] = smoothstep(KEEP.x, KEEP.y, near[k])
	return near


## Une route passe-t-elle assez près d'un relief sauvage pour compter ?
static func _touches_wild(p: Vector2) -> bool:
	if p.distance_to(L.VOLCANO_CENTER) < GULLY_TO + KEEP.y:
		return true
	for hill: Array in WILD_HILLS:
		var r: Vector2 = hill[1]
		if p.distance_to(hill[0]) < maxf(r.x, r.y) + KEEP.y:
			return true
	return false


## Sommets de la grille à moins de `radius` m de `c` (carré).
static func _cells(map: IslandMap, c: Vector2, radius: float) -> Rect2i:
	var i0 := maxi(ceili((c.x - radius - map.origin.x) / map.cell), 0)
	var j0 := maxi(ceili((c.y - radius - map.origin.y) / map.cell), 0)
	var i1 := mini(floori((c.x + radius - map.origin.x) / map.cell), map.width - 1)
	var j1 := mini(floori((c.y + radius - map.origin.y) / map.cell), map.depth - 1)
	return Rect2i(i0, j0, maxi(i1 - i0 + 1, 0), maxi(j1 - j0 + 1, 0))


## Dans une crique de sable, au ras de l'eau : du sable, pas de la roche.
static func in_cove(p: Vector2) -> bool:
	for cove: Array in COVES:
		if p.distance_to(cove[0]) < float(cove[1]):
			return true
	return false
