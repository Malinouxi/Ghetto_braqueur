extends TestSuite
## Bateaux (J7) : ils flottent à leur ligne de flottaison sur la houle,
## l'hélice les pousse (pas à terre), la barre les fait tourner et gîter ; le
## jet-ski fait des figures ; retourné, il jette son pilote à l'eau et se
## redresse ; une épave coule ; on monte à bord depuis l'eau, on descend sur
## un ponton ou à l'eau ; sans pilote, un bateau mouille.

const SeaTests := preload("res://tests/unit/test_sea.gd")
const JETSKI := "res://data/boats/delfin_900.tres"
const CIGARETTE := "res://data/boats/cigarro_veloz.tres"


func cleanup() -> void:
	InputRouter.touch_move = Vector2.ZERO
	for action: StringName in [&"interact", &"jump", &"sprint", &"steer_right"]:
		Input.action_release(action)
	super.cleanup()
	Sea.reset()


## Mer plate au fond à `bottom` (houle du large si `rough`), un ponton bas
## (dessus à 0,6 m, x de -3 à 0, z de 24 à 36) et un quai sec (x > 60).
func _sea(bottom := -10.0, rough := false) -> void:
	var map := SeaTests._flat_map(bottom)
	if rough:
		map.coast.fill(-1000.0)
	Sea.setup(map)
	add_node(Sea.new())
	_box(Vector3(400.0, 1.0, 400.0), Vector3(0.0, bottom - 0.5, 0.0))
	_box(Vector3(3.0, 0.4, 12.0), Vector3(-1.5, 0.4, 30.0))
	_box(Vector3(40.0, 4.0 - bottom, 40.0), Vector3(80.0, (4.0 + bottom) * 0.5, 0.0))


func _box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_node(body)


func _boat(path: String, at: Vector3, yaw := 0.0) -> Boat:
	var boat := Boat.create_boat(load(path))
	boat.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_node(boat)
	return boat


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


func test_catalog_keeps_boats_apart() -> void:
	var boats := VehicleCatalog.load_boats()
	assert_eq(boats.size(), VehicleCatalog.BOAT_PATHS.size(), "tous les bateaux se chargent")
	var styles := {}
	for data in boats:
		assert_true(data.is_boat(), "%s est un bateau" % data.display_name)
		assert_true(data.is_open(), "%s : on voit le pilote" % data.display_name)
		assert_true(data.ground_clearance < 0.0, "%s : la coque trempe" % data.display_name)
		assert_true(VehicleModel.open_seat(data).y > BoatModel.deck(data) - 0.5, "%s : siège à bord" % data.display_name)
		assert_true(VehicleCatalog.instantiate(data) is Boat, "%s : un Boat" % data.display_name)
		styles[data.body_style] = true
	assert_eq(styles.size(), VehicleData.BOAT_STYLES.size(), "un bateau de chaque genre")
	assert_true((load(JETSKI) as VehicleData).straddled(), "à califourchon sur le jet-ski")
	for data in VehicleCatalog.load_all():
		assert_false(data.is_boat(), "%s roule" % data.display_name)
	assert_false(VehicleCatalog.instantiate(VehicleCatalog.load_all()[0]) is Boat, "une voiture reste une voiture")


func test_boats_float_at_their_waterline_then_moor() -> void:
	_sea()
	var boats: Array[Boat] = []
	var x := -60.0
	for data in VehicleCatalog.load_boats():
		var b := Boat.create_boat(data)
		b.transform = Transform3D(Basis.IDENTITY, Vector3(x, 1.0, -40.0))
		add_node(b)
		boats.append(b)
		x += 25.0
	await physics_frames(150)
	for b in boats:
		var p := b.global_position
		assert_true(absf(p.y - Sea.height_at(p.x, p.z)) < 0.2, "%s : à sa flottaison (%.2f)" % [b.data.display_name, p.y])
		assert_true(b.global_basis.y.dot(Vector3.UP) > 0.97, "%s : droit" % b.data.display_name)
		assert_true(b.afloat(), "%s : à flot" % b.data.display_name)
	await physics_frames(120)
	for b in boats:
		assert_true(b.moored, "%s : sans pilote, il mouille" % b.data.display_name)
		assert_true(absf(b.global_position.y - Sea.height_at(b.global_position.x, b.global_position.z)) < 0.05,
				"%s : au mouillage, sur la houle" % b.data.display_name)


