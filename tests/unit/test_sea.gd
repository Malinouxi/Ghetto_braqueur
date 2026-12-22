extends TestSuite
## La mer (J7) : houle commune à l'image et à la physique, calme près des
## côtes, maillage qui suit la caméra, courant du bord ; Marisol nage, plonge,
## se hisse et remonte aux échelles ; une voiture flotte puis coule.

const IslandTests := preload("res://tests/unit/test_island.gd")
const SEDAN := "res://data/vehicles/sedanita.tres"


static func _map() -> IslandMap:
	return IslandTests._map()


func cleanup() -> void:
	InputRouter.touch_move = Vector2.ZERO
	for action: StringName in [&"interact", &"jump", &"sprint"]:
		Input.action_release(action)
	super.cleanup()
	Sea.reset()


# --- Vagues ---------------------------------------------------------------------------

func test_waves_are_deterministic_bounded_and_moving() -> void:
	Sea.setup(null)
	var total := 0.0
	for w: Array in Sea.WAVES:
		total += float(w[2])
	assert_true(Sea.MAX_HEIGHT >= total, "MAX_HEIGHT couvre la somme des amplitudes")
	var moved := false
	for i in 40:
		var x := -800.0 + i * 41.3
		var z := 300.0 - i * 17.9
		var h := Sea.height_at(x, z, 12.5)
		assert_eq(Sea.height_at(x, z, 12.5), h, "même endroit, même instant : même hauteur")
		assert_true(absf(h) <= Sea.MAX_HEIGHT, "jamais plus haut que MAX_HEIGHT")
		if absf(Sea.height_at(x, z, 14.0) - h) > 0.01:
			moved = true
	assert_true(moved, "la mer bouge avec le temps")


## Le shader refait le calcul avec les paramètres que Sea lui envoie : on le
## refait ici de la même façon (mêmes uniformes) et on compare à height_at.
func test_shader_parameters_give_the_same_height() -> void:
	Sea.setup(_map())
	var params := Sea.shader_waves()
	var waves: Array = params[0]
	var info: Array = params[1]
	assert_eq(waves.size(), 4, "quatre vagues (le shader en attend quatre)")
	for t: float in [0.0, 7.3, 123.4]:
		var phases := Sea.shader_phases(t)
		for p: Vector2 in [Vector2(-1300, -100), Vector2(1700, 1300), Vector2(200, 1350), Vector2(-1500, 900)]:
			var swell := Sea.swell_at(p.x, p.y)
			var h := 0.0
			for i in 4:
				var w: Vector4 = waves[i]
				var near := Sea.SWELL_NEAR if (info[i] as Vector4).x > 0.5 else Sea.CHOP_NEAR
				h += w.w * lerpf(near, 1.0, swell) * sin(w.z * (w.x * p.x + w.y * p.y) + phases[i])
			assert_almost(h, Sea.height_at(p.x, p.y, t), 0.001, "%s à %.1f s : même hauteur que le shader" % [p, t])


func test_calm_near_the_coast_rough_offshore() -> void:
	var map := _map()
	Sea.setup(map)
	# Au large : le coin de la grille le plus loin des côtes.
	var far := Vector2.ZERO
	var far_coast := 0.0
	for j in range(0, map.depth, 8):
		for i in range(0, map.width, 8):
			var c := map.coast[map.index(i, j)]
			if c < far_coast:
				far_coast = c
				far = map.vertex_position(i, j)
	assert_true(far_coast < -Sea.SWELL_FULL, "il y a du large (%.0f m du rivage)" % -far_coast)
	assert_almost(Sea.swell_at(far.x, far.y), 1.0, 0.01, "pleine houle au large")
	var beach := _sea_point_near_coast(map, 15.0)
	assert_true(Sea.swell_at(beach.x, beach.y) < 0.02, "pas de houle à 15 m de la plage")
	var marina := Vector2(L_marina_x() + 20.0, 520.0)
	assert_true(Sea.swell_at(marina.x, marina.y) < 0.05, "bassin de la marina calme")
	var rough := 0.0
	var calm := 0.0
	for k in 60:
		var t := k * 0.37
		rough = maxf(rough, absf(Sea.height_at(far.x, far.y, t)))
		calm = maxf(calm, absf(Sea.height_at(beach.x, beach.y, t)))
	assert_true(rough > 0.9, "au large, des creux de plus de 90 cm (%.2f)" % rough)
	assert_true(calm < 0.3, "près de la plage, moins de 30 cm (%.2f)" % calm)


