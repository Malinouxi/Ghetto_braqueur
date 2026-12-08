extends TestSuite
## Camionnette, dépanneuse (qui remorque vraiment) et moto : modèles,
## conduite, attelage en physique et sur rails, moto qui se couche. La moto
## pilotée et les engins du J6 : test_two_wheelers.gd.

const SEDAN := "res://data/vehicles/sedanita.tres"
const VAN := "res://data/vehicles/furgon.tres"
const TOW := "res://data/vehicles/grua_paco.tres"
const MOTO := "res://data/vehicles/rayo_250.tres"


func test_catalog_has_the_new_vehicles() -> void:
	var styles := {}
	for data in VehicleCatalog.load_all():
		styles[data.body_style] = data
	for style: StringName in [&"van", &"tow", &"moto"]:
		assert_true(styles.has(style), "véhicule %s au catalogue" % style)
	assert_true((styles[&"moto"] as VehicleData).drivable, "la moto se pilote (J6)")
	assert_true((styles[&"van"] as VehicleData).drivable, "la camionnette se conduit")
	assert_true((styles[&"tow"] as VehicleData).livery, "la dépanneuse garde ses couleurs")
	for style: StringName in [&"van", &"tow", &"moto", &"police"]:
		assert_false(VehicleCatalog.is_car(styles[style]), "%s : pas une voiture à remorquer" % style)
	assert_true(VehicleCatalog.is_car(load(SEDAN)), "une berline se remorque")
	# On en croise en ville : au moins un quartier les tire au hasard.
	var picked := {}
	for path in DirAccess.get_files_at("res://data/zones"):
		if not path.ends_with(".tres"):
			continue
		var zone := load("res://data/zones/" + path) as ZoneData
		for key: String in zone.vehicle_weights:
			picked[key] = true
	for model: String in ["furgon", "grua_paco", "rayo_250"]:
		assert_true(picked.has(model), "%s dans au moins un quartier" % model)


func test_models_build_with_their_parts() -> void:
	var tow := VehicleModel.build(load(TOW))
	assert_true(tow.get_node_or_null(^"Levage") != null, "dépanneuse : bras de levage à part")
	var letters := 0
	for child in tow.get_children():
		if child is Label3D:
			letters += 1
	assert_eq(letters, 2, "« GRÚAS PACO » sur les deux portières")
	tow.free()
	for path: String in [VAN, MOTO]:
		var model := VehicleModel.build(load(path)) as MeshInstance3D
		assert_eq(model.mesh.get_surface_count(), 3, "%s : peinture, feux, vitres" % path.get_file())
		model.free()


func test_van_and_tow_truck_drive() -> void:
	for path: String in [VAN, TOW]:
		_ground(Surfaces.Type.ASPHALT)
		var v := _spawn(path, Vector3.ZERO)
		await physics_frames(60)
		assert_eq(v.grounded_wheels, 4, "%s : 4 roues au sol" % v.data.display_name)
		v.input_handbrake = false
		v.input_throttle = 1.0
		var t100 := 99.0
		for i in 20 * 60:
			await tree.physics_frame
			if t100 > 98.0 and v.get_speed_kmh() >= 100.0:
				t100 = i / 60.0
		print("      %s : 0-100 en %.1f s, %d km/h après 20 s" % [v.data.display_name, t100, v.get_speed_kmh()])
		assert_between(t100, 6.0, 18.0, "0-100 de %s (lourd mais pas escargot)" % v.data.display_name)
		assert_true(v.global_basis.y.dot(Vector3.UP) > 0.95, "%s reste à plat" % v.data.display_name)
		cleanup()


func test_moto_has_two_wheels_in_the_middle() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var moto := _spawn(MOTO, Vector3.ZERO)
	await physics_frames(5)
	var visible := 0
	for w in moto.wheels:
		assert_almost(w.pivot.position.x, 0.0, 0.001, "roue dans l'axe")
		if w.tire_mesh is MeshInstance3D:
			visible += 1
	assert_eq(visible, 2, "deux roues visibles")
	# Le pilote est assis sur la selle, à califourchon.
	assert_eq(TrafficCar.seated_pose(moto.data), CharacterVisual.Pose.RIDE, "pose à moto")
	var seat := TrafficCar.seat_position(moto.data, 1.0)
	assert_almost(seat.x, 0.0, 0.001, "au milieu")
	assert_between(seat.y + TrafficCar.RIDE_HIPS, VehicleModel.MOTO_SEAT, VehicleModel.MOTO_SEAT + 0.2, "bassin sur la selle")


