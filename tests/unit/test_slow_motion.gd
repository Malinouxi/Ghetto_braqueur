extends TestSuite
## Ralenti et arrêts sur image (Bitume 2/6) : priorités, durées en temps réel,
## arrêt sur image espacé, pas deux ralentis de cinéma coup sur coup, menu
## Debug, explosions près d'elle, dernier gangster, caméra de saut.

const SEDAN := "res://data/vehicles/sedanita.tres"


func test_priorities_and_release() -> void:
	SlowMotion.reset()
	SlowMotion.request(&"a", 0.4, 10.0, 20)
	SlowMotion.request(&"b", 0.3, 10.0, 10)
	assert_almost(Engine.time_scale, 0.4, 0.001, "la plus forte priorité")
	SlowMotion.request(&"c", 0.2, 10.0, 20)
	assert_almost(Engine.time_scale, 0.2, 0.001, "à priorité égale, la plus lente")
	SlowMotion.release(&"a")
	SlowMotion.release(&"c")
	assert_almost(Engine.time_scale, 0.3, 0.001, "il reste b")
	assert_true(SlowMotion.is_slowed())
	SlowMotion.release(&"b")
	assert_eq(Engine.time_scale, 1.0, "vitesse normale")
	assert_false(SlowMotion.is_slowed())


func test_durations_are_real_time() -> void:
	SlowMotion.reset()
	SlowMotion.request(&"court", 0.4, 0.02)
	SlowMotion.request(&"long", 0.5, 10.0)
	SlowMotion.update()
	assert_almost(Engine.time_scale, 0.4, 0.001, "pas encore fini")
	OS.delay_msec(40)
	SlowMotion.update()
	assert_almost(Engine.time_scale, 0.5, 0.001, "le court est fini")
	SlowMotion.reset()
	assert_eq(Engine.time_scale, 1.0)


func test_hit_stop() -> void:
	SlowMotion.reset()
	assert_true(SlowMotion.hit_stop(60.0), "arrêt sur image")
	assert_almost(Engine.time_scale, SlowMotion.HIT_STOP_SCALE, 0.001)
	assert_eq(AudioServer.playback_speed_scale, 1.0, "le son ne change pas")
	assert_false(SlowMotion.hit_stop(60.0), "pas deux de suite")
	OS.delay_msec(80)
	SlowMotion.update()
	assert_eq(Engine.time_scale, 1.0, "fini")
	SlowMotion.request(&"cinema", 0.4, 1.0)
	assert_true(AudioServer.playback_speed_scale < 1.0, "son plus grave pendant un ralenti")
	SlowMotion.reset()
	assert_eq(AudioServer.playback_speed_scale, 1.0)


func test_cinema_cooldown() -> void:
	SlowMotion.reset()
	assert_true(SlowMotion.request(&"explosion", 0.35, 0.8, 10, true), "premier ralenti")
	assert_false(SlowMotion.request(&"dernier", 0.3, 1.0, 10, true), "pas pendant un autre")
	SlowMotion.release(&"explosion")
	assert_false(SlowMotion.request(&"dernier", 0.3, 1.0, 10, true), "pas juste après")
	assert_true(SlowMotion.request(&"saut", 0.4, 1.0, 20), "les sauts uniques ne sont pas limités")


func test_debug_slow_motion_wins() -> void:
	SlowMotion.reset()
	SlowMotion.request(SlowMotion.DEBUG, 0.3, INF, SlowMotion.DEBUG_PRIORITY)
	SlowMotion.request(&"saut", 0.4, 1.0, 20)
	assert_almost(Engine.time_scale, 0.3, 0.001, "le menu Debug passe avant")
	assert_false(SlowMotion.hit_stop(60.0), "pas d'arrêt sur image en ralenti Debug")
	SlowMotion.release(&"saut")
	assert_false(SlowMotion.is_slowed(), "le menu Debug ne compte pas comme un ralenti")
	SlowMotion.release(SlowMotion.DEBUG)
	assert_eq(Engine.time_scale, 1.0)


func test_stunt_jump_uses_slow_motion() -> void:
	SlowMotion.reset()
	var jumps := StuntJumps.new()
	add_node(jumps)
	jumps._start_slow_motion()
	assert_true(SlowMotion.has(StuntJumps.SLOW_ID), "le saut unique passe par SlowMotion")
	assert_almost(Engine.time_scale, StuntJumps.SLOW_MOTION, 0.001)
	jumps._disarm()
	assert_eq(Engine.time_scale, 1.0, "fini à l'atterrissage")


func test_explosion_near_her_slows_down() -> void:
	SlowMotion.reset()
	var ticker := SlowMotion.Ticker.new()
	add_node(ticker)
	var her := Node3D.new()
	her.add_to_group(&"player")
	add_node(her)
	var far := Node3D.new()
	far.position = Vector3(SlowMotion.EXPLOSION_RANGE + 20.0, 0, 0)
	add_node(far)
	EventBus.vehicle_exploded.emit(far)
	assert_false(SlowMotion.is_slowed(), "trop loin")
	var near := Node3D.new()
	near.position = Vector3(8, 0, 0)
	add_node(near)
	EventBus.vehicle_exploded.emit(near)
	assert_true(SlowMotion.has(&"explosion"), "tout près : ralenti")
	ticker.free()
	assert_eq(Engine.time_scale, 1.0, "remis à zéro à la sortie de l'île")


func test_last_gangster_down() -> void:
	SlowMotion.reset()
	var crew := GangCrew.new()
	add_node(crew)
	crew.on_member_hit(null, false)
	assert_false(SlowMotion.is_slowed(), "touché, pas tué")
	crew.on_member_hit(null, true)
	assert_true(SlowMotion.has(&"dernier"), "plus personne debout : ralenti")


func test_stunt_cam() -> void:
	var rig := CameraRig.new()
	var v := Vehicle.create(load(SEDAN))
	v.position = Vector3(0, 50, 0)
	v.freeze = true
	add_node(v)
	v.set_physics_process(false)
	assert_false(rig.stunt_cam_active())
	rig.stunt_cam(0.5)
	assert_true(rig.stunt_cam_active())
	for i in 20:
		rig._follow_vehicle(v, 0.02)
	var heading := atan2(-(-v.global_basis.z).x, -(-v.global_basis.z).z)
	assert_true(absf(angle_difference(heading, rig.yaw)) > deg_to_rad(60.0), "de côté")
	# Le reste du suivi a besoin de la vraie caméra : on s'arrête à la fin.
	for i in 40:
		if not rig.stunt_cam_active():
			break
		rig._follow_vehicle(v, 0.02)
	assert_false(rig.stunt_cam_active(), "finie")
	assert_true(rig._idle_time > rig.recenter_delay, "elle revient derrière")
	rig.free()


func test_big_air_calls_the_stunt_cam() -> void:
	var s := StuntScore.new()
	add_node(s)
	s.set_physics_process(false)
	var rig := CameraRig.new()
	s.camera = rig
	var v := Vehicle.create(load(SEDAN))
	v.position = Vector3(0, 50, 0)
	v.freeze = true
	add_node(v)
	v.set_physics_process(false)
	v.grounded_wheels = 0
	var now: Array[StringName] = []
	for i in 30:
		s._check_air(v, 1.0 / 60.0, now)
	assert_false(rig.stunt_cam_active(), "petit saut : caméra normale")
	for i in 40:
		s._check_air(v, 1.0 / 60.0, now)
	assert_true(rig.stunt_cam_active(), "grand saut : caméra de côté")
	rig.free()
