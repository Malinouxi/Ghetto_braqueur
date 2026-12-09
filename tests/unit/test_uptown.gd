extends TestSuite
## Les Hauts, le golf et les Palmiers (J6) : parcours du Flamant Rose (trous,
## greens, bunkers, golfeurs, club-house, voiturettes) ; villas à piscine,
## portails et sécurité privée ; alarmes des sportives.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")
const G := preload("res://scripts/world/island/island_generator.gd")

var _root: Node
var _world: IslandWorld
var _crimes: Array = []


func cleanup() -> void:
	if _root and is_instance_valid(_root):
		_root.free()
	_root = null
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	if EventBus.crime_committed.is_connected(_on_crime):
		EventBus.crime_committed.disconnect(_on_crime)
	_crimes.clear()
	DayNight.night = 0.0
	GameState.new_game()
	super()


static func _map() -> IslandMap:
	return IslandTests._map()


func _on_crime(kind: StringName, at: Vector3, severity: int, offender: Node) -> void:
	_crimes.append([kind, at, severity, offender])


static func _house_local(map: IslandMap, villa: Dictionary, p: Vector3) -> Vector3:
	var frame: Transform3D = villa["frame"]
	return frame.affine_inverse() * Vector3(p.x, 0.0, p.z)


static func _garden_of(map: IslandMap, villa: Dictionary) -> IslandMap.Garden:
	return map.gardens[villa["garden"]]


static func _house_of(map: IslandMap, villa: Dictionary) -> IslandMap.Building:
	return map.buildings[_garden_of(map, villa).building]


# --- Golf : parcours --------------------------------------------------------------

func test_golf_holes() -> void:
	var map := _map()
	assert_false(map.golf.is_empty(), "un golf")
	var holes: Array = map.golf["holes"]
	assert_eq(holes.size(), L.GOLF_HOLES.size(), "six trous")
	for hole: Dictionary in holes:
		var n: int = hole["number"]
		var tee: Vector3 = hole["tee"]
		var green: Vector3 = hole["green"]
		var flag: Vector3 = hole["flag"]
		for p: Vector3 in [tee, green]:
			assert_true(map.is_land(p.x, p.z), "trou %d sur la terre ferme" % n)
			assert_eq(map.zone_at(p.x, p.z).id, &"golf", "trou %d dans le golf" % n)
		var length := Vector2(green.x - tee.x, green.z - tee.z).length()
		assert_almost(float(hole["length"]), length, 0.5, "longueur du trou %d" % n)
		assert_eq(hole["par"], 4 if length >= GolfCourse.PAR_4_FROM else 3, "par du trou %d" % n)
		var off := Vector2(flag.x - green.x, flag.z - green.z).length()
		assert_true(off < GolfCourse.GREEN_RADIUS * 0.6, "drapeau sur le green (%d)" % n)
		# Le départ regarde le green.
		var forward := Basis(Vector3.UP, hole["tee_yaw"]) * Vector3.FORWARD
		var to_green := Vector3(green.x - tee.x, 0, green.z - tee.z).normalized()
		assert_true(forward.dot(to_green) > 0.99, "départ tourné vers le green (%d)" % n)
		# Green et départ aplanis.
		for spot: Array in [[green, GolfCourse.GREEN_RADIUS], [tee, GolfCourse.TEE_SIZE.x * 0.5]]:
			var c: Vector3 = spot[0]
			var r: float = spot[1]
			var low := INF
			var high := -INF
			for k in 12:
				var q := Vector2(c.x, c.z) + Vector2.from_angle(TAU * k / 12.0) * r * 0.8
				var h := map.height_at(q.x, q.y)
				low = minf(low, h)
				high = maxf(high, h)
			assert_true(high - low < 0.6, "à plat autour de (%.0f, %.0f) : %.2f m" % [c.x, c.z, high - low])
		# Bunkers autour du green ou au bord du fairway, jamais dessus.
		for bunker: Dictionary in hole["bunkers"]:
			var at: Vector3 = bunker["position"]
			var d := Vector2(at.x - green.x, at.z - green.z).length()
			assert_true(d > GolfCourse.GREEN_RADIUS, "bunker hors du green (%d)" % n)
			assert_true(map.is_land(at.x, at.z), "bunker sur terre (%d)" % n)
		# Fairway : plein au milieu, rough sur les côtés.
		var fairway: Array = hole["fairway"]
		var mid: Vector2 = ((fairway[0] as Vector2) + (fairway[1] as Vector2)) * 0.5
		assert_almost(GolfCourse.fairway_weight(map.golf, mid), 1.0, 0.01, "fairway au milieu (%d)" % n)
	assert_almost(GolfCourse.fairway_weight(map.golf, Vector2(-500, 0)), 0.0, 0.001, "pas de fairway en ville")