func test_parked_moto_stands_then_falls_when_hit() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var moto := _spawn(MOTO, Vector3(0, 0.35, 0))
	await physics_frames(180)
	assert_true(moto.global_basis.y.dot(Vector3.UP) > 0.97, "debout sur sa béquille")
	assert_false(moto.is_knocked_down(), "pas encore heurtée")
	assert_true(moto.sleeping, "endormie comme une voiture garée")
	moto.apply_central_impulse(Vector3(moto.mass * 3.0, 0, 0))
	await physics_frames(150)
	assert_true(moto.is_knocked_down(), "heurtée")
	assert_true(moto.global_basis.y.dot(Vector3.UP) < 0.5, "couchée sur le flanc")
	await physics_frames(240)
	assert_true(moto.global_basis.y.dot(Vector3.UP) < 0.5, "ne se relève pas toute seule")


func test_tow_truck_finds_the_car_behind_it() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var truck := _spawn(TOW, Vector3.ZERO)
	var behind := _behind(truck, load(SEDAN), 0.8)
	var car := _spawn(SEDAN, behind)
	await physics_frames(60)
	var target := truck.tow.find_target()
	assert_false(target.is_empty(), "voiture juste derrière")
	if target.is_empty():
		return
	assert_eq(target[0], car, "c'est elle")
	assert_eq(target[1], -1, "par l'avant (elle regarde la dépanneuse)")
	# Trop loin, de travers, ou une moto : rien.
	car.global_transform = Transform3D(Basis.IDENTITY, behind + Vector3(0, 0, 4.0))
	assert_true(truck.tow.find_target().is_empty(), "trop loin")
	car.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), behind)
	assert_true(truck.tow.find_target().is_empty(), "en travers")
	car.global_transform = Transform3D(Basis.IDENTITY, behind + Vector3(0, 0, 30.0))
	var moto := _spawn(MOTO, _behind(truck, load(MOTO), 0.5))
	await physics_frames(30)
	assert_true(truck.tow.find_target().is_empty(), "pas une moto")
	moto.free()
	# Garée dans l'autre sens : on la prend par l'arrière.
	car.global_transform = Transform3D(Basis(Vector3.UP, PI), behind + Vector3.UP * 0.1)
	await physics_frames(30)
	target = truck.tow.find_target()
	assert_false(target.is_empty(), "dans l'autre sens")
	if not target.is_empty():
		assert_eq(target[1], 1, "par l'arrière")


func test_tow_truck_pulls_the_car() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var truck := _spawn(TOW, Vector3.ZERO)
	var car := _spawn(SEDAN, _behind(truck, load(SEDAN), 0.8))
	await physics_frames(60)
	assert_true(truck.tow.toggle(), "accrochée")
	assert_eq(truck.tow.towed, car, "c'est elle qui est accrochée")
	assert_eq(car.towed_by, truck, "elle sait qui la remorque")
	assert_false(car.input_handbrake, "frein à main desserré")
	await physics_frames(60)
	var front_lifted := not car.wheels[0].grounded and not car.wheels[1].grounded
	assert_true(front_lifted, "roues avant soulevées")
	assert_eq(car.grounded_wheels, 2, "roues arrière au sol")
	var start := car.global_position
	truck.input_handbrake = false
	truck.input_throttle = 0.7
	for i in 300:
		await tree.physics_frame
	truck.input_throttle = 0.0
	var moved := car.global_position.distance_to(start)
	print("      Grúa Paco : voiture remorquée sur %.0f m en 5 s, %d km/h" % [moved, truck.get_speed_kmh()])
	assert_true(moved > 15.0, "la voiture suit (%.1f m)" % moved)
	var anchor := car.global_transform * TowHitch.anchor_point(car.data, -1)
	assert_true(anchor.distance_to(truck.tow.hitch_world()) < 0.3, "toujours accrochée à la traverse")
	assert_true(car.global_basis.y.dot(Vector3.UP) > 0.9, "pas retournée")
	# Virage : elle suit sans décrocher.
	truck.input_throttle = 0.5
	truck.input_steer = 1.0
	for i in 180:
		await tree.physics_frame
	assert_eq(truck.tow.towed, car, "toujours accrochée après le virage")
	# On la lâche : frein à main, elle s'arrête.
	truck.input_throttle = 0.0
	truck.input_steer = 0.0
	truck.input_brake = 1.0
	await physics_frames(120)
	truck.tow.toggle()
	assert_true(truck.tow.towed == null, "lâchée")
	assert_true(car.towed_by == null, "libre")
	assert_true(car.input_handbrake, "frein à main serré")
	await physics_frames(240)
	assert_eq(car.grounded_wheels, 4, "reposée sur ses 4 roues")


