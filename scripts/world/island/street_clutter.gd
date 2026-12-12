class_name StreetClutter
extends RefCounted
## Décor des rues (refonte « Rétro », étape 3) : la vie qui encombre les
## trottoirs de Puerto Ghetto. Devant les vitrines, des étals de fruits, des
## terrasses de café aux parasols délavés et des kiosques à journaux ; contre
## les façades des quartiers sales, des cartons, du linge qui sèche (il bouge
## au vent : `shaders/laundry.gdshader`) et des herbes folles au pied des
## murs ; au ghetto, des voitures sur cales ; au port, des caisses de poisson,
## des filets et des pneus au pied des échelles du quai.
##
## Tout devient du mobilier (`IslandMap.props`, nouveaux types de
## `PropMeshes`) : un MultiMesh par type et par morceau, collisions des gros
## objets. Dernière passe du générateur, tirages locaux (sel 149) : rien
## d'autre sur l'île ne bouge.

const SALT := 149
## Types posés par cette passe.
const KINDS: Array[StringName] = [&"etal", &"kiosque", &"terrasse", &"bistrot", &"cartons", &"linge",
		&"herbes", &"cales", &"caisses_poisson", &"filets"]
## Distance mini au bord de l'asphalte : on ne pose rien sur le trottoir
## (les passants y marchent).
const KEEP_OFF_WALK := IslandGenerator.SIDEWALK + 0.2
## Place qu'il faut devant la façade (m) pour une terrasse sous parasol, et
## pour des tables sous l'auvent.
const TERRACE_ROOM := 3.1
const BISTRO_ROOM := 1.9
## Linge : longueur du fil, hauteur mini (au-dessus des enseignes).
const LINE_LENGTH := 5.0
const LINE_LOW := 5.0
## Case de la grille des obstacles (m).
const CELL := 4.0

var map: IslandMap
var _gen: IslandGenerator
## Obstacles déjà là : case → [[position, rayon], ...].
var _blockers := {}
## Vitrines par immeuble : index → [Storefront, ...].
var _fronts := {}


func place(gen: IslandGenerator) -> void:
	_gen = gen
	map = gen.map
	_index_blockers()
	_place_wrecks()
	_place_storefront_decor()
	_place_facades()
	_place_quays()


func _index_blockers() -> void:
	for prop in map.props:
		_block(prop.position, 0.6)
	for p in map.scenario_points:
		_block(p.position, 0.7)
	for shop in map.shops:
		_block(shop.position, 4.0)
	for service in map.services:
		_block(service.position, 6.0)
	for board in map.billboards:
		_block(board.position, 2.5)
	for ladder in map.ladders:
		_block(ladder["position"], 1.4)
	for bollard: Vector3 in map.port.get("bollards", PackedVector3Array()):
		_block(bollard, 0.5)
	for sf in map.storefronts:
		if not _fronts.has(sf.building):
			_fronts[sf.building] = []
		_fronts[sf.building].append(sf)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func _block(p: Vector3, radius: float) -> void:
	var c := _cell(p)
	if not _blockers.has(c):
		_blockers[c] = []
	_blockers[c].append([p, radius])


## Libre à `radius` près de tout ce qui est déjà posé.
func _free(p: Vector3, radius: float) -> bool:
	var c := _cell(p)
	var reach := 2 if radius > 1.5 else 1
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			for b: Array in _blockers.get(c + Vector2i(dx, dz), []):
				var q: Vector3 = b[0]
				if Vector2(q.x - p.x, q.z - p.z).length() < radius + float(b[1]):
					return false
	return true


## Hors du trottoir et de la chaussée, sur la terre ferme.
func _off_walk(p: Vector3, margin: float) -> bool:
	return map.is_land(p.x, p.z) and map.road_clearance_at(p.x, p.z).x >= KEEP_OFF_WALK + margin


func _add(kind: StringName, p: Vector3, yaw: float, zid: int, radius: float, lift := 0.0) -> IslandMap.Prop:
	var prop := IslandMap.Prop.new()
	prop.kind = kind
	prop.position = Vector3(p.x, map.height_at(p.x, p.z) + lift, p.z)
	prop.yaw = yaw
	prop.zone_index = zid
	map.props.append(prop)
	_block(prop.position, radius)
	return prop


