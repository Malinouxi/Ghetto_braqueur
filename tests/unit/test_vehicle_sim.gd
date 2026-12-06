extends TestSuite
## Tests de conduite simulée : vraie physique Jolt, 60 images par seconde.
## Ils vérifient le comportement et affichent les performances mesurées
## (utile pour régler les véhicules sans téléphone).

const WAGON := "res://data/vehicles/grosso_familia.tres"
const SEDAN := "res://data/vehicles/sedanita.tres"
const SPORT := "res://data/vehicles/vendetta_turbo.tres"
const OFFROAD := "res://data/vehicles/mulo_4x4.tres"


func test_vehicle_settles_on_its_wheels() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var v := _spawn(SEDAN)
	await physics_frames(120)
	assert_eq(v.grounded_wheels, 4, "4 roues au sol")
	assert_true(v.global_basis.y.dot(Vector3.UP) > 0.99, "à plat")
	assert_between(v.global_position.y, -0.2, 0.1, "hauteur de caisse")
	assert_true(v.linear_velocity.length() < 0.1, "immobile")


func test_every_vehicle_accelerates_within_its_class() -> void:
	for path in [WAGON, SEDAN, SPORT, OFFROAD]:
		_ground(Surfaces.Type.ASPHALT)
		var v := _spawn(path)
		var run: Dictionary = await _accelerate(v, 15.0)
		print("      %s : 0-100 en %.1f s, %d km/h après 15 s" % [v.data.display_name, run["t100"], run["kmh"]])
		assert_between(run["t100"], 2.5, 14.0, "0-100 de %s" % v.data.display_name)
		assert_true(run["kmh"] <= v.data.top_speed_kmh * 1.05, "vitesse max de %s" % v.data.display_name)
		assert_true(v.global_basis.y.dot(Vector3.UP) > 0.95, "%s reste à plat" % v.data.display_name)
		cleanup()


func test_sports_car_beats_sedan_on_asphalt() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var sedan: Dictionary = await _accelerate(_spawn(SEDAN), 10.0)
	cleanup()
	_ground(Surfaces.Type.ASPHALT)
	var sport: Dictionary = await _accelerate(_spawn(SPORT), 10.0)
	assert_true(sport["t100"] < sedan["t100"], "0-100 plus court")
	assert_true(sport["kmh"] > sedan["kmh"], "plus rapide après 10 s")


func test_sand_ruins_the_sports_car() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var road: Dictionary = await _accelerate(_spawn(SPORT), 8.0)
	cleanup()
	_ground(Surfaces.Type.SAND)
	var sand: Dictionary = await _accelerate(_spawn(SPORT), 8.0)
	print("      Vendetta Turbo après 8 s : %d km/h sur asphalte, %d km/h sur sable" % [road["kmh"], sand["kmh"]])
	assert_true(sand["kmh"] < road["kmh"] * 0.8)


func test_offroad_beats_sports_car_in_mud() -> void:
	_ground(Surfaces.Type.MUD)
	var sport: Dictionary = await _accelerate(_spawn(SPORT), 8.0)
	cleanup()
	_ground(Surfaces.Type.MUD)
	var jeep: Dictionary = await _accelerate(_spawn(OFFROAD), 8.0)
	print("      Dans la boue après 8 s : Vendetta %d km/h, Mulo 4x4 %d km/h" % [sport["kmh"], jeep["kmh"]])
	assert_true(jeep["kmh"] > sport["kmh"])


func test_steering_right_turns_right() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var v := _spawn(SEDAN)
	await _reach_speed(v, 60.0)
	var start := _heading(v)
	v.input_throttle = 0.3
	v.input_steer = 1.0
	await physics_frames(90)
	var turned := rad_to_deg(wrapf(start - _heading(v), -PI, PI))
	print("      Sedanita : %.0f° de virage à droite en 1,5 s depuis 60 km/h" % turned)
	assert_between(turned, 30.0, 170.0, "virage à droite")
	assert_true(v.global_basis.y.dot(Vector3.UP) > 0.9, "pas de tonneau")