static func L_marina_x() -> float:
	return preload("res://scripts/world/island/island_layout.gd").MARINA_QUAY_X + Seaside.QUAY_EDGE


## Un point en mer à `distance` m du rivage, côté plage (Grande Plage).
static func _sea_point_near_coast(map: IslandMap, distance: float) -> Vector2:
	var beach: Vector3 = map.landmark("Grande Plage")["position"]
	var best := Vector2.INF
	for j in map.depth:
		for i in map.width:
			var c := map.coast[map.index(i, j)]
			if absf(c + distance) < 3.0:
				var p := map.vertex_position(i, j)
				if best == Vector2.INF or p.distance_to(Vector2(beach.x, beach.z)) < best.distance_to(Vector2(beach.x, beach.z)):
					best = p
	return best


## Là où une vague est entière à l'image, la grille a au moins 4 sommets par
## longueur d'onde ; toutes sont effacées avant le bord de la grille.
func test_grid_is_fine_enough_for_each_wave() -> void:
	assert_almost(Sea.grid_offset(1), Sea.GRID_STEP, 0.01, "1,6 m sous la caméra")
	assert_eq(Sea.grid_offset(-5), -Sea.grid_offset(5), "symétrique")
	for n in Sea.GRID_HALF + 1:
		assert_true(Sea.grid_offset(n + 1) > Sea.grid_offset(n), "mailles dans l'ordre")
	assert_eq(Sea.grid_offset(Sea.GRID_HALF + 1), Sea.FAR, "anneau jusqu'à l'horizon")
	var edge := Sea.grid_offset(Sea.GRID_HALF)
	for w: Array in Sea.WAVES:
		var length: float = w[1]
		var full: float = w[5]
		assert_true(float(w[6]) < edge, "λ %.0f m effacée avant le bord de la grille" % length)
		for n in Sea.GRID_HALF:
			if Sea.grid_offset(n) > full:
				break
			var step := Sea.grid_offset(n + 1) - Sea.grid_offset(n)
			assert_true(step <= length / 4.0, "λ %.0f m : maille de %.1f m à %.0f m" % [length, step, Sea.grid_offset(n)])
	var mesh := Sea.build_grid_mesh()
	var side := (Sea.GRID_HALF + 1) * 2 + 1
	assert_eq(mesh.surface_get_array_len(0), side * side, "une grille carrée")


func test_current_pushes_back_toward_the_island() -> void:
	var map := _map()
	Sea.setup(map)
	var rect := Rect2(map.origin, map.size_meters())
	assert_eq(Sea.current_at(rect.get_center().x, rect.get_center().y), Vector3.ZERO, "pas de courant sur l'île")
	assert_eq(Sea.current_at(rect.end.x + Sea.CURRENT_MARGIN - 5.0, rect.get_center().y), Vector3.ZERO, "ni juste au bord")
	var east := Sea.current_at(rect.end.x + Sea.CURRENT_MARGIN + Sea.CURRENT_RAMP + 50.0, rect.get_center().y)
	assert_almost(east.length(), Sea.CURRENT_SPEED, 0.01, "plein courant au-delà")
	assert_true(east.x < 0.0 and absf(east.z) < 0.01, "il ramène vers l'ouest (l'île)")
	var corner := Sea.current_at(rect.position.x - 400.0, rect.position.y - 400.0)
	assert_true(corner.x > 0.0 and corner.z > 0.0, "du coin, vers l'intérieur")
	assert_true(Sea.CURRENT_SPEED > Player.SWIM_SPRINT, "plus fort qu'elle à la nage")


# --- Échelles -------------------------------------------------------------------------

