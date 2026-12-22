extends TestSuite
## Tout-terrain (J6) : lieux (cratère, carrière, cascade, cabane), végétation et
## rochers, sauts uniques, Rallye du Volcan, magot caché ; construction.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")

var _world: IslandWorld
var _root: Node


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	if _root and is_instance_valid(_root):
		_root.free()
	_root = null
	SaveGame.erase()
	GameState.new_game()
	super()


static func _map() -> IslandMap:
	return IslandTests._map()


func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func test_wild_spots() -> void:
	var map := _map()
	for key: StringName in [Wilds.CRATER, Wilds.QUARRY, Wilds.WATERFALL, Wilds.CABIN, Wilds.RALLY]:
		assert_true(map.wild_spots.has(key), "lieu %s" % key)
	# Le cratère est un creux au sommet ; la carrière, un trou dans la brousse.
	var crater: Vector3 = map.wild_spots[Wilds.CRATER]["position"]
	var rim := L.VOLCANO_CENTER + Vector2(L.CRATER_RADIUS, 0.0)
	assert_true(map.height_at(rim.x, rim.y) > crater.y + 20.0, "le bord du cratère domine le fond")
	var quarry: Vector3 = map.wild_spots[Wilds.QUARRY]["position"]
	var edge := L.QUARRY_CENTER + Vector2(0.0, L.QUARRY_RADIUS * 1.2)
	assert_true(map.height_at(edge.x, edge.y) > quarry.y + L.QUARRY_DEPTH * 0.7, "la carrière est creusée")
	assert_eq(map.surface_at(quarry.x, quarry.z), Surfaces.Type.MUD, "boue au fond de la carrière")
	assert_eq(map.zone_at(quarry.x, quarry.z).id, &"campagne", "carrière dans la brousse")
	# La cascade : la falaise est en haut de la pente, le bassin en bas.
	var fall: Dictionary = map.wild_spots[Wilds.WATERFALL]
	var pool: Vector3 = fall["position"]
	var up := Basis(Vector3.UP, fall["yaw"]) * Vector3.BACK
	var cliff := pool + up * 10.0
	assert_true(map.height_at(cliff.x, cliff.z) > pool.y, "la falaise s'adosse à la pente")
	# La cabane : le magot est dedans.
	var cabin: Dictionary = map.wild_spots[Wilds.CABIN]
	var stash: Vector3 = cabin["stash"]
	var local := Basis(Vector3.UP, cabin["yaw"]).inverse() * (stash - (cabin["position"] as Vector3))
	assert_between(absf(local.x), 0.0, Wilds.CABIN_SIZE.x * 0.5 - 0.5, "magot entre les murs (largeur)")
	assert_between(absf(local.z), 0.0, Wilds.CABIN_SIZE.z * 0.5 - 0.5, "magot entre les murs (profondeur)")
	assert_true(map.road_clearance_at(cabin["position"].x, cabin["position"].z).x > Wilds.CABIN_CLEARING,
			"cabane à l'écart de la route")
	# Lieux nommés : au bord d'une route (le GPS y mène).
	for key: StringName in Wilds.LANDMARK_NAMES:
		var l := map.landmark(Wilds.LANDMARK_NAMES[key])
		assert_false(l.is_empty(), "lieu nommé %s" % Wilds.LANDMARK_NAMES[key])
		var p: Vector3 = l["position"]
		assert_true(map.road_clearance_at(p.x, p.z).x < 1.0, "%s au bord de la route" % l["name"])
	var start := map.landmark(Wilds.LANDMARK_NAMES[Wilds.RALLY])
	assert_true(_flat(start["position"]).distance_to(_flat(map.rally_gates[0].position)) < 0.5, "le départ du rallye est à la première porte")


