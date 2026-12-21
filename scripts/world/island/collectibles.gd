class_name Collectibles
extends RefCounted
## La collection (Cabines 2/6), dernière passe du générateur (sel 163) :
## - 30 cassettes pirates cachées (`map.cassettes` : {"position", "where"}) :
##   d'abord des places choisies (le toit de l'hôpital, le pont du cargo, le
##   fond du cratère, sous un ponton de la marina, au pied du phare, la
##   cascade, l'aérodrome, le sommet du volcan), puis des coins de l'île
##   (carrière, cabane, îlot, grues, plage, golf, piscines, tremplins,
##   parkings, panneaux, ruelles derrière les immeubles), espacées ;
## - 40 flamants roses en plastique de Don Fortuna (`map.fortuna_flamingos`)
##   dans les endroits riches : pelouses des villas et des pavillons, autour
##   des greens du golf, le long du quai de la marina et de la promenade.
## Chaque place repart d'une graine propre (`spot_seed`) : ajouter quelque
## chose ailleurs ne les déplace pas.

const SALT := 179
const CASSETTES := 30
const FLAMINGOS := 40
## Écart entre deux cassettes (m) ; on le réduit s'il n'y a pas assez de places.
const CASSETTE_GAP := 70.0
const FLAMINGO_GAP := 8.0
## Combien de flamants par sorte d'endroit (dans l'ordre : villas, pavillons,
## golf, marina, promenade).
const FLAMINGO_SHARE := [9, 12, 9, 5, 5]
## Une cassette dans l'eau, sous un ponton (m sous la surface).
const UNDER_PONTOON := -0.7
## Au plus tant de cassettes par sorte de coin (les ruelles : RUELLES).
const PER_KIND := 2
const ALLEYS := 6
const ALLEY := "dans une ruelle"

## Immeubles par carré de GRID m (sans ça, chaque place les parcourt tous).
const GRID := 64.0

var map: IslandMap
var _rng := RandomNumberGenerator.new()
var _grid := {}


func place(gen: IslandGenerator) -> void:
	map = gen.map
	_grid = building_grid(map)
	map.cassettes = _pick_cassettes(_cassette_candidates())
	map.fortuna_flamingos = _pick_flamingos()


# --- Cassettes ---------------------------------------------------------------------------

