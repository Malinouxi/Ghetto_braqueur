extends TestSuite
## Hélicoptère (J7) : le rotor se lance avant de porter ; en vol, il tient son
## altitude, va là où on pousse en penchant et s'y tourne tout seul (un
## joystick), ou tourne et glisse à la demande (deux joysticks) ; il s'arrête
## seul ; il se pose en douceur et ne glisse pas au sol ; une épave tombe et le
## crash éjecte la pilote ; les pales fauchent ceux qu'elles traversent (pas
## ceux qui passent dessous) et tapent les murs ; les hélistations remettent
## leur hélicoptère en place (AircraftSpots).

const COLIBRI := "res://data/aircraft/colibri.tres"


class FakeTarget:
	extends Node3D
	var hits := 0

	func is_target_valid() -> bool:
		return hits == 0

	func can_take_hit() -> bool:
		return hits == 0

	func aim_point() -> Vector3:
		return global_position + Vector3.UP

	func hit_capsule() -> Array:
		return [global_position + Vector3.UP * 0.25, global_position + Vector3.UP * 1.55, 0.3]

	func is_threat() -> bool:
		return false

	func take_hit(_amount: float, _from: Vector3, _direction: Vector3, _weapon: WeaponData) -> bool:
		hits += 1
		return true


func cleanup() -> void:
	InputRouter.touch_move = Vector2.ZERO
	InputRouter.touch_tilt = Vector2.ZERO
	for action: StringName in [&"interact", &"fly_up", &"fly_down"]:
		Input.action_release(action)
	Settings.fly_scheme = Settings.FlyScheme.ONE_STICK
	super.cleanup()


func _ground() -> void:
	_box(Vector3(600.0, 1.0, 600.0), Vector3(0.0, -0.5, 0.0))


func _box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_node(body)


## Un hélicoptère avec un pilote quelconque ; `running` : rotor déjà lancé.
func _heli(at: Vector3, running := true) -> Helicopter:
	var heli := Helicopter.create_heli(load(COLIBRI))
	heli.position = at
	add_node(heli)
	var pilot := Node.new()
	add_node(pilot)
	heli.set_driver(pilot)
	if running:
		heli.rotor = 1.0
	return heli


func _player(at: Vector3) -> Player:
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = at
	add_node(player)
	return player


func _heading(heli: Helicopter) -> Vector3:
	var f := -heli.global_basis.z
	f.y = 0.0
	return f.normalized()


func test_catalog_seat_and_debug_list() -> void:
	var helis := 0
	for path in VehicleCatalog.AIR_PATHS:
		var data := load(path) as VehicleData
		assert_true(data != null and data.is_aircraft(), "%s vole" % path)
		if not data.is_heli():
			continue
		helis += 1
		assert_false(data.is_boat(), "%s ne flotte pas" % data.display_name)
		assert_true(VehicleCatalog.instantiate(data) is Helicopter, "%s : un Helicopter" % data.display_name)
		var seat := TrafficCar.seat_position(data)
		assert_between(seat.y, data.ground_clearance - 0.3, data.ground_clearance + data.body_size.y, "%s : assise dans la cabine" % data.display_name)
		assert_true(data.rotor_height > data.ground_clearance + data.body_size.y, "%s : rotor au-dessus de la cabine" % data.display_name)
		assert_true(path in VehicleCatalog.debug_paths(), "%s au menu de debug" % data.display_name)
	assert_true(helis >= 1, "au moins un hélicoptère")
	for data in VehicleCatalog.load_all():
		assert_false(data.is_aircraft(), "%s roule (jamais tiré dans la circulation)" % data.display_name)


func test_rotor_spins_up_before_it_lifts() -> void:
	_ground()
	var heli := _heli(Vector3(0.0, 0.05, 0.0), false)
	heli.input_climb = 1.0
	await physics_frames(60)
	assert_between(heli.rotor, 0.25, 0.45, "le rotor se lance (%.2f)" % heli.rotor)
	assert_true(heli.global_position.y < 0.4, "pas encore en l'air")
	assert_true(heli.landed, "posé")
	await physics_frames(180)
	assert_almost(heli.rotor, 1.0, 0.001, "lancé")
	assert_true(heli.global_position.y > 2.5, "il décolle (%.1f m)" % heli.global_position.y)
	assert_false(heli.landed, "en l'air")


