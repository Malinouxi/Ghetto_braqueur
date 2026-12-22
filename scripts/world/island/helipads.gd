class_name Helipads
extends RefCounted
## Hélistations (J7) : une sur l'aire de l'aérodrome, une sur le toit de
## l'hôpital (on y monte par une échelle sur la façade, côté cour), une à la
## poupe de *La Dolce Mafia*. Chacune a son hélicoptère (AircraftSpots le crée et
## le remet en place quand elle est loin). Dernière passe du générateur, sans
## tirage au sort : rien ne bouge ailleurs sur l'île.
##
## `IslandMap.helipads` : {"site", "position" (dessus de l'aire), "yaw" (cap
## de l'hélicoptère posé), "radius", "heli" (fichier de data/aircraft),
## "painted" (l'aire est à dessiner : pas celle du yacht, déjà peinte)}.

const L := preload("res://scripts/world/island/island_layout.gd")
## Rayon d'une aire peinte (m).
const PAD_RADIUS := 5.0
## Aire de l'aérodrome, au sud des avionnettes.
const AIRFIELD_PAD := Vector2(-1048.0, -896.0)
const AIRFIELD_YAW := PI * 0.5
## Sur le toit de l'hôpital (repère du bâtiment, ServiceModel) : centre de
## l'aire à plat, et l'échelle de la façade (x).
const HOSPITAL_PAD := Vector2(-4.5, 4.0)
const HOSPITAL_LADDER_X := -11.2
## Au nord de la piste, à côté des hangars, le nez vers la piste (+Z) :
## [où, cap, fichier].
const NORTH_APRON := [[Vector2(-985.0, -993.0), PI, "flecha_dorada"], [Vector2(-1010.0, -991.0), PI, "abeja"],
		[Vector2(-1045.0, -994.0), PI, "camello"]]
## Dans la cour de la base militaire, derrière le casernement (repère du bâtiment).
const BASE_SPOT := Vector3(-18.0, 0.0, 17.5)
const BASE_YAW := PI * 0.5
## Sur le sable sec de la Grande Plage, dans l'axe du rivage.
const BEACH_SPOT := Vector2(-122.0, 870.0)
const BEACH_YAW := PI * 0.5
const MARINA_SPOT := Vector2(995.0, 490.0)
## Les appareils de fuite (retours d'après la 1.9) : [autour d'où, fichier,
## cap]. Le coin dégagé le plus proche est cherché (`_clear_spot`) ; rien n'est
## déplacé pour eux, ils ne sont créés que quand elle approche (« lazy »).
const GROUND_SPOTS := [
	[Vector2(-420.0, 868.0), "colibri", PI * 0.5],  # baptêmes de l'air, Grande Plage
	[Vector2(330.0, 885.0), "murcielago", PI * 0.5],  # l'autre bout de la plage
	[Vector2(-900.0, -40.0), "colibri", 0.0],  # le port
	[Vector2(-660.0, 330.0), "murcielago", 0.0],  # un terrain vague du ghetto
	[Vector2(700.0, 230.0), "colibri", PI * 0.5],  # le golf
	[Vector2(900.0, -180.0), "padrino", 0.0],  # les pelouses des Hauts
	[Vector2(60.0, -210.0), "colibri", 0.0],  # les Palmiers
	[Vector2(-560.0, -640.0), "angel_urgencias", 0.0],  # secours de la carrière
	[Vector2(760.0, 480.0), "padrino", PI * 0.5],  # derrière la marina
]
## Hydravions à flot : [autour d'où, cap].
const WATER_SPOTS := [
	[Vector2(-250.0, 985.0), PI],  # devant la Grande Plage
	[Vector2(-1290.0, 420.0), PI * 0.5],  # la côte ouest, sous le ghetto
	[Vector2(385.0, -1120.0), 0.0],  # la côte nord, à l'entrée d'une calanque
	[Vector2(1375.0, 60.0), -PI * 0.5],  # la Corniche
]
## Toits d'immeubles : [autour d'où, fichier]. Une échelle sur la façade.
const ROOF_SPOTS := [
	[Vector2(-50.0, 420.0), "colibri"],
	[Vector2(180.0, 480.0), "padrino"],
	[Vector2(-560.0, 160.0), "colibri"],
	[Vector2(-860.0, 60.0), "angel_urgencias"],
]
## Un toit où se poser : côté et hauteurs (m).
const ROOF_SIDE := 13.0
const ROOF_HEIGHT := Vector2(6.0, 17.0)
## Rayon dégagé autour d'une place au sol, et pente permise (m).
const CLEAR_RADIUS := 8.0
const CLEAR_DROP := 0.45
const SEARCH_RADIUS := 170.0
## À flot : distance au rivage (m, négative en mer).
const AFLOAT_COAST := Vector2(-48.0, -22.0)
## Rayon de l'aire du yacht (plus étroite : la poupe fait 9 m).
const YACHT_PAD_RADIUS := 4.2


