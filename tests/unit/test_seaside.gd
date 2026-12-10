extends TestSuite
## Plage et marina (J6) : promenade en planches, postes de maîtres-nageurs,
## paillotes, boucle du policier à quad ; quai, pontons, bateaux amarrés,
## capitainerie et La Dolce Mafia au large ; le quad de police lui-même.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")
const DT := 1.0 / 60.0

var _root: Node


func cleanup() -> void:
	if _root and is_instance_valid(_root):
		_root.free()
	_root = null
	DayNight.night = 0.0
	GameState.new_game()
	super()


static func _map() -> IslandMap:
	return IslandTests._map()


static func _promenade(map: IslandMap) -> PackedVector3Array:
	return map.beach.get("promenade", PackedVector3Array())


## Distance (plan x, z) au point de la promenade le plus proche.
static func _promenade_distance(map: IslandMap, p: Vector3) -> float:
	var best := INF
	for q in _promenade(map):
		best = minf(best, Vector2(q.x - p.x, q.z - p.z).length())
	return best


static func _inside_building(b: IslandMap.Building, p: Vector3, margin: float) -> bool:
	var local := Transform3D(Basis(Vector3.UP, b.yaw), b.position).affine_inverse() * p
	return absf(local.x) < b.size.x * 0.5 + margin and absf(local.z) < b.size.z * 0.5 + margin


## Emprise d'un bateau (plan x, z), alignée sur les axes (ils sont tous
## amarrés droit : nord-sud ou est-ouest). Taille = (longueur, largeur, haut).
static func _hull_rect(boat: Dictionary) -> Rect2:
	var size: Vector3 = boat["size"]
	var basis := Basis(Vector3.UP, boat["yaw"])
	var along := basis * Vector3(0.0, 0.0, size.x * 0.5)
	var across := basis * Vector3(size.y * 0.5, 0.0, 0.0)
	var half := Vector2(absf(along.x) + absf(across.x), absf(along.z) + absf(across.z))
	var at: Vector3 = boat["position"]
	return Rect2(Vector2(at.x, at.z) - half, half * 2.0)