func test_ladders_lead_from_deep_water_to_the_quays() -> void:
	var map := _map()
	Sea.setup(map)
	var sites := {}
	for ladder: Dictionary in map.ladders:
		sites[ladder["site"]] = int(sites.get(ladder["site"], 0)) + 1
		if ladder["site"] == &"toit":
			continue  # une échelle de façade (test_helipads, test_aircraft_life)
		var top: Vector3 = ladder["position"]
		var out: Vector3 = ladder["out"]
		assert_almost(out.length(), 1.0, 0.001, "vers l'eau, à plat")
		assert_almost(out.y, 0.0, 0.001, "à plat")
		assert_true(top.y > 2.0, "%s : en haut d'un quai ou d'un pont (%.1f m)" % [ladder["site"], top.y])
		assert_true(float(ladder["bottom"]) < -1.0, "le pied plonge dans l'eau")
		if ladder["site"] == &"mafia":
			continue
		var foot := top + out * 0.45
		assert_true(Sea.floor_at(foot.x, foot.z) < -Player.SWIM_DEPTH, "%s : de l'eau profonde au pied (%.1f)" % [top, Sea.floor_at(foot.x, foot.z)])
		var land := top - out * 0.9
		assert_true(Docks.in_port_apron(Vector2(land.x, land.z)) or Seaside.in_marina_esplanade(Vector2(land.x, land.z), Seaside.QUAY_EDGE),
				"%s : on arrive sur le quai" % top)
		assert_true(Sea.floor_at(land.x, land.z) > -1.0, "%s : pas dans un bassin" % top)
	assert_eq(sites.get(&"port", 0), Docks.LADDERS.size(), "échelles du port")
	assert_eq(sites.get(&"marina", 0), Seaside.LADDERS_Z.size(), "échelles de la marina")
	assert_eq(sites.get(&"mafia", 0), 1, "une à la poupe du yacht")
	assert_eq(sites.get(&"toit", 0), 1 + Helipads.ROOF_SPOTS.size(), "et sur terre : l'hôpital et les toits à hélicoptère")
	# Aucune contre le cargo (il touche presque le quai).
	var ship: Dictionary = map.port["ship"]
	var ship_z: float = (ship["position"] as Vector3).z
	for ladder: Dictionary in map.ladders:
		if ladder["site"] == &"port":
			assert_true(absf((ladder["position"] as Vector3).z - ship_z) > float(ship["length"]) * 0.5 + 1.0, "pas derrière le cargo")


# --- Nage -----------------------------------------------------------------------------

## Fond à `bottom`, un quai de 2,6 m (x de 0 à 10) avec une échelle, un ponton
## bas (de 0,6 m) plus loin ; une petite carte plate sous la mer (calme).
func _water_scene(bottom := -8.0) -> void:
	Sea.setup(_flat_map(bottom))
	var sea := Sea.new()
	add_node(sea)
	_box(Vector3(200.0, 1.0, 200.0), Vector3(0.0, bottom - 0.5, 0.0))
	_box(Vector3(10.0, 2.6 - bottom, 20.0), Vector3(5.0, (2.6 + bottom) * 0.5, 0.0))
	_box(Vector3(3.0, 0.4, 12.0), Vector3(-1.5, 0.4, 30.0))
	Sea.ladders = [{"position": Vector3(0.0, 2.6, 0.0), "out": Vector3.LEFT, "bottom": -1.8, "site": &"test"}]


## Une petite île plate toute sous l'eau (fond à `bottom`), calme.
static func _flat_map(bottom: float) -> IslandMap:
	var map := IslandMap.new()
	map.setup(Vector2(-100.0, -100.0), 8.0, Vector2i(25, 25))
	map.heights.fill(bottom)
	map.coast.fill(0.0)
	return map


func _box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	# Placé avant d'entrer dans la scène : déplacé après, le moteur physique
	# le voit encore à l'origine pendant la première image.
	body.position = at
	add_node(body)


func _player(at: Vector3) -> Player:
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = at
	add_node(player)
	return player


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await physics_frames(2)
	Input.action_release(action)
	await physics_frames(1)


var _swim_events: Array[bool] = []


func _on_swimming(now: bool) -> void:
	_swim_events.append(now)