func test_golf_holes_dont_overlap() -> void:
	var map := _map()
	var holes: Array = map.golf["holes"]
	for i in holes.size():
		for j in holes.size():
			if i == j:
				continue
			var green: Vector3 = holes[i]["green"]
			var tee: Vector3 = holes[j]["tee"]
			var d := Vector2(green.x - tee.x, green.z - tee.z).length()
			assert_true(d > GolfCourse.GREEN_RADIUS + 8.0, "départ %d loin du green %d" % [j + 1, i + 1])
	# Rien de construit sur les greens.
	for b in map.buildings:
		for hole: Dictionary in holes:
			var green: Vector3 = hole["green"]
			var d := Vector2(b.position.x - green.x, b.position.z - green.z).length()
			assert_true(d > GolfCourse.GREEN_RADIUS + 4.0, "pas d'immeuble sur un green")


func test_golf_clubhouse_and_carts() -> void:
	var map := _map()
	var house: Dictionary = map.golf["clubhouse"]
	var at: Vector3 = house["position"]
	assert_true(Vector2(at.x, at.z).distance_to(L.GOLF_CLUBHOUSE) < 1.0, "au bout de l'avenue")
	# L'avenue passe devant (vers −Z), à moins de 40 m de la façade.
	var on_road := false
	for k in 40:
		if map.road_clearance_at(at.x, at.z - GolfCourse.CLUBHOUSE_SIZE.z * 0.5 - k).x < 0.0:
			on_road = true
	assert_true(on_road, "une rue devant")
	var carts := 0
	for spot in map.parking:
		if spot.model == &"birdie_royal":
			carts += 1
			assert_true(spot.position.distance_to(at) < 30.0, "voiturette près du club-house")
			assert_true(spot.length >= ParkedCars.vehicle_length(load("res://data/vehicles/birdie_royal.tres")),
					"la voiturette tient dans sa place")
	assert_eq(carts, GolfCourse.CART_SPOTS, "les voiturettes du club")
	for b in map.buildings:
		assert_false(Rect2(Vector2(at.x, at.z) - Vector2(13, 9), Vector2(26, 18)).has_point(Vector2(b.position.x, b.position.z)),
				"pas d'immeuble dans le club-house")


func test_golfers() -> void:
	var map := _map()
	var count := 0
	for point in map.scenario_points:
		if point.kind != &"golfeur":
			continue
		count += 1
		assert_eq(map.zone_at(point.position.x, point.position.z).id, &"golf", "golfeur dans le golf")
		assert_almost(point.position.y, map.height_at(point.position.x, point.position.z), 0.05, "golfeur au sol")
	assert_true(count >= L.GOLF_HOLES.size() * 4, "des golfeurs à chaque trou (%d)" % count)
	assert_eq(Pedestrians.POINT_STYLES[&"golfeur"], &"golfeur", "en tenue de golf")
	var rng := RandomNumberGenerator.new()
	var caps := 0
	for k in 30:
		rng.seed = k
		var look := CharacterLook.random(&"golfeur", rng)
		assert_true(look.top == &"tshirt" or look.top == &"chemise", "polo ou chemise")
		assert_true(look.bottom != &"", "habillé")
		if look.hat == &"casquette":
			caps += 1
	assert_true(caps > 10, "des casquettes (%d sur 30)" % caps)


