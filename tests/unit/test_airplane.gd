extends TestSuite
## Avion léger (J7) : garé, il repose sur ses trois roues et s'endort ; il
## roule et tourne au sol sans décoller tant qu'il est lent ; passé son
## décrochage, « Monter » le fait décoller ; en l'air, il garde son altitude
## (trim automatique) et vire en s'inclinant là où on pousse (un joystick) ou
## au manche (deux joysticks) ; trop lent, il décroche et pique du nez, puis
## repart ; en descendant près du sol, il arrondit et se pose, et freine
## joystick lâché ; posé trop fort, il s'abîme, beaucoup trop fort il casse ;
## au bord de la carte, les turbulences le font virer vers l'île.

const SeaTests := preload("res://tests/unit/test_sea.gd")
const GAVIOTA := "res://data/aircraft/gaviota.tres"


func cleanup() -> void:
	InputRouter.touch_move = Vector2.ZERO
	InputRouter.touch_tilt = Vector2.ZERO
	for action: StringName in [&"interact", &"fly_up", &"fly_down"]:
		Input.action_release(action)
	Settings.fly_scheme = Settings.FlyScheme.ONE_STICK
	super.cleanup()
	Sea.reset()


func _ground(size := 600.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, 1.0, size)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -0.5, 0.0)
	add_node(body)


## Un avion avec un pilote (un nœud vide) ; en vol si `speed` > 0 (m/s, cap −Z).
func _plane(at: Vector3, speed := 0.0, path := GAVIOTA) -> Airplane:
	var plane := Airplane.create_plane(load(path))
	plane.position = at
	add_node(plane)
	var pilot := Node.new()
	add_node(pilot)
	plane.set_driver(pilot)
	if speed > 0.0:
		plane.linear_velocity = Vector3(0.0, 0.0, -speed)
		plane.throttle = Airplane.CRUISE_POWER
		plane.forget_impacts()
	return plane


func _player(at: Vector3) -> Player:
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = at
	add_node(player)
	return player


func _heading(plane: Airplane) -> Vector3:
	var f := -plane.global_basis.z
	f.y = 0.0
	return f.normalized()


## Vitesse de croisière (m/s) : 70 % de la vitesse de pointe.
func _cruise(data: VehicleData) -> float:
	return data.top_speed_kmh / 3.6 * 0.7


func test_catalog_model_and_airfield() -> void:
	var planes := 0
	for path in VehicleCatalog.AIR_PATHS:
		var data := load(path) as VehicleData
		if not data.is_plane():
			continue
		planes += 1
		assert_true(data.is_aircraft() and not data.is_heli() and not data.is_boat(), "%s : un avion" % data.display_name)
		assert_true(VehicleCatalog.instantiate(data) is Airplane, "%s : un Airplane" % data.display_name)
		assert_true(data.stall_speed_kmh > 45.0 and data.stall_speed_kmh < data.top_speed_kmh * 0.5,
				"%s : décroche bien en dessous de sa vitesse de pointe" % data.display_name)
		var seat := TrafficCar.seat_position(data)
		assert_between(seat.y, data.ground_clearance - 0.3, data.ground_clearance + data.body_size.y,
				"%s : assise dans la cabine" % data.display_name)
		assert_true(path in VehicleCatalog.debug_paths(), "%s au menu de debug" % data.display_name)
	assert_eq(planes, 8, "huit avions")
	var flyable := 0
	for spec: Array in Docks.PLANES:
		if spec.size() > 4:
			flyable += 1
			assert_true(VehicleCatalog.aircraft(spec[4]) != null and VehicleCatalog.aircraft(spec[4]).is_plane(),
					"%s : un avion du catalogue" % spec[4])
	assert_eq(flyable, Docks.PLANES.size(), "tous les avions de l'aire se pilotent")


func test_parked_plane_rests_on_its_wheels_and_sleeps() -> void:
	_ground()
	var plane := Airplane.create_plane(load(GAVIOTA))
	plane.position = Vector3(0.0, 0.05, 0.0)
	add_node(plane)
	await physics_frames(150)
	assert_eq(plane.gear_contacts, 3, "sur ses trois roues")
	assert_true(plane.landed, "posé")
	assert_true(absf(plane.global_position.y) < 0.12, "à hauteur (%.2f m)" % plane.global_position.y)
	assert_true(plane.global_basis.y.y > 0.995, "à plat")
	assert_true(plane.sleeping, "garé : il dort")
	assert_eq(plane.hard_landings, 0, "posé sans casse")
	assert_almost(plane.health, 1.0, 0.001, "intact")