# --- Voitures sur cales (terrains vagues des quartiers sales) -------------------

func _place_wrecks() -> void:
	for road in map.roads:
		if road.bare or road.points.size() < 3:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.local_seed(SALT, road.key())
		var hw := road.half_width
		var s := road.trim_start + 8.0
		var end := road.length() - road.trim_end - 8.0
		var idx := 1
		while s < end:
			while idx < road.points.size() - 2 and road.distances[idx] < s:
				idx += 1
			var p := Vector2(road.points[idx].x, road.points[idx].z)
			var t := (Vector2(road.points[idx + 1].x, road.points[idx + 1].z)
					- Vector2(road.points[idx - 1].x, road.points[idx - 1].z)).normalized()
			s += rng.randf_range(9.0, 15.0)
			if _gen._near_junction(p, 6.0):
				continue
			for side: float in [1.0, -1.0]:
				var out := Vector2(-t.y, t.x) * side
				var probe := p + out * (hw + 6.0)
				var zid := map.zone_index_at(probe.x, probe.y)
				if zid == IslandMap.SEA:
					continue
				var grime := map.zones[zid - 1].grime
				if grime < 0.5 or rng.randf() > 0.12 * grime:
					continue
				# Garée en épi, le nez vers la rue (on a volé les roues côté trottoir).
				var yaw := atan2(out.x, out.y) + rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.3 else 0.0)
				var at := p + out * (hw + IslandGenerator.SIDEWALK + 3.2) + t * rng.randf_range(-2.0, 2.0)
				if _free(Vector3(at.x, 0, at.y), 2.4) and _gen._put_prop(&"cales", at, yaw, zid, 2.4):
					_block((map.props.back() as IslandMap.Prop).position, 2.4)


# --- Devant les vitrines ---------------------------------------------------------

func _place_storefront_decor() -> void:
	for sf in map.storefronts:
		var zone := map.zones[sf.zone_index - 1]
		var total := zone.stall_chance + zone.terrace_chance + zone.kiosk_chance
		if total <= 0.0:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(SALT, sf.position)
		var roll := rng.randf()
		if roll >= total:
			continue
		# Repère de la vitrine : X le long de la façade, -Z vers la rue.
		var xf := Transform3D(Basis(Vector3.UP, sf.yaw), sf.position)
		var x0 := -sf.width * 0.5 + 1.45
		var x1 := sf.width * 0.5 - 0.2
		var room := map.road_clearance_at(sf.position.x, sf.position.z).x - KEEP_OFF_WALK
		if roll < zone.stall_chance:
			var at := xf * Vector3((x0 + x1) * 0.5, 0.0, -0.65)
			if room >= 1.3 and _free(at, 1.0) and _off_walk(at, 0.45):
				_add(&"etal", at, sf.yaw, sf.zone_index, 1.0)
		elif roll < zone.stall_chance + zone.terrace_chance:
			var kind := &"terrasse" if room >= TERRACE_ROOM else &"bistrot"
			if room < BISTRO_ROOM:
				continue
			var depth := -2.15 if kind == &"terrasse" else -0.95
			var tables := 2 if x1 - x0 >= 4.2 else 1
			for k in tables:
				var x := lerpf(x0, x1, (k + 0.5) / tables) if tables > 1 else (x0 + x1) * 0.5
				var at := xf * Vector3(x, 0.0, depth)
				if _free(at, 0.8) and _off_walk(at, 0.8 if kind == &"terrasse" else 0.4):
					_add(kind, at, sf.yaw + rng.randf_range(-0.25, 0.25), sf.zone_index, 0.8)
		else:
			var at := xf * Vector3(x1 - 0.8, 0.0, -0.8)
			if room >= 1.6 and _free(at, 0.9) and _off_walk(at, 0.6):
				_add(&"kiosque", at, sf.yaw, sf.zone_index, 0.9)


# --- Contre les façades ----------------------------------------------------------