func test_golf_builder() -> void:
	var map := _map()
	var builder := IslandBuilder.new(map)
	_root = builder.root
	add_node(_root)
	GolfBuilder.build(builder)
	var node := _root.get_node_or_null("Golf")
	assert_true(node != null, "nœud du golf")
	var glow := 0
	var labels := 0
	for child in node.get_children():
		if child is MeshInstance3D:
			assert_true(child.visibility_range_end > 0.0, "distance d'affichage limitée (%s)" % child.name)
			if child.is_in_group(IslandBuilder.STREET_LIGHTS):
				glow += 1
		elif child is Label3D:
			labels += 1
	assert_true(glow > 0, "le club-house s'allume la nuit")
	assert_eq(labels, L.GOLF_HOLES.size() + 2, "un panneau par trou, deux enseignes")
	await physics_frames(2)
	# Le club-house et sa terrasse sont solides.
	var space := (_root as Node3D).get_world_3d().direct_space_state
	var house: Dictionary = map.golf["clubhouse"]
	var at: Vector3 = house["position"]
	var ray := PhysicsRayQueryParameters3D.new()
	ray.from = at + Vector3(0, 30, 0)
	ray.to = at - Vector3(0, 5, 0)
	var hit := space.intersect_ray(ray)
	assert_false(hit.is_empty(), "le club-house est solide")
	if not hit.is_empty():
		assert_almost(hit["position"].y, at.y + GolfCourse.CLUBHOUSE_SIZE.y + 0.5, 0.6, "sur le toit")


func test_fairway_ground_color() -> void:
	var map := _map()
	var builder := IslandBuilder.new(map)
	_root = builder.root
	var hole: Dictionary = map.golf["holes"][1]
	var fairway: Array = hole["fairway"]
	var mid: Vector2 = ((fairway[0] as Vector2) + (fairway[1] as Vector2)) * 0.5
	var i := roundi((mid.x - map.origin.x) / map.cell)
	var j := roundi((mid.y - map.origin.y) / map.cell)
	var k := j * map.width + i
	var color := builder._ground_color(k, map.heights[k])
	assert_true(color.g > map.zones[map.zone_ids[k] - 1].ground_color.g + 0.1, "le fairway est plus clair que le rough")


# --- Villas ------------------------------------------------------------------------

func test_gardens_recorded() -> void:
	var map := _map()
	assert_true(map.gardens.size() > 20, "des jardins clos (%d)" % map.gardens.size())
	for garden in map.gardens:
		var house := map.buildings[garden.building]
		var frame := garden.frame(house)
		var gate := frame.affine_inverse() * Vector3(garden.gate.x, 0.0, garden.gate.z)
		assert_almost(gate.x, 0.0, 0.01, "portillon au milieu")
		assert_almost(gate.z, house.size.z * 0.5 + garden.depth, 0.01, "portillon sur le muret")
		assert_almost(garden.gate.y, map.height_at(garden.gate.x, garden.gate.z), 0.01, "au sol")
		# +Z du jardin vers la rue : passé le trottoir, la chaussée.
		var out := garden.gate + frame.basis.z * (StreetInfra.WALL_INSET + G.SIDEWALK + 1.0)
		assert_true(map.road_clearance_at(out.x, out.z).x < 0.0, "le portillon donne sur la rue")


