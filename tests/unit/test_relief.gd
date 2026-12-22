extends TestSuite
## Relief de l'île et côte sauvage (Relief, WildCoast, WildCoastBuilder, Lookouts).

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")


func _map() -> IslandMap:
	return IslandTests._map()


func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func test_wild_coast_is_jagged_and_steep() -> void:
	var map := _map()
	# Trait de côte découpé : plus de deux fois sa ligne droite au nord et à l'est.
	var coast: PackedVector2Array = L.coast_polygons()[0]
	var length := 0.0
	var steep := 0
	var checked := 0
	for i in coast.size():
		var a := coast[i]
		var b := coast[(i + 1) % coast.size()]
		if Relief.wild_coast(a) < 0.9 or Relief.wild_coast(b) < 0.9:
			continue
		length += a.distance_to(b)
		var inland := (b - a).orthogonal().normalized() * -20.0
		var p := (a + b) * 0.5 + inland
		if not map.is_land(p.x, p.y):
			p = (a + b) * 0.5 - inland
		if Relief.in_cove(p) or not is_nan(WildCoast.cave_floor(p)) or map.coast_distance_at(p.x, p.y) < 14.0:
			continue
		checked += 1
		if map.height_at(p.x, p.y) > 13.0:
			steep += 1
	print("      côte sauvage : %.0f m, falaises %d/%d" % [length, steep, checked])
	assert_true(length > 3600.0, "une côte découpée (%.0f m)" % length)
	assert_true(checked > 20 and steep > checked * 0.85, "des falaises de plus de 13 m (%d sur %d)" % [steep, checked])
	# Le sud et l'ouest n'ont pas bougé.
	for p: Vector2 in [Vector2(-150, 850), Vector2(-1100, 300), Vector2(1000, 700), Vector2(-1000, -60)]:
		assert_almost(Relief.wild_coast(p), 0.0, 0.001, "pas de côte sauvage en %s" % p)


func test_coves_have_a_beach() -> void:
	var map := _map()
	for cove: Array in Relief.COVES:
		var c: Vector2 = cove[0]
		var sand := 0
		var water := false
		for a in 24:
			for r: float in [6.0, 14.0, 22.0, 30.0, 40.0]:
				var p := c + Vector2.from_angle(TAU * a / 24.0) * r
				if map.is_land(p.x, p.y):
					if map.surface_at(p.x, p.y) == Surfaces.Type.SAND:
						sand += 1
				elif map.height_at(p.x, p.y) < -1.0:
					water = true
		assert_true(sand >= 6, "du sable dans la crique %s (%d)" % [c, sand])
		assert_true(water, "de l'eau devant la crique %s" % c)
	for camp: Dictionary in map.wild_coast["camps"]:
		var p: Vector3 = camp["position"]
		assert_between(p.y, 0.4, 9.0, "campement %s au sec, en bas" % camp["kind"])


func test_bridge_spans_the_inlet() -> void:
	var map := _map()
	var bridges := 0
	for road in map.roads:
		if not road.bridge:
			continue
		bridges += 1
		var deepest := 0.0
		for i in road.points.size():
			var p := road.points[i]
			if road.raised(i):
				deepest = maxf(deepest, road.lift[i])
				assert_almost(map.walk_height_at(p.x, p.z), p.y + IslandMap.ROAD_LIFT, 0.05, "on roule sur le tablier")
				var side := p + Vector3(0, 0, road.half_width + 1.0)
				assert_true(map.walk_height_at(side.x, side.z) > p.y - 0.5, "le trottoir du pont porte les passants")
		assert_true(deepest > 15.0, "le vide sous le pont (%.0f m)" % deepest)
	assert_eq(bridges, L.BRIDGES.size(), "ponts")
	# L'eau passe dessous, assez profonde pour un bateau.
	for z in range(-1100, -920, 10):
		var x := -124.0
		assert_true(map.height_at(x, z) < -1.2, "chenal de la calanque en z = %d (%.1f)" % [z, map.height_at(x, z)])