func test_vegetation_keeps_off_roads_and_sites() -> void:
	var map := _map()
	assert_true(map.plants.size() > 1500, "de la végétation (%d plantes)" % map.plants.size())
	var kinds := {}
	var cabin := _flat(map.wild_spots[Wilds.CABIN]["position"])
	var pool := _flat(map.wild_spots[Wilds.WATERFALL]["position"])
	for plant in map.plants:
		kinds[plant.kind] = int(kinds.get(plant.kind, 0)) + 1
		var p := plant.position
		var zone := map.zone_at(p.x, p.z)
		assert_true(zone != null and zone.id in [&"volcan", &"campagne"], "%s dans le volcan ou la brousse" % plant.kind)
		var clearance := map.road_clearance_at(p.x, p.z).x
		assert_true(clearance > (2.9 if plant.kind in Wilds.TRUNKS else 1.1), "%s loin de la route (%.1f m)" % [plant.kind, clearance])
		assert_true(map.coast_distance_at(p.x, p.z) >= 7.9, "%s loin de l'eau" % plant.kind)
		assert_true(_flat(p).distance_to(L.QUARRY_CENTER) > L.QUARRY_RADIUS * 0.85, "pas dans la carrière")
		assert_true(_flat(p).distance_to(cabin) > Wilds.CABIN_CLEARING - 1.5, "pas dans la cabane")
		assert_true(_flat(p).distance_to(pool) > Wilds.POOL_RADIUS, "pas dans le bassin")
		assert_almost(p.y, map.height_at(p.x, p.z) - 0.1, 0.05, "%s posée au sol" % plant.kind)
		if not failures.is_empty():
			return
	for kind: StringName in [Wilds.TREE, Wilds.BUSH, Wilds.FERN, Wilds.SHRUB, Wilds.GRASS, Wilds.ACACIA]:
		assert_true(kinds.get(kind, 0) > 10, "des %s (%d)" % [kind, kinds.get(kind, 0)])
	print("      plantes : %s ; rochers : %d" % [kinds, map.rocks.size()])
	assert_true(map.rocks.size() > 40, "des rochers")
	for rock in map.rocks:
		var clearance := map.road_clearance_at(rock.position.x, rock.position.z).x
		assert_true(clearance > rock.radius + 1.0, "rocher loin de la route")
		assert_between(rock.radius, 0.5, 3.5, "taille d'un rocher")


func test_unique_jumps_have_room() -> void:
	var map := _map()
	# Les tremplins de falaise (WildCoast) viennent à la suite : test_relief.gd.
	var count := map.jumps.size() - WildCoast.CLIFF_JUMPS.size()
	assert_between(count, 6, Wilds.JUMP_COUNT, "sauts uniques (%d)" % count)
	for i in count:
		var j := map.jumps[i]
		for k in range(i + 1, count):
			assert_true(_flat(j.position).distance_to(_flat(map.jumps[k].position)) >= Wilds.JUMP_SPACING, "sauts espacés")
		var lip := _flat(j.position)
		assert_true(map.road_clearance_at(lip.x, lip.y).x > Wilds.JUMP_OFFSET - 1.5, "tremplin hors de la route")
		var c := j.corners()
		for n in 4:
			assert_almost(c[n].y, map.height_at(c[n].x, c[n].z), 0.05, "coin %d posé au sol" % n)
		assert_almost(j.position.y, j.ground[2] * 0.5 + j.ground[3] * 0.5 + j.height, 0.6, "lèvre à 1,5 m")
		# Une piste d'atterrissage dégagée : pas de route, pas de bosse, ni plante ni rocher.
		var f := _flat(j.forward)
		var side := Vector2(-f.y, f.x)
		for d in range(4, int(Wilds.LANDING.x), 2):
			var q := lip + f * d
			assert_true(map.road_clearance_at(q.x, q.y).x > 0.5, "atterrissage hors des routes (saut %d, %d m)" % [i, d])
			if d >= 6:
				assert_true(map.height_at(q.x, q.y) < j.ground[2] + 1.0, "pas de bosse devant (saut %d, %d m)" % [i, d])
		for plant in map.plants:
			var to := _flat(plant.position) - lip
			if to.dot(f) > 0.0 and to.dot(f) < Wilds.LANDING.x:
				assert_true(absf(to.dot(side)) > Wilds.LANDING.y - 1.0, "plante sur la piste d'atterrissage du saut %d" % i)
		if not failures.is_empty():
			return