func test_villas() -> void:
	var map := _map()
	var pools := 0
	var guards := 0
	for villa: Dictionary in map.villas:
		var house := _house_of(map, villa)
		var garden := _garden_of(map, villa)
		assert_true(Villas.ZONES.has(map.zones[house.zone_index - 1].id), "villa dans les Hauts")
		var hz := house.size.z * 0.5
		if villa.has("guard"):
			guards += 1
			var post: Vector3 = villa["guard"]
			var local := _house_local(map, villa, post)
			assert_true(local.z > hz + garden.depth + 0.3, "vigile devant le muret")
			assert_true(absf(local.x) > StreetInfra.GATE * 0.5 + 0.5, "à côté du portail, pas devant")
			assert_true(map.road_clearance_at(post.x, post.z).x > 1.0, "pas sur la chaussée")
			var facing := Basis(Vector3.UP, villa["guard_yaw"]) * Vector3.FORWARD
			assert_true(facing.dot((villa["frame"] as Transform3D).basis.z) > 0.99, "il regarde la rue")
		if not villa.has("pool"):
			continue
		pools += 1
		var pool: Transform3D = villa["pool"]
		var size: Vector2 = villa["pool_size"]
		var c := _house_local(map, villa, pool.origin)
		assert_true(absf(c.x) - size.x * 0.5 > Villas.PATH_HALF, "l'allée reste libre")
		assert_true(absf(c.x) + size.x * 0.5 < garden.half_width, "entre les murets")
		assert_true(c.z - size.y * 0.5 > hz + 1.0, "devant la maison")
		assert_true(c.z + size.y * 0.5 < hz + garden.depth - 1.0, "derrière le muret")
		assert_between(size.x, Villas.POOL_LENGTH.x, Villas.POOL_LENGTH.y, "longueur")
		# La margelle dépasse le terrain partout, le fond est dessous.
		for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3.ZERO]:
			var p := pool * Vector3(corner.x * size.x * 0.5, 0.0, corner.z * size.y * 0.5)
			var ground := map.height_at(p.x, p.z)
			assert_true(pool.origin.y - Villas.WATER_BELOW_RIM > ground, "l'eau au-dessus du terrain")
			assert_true(float(villa["pool_bottom"]) < ground, "le bassin descend sous le terrain")
		# Transats entre la piscine et le muret.
		assert_true((villa["loungers"] as Array).size() >= 2, "des transats")
		for lounger: Transform3D in villa["loungers"]:
			var lz := _house_local(map, villa, lounger.origin).z
			assert_true(lz > c.z + size.y * 0.5, "transat devant la piscine")
			assert_true(lz + Villas.LOUNGER.y * 0.5 < hz + garden.depth, "transat dans le jardin")
	print("      %d villas, %d piscines, %d vigiles" % [map.villas.size(), pools, guards])
	assert_true(map.villas.size() >= 10, "des villas (%d)" % map.villas.size())
	assert_true(pools >= 6, "des piscines (%d)" % pools)
	assert_true(guards >= 3, "de la sécurité privée (%d)" % guards)
	assert_eq(Villas.guard_posts(map).size(), guards, "un poste par vigile")
	assert_eq(Villas.guard_headings(map).size(), guards, "une direction par vigile")


func test_villa_points() -> void:
	var map := _map()
	var transats := 0
	for point in map.scenario_points:
		if not Villas.POINT_KINDS.has(point.kind):
			continue
		assert_true(point.indoor, "dans le jardin : on y est déjà en arrivant")
		var garden: IslandMap.Garden = null
		for g in map.gardens:
			if g.gate.distance_to(point.exit) < 1.0:
				garden = g
		assert_true(garden != null, "on ressort par le portail")
		if point.kind == &"transat":
			transats += 1
			assert_eq(point.pose, CharacterVisual.Pose.SUNBATHE, "allongé")
			var ground := map.height_at(point.position.x, point.position.z)
			assert_almost(point.position.y - ground, Villas.LOUNGER_HEIGHT, 0.01, "sur le matelas")
	assert_true(transats >= 12, "des transats (%d)" % transats)
	assert_eq(Pedestrians.POINT_STYLES[&"transat"], &"plage", "en maillot")
	assert_true(Pedestrians.SUN_POINTS.has(&"transat"), "seulement au soleil")