func test_hovers_flies_where_pushed_turns_and_stops() -> void:
	_ground()
	var heli := _heli(Vector3(0.0, 30.0, 0.0))
	await physics_frames(60)
	assert_between(heli.global_position.y, 28.5, 31.5, "il tient son altitude")
	assert_true(absf(heli.linear_velocity.y) < 1.0, "sans monter ni descendre")
	heli.input_move = Vector3.RIGHT
	await physics_frames(90)
	assert_true(heli.global_basis.y.x > 0.05, "il penche vers où il va")
	await physics_frames(210)
	assert_true(heli.linear_velocity.x > 18.0, "il va là où on pousse (%.1f m/s)" % heli.linear_velocity.x)
	assert_true(_heading(heli).x > 0.85, "et s'y est tourné tout seul")
	assert_between(heli.global_position.y, 26.0, 34.0, "à la même altitude")
	heli.input_move = Vector3.ZERO
	await physics_frames(420)
	assert_true(Vector2(heli.linear_velocity.x, heli.linear_velocity.z).length() < 3.0, "il s'arrête tout seul")
	assert_true(heli.global_basis.y.y > 0.97, "à plat")


func test_two_sticks_yaw_and_slide() -> void:
	_ground()
	var heli := _heli(Vector3(0.0, 20.0, 0.0))
	heli.auto_yaw = false
	heli.input_yaw = 1.0
	await physics_frames(60)
	assert_true(heli.angular_velocity.y < -0.6, "il tourne à droite (%.2f rad/s)" % heli.angular_velocity.y)
	heli.input_yaw = 0.0
	await physics_frames(60)
	var heading := _heading(heli)
	var right := heli.global_basis.x
	right.y = 0.0
	heli.input_move = right.normalized()
	await physics_frames(180)
	assert_true(heli.linear_velocity.dot(right.normalized()) > 8.0, "il glisse de côté")
	assert_true(_heading(heli).dot(heading) > 0.97, "sans tourner")


func test_lands_softly_and_stays_put() -> void:
	_ground()
	var heli := _heli(Vector3(0.0, 14.0, 0.0))
	heli.input_climb = -1.0
	for i in 60:
		await physics_frames(10)
		if heli.landed:
			break
	assert_true(heli.landed, "posé")
	assert_true(heli.health > 0.97, "en douceur (%.2f)" % heli.health)
	heli.input_climb = 0.0
	heli.input_move = Vector3.RIGHT
	await physics_frames(60)
	assert_true(Vector2(heli.linear_velocity.x, heli.linear_velocity.z).length() < 0.5, "il ne glisse pas au sol")
	assert_true(heli.landed, "et reste posé")


func test_wreck_falls_and_the_crash_throws_her_out() -> void:
	_ground()
	GameState.heal(GameState.MAX_HEALTH)
	var player := _player(Vector3(0.0, 1.0, 20.0))
	var heli := Helicopter.create_heli(load(COLIBRI))
	heli.position = Vector3(0.0, 28.0, 0.0)
	add_node(heli)
	await physics_frames(2)
	player.enter_vehicle(heli)
	heli.rotor = 1.0
	await physics_frames(30)
	heli.damage(heli.health)
	for i in 40:
		await physics_frames(10)
		if player.vehicle == null:
			break
	assert_true(heli.is_wrecked(), "une épave")
	assert_true(player.vehicle == null, "la pilote est éjectée")
	assert_true(GameState.health < GameState.MAX_HEALTH, "et blessée")
	GameState.heal(GameState.MAX_HEALTH)


func test_blades_cut_through_people_but_not_under_them() -> void:
	_ground()
	var heli := _heli(Vector3(0.0, 10.0, 0.0))
	await physics_frames(2)
	var hub := heli.hub_position()
	var victim := FakeTarget.new()
	victim.position = Vector3(hub.x + 2.5, hub.y - 1.0, hub.z)
	add_node(victim)
	victim.add_to_group(Combat.TARGET_GROUP)
	var below := FakeTarget.new()
	below.position = Vector3(hub.x - 2.0, hub.y - 3.4, hub.z)
	add_node(below)
	below.add_to_group(Combat.TARGET_GROUP)
	await physics_frames(10)
	assert_eq(victim.hits, 1, "fauché par les pales")
	assert_true(heli.blade_victims >= 1, "compté")
	assert_eq(below.hits, 0, "on passe sous le rotor sans danger")
	# La tranche dangereuse suit le disque.
	assert_true(Helicopter.blade_crosses(Vector3(3.0, -1.0, 0.0), Vector3(3.0, 0.5, 0.0), 0.3, 4.0), "en travers du disque")
	assert_false(Helicopter.blade_crosses(Vector3(5.0, -1.0, 0.0), Vector3(5.0, 0.5, 0.0), 0.3, 4.0), "hors de portée")
	assert_false(Helicopter.blade_crosses(Vector3(1.0, -3.0, 0.0), Vector3(1.0, -1.2, 0.0), 0.3, 4.0), "dessous")


