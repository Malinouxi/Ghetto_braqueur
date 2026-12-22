extends TestSuite
## Boutiques et santé : enseignes valides, placées près de leur lieu, hors des
## routes et des immeubles, comptoir accessible par la porte, achat, horaires,
## clients qui ressortent par la porte ; l'héroïne renversée, blessée en
## tombant, réveillée à la planque ; billets à ramasser.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


func test_every_shop_file_is_valid() -> void:
	for spec: Dictionary in L.SHOPS + L.STORES:
		var data := ShopData.find(spec["id"])
		assert_true(data != null, "%s : fichier trouvé" % spec["id"])
		if data == null:
			continue
		assert_eq(StringName(data.kind), spec["kind"], "%s : bon type" % spec["id"])
		assert_false(data.sign_text.is_empty(), "%s : enseigne" % spec["id"])
		assert_true(data.items.size() >= 3, "%s : au moins 3 articles" % spec["id"])
		for item in data.items:
			if item.outfit != &"":
				assert_true(Outfits.price(item.outfit) > 0, "%s : prix" % item.outfit)
				continue
			assert_true(item.price >= 1, "%s : prix" % item.display_name)
			var weapon := WeaponCatalog.find(item.weapon) if item.weapon != &"" else null
			assert_true(item.heal > 0.0 or item.energy_s > 0.0 or item.armor > 0.0 or weapon != null, "%s : ça sert à quelque chose" % item.display_name)
			if weapon:
				assert_eq(item.price, weapon.price, "%s : même prix que l'arme" % item.display_name)
			assert_false(item.quip.is_empty(), "%s : une petite phrase" % item.display_name)
	assert_true(ShopData.find(&"super24").is_open(3.0), "la supérette ne ferme jamais")
	var stand := ShopData.find(&"tacos_loco")
	assert_true(stand.is_open(12.0), "le stand est ouvert à midi")
	assert_false(stand.is_open(23.5), "fermé la nuit")
	assert_false(stand.is_open(6.0), "fermé au petit matin")


func test_shops_are_placed_near_their_landmarks() -> void:
	var map := _map()
	var specs := L.SHOPS + L.STORES
	assert_eq(map.shops.size(), specs.size(), "toutes les boutiques ont trouvé une place")
	for i in mini(map.shops.size(), specs.size()):
		var shop := map.shops[i]
		var spec: Dictionary = specs[i]
		var landmark: Vector3 = map.landmark(spec["near"])["position"]
		var d := Vector2(shop.position.x, shop.position.z).distance_to(Vector2(landmark.x, landmark.z))
		assert_true(d < float(spec["distance"]) + 60.0, "%s près de %s (%.0f m)" % [shop.id, spec["near"], d])
	var superettes := map.shops.filter(func(s: IslandMap.Shop) -> bool: return s.kind == ShopModel.SUPERETTE)
	assert_true(superettes.size() >= 2, "au moins deux supérettes")
	var near_home := false
	for shop in map.shops:
		if shop.landmark == IslandWorld.SPAWN and shop.kind == ShopModel.SUPERETTE:
			near_home = true
	assert_true(near_home, "une supérette près de la planque")
	var stations := map.shops.filter(func(s: IslandMap.Shop) -> bool: return s.kind == ShopModel.STATION)
	assert_eq(stations.size(), 3, "trois stations-service (dont celle du volcan)")
	assert_true(ShopData.find(&"flamingo").can_be_robbed(), "on braque la station-service")


## J6 : une boutique dans chaque quartier où l'on vit (pas l'îlot ni la
## campagne), et celles qui ont un quartier imposé y sont.
func test_every_district_has_a_shop() -> void:
	var map := _map()
	var with_shop := {}
	for i in map.shops.size():
		var zone := map.zones[map.shops[i].zone_index - 1]
		with_shop[zone.id] = true
		var spec: Dictionary = (L.SHOPS + L.STORES)[i]
		if spec.has("zone"):
			assert_eq(zone.id, spec["zone"], "%s dans son quartier" % spec["id"])
	for zone in map.zones:
		if zone.id in [&"campagne", &"ilot"]:
			continue
		assert_true(with_shop.has(zone.id), "une boutique : %s" % zone.id)
	for id: StringName in [&"morue", &"caviar", &"dix_neuf", &"piste", &"volcan"]:
		var data := ShopData.find(id)
		assert_true(data.can_be_robbed(), "%s se braque" % id)
		assert_false(data.items.is_empty(), "%s vend quelque chose" % id)