## Les places possibles : [position, où, choisie d'office ?, en hauteur ou dans l'eau ?].
func _cassette_candidates() -> Array:
	var out: Array = []
	# Les places choisies (les plus vicieuses).
	for pad in map.helipads:
		if pad["site"] == &"hopital":
			var p: Vector3 = pad["position"]
			out.append([p + Vector3(2.6, 0.1, -2.0).rotated(Vector3.UP, float(pad["yaw"])), "le toit de l'hôpital", true, true])
	if map.port.has("gangway"):
		var top: Vector3 = (map.port["gangway"] as Array)[1]
		out.append([top + Vector3(-3.5, 0.1, -6.0), "le pont du cargo", true, true])
	if map.wild_spots.has(Wilds.CRATER):
		out.append([map.wild_spots[Wilds.CRATER]["position"], "le fond du cratère", true, false])
	if map.marina.has("pontoons") and not (map.marina["pontoons"] as Array).is_empty():
		var pontoons: Array = map.marina["pontoons"]
		var last: Dictionary = pontoons[pontoons.size() - 1]
		out.append([Vector3(float(last["to"]) - 1.5, UNDER_PONTOON, float(last["z"])), "sous un ponton de la marina", true, true])
	if map.islet.has("lighthouse"):
		out.append([_beside(map.islet["lighthouse"]["position"], 3.2, 0.7), "au pied du phare", true, false])
	if map.wild_spots.has(Wilds.WATERFALL):
		out.append([_beside(map.wild_spots[Wilds.WATERFALL]["position"], 2.0, 2.2), "à la cascade", true, false])
	if map.airfield.has("tower"):
		out.append([_beside(map.airfield["tower"]["position"], 5.0, 0.4), "au pied de la tour de contrôle", true, false])
	var summit := map.landmark("Sommet du volcan")
	if not summit.is_empty():
		out.append([_beside(summit["position"], 7.0, 0.9), "au sommet du volcan", true, false])
	# Les coins de l'île.
	var wild_names := {Wilds.QUARRY: "dans la carrière", Wilds.CABIN: "à la cabane de la jungle", Wilds.RALLY: "au départ du rallye"}
	for key: StringName in wild_names:
		if map.wild_spots.has(key):
			out.append([_beside(map.wild_spots[key]["position"], 7.0, 1.3), wild_names[key], false, false])
	if map.islet.has("shack"):
		out.append([_beside(map.islet["shack"]["position"], 3.5, 2.6), "la cabane de l'îlot", false, false])
	if map.islet.has("jetty"):
		var jetty: Dictionary = map.islet["jetty"]
		if jetty.has("to"):
			out.append([(jetty["to"] as Vector3) + Vector3.UP * 0.1, "le ponton de l'îlot", false, true])
	for crane: Vector3 in map.port.get("cranes", []):
		out.append([crane, "sous une grue", false, false])
	for tower: Dictionary in map.beach.get("towers", []):
		out.append([_beside(tower["position"], 1.6, 0.0), "sous un poste de maître-nageur", false, false])
	for bar: Dictionary in map.beach.get("paillotes", []):
		out.append([_beside(bar["position"], 4.5, 1.9), "derrière une paillote", false, false])
	if map.golf.has("holes"):
		for hole: Dictionary in map.golf["holes"]:
			for bunker: Dictionary in hole.get("bunkers", []):
				if bunker.has("position"):
					out.append([bunker["position"], "dans un bunker du golf", false, false])
	for villa in map.villas:
		if villa.has("pool"):
			out.append([_beside((villa["pool"] as Transform3D).origin, 3.4, 0.0), "au bord d'une piscine", false, false])
	for jump in map.jumps:
		out.append([jump.position + jump.forward * (jump.length + 9.0), "au bout d'un tremplin", false, false])
	for lot in map.lots:
		var xf := lot.transform()
		out.append([xf * Vector3(lot.size.x * 0.5 - 1.2, 0.0, lot.size.y * 0.5 - 1.2), "au fond d'un parking", false, false])
	for board in map.billboards:
		out.append([board.position, "au pied d'un panneau", false, false])
	_add_alleys(out)
	return out


## Derrière les immeubles, loin de la rue : un point par immeuble tiré au sort.
func _add_alleys(out: Array) -> void:
	for b in map.buildings:
		_rng.seed = IslandGenerator.spot_seed(SALT, b.position, 2)
		if _rng.randf() > 0.06:
			continue
		var back := b.transform() * Vector3(_rng.randf_range(-0.4, 0.4), -0.5, -0.5 - 2.5 / maxf(b.size.z, 1.0))
		out.append([back, ALLEY, false, false])


## Un point à `distance` m de `p`, dans une direction tirée pour ce point.
func _beside(p: Vector3, distance: float, angle: float) -> Vector3:
	return p + Vector3(cos(angle), 0.0, sin(angle)) * distance


func _pick_cassettes(candidates: Array) -> Array[Dictionary]:
	var chosen: Array[Dictionary] = []
	for c: Array in candidates:
		if c[2] and chosen.size() < CASSETTES:
			var p := _settle(c[0], c[3])
			if p != Vector3.INF:
				chosen.append({"position": p, "where": c[1]})
	# Les autres, par sorte de coin, chacune dans un ordre tiré une fois pour
	# toutes ; on en prend une de chaque sorte à tour de rôle, écartée des
	# précédentes (de moins en moins s'il en manque).
	var kinds := {}
	for c: Array in candidates:
		if not c[2]:
			var p := _settle(c[0], c[3])
			if p != Vector3.INF:
				var rng := RandomNumberGenerator.new()
				rng.seed = IslandGenerator.spot_seed(SALT, p)
				if not kinds.has(c[1]):
					kinds[c[1]] = []
				(kinds[c[1]] as Array).append([rng.randi(), p])
	var names: Array = kinds.keys()
	names.sort()
	for n: String in names:
		(kinds[n] as Array).sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var gap := CASSETTE_GAP
	while chosen.size() < CASSETTES and gap > 5.0:
		var progress := true
		while progress and chosen.size() < CASSETTES:
			progress = false
			for n: String in names:
				if chosen.size() >= CASSETTES or _count(chosen, n) >= (ALLEYS if n == ALLEY else PER_KIND):
					continue
				for item: Array in kinds[n]:
					var p: Vector3 = item[1]
					if _far_from(chosen, p, gap):
						chosen.append({"position": p, "where": n})
						progress = true
						break
		gap *= 0.6
	return chosen