func test_hills_rise_in_town() -> void:
	var map := _map()
	for hill: Array in Relief.CITY_HILLS:
		var c: Vector2 = hill[0]
		assert_true(map.height_at(c.x, c.y) > float(hill[2]) * 0.8, "colline en %s (%.0f m)" % [c, map.height_at(c.x, c.y)])
	# Boutiques et bâtiments publics au pied : aucune bosse dessous.
	for svc in map.services:
		assert_true(Relief.city_height(_flat(svc.position)) < 1.0, "%s sur du plat" % svc.kind)
	# Magasins à leur place connue.
	for spec in L.STORES:
		var near := false
		for shop in map.shops:
			near = near or (shop.id == spec["id"] and _flat(shop.position).distance_to(spec["at"]) < 3.0)
		assert_true(near, "%s à sa place" % spec["id"])
	# La route du mirador grimpe ; son sommet domine Les Hauts.
	var top: Vector3 = map.landmark("Mirador del Cerro")["position"]
	assert_true(top.y > 55.0, "mirador à %.0f m" % top.y)
	assert_true(top.y > map.landmark("Les Hauts")["position"].y + 30.0, "au-dessus des villas")


func test_cliff_jumps_have_a_run_up() -> void:
	var map := _map()
	var found := 0
	for j in map.jumps:
		if not j.cliff:
			continue
		found += 1
		var lip := _flat(j.position)
		var f := _flat(j.forward)
		for d in range(12, 44, 4):
			var q := lip - f * d
			var before := lip - f * (d + 4)
			assert_true(absf(map.height_at(q.x, q.y) - map.height_at(before.x, before.y)) < 1.8, "élan sans bosse (%s, %d m)" % [lip, d])
			assert_true(map.coast_distance_at(q.x, q.y) > 6.0, "élan sur terre")
			for plant in map.plants:
				assert_true(not plant.kind in Wilds.TRUNKS or _flat(plant.position).distance_to(q) > 2.4, "pas d'arbre sur l'élan (%s)" % lip)
		var drop := lip + f * 40.0
		if j.sea:
			assert_true(map.height_at(drop.x, drop.y) < -4.0, "de l'eau profonde en bas (%s)" % lip)
			assert_true(j.position.y > 18.0, "de haut")
		else:
			var bottom := lip + f * 17.0
			assert_true(map.height_at(bottom.x, bottom.y) < j.position.y - 9.0, "un ravin dessous")
			assert_true(map.height_at(drop.x, drop.y) < j.position.y, "l'autre bord est plus bas que la lèvre")
	assert_eq(found, WildCoast.CLIFF_JUMPS.size(), "tremplins de falaise")