func test_shops_stay_off_roads_and_buildings() -> void:
	var map := _map()
	var buildings := _building_grid(map)
	for shop in map.shops:
		var size := ShopModel.size_of(shop.kind)
		var store := ShopModel.has_store(shop.kind)
		var center_z := 0.0 if store else ShopModel.STAND_CENTER_Z
		var min_clearance := 2.5 if store else 1.8
		# Station-service : l'aire des pompes devant le magasin compte aussi.
		var court := ShopModel.FORECOURT if shop.kind == ShopModel.STATION else 0.0
		var xf := shop.transform()
		var bad_road := 0
		var bad_building := 0
		for i in 7:
			for j in 7:
				var local := Vector3((i / 6.0 - 0.5) * size.x, 0.0,
						center_z - court * 0.5 + (j / 6.0 - 0.5) * (size.z + court))
				var p := xf * local
				if map.road_clearance_at(p.x, p.z).x < min_clearance:
					bad_road += 1
				if _inside_building(buildings, p, 0.0):
					bad_building += 1
		assert_eq(bad_road, 0, "%s (%s) : pas sur la chaussée ni le trottoir" % [shop.id, shop.landmark])
		assert_eq(bad_building, 0, "%s (%s) : pas dans un immeuble" % [shop.id, shop.landmark])
		# La façade donne sur la rue : la chaussée est devant (-Z).
		var front := xf * Vector3(0.0, 0.0, -size.z * 0.5 - court - 4.0)
		var back := xf * Vector3(0.0, 0.0, size.z * 0.5 + 4.0)
		assert_true(map.road_clearance_at(front.x, front.z).x < map.road_clearance_at(back.x, back.z).x,
				"%s : la façade regarde la rue" % shop.id)


func test_counter_and_customers_are_reachable() -> void:
	var shops := _shops()
	await physics_frames(2)
	var space := shops.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	for site in shops.sites:
		var xf := site.global_transform
		var spot := xf * ShopModel.buy_spot(site.shop.kind)
		query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.95)
		assert_true(space.intersect_shape(query, 1).is_empty(), "%s : on tient debout au comptoir" % site.name)
		# On entre par la porte : rien entre le trottoir et le comptoir.
		var door := xf * ShopModel.door_outside(site.shop.kind)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(door.x, spot.y + 1.0, door.z), spot + Vector3.UP * 1.0, 1)
		assert_true(space.intersect_ray(ray).is_empty(), "%s : le comptoir est accessible depuis la rue" % site.name)
		for c: Dictionary in ShopModel.customer_points(site.shop.kind):
			var at: Vector3 = xf * (c["at"] as Vector3)
			query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
			assert_true(space.intersect_shape(query, 1).is_empty(), "%s : place de client libre en %s" % [site.name, c["at"]])


func test_heroine_buys_at_the_counter() -> void:
	GameState.new_game()
	var shops := _shops()
	var site := shops.sites[_first(&"stand")]
	var player := _player(site.global_transform * ShopModel.buy_spot(&"stand"))
	await physics_frames(3)
	assert_eq(Shops.counter_near(tree, player.global_position), site, "elle est au comptoir")
	assert_true(site.hint_text().begins_with("Acheter"), "invite d'achat")
	var opened: Array[Node3D] = []
	var on_open := func(s: Node3D) -> void: opened.append(s)
	EventBus.shop_opened.connect(on_open)
	player.open_shop(site)
	EventBus.shop_opened.disconnect(on_open)
	assert_eq(opened.size(), 1, "le menu s'ouvre")
	var item := site.data.items[0]
	GameState.health = 50.0
	assert_true(GameState.buy(item), "achat")
	assert_eq(GameState.money, GameState.START_MONEY - item.price, "payé")
	assert_eq(GameState.health, 50.0 + item.heal, "soignée")
	var clock := DayNight.clock
	DayNight.clock = 23.5
	assert_false(site.is_open(), "fermé la nuit")
	assert_true(site.hint_text().contains("fermé"), "l'invite le dit")
	DayNight.clock = clock
	GameState.new_game()