## Distance au tracé de la boucle (segments, pas seulement les points).
static func _loop_distance(loop: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for i in loop.size():
		var q := Geometry2D.get_closest_point_to_segment(p, loop[i], loop[(i + 1) % loop.size()])
		best = minf(best, q.distance_to(p))
	return best


# --- Plage ---------------------------------------------------------------------------

func test_promenade_runs_along_the_beach() -> void:
	var map := _map()
	var points := _promenade(map)
	var outs: PackedVector2Array = map.beach.get("promenade_out", PackedVector2Array())
	assert_true(points.size() > 100, "une promenade (%d points)" % points.size())
	assert_eq(outs.size(), points.size(), "la direction de la mer à chaque point")
	var length := 0.0
	var worst_step := 0.0
	for i in range(1, points.size()):
		var step := Vector2(points[i].x - points[i - 1].x, points[i].z - points[i - 1].z).length()
		worst_step = maxf(worst_step, step)
		length += step
	assert_true(length > 1000.0, "plus d'un kilomètre de planches (%.0f m)" % length)
	assert_true(worst_step < Seaside.PROMENADE_STEP * 1.5, "sans trou (%.1f m)" % worst_step)
	var half := Seaside.PROMENADE_WIDTH * 0.5
	var low := INF
	var high := -INF
	var wet := 0
	var on_road := 0
	var on_sand := 0
	for i in points.size():
		var p := points[i]
		var out := outs[i]
		assert_almost(out.length(), 1.0, 0.01, "direction unitaire")
		assert_true(out.y > 0.0, "la mer est au sud")
		# Le platelage au-dessus du sable, sur toute sa largeur.
		for k: float in [-half, 0.0, half]:
			var under := map.height_at(p.x + out.x * k, p.z + out.y * k)
			low = minf(low, p.y - under)
			high = maxf(high, p.y - under)
		if map.coast_distance_at(p.x, p.z) < 25.0:
			wet += 1
		if map.road_clearance_at(p.x, p.z).x < half:
			on_road += 1
		if map.surface_at(p.x, p.z) == Surfaces.Type.SAND:
			on_sand += 1
	assert_true(low > 0.05, "les planches ne s'enfoncent pas dans le sable (%.2f m)" % low)
	assert_true(high < 1.2, "ni perchées (%.2f m)" % high)
	assert_eq(wet, 0, "loin des vagues")
	assert_eq(on_road, 0, "pas sur le boulevard")
	assert_true(on_sand > points.size() * 0.8, "sur le sable (%d/%d)" % [on_sand, points.size()])
	# Aucun immeuble dessus.
	var crossed := 0
	for b in map.buildings:
		for p in points:
			if absf(p.x - b.position.x) < 40.0 and absf(p.z - b.position.z) < 40.0 and _inside_building(b, p, half):
				crossed += 1
	assert_eq(crossed, 0, "pas d'immeuble sur la promenade")


func test_promenade_furniture() -> void:
	var map := _map()
	var points := _promenade(map)
	var bounds := Rect2(Vector2(points[0].x, points[0].z), Vector2.ZERO)
	for p in points:
		bounds = bounds.expand(Vector2(p.x, p.z))
	bounds = bounds.grow(10.0)
	var counts := {&"lampadaire": 0, &"banc": 0, &"poubelle": 0}
	for prop in map.props:
		if not counts.has(prop.kind) or not bounds.has_point(Vector2(prop.position.x, prop.position.z)):
			continue
		if _promenade_distance(map, prop.position) < Seaside.PROMENADE_WIDTH * 0.5 + 2.5:
			counts[prop.kind] += 1
	assert_true(counts[&"lampadaire"] > 25, "des lampadaires le long (%d)" % counts[&"lampadaire"])
	assert_true(counts[&"banc"] > 15, "des bancs (%d)" % counts[&"banc"])
	assert_eq(counts[&"poubelle"], counts[&"banc"], "une poubelle par banc")
	# Personne ne bronze sur les planches.
	var towels := 0
	for point in map.scenario_points:
		if point.kind == &"serviette" and bounds.has_point(Vector2(point.position.x, point.position.z)):
			if _promenade_distance(map, point.position) < Seaside.PROMENADE_WIDTH * 0.5 + 0.5:
				towels += 1
	assert_eq(towels, 0, "pas de serviette sur la promenade")


func test_lifeguard_towers() -> void:
	var map := _map()
	var towers: Array = map.beach.get("towers", [])
	assert_true(towers.size() >= 5, "des postes de maîtres-nageurs (%d)" % towers.size())
	var guards := 0
	for point in map.scenario_points:
		if point.kind == &"sauveteur":
			guards += 1
	assert_eq(guards, towers.size(), "un sauveteur par poste")
	for tower: Dictionary in towers:
		var at: Vector3 = tower["position"]
		assert_eq(map.surface_at(at.x, at.z), Surfaces.Type.SAND, "sur le sable")
		assert_between(map.coast_distance_at(at.x, at.z), 12.0, 40.0, "près de l'eau")
		assert_almost(at.y, map.height_at(at.x, at.z), 0.05, "posé au sol")
		# Face à la mer : 15 m devant (−Z), on est plus près de l'eau.
		var ahead := Transform3D(Basis(Vector3.UP, tower["yaw"]), at) * Vector3(0.0, 0.0, -15.0)
		assert_true(map.coast_distance_at(ahead.x, ahead.z) < map.coast_distance_at(at.x, at.z) - 8.0, "tourné vers la mer")
		var near := false
		for point in map.scenario_points:
			if point.kind == &"sauveteur" and point.position.distance_to(at) < 4.0:
				near = true
			if point.kind == &"serviette":
				assert_true(point.position.distance_to(at) > 4.0, "pas de serviette sous le poste")
		assert_true(near, "le sauveteur au pied de son poste")
		for other: Dictionary in towers:
			if other != tower:
				assert_true((other["position"] as Vector3).distance_to(at) > 150.0, "postes espacés")


func test_paillotes() -> void:
	var map := _map()
	var bars: Array = map.beach.get("paillotes", [])
	assert_true(bars.size() >= 3, "des paillotes (%d)" % bars.size())
	var names := {}
	for bar: Dictionary in bars:
		var at: Vector3 = bar["position"]
		names[bar["name"]] = true
		assert_true(map.is_land(at.x, at.z), "sur la plage")
		assert_true(map.coast_distance_at(at.x, at.z) > 25.0, "au sec")
		assert_almost(at.y, map.height_at(at.x, at.z), 0.05, "posée au sol")
		var to_walk := _promenade_distance(map, at)
		assert_between(to_walk, Seaside.PROMENADE_WIDTH * 0.5 + 4.0, 16.0, "juste devant la promenade")
		# Le comptoir (−Z) tourné vers la promenade.
		var front := Transform3D(Basis(Vector3.UP, bar["yaw"]), at) * Vector3(0.0, 0.0, -6.0)
		assert_true(_promenade_distance(map, front) < to_walk - 3.0, "le comptoir face à la promenade")
		var barman := 0
		var seats := 0
		for point in map.scenario_points:
			var d := point.position.distance_to(at)
			if point.kind == &"barman" and d < 2.0:
				barman += 1
			elif point.kind == &"paillote" and d < 6.0:
				seats += 1
				assert_eq(point.pose, CharacterVisual.Pose.SIT, "clients assis")
			elif point.kind == &"serviette":
				assert_true(d > 6.0, "pas de serviette dans la paillote")
		assert_eq(barman, 1, "un barman")
		assert_eq(seats, Seaside.bar_seats().size(), "tabourets et tables")
	assert_eq(names.size(), bars.size(), "chaque paillote a son nom")


func test_patrol_loop() -> void:
	var map := _map()
	var loop: PackedVector2Array = map.beach.get("patrol", PackedVector2Array())
	assert_true(loop.size() > 100, "une boucle de patrouille (%d points)" % loop.size())
	var worst := 0.0
	var far := 0
	var wet := 0
	for i in loop.size():
		var p := loop[i]
		var next := loop[(i + 1) % loop.size()]
		if i < loop.size() - 1:
			worst = maxf(worst, p.distance_to(next))
		if map.coast_distance_at(p.x, p.y) > 20.0:
			far += 1
		if map.height_at(p.x, p.y) < -0.4:
			wet += 1
	assert_true(worst < 20.0, "points rapprochés (%.1f m)" % worst)
	assert_eq(far, 0, "au bord de l'eau")
	assert_true(wet < loop.size() * 0.05, "les roues au sec (%d dans l'eau)" % wet)
	# La boucle se referme : le bout du retour revient près du départ.
	assert_true(loop[0].distance_to(loop[loop.size() - 1]) < 20.0, "boucle fermée")
	# Personne ne bronze sur son passage (sinon il attendrait derrière).
	var bounds := Rect2(loop[0], Vector2.ZERO)
	for p in loop:
		bounds = bounds.expand(p)
	bounds = bounds.grow(5.0)
	var blocking := 0
	for point in map.scenario_points:
		var at := Vector2(point.position.x, point.position.z)
		if point.kind == &"serviette" and bounds.has_point(at) and _loop_distance(loop, at) < Seaside.PATROL_CLEAR - 0.6:
			blocking += 1
	for prop in map.props:
		var at := Vector2(prop.position.x, prop.position.z)
		if prop.kind in [&"serviette", &"parasol"] and bounds.has_point(at) and _loop_distance(loop, at) < Seaside.PATROL_CLEAR - 0.6:
			blocking += 1
	assert_eq(blocking, 0, "rien sur le passage du quad")


func test_beach_looks() -> void:
	assert_eq(Pedestrians.POINT_STYLES.get(&"sauveteur"), &"sauveteur", "tenue de sauveteur")
	assert_eq(Pedestrians.POINT_STYLES.get(&"marin"), &"marin", "tenue de marin")
	assert_eq(Pedestrians.POINT_STYLES.get(&"plaisancier"), &"riche", "les plaisanciers sont riches")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 10:
		var look := CharacterLook.random(&"sauveteur", rng)
		assert_eq(look.bottom, &"short", "en short")
		assert_true(look.colors[CharacterLook.Slot.BOTTOM].r > 0.8, "rouge")
		var sailor := CharacterLook.random(&"marin", rng)
		assert_true(sailor.colors[CharacterLook.Slot.SHOES].v > 0.8, "chaussures blanches")
	for kind: StringName in Seaside.POINT_KINDS:
		assert_true(Pedestrians.CHANCE.has(kind), "%s : occupé de temps en temps" % kind)
		assert_true(Pedestrians.DURATION.has(kind), "%s : durée" % kind)


# --- Marina --------------------------------------------------------------------------

func test_marina_esplanade_is_flat() -> void:
	var map := _map()
	var level: float = L.MARINA_LEVEL
	assert_almost(map.marina.get("level", -1.0), level, 0.001, "niveau du quai")
	var worst := 0.0
	var x := L.MARINA_FROM_X + 1.0
	while x < L.MARINA_QUAY_X - 1.0:
		var z := L.MARINA_QUAY_Z.x - 8.0
		while z < L.MARINA_QUAY_Z.y + 8.0:
			worst = maxf(worst, absf(map.height_at(x, z) - level))
			assert_eq(map.surface_at(x, z), Surfaces.Type.CONCRETE, "béton (%.0f, %.0f)" % [x, z])
			z += 4.0
		x += 4.0
	assert_true(worst < 0.2, "esplanade plate (écart %.2f m)" % worst)
	# Le bassin est profond le long du quai (à quelques mètres du bord : le
	# talus du terrain se cache sous la dalle et au pied du mur).
	var z2 := L.MARINA_QUAY_Z.x
	while z2 < L.MARINA_QUAY_Z.y:
		var depth := map.height_at(L.MARINA_QUAY_X + Seaside.QUAY_EDGE + 5.0, z2)
		assert_true(depth < -3.0, "de l'eau au pied du quai (%.1f m)" % depth)
		var under := map.height_at(L.MARINA_QUAY_X + Seaside.QUAY_EDGE - 0.2, z2)
		assert_true(under < L.MARINA_LEVEL - 0.5, "le talus sous la dalle (%.1f m)" % under)
		z2 += 6.0
	# La rue des yachts descend jusqu'au quai, sans pente trop raide.
	var road: IslandMap.Road = null
	for r in map.roads:
		if r.name == "Quai des Yachts":
			road = r
	assert_true(road != null, "le Quai des Yachts")
	if road:
		assert_true(road.bare, "ni immeuble ni boutique")
		var last: Vector3 = road.points[road.points.size() - 1]
		assert_true(Seaside.in_marina_esplanade(Vector2(last.x, last.z)), "elle arrive sur l'esplanade")
		var steep := 0.0
		for i in range(1, road.points.size()):
			var a: Vector3 = road.points[i - 1]
			var b: Vector3 = road.points[i]
			var run := Vector2(b.x - a.x, b.z - a.z).length()
			if run > 0.5:
				steep = maxf(steep, absf(b.y - a.y) / run)
		# 12,6 % depuis le raccord au carrefour du haut (elle y longe la Corniche).
		assert_true(steep < 0.13, "pente raisonnable (%.1f %%)" % (steep * 100.0))
	var spot: Dictionary = map.landmark("Pontons")
	assert_false(spot.is_empty(), "lieu « Pontons »")


func test_pontoons_and_boats() -> void:
	var map := _map()
	var level: float = map.marina["level"]
	var pontoons: Array = map.marina.get("pontoons", [])
	assert_eq(pontoons.size(), Seaside.PONTOONS_Z.size(), "trois pontons")
	var decks: Array[Rect2] = []
	for pontoon: Dictionary in pontoons:
		var z: float = pontoon["z"]
		var x0: float = pontoon["from"]
		var x1: float = pontoon["to"]
		var half := Seaside.PONTOON_WIDTH * 0.5
		decks.append(Rect2(x0, z - half, x1 - x0, half * 2.0))
		for c in (pontoon["catways"] as PackedFloat32Array):
			for side: float in pontoon["sides"]:
				var from := z + side * half
				var to := z + side * (half + Seaside.CATWAY_LENGTH)
				decks.append(Rect2(c - Seaside.CATWAY_WIDTH * 0.5, minf(from, to), Seaside.CATWAY_WIDTH, absf(to - from)))
		var x := x0
		while x <= x1:
			assert_true(map.height_at(x, z) < -0.8, "ponton sur l'eau (%.0f, %.0f)" % [x, z])
			x += 8.0
		# Passerelle : du quai au ponton, pente douce.
		var gangway: Array = pontoon["gangway"]
		var a: Vector3 = gangway[0]
		var b: Vector3 = gangway[1]
		assert_almost(a.y, level, 0.01, "en haut, le quai")
		assert_almost(b.y, Seaside.PONTOON_DECK, 0.01, "en bas, le ponton")
		assert_true(absf(a.y - b.y) / absf(b.x - a.x) < 0.35, "passerelle praticable")
	var boats: Array = map.marina.get("boats", [])
	assert_true(boats.size() > 25, "des bateaux amarrés (%d)" % boats.size())
	var kinds := {}
	var named := 0
	var rects: Array[Rect2] = []
	for boat: Dictionary in boats:
		kinds[boat["kind"]] = true
		var at: Vector3 = boat["position"]
		var size: Vector3 = boat["size"]
		assert_true(map.height_at(at.x, at.z) < -size.z, "%s à flot" % boat["kind"])
		var rect := _hull_rect(boat)
		for deck in decks:
			assert_false(rect.grow(-0.05).intersects(deck), "%s : pas sur un ponton" % boat["kind"])
		for other in rects:
			assert_false(rect.intersects(other), "%s : pas dans un autre bateau" % boat["kind"])
		rects.append(rect)
		if boat["kind"] == &"yacht":
			assert_false(String(boat["name"]).is_empty(), "un nom sur le yacht")
			named += 1
	for kind: StringName in Seaside.BOATS:
		assert_true(kinds.has(kind), "des %s" % kind)
	assert_true(named >= 3, "des yachts (%d)" % named)


func test_harbour_office_and_parking() -> void:
	var map := _map()
	var level: float = map.marina["level"]
	var office: Dictionary = map.marina.get("office", {})
	assert_false(office.is_empty(), "une capitainerie")
	var at: Vector3 = office["position"]
	var size: Vector3 = office["size"]
	for lx: float in [-0.5, 0.5]:
		for lz: float in [-0.5, 0.5]:
			var corner := Vector2(at.x + lx * size.x, at.z + lz * size.z)
			assert_true(Seaside.in_marina_esplanade(corner), "sur l'esplanade")
			assert_true(map.road_clearance_at(corner.x, corner.y).x > 0.5, "pas sur la rue")
			assert_almost(map.height_at(corner.x, corner.y), level, 0.2, "au niveau du quai")
	var spots := 0
	for spot in map.parking:
		var p := Vector2(spot.position.x, spot.position.z)
		if not Seaside.in_marina_esplanade(p, 4.0):
			continue
		spots += 1
		assert_almost(spot.position.y, level, 0.05, "place au niveau du quai")
		assert_true(map.road_clearance_at(p.x, p.y).x > 2.0, "place hors de la rue")
		assert_false(Rect2(at.x - size.x * 0.5, at.z - size.z * 0.5, size.x, size.z).grow(1.0).has_point(p), "pas devant la porte")
	assert_between(spots, 4, 12, "quelques places (%d)" % spots)
	var sailors := 0
	var owners := 0
	for point in map.scenario_points:
		if point.kind == &"marin":
			sailors += 1
		elif point.kind == &"plaisancier":
			owners += 1
		else:
			continue
		assert_true(Seaside.in_marina_esplanade(Vector2(point.position.x, point.position.z)), "sur le quai")
		assert_almost(point.position.y, level, 0.05, "debout sur le quai")
	assert_eq(sailors, 3, "trois marins")
	assert_eq(owners, 2, "deux plaisanciers")


func test_mafia_yacht_offshore() -> void:
	var map := _map()
	var mafia: Dictionary = map.marina.get("mafia", {})
	assert_false(mafia.is_empty(), "La Dolce Mafia")
	assert_eq(mafia["name"], "LA DOLCE MAFIA", "son nom")
	var at: Vector3 = mafia["position"]
	assert_true(map.height_at(at.x, at.z) < -6.0, "en eau profonde")
	# Toute sa coque au large, loin de la côte.
	var basis := Basis(Vector3.UP, mafia["yaw"])
	for k: float in [-0.5, 0.0, 0.5]:
		var p := at + basis * Vector3(0.0, 0.0, k * float(mafia["length"]))
		assert_false(map.is_land(p.x, p.z), "à flot")
	var pontoons: Vector3 = map.landmark("Pontons")["position"]
	var d := Vector2(at.x - pontoons.x, at.z - pontoons.z).length()
	assert_between(d, 300.0, SeasideBuilder.VIS_BIG * 0.6, "au large, visible depuis les pontons (%.0f m)" % d)


# --- Construction --------------------------------------------------------------------

func test_builder() -> void:
	var map := _map()
	var builder := IslandBuilder.new(map)
	_root = builder.root
	SeasideBuilder.build(builder)
	var node := _root.get_node_or_null("PlageMarina")
	assert_true(node != null, "nœud de la plage")
	var glow := 0
	var labels := 0
	for child in node.get_children():
		if child is MeshInstance3D:
			assert_true(child.visibility_range_end > 0.0, "distance d'affichage limitée (%s)" % child.name)
			if child.is_in_group(IslandBuilder.STREET_LIGHTS):
				glow += 1
		elif child is Label3D:
			labels += 1
			assert_true(child.visibility_range_end > 0.0, "enseigne : distance d'affichage limitée")
	assert_true(glow > 0, "des lampes allumées la nuit")
	assert_true(labels >= map.beach["paillotes"].size() + 2, "les noms (paillotes, capitainerie, yachts) : %d" % labels)
	var shapes := 0
	for child in _root.get_children():
		if String(child.name).begins_with("Mer_collisions"):
			shapes += PhysicsServer3D.body_get_shape_count((child as StaticBody3D).get_rid())
	assert_true(shapes > 200, "des collisions (%d)" % shapes)
	assert_true(shapes < 1200, "pas trop de formes (%d)" % shapes)


func test_builder_collisions() -> void:
	# Les planches, un ponton, un poste et le pont d'un yacht portent.
	var map := _map()
	var builder := IslandBuilder.new(map)
	_root = builder.root
	add_node(_root)
	SeasideBuilder.build(builder)
	await physics_frames(2)
	var space := (_root as Node3D).get_world_3d().direct_space_state
	var points := _promenade(map)
	var checks: Array = []
	for i in [10, points.size() / 2, points.size() - 10]:
		checks.append(["promenade", points[i], points[i].y, 0.08])
	var pontoon: Dictionary = map.marina["pontoons"][1]
	var on_pontoon := Vector3(float(pontoon["from"]) + 20.0, 0.0, pontoon["z"])
	checks.append(["ponton", on_pontoon, Seaside.PONTOON_DECK, 0.15])
	var gangway: Array = pontoon["gangway"]
	var middle: Vector3 = ((gangway[0] as Vector3) + (gangway[1] as Vector3)) * 0.5
	checks.append(["passerelle", middle, middle.y, 0.3])
	var quay: Vector3 = Vector3(L.MARINA_QUAY_X + 1.0, 0.0, L.MARINA_QUAY_Z.x + 5.0)
	checks.append(["quai", quay, L.MARINA_LEVEL, 0.1])
	for boat: Dictionary in map.marina["boats"]:
		if boat["kind"] == &"yacht":
			# (Le rayon tombe sur le pont supérieur, ou l'arceau radar.)
			checks.append(["yacht", boat["position"], 4.0, 3.2])
			break
	var yacht: Dictionary = map.marina["mafia"]
	var xf := Transform3D(Basis(Vector3.UP, yacht["yaw"]), yacht["position"])
	checks.append(["Dolce Mafia (hélistation)", xf * Vector3(0, 0, Seaside.MAFIA_LENGTH * 0.5 - Seaside.MAFIA_PAD), Seaside.MAFIA_DECK, 0.3])
	checks.append(["Dolce Mafia (fly)", xf * Vector3(0, 0, -2.0), 11.05, 0.3])
	var ray := PhysicsRayQueryParameters3D.new()
	for check: Array in checks:
		var at: Vector3 = check[1]
		ray.from = Vector3(at.x, 40.0, at.z)
		ray.to = Vector3(at.x, -10.0, at.z)
		var hit := space.intersect_ray(ray)
		assert_false(hit.is_empty(), "%s : solide" % check[0])
		if not hit.is_empty():
			assert_almost(hit["position"].y, check[2], check[3], "%s : on marche dessus" % check[0])


# --- Policier à quad -----------------------------------------------------------------

func test_police_quad() -> void:
	var quad: VehicleData = PoliceUnits.BEACH_QUAD
	assert_true(quad.is_police(), "un véhicule de police")
	assert_true(quad.livery, "garde sa peinture")
	assert_true(quad.two_wheels() == false, "quatre roues")
	assert_true(Services.PATROL_CAR.is_police(), "la patrulla aussi")
	assert_false((load("res://data/vehicles/toro_350.tres") as VehicleData).is_police(), "le quad civil non")
	assert_false(ExportList.pool().has("toro_policia"), "Don Chatarra n'en veut pas")
	var v := Vehicle.create(quad)
	add_node(v)
	assert_true(v.find_child("Gyrophare", true, false) != null, "un gyrophare sur son mât")


## L'héroïne sur la plage : un seul quad apparaît sur sa boucle, hors de vue,
## et il la parcourt ; en ville, ou la nuit, pas de quad.
func test_beach_patrol_spawns_and_drives() -> void:
	var map := _map()
	var loop: PackedVector2Array = map.beach["patrol"]
	var mid := loop[loop.size() / 4]
	var heroine := Vector3(mid.x, map.height_at(mid.x, mid.y), mid.y)
	var traffic := Traffic.new()
	traffic.map = map
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(traffic)
	traffic._player_pos = heroine
	var units := PoliceUnits.new()
	units.map = map
	units.traffic = traffic
	units.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(units)
	var spot := {"at": heroine}
	units.tracked = func() -> Vector3: return spot["at"]
	# La nuit, pas de quad.
	DayNight.night = 1.0
	units._update_heroine(DT)
	assert_true(units._maintain_beach_patrol() == null, "pas de quad la nuit")
	DayNight.night = 0.0
	# En ville non plus.
	var town: Vector3 = map.landmark("Centre-ville")["position"]
	spot["at"] = town
	units._update_heroine(DT)
	assert_true(units._maintain_beach_patrol() == null, "pas de quad en ville")
	spot["at"] = heroine
	units._update_heroine(DT)
	var car := units._maintain_beach_patrol()
	assert_true(car != null, "un quad sur la plage")
	if car == null:
		return
	assert_true(units._maintain_beach_patrol() == null, "un seul à la fois")
	assert_true(units.cars.has(car), "suivi par la police")
	assert_eq(car.vehicle.data, PoliceUnits.BEACH_QUAD, "le quad de police")
	assert_eq(car.mode, TrafficCar.Mode.PHYSICS, "en physique (pas de rails sur le sable)")
	assert_eq(car.road, -1, "sur aucune route")
	assert_eq(car.task, PoliceCar.Task.PATROL, "en patrouille")
	assert_eq(car.crew, 1, "seul sur sa selle")
	assert_true(car.passenger == null, "pas d'équipier")
	var start := car.vehicle.global_position
	var d := start.distance_to(heroine)
	assert_between(d, PoliceUnits.SPAWN_NEAR - 1.0, PoliceUnits.SPAWN_FAR + 1.0, "ni sous son nez ni trop loin (%.0f m)" % d)
	var on_loop := loop[BeachPatrol.nearest_index(loop, start)]
	assert_true(on_loop.distance_to(Vector2(start.x, start.z)) < 1.0, "sur sa boucle")
	# Il roule le long de la boucle (sur un grand sol plat, à sa hauteur).
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(800.0, 1.0, 800.0)
	shape.shape = box
	ground.add_child(shape)
	add_node(ground)
	ground.global_position = Vector3(start.x, start.y - 1.0, start.z)
	car.vehicle.process_mode = Node.PROCESS_MODE_PAUSABLE
	var first := car._index
	var travelled := 0.0
	var off := 0.0
	var last := start
	for i in 60 * 12:
		await physics_frames(1)
		car.step_physics(DT)
		var p := car.vehicle.global_position
		travelled += Vector2(p.x - last.x, p.z - last.z).length()
		last = p
		if i > 120:
			off = maxf(off, _loop_distance(loop, Vector2(p.x, p.z)))
	assert_true(car.mode != TrafficCar.Mode.GONE, "toujours en selle")
	assert_true(travelled > 40.0, "il roule (%.0f m)" % travelled)
	assert_true(car.vehicle.speed < BeachPatrol.CRUISE + 2.0, "au pas (%.1f m/s)" % car.vehicle.speed)
	assert_true(car._index != first, "il avance sur sa boucle")
	assert_true(off < 6.0, "il suit sa boucle (écart %.1f m)" % off)
	# Poursuite puis retour sur la boucle.
	car.start_pursuit()
	assert_true(car.is_pursuing(), "en poursuite")
	assert_true(car.vehicle.siren_on, "sirène")
	car.end_pursuit()
	assert_eq(car.task, PoliceCar.Task.PATROL, "retour en patrouille")
	assert_false(car.vehicle.siren_on, "sirène coupée")
	assert_eq(car.road, -1, "toujours hors des routes")
	assert_eq(car._index, BeachPatrol.nearest_index(loop, car.vehicle.global_position), "il reprend sa boucle au plus près")