func test_cigarette_speeds_turns_banks_and_backs_up() -> void:
	_sea()
	var boat := _boat(CIGARETTE, Vector3(-150.0, 0.0, 150.0))
	var skipper := Node.new()
	add_node(skipper)
	await physics_frames(30)
	boat.set_driver(skipper)
	boat.input_throttle = 1.0
	await physics_frames(360)
	var top := boat.data.top_speed_kmh / 3.6
	assert_true(boat.speed > top * 0.65, "pleins gaz : %.1f m/s sur %.1f" % [boat.speed, top])
	assert_true(boat.global_position.z < 100.0, "il file devant lui (z %.1f)" % boat.global_position.z)
	assert_true(absf(boat.global_position.x + 150.0) < 4.0, "tout droit (x %.1f)" % boat.global_position.x)
	assert_true(boat.global_basis.y.dot(Vector3.UP) > 0.9, "il tient debout")
	# À droite toute : il tourne à droite et gîte vers l'intérieur.
	boat.input_steer = 1.0
	await physics_frames(45)
	assert_true(boat.angular_velocity.y < -0.4, "il tourne à droite (%.2f rad/s)" % boat.angular_velocity.y)
	assert_true(boat.global_basis.x.y < -0.05, "il gîte à droite (%.2f)" % boat.global_basis.x.y)
	assert_true(boat.speed > top * 0.4, "sans trop freiner dans le virage (%.1f)" % boat.speed)
	# Plus de gaz : il ralentit ; au frein, il recule.
	boat.input_steer = 0.0
	boat.input_throttle = 0.0
	var before := boat.speed
	await physics_frames(90)
	assert_true(boat.speed < before * 0.8, "sans gaz, il ralentit (%.1f → %.1f)" % [before, boat.speed])
	boat.input_brake = 1.0
	await physics_frames(420)
	assert_true(boat.speed < -1.0, "au frein, il recule (%.1f)" % boat.speed)


func test_no_thrust_on_land() -> void:
	_sea()
	var boat := _boat(CIGARETTE, Vector3(80.0, 5.0, 0.0))
	var skipper := Node.new()
	add_node(skipper)
	await physics_frames(60)
	boat.set_driver(skipper)
	boat.input_throttle = 1.0
	var start := boat.global_position
	await physics_frames(120)
	assert_false(boat.afloat(), "à terre")
	assert_true(boat.global_position.distance_to(start) < 1.0, "l'hélice brasse l'air (%.2f m)" % boat.global_position.distance_to(start))


func test_jetski_roll_is_a_trick() -> void:
	GameState.new_game()
	_sea()
	var player := _player(Vector3(20.0, 1.0, -40.0))
	var ski := _boat(JETSKI, Vector3(0.0, 0.0, -40.0))
	await physics_frames(20)
	player.enter_vehicle(ski)
	var money := GameState.money
	ski.global_position = Vector3(0.0, 22.0, -40.0)
	ski.linear_velocity = Vector3(0.0, 4.0, -8.0)
	ski.angular_velocity = Vector3.ZERO
	await physics_frames(2)
	# Barre à droite jusqu'à un tour complet, puis on lâche : il se remet à plat.
	Input.action_press(&"steer_right")
	var spun := false
	for i in 200:
		await physics_frames(1)
		if not spun and absf(ski._air_roll) > TAU * 0.92:
			spun = true
			Input.action_release(&"steer_right")
		if ski.afloat():
			break
	Input.action_release(&"steer_right")
	assert_true(spun, "un tour en l'air")
	await physics_frames(5)
	assert_eq(ski.tricks_done, 1, "tonneau compté")
	assert_eq(GameState.money, money + Boat.TRICK_REWARD, "prime du tonneau")
	assert_eq(player.vehicle, ski, "toujours dessus")
	GameState.new_game()


