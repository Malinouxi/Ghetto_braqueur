class_name Commute
extends RefCounted
## Migration pendulaire : la circulation suit l'heure.
##
## Le matin, on quitte le ghetto et les Palmiers pour le centre-ville et le
## port ; le soir, on rentre. Aux heures de pointe, il y a plus de voitures,
## qui roulent moins vite : ça bouchonne aux feux. La nuit, les rues se vident,
## sauf autour des boîtes et sur le front de mer. Les places de stationnement
## suivent : pleines la nuit dans les quartiers où l'on dort, pleines le jour
## là où l'on travaille.
##
## Tout est calculé d'après `DayNight.clock` (heure de 0 à 24), sans état.

## Où l'on dort, où l'on travaille, où l'on sort le soir.
const HOMES: Array[StringName] = [&"ghetto", &"moyen"]
const WORK: Array[StringName] = [&"centre", &"port"]
const NIGHTLIFE: Array[StringName] = [&"centre", &"plage", &"marina"]
## Heures de pointe (pleines entre ces heures, une demi-heure de montée avant
## et de descente après).
const MORNING := Vector2(7.5, 9.0)
const EVENING := Vector2(17.5, 19.0)
const RAMP := 0.75
## Voitures à la fois autour d'elle : en temps normal (Traffic.MAX_CARS) et au
## plus fort de la pointe.
const RUSH_CARS := 22
## Aux heures de pointe : allure de croisière gardée, et part des voitures qui
## vont dans le sens du flux (le reste va à contre-courant).
const RUSH_PACE := 0.78
const FLOW_SHARE := 0.8
## Une voiture qui va quelque part préfère, à un carrefour, la route qui y mène.
const GOAL_PULL := 2.5

## Densité de la circulation selon l'heure (points [heure, facteur], entre eux
## en ligne droite) ; la pointe s'y ajoute (`rush`).
const TRAFFIC_DAY := [[0.0, 0.18], [5.0, 0.12], [6.5, 0.6], [10.0, 1.0], [16.0, 1.0], [20.0, 0.7], [22.0, 0.4], [24.0, 0.18]]
const TRAFFIC_NIGHTLIFE := [[0.0, 0.6], [3.0, 0.45], [5.0, 0.15], [6.5, 0.6], [10.0, 1.0], [16.0, 1.0], [20.0, 0.9], [22.0, 0.95], [24.0, 0.6]]
const RUSH_EXTRA := 0.55
## Places de stationnement occupées selon l'heure.
const PARKED_HOME := [[0.0, 0.95], [7.0, 0.9], [9.5, 0.5], [16.5, 0.5], [19.5, 0.92], [24.0, 0.95]]
const PARKED_WORK := [[0.0, 0.4], [7.0, 0.45], [9.5, 0.95], [17.0, 0.95], [19.5, 0.55], [21.0, 0.6], [24.0, 0.4]]
const PARKED_OTHER := [[0.0, 0.85], [24.0, 0.85]]


## Pointe du matin ou du soir : 0 en dehors, 1 au plus fort.
static func rush(hour: float) -> float:
	return maxf(_bump(hour, MORNING), _bump(hour, EVENING))


## Le flux du moment : 1 le matin (vers le travail), -1 le soir (vers la
## maison), 0 le reste du temps.
static func flow(hour: float) -> int:
	if _bump(hour, MORNING) > 0.0:
		return 1
	if _bump(hour, EVENING) > 0.0:
		return -1
	return 0


## Facteur de densité de la circulation dans ce quartier à cette heure.
static func density(zone: StringName, hour: float) -> float:
	var curve: Array = TRAFFIC_NIGHTLIFE if NIGHTLIFE.has(zone) else TRAFFIC_DAY
	return _curve(curve, hour) + RUSH_EXTRA * rush(hour)


## Plafond de voitures autour d'elle (plus haut aux heures de pointe).
static func max_cars(normal: int, hour: float) -> int:
	return roundi(lerpf(float(normal), float(RUSH_CARS), rush(hour)))


## Allure de croisière gardée (on se traîne aux heures de pointe).
static func pace(hour: float) -> float:
	return lerpf(1.0, RUSH_PACE, rush(hour))


## Quartiers vers lesquels on roule à cette heure (vide hors des pointes).
static func goal_zones(hour: float) -> Array[StringName]:
	match flow(hour):
		1:
			return WORK
		-1:
			return HOMES
	return []


## Part des places occupées dans ce quartier à cette heure.
static func occupancy(zone: StringName, hour: float) -> float:
	if HOMES.has(zone):
		return _curve(PARKED_HOME, hour)
	if WORK.has(zone):
		return _curve(PARKED_WORK, hour)
	return _curve(PARKED_OTHER, hour)


## La place `idx` a-t-elle une voiture à cette heure ? Chaque place a son seuil
## fixe : quand le quartier se remplit, ce sont toujours les mêmes qui partent
## en dernier.
static func parked(zone: StringName, idx: int, hour: float) -> bool:
	return spot_rank(idx) < occupancy(zone, hour)


## Rang fixe d'une place (0 à 1), tiré de son numéro.
static func spot_rank(idx: int) -> float:
	var h := (idx * 2654435761 + 97) & 0xFFFFFFFF
	h = ((h >> 16) ^ h) * 0x45D9F3B & 0xFFFFFFFF
	h = (h >> 16) ^ h
	return float(h & 0xFFFF) / 65536.0


static func _bump(hour: float, span: Vector2) -> float:
	if hour < span.x - RAMP or hour > span.y + RAMP:
		return 0.0
	if hour < span.x:
		return (hour - span.x + RAMP) / RAMP
	if hour > span.y:
		return (span.y + RAMP - hour) / RAMP
	return 1.0


static func _curve(points: Array, hour: float) -> float:
	var h := fposmod(hour, 24.0)
	for i in range(1, points.size()):
		var a: Array = points[i - 1]
		var b: Array = points[i]
		if h <= float(b[0]):
			var t := (h - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			return lerpf(float(a[1]), float(b[1]), t)
	return float(points[points.size() - 1][1])
