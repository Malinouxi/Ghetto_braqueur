class_name StreetInfra
extends RefCounted
## Équipements de la rue, posés par IslandGenerator une fois les bâtiments en
## place (tirage à part, `L.SEED + 79` : le reste de l'île ne bouge pas) :
## - feux tricolores et passages piétons aux grands carrefours (TrafficSignals) ;
## - lignes électriques : poteaux en bois, câbles, branchements des maisons ;
## - panneaux publicitaires le long des grands axes ;
## - parkings à ciel ouvert dans les terrains libres ;
## - terrains vagues grillagés (barbelés au ghetto et au port) ;
## - murets devant les jardins des quartiers résidentiels.
## La construction des maillages est dans StreetInfraBuilder.

const L := preload("res://scripts/world/island/island_layout.gd")
const G := preload("res://scripts/world/island/island_generator.gd")

## Affiches : [marque, slogan, fond, texte]. Non typé exprès (voir PropMeshes.TOWELS).
const ADS := [
	["COLA LOCA", "¡SABE A DENTISTA!", Color(0.85, 0.1, 0.12), Color(1, 0.97, 0.9)],
	["CIGARRILLOS MACHO", "RECOMENDADOS POR SU MÉDICO", Color(0.45, 0.26, 0.14), Color(1, 0.88, 0.55)],
	["RON EL PIRATA", "PARA OLVIDAR TODO LO DEMÁS", Color(0.08, 0.08, 0.1), Color(1, 0.8, 0.25)],
	["RADIO SALSA 88.3", "¡SUBE EL VOLUMEN, VECINO!", Color(0.9, 0.2, 0.6), Color(1, 0.95, 0.3)],
	["VIDEOCLUB BETAMAX", "EL FUTURO YA LLEGÓ (EN CINTA)", Color(0.1, 0.25, 0.7), Color(1, 1, 1)],
	["SEGUROS LA TORTUGA", "PAGAMOS... ALGÚN DÍA", Color(0.15, 0.55, 0.3), Color(1, 1, 0.92)],
	["VOTE DON ERNESTO", "ÉL YA SE VOTÓ A SÍ MISMO", Color(0.97, 0.95, 0.9), Color(0.1, 0.2, 0.6)],
	["GAS FLAMINGO", "LLENE EL TANQUE Y EL CORAZÓN", Color(1, 0.45, 0.7), Color(1, 1, 1)],
	["DISCO INFIERNO", "TODAS LAS NOCHES · DAMAS GRATIS", Color(0.2, 0.05, 0.3), Color(0.3, 1, 0.9)],
	["PELUQUERÍA PERMANENTE", "SU PELO, NUESTRO RIESGO", Color(1, 0.85, 0.3), Color(0.5, 0.1, 0.3)],
	["CERVEZA TIBURÓN", "LA QUE MUERDE", Color(0.05, 0.35, 0.55), Color(1, 0.9, 0.3)],
	["ABOGADO RAMÍREZ", "¿ACCIDENTE? ¿CADÁVER? LLÁMEME", Color(0.95, 0.9, 0.2), Color(0.1, 0.1, 0.1)],
]
const LOT_NAMES := ["PARKING EL GORDO", "PARKING DON PEPE", "PARKING 24 H", "PARKING LA TORTUGA",
		"ESTACIONAMIENTO", "PARKING DEL PUEBLO", "PARKING SEGURO", "PARKING CENTRAL"]