func test_heroine_swims_dives_and_climbs_a_ladder() -> void:
	GameState.new_game()
	_water_scene()
	_swim_events.clear()
	EventBus.player_swimming.connect(_on_swimming)
	var player := _player(Vector3(-8.0, -0.6, 0.0))
	await physics_frames(40)
	assert_true(player.is_swimming(), "dans l'eau profonde, elle nage")
	assert_eq(_swim_events, [true] as Array[bool], "le HUD le sait (« Plonger »)")
	var surface := Sea.height_at(player.global_position.x, player.global_position.z)
	assert_almost(player.global_position.y, surface + Player.SWIM_RISE, 0.2, "à fleur d'eau")
	assert_eq(player.visual.get_target_pose(), CharacterVisual.Pose.TREAD, "immobile : surplace")
	# Plongée : sous l'eau un instant, puis elle remonte.
	await _tap(&"jump")
	assert_true(player.is_diving(), "Saut : elle plonge")
	await physics_frames(60)
	surface = Sea.height_at(player.global_position.x, player.global_position.z)
	assert_true(player.global_position.y < surface - 1.2, "sous l'eau (%.2f)" % (player.global_position.y - surface))
	await physics_frames(roundi(Player.DIVE_TIME * 60.0) + 60)
	assert_false(player.is_diving(), "elle remonte")
	surface = Sea.height_at(player.global_position.x, player.global_position.z)
	assert_almost(player.global_position.y, surface + Player.SWIM_RISE, 0.25, "de nouveau en surface")
	# Elle nage vers le quai (vers +x), jusqu'à l'échelle.
	player.camera_rig.yaw = -PI * 0.5
	InputRouter.touch_move = Vector2(0.0, -1.0)
	var x0 := player.global_position.x
	await physics_frames(90)
	assert_true(player.global_position.x > x0 + 2.5, "elle avance à la nage (%.1f m)" % (player.global_position.x - x0))
	assert_true(player.facing().x > 0.9, "tournée vers où elle nage")
	assert_eq(player.visual.get_target_pose(), CharacterVisual.Pose.SWIM, "pose de nage")
	await physics_frames(60)
	InputRouter.touch_move = Vector2.ZERO
	assert_eq(player._hint, "Monter à l'échelle", "au pied de l'échelle")
	await _tap(&"interact")
	assert_true(player.is_climbing(), "elle grimpe")
	assert_eq(player.visual.get_target_pose(), CharacterVisual.Pose.CLIMB, "une main après l'autre")
	await physics_frames(200)
	assert_false(player.is_climbing(), "arrivée en haut")
	assert_false(player.is_swimming(), "plus dans l'eau")
	assert_true(player.global_position.y > 2.4 and player.global_position.x > 0.3, "sur le quai (%s)" % player.global_position)
	await physics_frames(20)
	assert_true(player.is_on_floor(), "debout sur le quai")
	assert_eq(_swim_events, [true, false] as Array[bool], "le HUD sait qu'elle est sortie")
	EventBus.player_swimming.disconnect(_on_swimming)
	GameState.new_game()


func test_heroine_hoists_onto_a_low_pontoon() -> void:
	GameState.new_game()
	_water_scene()
	var player := _player(Vector3(-6.0, -0.6, 30.0))
	await physics_frames(30)
	assert_true(player.is_swimming(), "elle nage")
	# Vers le ponton (+x).
	player.camera_rig.yaw = -PI * 0.5
	InputRouter.touch_move = Vector2(0.0, -1.0)
	await physics_frames(120)
	InputRouter.touch_move = Vector2.ZERO
	assert_true(player.find_ledge() != Vector3.INF, "un bord à sa portée")
	assert_eq(player._hint, "Se hisser", "le bouton Action le propose")
	await _tap(&"interact")
	await physics_frames(90)
	assert_false(player.is_swimming(), "hors de l'eau")
	assert_almost(player.global_position.y, 0.6, 0.15, "sur le ponton")
	GameState.new_game()


func test_no_hoist_on_a_high_quay_and_no_arrest_in_the_water() -> void:
	GameState.new_game()
	_water_scene()
	Sea.ladders = []
	var player := _player(Vector3(-0.6, -0.6, 5.0))
	player.camera_rig.yaw = -PI * 0.5
	await physics_frames(30)
	player.model.rotation.y = -PI * 0.5
	assert_eq(player.find_ledge(), Vector3.INF, "un quai de 2,6 m : trop haut sans échelle")
	player.arrest()
	assert_false(player.is_arrested(), "pas de menottes dans l'eau")
	GameState.new_game()


