extends TestSuite
## La flotte refaite : chaque avion tient garé sur ses roues (ou sur sa queue),
## décolle, vole droit et se pose ; le birotor porte sur ses deux rotors ;
## l'hydravion mouille, déjauge, revient sur l'eau, et on y monte à la nage ;
## chaque place de l'île est dégagée ; le jet a son bruit de réacteur.

const SeaTests := preload("res://tests/unit/test_sea.gd")
const DIR := "res://data/aircraft/"
const LAND_PLANES := ["gaviota", "pelicano", "tucan", "abeja", "abuela", "flecha_dorada", "murcielago"]


func cleanup() -> void:
	InputRouter.touch_move = Vector2.ZERO
	Input.action_release(&"interact")
	super.cleanup()
	Sea.reset()


func _box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_node(body)


func _sea() -> void:
	Sea.setup(SeaTests._flat_map(-10.0))
	add_node(Sea.new())
	_box(Vector3(400.0, 1.0, 400.0), Vector3(0.0, -10.5, 0.0))


func _spawn(file: String, xform: Transform3D, piloted := true) -> Vehicle:
	var craft := VehicleCatalog.instantiate(load(DIR + file + ".tres") as VehicleData)
	craft.transform = xform
	add_node(craft)
	if piloted:
		var pilot := Node.new()
		add_node(pilot)
		craft.set_driver(pilot)
	return craft


func test_every_plane_rests_where_it_is_parked() -> void:
	_box(Vector3(600.0, 1.0, 600.0), Vector3(0.0, -0.5, 0.0))
	var planes: Array[Airplane] = []
	var starts: Array[Transform3D] = []
	for i in LAND_PLANES.size():
		var data := load(DIR + LAND_PLANES[i] + ".tres") as VehicleData
		var xform := PlaneModel.parked_transform(data, Vector3(i * 40.0 - 120.0, 0.0, 0.0), 0.0)
		starts.append(xform)
		planes.append(_spawn(LAND_PLANES[i], xform, false) as Airplane)
	await physics_frames(200)
	for i in planes.size():
		var plane := planes[i]
		var who := plane.data.display_name
		assert_eq(plane.gear_contacts, plane._wheels.size(), "%s : toutes ses roues au sol" % who)
		assert_true(plane.sleeping, "%s : garé, il dort" % who)
		assert_true(plane.global_position.distance_to(starts[i].origin) < 0.25, "%s : il n'a pas bougé (%s)" % [who, plane.global_position - starts[i].origin])
		assert_true(plane.global_basis.y.dot(starts[i].basis.y) > 0.995, "%s : dans son assiette" % who)
		assert_almost(plane.health, 1.0, 0.001, "%s : intact" % who)


func test_every_plane_takes_off_cruises_and_brakes() -> void:
	_box(Vector3(1200.0, 1.0, 6000.0), Vector3(0.0, -0.5, 0.0))
	var planes: Array[Airplane] = []
	for i in LAND_PLANES.size():
		var data := load(DIR + LAND_PLANES[i] + ".tres") as VehicleData
		planes.append(_spawn(LAND_PLANES[i], PlaneModel.parked_transform(data, Vector3(i * 60.0 - 180.0, 0.0, 2800.0), 0.0)) as Airplane)
	await physics_frames(20)
	for plane in planes:
		plane.auto_yaw = true
		plane.input_move = Vector3.FORWARD
		plane.input_power = 0.6
	# Roulage puis freins : aucun ne passe sur le nez.
	await physics_frames(300)
	for plane in planes:
		assert_true(plane.speed > 4.0, "%s : il roule (%.1f m/s)" % [plane.data.display_name, plane.speed])
		plane.input_power = 0.0
	await physics_frames(420)
	for plane in planes:
		assert_true(plane.speed < 1.0, "%s : il freine (%.1f m/s)" % [plane.data.display_name, plane.speed])
		assert_true(plane.global_basis.y.y > 0.93, "%s : sans piquer du nez" % plane.data.display_name)
		plane.input_power = 1.0
	await physics_frames(1300)
	for plane in planes:
		var who := plane.data.display_name
		assert_true(plane.global_position.y > 8.0, "%s : en l'air (%.1f m, %.0f km/h)" % [who, plane.global_position.y, plane.airspeed * 3.6])
		assert_false(plane.stalled, "%s : sans décrocher" % who)
		assert_true(plane.health > 0.99, "%s : intact (%.2f)" % [who, plane.health])
		assert_true(plane.global_basis.y.y > 0.85, "%s : à plat" % who)