const DRIVE_TYPES := [&"avenue", &"route", &"rue", &"piste", &"voie_rapide"]
## Lignes électriques : écart entre poteaux, portée maximale d'un câble.
const POLE_SPACING := Vector2(30.0, 38.0)
const MAX_SPAN := 46.0
## Les câbles passent au moins à cette hauteur au-dessus du sol (m) : les
## camions passent dessous, même là où le terrain bombe entre deux poteaux.
const MIN_WIRE_CLEARANCE := 4.8
## Panneaux publicitaires : écart entre les pieds, hauteur du bas de l'affiche.
const BILLBOARD_LEGS := 4.8
const BILLBOARD_LIFT := 3.4
## Parkings : places au fond (largeur, profondeur), allée devant.
const STALL := Vector2(2.6, 5.2)
const LOT_DEPTH := 15.0
const LOT_LIFT := 0.1
const LOT_FILL := 0.6
## Grillages : distance au bord du trottoir, longueur minimale d'un terrain vague.
const FENCE_INSET := 0.9
const FENCE_MIN_RUN := 10.0
## Muret du jardin : distance au bord du trottoir et portillon.
const WALL_INSET := 1.6
const GATE := 1.4

var gen: IslandGenerator
var map: IslandMap
var rng := RandomNumberGenerator.new()
## Immeubles rangés par case de BUCKET mètres (pour les câbles et les murets),
## avec l'inverse de leur repère et le rayon de leur emprise.
var _buckets := {}
var _inverse: Array[Transform3D] = []
var _reach := PackedFloat32Array()
const BUCKET := 32.0