func test_taxis_turns_brakes_and_stays_down_when_slow() -> void:
	_ground()
	var plane := _plane(Vector3(0.0, 0.05, 0.0))
	await physics_frames(30)
	plane.auto_yaw = false
	plane.input_power = 0.5
	await physics_frames(180)
	assert_true(plane.speed > 3.0, "il roule (%.1f m/s)" % plane.speed)
	assert_true(plane.global_position.z < -3.0, "vers l'avant")
	assert_true(absf(plane.global_position.x) < 0.5, "tout droit")
	plane.input_yaw = 1.0
	var before := _heading(plane)
	await physics_frames(90)
	var turned := before.signed_angle_to(_heading(plane), Vector3.UP)
	assert_true(turned < -0.3, "la roulette le fait tourner à droite (%.2f rad)" % turned)
	assert_true(plane.landed, "toujours au sol")
	# Gaz coupés : il freine.
	plane.input_yaw = 0.0
	plane.input_power = 0.0
	await physics_frames(240)
	assert_true(plane.speed < 0.5, "arrêté (%.1f m/s)" % plane.speed)
	# Plein gaz en tirant, mais pas encore assez vite : il reste au sol.
	plane.input_power = 1.0
	plane.input_climb = 1.0
	await physics_frames(150)
	assert_true(plane.airspeed < plane.data.stall_speed_kmh / 3.6, "encore lent (%.1f m/s)" % plane.airspeed)
	assert_true(plane.landed and plane.global_position.y < 0.3, "il ne décolle pas")


func test_takes_off_past_stall_speed_and_climbs() -> void:
	_ground(3000.0)
	var plane := _plane(Vector3(0.0, 0.05, 1200.0))
	await physics_frames(30)
	plane.auto_yaw = true
	plane.input_move = Vector3.FORWARD
	plane.input_power = 1.0
	plane.input_climb = 1.0
	var liftoff := -1.0
	for i in 120:
		await physics_frames(10)
		if liftoff < 0.0 and not plane.landed and plane.global_position.y > 1.0:
			liftoff = plane.airspeed
		if plane.global_position.y > 40.0:
			break
	var v_stall := plane.data.stall_speed_kmh / 3.6
	assert_true(liftoff >= v_stall * 0.95, "il décolle passé son décrochage (%.1f m/s pour %.1f)" % [liftoff, v_stall])
	assert_true(plane.global_position.y > 40.0, "et monte (%.1f m)" % plane.global_position.y)
	assert_false(plane.stalled, "sans décrocher")
	assert_true(plane.global_basis.y.y > 0.85, "ailes à peu près à plat")
	assert_true(absf(plane.global_position.x) < 10.0, "dans l'axe")
	assert_true(plane.health > 0.99, "intact")


## Un joystick, poussé à fond : il décolle tout seul passé son décrochage et
## grimpe jusqu'à AUTO_CLIMB_TO m, sans « Monter ». Gaz réduits, il reste au sol.
func test_takes_off_by_itself_at_full_power() -> void:
	_ground(3000.0)
	var plane := _plane(Vector3(0.0, 0.05, 1200.0))
	await physics_frames(30)
	plane.auto_yaw = true
	plane.input_move = Vector3.FORWARD
	plane.input_power = 0.6
	await physics_frames(600)
	assert_true(plane.landed, "à mi-gaz, il roule sans décoller (%.0f km/h)" % (plane.airspeed * 3.6))
	plane.input_power = 1.0
	var liftoff := -1.0
	for i in 120:
		await physics_frames(10)
		if liftoff < 0.0 and not plane.landed and plane.global_position.y > 1.0:
			liftoff = plane.airspeed
		if plane.global_position.y > Airplane.AUTO_CLIMB_TO + 5.0:
			break
	var v_stall := plane.data.stall_speed_kmh / 3.6
	assert_true(liftoff >= v_stall, "il décolle passé son décrochage (%.1f m/s pour %.1f)" % [liftoff, v_stall])
	assert_true(plane.global_position.y > Airplane.AUTO_CLIMB_TO, "et grimpe (%.1f m)" % plane.global_position.y)
	assert_false(plane.stalled, "sans décrocher")
	await physics_frames(240)
	assert_false(plane.auto_takeoff, "puis la montée automatique s'arrête")
	assert_true(absf(plane.linear_velocity.y) < 2.0, "et il garde son altitude (%.1f m/s)" % plane.linear_velocity.y)


