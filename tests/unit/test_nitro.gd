extends TestSuite
## Nitro (Bitume 4/6) : pièce chez Fredo, charges et recharge, poussée
## seulement roues au sol, rien sans la pièce, bonus des cascades, HUD, son.

const SEDAN := "res://data/vehicles/sedanita.tres"


func cleanup() -> void:
	GameState.new_game()
	super()


func _ground() -> void:
	var body := StaticBody3D.new()
	body.set_meta(Surfaces.META_KEY, Surfaces.Type.ASPHALT)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(800, 2, 800)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_node(body)


func _spawn(at := Vector3(0, 0.3, 0)) -> Vehicle:
	var v := Vehicle.create(load(SEDAN))
	v.position = at
	add_node(v)
	return v


func _fit(v: Vehicle) -> Nitro:
	var t := v.tuning.duplicate_tuning() if v.tuning else VehicleTuning.new()
	t.nitro = true
	v.retune(t)
	return Nitro.of(v)


func test_part_at_fredo() -> void:
	var t := VehicleTuning.new()
	assert_eq(int(t.next_option(VehicleTuning.NITRO, load(SEDAN))[2]), VehicleTuning.NITRO_PRICE)
	t.set_level(VehicleTuning.NITRO, 1)
	assert_false(t.is_stock())
	assert_true(t.next_option(VehicleTuning.NITRO, load(SEDAN)).is_empty(), "une seule fois")
	assert_eq(t.value(), VehicleTuning.NITRO_PRICE)
	assert_true(VehicleTuning.from_dict(t.to_dict()).nitro, "gardé dans le garage")
	assert_false(VehicleTuning.from_dict({}).nitro, "vieille fiche : pas de nitro")
	GameState.money = 10000
	var shop := Workshop.new()
	var v := _spawn()
	assert_true(Nitro.of(v) == null, "rien avant")
	assert_true(shop.tune(v, VehicleTuning.NITRO)[0])
	assert_eq(GameState.money, 10000 - VehicleTuning.NITRO_PRICE)
	assert_true(Nitro.of(v) != null, "monté : le nœud est là")
	assert_true(WorkshopMenu.part_text(v, VehicleTuning.NITRO).contains("au maximum"))
	shop.free()


func test_no_part_no_nitro() -> void:
	var v := _spawn()
	var t := VehicleTuning.new()
	t.engine = 2
	v.retune(t)
	assert_true(Nitro.of(v) == null, "moteur seul : pas de nitro")
	_fit(v)
	assert_true(Nitro.of(v) != null)
	v.retune(null)
	await physics_frames(1)
	assert_true(Nitro.of(v) == null, "pièces démontées : plus de nitro")
	assert_true(Nitro.of(null) == null)


func test_charges_and_recharge() -> void:
	var v := _spawn()
	var n := _fit(v)
	n.set_physics_process(false)
	assert_eq(n.charges, Nitro.CHARGES)
	assert_true(n.fire(), "première charge")
	assert_true(n.is_burning())
	assert_false(n.fire(), "pas deux à la fois")
	n._physics_process(Nitro.BURN_TIME + 0.01)
	assert_false(n.is_burning(), "éteint au bout de la charge")
	assert_true(n.fire())
	n._physics_process(Nitro.BURN_TIME + 0.01)
	assert_true(n.fire())
	n._physics_process(Nitro.BURN_TIME + 0.01)
	assert_eq(n.charges, 0)
	assert_false(n.fire(), "plus de charge")
	# Une charge revient au bout de RECHARGE s depuis la première lancée.
	var spent := 3.0 * (Nitro.BURN_TIME + 0.01)
	n._physics_process(Nitro.RECHARGE - spent - 0.1)
	assert_eq(n.charges, 0, "pas encore")
	n._physics_process(0.2)
	assert_eq(n.charges, 1, "une revenue")
	n._physics_process(Nitro.RECHARGE)
	n._physics_process(Nitro.RECHARGE)
	assert_eq(n.charges, Nitro.CHARGES, "toutes revenues, une par une")
	n._physics_process(Nitro.RECHARGE)
	assert_eq(n.charges, Nitro.CHARGES, "jamais plus de trois")
	v.health = 0.0
	assert_false(n.fire(), "pas sur une épave")


