extends TestSuite
## Engins du J6 : moto pilotable (penchée dans les virages, tenue debout,
## pilote éjecté au gros choc), moto-cross, scooter, quad, buggy et voiturette
## de golf (modèles, sièges, conduite, place dans les quartiers).

const MOTO := "res://data/vehicles/rayo_250.tres"
const CROSS := "res://data/vehicles/cabra_125.tres"
const SCOOTER := "res://data/vehicles/mosquito_50.tres"
const QUAD := "res://data/vehicles/toro_350.tres"
const BUGGY := "res://data/vehicles/pulga_playera.tres"
const CART := "res://data/vehicles/birdie_royal.tres"
const NEW_ONES: Array[String] = [CROSS, SCOOTER, QUAD, BUGGY, CART]


## Pilote de test : il note qu'on l'a éjecté et descend (comme l'héroïne).
class FakeRider:
	extends Node
	var thrown := 0
	var impact := 0.0

	func thrown_off(v: Vehicle, _velocity: Vector3, how_hard: float) -> void:
		thrown += 1
		impact = how_hard
		v.set_driver(null)


func test_catalog_has_the_j6_vehicles() -> void:
	var styles := {}
	for data in VehicleCatalog.load_all():
		styles[data.body_style] = data
	for style: StringName in [&"cross", &"scooter", &"quad", &"buggy", &"golfcart"]:
		assert_true(styles.has(style), "%s au catalogue" % style)
		var data := styles[style] as VehicleData
		assert_true(data.drivable, "%s se conduit" % style)
		assert_true(data.is_open(), "%s : engin ouvert (pas de vitres)" % style)
		assert_false(VehicleCatalog.is_car(data), "%s : pas une voiture à remorquer" % style)
	for style: StringName in [&"moto", &"cross", &"scooter"]:
		assert_true((styles[style] as VehicleData).two_wheels(), "%s : deux-roues" % style)
	assert_true((styles[&"quad"] as VehicleData).straddled(), "quad : à califourchon")
	assert_false((styles[&"quad"] as VehicleData).two_wheels(), "quad : quatre roues")
	for style: StringName in [&"buggy", &"golfcart", &"sedan"]:
		var data := styles[style] as VehicleData
		assert_false(data.straddled(), "%s : assis" % style)
	assert_false((styles[&"sedan"] as VehicleData).is_open(), "berline fermée")


func test_each_quarter_has_its_vehicles() -> void:
	var zones := {}
	for path in DirAccess.get_files_at("res://data/zones"):
		if path.ends_with(".tres"):
			var zone := load("res://data/zones/" + path) as ZoneData
			zones[zone.id] = zone
	var expected := {
		&"ghetto": "mosquito_50",
		&"plage": "pulga_playera",
		&"campagne": "toro_350",
		&"volcan": "cabra_125",
		&"golf": "birdie_royal",
	}
	for id: StringName in expected:
		var zone := zones[id] as ZoneData
		assert_true(zone.vehicle_weights.has(expected[id]), "%s : on y croise %s" % [id, expected[id]])
	# Tous les modèles des tables existent.
	var catalog := {}
	for path in VehicleCatalog.PATHS:
		catalog[path.get_file().get_basename()] = true
	for id: StringName in zones:
		for key: String in (zones[id] as ZoneData).vehicle_weights:
			assert_true(catalog.has(key), "%s : modèle %s inconnu" % [id, key])


func test_models_build() -> void:
	for path: String in NEW_ONES:
		var data := load(path) as VehicleData
		var model := VehicleModel.build(data) as MeshInstance3D
		assert_true(model.mesh.get_surface_count() >= 2, "%s : peinture et feux" % data.display_name)
		assert_true(model.mesh.get_aabb().size.y > 0.6, "%s : un vrai volume" % data.display_name)
		model.free()


