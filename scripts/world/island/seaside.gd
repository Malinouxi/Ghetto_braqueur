class_name Seaside
extends RefCounted
## Plage et marina (J6), en deux temps dans IslandGenerator, comme Docks :
## - `reserve()` juste après la grille d'occupation : la promenade de bois, les
##   postes de maîtres-nageurs, les paillotes et l'esplanade de la marina
##   gardent leur place (ni immeubles, ni palmiers, ni serviettes dessus) ;
## - `place()` à la fin : lampadaires, bancs et palmiers de la promenade,
##   gens au travail (sauveteurs, barmans, marins), boucle des policiers à
##   quad ; à la marina, bittes et lampadaires du quai, pontons, bateaux
##   amarrés, capitainerie, places de parking, La Dolce Mafia au large.
## Tirages locaux (sel 103) : chaque objet repart d'une graine à sa place.
## Données : IslandMap.beach et IslandMap.marina. Construction : SeasideBuilder.

const L := preload("res://scripts/world/island/island_layout.gd")
const G := preload("res://scripts/world/island/island_generator.gd")

const SALT := 103

## Promenade : largeur du platelage, pas des échantillons (m), hauteur du
## platelage au-dessus du sable.
const PROMENADE_WIDTH := 5.0
const PROMENADE_STEP := 6.0
const DECK_HEIGHT := 0.2
## Le long de la promenade (en échantillons) : un lampadaire côté mer, un banc
## (face à la mer) côté ville, deux palmiers entre deux bancs.
const LAMP_EVERY := 6
const BENCH_EVERY := 9
## Postes de maîtres-nageurs : distance au rivage visée, écart entre deux (m).
const TOWER_COAST := 26.0
const TOWER_STEP := 230.0
## Paillotes : juste devant la promenade, côté mer ; écart entre deux (m).
const PAILLOTE_GAP := 8.5
const PAILLOTE_STEP := 330.0
const PAILLOTE_NAMES := ["CHEZ PEPITO", "EL MOJITO LOCO", "LE NAUFRAGÉ", "COCO BANDIDO", "LA BOUÉE PERCÉE"]
## Boucle des policiers à quad : à l'aller au bord de l'eau, au retour un peu
## plus haut (distance au rivage, m).
const PATROL_COAST := Vector2(3.5, 6.0)
const PATROL_STEP := 12.0
## Couloir gardé libre de part et d'autre de la boucle (m).
const PATROL_CLEAR := 2.5

## Marina : le bord du quai est un peu en avant de celui de la terre (m) : la
## dalle couvre la pente du terrain jusqu'à l'eau.
const QUAY_EDGE := 3.5
## Trois pontons partent du quai vers l'est, au ras de l'eau.
const PONTOONS_Z := [490.0, 520.0, 550.0]
const PONTOON_WIDTH := 3.0
const PONTOON_LENGTH := 96.0
const PONTOON_DECK := 0.6
## La passerelle descend du quai au ponton (longueur au sol).
const GANGWAY_RUN := 9.0
## Catways (doigts d'amarrage) : écart, longueur, largeur.
const CATWAY_STEP := 9.0
const CATWAY_LENGTH := 9.0
const CATWAY_WIDTH := 0.9
## Bateaux : genre → (longueur, largeur, hauteur du pont au-dessus de l'eau).
## Le hors-bord et la vedette sont de vrais bateaux (J7, mêmes mesures que
## leurs données : voir DRIVABLE), posés par Moorings ; le reste est du décor.
const BOATS := {
	&"hors_bord": Vector3(8.5, 2.4, 0.75),
	&"vedette": Vector3(9.5, 3.2, 1.3),
	&"voilier": Vector3(10.0, 3.2, 1.0),
	&"yacht": Vector3(18.0, 5.0, 1.8),
}
## Genre de bateau amarré → bateau pilotable (fichier de data/boats).
const DRIVABLE := {&"hors_bord": "cigarro_veloz", &"vedette": "bling_bling_32"}
## Location de jet-skis (J7) : sur la promenade à cette abscisse (m), le stand
## à RENTAL_COAST m du rivage, RENTAL_SKIS jet-skis à l'eau devant (à
## RENTAL_WATER m du rivage, écartés de RENTAL_GAP m) ; prix de la location.
const RENTAL_AT := 470.0
const RENTAL_COAST := 11.0
const RENTAL_WATER := 6.0
const RENTAL_SKIS := 3
const RENTAL_GAP := 2.6
const RENTAL_PRICE := 40
const RENTAL_BOAT := "delfin_900"
## Yachts amarrés le long des pontons du bord (écart entre deux).
const YACHT_STEP := 23.0
const YACHT_NAMES := ["CORLEONE EXPRESS", "NARCO POLO", "ÉVASION FISCALE", "FRIC FRAC", "SEÑOR BLING",
		"MIAMI BISOU", "CAÏD 1er", "TEQUILA SUNSET", "BLANCHE NEIGE", "LA TORTUE DORÉE"]