func _count(chosen: Array[Dictionary], where: String) -> int:
	var n := 0
	for c in chosen:
		if c["where"] == where:
			n += 1
	return n


func _far_from(chosen: Array[Dictionary], p: Vector3, gap: float) -> bool:
	for c in chosen:
		if Vector2(p.x - c["position"].x, p.z - c["position"].z).length() < gap:
			return false
	return true


## La place, posée au sol (ou telle quelle, en hauteur ou dans l'eau) ; INF
## si elle tombe à l'eau, sur la chaussée ou dans un bâtiment.
func _settle(p: Vector3, raised: bool) -> Vector3:
	if raised:
		return p + Vector3.UP * 0.35
	if not spot_ok(map, p, _grid):
		return Vector3.INF
	return Vector3(p.x, map.ground_at(p.x, p.z) + 0.35, p.z)


## Un point au sol où l'on peut aller : sur la terre, pas sur la chaussée, ni
## dans un bâtiment (`grid` : voir `building_grid`, plus rapide).
static func spot_ok(m: IslandMap, p: Vector3, grid := {}) -> bool:
	if not m.is_land(p.x, p.z) or m.coast_distance_at(p.x, p.z) < 2.0:
		return false
	if m.road_clearance_at(p.x, p.z).x < 0.5:
		return false
	return not in_building(m, p, 0.6, grid)


## Numéros des immeubles par carré de GRID m (chacun dans tous les carrés
## que son emprise, plus une marge, touche).
static func building_grid(m: IslandMap) -> Dictionary:
	var g := {}
	for i in m.buildings.size():
		var b := m.buildings[i]
		var r := Vector2(b.size.x, b.size.z).length() * 0.5 + 2.0
		for cx in range(floori((b.position.x - r) / GRID), floori((b.position.x + r) / GRID) + 1):
			for cz in range(floori((b.position.z - r) / GRID), floori((b.position.z + r) / GRID) + 1):
				var k := Vector2i(cx, cz)
				if not g.has(k):
					g[k] = []
				(g[k] as Array).append(i)
	return g


## Dans l'emprise d'un bâtiment (immeuble ou bâtiment public), à `margin` m près.
static func in_building(m: IslandMap, p: Vector3, margin: float, grid := {}) -> bool:
	var near: Array = grid.get(Vector2i(floori(p.x / GRID), floori(p.z / GRID)), []) if not grid.is_empty() else range(m.buildings.size())
	for i: int in near:
		var b := m.buildings[i]
		if absf(b.position.x - p.x) > 60.0 or absf(b.position.z - p.z) > 60.0:
			continue
		var local := Basis(Vector3.UP, b.yaw).inverse() * (p - b.position)
		if absf(local.x) < b.size.x * 0.5 + margin and absf(local.z) < b.size.z * 0.5 + margin:
			return true
	for s in m.services:
		if absf(s.position.x - p.x) > 80.0 or absf(s.position.z - p.z) > 80.0:
			continue
		var size := ServiceModel.size_of(s.kind)
		var local := s.transform().affine_inverse() * p
		if absf(local.x) < size.x * 0.5 + margin and absf(local.z) < size.z * 0.5 + margin:
			return true
	return false


# --- Flamants de Don Fortuna ----------------------------------------------------------------