func test_tow_truck_carries_a_car_on_rails() -> void:
	_ground(Surfaces.Type.ASPHALT)
	var truck := _spawn(TOW, Vector3.ZERO)
	await physics_frames(2)
	truck.set_on_rails(true)
	var car := Vehicle.create(load(SEDAN))
	add_node(car)
	truck.tow.carry(car)
	assert_true(car.on_rails, "la voiture suit sur rails, elle aussi")
	# Un virage à gauche sur rails : la voiture suit comme une remorque.
	var yaw := 0.0
	var pos := Vector3.ZERO
	var worst := 0.0
	for i in 240:
		yaw += 0.006
		pos += Basis(Vector3.UP, yaw) * Vector3.FORWARD * 0.15
		truck.rail_move(Transform3D(Basis(Vector3.UP, yaw), pos - Vector3.UP * truck.rest_compression()), 9.0, 0.2)
		var anchor := car.global_transform * TowHitch.anchor_point(car.data, -1)
		worst = maxf(worst, anchor.distance_to(truck.tow.hitch_world()))
		await tree.physics_frame
	assert_true(worst < 0.05, "le pare-chocs reste sur la traverse (%.3f m)" % worst)
	var gap := wrapf(car.global_rotation.y - truck.global_rotation.y, -PI, PI)
	assert_true(absf(gap) > 0.05 and absf(gap) <= TowHitch.RAIL_YAW + 0.01, "elle traîne dans le virage (%.2f rad)" % gap)
	var traffic_length := truck.data.body_size.z * 0.5 + truck.tow.extra_length()
	assert_true(traffic_length > truck.data.body_size.z * 0.5 + car.data.body_size.z, "la circulation laisse la place derrière")
	# Un choc : la dépanneuse repasse en physique, la voiture aussi, accrochée.
	truck.set_on_rails(false, -truck.global_basis.z * 9.0)
	assert_false(car.on_rails, "en physique avec la dépanneuse")
	await physics_frames(60)
	assert_eq(truck.tow.towed, car, "toujours accrochée")
	var anchor_after := car.global_transform * TowHitch.anchor_point(car.data, -1)
	assert_true(anchor_after.distance_to(truck.tow.hitch_world()) < 0.3, "articulation tenue")
	# La dépanneuse retirée de la circulation emmène sa voiture.
	var id := car.get_instance_id()
	truck.queue_free()
	await physics_frames(2)
	assert_false(is_instance_id_valid(id), "partie avec la dépanneuse")


func test_tow_truck_too_long_for_a_lot_stall() -> void:
	var stall := StreetInfra.STALL.y + 0.4
	assert_true(ParkedCars.vehicle_length(load(TOW)) > stall, "pas de dépanneuse dans une case")
	for path: String in [SEDAN, VAN, MOTO]:
		assert_true(ParkedCars.vehicle_length(load(path)) <= stall, "%s tient dans une case" % path.get_file())
	assert_true(ParkedCars.vehicle_length(load(TOW)) <= IslandMap.ParkingSpot.new().length, "mais le long du trottoir, oui")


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


func _spawn(path: String, at: Vector3) -> Vehicle:
	var v := Vehicle.create(load(path))
	v.position = at + Vector3(0, 0.3, 0)
	add_node(v)
	return v


## Position d'une voiture garée juste derrière la dépanneuse, dans l'axe, son
## avant à `gap` m de la traverse.
func _behind(truck: Vehicle, data: VehicleData, gap: float) -> Vector3:
	var z := VehicleModel.tow_lift_rest(truck.data).z + gap + data.body_size.z * 0.5
	return Vector3(truck.position.x, 0.0, truck.position.z + z)