func test_villas_builder() -> void:
	var map := _map()
	var builder := IslandBuilder.new(map)
	_root = builder.root
	add_node(_root)
	VillasBuilder.build(builder)
	var node := _root.get_node_or_null("Villas")
	assert_true(node != null, "nœud des villas")
	var glow := 0
	var labels := 0
	for child in node.get_children():
		if child is MeshInstance3D:
			assert_true(child.visibility_range_end > 0.0, "distance d'affichage limitée (%s)" % child.name)
			assert_eq(child.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "pas d'ombre (%s)" % child.name)
			if child.is_in_group(IslandBuilder.STREET_LIGHTS):
				glow += 1
		elif child is Label3D:
			labels += 1
	assert_true(glow > 0, "piscines et lanternes allumées la nuit")
	assert_eq(labels, Villas.guard_posts(map).size(), "une plaque par villa gardée")
	await physics_frames(2)
	# Les piliers du portail sont solides.
	var space := (_root as Node3D).get_world_3d().direct_space_state
	var villa: Dictionary = map.villas[0]
	var garden := _garden_of(map, villa)
	var gate: Transform3D = villa["gate"]
	var pillar := gate * Vector3(StreetInfra.GATE * 0.5 + Villas.PILLAR * 0.5, 0.0, 0.0)
	var ray := PhysicsRayQueryParameters3D.new()
	ray.from = pillar + Vector3(0, 20, 0)
	ray.to = pillar - Vector3(0, 5, 0)
	var hit := space.intersect_ray(ray)
	assert_false(hit.is_empty(), "pilier solide")
	if not hit.is_empty():
		var top := map.height_at(pillar.x, pillar.z) + garden.wall_height + Villas.PILLAR_ABOVE_WALL
		assert_almost(hit["position"].y, top, 0.3, "en haut du pilier")
	# Le passage du portail reste ouvert (les battants n'ont pas de collision).
	ray.from = gate.origin + Vector3(0, 20, 0)
	ray.to = gate.origin + Vector3(0, -0.5, 0)
	hit = space.intersect_ray(ray)
	assert_true(hit.is_empty() or hit["position"].y < gate.origin.y + 0.3, "on passe le portail")


# --- Sécurité privée ---------------------------------------------------------------

func test_private_security() -> void:
	var map := _map()
	var rng := RandomNumberGenerator.new()
	var look := SiteGuards.guard_look(rng, &"securite")
	assert_eq(look.colors[CharacterLook.Slot.TOP], SiteGuards.SAND_SHIRT, "chemise sable")
	assert_true(look.glasses, "lunettes noires")
	var posts := Villas.guard_posts(map)
	var yaws := Villas.guard_headings(map)
	GameState.new_game()
	_world = IslandWorld.new()
	_world.map = map
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	var guards := SiteGuards.create_site(_world, "SecuritePrivee", posts, yaws, &"securite")
	add_node(guards)
	guards.spawn_posts()
	assert_eq(guards.members.size(), posts.size(), "un vigile par villa gardée")
	var g := guards.members[0]
	assert_almost(g.rotation.y, float(yaws[0]), 0.01, "tourné vers la rue")
	assert_almost(g.pace_radius, 0.4, 0.001, "il ne s'éloigne pas du portail")
	assert_true(guards.kill_text.contains("sécurité privée"), "son message de mort")
	# Une alarme de voiture sous son nez : il intervient.
	var player := _world.player
	player.global_position = posts[0] + Vector3(0, 0.2, 25)
	EventBus.crime_committed.emit(&"vol_voiture", posts[0] + Vector3(0, 0, 10), 1, player)
	assert_true(guards.hostile, "vol de voiture devant la villa : il sort son arme")


# --- Alarmes des sportives --------------------------------------------------------

func test_car_alarm() -> void:
	var sport: VehicleData = load("res://data/vehicles/vendetta_turbo.tres")
	assert_true(sport.alarm, "la Vendetta a une alarme")
	assert_false((load("res://data/vehicles/sedanita.tres") as VehicleData).alarm, "la Sedanita non")
	assert_eq(Wanted.CRIMES[&"vol_voiture"][0], 1, "une étoile")
	assert_true(Police.HEARD.has(&"vol_voiture"), "on l'entend sans voir")
	assert_true(Police.CALL_LINES.has(&"vol_voiture"), "le témoin le dit au téléphone")
	EventBus.crime_committed.connect(_on_crime)
	var v := Vehicle.create(sport)
	add_node(v)
	var thief := Node.new()
	add_node(thief)
	var alarm := CarAlarm.ring(v, thief)
	assert_eq(_crimes.size(), 1, "un délit")
	assert_eq(_crimes[0][0], &"vol_voiture", "vol de voiture")
	assert_eq(_crimes[0][3], thief, "par elle")
	assert_true(alarm.get_parent() == v, "sur la voiture")
	# Les feux clignotent.
	var states := {}
	for k in 6:
		alarm._process(CarAlarm.BLINK + 0.01)
		states[v.lights_lit()] = true
	assert_eq(states.size(), 2, "allumés, éteints, allumés...")
	assert_true(alarm.ringing(), "elle sonne encore")
	alarm._process(CarAlarm.DURATION)
	assert_false(alarm.ringing(), "elle s'arrête")
	assert_false(v.lights_lit(), "feux éteints après")
	assert_true(alarm.is_queued_for_deletion(), "l'alarme s'en va")