func test_thrust_only_on_the_ground() -> void:
	var v := _spawn()
	var n := _fit(v)
	n.set_physics_process(false)
	assert_eq(n.thrust(10.0, true), 0.0, "éteint : rien")
	n.fire()
	assert_true(n.thrust(10.0, true) > v.mass * 5.0, "roues au sol : ça pousse")
	assert_eq(n.thrust(10.0, false), 0.0, "en l'air : rien")
	assert_eq(n.thrust(n.top_speed(), true), 0.0, "rien au-delà de la vitesse visée")
	assert_almost(n.top_speed(), v.data.top_speed_kmh / 3.6 * Nitro.TOP_BONUS, 0.01)


func test_nitro_goes_faster() -> void:
	_ground()
	var plain := _spawn(Vector3(-6, 0.3, 0))
	var boosted := _spawn(Vector3(6, 0.3, 0))
	await physics_frames(20)
	var t := VehicleTuning.new()
	t.nitro = true
	plain.retune(t)
	boosted.retune(t.duplicate_tuning())
	for v in [plain, boosted]:
		v.input_handbrake = false
		v.input_throttle = 1.0
	await physics_frames(60)
	assert_true(Nitro.of(boosted).fire())
	await physics_frames(150)
	assert_true(boosted.speed > plain.speed + 4.0, "une charge : bien plus vite (%.1f contre %.1f m/s)" % [boosted.speed, plain.speed])


func test_stunt_bonus_once_per_charge() -> void:
	var s := StuntScore.new()
	add_node(s)
	s.set_physics_process(false)
	var v := _spawn(Vector3(0, 50, 0))
	v.freeze = true
	var n := _fit(v)
	n.set_physics_process(false)
	s._watch(v)
	s.trick(StuntScore.NEAR_MISS, 100.0)
	assert_eq(s.points, 100.0, "sans nitro : pas de bonus")
	n.fire()
	s.trick(StuntScore.NEAR_MISS, 100.0)
	assert_eq(s.points, 200.0 + StuntScore.NITRO_POINTS, "sous nitro : bonus")
	assert_eq(s.last_figure, StuntScore.NITRO)
	s.trick(StuntScore.NEAR_MISS, 100.0)
	assert_eq(s.points, 300.0 + StuntScore.NITRO_POINTS, "une fois par charge")
	n._physics_process(Nitro.BURN_TIME + 0.01)
	n.fire()
	s.trick(StuntScore.COPS, 100.0)
	assert_eq(s.points, 400.0 + 2.0 * StuntScore.NITRO_POINTS, "nouvelle charge : nouveau bonus")


func test_hud_text_camera_and_sound() -> void:
	var v := _spawn()
	var n := _fit(v)
	n.set_physics_process(false)
	assert_eq(n.button_text(), "NITRO ●●●")
	n.fire()
	assert_eq(n.button_text(), "¡ NITRO ! ●●○")
	var rig := CameraRig.new()
	assert_eq(rig.fov_kick_now(), 0.0)
	rig.fov_kick(Nitro.FOV_KICK, 0.1)
	assert_eq(rig.fov_kick_now(), Nitro.FOV_KICK)
	rig._fov_kick_left = 0.0
	assert_eq(rig.fov_kick_now(), 0.0, "fini")
	rig.free()
	var sound := SoundKit.get_sound(&"nitro")
	assert_almost(sound.get_length(), SoundKit.NITRO_TIME, 0.05, "le souffle dure une charge")
	assert_true(SoundKit.SHORT.has(&"nitro"), "préparé au chargement")