func _pick_flamingos() -> Array[Transform3D]:
	var groups: Array = [_villa_lawns(true), _villa_lawns(false), _golf_lawns(), _marina_quay(), _promenade()]
	var out: Array[Transform3D] = []
	for g in groups.size():
		var list: Array = groups[g]
		list.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
		var taken := 0
		for item: Array in list:
			if taken >= int(FLAMINGO_SHARE[g]):
				break
			var xf: Transform3D = item[1]
			if not spot_ok(map, xf.origin, _grid) or not _far_xf(out, xf.origin, FLAMINGO_GAP):
				continue
			xf.origin.y = map.ground_at(xf.origin.x, xf.origin.z)
			out.append(xf)
			taken += 1
	# S'il en manque, la suite des listes (dans le même ordre).
	for g in groups.size():
		for item: Array in groups[g]:
			if out.size() >= FLAMINGOS:
				return out
			var xf: Transform3D = item[1]
			if spot_ok(map, xf.origin, _grid) and _far_xf(out, xf.origin, FLAMINGO_GAP):
				xf.origin.y = map.ground_at(xf.origin.x, xf.origin.z)
				out.append(xf)
	return out


func _far_xf(list: Array[Transform3D], p: Vector3, gap: float) -> bool:
	for xf in list:
		if Vector2(xf.origin.x - p.x, xf.origin.z - p.z).length() < gap:
			return false
	return true


## Un flamant tourné au hasard, avec la clé de tri tirée pour sa place.
func _item(p: Vector3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = IslandGenerator.spot_seed(SALT, p, 7)
	return [rng.randi(), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p)]


## Sur la pelouse d'une villa (Les Hauts) ou d'un pavillon (les Palmiers),
## de l'autre côté du jardin que les flamants du décor.
func _villa_lawns(villas: bool) -> Array:
	var out: Array = []
	var gardens := {}
	if villas:
		for v in map.villas:
			gardens[int(v["garden"])] = true
	else:
		for p in map.pavilions:
			gardens[int(p["garden"])] = true
	for gi: int in gardens:
		var garden := map.gardens[gi]
		if garden.building < 0 or garden.half_width < 3.0:
			continue
		var house := map.buildings[garden.building]
		var frame := garden.frame(house)
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(SALT, house.position, 3)
		var x := rng.randf_range(-garden.half_width + 1.2, garden.half_width - 1.2)
		var z := house.size.z * 0.5 + garden.depth * rng.randf_range(0.35, 0.7)
		out.append(_item(frame * Vector3(x, 0.0, z)))
	return out


## Autour des greens du golf, sur l'herbe.
func _golf_lawns() -> Array:
	var out: Array = []
	for hole: Dictionary in map.golf.get("holes", []):
		var green: Vector3 = hole["green"]
		for k in 3:
			var rng := RandomNumberGenerator.new()
			rng.seed = IslandGenerator.spot_seed(SALT, green, 10 + k)
			var a := rng.randf() * TAU
			out.append(_item(green + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(11.0, 16.0)))
	return out


## Le long du quai de la marina, côté terre.
func _marina_quay() -> Array:
	var out: Array = []
	if not map.marina.has("quay"):
		return out
	var quay: Array = map.marina["quay"]
	var a: Vector3 = quay[0]
	var b: Vector3 = quay[1]
	var n := int(a.distance_to(b) / 12.0)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n) + Vector3(6.0, 0.0, 0.0)
		out.append(_item(p))
	return out


## Sur la promenade du front de mer, côté plage.
func _promenade() -> Array:
	var out: Array = []
	var points: Array = map.beach.get("promenade", [])
	var outs: Array = map.beach.get("promenade_out", [])
	for i in range(0, points.size(), 6):
		var p: Vector3 = points[i]
		if i < outs.size():
			var o: Variant = outs[i]
			var dir := Vector3(o.x, 0.0, o.y) if o is Vector2 else (o as Vector3)
			p += dir.normalized() * 3.5
		out.append(_item(p))
	return out