const HULL_STRIPES := [Color(0.1, 0.2, 0.5), Color(0.75, 0.1, 0.1), Color(0.05, 0.05, 0.06),
		Color(0.1, 0.5, 0.55), Color(0.85, 0.55, 0.05), Color(0.6, 0.6, 0.62)]
## Le yacht du parrain : longueur, largeur, nom.
const MAFIA_LENGTH := 48.0
const MAFIA_BEAM := 9.0
const MAFIA_NAME := "LA DOLCE MAFIA"
## Hauteur du pont de La Dolce Mafia au-dessus de l'eau.
const MAFIA_DECK := 3.2
## Son hélistation (J7, Helipads) : centre de l'aire, à tant de la poupe.
const MAFIA_PAD := 5.8
## Échelles du quai de la marina (z), entre les défenses et les pontons.
const LADDERS_Z := [507.0, 537.0]
## Capitainerie, au nord de l'esplanade, entre la rue et le quai.
const OFFICE_AT := Vector2(869.0, 477.0)
const OFFICE_SIZE := Vector3(11.0, 6.0, 8.0)
const LAMP_QUAY_STEP := 19.0
const BOLLARD_STEP := 8.0
## Points de scénario sans mobilier de la carte : gens au travail, clients
## des paillotes (sur leurs tabourets), plaisanciers.
const POINT_KINDS: Array[StringName] = [&"sauveteur", &"barman", &"paillote", &"marin", &"plaisancier", &"loueur"]

var gen: IslandGenerator
var map: IslandMap
var rng := RandomNumberGenerator.new()


# --- Réservation (avant les immeubles) ----------------------------------------------

