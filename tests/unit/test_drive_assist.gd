extends TestSuite
## Conduite assistée de l'héroïne (Vehicle.assisted) : direction dosée,
## dérapages entretenus, freinage en virage, bosses gaz tenus.

const SEDAN := "res://data/vehicles/sedanita.tres"
const SPORT := "res://data/vehicles/vendetta_turbo.tres"
const WAGON := "res://data/vehicles/grosso_familia.tres"
const FIRE := "res://data/vehicles/bomba_furiosa.tres"
const QUAD := "res://data/vehicles/toro_350.tres"
const MOTO := "res://data/vehicles/rayo_250.tres"
const ALL := [SEDAN, SPORT, WAGON, FIRE, QUAD, MOTO, "res://data/vehicles/furgon.tres",
	"res://data/vehicles/kombi_paz.tres", "res://data/vehicles/mulo_4x4.tres", "res://data/vehicles/betonniere.tres"]


func test_half_stick_is_a_gentler_turn() -> void:
	for path: String in [SEDAN, SPORT, WAGON]:
		var rates := []
		for steer: float in [0.3, 0.6, 1.0]:
			var v := await _launch(path, 100.0)
			v.input_throttle = 0.4
			v.input_steer = steer
			await physics_frames(75)
			rates.append(absf(v.angular_velocity.y))
			assert_true(v.skid_amount < 0.4, "%s ne glisse pas à fond de volant" % v.data.display_name)
			cleanup()
		assert_true(rates[0] < rates[2] * 0.45, "%s : un peu de joystick, un peu de virage" % path)
		assert_between(rates[1], rates[2] * 0.35, rates[2] * 0.8, "%s : à mi-course, entre les deux" % path)


func test_steering_stays_firm_and_never_rolls_over() -> void:
	for path: String in ALL:
		var v := await _launch(path, 70.0)
		v.input_throttle = 0.5
		var lowest := 1.0
		# Slalom brutal : à fond d'un côté puis de l'autre.
		for i in 240:
			v.input_steer = 1.0 if i % 80 < 40 else -1.0
			await tree.physics_frame
			lowest = minf(lowest, v.global_basis.y.y)
		assert_true(lowest > 0.85, "%s : pas de tonneau en slalom (%.2f)" % [v.data.display_name, lowest])
		assert_true(absf(v.slip_angle()) < deg_to_rad(15.0), "%s : pas de tête-à-queue" % v.data.display_name)
		cleanup()


func test_released_wheel_straightens_at_once() -> void:
	var v := await _launch(SEDAN, 90.0)
	v.input_steer = 1.0
	await physics_frames(45)
	v.input_steer = 0.0
	await physics_frames(20)
	assert_true(absf(v.angular_velocity.y) < 0.06, "droite en un tiers de seconde")


func test_handbrake_drift_holds_its_angle_then_recovers() -> void:
	for path: String in ALL:
		var v := await _launch(path, 80.0)
		await _start_drift(v, 1.0)
		assert_eq(v.drift_side, 1.0, "%s dérape à droite" % v.data.display_name)
		var turned := 0.0
		var widest := 0.0
		var last := v.linear_velocity
		for i in 90:
			await tree.physics_frame
			turned -= last.signed_angle_to(v.linear_velocity, Vector3.UP)
			last = v.linear_velocity
			widest = maxf(widest, v.slip_angle())
		assert_between(v.slip_angle(), Vehicle.DRIFT_MIN_ANGLE, v.widest_drift() + 0.12, "%s : angle tenu" % v.data.display_name)
		assert_true(widest < v.widest_drift() + 0.15, "%s : jamais en toupie" % v.data.display_name)
		assert_true(turned > deg_to_rad(20.0), "%s : la trajectoire tourne (%d°)" % [v.data.display_name, rad_to_deg(turned)])
		assert_between(v.linear_velocity.length() * 3.6, 45.0, 90.0, "%s garde sa vitesse" % v.data.display_name)
		v.input_steer = 0.0
		await physics_frames(45)
		assert_eq(v.drift_side, 0.0, "volant droit : fini")
		assert_true(absf(v.slip_angle()) < deg_to_rad(6.0), "%s se redresse" % v.data.display_name)
		cleanup()


func test_drift_lasts_at_city_speed() -> void:
	for path: String in ALL:
		var v := await _launch(path, 50.0)
		await _start_drift(v, 1.0)
		await physics_frames(150)
		assert_eq(v.drift_side, 1.0, "%s dérape encore après 2,5 s" % v.data.display_name)
		assert_between(v.linear_velocity.length() * 3.6, 30.0, 60.0, "%s : allure de ville" % v.data.display_name)
		cleanup()