func place(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	rng.seed = L.SEED + 79
	for i in map.buildings.size():
		var b := map.buildings[i]
		_inverse.append(Transform3D(Basis(Vector3.UP, b.yaw), b.position).affine_inverse())
		_reach.append(Vector2(b.size.x, b.size.z).length() * 0.5)
		var key := Vector2i(floori(b.position.x / BUCKET), floori(b.position.z / BUCKET))
		if not _buckets.has(key):
			_buckets[key] = []
		_buckets[key].append(i)
	_place_signals()
	_place_power_lines()
	_place_billboards()
	_place_lots()
	_place_vacant_fences()
	_place_garden_walls()


# --- Feux tricolores et passages piétons -------------------------------------------

## Grands carrefours de la ville : au moins trois branches carrossables dont une
## avenue (ou quatre rues en centre-ville), dans un quartier équipé.
func _place_signals() -> void:
	for j in map.junctions:
		var zone := map.zone_at(j.position.x, j.position.z)
		if zone == null or zone.furniture < 0.35:
			continue
		var arms: Array = []
		var paved := 0
		var avenue := false
		var axis := Vector2.ZERO
		var widest := 0.0
		for road in map.roads:
			for at_start: bool in [true, false]:
				if (road.from_node if at_start else road.to_node) != j.node:
					continue
				if not DRIVE_TYPES.has(road.type):
					if road.type == &"piste_avion":
						paved = -99
					continue
				if road.length() - road.trim_start - road.trim_end < TrafficSignals.POLE_AT + 4.0:
					continue
				arms.append([road, at_start])
				if road.type != &"piste":
					paved += 1
				if road.type == &"avenue":
					avenue = true
				if road.half_width > widest:
					widest = road.half_width
					axis = TrafficSignals.arm_point(road, at_start, TrafficSignals.POLE_AT)[1]
		if paved < 3 or not (avenue or (paved >= 4 and zone.furniture >= 0.9)) or j.is_roundabout():
			continue
		rng.seed = G.local_seed(79, String(j.node).hash())
		j.signal_offset = rng.randf_range(0.0, TrafficSignals.CYCLE)
		j.signal_axis = axis
		j.signal_broken = zone.broken_signals
		for arm: Array in arms:
			_signal_arm(j, arm[0], arm[1])


func _signal_arm(j: IslandMap.Junction, road: IslandMap.Road, at_start: bool) -> void:
	var hw := road.half_width
	var pole: Array = TrafficSignals.arm_point(road, at_start, TrafficSignals.POLE_AT)
	var away: Vector2 = pole[1]
	var group := TrafficSignals.BROKEN if j.signal_broken else j.signal_group(away)
	# À droite des voitures qui arrivent (elles roulent vers -away).
	var out := Vector2(away.y, -away.x)
	var p: Vector3 = pole[0]
	for shift: float in [0.0, 0.8, -0.8]:
		var at := Vector2(p.x, p.z) + out * (hw + G.CURB_OFFSET + 0.1) + away * shift
		var zid := map.zone_index_at(at.x, at.y)
		if gen._put_prop(&"feu", at, atan2(out.x, out.y), zid, 0.3):
			var prop: IslandMap.Prop = map.props.back()
			prop.traffic_signal = Vector2(j.signal_offset, group)
			prop.junction = map.junctions.find(j)
			break
	var near: Array = TrafficSignals.arm_point(road, at_start, TrafficSignals.CROSS_NEAR)
	var far: Array = TrafficSignals.arm_point(road, at_start, TrafficSignals.CROSS_FAR)
	var crossing := IslandMap.Crossing.new()
	crossing.position = ((near[0] as Vector3) + (far[0] as Vector3)) * 0.5
	crossing.along = away
	crossing.half_width = hw
	crossing.depth = TrafficSignals.CROSS_FAR - TrafficSignals.CROSS_NEAR
	crossing.slope = ((far[0] as Vector3).y - (near[0] as Vector3).y) / crossing.depth
	crossing.stop_line = TrafficSignals.STOP_LINE - (TrafficSignals.CROSS_NEAR + TrafficSignals.CROSS_FAR) * 0.5
	map.crossings.append(crossing)


# --- Lignes électriques ----------------------------------------------------------

func _place_power_lines() -> void:
	for road in map.roads:
		if road.bare or not L.ROAD_TYPES[road.type]["buildings"]:
			continue
		rng.seed = G.local_seed(179, road.key())
		var mid := road.points[road.points.size() / 2]
		var zone := map.zone_at(mid.x, mid.z)
		if zone == null or rng.randf() >= zone.power_lines:
			continue
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var s := road.trim_start + rng.randf_range(6.0, 16.0)
		var end := road.length() - road.trim_end - 6.0
		var prev: IslandMap.Prop = null
		while s < end:
			var at: Array = IslandBuilder.road_point(road, s)
			var p: Vector3 = at[0]
			var t := Vector2((at[1] as Vector3).x, (at[1] as Vector3).z)
			var out := Vector2(-t.y, t.x) * side
			for shift: float in [0.0, 2.5, -2.5, 5.0]:
				var pos := Vector2(p.x, p.z) + t * shift + out * (road.half_width + G.CURB_OFFSET + 0.15)
				var zid := map.zone_index_at(pos.x, pos.y)
				if zid == IslandMap.SEA or map.zones[zid - 1].power_lines <= 0.0:
					break
				if gen._near_junction(pos, 0.0):
					break
				if not gen._put_prop(&"poteau", pos, atan2(out.x, out.y), zid, 0.6):
					continue
				var pole: IslandMap.Prop = map.props.back()
				if prev and prev.position.distance_to(pole.position) < MAX_SPAN:
					_string_wires(prev, pole)
				if rng.randf() < 0.6:
					_service_drop(pole)
				prev = pole
				break
			s += rng.randf_range(POLE_SPACING.x, POLE_SPACING.y)


static func pole_transform(pole: IslandMap.Prop) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, pole.yaw), pole.position)


func _string_wires(a: IslandMap.Prop, b: IslandMap.Prop) -> void:
	var xa := pole_transform(a)
	var xb := pole_transform(b)
	var span := a.position.distance_to(b.position)
	var wires: Array = []
	for w: Vector3 in PropMeshes.POLE_WIRES:
		wires.append([xa * w, xb * w, span * 0.018, false])
	wires.append([xa * PropMeshes.POLE_PHONE, xb * PropMeshes.POLE_PHONE, span * 0.03, true])
	for w: Array in wires:
		if not _cable_clear(w[0], w[1], w[2]) or _wire_too_low(w[0], w[1], w[2]):
			return
	for w: Array in wires:
		_add_cable(w[0], w[1], w[2], w[3])