func reserve(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	_reserve_promenade()
	_reserve_towers()
	_reserve_paillotes()
	_reserve_patrol_loop()
	_reserve_rental()
	var z0: float = L.MARINA_QUAY_Z.x - 10.0
	var z1: float = L.MARINA_QUAY_Z.y + 10.0
	_reserve_rect(Rect2(L.MARINA_FROM_X, z0, L.MARINA_QUAY_X + 2.0 - L.MARINA_FROM_X, z1 - z0))


func _reserve_rect(r: Rect2) -> void:
	var x := r.position.x
	while x <= r.end.x:
		var z := r.position.y
		while z <= r.end.y:
			_reserve_cell(Vector2(x, z))
			z += G.OCC_CELL
		x += G.OCC_CELL


func _reserve_cell(p: Vector2) -> void:
	var k := gen._occ_index(p)
	if k >= 0 and gen._occ[k] == 0:
		gen._occ[k] = G.OCC_SOLID


func _reserve_disc(center: Vector2, radius: float) -> void:
	var r := ceili(radius / G.OCC_CELL)
	for dj in range(-r, r + 1):
		for di in range(-r, r + 1):
			var p := center + Vector2(di, dj) * G.OCC_CELL
			if p.distance_to(center) <= radius:
				_reserve_cell(p)


## La promenade : l'axe du boulevard décalé côté mer, rééchantillonné, à
## hauteur du sable (lissée). beach["promenade"] : points de l'axe (platelage),
## beach["promenade_out"] : direction de la mer en chaque point.
func _reserve_promenade() -> void:
	var axis: Array[Vector2] = []
	for road in map.roads:
		if road.name != L.PROMENADE_ROAD:
			continue
		for p in road.points:
			axis.append(Vector2(p.x, p.z))
	if axis.size() < 3:
		return
	# Le boulevard va d'ouest en est : rangé par x, sans doublons.
	axis.sort_custom(func(a: Vector2, c: Vector2) -> bool: return a.x < c.x)
	var offset := PackedVector2Array()
	for i in axis.size():
		var a := axis[maxi(i - 1, 0)]
		var c := axis[mini(i + 1, axis.size() - 1)]
		if c.distance_to(a) < 0.5:
			continue
		var n := Vector2(-(c - a).y, (c - a).x).normalized()
		if n.y < 0.0:
			n = -n
		var q := axis[i] + n * L.PROMENADE_OFFSET
		if q.x >= L.PROMENADE_X.x and q.x <= L.PROMENADE_X.y:
			if offset.is_empty() or q.distance_to(offset[offset.size() - 1]) > 0.5:
				offset.append(q)
	var line := _resample(offset, PROMENADE_STEP)
	var n := line.size()
	if n < 3:
		return
	var outs := PackedVector2Array()
	outs.resize(n)
	var hs := PackedFloat32Array()
	hs.resize(n)
	var half := PROMENADE_WIDTH * 0.5
	for i in n:
		var t := (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
		var out := Vector2(-t.y, t.x)
		if out.y < 0.0:
			out = -out
		outs[i] = out
		hs[i] = _deck_ground(line[i], out, half)
	# Lissé, mais jamais sous le sable.
	var smooth := hs.duplicate()
	for i in n:
		var sum := 0.0
		var count := 0
		for k in range(maxi(i - 3, 0), mini(i + 4, n)):
			sum += hs[k]
			count += 1
		smooth[i] = maxf(sum / count, hs[i])
	var points := PackedVector3Array()
	for i in n:
		points.append(Vector3(line[i].x, smooth[i] + DECK_HEIGHT, line[i].y))
		_reserve_disc(line[i], half + 0.6)
	map.beach["promenade"] = points
	map.beach["promenade_out"] = outs


## Le plus haut du sable sous le platelage (axe et bords).
func _deck_ground(p: Vector2, out: Vector2, half: float) -> float:
	var h := map.height_at(p.x, p.y)
	h = maxf(h, map.height_at(p.x + out.x * half, p.y + out.y * half))
	return maxf(h, map.height_at(p.x - out.x * half, p.y - out.y * half))


static func _resample(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.size() < 2:
		return out
	out.append(pts[0])
	var carry := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var c := pts[i]
		var length := a.distance_to(c)
		var d := step - carry
		while d <= length:
			out.append(a.lerp(c, d / length))
			d += step
		carry = length - (d - step)
	return out


## Point de la promenade à `s` m de son bout ouest : [position (platelage),
## direction de la mer (Vector2), indice].
func _promenade_at(s: float) -> Array:
	var points: PackedVector3Array = map.beach["promenade"]
	var outs: PackedVector2Array = map.beach["promenade_out"]
	var i := clampi(roundi(s / PROMENADE_STEP), 0, points.size() - 1)
	return [points[i], outs[i], i]


func _promenade_length() -> float:
	if not map.beach.has("promenade"):
		return 0.0
	return (map.beach["promenade"] as PackedVector3Array).size() * PROMENADE_STEP


## Postes de maîtres-nageurs : tous les TOWER_STEP m le long de la promenade,
## en descendant vers la mer jusqu'à TOWER_COAST m du rivage ; face à la mer.
func _reserve_towers() -> void:
	var towers: Array[Dictionary] = []
	var s := TOWER_STEP * 0.5
	while s < _promenade_length():
		var at: Array = _promenade_at(s)
		var p := Vector2((at[0] as Vector3).x, (at[0] as Vector3).z)
		var spot := _toward_sea(p, at[1], TOWER_COAST)
		if spot.x < INF and _free_disc(spot, 5.0):
			var to_sea := _sea_direction(spot)
			towers.append({"position": Vector3(spot.x, map.height_at(spot.x, spot.y), spot.y),
					"yaw": atan2(-to_sea.x, -to_sea.y)})
			_reserve_disc(spot, 5.2)
		s += TOWER_STEP
	map.beach["towers"] = towers


## Paillotes : juste devant la promenade (côté mer), le bar face à elle.
func _reserve_paillotes() -> void:
	var bars: Array[Dictionary] = []
	var s := PAILLOTE_STEP * 0.5 + TOWER_STEP * 0.25
	var index := 0
	while s < _promenade_length() - 20.0:
		var at: Array = _promenade_at(s)
		var deck: Vector3 = at[0]
		var out: Vector2 = at[1]
		var spot := Vector2(deck.x, deck.z) + out * (PROMENADE_WIDTH * 0.5 + PAILLOTE_GAP)
		if map.is_land(spot.x, spot.y) and map.coast_distance_at(spot.x, spot.y) > 30.0 and _free_disc(spot, 5.5):
			bars.append({"position": Vector3(spot.x, map.height_at(spot.x, spot.y), spot.y),
					"yaw": atan2(out.x, out.y), "name": PAILLOTE_NAMES[index % PAILLOTE_NAMES.size()]})
			_reserve_disc(spot, 6.5)
			index += 1
		s += PAILLOTE_STEP
	map.beach["paillotes"] = bars


## Location de jet-skis : à partir de RENTAL_AT le long de la promenade, la
## première place libre sur le sable ; le stand face à la mer, les jet-skis
## à l'eau devant lui, côte à côte, proue vers le large.
func _reserve_rental() -> void:
	var s := RENTAL_AT
	while s < _promenade_length() - 40.0:
		var at: Array = _promenade_at(s)
		var deck: Vector3 = at[0]
		var spot := _toward_sea(Vector2(deck.x, deck.z), at[1], RENTAL_COAST)
		s += 20.0
		if spot.x == INF or not _free_disc(spot, 4.0):
			continue
		var to_sea := _sea_direction(spot)
		var side := Vector2(-to_sea.y, to_sea.x)
		var skis := PackedVector3Array()
		var ok := true
		for k in RENTAL_SKIS:
			var start := spot + side * (k - (RENTAL_SKIS - 1) * 0.5) * RENTAL_GAP
			var q := start
			for step in 60:
				if _coast(q) <= -RENTAL_WATER:
					break
				q += to_sea * 1.0
			if _coast(q) > -RENTAL_WATER + 0.5 or map.height_at(q.x, q.y) > -0.7:
				ok = false
				break
			skis.append(Vector3(q.x, 0.0, q.y))
		if not ok:
			continue
		map.beach["rental"] = {"position": Vector3(spot.x, map.height_at(spot.x, spot.y), spot.y),
				"yaw": atan2(-to_sea.x, -to_sea.y), "skis": skis, "price": RENTAL_PRICE}
		_reserve_disc(spot, 4.5)
		return


## Du point `p`, vers la mer (`out`), le premier point à `coast` m du rivage
## (distance interpolée, affinée par dichotomie).
func _toward_sea(p: Vector2, out: Vector2, coast: float, sand := true) -> Vector2:
	var q := p
	var prev := p
	for step in 120:
		if _coast(q) <= coast:
			var lo := prev
			for k in 8:
				var mid := (lo + q) * 0.5
				if _coast(mid) <= coast:
					q = mid
				else:
					lo = mid
			if _coast(q) > 0.5 and (not sand or map.surface_at(q.x, q.y) == Surfaces.Type.SAND):
				return q
			return Vector2.INF
		prev = q
		q += out * 1.5
	return Vector2.INF


## Distance au rivage interpolée entre les sommets (celle de la carte est
## celle du sommet le plus proche).
func _coast(p: Vector2) -> float:
	var f := (p - map.origin) / map.cell
	var i := clampi(floori(f.x), 0, map.width - 2)
	var j := clampi(floori(f.y), 0, map.depth - 2)
	var tx := clampf(f.x - i, 0.0, 1.0)
	var tz := clampf(f.y - j, 0.0, 1.0)
	var k := j * map.width + i
	var c := map.coast
	return lerpf(lerpf(c[k], c[k + 1], tx), lerpf(c[k + map.width], c[k + map.width + 1], tx), tz)


## Direction de la mer (là où la distance au rivage diminue).
func _sea_direction(p: Vector2) -> Vector2:
	var gx := _coast(p + Vector2(6.0, 0.0)) - _coast(p - Vector2(6.0, 0.0))
	var gz := _coast(p + Vector2(0.0, 6.0)) - _coast(p - Vector2(0.0, 6.0))
	var g := Vector2(gx, gz)
	return -g.normalized() if g.length_squared() > 0.01 else Vector2(0, 1)


func _free_disc(center: Vector2, radius: float) -> bool:
	var r := ceili(radius / G.OCC_CELL)
	for dj in range(-r, r + 1):
		for di in range(-r, r + 1):
			var p := center + Vector2(di, dj) * G.OCC_CELL
			if p.distance_to(center) > radius:
				continue
			var k := gen._occ_index(p)
			if k < 0 or gen._occ[k] != 0:
				return false
	return true


# --- Placement (à la fin) ---------------------------------------------------------

func place(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	if map.beach.has("promenade"):
		_place_promenade()
		_place_beach_people()
	_place_marina()
	if map.beach.has("rental"):
		var rental: Dictionary = map.beach["rental"]
		var at: Vector3 = rental["position"]
		var foot: Vector3 = at + Basis(Vector3.UP, rental["yaw"]) * Vector3(0.0, 0.0, -1.4)
		gen._add_point(&"loueur", Vector2(foot.x, foot.z), rental["yaw"] + PI, CharacterVisual.Pose.NONE, map.zone_index_at(at.x, at.z))


## Lampadaire, banc ou poubelle posé directement (la place est réservée).
func _prop(kind: StringName, at: Vector2, yaw: float) -> void:
	var prop := IslandMap.Prop.new()
	prop.kind = kind
	prop.position = Vector3(at.x, map.height_at(at.x, at.y), at.y)
	prop.yaw = yaw
	prop.zone_index = map.zone_index_at(at.x, at.y)
	map.props.append(prop)
	var k := gen._occ_index(at)
	if k >= 0:
		gen._occ[k] = G.OCC_FURNITURE


func _place_promenade() -> void:
	var points: PackedVector3Array = map.beach["promenade"]
	var outs: PackedVector2Array = map.beach["promenade_out"]
	var half := PROMENADE_WIDTH * 0.5
	var pose_sit := CharacterVisual.Pose.SIT
	for i in points.size():
		var p := Vector2(points[i].x, points[i].z)
		var out := outs[i]
		var along := Vector2(out.y, -out.x)
		if _near_bar(p, 9.0):
			continue
		# Lampadaires côté mer, tournés vers la promenade.
		if i % LAMP_EVERY == 0:
			_prop(&"lampadaire", p + out * (half + 0.5), atan2(out.x, out.y))
		# Bancs côté ville, face à la mer, une poubelle à côté.
		var slot := i % BENCH_EVERY
		if slot == 4:
			var at := p - out * (half + 1.0)
			var yaw := atan2(-out.x, -out.y)
			_prop(&"banc", at, yaw)
			for k: float in [-0.45, 0.45]:
				var seat := at + along * k
				gen._add_point(&"banc", seat, yaw, pose_sit, map.zone_index_at(seat.x, seat.y))
			_prop(&"poubelle", at + along * 1.7, yaw)
		elif slot == 1 or slot == 7:
			# Palmiers côté ville, entre les bancs.
			rng.seed = G.spot_seed(SALT, points[i], 1)
			var at := p - out * (half + 2.2 + rng.randf() * 1.5)
			var k := gen._occ_index(at)
			if k >= 0 and gen._occ[k] == 0:
				gen._occ[k] = G.OCC_SOLID
				var tilt := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.15))
				var basis := tilt * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.9, 1.3))
				map.palms.append(Transform3D(basis, Vector3(at.x, map.height_at(at.x, at.y) - 0.2, at.y)))