func test_tandem_has_two_rotors_turning_against_each_other() -> void:
	_box(Vector3(200.0, 1.0, 200.0), Vector3(0.0, -0.5, 0.0))
	var heli := _spawn("camello", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0))) as Helicopter
	assert_eq(heli._rotor_nodes.size(), 2, "deux rotors")
	assert_true(heli._tail_node == null, "pas de rotor de queue")
	assert_eq((_spawn("colibri", Transform3D(Basis.IDENTITY, Vector3(40.0, 0.05, 0.0))) as Helicopter)._rotor_nodes.size(), 1, "un seul rotor ailleurs")
	await physics_frames(240)
	heli.input_climb = 1.0
	await physics_frames(240)
	assert_true(heli.global_position.y > 5.0, "il monte (%.1f m)" % heli.global_position.y)
	assert_true(heli.global_basis.y.y > 0.98, "à plat")
	heli.rotor = 1.0
	heli._blade_angle = 0.0
	heli._process(0.01)
	assert_true(heli._rotor_nodes[0].rotation.y * (heli._rotor_nodes[1].rotation.y - PI * 0.5) < 0.0, "à contresens")


func test_seaplane_moors_takes_off_from_water_and_lands_back() -> void:
	_sea()
	var plane := _spawn("pato_borracho", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 85.0)), false) as Seaplane
	await physics_frames(240)
	assert_true(plane.moored, "sans pilote, il mouille")
	assert_almost(plane.submerged, 0.0, 0.01, "il ne coule pas")
	assert_true(absf(plane.global_position.y) < 0.6, "sur ses flotteurs (%.2f m)" % plane.global_position.y)
	assert_true(plane.global_basis.y.y > 0.98, "à plat")
	var at := plane.global_position
	await physics_frames(120)
	assert_true(Vector2(plane.global_position.x - at.x, plane.global_position.z - at.z).length() < 0.1, "il ne dérive pas")
	var pilot := Node.new()
	add_node(pilot)
	plane.set_driver(pilot)
	assert_false(plane.moored, "largué")
	plane.auto_yaw = true
	plane.input_move = Vector3.FORWARD
	plane.input_power = 1.0
	var liftoff := 0.0
	for i in 120:
		await physics_frames(10)
		if liftoff == 0.0 and plane.global_position.y > 2.0:
			liftoff = plane.airspeed
		if plane.global_position.y > 8.0:
			break
	assert_true(plane.global_position.y > 8.0, "il décolle de l'eau (%.1f m, %.0f km/h)" % [plane.global_position.y, plane.airspeed * 3.6])
	assert_true(plane.health > 0.99, "intact")
	# Gaz coupés, il redescend et se pose sur l'eau.
	plane.input_power = 0.0
	plane.input_climb = -0.6
	for i in 120:
		await physics_frames(10)
		if plane.afloat > 0:
			break
	assert_true(plane.afloat > 0, "de retour sur l'eau")
	plane.input_climb = 0.0
	await physics_frames(600)
	assert_true(plane.speed < 4.0, "l'eau le freine (%.1f m/s)" % plane.speed)
	assert_true(plane.health > 0.9 and not plane.is_wrecked(), "sans casse (%.2f)" % plane.health)