## Fil du poteau à la façade de l'immeuble le plus proche, du côté du poteau.
func _service_drop(pole: IslandMap.Prop) -> void:
	var from := pole_transform(pole) * Vector3(0, 7.3, 0.12)
	var best_d := 16.0
	var best := Vector3.ZERO
	for i in _buildings_near(Vector2(from.x, from.z), 20.0):
		var b := map.buildings[i]
		if b.row != 0 or b.front == 0.0:
			continue
		var xf := Transform3D(Basis(Vector3.UP, b.yaw), b.position)
		var local := _inverse[i] * from
		var hz := b.size.z * 0.5
		# Le poteau doit être devant la façade sur rue.
		if local.z * b.front < hz + 1.0:
			continue
		var x := clampf(local.x, -b.size.x * 0.5 + 1.0, b.size.x * 0.5 - 1.0)
		var foot := xf * Vector3(x, 0, b.front * hz)
		var ground := map.height_at(foot.x, foot.z)
		var y := minf(ground + 4.6, b.position.y + b.size.y - 0.8) - b.position.y
		var anchor := xf * Vector3(x, y, b.front * (hz + 0.05))
		var d := Vector2(anchor.x - from.x, anchor.z - from.z).length()
		if d < best_d and anchor.y < from.y and anchor.y > ground + 2.8:
			best_d = d
			best = anchor
	if best != Vector3.ZERO and _cable_clear(from, best, 0.3, true):
		_add_cable(from, best, 0.3, false)


## Le câble descend-il trop près du sol quelque part ?
func _wire_too_low(a: Vector3, b: Vector3, sag: float) -> bool:
	for k in range(1, 12):
		var q := cable_point(a, b, sag, k / 12.0)
		if q.y - map.height_at(q.x, q.z) < MIN_WIRE_CLEARANCE:
			return true
	return false


func _add_cable(a: Vector3, b: Vector3, sag: float, thick: bool) -> void:
	var cable := IslandMap.Cable.new()
	cable.a = a
	cable.b = b
	cable.sag = sag
	cable.thick = thick
	map.cables.append(cable)


## Point d'un câble à `t` (0 en `a`, 1 en `b`) : une parabole sous la corde.
static func cable_point(a: Vector3, b: Vector3, sag: float, t: float) -> Vector3:
	return a.lerp(b, t) - Vector3(0, 4.0 * sag * t * (1.0 - t), 0)


## Le câble ne traverse aucun immeuble (`to_facade` : sauf le bout, sur la façade).
func _cable_clear(a: Vector3, b: Vector3, sag: float, to_facade := false) -> bool:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var near: Array = []
	for i: int in _buildings_near((a2 + b2) * 0.5, a2.distance_to(b2) * 0.5):
		var c := Vector2(map.buildings[i].position.x, map.buildings[i].position.z)
		if Geometry2D.get_closest_point_to_segment(c, a2, b2).distance_to(c) < _reach[i] + 0.5:
			near.append(i)
	if near.is_empty():
		return true
	var steps := 12
	for k in range(1, steps - (1 if to_facade else 0)):
		var q := cable_point(a, b, sag, float(k) / steps)
		for i: int in near:
			if _inside_building(i, q, 0.3):
				return false
	return true


func _inside_building(i: int, q: Vector3, margin: float) -> bool:
	var b := map.buildings[i]
	var local := _inverse[i] * q
	return absf(local.x) < b.size.x * 0.5 + margin and absf(local.z) < b.size.z * 0.5 + margin \
			and local.y < b.size.y + margin


## Immeubles dont l'emprise peut toucher le disque (p, radius).
func _buildings_near(p: Vector2, radius: float) -> Array:
	var out: Array = []
	var r := ceili((radius + 24.0) / BUCKET)
	var c := Vector2i(floori(p.x / BUCKET), floori(p.y / BUCKET))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			for i: int in _buckets.get(c + Vector2i(dx, dz), []):
				var b := map.buildings[i]
				if Vector2(b.position.x - p.x, b.position.z - p.y).length() < radius + _reach[i] + 1.0:
					out.append(i)
	return out