func test_riders_sit_on_their_seats() -> void:
	for path: String in [MOTO, CROSS, SCOOTER, QUAD]:
		var data := load(path) as VehicleData
		assert_eq(TrafficCar.seated_pose(data), CharacterVisual.Pose.RIDE, "%s : à califourchon" % data.display_name)
		var seat := TrafficCar.seat_position(data, 1.0)
		var saddle := VehicleModel.straddle_seat(data)
		assert_almost(seat.x, 0.0, 0.001, "%s : au milieu" % data.display_name)
		assert_between(seat.y + TrafficCar.RIDE_HIPS, saddle.y, saddle.y + 0.1, "%s : bassin sur la selle" % data.display_name)
	for path: String in [BUGGY, CART]:
		var data := load(path) as VehicleData
		assert_eq(TrafficCar.seated_pose(data), CharacterVisual.Pose.DRIVE, "%s : assis au volant" % data.display_name)
		var seat := TrafficCar.seat_position(data, 1.0)
		var bench := VehicleModel.open_seat(data)
		assert_true(seat.x < -0.1, "%s : à gauche" % data.display_name)
		assert_almost(seat.y + TrafficCar.SEATED_HIPS, bench.y, 0.01, "%s : sur le siège" % data.display_name)
		# La tête passe sous le toit ou l'arceau (collision de l'habitacle).
		var roof := data.ground_clearance + data.body_size.y + data.cabin_size.y
		assert_true(seat.y + 1.25 < roof + 0.15, "%s : la tête sous le toit" % data.display_name)


func test_two_wheelers_lean_on_their_own_node() -> void:
	_ground(Surfaces.Type.ASPHALT)
	for path: String in [MOTO, CROSS, SCOOTER]:
		var v := _spawn(path)
		assert_true(v.seat_parent() != v, "%s : nœud qui penche" % v.data.display_name)
		var visible := 0
		for w in v.wheels:
			assert_eq(w.pivot.get_parent(), v.seat_parent(), "les roues penchent avec la moto")
			if w.tire_mesh is MeshInstance3D:
				visible += 1
		assert_eq(visible, 2, "%s : deux roues visibles" % v.data.display_name)
	var quad := _spawn(QUAD)
	assert_eq(quad.seat_parent(), quad, "le quad ne penche pas")


func test_new_vehicles_drive_and_stay_upright() -> void:
	for path: String in NEW_ONES:
		_ground(Surfaces.Type.ASPHALT)
		var v := _spawn(path)
		_ride(v)
		await physics_frames(60)
		assert_eq(v.grounded_wheels, 4, "%s : posé sur ses roues" % v.data.display_name)
		v.input_throttle = 1.0
		for i in 12 * 60:
			await tree.physics_frame
		var kmh := v.get_speed_kmh()
		print("      %s : %d km/h après 12 s (max %d)" % [v.data.display_name, kmh, v.data.top_speed_kmh])
		assert_between(kmh, v.data.top_speed_kmh * 0.7, v.data.top_speed_kmh * 1.05, "%s : vitesse de pointe" % v.data.display_name)
		assert_true(v.global_basis.y.dot(Vector3.UP) > 0.95, "%s reste droit" % v.data.display_name)
		cleanup()


func test_two_wheelers_launch_without_burning_rubber() -> void:
	for path: String in [MOTO, CROSS, SCOOTER]:
		_ground(Surfaces.Type.ASPHALT)
		var v := _spawn(path)
		_ride(v)
		await physics_frames(30)
		v.input_throttle = 1.0
		var skid := 0.0
		var t100 := 99.0
		for i in 10 * 60:
			await tree.physics_frame
			if i < 180:
				skid += v.skid_amount / 180.0
			if t100 > 98.0 and v.get_speed_kmh() >= 100.0:
				t100 = i / 60.0
		print("      %s : patinage moyen %.2f au départ, 0-100 en %.1f s" % [v.data.display_name, skid, t100])
		assert_true(skid < Vehicle.SKID_THRESHOLD, "%s : pas de fumée en ligne droite" % v.data.display_name)
		if path == MOTO:
			assert_between(t100, 3.5, 8.0, "%s : nerveuse" % v.data.display_name)
		cleanup()