func _near_bar(p: Vector2, margin: float) -> bool:
	for bar: Dictionary in map.beach.get("paillotes", []):
		var at: Vector3 = bar["position"]
		if p.distance_to(Vector2(at.x, at.z)) < margin:
			return true
	return false


## Sauveteurs au pied de leur poste ; barman et clients aux paillotes (le
## comptoir face à la promenade, deux tables basses sur les côtés).
func _place_beach_people() -> void:
	for tower: Dictionary in map.beach["towers"]:
		var at: Vector3 = tower["position"]
		var basis := Basis(Vector3.UP, tower["yaw"])
		var foot := at + basis * Vector3(1.6, 0.0, -2.6)
		gen._add_point(&"sauveteur", Vector2(foot.x, foot.z), tower["yaw"], CharacterVisual.Pose.NONE, map.zone_index_at(at.x, at.z))
	var sit := CharacterVisual.Pose.SIT
	for bar: Dictionary in map.beach["paillotes"]:
		var at: Vector3 = bar["position"]
		var yaw: float = bar["yaw"]
		var basis := Basis(Vector3.UP, yaw)
		var zid := map.zone_index_at(at.x, at.z)
		# Le barman derrière le comptoir (côté −Z local, vers la promenade).
		var barman := at + basis * Vector3(0.0, 0.0, -0.6)
		gen._add_point(&"barman", Vector2(barman.x, barman.z), yaw, CharacterVisual.Pose.NONE, zid)
		for spot: Vector3 in bar_seats():
			var seat := at + basis * Vector3(spot.x, 0.0, spot.z)
			gen._add_point(&"paillote", Vector2(seat.x, seat.z), yaw + spot.y, sit, zid)