func _place_facades() -> void:
	for bi in map.buildings.size():
		var b := map.buildings[bi]
		if b.front == 0.0 or b.row != 0:
			continue
		var zone := map.zones[b.zone_index - 1]
		if zone.grime <= 0.0 and zone.laundry <= 0.0:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(SALT, b.position, 1)
		var basis := Basis(Vector3.UP, b.yaw)
		var out := basis.z * b.front
		var facade := b.position + out * (b.size.z * 0.5)
		facade.y = 0.0
		# Le devant des objets (-Z) regarde la rue.
		var facing := atan2(out.x, out.z) + PI
		var half := b.size.x * 0.5
		# Cartons et sacs, à côté des vitrines (pas devant leur porte).
		var boxes := int(rng.randf() * 2.6 * zone.grime)
		for n in boxes:
			var slide := rng.randf_range(-half + 0.8, half - 0.8)
			var at := facade + out * 0.5 + basis.x * slide
			if not _in_front_of_shop(bi, at) and _free(at, 0.7) and _off_walk(at, 0.3):
				_add(&"cartons", at, facing + rng.randf_range(-0.3, 0.3), b.zone_index, 0.7)
		# Herbes folles au pied du mur.
		var weeds := int(rng.randf() * 4.5 * zone.grime)
		for n in weeds:
			var at := facade + out * 0.18 + basis.x * rng.randf_range(-half + 0.3, half - 0.3)
			if not _in_front_of_shop(bi, at) and _free(at, 0.25):
				_add(&"herbes", at, rng.randf() * TAU, b.zone_index, 0.25)
		# Linge en façade, loin des coins (les enseignes en lame y sont).
		if rng.randf() < zone.laundry and b.size.y >= LINE_LOW + 2.5 and b.size.x >= LINE_LENGTH + 5.0:
			var lines := 1 if rng.randf() < 0.6 or b.size.y < LINE_LOW + 5.0 else 2
			var slide := rng.randf_range(-half + 2.5 + LINE_LENGTH * 0.5, half - 2.5 - LINE_LENGTH * 0.5)
			var ground := map.height_at(facade.x + basis.x.x * slide, facade.z + basis.x.z * slide)
			var top := b.position.y + b.size.y - 1.5
			for k in lines:
				var y := ground + LINE_LOW + 3.0 * k + rng.randf_range(0.0, 0.6)
				if y > top:
					break
				var at := facade + basis.x * slide
				var prop := _add(&"linge", at, facing, b.zone_index, 0.0)
				prop.position.y = y


## Devant la vitrine d'une boutique de cet immeuble (porte et marchandises).
func _in_front_of_shop(building: int, p: Vector3) -> bool:
	for sf: IslandMap.Storefront in _fronts.get(building, []):
		var local := Transform3D(Basis(Vector3.UP, sf.yaw), sf.position).affine_inverse() * p
		if absf(local.x) < sf.width * 0.5 + 0.6:
			return true
	return false


# --- Quai du port ----------------------------------------------------------------

func _place_quays() -> void:
	for ladder: Dictionary in map.ladders:
		if ladder.get("site", &"") != &"port":
			continue
		var top: Vector3 = ladder["position"]
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(SALT, top, 2)
		var inland: Vector3 = -(ladder["out"] as Vector3)
		var along := inland.cross(Vector3.UP).normalized()
		var zid := map.zone_index_at(top.x + inland.x * 3.0, top.z + inland.z * 3.0)
		if zid == IslandMap.SEA:
			continue
		var facing := atan2(-inland.x, -inland.z)
		var kinds: Array[StringName] = [&"caisses_poisson", &"filets", &"pneus"]
		for k in kinds.size():
			if k > 0 and rng.randf() < 0.35:
				continue
			var side := -1.0 if k % 2 == 0 else 1.0
			var at := top + inland * rng.randf_range(2.3, 3.0) + along * side * (2.2 + 1.6 * (k / 2) + rng.randf_range(0.0, 0.8))
			if _free(at, 0.8):
				var prop := _add(kinds[k], at, facing + rng.randf_range(-0.4, 0.4), zid, 0.8)
				# Sur la dalle du quai (pas le terrain dessous).
				prop.position.y = top.y - 0.05