static func place(gen: IslandGenerator) -> void:
	var map := gen.map
	var pads: Array[Dictionary] = []
	if not map.airfield.is_empty():
		var at := Vector3(AIRFIELD_PAD.x, 0.0, AIRFIELD_PAD.y)
		at.y = map.height_at(at.x, at.z)
		pads.append({"site": &"aerodrome", "position": at, "yaw": AIRFIELD_YAW, "radius": PAD_RADIUS,
				"heli": "colibri", "painted": true})
	for svc in map.services:
		if svc.kind != ServiceModel.HOPITAL:
			continue
		var xf := svc.transform()
		var roof := ServiceModel.roof_height(svc.kind)
		pads.append({"site": &"hopital", "position": xf * Vector3(HOSPITAL_PAD.x, roof, HOSPITAL_PAD.y),
				"yaw": svc.yaw + PI * 0.5, "radius": PAD_RADIUS, "heli": "angel_urgencias", "painted": true})
		# Échelle sur la façade, au bout à gauche (côté cour, vers la rue).
		var fz := ServiceModel.facade_z(svc.kind)
		map.ladders.append({"position": xf * Vector3(HOSPITAL_LADDER_X, roof, fz), "out": xf.basis * Vector3.FORWARD,
				"bottom": svc.position.y, "ground": svc.position.y, "site": &"toit"})
		break
	if map.marina.has("mafia"):
		var yacht: Dictionary = map.marina["mafia"]
		var xf := Transform3D(Basis(Vector3.UP, yacht["yaw"]), yacht["position"])
		var half: float = yacht["length"] * 0.5
		pads.append({"site": &"yacht", "position": xf * Vector3(0.0, Seaside.MAFIA_DECK, half - Seaside.MAFIA_PAD),
				"yaw": float(yacht["yaw"]) + PI * 0.5, "radius": YACHT_PAD_RADIUS, "heli": "padrino", "painted": false})
	map.helipads = pads
	map.aircraft_spots = _more_spots(map)
	_escape_spots(gen)


