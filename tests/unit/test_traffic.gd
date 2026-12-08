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


func test_driver_stops_when_heroine_runs_from_the_sidewalk() -> void:
	# Le cas réel du téléphone : la voiture roule, l'héroïne arrive du trottoir
	# et court vers la portière. Le conducteur doit piler et l'attendre.
	var traffic := _traffic()
	var car := _one_car(traffic)
	var v := car.vehicle
	car.speed = car.cruise
	var player := _heroine_near(car, 14.0, 3.6)
	var reached := false
	var min_speed := INF
	for i in 60 * 6:
		var door := v.global_transform * Vector3(v.data.body_size.x * 0.5 + 0.6, 0.0, 0.0)
		_walk_toward(player, door)
		await physics_frames(1)
		min_speed = minf(min_speed, car.speed)
		if player._nearby_vehicle == v:
			reached = true
			break
	InputRouter.touch_move = Vector2.ZERO
	print("      voiture lancée à %.0f km/h, arrêtée : %s, vitesse mini %.1f m/s" % [car.cruise * 3.6, reached, min_speed])
	assert_true(reached, "l'héroïne atteint la portière d'une voiture arrêtée (bouton « Braquer »)")
	assert_true(car.can_be_carjacked(), "la voiture attend")
	player.enter_vehicle(v)
	assert_eq(v.driver, player, "elle est au volant")
	player.exit_vehicle()


func test_heroine_on_the_curb_does_not_stop_traffic() -> void:
	# Debout au bord du trottoir, sans aller vers la rue : on la laisse tranquille.
	var traffic := _traffic()
	var car := _one_car(traffic)
	car.speed = car.cruise
	var start := car.vehicle.global_position
	var player := _heroine_near(car, 12.0, car.vehicle.data.body_size.x * 0.5 + 2.0)
	await physics_frames(60 * 3)
	assert_eq(car.held, 0.0, "le conducteur ne s'arrête pas pour elle")
	assert_true(car.vehicle.global_position.distance_to(start) > 15.0, "la voiture a continué sa route")
	assert_false(player.is_down(), "et ne l'a pas renversée")


func test_held_driver_gives_up_after_a_while() -> void:
	# Elle traîne à côté de la portière sans rien faire : il finit par repartir.
	var traffic := _traffic()
	var car := _one_car(traffic)
	car.speed = 0.0
	var v := car.vehicle
	var player := _heroine_near(car, 0.0, v.data.body_size.x * 0.5 + 1.0)
	await physics_frames(60)
	assert_true(car.held > 0.0, "il attend")
	await physics_frames(int(60 * (TrafficCar.PATIENCE + 1.0)))
	assert_true(car.ignore_time > 0.0, "il a perdu patience")
	assert_true(car.speed > 0.5, "il repart")
	player.queue_free()


# --- Outils -----------------------------------------------------------------------

## L'héroïne (vraie scène) à `ahead` m devant la voiture et `side` m sur sa
## droite, sur un grand sol plat à la hauteur de la voie.
func _heroine_near(car: TrafficCar, ahead: float, side: float) -> Player:
	var v := car.vehicle
	var lane_y: float = car.traffic.lane_pose(car.road, car.dir, car.lane, car.s)[0].y
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600.0, 1.0, 600.0)
	shape.shape = box
	ground.add_child(shape)
	add_node(ground)
	ground.global_position = Vector3(v.global_position.x, lane_y - 0.5, v.global_position.z)
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(player)
	var at := v.global_transform * Vector3(side, 0.0, -ahead)
	player.global_position = Vector3(at.x, lane_y + 0.05, at.z)
	return player


## Fait courir l'héroïne vers `target` (comme avec le joystick).
static func _walk_toward(player: Player, target: Vector3) -> void:
	var d := target - player.global_position
	d.y = 0.0
	if d.length() < 0.3:
		InputRouter.touch_move = Vector2.ZERO
		return
	player.camera_rig.yaw = atan2(-d.x, -d.z)
	InputRouter.touch_move = Vector2(0.0, -1.0)


func _traffic() -> Traffic:
	var traffic := Traffic.new()
	traffic.map = _map()
	add_node(traffic)
	return traffic


## Une voiture posée sur une voie du centre-ville (gestionnaire à l'arrêt). Une
## vraie voiture : pas une moto (décor, on ne la vole pas) ni une dépanneuse.
## Tirage fixe : une voiture au hasard pouvait tomber juste avant un feu rouge.
func _one_car(traffic: Traffic) -> TrafficCar:
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	traffic._rng.seed = 20261208
	var center: Vector3 = _map().landmark("Centre-ville")["position"]
	traffic._player_pos = center
	for attempt in 40:
		if traffic._spawn(null, 0.0):
			if VehicleCatalog.is_car(traffic.cars()[0].vehicle.data):
				break
			for other in traffic.cars().duplicate():
				traffic._remove(other)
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