func test_swimmer_boards_the_seaplane_and_gets_out() -> void:
	_sea()
	var plane := _spawn("pato_borracho", Transform3D(Basis.IDENTITY, Vector3.ZERO), false) as Seaplane
	await physics_frames(200)
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = Vector3(-3.2, -0.8, 0.5)
	add_node(player)
	await physics_frames(60)
	assert_true(player.is_swimming(), "elle nage à côté")
	assert_true(player.boat_near() == plane, "l'hydravion est à portée")
	player.enter_vehicle(plane)
	await physics_frames(10)
	assert_true(player.vehicle == plane, "aux commandes")
	player.exit_vehicle()
	await physics_frames(60)
	assert_true(player.vehicle == null, "descendue")
	assert_true(player.global_position.distance_to(plane.global_position) < 8.0, "juste à côté")


func test_wrecked_seaplane_sinks() -> void:
	_sea()
	var plane := _spawn("pato_borracho", Transform3D(Basis.IDENTITY, Vector3.ZERO)) as Seaplane
	await physics_frames(60)
	plane.health = 0.0
	plane.set_driver(null)
	await physics_frames(500)
	assert_true(plane.global_position.y < -1.5, "l'épave coule (%.1f m)" % plane.global_position.y)


func test_spots_are_clear_and_every_craft_is_on_the_island() -> void:
	var map := SeaTests._map()
	var files := {}
	var spots := AircraftSpots.spots_of(map)
	for spot in spots:
		files[spot["file"]] = true
	for path in VehicleCatalog.AIR_PATHS:
		var file := path.get_file().get_basename()
		if file != "halcon_policia":
			assert_true(files.has(file), "%s : on la trouve sur l'île" % file)
	for i in spots.size():
		for j in i:
			var a: Vector3 = spots[i]["position"]
			var b: Vector3 = spots[j]["position"]
			assert_true(a.distance_to(b) > 12.0, "%s et %s ne se touchent pas" % [spots[i]["file"], spots[j]["file"]])
	for spot: Dictionary in map.aircraft_spots:
		var data := VehicleCatalog.aircraft(spot["file"])
		var at: Vector3 = spot["position"]
		var name := data.display_name
		if spot.get("afloat", false):
			assert_false(map.is_land(at.x, at.z), "%s : à l'eau" % name)
			for boat: Dictionary in map.marina["boats"]:
				assert_true((boat["position"] as Vector3).distance_to(at) > 9.0, "%s : loin des bateaux amarrés" % name)
			continue
		if spot.get("where") == &"toit":
			continue  # sur un immeuble (test_aircraft_life)
		var reach := (data.wingspan * 0.5 if data.is_plane() else data.rotor_radius) + 0.5
		assert_true(map.road_clearance_at(at.x, at.z).x > 4.0, "%s : pas sur une route" % name)
		for step in 16:
			var p := Vector2(at.x, at.z) + Vector2.from_angle(TAU * step / 16.0) * minf(reach, 6.0)
			assert_true(absf(map.ground_at(p.x, p.y) - at.y) < 0.8, "%s : terrain plat (%.2f)" % [name, map.ground_at(p.x, p.y) - at.y])
		for palm in map.palms:
			var trunk := palm.origin
			assert_true(Vector2(trunk.x - at.x, trunk.z - at.z).length() > reach, "%s : pas de palmier dans les ailes" % name)


func test_jet_has_its_own_sound() -> void:
	var jet := load(DIR + "flecha_dorada.tres") as VehicleData
	assert_true(jet.is_jet(), "un jet")
	assert_false((load(DIR + "gaviota.tres") as VehicleData).is_jet(), "pas une avionnette")
	var synth := EngineLoops._engine(jet, 7)
	assert_true(synth is JetSynth, "un réacteur")
	synth.throttle = 1.0
	synth.rpm = jet.redline_rpm
	var out := PackedVector2Array()
	synth.render(4000, out)
	var loud := 0.0
	for s in out:
		loud = maxf(loud, absf(s.x))
	assert_between(loud, 0.1, 1.0, "on l'entend")