func test_shop_menu_buys_and_closes() -> void:
	GameState.new_game()
	var shops := _shops()
	var site := shops.sites[_first(&"superette")]
	var menu := ShopMenu.new()
	add_node(menu)
	var closed: Array[bool] = []
	var on_close := func(ate: bool) -> void: closed.append(ate)
	EventBus.shop_closed.connect(on_close)
	menu.open(site)
	assert_true(tree.paused, "le jeu est en pause pendant l'achat")
	menu._buy(0)
	assert_eq(GameState.money, GameState.START_MONEY - site.data.items[0].price, "payé")
	GameState.money = 0
	menu._buy(1)
	assert_eq(GameState.money, 0, "pas d'argent, pas d'achat")
	menu.close()
	EventBus.shop_closed.disconnect(on_close)
	assert_false(tree.paused, "le jeu reprend")
	assert_eq(closed, [true] as Array[bool], "elle a mangé")
	GameState.new_game()


func test_customers_leave_the_superette_by_the_door() -> void:
	var map := _map()
	var peds := Pedestrians.new()
	peds.map = map
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	var idx := -1
	for i in map.scenario_points.size():
		if map.scenario_points[i].indoor:
			idx = i
			break
	assert_true(idx >= 0, "il y a des clients dans les supérettes")
	if idx < 0:
		return
	var point := map.scenario_points[idx]
	assert_almost(map.shop_floor_at(point.position.x, point.position.z), point.position.y, 0.01, "le point est sur le plancher")
	var rng := RandomNumberGenerator.new()
	var ped := peds._take(map.zones[point.zone_index - 1], &"point")
	ped.reset(CharacterLook.random(&"moyen", rng), point.position, point.yaw)
	peds._point_user[idx] = ped
	ped.start_using(idx, 0.5)
	assert_almost(ped.global_position.y, point.position.y, 0.01, "debout sur le plancher, pas dans le sol")
	var went_out := false
	for i in 60 * 20:
		ped.step(1.0 / 60.0)
		if ped.state == Pedestrian.State.EXIT:
			# Sur le chemin de la porte : jamais à travers les murs latéraux ni le fond.
			var local := map.shops[point.shop].transform().affine_inverse() * ped.global_position
			assert_true(absf(local.x) < ShopModel.SUPERETTE_SIZE.x * 0.5 and local.z < ShopModel.SUPERETTE_SIZE.z * 0.5,
					"il reste dans le magasin jusqu'à la porte")
		if ped.state != Pedestrian.State.EXIT and ped.state != Pedestrian.State.USE:
			went_out = true
			break
	assert_true(went_out, "il ressort")
	assert_true(ped.global_position.distance_to(point.exit) < 1.0, "par la porte")
	assert_true(is_nan(map.shop_floor_at(ped.global_position.x, ped.global_position.z)), "dehors")


func test_car_knocks_the_heroine_down() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(10)
	var car := Vehicle.create(VehicleCatalog.load_all()[1])
	add_node(car)
	car.gravity_scale = 0.0
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 10.0))
	car.linear_velocity = Vector3(0, 0, -14.0)
	var hurt: Array[float] = []
	var on_hurt := func(amount: float, _cause: String) -> void: hurt.append(amount)
	EventBus.player_hurt.connect(on_hurt)
	var knocked := false
	for i in 90:
		await physics_frames(1)
		if player.is_down():
			knocked = true
			break
	EventBus.player_hurt.disconnect(on_hurt)
	print("      renversée à 50 km/h : -%.0f de vie, projetée à %.1f m" % [hurt[0] if hurt.size() > 0 else 0.0, Vector2(player.global_position.x, player.global_position.z).length()])
	assert_true(knocked, "elle est renversée")
	assert_eq(hurt.size(), 1, "un seul choc")
	assert_true(GameState.health < GameState.MAX_HEALTH and GameState.health > 0.0, "blessée, pas morte (50 km/h) : %.0f" % GameState.health)
	car.linear_velocity = Vector3.ZERO
	car.global_position = Vector3(0, 0.6, 40.0)
	for i in 60 * 5:
		await physics_frames(1)
		if not player.is_down():
			break
	assert_false(player.is_down(), "elle se relève")
	GameState.new_game()


func test_falling_from_high_hurts() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 1.5, 0))
	for i in 60:
		await physics_frames(1)
	assert_eq(GameState.health, GameState.MAX_HEALTH, "un petit saut ne fait rien")
	player.global_position = Vector3(0, 16.0, 0)
	player.velocity = Vector3.ZERO
	for i in 120:
		await physics_frames(1)
		if player.is_on_floor():
			break
	await physics_frames(2)
	print("      chute de 16 m : vie %.0f / 100" % GameState.health)
	assert_true(GameState.health < GameState.MAX_HEALTH, "une chute de 16 m fait mal : %.0f" % GameState.health)
	assert_true(GameState.health > 0.0, "mais ne tue pas")
	GameState.new_game()