func test_heroine_wades_in_shallow_water() -> void:
	GameState.new_game()
	_water_scene(-0.9)
	var player := _player(Vector3(-8.0, -0.85, 0.0))
	await physics_frames(30)
	assert_false(player.is_swimming(), "90 cm d'eau : elle a pied")
	assert_true(player.is_on_floor(), "debout sur le fond")
	GameState.new_game()


func test_current_carries_a_swimmer_back() -> void:
	GameState.new_game()
	var map := _map()
	Sea.setup(map)
	var sea := Sea.new()
	add_node(sea)
	var rect := Rect2(map.origin, map.size_meters())
	var at := Vector3(rect.end.x + Sea.CURRENT_MARGIN + Sea.CURRENT_RAMP + 40.0, -0.4, rect.get_center().y)
	var player := _player(at)
	await physics_frames(20)
	assert_true(player.is_swimming(), "au large, elle nage")
	# Elle nage vers le large (+x) de toutes ses forces : le courant gagne.
	player.camera_rig.yaw = -PI * 0.5
	InputRouter.touch_move = Vector2(0.0, -1.0)
	Input.action_press(&"sprint")
	await physics_frames(180)
	assert_true(player.global_position.x < at.x - 1.0, "ramenée vers l'île (%.1f m)" % (at.x - player.global_position.x))
	GameState.new_game()


func test_cops_stop_at_the_waters_edge() -> void:
	var map := _map()
	Sea.setup(map)
	var sea := Sea.new()
	add_node(sea)
	var peds := Pedestrians.new()
	peds.map = map
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	var units := PoliceUnits.new()
	units.map = map
	units.pedestrians = peds
	units.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(units)
	# De la plage vers le large, droit dans l'eau.
	var shore := _sea_point_near_coast(map, -6.0)
	var offshore := _sea_point_near_coast(map, 40.0)
	var cop := units._new_cop(Vector3(shore.x, map.ground_at(shore.x, shore.y), shore.y), 0.0)
	cop.process_mode = Node.PROCESS_MODE_DISABLED
	var target := Vector3(offshore.x, 0.0, offshore.y)
	for i in 600:
		cop._move_to(target, Cop.RUN_SPEED, 1.0 / 60.0, false)
	var at := cop.global_position
	assert_true(Vector2(at.x, at.z).distance_to(offshore) > 20.0, "il ne va pas au large")
	assert_true(map.ground_at(at.x, at.z) > Sea.height_at(at.x, at.z) - Cop.WADE_DEPTH - 0.2, "il a pied (%.2f)" % map.ground_at(at.x, at.z))


# --- Voitures -------------------------------------------------------------------------

func test_car_floats_then_sinks_and_the_driver_swims_out() -> void:
	GameState.new_game()
	_water_scene(-10.0)
	var player := _player(Vector3(40.0, 3.0, 0.0))
	var car := Vehicle.create(load(SEDAN))
	add_node(car)
	car.global_position = Vector3(-30.0, 1.5, 0.0)
	await physics_frames(5)
	player.enter_vehicle(car)
	await physics_frames(90)
	assert_true(car.submerged > 0.2, "à l'eau (%.2f)" % car.submerged)
	assert_true(car.global_position.y > -1.5, "elle flotte d'abord (%.2f)" % car.global_position.y)
	await physics_frames(60)
	assert_true(car.is_wrecked(), "moteur noyé : épave")
	var out := false
	for i in 12:
		await physics_frames(60)
		if player.vehicle == null:
			out = true
			break
	assert_true(out, "l'habitacle sous l'eau : elle sort")
	await physics_frames(10)
	assert_true(player.is_swimming(), "et remonte à la nage")
	for i in 15:
		await physics_frames(60)
		if car.global_position.y < -6.0:
			break
	assert_true(car.global_position.y < -6.0, "la voiture coule (%.2f)" % car.global_position.y)
	GameState.new_game()
