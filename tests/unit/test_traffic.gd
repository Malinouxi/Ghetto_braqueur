extends TestSuite
## Tests de la circulation : voies à droite, place pour les voitures garées,
## flux en centre-ville sans blocage, choc qui repasse en physique, braquage.

const IslandTests := preload("res://tests/unit/test_island.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


func test_lanes_keep_right_of_the_road() -> void:
	var traffic := _traffic()
	var map := _map()
	var checked := 0
	for i in map.roads.size():
		if traffic._road_ok[i] == 0:
			continue
		var r := map.roads[i]
		var s := r.length() * 0.5
		var center: Vector3 = IslandBuilder.road_point(r, s)[0]
		for dir in [1, -1]:
			var pose := traffic.lane_pose(i, dir, 0, s)
			var travel: Vector3 = pose[1]
			var right := Vector3(-travel.z, 0.0, travel.x)
			assert_true(((pose[0] as Vector3) - center).dot(right) > 1.0, "%s : on roule à droite" % r.name)
		checked += 1
	assert_true(checked > 50, "assez de routes ouvertes")


func test_lanes_leave_room_for_parked_cars() -> void:
	var widest := 1.95
	for type: StringName in Traffic.LANES:
		if type == &"piste":
			continue
		var hw: float = IslandLayout.ROAD_TYPES[type]["half_width"]
		var outer: float = (Traffic.LANES[type] as Array).max()
		# Voiture garée au ras du trottoir (voir IslandGenerator._place_parking).
		var parked := hw - 1.15
		assert_true(parked - outer >= widest - 0.12, "%s : on passe à côté des voitures garées" % type)
		assert_true((Traffic.LANES[type] as Array).min() >= widest * 0.5 + 0.2, "%s : on croise sans se toucher" % type)


func test_traffic_flows_downtown_without_jams() -> void:
	var traffic := _traffic()
	var player := Node3D.new()
	player.add_to_group(&"player")
	add_node(player)
	player.global_position = _map().landmark("Centre-ville")["position"]
	traffic.refresh_now()
	var start := {}
	for car in traffic.cars():
		start[car.get_instance_id()] = car.vehicle.global_position
	var count := traffic.car_count()
	var overlaps := 0
	var moved := {}
	for second in 40:
		await physics_frames(60)
		overlaps += _overlapping_cars(traffic)
		# (Une voiture partie trop loin disparaît : elle a roulé.)
		for id: int in start:
			if not is_instance_id_valid(id):
				moved[id] = true
			elif (instance_from_id(id) as TrafficCar).vehicle.global_position.distance_to(start[id]) > 25.0:
				moved[id] = true
	var modes := {}
	for car in traffic.cars():
		modes[car.mode] = modes.get(car.mode, 0) + 1
	print("      centre-ville : %d voitures, %d ont roulé plus de 25 m en 40 s, %.2f ms par image" % [count, moved.size(), traffic.cost_ms])
	assert_true(count >= 5, "de la circulation en centre-ville")
	assert_true(moved.size() >= count * 0.6, "ça roule (pas de bouchon permanent)")
	assert_eq(modes.get(TrafficCar.Mode.PHYSICS, 0), 0, "personne ne passe en physique sans choc")
	assert_true(overlaps <= 3, "les voitures ne se rentrent pas dedans (%d chevauchements)" % overlaps)


func test_moving_car_turns_rail_car_into_physics() -> void:
	var traffic := _traffic()
	var car := _one_car(traffic)
	var target := car.vehicle
	var bullet := Vehicle.create(VehicleCatalog.load_all()[2])
	add_node(bullet)
	bullet.gravity_scale = 0.0
	# Lancée sur le flanc de la voiture, à 20 m/s.
	var side := target.global_basis.x
	bullet.global_transform = Transform3D(Basis.looking_at(-side), target.global_position + side * 8.0 + Vector3.UP * 0.5)
	bullet.linear_velocity = -side * 20.0
	for i in 60:
		await physics_frames(1)
		if car.mode != TrafficCar.Mode.RAIL:
			break
	assert_eq(car.mode, TrafficCar.Mode.PHYSICS, "la voiture percutée repasse en physique")
	assert_false(target.on_rails, "plus sur rails")
	assert_false(target.freeze, "corps dynamique")


func test_knocked_car_drives_back_onto_its_lane() -> void:
	var traffic := _traffic()
	var car := _one_car(traffic)
	var v := car.vehicle
	# L'héroïne est loin ; un grand sol plat sous la voiture.
	traffic._player_pos = v.global_position + Vector3(60.0, 0.0, 0.0)
	var lane_y: float = traffic.lane_pose(car.road, car.dir, car.lane, car.s)[0].y
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(800.0, 1.0, 800.0)
	shape.shape = box
	ground.add_child(shape)
	add_node(ground)
	ground.global_position = Vector3(v.global_position.x, lane_y - 0.5, v.global_position.z)
	# Choc : la voiture est poussée de 2,5 m sur le côté, de travers.
	car.to_physics()
	var xf := v.global_transform
	v.global_transform = Transform3D(xf.basis.rotated(Vector3.UP, 0.45), xf.origin + xf.basis.x * 2.5 + Vector3.UP * 0.3)
	v.linear_velocity = Vector3.ZERO
	var back := false
	for i in 60 * 25:
		await physics_frames(1)
		if car.mode == TrafficCar.Mode.RAIL:
			back = true
			break
		if OS.has_environment("DEBUG_TRAFFIC") and i % 60 == 0:
			var pose: Array = traffic.lane_pose(car.road, car.dir, car.lane, traffic.project(car.road, v.global_position))
			var lat: Vector3 = v.global_position - (pose[0] as Vector3)
			lat.y = 0.0
			var fwd := -v.global_basis.z
			fwd.y = 0.0
			print("        t=%d lat=%.2f cap=%.2f v=%.1f fin=%.1f obst=%.1f st=%.1f rev=%.1f steer=%.2f thr=%.2f br=%.2f up=%.2f" % [i / 60, lat.length(),
					fwd.normalized().signed_angle_to(pose[1], Vector3.UP), v.speed, car.distance_to_end(), car.obstacle_gap,
					car._stuck, car._reverse, v.input_steer, v.input_throttle, v.input_brake, v.global_basis.y.y])
	print("      revenue sur sa voie : %s (%s)" % [back, TrafficCar.Mode.keys()[car.mode]])
	assert_true(back, "la voiture rejoint sa voie et remonte sur ses rails")


func test_carjacking_ejects_the_driver() -> void:
	var traffic := _traffic()
	var peds := Pedestrians.new()
	peds.map = _map()
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	traffic.pedestrians = peds
	var car := _one_car(traffic)
	car.speed = 0.0
	car.vehicle.speed = 0.0
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(player)
	player.global_position = car.vehicle.global_transform * Vector3(-2.0, 0.5, 0.0)
	var crimes: Array[StringName] = []
	var on_crime := func(kind: StringName, _p: Vector3, _s: int, _o: Node) -> void: crimes.append(kind)
	EventBus.crime_committed.connect(on_crime)
	assert_true(car.can_be_carjacked(), "voiture arrêtée : on peut la braquer")
	player.enter_vehicle(car.vehicle)
	EventBus.crime_committed.disconnect(on_crime)
	assert_eq(car.vehicle.driver, player, "l'héroïne est au volant")
	assert_eq(car.mode, TrafficCar.Mode.GONE, "le conducteur est parti")
	assert_false(car.vehicle.on_rails, "la voiture est redevenue physique")
	assert_eq(peds.active_count(), 1, "le conducteur est maintenant un passant")
	assert_true(crimes.has(&"braquage_voiture"), "c'est un crime")
	player.exit_vehicle()


# --- Outils -----------------------------------------------------------------------

func _traffic() -> Traffic:
	var traffic := Traffic.new()
	traffic.map = _map()
	add_node(traffic)
	return traffic


## Une voiture posée sur une voie du centre-ville (gestionnaire à l'arrêt).
func _one_car(traffic: Traffic) -> TrafficCar:
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	var center: Vector3 = _map().landmark("Centre-ville")["position"]
	traffic._player_pos = center
	for attempt in 40:
		if traffic._spawn(null, 0.0):
			break
	var car: TrafficCar = traffic.cars()[0]
	car.step_rail(0.0)
	traffic.process_mode = Node.PROCESS_MODE_INHERIT
	return car


## Voitures sur rails qui se chevauchent nettement (même voie).
func _overlapping_cars(traffic: Traffic) -> int:
	var n := 0
	var list := traffic.cars()
	for i in list.size():
		for j in range(i + 1, list.size()):
			var a := list[i]
			var b := list[j]
			if a.mode != TrafficCar.Mode.RAIL or b.mode != TrafficCar.Mode.RAIL:
				continue
			if a.track() != b.track():
				continue
			if a.vehicle.global_position.distance_to(b.vehicle.global_position) < 2.5:
				n += 1
	return n