func test_parked_sport_car_alarm_rings_once() -> void:
	var map := _map()
	EventBus.crime_committed.connect(_on_crime)
	var parked := ParkedCars.new()
	parked.map = map
	add_node(parked)
	var sport := Vehicle.create(load("res://data/vehicles/vendetta_turbo.tres"))
	sport.set_meta(&"parking_spot", 0)
	add_node(sport)
	var plain := Vehicle.create(load("res://data/vehicles/sedanita.tres"))
	plain.set_meta(&"parking_spot", 1)
	add_node(plain)
	EventBus.vehicle_entered.emit(plain)
	assert_eq(_crimes.size(), 0, "une voiture ordinaire : pas d'alarme")
	EventBus.vehicle_entered.emit(sport)
	assert_eq(_crimes.size(), 1, "la sportive hurle")
	assert_true(sport.find_child("Alarme", false, false) is CarAlarm, "l'alarme sur la voiture")
	EventBus.vehicle_entered.emit(sport)
	assert_eq(_crimes.size(), 1, "une seule fois")
	# Une sportive qui n'était pas garée (prêtée, de mission) ne sonne pas.
	var loaned := Vehicle.create(load("res://data/vehicles/vendetta_turbo.tres"))
	add_node(loaned)
	EventBus.vehicle_entered.emit(loaned)
	assert_eq(_crimes.size(), 1, "pas garée : pas d'alarme")


# --- Les Palmiers ------------------------------------------------------------------

static func _mall(map: IslandMap) -> IslandMap.Service:
	for svc in map.services:
		if svc.kind == LandmarkModel.CENTRE:
			return svc
	return null


func test_mall_placed() -> void:
	var map := _map()
	var mall := _mall(map)
	assert_true(mall != null, "un centre commercial")
	if mall == null:
		return
	print("      %s en (%.0f, %.0f), cap %.0f°" % [mall.name, mall.position.x, mall.position.z, rad_to_deg(mall.yaw)])
	assert_eq(map.zones[mall.zone_index - 1].id, &"moyen", "aux Palmiers")
	assert_eq(mall.name, "Plaza Las Palmeras", "son nom")
	var palmiers: Vector3 = map.landmark("Quartier des Palmiers")["position"]
	assert_true(Vector2(mall.position.x - palmiers.x, mall.position.z - palmiers.z).length() < 320.0, "près du quartier")
	# Rien d'autre sur son emprise.
	var xf := mall.transform().affine_inverse()
	var half := LandmarkModel.size_of(LandmarkModel.CENTRE) * 0.5
	for b in map.buildings:
		var local := xf * b.position
		assert_false(absf(local.x) < half.x and absf(local.z) < half.z, "pas d'immeuble dans la galerie")
	# Le parking devant, ses places et ses clients.
	var lot: IslandMap.ParkingLot = null
	for l in map.lots:
		if l.name == "PARKING PLAZA":
			lot = l
	assert_true(lot != null, "un parking devant")
	if lot:
		var local := xf * lot.position
		assert_true(local.z < LandmarkModel.facade_z(LandmarkModel.CENTRE) - 4.0, "devant la façade")
		assert_almost(lot.yaw, mall.yaw, 0.001, "aligné sur la galerie")
	var spots := 0
	for spot in map.parking:
		var local := xf * spot.position
		if absf(local.x) < half.x and absf(local.z) < half.z:
			spots += 1
			var nose := Basis(Vector3.UP, spot.yaw) * Vector3.FORWARD
			assert_true(nose.dot(mall.transform().basis.z) > 0.99, "garée le nez vers la galerie")
	assert_true(spots >= 6, "des voitures garées (%d)" % spots)
	var clients := 0
	for point in map.scenario_points:
		if point.kind == &"galerie":
			clients += 1
			var local := xf * point.position
			assert_true(absf(local.x) < half.x, "devant la galerie")
	assert_eq(clients, LandmarkModel.MALL_SHOPS.size(), "un client par vitrine")


