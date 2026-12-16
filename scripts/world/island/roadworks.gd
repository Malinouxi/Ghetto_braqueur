class_name Roadworks
extends RefCounted
## Chantiers (jalon « Monde ») : sur quelques avenues, la voie de droite est
## fermée sur une trentaine de mètres (panneau « TRAVAUX », cônes en biseau,
## barrières rayées à lampe orange). Les voitures de la circulation se
## rabattent sur l'autre voie avant le chantier (`Traffic`). Dernière passe du
## générateur, tirages locaux par tronçon (sel 173).

const SALT := 173
## Chance qu'une avenue assez longue ait un chantier.
const CHANCE := 0.3
## Longueur de la voie fermée, du biseau de cônes avant, et marge aux carrefours (m).
const LENGTH := 30.0
const TAPER := 10.0
const END_MARGIN := 40.0
## Voie fermée : la voie de droite (l'extérieure) des avenues.
const LANE := 1
const ROAD_TYPES := [&"avenue"]
const KINDS := [&"cone", &"barriere", &"panneau_travaux"]
const CONE_STEP := 4.0
## Une voiture garée à moins de ça (m) du bord de la voie fermée l'aurait gênée.
const PARKED_CLEARANCE := 4.0


class Site:
	extends RefCounted
	var road := -1
	var dir := 1
	var lane := LANE
	## Abscisses du début et de la fin de la voie fermée, biseau compris
	## (`from` < `to`, quel que soit le sens).
	var from := 0.0
	var to := 0.0

	## Distance (le long du sens de marche) du point `s` au début du chantier ;
	## négative dedans ou après.
	func ahead_of(s: float) -> float:
		return from - s if dir > 0 else s - to

	func covers(s: float, margin := 0.0) -> bool:
		return s > from - margin and s < to + margin


func place(gen: IslandGenerator) -> void:
	var map := gen.map
	for ri in map.roads.size():
		var road := map.roads[ri]
		if road.bare or road.elevated or not road.type in ROAD_TYPES:
			continue
		var lo := road.trim_start + END_MARGIN
		var hi := road.length() - road.trim_end - END_MARGIN - LENGTH - TAPER
		if hi <= lo:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.local_seed(SALT, road.key())
		if rng.randf() >= CHANCE:
			continue
		var site := Site.new()
		site.road = ri
		site.dir = 1 if rng.randf() < 0.5 else -1
		site.from = rng.randf_range(lo, hi)
		site.to = site.from + LENGTH + TAPER
		if not _clear(map, road, site):
			continue
		map.roadworks.append(site)
		_dress(map, road, site)


## Ni place de stationnement le long de la voie fermée, ni passage piéton.
static func _clear(map: IslandMap, road: IslandMap.Road, site: Site) -> bool:
	for q in curb_points(road, site):
		for spot in map.parking:
			if spot.position.distance_to(q) < PARKED_CLEARANCE:
				return false
	var mid := lane_point(road, site, (site.from + site.to) * 0.5)
	for crossing in map.crossings:
		if crossing.position.distance_to(mid) < LENGTH + 20.0:
			return false
	return true


## Points du bord de la voie fermée côté trottoir, du panneau à la fin.
static func curb_points(road: IslandMap.Road, site: Site) -> PackedVector3Array:
	var out := PackedVector3Array()
	var s := site.from - 15.0
	while s <= site.to + 15.0:
		out.append(lane_point(road, site, s, 1.5))
		s += 4.0
	return out


## Point de la voie fermée à l'abscisse `s`, décalé de `shift` vers le trottoir.
static func lane_point(road: IslandMap.Road, site: Site, s: float, shift := 0.0) -> Vector3:
	var at: Array = IslandBuilder.road_point(road, s)
	var d: Vector3 = (at[1] as Vector3) * site.dir
	var lanes: Array = Traffic.LANES.get(road.type, [1.5, 3.4])
	var offset: float = lanes[mini(site.lane, lanes.size() - 1)] + shift
	return (at[0] as Vector3) + Vector3(-d.z, 0.0, d.x) * offset + Vector3.UP * IslandMap.ROAD_LIFT


## Cônes, barrières et panneau, posés sur la chaussée.
static func _dress(map: IslandMap, road: IslandMap.Road, site: Site) -> void:
	var lanes: Array = Traffic.LANES.get(road.type, [1.5, 3.4])
	# Bord intérieur de la voie fermée (entre les deux voies) et bord du trottoir.
	var inner := (float(lanes[0]) + float(lanes[1])) * 0.5 - float(lanes[1])
	var curb := road.half_width - 0.6 - float(lanes[1])
	var first := site.from if site.dir > 0 else site.to
	var zid := map.zone_index_at(road.points[0].x, road.points[0].z)
	var along := func(k: float) -> float: return first + k * site.dir
	var yaw := func(s: float) -> float:
		var d: Vector3 = (IslandBuilder.road_point(road, s)[1] as Vector3) * site.dir
		return atan2(d.x, d.z)
	# Panneau sur la voie, bien avant ; biseau de cônes du trottoir à la ligne.
	_add(map, &"panneau_travaux", lane_point(road, site, along.call(-14.0), curb * 0.6), yaw.call(along.call(-14.0)), zid)
	var k := 0.0
	while k <= TAPER:
		var t := k / TAPER
		_add(map, &"cone", lane_point(road, site, along.call(k), lerpf(curb, inner, t)), 0.0, zid)
		k += CONE_STEP * 0.6
	# Cônes le long de la ligne, barrières en travers au début et à la fin.
	k = TAPER + CONE_STEP
	while k < LENGTH + TAPER:
		_add(map, &"cone", lane_point(road, site, along.call(k), inner), 0.0, zid)
		k += CONE_STEP
	for at: float in [TAPER + 1.5, LENGTH + TAPER]:
		var s: float = along.call(at)
		_add(map, &"barriere", lane_point(road, site, s), yaw.call(s), zid)


static func _add(map: IslandMap, kind: StringName, at: Vector3, yaw: float, zid: int) -> void:
	var prop := IslandMap.Prop.new()
	prop.kind = kind
	prop.position = at
	prop.yaw = yaw
	prop.zone_index = zid
	map.props.append(prop)