func test_stick_opens_and_closes_the_drift() -> void:
	var v := await _launch(SPORT, 80.0)
	await _start_drift(v, 1.0)
	await physics_frames(40)
	var wide := v.slip_angle()
	v.input_steer = -0.3
	await physics_frames(40)
	assert_eq(v.drift_side, 1.0, "léger contre-braquage : elle dérape encore")
	assert_true(v.slip_angle() < wide * 0.6, "mais se referme")
	v.input_throttle = 0.0
	await physics_frames(2)
	assert_eq(v.drift_side, 0.0, "gaz lâchés : fini")


func test_drift_left_and_truck_drifts_less() -> void:
	var v := await _launch(SPORT, 80.0)
	await _start_drift(v, -1.0)
	assert_true(v.slip_angle() < -Vehicle.DRIFT_MIN_ANGLE, "à gauche aussi")
	var truck := Vehicle.create(load(FIRE))
	assert_true(truck.widest_drift() < v.widest_drift() * 0.6, "un camion s'ouvre moins")
	truck.free()


func test_straight_handbrake_just_brakes() -> void:
	var v := await _launch(SEDAN, 80.0)
	v.input_handbrake = true
	await physics_frames(60)
	assert_eq(v.drift_side, 0.0)
	assert_true(absf(v.slip_angle()) < deg_to_rad(4.0), "tout droit")
	assert_true(v.get_speed_kmh() < 70.0, "elle ralentit")


func test_braking_keeps_steering() -> void:
	var v := await _launch(SEDAN, 90.0)
	var start := -v.global_basis.z
	v.input_steer = 1.0
	v.input_brake = 1.0
	await physics_frames(60)
	assert_true(rad_to_deg(start.angle_to(-v.global_basis.z)) > 22.0, "elle tourne en freinant")
	assert_true(v.get_speed_kmh() < 80.0, "et ralentit")
	assert_true(absf(v.slip_angle()) < deg_to_rad(8.0), "sans partir en glisse")


func test_bump_at_full_throttle_keeps_the_nose_up() -> void:
	for path: String in ALL:
		var v := await _launch(path, 80.0)
		v.linear_velocity.y = 6.0
		v.input_throttle = 1.0
		var lowest := 1.0
		for i in 140:
			await tree.physics_frame
			lowest = minf(lowest, v.global_basis.y.y)
		assert_true(lowest > 0.9, "%s reste à plat (%.2f)" % [v.data.display_name, lowest])
		cleanup()


func test_pressing_again_in_the_air_still_pitches() -> void:
	var v := await _launch(SEDAN, 80.0)
	v.input_throttle = 1.0
	v.linear_velocity.y = 12.0
	await physics_frames(15)
	v.input_throttle = 0.0
	await physics_frames(3)
	v.input_throttle = 1.0
	await physics_frames(60)
	assert_true(-v.global_basis.z.y < -0.3, "gaz rappuyés : elle pique du nez, exprès")


func test_only_the_heroine_gets_it_and_the_setting_cuts_it() -> void:
	GameState.new_game()
	_ground()
	var v := Vehicle.create(load(SEDAN))
	add_node(v)
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = Vector3(2.0, 0.2, 0)
	add_node(player)
	await physics_frames(10)
	assert_false(v.assisted, "sans conducteur : non")
	player.enter_vehicle(v)
	await physics_frames(3)
	assert_true(v.assisted, "au volant : oui")
	Settings.drive_assist = false
	await physics_frames(3)
	assert_false(v.assisted, "réglage sur Non")
	assert_almost(v.look_lead(), 0.0)
	Settings.drive_assist = true
	await physics_frames(3)
	v.set_driver(null)
	assert_false(v.assisted, "un autre conducteur n'en hérite pas")
	GameState.new_game()


# --- Outils -------------------------------------------------------------------

func _ground() -> void:
	var body := StaticBody3D.new()
	body.set_meta(Surfaces.META_KEY, Surfaces.Type.ASPHALT)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 2, 4000)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_node(body)


## Un véhicule assisté, lancé tout droit à `kmh`.
func _launch(path: String, kmh: float) -> Vehicle:
	_ground()
	var v := Vehicle.create(load(path))
	add_node(v)
	var driver := Node.new()
	add_node(driver)
	v.set_driver(driver)
	v.assisted = true
	await physics_frames(30)
	v.linear_velocity = Vector3(0, 0, -kmh / 3.6)
	v.forget_impacts()
	await physics_frames(5)
	return v


func _start_drift(v: Vehicle, side: float) -> void:
	v.input_steer = side
	v.input_throttle = 1.0
	v.input_handbrake = true
	await physics_frames(36)
	v.input_handbrake = false