func test_mall_parked_cars_dont_shift_others() -> void:
	# Les places du centre commercial sont au bout de la liste : celles du reste
	# de l'île gardent leur numéro (et leur voiture).
	var map := _map()
	var mall := _mall(map)
	if mall == null:
		return
	var xf := mall.transform().affine_inverse()
	var half := LandmarkModel.size_of(LandmarkModel.CENTRE) * 0.5
	var first := -1
	for i in map.parking.size():
		var local := xf * map.parking[i].position
		if absf(local.x) < half.x and absf(local.z) < half.z and map.parking[i].model == &"":
			first = i
			break
	assert_true(first > map.parking.size() - 40, "à la fin de la liste")


func test_mall_model() -> void:
	var built := LandmarkModel.build(LandmarkModel.CENTRE, 0.6)
	var mesh: ArrayMesh = built["mesh"]
	assert_true(mesh.get_surface_count() >= 3, "murs, néons, vitres")
	assert_true((built["shapes"] as Array).size() >= 6, "bâtiment, fronton, colonnes, pylône")
	var signs := LandmarkModel.signs(LandmarkModel.CENTRE)
	var texts := []
	for s: Array in signs:
		texts.append(s[0])
	assert_true(texts.has("PLAZA LAS PALMERAS"), "l'enseigne")
	for shop: Array in LandmarkModel.MALL_SHOPS:
		assert_true(texts.has(shop[0]), "la vitrine %s" % shop[0])
	# Les vitrines ne se chevauchent pas et laissent l'entrée libre.
	var xs := []
	for i in LandmarkModel.MALL_SHOPS.size():
		xs.append(LandmarkModel._mall_bay_x(i))
	xs.sort()
	for i in xs.size() - 1:
		assert_true(float(xs[i + 1]) - float(xs[i]) >= LandmarkModel.MALL_BAY - 0.01, "vitrines côte à côte")
	for x: float in xs:
		assert_true(absf(x) - LandmarkModel.MALL_BAY * 0.5 >= 3.0, "l'entrée au milieu")
		assert_true(absf(x) + LandmarkModel.MALL_BAY * 0.5 <= LandmarkModel.size_of(LandmarkModel.CENTRE).x * 0.5, "dans la façade")


func test_pavilions() -> void:
	var map := _map()
	var mailboxes := 0
	var flamingos := 0
	for pavilion: Dictionary in map.pavilions:
		var garden: IslandMap.Garden = map.gardens[pavilion["garden"]]
		var house := map.buildings[garden.building]
		assert_true(Villas.PAVILION_ZONES.has(map.zones[house.zone_index - 1].id), "aux Palmiers")
		var frame := garden.frame(house)
		var inverse := frame.affine_inverse()
		var wall_z := house.size.z * 0.5 + garden.depth
		if pavilion.has("mailbox"):
			mailboxes += 1
			var box: Transform3D = pavilion["mailbox"]
			var local := inverse * Vector3(box.origin.x, 0, box.origin.z)
			assert_true(local.z > wall_z, "boîte aux lettres devant le muret")
			assert_true(absf(local.x) > StreetInfra.GATE * 0.5, "à côté du portillon")
			assert_true(map.road_clearance_at(box.origin.x, box.origin.z).x > G.SIDEWALK, "pas sur le trottoir")
		for f: Transform3D in pavilion["flamingos"]:
			flamingos += 1
			var local := inverse * Vector3(f.origin.x, 0, f.origin.z)
			assert_true(local.z < wall_z and local.z > house.size.z * 0.5, "flamant dans le jardin")
			assert_true(absf(local.x) < garden.half_width and absf(local.x) > 1.3, "hors de l'allée")
			assert_true((-f.basis.z).dot(frame.basis.z) > 0.7, "il regarde la rue")
	print("      %d pavillons, %d boîtes aux lettres, %d flamants" % [map.pavilions.size(), mailboxes, flamingos])
	assert_true(mailboxes >= 20, "des boîtes aux lettres (%d)" % mailboxes)
	assert_true(flamingos >= 15, "des flamants roses (%d)" % flamingos)