# --- Panneaux publicitaires ---------------------------------------------------------

func _place_billboards() -> void:
	var last_ad := -1
	for road in map.roads:
		if road.type != &"avenue" and road.type != &"route":
			continue
		rng.seed = G.local_seed(279, road.key())
		for side: float in [1.0, -1.0]:
			var s := road.trim_start + rng.randf_range(20.0, 80.0)
			var end := road.length() - road.trim_end - 20.0
			while s < end:
				var at: Array = IslandBuilder.road_point(road, s)
				var p: Vector3 = at[0]
				var t := Vector2((at[1] as Vector3).x, (at[1] as Vector3).z)
				var out := Vector2(-t.y, t.x) * side
				var center := Vector2(p.x, p.z) + out * (road.half_width + G.SIDEWALK + 3.0)
				var zone := map.zone_at(center.x, center.y)
				if zone != null and rng.randf() < zone.billboards * 0.5:
					var ad := rng.randi() % ADS.size()
					if ad == last_ad:
						ad = (ad + 1) % ADS.size()
					if _try_billboard(center, t, out, ad):
						last_ad = ad
						s += rng.randf_range(150.0, 260.0)
						continue
				s += 40.0


func _try_billboard(center: Vector2, t: Vector2, out: Vector2, ad: int) -> bool:
	if gen._near_junction(center, 6.0):
		return false
	var cells := gen._rect_points(center, t, Vector2(4.2, 1.2), 1.0)
	for q in cells:
		var k := gen._occ_index(q)
		if k < 0 or gen._occ[k] >= G.OCC_SOLID or map.coast_distance_at(q.x, q.y) < 4.0:
			return false
		if map.road_clearance_at(q.x, q.y).x < G.SIDEWALK + 1.0:
			return false
	var legs := [center + t * BILLBOARD_LEGS * 0.5, center - t * BILLBOARD_LEGS * 0.5]
	var g0 := map.height_at(legs[0].x, legs[0].y)
	var g1 := map.height_at(legs[1].x, legs[1].y)
	if absf(g0 - g1) > 3.0:
		return false
	for q in cells:
		gen._occ[gen._occ_index(q)] = G.OCC_SOLID
	var bb := IslandMap.Billboard.new()
	bb.position = Vector3(center.x, maxf(g0, g1), center.y)
	bb.yaw = atan2(out.x, out.y)
	bb.lift = BILLBOARD_LIFT
	bb.drop = absf(g0 - g1) + 0.4
	bb.ad = ad
	bb.zone_index = map.zone_index_at(center.x, center.y)
	map.billboards.append(bb)
	return true


# --- Parkings ---------------------------------------------------------------------

func _place_lots() -> void:
	var names: Array = LOT_NAMES.duplicate()
	for road in map.roads:
		if road.bare or (road.type != &"avenue" and road.type != &"rue" and road.type != &"route"):
			continue
		rng.seed = G.local_seed(379, road.key())
		for side: float in [1.0, -1.0]:
			var s := road.trim_start + rng.randf_range(10.0, 40.0)
			var end := road.length() - road.trim_end - 10.0
			while s < end - 20.0:
				var at: Array = IslandBuilder.road_point(road, s)
				var p: Vector3 = at[0]
				var t := Vector2((at[1] as Vector3).x, (at[1] as Vector3).z)
				var out := Vector2(-t.y, t.x) * side
				var probe := Vector2(p.x, p.z) + out * (road.half_width + 10.0)
				var zone := map.zone_at(probe.x, probe.y)
				if zone != null and rng.randf() < zone.parking_lots * 0.6:
					var stalls := rng.randi_range(6, 11)
					var w := stalls * STALL.x + 1.6
					var center := Vector2(p.x, p.z) + t * (w * 0.5) + out * (road.half_width + G.SIDEWALK + 0.4 + LOT_DEPTH * 0.5)
					if names.is_empty():
						names = LOT_NAMES.duplicate()
					var lot_name: String = names.pop_at(rng.randi() % names.size())
					if _try_lot(center, t, out, Vector2(w, LOT_DEPTH), lot_name, zone):
						s += w + rng.randf_range(90.0, 180.0)
						continue
				s += 14.0