## L'île construite : la grotte s'ouvre, son toit porte, le pont aussi, et une
## berline passe le ravin.
func test_built_coast() -> void:
	var map := _map()
	var builder := IslandBuilder.new(map)
	add_node(builder.root)
	await builder.build(tree)
	await physics_frames(2)
	var space := builder.root.get_world_3d().direct_space_state
	# Un bateau entre jusqu'à la plage : couloir libre de 12 m de large.
	for x: float in [-6.0, 0.0, 6.0]:
		for y: float in [1.0, 4.0]:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(WildCoast.CAVE_X + x, y, WildCoast.CAVE_MOUTH - 30.0),
					Vector3(WildCoast.CAVE_X + x, y, WildCoast.CAVE_BEACH - 2.0))
			assert_true(space.intersect_ray(ray).is_empty(), "entrée de la grotte libre (%.0f, %.0f)" % [x, y])
	var stash: Vector3 = map.wild_coast["cave"]["stash"]
	assert_between(stash.y, 0.8, 3.0, "le trésor au sec")
	var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(stash + Vector3.UP * 1.5, stash + Vector3.UP * 60.0))
	assert_true(not up.is_empty() and up["position"].y < 12.0, "un plafond au-dessus du trésor")
	var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(200, 200, -1090), Vector3(200, -20, -1090)))
	assert_true(not roof.is_empty() and roof["position"].y > 14.0, "on marche sur la grotte")
	var deck := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-126, 100, -967.8), Vector3(-126, -20, -967.8)))
	assert_true(not deck.is_empty() and deck["position"].y > 14.0, "le pont porte")
	# Le saut du barranco, à 110 km/h au pied du tremplin.
	for j in map.jumps:
		if j.cliff and not j.sea:
			var jumps := StuntJumps.new()
			jumps.map = map
			add_node(jumps)
			jumps.set_physics_process(false)
			var car := VehicleCatalog.instantiate(load(VehicleCatalog.PATHS[0]))
			add_node(car)
			var start := j.position - j.forward * (j.length + 14.0)
			start.y = map.height_at(start.x, start.z) + 0.7
			car.global_transform = Transform3D(Basis.looking_at(j.forward), start)
			car.linear_velocity = j.forward * 31.0
			car.input_throttle = 1.0
			await physics_frames(2)
			jumps.armed = map.jumps.find(j)
			jumps._lip = j.position
			var flown := 0.0
			for i in 300:
				await physics_frames(1)
				if car.grounded_wheels == 0:
					flown += 1.0 / 60.0
				if flown > 0.5 and car.grounded_wheels >= 2:
					break
			var far := _flat(car.global_position).distance_to(_flat(j.position))
			print("      ravin : %.1f s de vol, %.0f m" % [flown, far])
			assert_true(far > StuntJumps.CLIFF_DISTANCE, "le ravin est franchi (%.0f m)" % far)
			assert_true(car.global_position.y > j.position.y - 8.0, "elle retombe de l'autre côté, pas au fond")


func test_sea_dive_counts() -> void:
	GameState.new_game()
	var map := _map()
	var jumps := StuntJumps.new()
	jumps.map = map
	add_node(jumps)
	var index := -1
	for i in map.jumps.size():
		if map.jumps[i].sea:
			index = i
			break
	var money := GameState.money
	assert_false(jumps.land(index, 2.0, 20.0, true), "trop court pour une falaise")
	assert_true(jumps.land(index, 3.0, 60.0, true), "plongeon réussi")
	assert_eq(GameState.money, money + StuntJumps.CLIFF_REWARD, "prime de falaise")


func test_lookouts_pay_once() -> void:
	GameState.new_game()
	var map := _map()
	var lookouts := Lookouts.new()
	lookouts.map = map
	add_node(lookouts)
	var money := GameState.money
	assert_eq(lookouts.visit(Vector3.ZERO), &"", "rien au milieu de nulle part")
	for spot: Dictionary in map.wild_coast["lookouts"]:
		assert_true(map.road_clearance_at(spot["position"].x, spot["position"].z).x > 2.0, "%s hors de la route" % spot["id"])
		assert_eq(lookouts.visit(spot["position"]), spot["id"], "mirador découvert")
		assert_eq(lookouts.visit(spot["position"]), &"", "une seule fois")
	var total := WildCoast.LOOKOUTS.size()
	assert_eq(GameState.money, money + total * Lookouts.REWARD + Lookouts.ALL_REWARD, "primes")


func test_stacks_stand_in_open_water() -> void:
	var map := _map()
	var points: Array = WildCoast.STACKS.duplicate()
	points.append([WildCoast.ARCH_AT, 14.0, 0.0])
	for stack: Array in points:
		var p: Vector2 = stack[0]
		assert_true(map.coast_distance_at(p.x, p.y) < -3.0, "aiguille en mer (%s)" % p)
		for gate in L.BOAT_RACE:
			assert_true(gate.distance_to(p) > float(stack[1]) + 22.0, "porte du tour de l'île dégagée (%s)" % p)
		for r in L.SEA_ROUTE:
			assert_true(r.distance_to(p) > 60.0, "route des bateaux dégagée (%s)" % p)