## Les autres appareils (refonte des aéronefs) : {"position", "yaw", "file"}.
## Rien n'est déplacé pour eux : des coins de l'île déjà dégagés.
static func _more_spots(map: IslandMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not map.airfield.is_empty():
		for spec: Array in NORTH_APRON:
			out.append(_ground_spot(map, spec[0], float(spec[1]), spec[2]))
	for svc in map.services:
		if svc.kind == LandmarkModel.BASE:
			var at := svc.transform() * BASE_SPOT
			out.append({"position": at, "yaw": svc.yaw + BASE_YAW, "file": "mastin_loco"})
			break
	if not map.beach.is_empty():
		out.append(_ground_spot(map, BEACH_SPOT, BEACH_YAW, "murcielago"))
	if not map.marina.is_empty():
		# À flot, au bout du premier ponton, le nez au large.
		out.append({"position": Vector3(MARINA_SPOT.x, 0.0, MARINA_SPOT.y), "yaw": -PI * 0.5, "file": "pato_borracho", "afloat": true})
	return out


## Les appareils de fuite : toits d'abord (ils réservent leur immeuble), puis
## coins dégagés au sol, puis à flot.
static func _escape_spots(gen: IslandGenerator) -> void:
	var map := gen.map
	for spec: Array in ROOF_SPOTS:
		var b := _roof_near(map, spec[0])
		if b == null:
			continue
		b.kept_clear = true
		b.roof = IslandMap.ROOF_FLAT
		b.details = 0
		var xf := Transform3D(Basis(Vector3.UP, b.yaw), b.position)
		var at := xf * Vector3(0.0, b.size.y, 0.0)
		map.aircraft_spots.append({"position": at, "yaw": b.yaw + PI * 0.5, "file": spec[1], "lazy": true, "where": &"toit",
				"pad": true, "radius": PAD_RADIUS})
		var foot := _ladder_foot(map, b)
		map.ladders.append({"position": xf * Vector3(foot.x, b.size.y, b.front * b.size.z * 0.5),
				"out": xf.basis * Vector3(0.0, 0.0, b.front), "bottom": foot.y, "ground": foot.y, "site": &"toit", "escape": true})
	for spec: Array in GROUND_SPOTS:
		var at := _clear_spot(gen, spec[0])
		if at == Vector2.INF:
			continue
		var spot := _ground_spot(map, at, float(spec[2]), spec[1])
		spot.merge({"lazy": true, "where": &"sol"})
		map.aircraft_spots.append(spot)
		# Le décor des rues, qui vient après, la laisse dégagée.
		gen._mark_disc(at, CLEAR_RADIUS)
	for spec: Array in WATER_SPOTS:
		var at := _water_spot(map, spec[0])
		if at != Vector2.INF:
			map.aircraft_spots.append({"position": Vector3(at.x, 0.0, at.y), "yaw": spec[1], "file": "pato_borracho",
					"afloat": true, "lazy": true, "where": &"mer"})


## L'immeuble au toit utilisable le plus proche de `around`, ou null.
static func _roof_near(map: IslandMap, around: Vector2) -> IslandMap.Building:
	var best: IslandMap.Building = null
	var best_d := INF
	for b in map.buildings:
		var d := Vector2(b.position.x, b.position.z).distance_to(around)
		if d >= best_d or d > 260.0 or b.row != 0 or b.front == 0.0 or b.base >= 0 or b.kept_clear:
			continue
		if minf(b.size.x, b.size.z) < ROOF_SIDE or b.size.y < ROOF_HEIGHT.x or b.size.y > ROOF_HEIGHT.y:
			continue
		if _ladder_foot(map, b) == Vector2.INF or not _open_sky(map, b):
			continue
		best = b
		best_d = d
	return best


## Rien de plus haut que ce toit à portée de pales.
static func _open_sky(map: IslandMap, b: IslandMap.Building) -> bool:
	var top := b.position.y + b.size.y
	for o in map.buildings:
		if o == b or o.position.y + o.size.y < top - 0.5:
			continue
		var reach := Vector2(o.size.x, o.size.z).length() * 0.5 + 9.0
		if Vector2(o.position.x - b.position.x, o.position.z - b.position.z).length() < reach:
			return false
	return true


## Pied de l'échelle d'un toit : (x local, altitude du sol) à un bout de la
## façade sur rue ; INF si le sol n'y est ni dégagé ni à portée.
static func _ladder_foot(map: IslandMap, b: IslandMap.Building) -> Vector2:
	var xf := Transform3D(Basis(Vector3.UP, b.yaw), b.position)
	for side: float in [1.0, -1.0]:
		var x := side * (b.size.x * 0.5 - 0.8)
		var foot := xf * Vector3(x, 0.0, b.front * (b.size.z * 0.5 + 0.6))
		var blocked := false
		for prop in map.props:
			if Vector2(prop.position.x - foot.x, prop.position.z - foot.z).length_squared() < 1.4:
				blocked = true
				break
		if not blocked and map.road_clearance_at(foot.x, foot.z).x > 0.3:
			return Vector2(x, map.ground_at(foot.x, foot.z))
	return Vector2.INF


## Le coin plat et vide le plus proche de `around` (en spirale), ou INF.
static func _clear_spot(gen: IslandGenerator, around: Vector2) -> Vector2:
	var d := 0.0
	while d <= SEARCH_RADIUS:
		var n := maxi(ceili(TAU * d / 8.0), 1)
		for k in n:
			var p := around + Vector2.from_angle(TAU * k / n) * d
			if _is_clear(gen, p):
				return p
		d += 6.0
	return Vector2.INF


static func _is_clear(gen: IslandGenerator, p: Vector2) -> bool:
	var map := gen.map
	if not map.is_land(p.x, p.y) or map.coast_distance_at(p.x, p.y) < 10.0 or map.road_clearance_at(p.x, p.y).x < CLEAR_RADIUS:
		return false
	var h := map.height_at(p.x, p.y)
	for ring: float in [CLEAR_RADIUS * 0.5, CLEAR_RADIUS]:
		for k in 12:
			var q := p + Vector2.from_angle(TAU * k / 12.0) * ring
			var cell := gen._occ_index(q)
			if cell < 0 or gen._occ[cell] != 0 or absf(map.height_at(q.x, q.y) - h) > CLEAR_DROP:
				return false
	for list: Array in [map.palms.map(func(t: Transform3D) -> Vector3: return t.origin), map.plants, map.rocks, map.boxes, map.props,
			map.scenario_points, map.billboards]:
		for item: Variant in list:
			var at: Vector3 = item if item is Vector3 else item.position
			if Vector2(at.x - p.x, at.z - p.y).length_squared() < CLEAR_RADIUS * CLEAR_RADIUS:
				return false
	for jump in map.jumps:
		if Vector2(jump.position.x - p.x, jump.position.z - p.y).length() < 45.0:
			return false
	for spot in map.aircraft_spots + map.helipads:
		var at: Vector3 = spot["position"]
		if Vector2(at.x - p.x, at.z - p.y).length() < 30.0:
			return false
	return not Collectibles.in_building(map, Vector3(p.x, h, p.y), CLEAR_RADIUS)


## Le coin d'eau calme le plus proche de `around`, près du bord, ou INF.
static func _water_spot(map: IslandMap, around: Vector2) -> Vector2:
	var d := 0.0
	while d <= 260.0:
		var n := maxi(ceili(TAU * d / 14.0), 1)
		for k in n:
			var p := around + Vector2.from_angle(TAU * k / n) * d
			var coast := map.coast_distance_at(p.x, p.y)
			if coast < AFLOAT_COAST.x or coast > AFLOAT_COAST.y:
				continue
			var free := true
			for i in 8:
				var q := p + Vector2.from_angle(TAU * i / 8.0) * 10.0
				free = free and map.coast_distance_at(q.x, q.y) < -10.0
			for ramp: Array in L.SEA_JUMPS:
				free = free and Vector2(ramp[0], ramp[1]).distance_to(p) > 60.0
			if free:
				return p
		d += 14.0
	return Vector2.INF


static func _ground_spot(map: IslandMap, at: Vector2, yaw: float, file: String) -> Dictionary:
	return {"position": Vector3(at.x, map.ground_at(at.x, at.y), at.y), "yaw": yaw, "file": file}


## Où poser l'hélicoptère d'une aire : nez au cap de l'aire, le centre du
## rotor (pas les patins, la queue dépasse derrière) au milieu.
static func heli_transform(pad: Dictionary) -> Transform3D:
	var basis := Basis(Vector3.UP, float(pad["yaw"]))
	var at: Vector3 = pad["position"]
	return Transform3D(basis, at - basis * Vector3(0.0, 0.0, HeliModel.rotor_middle(VehicleCatalog.aircraft(pad["heli"]))) + Vector3.UP * 0.05)