func test_moto_leans_into_turns_without_falling() -> void:
	for side: float in [1.0, -1.0]:
		_ground(Surfaces.Type.ASPHALT)
		var v := _spawn(MOTO)
		_ride(v)
		await _reach_speed(v, 60.0)
		var start := _heading(v)
		v.input_throttle = 0.4
		v.input_steer = side
		var deepest := 0.0
		var lowest_up := 1.0
		var skid := 0.0
		for i in 90:
			await tree.physics_frame
			deepest = maxf(deepest, absf(v.lean))
			lowest_up = minf(lowest_up, v.global_basis.y.dot(Vector3.UP))
			skid += v.skid_amount / 90.0
		var turned := rad_to_deg(wrapf(start - _heading(v), -PI, PI)) * side
		print("      Rayo 250 : %.0f° de virage en 1,5 s depuis 60 km/h, penchée à %.0f°" % [turned, rad_to_deg(deepest)])
		assert_between(turned, 25.0, 200.0, "elle tourne")
		assert_true(lowest_up > 0.95, "la physique reste debout (aide arcade)")
		assert_true(deepest > deg_to_rad(15.0), "elle penche franchement")
		assert_true(deepest <= Vehicle.MAX_LEAN + 0.001, "pas plus que l'inclinaison maximale")
		assert_true(skid < Vehicle.SKID_THRESHOLD, "guidon à fond sans glisser ni fumer (%.2f)" % skid)
		# Virage à droite : penchée à droite (axe X du modèle vers le bas).
		var x_axis := v.seat_parent().global_basis.x
		if side > 0.0:
			assert_true(v.lean < 0.0 and x_axis.y < -0.1, "à droite : penchée à droite")
		else:
			assert_true(v.lean > 0.0 and x_axis.y > 0.1, "à gauche : penchée à gauche")
		cleanup()


func test_moto_straightens_up_when_going_straight() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var v := _spawn(MOTO)
	_ride(v)
	await _reach_speed(v, 50.0)
	v.input_steer = 1.0
	await physics_frames(40)
	v.input_steer = 0.0
	await physics_frames(90)
	assert_true(absf(v.lean) < deg_to_rad(4.0), "redressée en ligne droite")


func test_quad_buggy_and_cart_corner_without_rolling_over() -> void:
	for path: String in [QUAD, BUGGY, CART]:
		_ground(Surfaces.Type.ASPHALT)
		var v := _spawn(path)
		_ride(v)
		await _reach_speed(v, minf(55.0, v.data.top_speed_kmh * 0.9))
		v.input_throttle = 0.5
		v.input_steer = 1.0
		var lowest_up := 1.0
		for i in 120:
			await tree.physics_frame
			lowest_up = minf(lowest_up, v.global_basis.y.dot(Vector3.UP))
		assert_true(lowest_up > 0.8, "%s : pas de tonneau en virage serré" % v.data.display_name)
		cleanup()


func test_quad_beats_the_sedan_in_mud() -> void:
	var kmh := []
	for path: String in ["res://data/vehicles/sedanita.tres", QUAD]:
		_ground(Surfaces.Type.MUD)
		var v := _spawn(path)
		_ride(v)
		await physics_frames(30)
		v.input_throttle = 1.0
		await physics_frames(6 * 60)
		kmh.append(v.get_speed_kmh())
		cleanup()
	print("      Dans la boue après 6 s : Sedanita %d km/h, Toro 350 %d km/h" % kmh)
	assert_true(kmh[1] > kmh[0], "le quad passe mieux")


func test_rider_is_thrown_into_a_wall() -> void:
	_ground(Surfaces.Type.ASPHALT)
	_wall(Vector3(0, 0, -45))
	var v := _spawn(MOTO)
	var rider := _ride(v)
	await physics_frames(30)
	v.input_throttle = 1.0
	for i in 8 * 60:
		await tree.physics_frame
		if rider.thrown > 0:
			break
	assert_eq(rider.thrown, 1, "éjecté une fois")
	assert_true(rider.impact > Vehicle.THROW_IMPACT, "par un vrai choc")
	assert_eq(v.driver, null, "plus de pilote")
	assert_true(v.is_knocked_down(), "la moto se couche")
	await physics_frames(150)
	assert_true(v.global_basis.y.dot(Vector3.UP) < 0.5, "couchée sur le flanc")


func test_small_jump_does_not_throw_the_rider() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var v := _spawn(MOTO)
	v.position = Vector3(0, 1.2, 0)
	var rider := _ride(v)
	v.linear_velocity = Vector3(0, 0, -9.0)
	v.forget_impacts()
	v.input_throttle = 0.3
	await physics_frames(120)
	assert_eq(rider.thrown, 0, "on retombe sur ses roues")
	assert_eq(v.driver, rider, "toujours en selle")
	assert_true(v.global_basis.y.dot(Vector3.UP) > 0.95, "debout")