func test_handbrake_makes_the_car_rotate_more() -> void:
	var turned := []
	for handbrake in [false, true]:
		_ground(Surfaces.Type.ASPHALT)
		var v := _spawn(SEDAN)
		await _reach_speed(v, 60.0)
		var start := _heading(v)
		v.input_throttle = 0.0
		v.input_steer = 1.0
		v.input_handbrake = handbrake
		await physics_frames(45)
		turned.append(absf(wrapf(start - _heading(v), -PI, PI)))
		cleanup()
	print("      Rotation en 0,75 s : %.0f° sans frein à main, %.0f° avec" % [rad_to_deg(turned[0]), rad_to_deg(turned[1])])
	assert_true(turned[1] > turned[0] * 1.15)


func test_brakes_stop_without_reversing() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var v := _spawn(SEDAN)
	await _reach_speed(v, 90.0)
	var start := v.global_position
	v.input_throttle = 0.0
	v.input_brake = 1.0
	var min_speed := 0.0
	for i in 300:
		await tree.physics_frame
		min_speed = minf(min_speed, v.speed)
		if absf(v.speed) < 0.3:
			break
	var distance := start.distance_to(v.global_position)
	print("      Sedanita : freinage de 90 à 0 km/h en %.0f m" % distance)
	assert_between(distance, 15.0, 80.0, "distance de freinage")
	assert_true(min_speed > -0.5, "ne repart pas en arrière en freinant")


func test_brake_at_standstill_reverses() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var v := _spawn(SEDAN)
	await physics_frames(60)
	v.input_handbrake = false
	v.input_brake = 1.0
	await physics_frames(240)
	assert_between(v.speed, -v.data.reverse_speed_kmh / 3.6 - 1.0, -2.0, "marche arrière")


func test_upside_down_car_flips_back() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var v := _spawn(SEDAN)
	v.transform = Transform3D(Basis(Vector3.FORWARD, PI), Vector3(0, 2.5, 0))
	await physics_frames(300)
	assert_true(v.global_basis.y.dot(Vector3.UP) > 0.9, "remis sur ses roues")


# --- Outils -------------------------------------------------------------------

func test_parked_car_falls_asleep_and_wakes_up_when_hit() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var v := _spawn(SEDAN)
	v.input_handbrake = true
	await physics_frames(180)
	assert_true(v.sleeping, "endormie après 3 s sans conducteur")
	var y := v.global_position.y
	await physics_frames(60)
	assert_almost(v.global_position.y, y, 0.001, "ne s'enfonce pas en dormant")
	v.apply_central_impulse(Vector3(v.mass * 3.0, 0, 0))
	await physics_frames(10)
	assert_false(v.sleeping, "réveillée par un choc")
	assert_true(v.linear_velocity.length() > 0.5, "poussée par le choc")
	await physics_frames(240)
	assert_true(v.sleeping, "se rendort après le choc")


func _ground(surface: Surfaces.Type) -> void:
	var body := StaticBody3D.new()
	body.set_meta(Surfaces.META_KEY, surface)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 2, 4000)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_node(body)


func _spawn(path: String) -> Vehicle:
	var v := Vehicle.create(load(path))
	v.position = Vector3(0, 0.3, 0)
	add_node(v)
	return v


## Accélère à fond pendant `seconds`. Renvoie {"t100": s, "kmh": vitesse finale}.
func _accelerate(v: Vehicle, seconds: float) -> Dictionary:
	await physics_frames(30)
	v.input_handbrake = false
	v.input_throttle = 1.0
	var t100 := 99.0
	for i in int(seconds * 60.0):
		await tree.physics_frame
		if t100 > 98.0 and v.get_speed_kmh() >= 100.0:
			t100 = i / 60.0
	return {"t100": t100, "kmh": v.get_speed_kmh()}


func _reach_speed(v: Vehicle, kmh: float) -> void:
	await physics_frames(30)
	v.input_handbrake = false
	v.input_throttle = 1.0
	for i in 900:
		await tree.physics_frame
		if v.get_speed_kmh() >= kmh:
			break


func _heading(v: Vehicle) -> float:
	var forward := -v.global_basis.z
	return atan2(-forward.x, -forward.z)