func test_capsized_jetski_drops_its_rider_and_rights_itself() -> void:
	_sea()
	var player := _player(Vector3(20.0, 1.0, -40.0))
	var ski := _boat(JETSKI, Vector3(0.0, 0.0, -40.0))
	await physics_frames(20)
	player.enter_vehicle(ski)
	ski.global_transform = Transform3D(Basis(Vector3.FORWARD, PI), Vector3(0.0, 0.3, -40.0))
	ski.linear_velocity = Vector3.ZERO
	ski.angular_velocity = Vector3.ZERO
	await physics_frames(60)
	assert_true(player.vehicle == null, "retourné : elle tombe à l'eau")
	await physics_frames(5)
	assert_true(player.is_swimming(), "elle nage")
	await physics_frames(150)
	assert_true(ski.global_basis.y.dot(Vector3.UP) > 0.8, "le jet-ski se redresse")


func test_wrecked_boat_sinks_and_the_skipper_swims() -> void:
	_sea(-12.0)
	var player := _player(Vector3(20.0, 1.0, -40.0))
	var boat := _boat(CIGARETTE, Vector3(0.0, 0.0, -40.0))
	await physics_frames(30)
	player.enter_vehicle(boat)
	boat.damage(1.0)
	assert_true(boat.is_wrecked(), "épave")
	var out := false
	for i in 30:
		await physics_frames(30)
		if player.vehicle == null:
			out = true
			break
	assert_true(out, "le pont sous l'eau : elle saute")
	await physics_frames(5)
	assert_true(player.is_swimming(), "à la nage")
	for i in 20:
		await physics_frames(30)
		if boat.global_position.y < -6.0:
			break
	assert_true(boat.global_position.y < -6.0, "il coule (%.1f)" % boat.global_position.y)


func test_board_from_the_water_and_step_off_on_a_pontoon() -> void:
	_sea()
	var boat := _boat(CIGARETTE, Vector3(-5.2, 0.0, 30.0))
	var player := _player(Vector3(-8.2, -0.5, 30.0))
	await physics_frames(20)
	assert_true(player.is_swimming(), "elle nage le long du bateau")
	assert_eq(player.boat_near(), boat, "à portée")
	await _tap(&"interact")
	assert_eq(player.vehicle, boat, "à bord depuis l'eau")
	assert_false(player.is_swimming(), "plus à la nage")
	assert_false(boat.moored, "il largue les amarres")
	await physics_frames(20)
	# Le ponton est à tribord (x de -3 à 0) : elle descend dessus, au sec.
	player.exit_vehicle()
	await physics_frames(5)
	assert_false(player.is_swimming(), "sur le ponton, pas à l'eau")
	assert_true(player.global_position.x > -3.2 and player.global_position.y > 0.4,
			"sur le ponton (%s)" % player.global_position)


func test_step_off_at_sea_means_swimming() -> void:
	_sea()
	var boat := _boat(CIGARETTE, Vector3(-40.0, 0.0, -40.0))
	var player := _player(Vector3(-30.0, 1.0, -40.0))
	await physics_frames(20)
	player.enter_vehicle(boat)
	await physics_frames(10)
	player.exit_vehicle()
	await physics_frames(3)
	assert_true(player.is_swimming(), "au large : à l'eau")
	assert_true(player.global_position.distance_to(boat.global_position) < 4.0, "à côté du bateau")


func test_waves_toss_a_fast_boat() -> void:
	_sea(-30.0, true)
	var boat := _boat(CIGARETTE, Vector3(150.0, 0.0, -150.0), PI * 0.75)
	var skipper := Node.new()
	add_node(skipper)
	await physics_frames(20)
	boat.set_driver(skipper)
	boat.input_throttle = 1.0
	var airborne := 0
	var lowest := 1.0
	for i in 600:
		await physics_frames(1)
		if not boat.afloat():
			airborne += 1
		lowest = minf(lowest, boat.global_basis.y.dot(Vector3.UP))
	assert_true(airborne > 5, "il décolle sur les crêtes (%d images en l'air)" % airborne)
	assert_true(lowest > 0.5, "sans chavirer (%.2f)" % lowest)