func test_rally_route_follows_the_tracks() -> void:
	var map := _map()
	var gates := map.rally_gates
	assert_true(gates.size() >= 8, "portes du rallye (%d)" % gates.size())
	for i in gates.size():
		var g := gates[i]
		assert_true(map.road_clearance_at(g.position.x, g.position.z).x < 0.0, "porte %d sur la piste" % i)
		assert_almost(g.along.length(), 1.0, 0.01, "sens de la course")
		if i > 0:
			var step := _flat(g.position).distance_to(_flat(gates[i - 1].position))
			assert_between(step, Wilds.RALLY_GATE_STEP * 0.4, Wilds.RALLY_GATE_STEP * 1.05, "écart entre les portes %d et %d" % [i - 1, i])
	var data := Rally.build_for(map)
	assert_eq(data.steps.size(), gates.size() - 1, "une étape par porte après le départ")
	assert_eq(data.job, Rally.JOB, "pas une mission de l'histoire")
	assert_eq(data.reward, Rally.FIRST_REWARD, "première arrivée mieux payée")
	var last := data.steps[-1] as StepGoTo
	assert_eq(last.text, "Arrivée !", "la dernière porte est l'arrivée")
	var length := Wilds.rally_length(map)
	assert_between(length / last.time_limit, 5.0, Rally.MIN_PACE, "limite de temps large (%d m en %d s)" % [length, last.time_limit])
	for step: Variant in data.steps:
		assert_true((step as StepGoTo).shared_clock, "un seul chrono")
	assert_eq(Rally.build_for(null), null, "sans carte : pas de rallye")


## Un monde réduit (comme test_missions) : la carte, l'héroïne, le GPS, les
## missions et le rallye.
func _race_world() -> Rally:
	GameState.new_game()
	_world = IslandWorld.new()
	_world.map = _map()
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	_world.gps = Gps.new()
	_world.gps.map = _map()
	_world.gps.tracked = _world.actor_position
	add_node(_world.gps)
	_world.is_ready = true
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	var rally := Rally.new()
	rally.missions = missions
	rally.map = _map()
	add_node(rally)
	return rally


func _place(at: Vector3) -> void:
	var p := _world.player
	if p.vehicle:
		p.vehicle.global_position = at
	else:
		p.global_position = at
	p.velocity = Vector3.ZERO


func test_rally_race() -> void:
	var rally := _race_world()
	var missions := rally.missions
	var start := _map().rally_gates[0].position
	_world.player.global_position = start + Vector3(60, 0.5, 0)
	var v := Vehicle.create(load("res://data/vehicles/mulo_4x4.tres"))
	add_node(v)
	v.global_position = start + Vector3(60, 0.5, 0)
	v.freeze = true
	_world.player.enter_vehicle(v)
	assert_eq(rally.button_text(v), "", "loin du départ : pas de bouton")
	_place(start + Vector3(4, 0.5, 0))
	assert_eq(rally.button_text(v), "Rallye du Volcan", "au départ : le bouton")
	assert_eq(rally.button_text(null), "", "à pied : pas de bouton")
	var money := GameState.money
	rally.press(v)
	assert_true(missions.is_running(), "course lancée")
	assert_eq(missions.run.vehicle(Rally.TAG), v, "avec son 4x4")
	assert_eq(rally.button_text(v), "Abandonner le rallye", "le bouton permet d'abandonner")
	var gates := missions.run.data.steps.size()
	for i in gates:
		var go := missions.run.current() as StepGoTo
		await physics_frames(2)
		assert_true(missions._objective.contains(":"), "chrono affiché (%s)" % missions._objective)
		_place(go.point + Vector3(0, 0.5, 0))
		await physics_frames(2)
		if missions.run:
			assert_eq(missions.run.step, i + 1, "porte %d passée" % (i + 1))
	assert_eq(missions.run, null, "arrivée")
	var best := Rally.record()
	assert_true(best > 0.0, "record noté (%.2f s)" % best)
	assert_eq(GameState.money, money + Rally.FIRST_REWARD, "prime de la première arrivée")
	assert_false(v.has_meta(&"mission"), "le 4x4 reste à elle")
	assert_false(GameState.flags.has("mission_job_rallye"), "pas de progression de l'histoire")
	# Un temps plus lent ne bat pas le record ; un plus rapide, si (avec un bonus).
	money = GameState.money
	assert_false(rally.finish(best + 10.0), "plus lent : pas de record")
	assert_almost(Rally.record(), best, 0.001, "record inchangé")
	assert_true(rally.finish(best * 0.5), "plus rapide : record")
	assert_eq(GameState.money, money + Rally.RECORD_BONUS, "bonus du record")
	assert_eq(Rally.build_for(_map()).reward, Rally.REWARD, "les arrivées suivantes paient moins")
	# Abandon.
	_place(start + Vector3(4, 0.5, 0))
	rally.press(v)
	assert_true(missions.is_running(), "nouvelle course")
	rally.press(v)
	assert_eq(missions.run, null, "abandonnée")