func _try_lot(center: Vector2, t: Vector2, out: Vector2, size: Vector2, lot_name: String, zone: ZoneData) -> bool:
	if gen._near_junction(center, size.x * 0.5):
		return false
	var cells := gen._rect_points(center, t, size * 0.5 + Vector2(0.5, 0.5), 2.0)
	var low := INF
	var high := -INF
	for q in cells:
		var k := gen._occ_index(q)
		if k < 0 or gen._occ[k] >= G.OCC_SOLID or map.coast_distance_at(q.x, q.y) < 5.0:
			return false
		if map.road_clearance_at(q.x, q.y).x < G.SIDEWALK - 0.2:
			return false
		var h := map.height_at(q.x, q.y)
		low = minf(low, h)
		high = maxf(high, h)
	if high - low > 1.6:
		return false
	for q in cells:
		var k := gen._occ_index(q)
		if gen._occ[k] == 0:
			gen._occ[k] = G.OCC_SOLID
	var lot := IslandMap.ParkingLot.new()
	lot.position = Vector3(center.x, (low + high) * 0.5, center.y)
	lot.yaw = atan2(out.x, out.y)
	lot.size = size
	lot.name = lot_name
	lot.zone_index = map.zone_index_at(center.x, center.y)
	map.lots.append(lot)
	var xf := lot.transform()
	# Voitures garées en marche avant au fond (le nez vers +Z).
	var facing := Vector2(out.x, out.y)
	for x in lot_stalls(lot):
		if rng.randf() >= LOT_FILL:
			continue
		var at := xf * Vector3(x, 0, size.y * 0.5 - STALL.y * 0.5)
		var spot := IslandMap.ParkingSpot.new()
		spot.length = STALL.y + 0.4
		spot.position = Vector3(at.x, map.height_at(at.x, at.z) + LOT_LIFT, at.z)
		spot.yaw = atan2(-facing.x, -facing.y)
		spot.zone_index = lot.zone_index
		map.parking.append(spot)
	# Clôture sur trois côtés (l'entrée donne sur la rue).
	var kind := &"barbele" if zone.barbed_wire else (&"grillage" if zone.garden_walls <= 0.0 else &"muret")
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var corners := [Vector3(-hx, 0, -hz + 1.5), Vector3(-hx, 0, hz), Vector3(hx, 0, hz), Vector3(hx, 0, -hz + 1.5)]
	for k in 3:
		_add_fence(kind, xf * corners[k], xf * corners[k + 1], 0.9 if kind == &"muret" else 2.2,
				_wall_color(zone))
	return true


## Abscisses locales (X) du milieu des places d'un parking.
static func lot_stalls(lot: IslandMap.ParkingLot) -> PackedFloat32Array:
	var n := floori((lot.size.x - 1.0) / STALL.x)
	var out := PackedFloat32Array()
	for k in n:
		out.append((k - (n - 1) * 0.5) * STALL.x)
	return out


# --- Grillages et murets ------------------------------------------------------------

func _add_fence(kind: StringName, a: Vector3, b: Vector3, height: float, color: Color) -> void:
	var fence := IslandMap.Fence.new()
	fence.kind = kind
	fence.a = Vector3(a.x, map.height_at(a.x, a.z), a.z)
	fence.b = Vector3(b.x, map.height_at(b.x, b.z), b.z)
	fence.height = height
	fence.color = color
	map.fences.append(fence)


func _wall_color(zone: ZoneData) -> Color:
	if zone.wall_colors.is_empty():
		return Color(0.9, 0.86, 0.76)
	return zone.wall_colors[rng.randi() % zone.wall_colors.size()]