## Sièges d'une paillote (x, rotation, z locaux) : trois tabourets devant le
## comptoir, deux autour de chaque table basse.
static func bar_seats() -> Array[Vector3]:
	return [Vector3(-1.2, PI, -2.3), Vector3(0.0, PI, -2.3), Vector3(1.2, PI, -2.3),
			Vector3(-4.3, -PI * 0.5, 0.8), Vector3(-2.7, PI * 0.5, 0.8),
			Vector3(2.7, -PI * 0.5, 0.8), Vector3(4.3, PI * 0.5, 0.8)]


## Tables basses d'une paillote (x, z locaux).
static func bar_tables() -> Array[Vector2]:
	return [Vector2(-3.5, 0.8), Vector2(3.5, 0.8)]


## Boucle des policiers à quad : à l'aller le long de l'eau, au retour un peu
## plus haut, sur toute la longueur de la promenade. Réservée avant les
## serviettes : elles restent à PATROL_CLEAR m de son tracé.
func _reserve_patrol_loop() -> void:
	var points: PackedVector3Array = map.beach["promenade"]
	var outs: PackedVector2Array = map.beach["promenade_out"]
	var lanes: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	var every := maxi(roundi(PATROL_STEP / PROMENADE_STEP), 1)
	for i in range(0, points.size(), every):
		var p := Vector2(points[i].x, points[i].z)
		for lane in 2:
			var q := _toward_sea(p, outs[i], PATROL_COAST[lane], false)
			if q.x < INF:
				lanes[lane].append(q)
	var loop := PackedVector2Array()
	for q in _smooth(lanes[0]):
		loop.append(q)
	var back := _smooth(lanes[1])
	back.reverse()
	for q in back:
		loop.append(q)
	map.beach["patrol"] = loop
	# Un couloir libre le long de la boucle : pas de serviette sous ses roues.
	for i in loop.size():
		var a := loop[i]
		var b := loop[(i + 1) % loop.size()]
		var steps := maxi(ceili(a.distance_to(b) / G.OCC_CELL), 1)
		for k in steps + 1:
			_reserve_disc(a.lerp(b, float(k) / steps), PATROL_CLEAR)