func test_shared_clock() -> void:
	var rally := _race_world()
	var missions := rally.missions
	var v := Vehicle.create(load("res://data/vehicles/mulo_4x4.tres"))
	add_node(v)
	v.global_position = _map().rally_gates[0].position + Vector3(0, 0.5, 0)
	v.freeze = true
	_world.player.enter_vehicle(v)
	rally.press(v)
	var first := missions.run.current() as StepGoTo
	missions.run.elapsed += 30.0
	_place(first.point + Vector3(0, 0.5, 0))
	await physics_frames(2)
	var second := missions.run.current() as StepGoTo
	assert_true(second != first, "porte suivante")
	assert_between(second.clock(missions.run), 30.0, 31.0, "le chrono continue d'une porte à l'autre")
	assert_almost(second.time_left(missions.run), second.time_limit - second.clock(missions.run), 0.001, "limite sur toute la course")
	missions.run.elapsed += second.time_limit
	await physics_frames(2)
	assert_true(missions.run.failed, "trop lent : raté")
	assert_eq(StepGoTo.clock_text(83.46, true), "1:23.4", "temps avec les dixièmes")
	assert_eq(StepGoTo.clock_text(59.9), "0:59", "temps en secondes")


func test_stunt_jump_rewards() -> void:
	GameState.new_game()
	var jumps := StuntJumps.new()
	jumps.map = _map()
	add_node(jumps)
	var money := GameState.money
	assert_eq(jumps.done_count(), 0, "aucun saut au départ")
	assert_false(jumps.land(0, 0.5, 20.0, true), "trop court en l'air")
	assert_false(jumps.land(0, 1.2, 8.0, true), "pas assez loin")
	assert_false(jumps.land(0, 1.2, 20.0, false), "sur le toit")
	assert_eq(GameState.money, money, "pas de prime pour un saut raté")
	assert_true(jumps.land(0, 1.2, 20.0, true), "saut réussi")
	assert_true(StuntJumps.done(0), "noté")
	assert_eq(GameState.money, money + StuntJumps.REWARD, "prime")
	assert_true(jumps.land(0, 1.4, 25.0, true), "encore réussi")
	assert_eq(GameState.money, money + StuntJumps.REWARD, "une seule prime par saut")
	assert_eq(jumps.done_count(), 1, "compteur")
	assert_eq(Engine.time_scale, 1.0, "pas de ralenti qui traîne")


func test_stunt_jump_detects_the_ramp() -> void:
	GameState.new_game()
	var jumps := StuntJumps.new()
	jumps.map = _map()
	add_node(jumps)
	var j := _map().jumps[0]
	var v := Vehicle.create(load("res://data/vehicles/cabra_125.tres"))
	add_node(v)
	v.global_position = j.position - j.forward * j.length * 0.5
	v.freeze = true
	v.linear_velocity = j.forward * 15.0
	var fast := jumps._ramp_under(v)
	v.linear_velocity = j.forward * 4.0
	var slow := jumps._ramp_under(v)
	v.linear_velocity = -j.forward * 15.0
	var backwards := jumps._ramp_under(v)
	v.linear_velocity = j.forward * 15.0
	v.global_position = j.position + j.right() * 6.0
	var beside := jumps._ramp_under(v)
	assert_eq(fast, 0, "sur le tremplin, assez vite")
	assert_eq(slow, -1, "trop lent")
	assert_eq(backwards, -1, "dans le mauvais sens")
	assert_eq(beside, -1, "à côté du tremplin")
	# Le ralenti ne s'applique qu'une fois, et repart à la fin du saut.
	jumps.armed = 0
	jumps._start_slow_motion()
	assert_true(Engine.time_scale < 1.0, "ralenti")
	jumps._disarm()
	assert_eq(Engine.time_scale, 1.0, "fin du ralenti")