## Sur l'île : de sa place, chaque avionnette roule vers l'est ou l'ouest et
## décolle sans rien heurter (le bimoteur et un vigile barraient l'est).
func test_planes_take_off_from_their_spots() -> void:
	var map := IslandGenerator.new().generate()
	var builder := IslandBuilder.new(map)
	add_node(builder.root)
	await builder.build(tree)
	await physics_frames(2)
	# Ceux de l'aire du sud, puis le jet et le biplan au nord de la piste.
	var starts: Array[Dictionary] = []
	for spot: Dictionary in map.airfield["planes"]:
		starts.append({"position": spot["position"], "yaw": spot["yaw"], "plane": spot["plane"]})
	for spot: Dictionary in map.aircraft_spots:
		if Vector2(spot["position"].x + 1000.0, spot["position"].z + 990.0).length() < 80.0 and VehicleCatalog.aircraft(spot["file"]).is_plane():
			starts.append({"position": spot["position"], "yaw": spot["yaw"], "plane": spot["file"]})
	assert_eq(starts.size(), 6, "six avions à l'aérodrome")
	for spot in starts:
		for dir: Vector3 in [Vector3.LEFT, Vector3.RIGHT]:
			var plane := Airplane.create_plane(VehicleCatalog.aircraft(spot["plane"]))
			var at: Vector3 = spot["position"]
			plane.transform = PlaneModel.parked_transform(plane.data, at, spot["yaw"])
			add_node(plane)
			var pilot := Node.new()
			add_node(pilot)
			plane.set_driver(pilot)
			await physics_frames(30)
			plane.auto_yaw = true
			plane.input_move = dir
			plane.input_power = 1.0
			var height := 0.0
			for i in 50:
				await physics_frames(30)
				var p := plane.global_position
				height = p.y - map.height_at(p.x, p.z)
				if height > 15.0 or plane.is_wrecked():
					break
			var where := "%s vers l'%s" % [spot["plane"], "ouest" if dir.x < 0.0 else "est"]
			assert_true(height > 15.0, "%s : en l'air (%.1f m)" % [where, height])
			assert_true(plane.health > 0.99, "%s : sans choc (état %.2f)" % [where, plane.health])
			plane.queue_free()
			pilot.queue_free()
			await physics_frames(2)


func test_holds_altitude_and_turns_where_pushed() -> void:
	var plane := _plane(Vector3(0.0, 300.0, 0.0), _cruise(_plane_data()))
	plane.auto_yaw = true
	plane.input_move = Vector3.FORWARD
	await physics_frames(120)
	assert_true(absf(plane.global_position.y - 300.0) < 6.0, "trim : il garde son altitude (%.1f m)" % plane.global_position.y)
	assert_false(plane.stalled, "en croisière")
	# Joystick à droite : il s'incline et vire à droite.
	plane.input_move = Vector3.RIGHT
	var bank := 0.0
	for i in 30:
		await physics_frames(10)
		bank = maxf(bank, -plane.global_basis.x.y)
		if _heading(plane).dot(Vector3.RIGHT) > 0.97:
			break
	assert_true(_heading(plane).dot(Vector3.RIGHT) > 0.9, "il a viré à droite (%s)" % _heading(plane))
	assert_true(bank > 0.25, "en penchant à droite (%.2f)" % bank)
	assert_true(absf(plane.global_position.y - 300.0) < 25.0, "sans trop perdre d'altitude (%.1f m)" % plane.global_position.y)
	await physics_frames(120)
	assert_true(plane.global_basis.y.y > 0.95, "puis il se remet à plat")
	assert_true(_heading(plane).dot(Vector3.RIGHT) > 0.95, "et va tout droit")
	# Descendre : il descend et prend de la vitesse ; monter : il remonte.
	var speed := plane.speed
	plane.input_climb = -1.0
	await physics_frames(120)
	assert_true(plane.linear_velocity.y < -4.0, "il descend (%.1f m/s)" % plane.linear_velocity.y)
	assert_true(plane.speed > speed, "et accélère (%.1f → %.1f m/s)" % [speed, plane.speed])
	plane.input_climb = 1.0
	await physics_frames(180)
	assert_true(plane.linear_velocity.y > 3.0, "il remonte (%.1f m/s)" % plane.linear_velocity.y)