## Terrains vagues au bord des rues : un grillage derrière le trottoir. On suit
## les points de la route (tous les ~4 m).
func _place_vacant_fences() -> void:
	for road in map.roads:
		if road.bare or not L.ROAD_TYPES[road.type]["buildings"]:
			continue
		rng.seed = G.local_seed(479, road.key())
		var s0 := road.trim_start + 6.0
		var end := road.length() - road.trim_end - 6.0
		for side: float in [1.0, -1.0]:
			var run := PackedVector2Array()
			for idx in range(1, road.points.size() - 1):
				var s := road.distances[idx]
				if s < s0:
					continue
				if s > end:
					break
				var p := Vector2(road.points[idx].x, road.points[idx].z)
				var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
						- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
				var out := Vector2(-t.y, t.x) * side
				var pos := p + out * (road.half_width + G.SIDEWALK + FENCE_INSET)
				if _vacant(pos, out):
					run.append(pos)
				else:
					_close_run(run)
					run = PackedVector2Array()
			_close_run(run)


## Personne devant ni derrière la ligne du grillage (terrain vague).
func _vacant(pos: Vector2, out: Vector2) -> bool:
	var zone := map.zone_at(pos.x, pos.y)
	if zone == null or zone.fences <= 0.0:
		return false
	for d: float in [0.0, 1.0, 4.0, 8.0]:
		var k := gen._occ_index(pos + out * d)
		if k < 0:
			return false
		var occ := gen._occ[k]
		if occ >= G.OCC_SOLID or (d >= 4.0 and occ != 0):
			return false
	if map.coast_distance_at(pos.x, pos.y) < 4.0:
		return false
	if map.road_clearance_at(pos.x, pos.y).x < G.SIDEWALK + FENCE_INSET - 0.3:
		return false
	return not gen._near_junction(pos, 3.0)


func _close_run(run: PackedVector2Array) -> void:
	if run.size() < 2 or run[0].distance_to(run[run.size() - 1]) < FENCE_MIN_RUN:
		return
	var mid := run[run.size() / 2]
	var zone := map.zone_at(mid.x, mid.y)
	if zone == null or rng.randf() >= zone.fences:
		return
	var kind := &"barbele" if zone.barbed_wire else &"grillage"
	# Un trou dans le grillage de temps en temps (un pan manquant).
	var hole := rng.randi_range(0, (run.size() - 1) / 2) if rng.randf() < 0.3 else -1
	var k := 0
	var piece := 0
	while k < run.size() - 1:
		var k2 := mini(k + 2, run.size() - 1)
		if piece != hole:
			var a := run[k]
			var b := run[k2]
			_add_fence(kind, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), 2.2, Color.WHITE)
		for q in [run[k], run[k2]]:
			var c := gen._occ_index(q)
			if c >= 0 and gen._occ[c] == 0:
				gen._occ[c] = G.OCC_FURNITURE
		k = k2
		piece += 1