func test_dying_wakes_her_up_at_home_poorer() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	var home := player.spawn_transform.origin
	player.global_position = Vector3(20, 0.1, 5)
	GameState.money = 200
	var died: Array[String] = []
	var on_died := func(cause: String) -> void: died.append(cause)
	EventBus.player_died.connect(on_died)
	player.hurt(500.0, "Test")
	EventBus.player_died.disconnect(on_died)
	assert_true(player.is_dead(), "morte")
	assert_eq(died, ["Test"] as Array[String], "le HUD est prévenu")
	for i in 60 * 6:
		await physics_frames(1)
		if not player.is_dead():
			break
	assert_false(player.is_dead(), "elle se réveille")
	assert_eq(GameState.money, 180, "10 % en moins")
	assert_eq(GameState.health, GameState.MAX_HEALTH, "vie pleine")
	assert_true(player.global_position.distance_to(home) < 1.0, "à la planque")
	GameState.new_game()


func test_run_over_passer_by_drops_cash() -> void:
	GameState.new_game()
	var map := _map()
	var pickups := Pickups.new()
	pickups.map = map
	add_node(pickups)
	var at: Vector3 = map.landmark(IslandWorld.SPAWN)["position"]
	EventBus.stimulus_emitted.emit(&"mort", at, 25.0, null)
	assert_eq(pickups.count(), 1, "des billets par terre")
	var amount := pickups.total()
	assert_between(amount, 2, 12, "le contenu de ses poches")
	var player := _player(at + Vector3(10, 0, 0))
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await physics_frames(2)
	assert_eq(pickups.count(), 1, "pas ramassés de loin")
	assert_true(player.get_tree().get_first_node_in_group(&"player") == player, "c'est elle qui ramasse")
	assert_false(player.get_tree().paused, "le jeu n'est pas en pause")
	# Sur les billets eux-mêmes : ils tombent jusqu'à 0,8 m du passant, au
	# hasard (posée à côté du passant, elle les ratait parfois de 20 cm).
	var base: Vector3 = pickups._items[0]["base"]
	assert_true(Vector2(base.x - at.x, base.z - at.z).length() < 1.2, "tombés près du passant")
	player.global_position = base + Vector3(0.3, 0.2, 0.2)
	for i in 10:
		await physics_frames(1)
		if pickups.count() == 0:
			break
	assert_eq(pickups.count(), 0, "ramassés en passant dessus")
	assert_eq(GameState.money, GameState.START_MONEY + amount, "dans la poche")
	GameState.new_game()


# --- Outils -----------------------------------------------------------------------

func _shops() -> Shops:
	var shops := Shops.new()
	shops.map = _map()
	add_node(shops)
	return shops


func _first(kind: StringName) -> int:
	var map := _map()
	for i in map.shops.size():
		if map.shops[i].kind == kind:
			return i
	return -1


func _player(at: Vector3) -> Player:
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = at
	add_node(player)
	return player


func _ground(center: Vector3) -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	ground.add_child(shape)
	add_node(ground)
	ground.global_position = center - Vector3(0, 0.5, 0)


const GRID := 64.0


func _building_grid(map: IslandMap) -> Dictionary:
	var grid := {}
	for b in map.buildings:
		var reach := Vector2(b.size.x, b.size.z).length() * 0.5
		var lo := Vector2i(floori((b.position.x - reach) / GRID), floori((b.position.z - reach) / GRID))
		var hi := Vector2i(floori((b.position.x + reach) / GRID), floori((b.position.z + reach) / GRID))
		for cz in range(lo.y, hi.y + 1):
			for cx in range(lo.x, hi.x + 1):
				var list: Array = grid.get(Vector2i(cx, cz), [])
				list.append(b)
				grid[Vector2i(cx, cz)] = list
	return grid


func _inside_building(grid: Dictionary, p: Vector3, margin: float) -> bool:
	var c := Vector2i(floori(p.x / GRID), floori(p.z / GRID))
	for b: IslandMap.Building in grid.get(c, []):
		var rel := Vector2(p.x - b.position.x, p.z - b.position.z)
		var axis_x := Vector2(cos(b.yaw), -sin(b.yaw))
		var axis_z := Vector2(sin(b.yaw), cos(b.yaw))
		if absf(rel.dot(axis_x)) < b.size.x * 0.5 - margin and absf(rel.dot(axis_z)) < b.size.z * 0.5 - margin:
			return true
	return false