func test_two_sticks_roll_and_pitch() -> void:
	var plane := _plane(Vector3(0.0, 300.0, 0.0), _cruise(_plane_data()))
	plane.auto_yaw = false
	plane.input_roll = -1.0
	await physics_frames(150)
	assert_true(_heading(plane).dot(Vector3.LEFT) > 0.3, "manche à gauche : il vire à gauche (%s)" % _heading(plane))
	assert_true(plane.global_basis.x.y > 0.3, "en penchant à gauche")
	plane.input_roll = 0.0
	plane.input_climb = 1.0
	await physics_frames(120)
	assert_true(plane.linear_velocity.y > 3.0, "manche tiré : il monte")
	assert_true((-plane.global_basis.z).y > 0.1, "nez levé")
	plane.input_climb = 0.0
	plane.input_power = -1.0
	var speed := plane.speed
	await physics_frames(120)
	assert_true(plane.speed < speed, "gaz réduits : il ralentit (%.1f → %.1f m/s)" % [speed, plane.speed])


func test_stalls_when_too_slow_then_recovers_in_a_dive() -> void:
	var plane := _plane(Vector3(0.0, 400.0, 0.0), 12.0)
	plane.auto_yaw = false
	plane.input_power = -1.0
	plane.input_climb = 1.0
	await physics_frames(30)
	assert_true(plane.stalled, "trop lent : il décroche")
	await physics_frames(60)
	assert_true((-plane.global_basis.z).y < -0.15, "le nez tombe (%.2f)" % (-plane.global_basis.z).y)
	assert_true(plane.linear_velocity.y < -5.0, "il tombe (%.1f m/s)" % plane.linear_velocity.y)
	plane.input_power = 1.0
	plane.input_climb = 0.0
	for i in 60:
		await physics_frames(10)
		if not plane.stalled and plane.linear_velocity.y > -1.0:
			break
	assert_false(plane.stalled, "la vitesse revient : il vole")
	assert_true(plane.global_position.y > 200.0, "sans s'écraser (%.0f m)" % plane.global_position.y)


func test_flares_lands_and_brakes() -> void:
	_ground(3000.0)
	var plane := _plane(Vector3(0.0, 40.0, 1200.0), 40.0)
	plane.auto_yaw = true
	plane.input_move = Vector3.FORWARD
	plane.input_power = 0.0
	plane.input_climb = -1.0
	var touchdown := Vector3.INF
	for i in 120:
		await physics_frames(10)
		if plane.landed:
			touchdown = plane.global_position
			break
	assert_true(touchdown != Vector3.INF, "il touche le sol")
	assert_eq(plane.hard_landings, 0, "en douceur (arrondi)")
	assert_false(plane.is_wrecked(), "entier")
	assert_true(plane.throttle < 0.1, "gaz coupés tout seuls")
	# Joystick lâché : il freine jusqu'à l'arrêt.
	plane.input_move = Vector3.ZERO
	plane.input_climb = 0.0
	for i in 120:
		await physics_frames(10)
		if plane.speed < 0.5:
			break
	assert_true(plane.speed < 0.5, "arrêté (%.1f m/s)" % plane.speed)
	assert_true(plane.landed and plane.gear_contacts == 3, "sur ses roues")
	var roll := Vector2(plane.global_position.x - touchdown.x, plane.global_position.z - touchdown.z).length()
	assert_true(roll < 400.0, "sur une longueur de piste (%.0f m)" % roll)
	assert_true(plane.health > 0.9, "presque intact (%.2f)" % plane.health)


func test_hard_landing_hurts_and_a_crash_wrecks() -> void:
	_ground()
	# Lâché de 2,5 m sans vitesse (l'aile ne porte pas) : touche à 7 m/s.
	var hard := Airplane.create_plane(load(GAVIOTA))
	hard.position = Vector3(-20.0, 2.5, 0.0)
	add_node(hard)
	await physics_frames(90)
	assert_eq(hard.hard_landings, 1, "atterrissage dur")
	assert_true(hard.health < 1.0 and not hard.is_wrecked(), "abîmé, pas cassé (%.2f)" % hard.health)
	# De 7 m : touche à 11 m/s, c'est un crash.
	GameState.heal(GameState.MAX_HEALTH)
	var player := _player(Vector3(20.0, 1.0, 20.0))
	var crash := Airplane.create_plane(load(GAVIOTA))
	crash.position = Vector3(20.0, 7.0, 0.0)
	add_node(crash)
	await physics_frames(2)
	player.enter_vehicle(crash)
	crash.input_power = -1.0
	for i in 20:
		await physics_frames(10)
		if player.vehicle == null:
			break
	assert_true(crash.is_wrecked(), "une épave")
	assert_true(player.vehicle == null, "la pilote est éjectée")
	assert_true(GameState.health < GameState.MAX_HEALTH, "et blessée")
	GameState.heal(GameState.MAX_HEALTH)