func test_blades_strike_a_wall_and_bounce_off() -> void:
	_ground()
	var heli := _heli(Vector3(0.0, 10.0, 0.0))
	_box(Vector3(2.0, 30.0, 20.0), Vector3(4.0, 15.0, 0.0))
	for i in 30:
		await physics_frames(2)
		if heli.strikes > 0:
			break
	assert_true(heli.strikes >= 1, "les pales tapent le mur")
	assert_true(heli.health < 1.0, "ça l'abîme")
	await physics_frames(20)
	assert_true(heli.global_position.x < -0.3, "il est repoussé (%.2f)" % heli.global_position.x)


func test_touch_layouts_for_flying() -> void:
	var one := TouchControls.layout_for(true, Settings.DriveScheme.JOYSTICK, false, false, true, Settings.FlyScheme.ONE_STICK)
	var actions := (one["buttons"] as Array).map(func(b: Dictionary) -> StringName: return b["action"])
	for action: StringName in [&"fly_up", &"fly_down", &"interact"]:
		assert_true(action in actions, "un joystick : %s" % action)
	assert_true(one["joystick"], "joystick à gauche")
	assert_false(one.get("right_stick", false), "la caméra à droite")
	var two := TouchControls.layout_for(true, Settings.DriveScheme.BUTTONS, false, false, true, Settings.FlyScheme.TWO_STICKS)
	assert_true(two["joystick"] and two["right_stick"], "deux joysticks")
	assert_eq((two["buttons"] as Array).size(), 1, "et « Sortir »")


func test_player_flies_with_one_or_two_sticks() -> void:
	_ground()
	var player := _player(Vector3(0.0, 1.0, 10.0))
	var heli := Helicopter.create_heli(load(COLIBRI))
	heli.position = Vector3(0.0, 0.05, 0.0)
	add_node(heli)
	await physics_frames(2)
	player.enter_vehicle(heli)
	player.camera_rig.yaw = PI * 0.5
	InputRouter.touch_move = Vector2(0.0, -1.0)
	Input.action_press(&"fly_up")
	await physics_frames(2)
	assert_true(heli.input_move.distance_to(Vector3(-1.0, 0.0, 0.0)) < 0.05, "devant la caméra (%s)" % heli.input_move)
	assert_almost(heli.input_climb, 1.0, 0.01, "« Monter »")
	assert_true(heli.auto_yaw, "il se tourne tout seul")
	Input.action_release(&"fly_up")
	Settings.fly_scheme = Settings.FlyScheme.TWO_STICKS
	InputRouter.touch_move = Vector2(0.4, -1.0)
	InputRouter.touch_tilt = Vector2(0.0, -1.0)
	await physics_frames(2)
	assert_false(heli.auto_yaw, "deux joysticks : lacet à la main")
	assert_true(heli.input_climb > 0.9, "joystick gauche vers le haut : il monte")
	assert_almost(heli.input_yaw, 0.4, 0.05, "et tourne")
	assert_true(heli.input_move.dot(-heli.global_basis.z) > 0.95, "joystick droit : il avance")


func test_jumping_out_in_flight() -> void:
	_ground()
	var player := _player(Vector3(0.0, 1.0, 10.0))
	var heli := Helicopter.create_heli(load(COLIBRI))
	heli.position = Vector3(0.0, 20.0, 0.0)
	add_node(heli)
	await physics_frames(2)
	player.enter_vehicle(heli)
	heli.rotor = 1.0
	await physics_frames(10)
	player.exit_vehicle()
	assert_true(player.vehicle == null, "elle saute")
	assert_true(player.global_position.y > 15.0, "à côté de la porte, en l'air (%.1f m)" % player.global_position.y)
	await physics_frames(60)
	assert_true(heli.rotor < 1.0, "sans pilote, le rotor ralentit")


func test_aircraft_spots_put_the_helicopter_back() -> void:
	var map := IslandMap.new()
	map.helipads = [{"site": &"aerodrome", "position": Vector3(10.0, 0.0, 10.0), "yaw": 0.0, "radius": 5.0,
			"heli": "colibri", "painted": true}]
	_ground()
	var pads := AircraftSpots.new()
	pads.map = map
	add_node(pads)
	var heli := pads.crafts[0]
	assert_true(heli != null and heli.data.is_heli(), "un hélicoptère sur l'aire")
	assert_true(heli.global_position.distance_to(Vector3(10.0, 0.0, 10.0)) < 1.0, "posé dessus")
	heli.global_position = Vector3(200.0, 1.0, 0.0)
	pads.refresh(0, Vector3(10.0, 0.0, 30.0))
	assert_true(pads.crafts[0] == heli, "elle est tout près : on n'y touche pas")
	pads.refresh(0, Vector3(5000.0, 0.0, 5000.0))
	assert_true(pads.crafts[0] != heli, "elle est loin : un autre, sur l'aire")
	assert_true(pads.crafts[0].global_position.distance_to(Vector3(10.0, 0.0, 10.0)) < 1.0, "remis en place")