## Jardins de devant (quartiers résidentiels) : muret avec portillon et retours
## jusqu'aux coins de la maison.
func _place_garden_walls() -> void:
	var shopfront := {}
	for sf in map.storefronts:
		shopfront[sf.building] = true
	var near_props := _prop_buckets()
	for i in map.buildings.size():
		var b := map.buildings[i]
		if b.row != 0 or b.front == 0.0 or shopfront.has(i):
			continue
		var zone := map.zones[b.zone_index - 1]
		rng.seed = G.spot_seed(579, b.position)
		if zone.garden_walls <= 0.0 or zone.building_setback < 4.0 or rng.randf() >= zone.garden_walls:
			continue
		var xf := Transform3D(Basis(Vector3.UP, b.yaw), Vector3(b.position.x, 0, b.position.z))
		var hz := b.size.z * 0.5
		var hx := b.size.x * 0.5 + 0.5
		var wall_z := b.front * (hz + zone.building_setback - WALL_INSET)
		var house_z := b.front * (hz + 0.1)
		var front := [Vector3(-hx, 0, wall_z), Vector3(-GATE * 0.5, 0, wall_z),
				Vector3(GATE * 0.5, 0, wall_z), Vector3(hx, 0, wall_z)]
		var sides := [[Vector3(-hx, 0, house_z), Vector3(-hx, 0, wall_z)],
				[Vector3(hx, 0, wall_z), Vector3(hx, 0, house_z)]]
		var ok := true
		for piece: Array in [[front[0], front[3]], sides[0], sides[1]]:
			if not _wall_clear(xf * (piece[0] as Vector3), xf * (piece[1] as Vector3), i, near_props):
				ok = false
				break
		if not ok:
			continue
		var color := _wall_color(zone)
		_add_fence(&"muret", xf * front[0], xf * front[1], zone.wall_height, color)
		_add_fence(&"muret", xf * front[2], xf * front[3], zone.wall_height, color)
		for piece: Array in sides:
			_add_fence(&"muret", xf * (piece[0] as Vector3), xf * (piece[1] as Vector3), zone.wall_height, color)
		var garden := IslandMap.Garden.new()
		garden.building = i
		garden.gate = xf * Vector3(0, 0, wall_z)
		garden.gate.y = map.height_at(garden.gate.x, garden.gate.z)
		garden.depth = zone.building_setback - WALL_INSET
		garden.half_width = hx
		garden.wall_height = zone.wall_height
		garden.wall_color = color
		map.gardens.append(garden)


## Rien sur le tracé du muret : ni trottoir, ni objet, ni autre bâtiment.
func _wall_clear(a: Vector3, b: Vector3, own: int, near_props: Dictionary) -> bool:
	var length := Vector2(b.x - a.x, b.z - a.z).length()
	var n := maxi(ceili(length / 1.0), 1)
	var near := _buildings_near(Vector2(a.x + b.x, a.z + b.z) * 0.5, length * 0.5 + 1.0)
	for k in n + 1:
		var q := a.lerp(b, float(k) / n)
		var q2 := Vector2(q.x, q.z)
		if map.road_clearance_at(q.x, q.z).x < G.SIDEWALK + 0.6 or map.coast_distance_at(q.x, q.z) < 3.0:
			return false
		var c := gen._occ_index(q2)
		if c < 0 or gen._occ[c] == G.OCC_FURNITURE:
			return false
		for idx in near:
			if idx != own and _inside_building(idx, Vector3(q.x, map.buildings[idx].position.y + 1.0, q.z), 0.6):
				return false
		var cell := Vector2i(floori(q.x / 4.0), floori(q.z / 4.0))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for other: Vector3 in near_props.get(cell + Vector2i(dx, dz), []):
					if Vector2(other.x, other.y).distance_to(q2) < other.z:
						return false
	for shop in map.shops:
		if Vector2(shop.position.x - a.x, shop.position.z - a.z).length() < 25.0:
			return false
	for svc in map.services:
		if Vector2(svc.position.x - a.x, svc.position.z - a.z).length() < 45.0:
			return false
	return true


## Objets, palmiers et bouts de clôtures rangés par case de 4 m : (x, z, distance
## à garder).
func _prop_buckets() -> Dictionary:
	var out := {}
	var points: Array[Vector3] = []
	for prop in map.props:
		var keep := 1.0 if prop.kind == &"arret_bus" else 0.75
		points.append(Vector3(prop.position.x, prop.position.z, keep))
	for palm in map.palms:
		points.append(Vector3(palm.origin.x, palm.origin.z, 0.5))
	for fence in map.fences:
		points.append(Vector3(fence.a.x, fence.a.z, 0.5))
		points.append(Vector3(fence.b.x, fence.b.z, 0.5))
	for p in points:
		var cell := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
		if not out.has(cell):
			out[cell] = []
		out[cell].append(p)
	return out