static func _smooth(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	for pass_i in 2:
		var prev := out.duplicate()
		for i in range(1, out.size() - 1):
			out[i] = (prev[i - 1] + prev[i] * 2.0 + prev[i + 1]) * 0.25
	return out


# --- Marina -----------------------------------------------------------------------

## Dans l'esplanade de la marina (aplanie à MARINA_LEVEL), avec une marge.
static func in_marina_esplanade(p: Vector2, margin := 0.0) -> bool:
	return p.x >= L.MARINA_FROM_X - margin and p.x <= L.MARINA_QUAY_X + margin \
			and p.y >= L.MARINA_QUAY_Z.x - 10.0 - margin and p.y <= L.MARINA_QUAY_Z.y + 10.0 + margin


## Poids de l'aplanissement de l'esplanade (1 dedans, 0 à 12 m de plus côté
## terre, 6 m côté bassin au-delà des bouts du quai) : IslandGenerator.
static func marina_flatten(p: Vector2) -> float:
	var dx := maxf(L.MARINA_FROM_X - p.x, 0.0)
	var east := maxf(p.x - (L.MARINA_QUAY_X + 1.0), 0.0)
	var dz := maxf(maxf(L.MARINA_QUAY_Z.x - 10.0 - p.y, p.y - L.MARINA_QUAY_Z.y - 10.0), 0.0)
	return (1.0 - smoothstep(0.0, 12.0, Vector2(dx, dz).length())) * (1.0 - smoothstep(0.0, 6.0, east))


## Pour la rue qui descend de la corniche (le Quai des Yachts) : la pente
## commence 90 m avant l'esplanade (régulière), pour rester sous 12 %.
static func marina_road_flatten(p: Vector2) -> float:
	var dz := maxf(L.MARINA_QUAY_Z.x - 10.0 - p.y, 0.0)
	var ramp := clampf(1.0 - dz / 90.0, 0.0, 1.0) * smoothstep(L.MARINA_FROM_X - 24.0, L.MARINA_FROM_X, p.x)
	return maxf(marina_flatten(p), ramp * (1.0 - smoothstep(0.0, 6.0, maxf(p.x - L.MARINA_QUAY_X - 1.0, 0.0))))


## Le quai est droit : 1 le long du quai, 0 à 20 m de ses bouts.
static func straight_coast(p: Vector2) -> float:
	if absf(p.x - L.MARINA_QUAY_X) > 40.0:
		return 0.0
	var dz := maxf(maxf(L.MARINA_QUAY_Z.x - p.y, p.y - L.MARINA_QUAY_Z.y), 0.0)
	return 1.0 - smoothstep(0.0, 20.0, dz)


## Eau profonde au pied du quai (les bateaux y mouillent).
static func in_marina_water(p: Vector2) -> bool:
	return p.x > L.MARINA_QUAY_X and p.x < L.MARINA_QUAY_X + 14.0 \
			and p.y > L.MARINA_QUAY_Z.x - 4.0 and p.y < L.MARINA_QUAY_Z.y + 4.0


const MARINA_WATER_DEPTH := -4.0


func _place_marina() -> void:
	var level: float = L.MARINA_LEVEL
	var marina := map.marina
	marina["level"] = level
	var quay_x: float = L.MARINA_QUAY_X
	var edge := quay_x + QUAY_EDGE
	var z_range: Vector2 = L.MARINA_QUAY_Z
	marina["quay"] = [Vector3(edge, level, z_range.x), Vector3(edge, level, z_range.y)]
	var zid := map.zone_index_at(quay_x - 10.0, (z_range.x + z_range.y) * 0.5)
	# Bittes au bord du quai, lampadaires un peu en retrait (tournés vers l'esplanade).
	var bollards := PackedVector3Array()
	var z := z_range.x + 3.0
	while z < z_range.y - 1.0:
		if not _near_gangway(z, 2.0):
			bollards.append(Vector3(edge - 0.6, level, z))
		z += BOLLARD_STEP
	marina["bollards"] = bollards
	z = z_range.x + 8.0
	while z < z_range.y:
		if not _near_gangway(z, 3.0):
			_prop(&"lampadaire", Vector2(quay_x - 2.2, z), PI * 0.5)
		z += LAMP_QUAY_STEP
	# Pontons, passerelles et catways.
	var pontoons: Array[Dictionary] = []
	var boats: Array[Dictionary] = []
	for idx in PONTOONS_Z.size():
		var pz: float = PONTOONS_Z[idx]
		var x0 := edge + GANGWAY_RUN
		var x1 := x0 + PONTOON_LENGTH
		# Côtés à catways : pas côté large sur les pontons du bord (des yachts
		# y sont amarrés le long).
		var sides: Array[float] = [-1.0, 1.0]
		if idx == 0:
			sides = [1.0]
		elif idx == PONTOONS_Z.size() - 1:
			sides = [-1.0]
		var catways := PackedFloat32Array()
		var cx := x0 + 4.0
		while cx < x1 - 2.0:
			catways.append(cx)
			cx += CATWAY_STEP
		pontoons.append({"z": pz, "from": x0, "to": x1, "sides": sides, "catways": catways,
				"gangway": [Vector3(edge - 1.0, level, pz), Vector3(x0, PONTOON_DECK, pz)]})
		# Un bateau par place, entre deux catways (proue vers le large).
		for side: float in sides:
			for c in range(catways.size() - 1):
				var bx := (catways[c] + catways[c + 1]) * 0.5
				rng.seed = G.local_seed(SALT, roundi(bx), roundi(pz), int(side))
				if rng.randf() < 0.22:
					continue
				var roll := rng.randf()
				var kind: StringName = &"hors_bord" if roll < 0.4 else (&"vedette" if roll < 0.7 else &"voilier")
				var size: Vector3 = BOATS[kind]
				var bz := pz + side * (PONTOON_WIDTH * 0.5 + 0.6 + size.x * 0.5)
				boats.append(_boat(kind, Vector2(bx, bz), PI if side > 0.0 else 0.0))
		# Yachts le long du côté large des pontons du bord.
		if sides.size() == 1:
			var side := -sides[0]
			var yacht: Vector3 = BOATS[&"yacht"]
			var yx := x0 + 14.0
			while yx + yacht.x * 0.5 < x1 - 2.0:
				rng.seed = G.local_seed(SALT, roundi(yx), roundi(pz), 7)
				if rng.randf() < 0.85:
					var yz := pz + side * (PONTOON_WIDTH * 0.5 + 1.0 + yacht.y * 0.5)
					# Proue vers le large (est) : −Z local vers +x.
					var boat := _boat(&"yacht", Vector2(yx, yz), -PI * 0.5)
					boat["name"] = YACHT_NAMES[rng.randi() % YACHT_NAMES.size()]
					boats.append(boat)
				yx += YACHT_STEP
	marina["pontoons"] = pontoons
	marina["boats"] = boats
	marina["office"] = {"position": Vector3(OFFICE_AT.x, level, OFFICE_AT.y), "yaw": 0.0, "size": OFFICE_SIZE}
	marina["mafia"] = {"position": Vector3(L.MAFIA_YACHT_AT.x, 0.0, L.MAFIA_YACHT_AT.y), "yaw": -PI * 0.62,
			"length": MAFIA_LENGTH, "beam": MAFIA_BEAM, "name": MAFIA_NAME}
	map.basins.append({"rect": Rect2(edge, z_range.x - 4.0, quay_x + 14.0 - edge, z_range.y - z_range.x + 8.0),
			"depth": MARINA_WATER_DEPTH})
	# Échelles pour sortir de l'eau (J7) : sur le quai entre deux pontons, et
	# à la poupe du yacht (côté tribord).
	for lz: float in LADDERS_Z:
		map.ladders.append({"position": Vector3(edge, level + 0.05, lz), "out": Vector3.RIGHT, "bottom": -1.8, "site": &"marina"})
	var yacht := Transform3D(Basis(Vector3.UP, marina["mafia"]["yaw"]), marina["mafia"]["position"])
	map.ladders.append({"position": yacht * Vector3(MAFIA_BEAM * 0.25, MAFIA_DECK, MAFIA_LENGTH * 0.5),
			"out": yacht.basis * Vector3.BACK, "bottom": -1.5, "site": &"mafia"})
	_place_marina_parking(level, zid)
	# Marins au pied des passerelles et devant la capitainerie, plaisanciers qui discutent.
	var talk := CharacterVisual.Pose.TALK
	for spec: Array in [[quay_x - 3.0, PONTOONS_Z[0] + 2.0, CharacterVisual.Pose.NONE, &"marin"],
			[quay_x - 3.5, PONTOONS_Z[2] - 2.2, CharacterVisual.Pose.PHONE, &"marin"],
			[OFFICE_AT.x + 1.0, OFFICE_AT.y + OFFICE_SIZE.z * 0.5 + 1.6, talk, &"marin"],
			[quay_x - 4.0, PONTOONS_Z[1] + 3.0, talk, &"plaisancier"], [quay_x - 4.0, PONTOONS_Z[1] + 4.3, talk, &"plaisancier"]]:
		var at := Vector2(spec[0], spec[1])
		rng.seed = G.local_seed(SALT, roundi(at.x * 8.0), roundi(at.y * 8.0), 11)
		gen._add_point(spec[3], Vector3(at.x, level, at.y), rng.randf() * TAU, spec[2], zid)


func _near_gangway(z: float, margin: float) -> bool:
	for pz: float in PONTOONS_Z:
		if absf(z - pz) < PONTOON_WIDTH * 0.5 + margin:
			return true
	return false


func _boat(kind: StringName, at: Vector2, yaw: float) -> Dictionary:
	var size: Vector3 = BOATS[kind]
	return {"kind": kind, "position": Vector3(at.x, 0.0, at.y), "yaw": yaw, "size": size,
			"stripe": HULL_STRIPES[rng.randi() % HULL_STRIPES.size()], "name": ""}


## Places en épi entre la rue et le quai, face au bassin : quatre entre deux
## passerelles (le reste du quai reste dégagé).
func _place_marina_parking(level: float, zid: int) -> void:
	for idx in range(1, PONTOONS_Z.size()):
		var center: float = (PONTOONS_Z[idx - 1] + PONTOONS_Z[idx]) * 0.5
		for k: float in [-4.8, -1.6, 1.6, 4.8]:
			var spot := IslandMap.ParkingSpot.new()
			spot.position = Vector3(866.0, level, center + k)
			spot.yaw = -PI * 0.5
			spot.zone_index = zid
			spot.length = 5.0
			map.parking.append(spot)