func test_hidden_stash() -> void:
	GameState.new_game()
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(player)
	var pickups := Pickups.new()
	pickups.map = _map()
	add_node(pickups)
	var cabin: Dictionary = _map().wild_spots[Wilds.CABIN]
	var at: Vector3 = cabin["stash"] + Vector3.UP * 0.95
	pickups.place_stash(Wilds.STASH_FLAG, at, Wilds.STASH_MONEY, "magot")
	player.global_position = at + Vector3(8, 0, 0)
	var money := GameState.money
	await physics_frames(2)
	assert_eq(GameState.money, money, "loin : rien")
	player.global_position = cabin["stash"] + Vector3(0.4, 0.1, 0)
	player.velocity = Vector3.ZERO
	await physics_frames(2)
	assert_eq(GameState.money, money + Wilds.STASH_MONEY, "le magot")
	assert_true(GameState.flags.get(Wilds.STASH_FLAG, false), "trouvé pour de bon")
	assert_false((pickups.stashes()[0]["node"] as Node3D).visible, "il n'y est plus")
	await physics_frames(2)
	assert_eq(GameState.money, money + Wilds.STASH_MONEY, "une seule fois")


func test_builder() -> void:
	var map := _map()
	var builder := IslandBuilder.new(map)
	_root = builder.root
	WildsBuilder.build(builder)
	var wilds := _root.get_node("ToutTerrain")
	assert_true(wilds != null, "nœud du tout-terrain")
	var plants := 0
	var trees := 0
	for child in wilds.get_node("Vegetation").get_children():
		var mm := (child as MultiMeshInstance3D).multimesh
		plants += mm.instance_count
		var kind := StringName(String(child.name).get_slice("_", 0))
		if kind == Wilds.TREE:
			trees += mm.instance_count
		if kind in Wilds.TRUNKS:
			assert_eq(child.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "les arbres font de l'ombre")
		else:
			assert_eq(child.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "pas d'ombre pour les petites plantes")
		assert_true(child.visibility_range_end > 0.0, "distance d'affichage limitée")
	assert_eq(plants, map.plants.size(), "toutes les plantes dessinées")
	assert_true(trees > 0, "des arbres")
	var trunks := 0
	var bodies := 0
	for child in _root.get_children():
		if String(child.name).begins_with("Arbres_"):
			trunks += PhysicsServer3D.body_get_shape_count((child as StaticBody3D).get_rid())
		if child is StaticBody3D:
			bodies += 1
	var expected := 0
	for plant in map.plants:
		if plant.kind in Wilds.TRUNKS:
			expected += 1
	assert_eq(trunks, expected, "un tronc solide par arbre")
	assert_true(bodies > 4, "des corps de collision par morceau (%d)" % bodies)
	assert_true(wilds.get_node_or_null("Panache") is GPUParticles3D, "le cratère fume")
	assert_true(wilds.get_node_or_null("Lave") != null and wilds.get_node("Lave").is_in_group(IslandBuilder.STREET_LIGHTS), "la lave rougeoie la nuit")
	assert_true(wilds.get_node_or_null("Cascade") != null and wilds.get_node_or_null("Bassin") != null, "la cascade et son bassin")
	var smoke := WildsBuilder.smoke(4, 2.0, Color.WHITE, Vector2(1, 2), Vector2(1, 2), 10.0)
	assert_true((smoke.draw_pass_1 as QuadMesh).material == WildsBuilder.smoke_material(), "fumée : matériau partagé")
	smoke.free()