func test_player_flies_with_one_or_two_sticks() -> void:
	_ground()
	var player := _player(Vector3(0.0, 1.0, 10.0))
	var plane := Airplane.create_plane(load(GAVIOTA))
	plane.position = Vector3(0.0, 0.05, 0.0)
	add_node(plane)
	await physics_frames(2)
	player.enter_vehicle(plane)
	assert_true(player.camera_rig.camera.far > 5000.0, "vue lointaine")
	player.camera_rig.yaw = PI * 0.5
	InputRouter.touch_move = Vector2(0.0, -1.0)
	Input.action_press(&"fly_up")
	await physics_frames(2)
	assert_true(plane.input_move.distance_to(Vector3(-1.0, 0.0, 0.0)) < 0.05, "devant la caméra (%s)" % plane.input_move)
	assert_almost(plane.input_power, 1.0, 0.01, "poussé à fond : plein gaz")
	assert_almost(plane.input_climb, 1.0, 0.01, "« Monter »")
	assert_true(plane.auto_yaw, "il se tourne tout seul")
	Input.action_release(&"fly_up")
	InputRouter.touch_move = Vector2.ZERO
	await physics_frames(2)
	assert_almost(plane.input_power, 0.0, 0.01, "lâché : freins au sol, croisière en l'air")
	Settings.fly_scheme = Settings.FlyScheme.TWO_STICKS
	InputRouter.touch_move = Vector2(0.4, -1.0)
	InputRouter.touch_tilt = Vector2(-0.5, 0.8)
	await physics_frames(2)
	assert_false(plane.auto_yaw, "deux joysticks : à la main")
	assert_true(plane.input_power > 0.9, "gauche vers le haut : plein gaz (%.2f)" % plane.input_power)
	assert_almost(plane.input_yaw, 0.4, 0.05, "gauche de côté : palonnier (%.2f)" % plane.input_yaw)
	assert_almost(plane.input_roll, -0.5, 0.05, "droit de côté : il s'incline")
	assert_almost(plane.input_climb, 0.8, 0.05, "droit tiré : il monte")
	assert_eq(plane.input_move, Vector3.ZERO, "pas de direction visée")


func test_jumping_out_in_flight() -> void:
	_ground()
	var player := _player(Vector3(0.0, 1.0, 10.0))
	var plane := Airplane.create_plane(load(GAVIOTA))
	plane.position = Vector3(0.0, 60.0, 0.0)
	add_node(plane)
	await physics_frames(2)
	player.enter_vehicle(plane)
	plane.linear_velocity = Vector3(0.0, 0.0, -40.0)
	plane.forget_impacts()
	await physics_frames(10)
	player.exit_vehicle()
	assert_true(player.vehicle == null, "elle saute")
	assert_true(player.global_position.y > 50.0, "à côté de la porte, en l'air (%.1f m)" % player.global_position.y)


func test_turbulence_turns_it_back_to_the_island() -> void:
	# L'île : une grille de 200 m autour de l'origine ; l'avion à 900 m à l'est,
	# en plein dans les turbulences, cap vers le large (+X).
	Sea.setup(SeaTests._flat_map(-10.0))
	var plane := _plane(Vector3(900.0, 200.0, 0.0), _cruise(_plane_data()))
	plane.transform.basis = Basis(Vector3.UP, -PI * 0.5)
	plane.linear_velocity = Vector3(_cruise(_plane_data()), 0.0, 0.0)
	plane.forget_impacts()
	plane.auto_yaw = true
	plane.input_move = Vector3.RIGHT
	await physics_frames(30)
	assert_true(plane.turbulence > 0.9, "en plein dedans (%.2f)" % plane.turbulence)
	for i in 60:
		await physics_frames(10)
		if _heading(plane).x < -0.5:
			break
	assert_true(_heading(plane).x < -0.5, "il fait demi-tour vers l'île (%s)" % _heading(plane))
	assert_false(plane.is_wrecked(), "secoué mais entier")
	assert_true(plane.global_position.y > 120.0, "toujours en l'air (%.0f m)" % plane.global_position.y)
	# Sur l'île : plus rien.
	var calm := _plane(Vector3(0.0, 200.0, 0.0), _cruise(_plane_data()))
	await physics_frames(30)
	assert_eq(calm.turbulence, 0.0, "au-dessus de l'île, calme")


func _plane_data() -> VehicleData:
	return load(GAVIOTA)