func test_heroine_rides_the_moto_and_flies_over_the_handlebars() -> void:
	GameState.new_game()
	_ground(Surfaces.Type.ASPHALT)
	_wall(Vector3(0, 0, -50))
	var v := _spawn(MOTO)
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = Vector3(1.5, 0.2, 0)
	add_node(player)
	await physics_frames(30)
	player.enter_vehicle(v)
	assert_eq(v.driver, player, "en selle")
	assert_eq(player.visual.get_parent(), v.seat_parent(), "elle penche avec la moto")
	assert_eq(player.visual.pose, CharacterVisual.Pose.RIDE, "à califourchon")
	var thrown := false
	Input.action_press(&"accelerate")
	for i in 8 * 60:
		await tree.physics_frame
		if player.vehicle == null:
			thrown = true
			break
	Input.action_release(&"accelerate")
	assert_true(thrown, "éjectée dans le mur")
	assert_true(player.is_down(), "à terre")
	assert_true(GameState.health < GameState.MAX_HEALTH, "blessée")
	assert_true(v.is_knocked_down(), "la moto est couchée")
	assert_true(player.global_position.y > v.global_position.y, "projetée au-dessus, pas dans la moto")
	GameState.new_game()


func test_thrown_damage_grows_with_the_impact() -> void:
	assert_almost(Player.thrown_damage(Vehicle.THROW_IMPACT), 8.0, 0.01, "petite chute")
	assert_true(Player.thrown_damage(17.0) < GameState.MAX_HEALTH * 0.6, "à 60 km/h on se relève")
	assert_true(Player.thrown_damage(31.0) >= GameState.MAX_HEALTH, "à 110 km/h c'est fini")


func test_climbing_on_a_fallen_moto_stands_it_up() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var v := _spawn(MOTO)
	v.transform = Transform3D(Basis(Vector3.BACK, 1.4), Vector3(0, 0.4, 0))
	v.knock_over()
	await physics_frames(60)
	assert_true(v.global_basis.y.dot(Vector3.UP) < 0.5, "couchée")
	_ride(v)
	await physics_frames(60)
	assert_true(v.global_basis.y.dot(Vector3.UP) > 0.95, "relevée pour monter dessus")
	assert_false(v.is_knocked_down())


func test_moto_on_rails_leans_in_turns() -> void:
	var v := _spawn(MOTO)
	v.set_on_rails(true)
	for i in 30:
		v.rail_move(Transform3D.IDENTITY, 10.0, 0.25)
	assert_true(v.lean > deg_to_rad(10.0), "penchée à gauche dans un virage à gauche")
	for i in 30:
		v.rail_move(Transform3D.IDENTITY, 10.0, 0.0)
	assert_true(absf(v.lean) < deg_to_rad(1.0), "redressée en ligne droite")


func test_grip_steer_limit() -> void:
	assert_almost(VehicleMath.grip_steer_limit(0.0, 1.4, 10.0), PI * 0.5, 0.001, "à l'arrêt : pas de limite")
	var angle := VehicleMath.grip_steer_limit(20.0, 1.4, 10.0)
	var lateral := 20.0 * 20.0 * tan(angle) / 1.4
	assert_almost(lateral, 10.0, 0.01, "le virage tient juste l'adhérence")
	assert_true(VehicleMath.grip_steer_limit(30.0, 1.4, 10.0) < angle, "plus vite, moins de braquage")


func test_lean_angle_formula() -> void:
	assert_almost(Vehicle.lean_for(0.0, 1.0), 0.0, 0.0001, "à l'arrêt, droit")
	assert_almost(Vehicle.lean_for(10.0, 9.8 * tan(0.5) / 10.0), 0.5, 0.001, "tan(angle) = v·ω/g")
	assert_true(Vehicle.lean_for(10.0, -0.3) < 0.0, "à droite : négatif")
	assert_almost(Vehicle.lean_for(40.0, 1.0), Vehicle.MAX_LEAN, 0.0001, "borné")


# --- Outils -------------------------------------------------------------------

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


func _wall(at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 4, 1)
	shape.shape = box
	body.add_child(shape)
	body.position = at + Vector3(0, 2, 0)
	add_node(body)


func _spawn(path: String) -> Vehicle:
	var v := Vehicle.create(load(path))
	v.position = Vector3(0, 0.3, 0)
	add_node(v)
	return v


## Un pilote de test en selle (les aides des deux-roues ne marchent qu'avec un pilote).
func _ride(v: Vehicle) -> FakeRider:
	var rider := FakeRider.new()
	add_node(rider)
	v.set_driver(rider)
	return rider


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
