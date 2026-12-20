extends TestSuite
## Score de cascades (Bitume 1/6) : combo et multiplicateur, encaissement,
## plafond, choc qui casse tout, mission sans paiement, record ; chaque figure
## (drift, vol plané et atterrissage, deux roues, contresens, frôlé, entre deux
## flics, tonneau) ; affichage.

const IslandTests := preload("res://tests/unit/test_island.gd")
const SEDAN := "res://data/vehicles/sedanita.tres"


## En mission : les points comptent, rien n'est payé.
class MissionScore:
	extends StuntScore

	func _in_mission() -> bool:
		return true


func cleanup() -> void:
	GameState.new_game()
	super()


## Un score qui ne cherche pas l'héroïne (les tests appellent ses figures).
func _score(score: StuntScore = null) -> StuntScore:
	var s := score if score else StuntScore.new()
	add_node(s)
	# Après l'entrée dans l'arbre (Godot rallume le traitement au _ready).
	s.set_physics_process(false)
	return s


func test_combo_grows_and_pays() -> void:
	GameState.new_game()
	var s := _score()
	var paid: Array[int] = []
	s.cashed.connect(func(total: int, dollars: int, _record: bool) -> void: paid.append_array([total, dollars]))
	var money := GameState.money
	s.trick(StuntScore.NEAR_MISS, 100.0)
	assert_eq(s.multiplier, 1, "première figure : ×1")
	s.add_points(StuntScore.DRIFT, 30.0)
	s.add_points(StuntScore.DRIFT, 20.0)
	assert_eq(s.multiplier, 2, "le drift continue sans refaire monter")
	s.set_live([])
	s.add_points(StuntScore.DRIFT, 50.0)
	assert_eq(s.multiplier, 3, "un nouveau drift fait monter")
	s.set_live([])
	s.trick(StuntScore.COPS, 300.0)
	assert_eq(s.multiplier, 4)
	assert_eq(s.total(), 500 * 4, "points × multiplicateur")
	assert_eq(s.cash_in(), 200, "1 $ pour 10 points")
	assert_eq(GameState.money, money + 200, "payé")
	assert_eq(paid, [2000, 200], "signal d'encaissement")
	assert_eq(StuntScore.record(), 2000, "record noté")
	assert_eq(s.multiplier, 0, "combo remis à zéro")
	for i in 8:
		s.trick(StuntScore.NEAR_MISS, 10.0)
	assert_eq(s.multiplier, StuntScore.MAX_MULTIPLIER, "multiplicateur plafonné")


func test_payout_limits() -> void:
	assert_eq(StuntScore.dollars_for(StuntScore.MIN_TOTAL - 1), 0, "trop petit : rien")
	assert_eq(StuntScore.dollars_for(1000), 100)
	assert_eq(StuntScore.dollars_for(100000000), StuntScore.MAX_PAYOUT, "plafond")


func test_chain_timer_cashes_in() -> void:
	GameState.new_game()
	var s := _score()
	var money := GameState.money
	s.trick(StuntScore.NEAR_MISS, 100.0)
	s.add_points(StuntScore.DRIFT, 100.0)
	s.tick(StuntScore.CHAIN_TIME + 1.0)
	assert_eq(s.multiplier, 2, "pas d'encaissement tant qu'une figure dure")
	s.set_live([])
	s.tick(StuntScore.CHAIN_TIME * 0.5)
	assert_eq(s.multiplier, 2, "pas encore")
	s.tick(StuntScore.CHAIN_TIME * 0.6)
	assert_eq(s.multiplier, 0, "encaissé")
	assert_eq(GameState.money, money + 40, "200 × 2 = 400 points = 40 $")


func test_crash_breaks_the_combo() -> void:
	GameState.new_game()
	var s := _score()
	var lost: Array[int] = []
	s.broken.connect(func(total: int) -> void: lost.append(total))
	var money := GameState.money
	s.trick(StuntScore.NEAR_MISS, 100.0)
	s.trick(StuntScore.COPS, 300.0)
	s._on_impact(Vector3(0, -12.0, 2.0))
	assert_eq(s.multiplier, 2, "un atterrissage (choc vertical) ne casse rien")
	s._on_impact(Vector3(StuntScore.CRASH_FROM + 1.0, 0, 0))
	assert_eq(s.multiplier, 0, "un choc casse le combo")
	assert_eq(lost, [800], "perdu : 400 × 2")
	assert_eq(s.cash_in(), 0, "rien à encaisser")
	assert_eq(GameState.money, money, "rien payé")


func test_no_pay_during_missions() -> void:
	GameState.new_game()
	var s := _score(MissionScore.new())
	var money := GameState.money
	s.trick(StuntScore.ROADBLOCK, 500.0)
	s.trick(StuntScore.COPS, 300.0)
	assert_eq(s.cash_in(), 0, "rien en mission")
	assert_eq(GameState.money, money)
	assert_eq(StuntScore.record(), 1600, "le record compte quand même")


func test_small_combos_fade_silently() -> void:
	GameState.new_game()
	var s := _score()
	var events := 0
	s.cashed.connect(func(_t: int, _d: int, _r: bool) -> void: events += 1)
	s.add_points(StuntScore.DRIFT, 30.0)
	s.set_live([])
	assert_eq(s.cash_in(), 0)
	assert_eq(events, 0, "pas de bandeau pour 30 points")
	assert_eq(StuntScore.record(), 0, "pas de record pour si peu")


func test_drift_rate() -> void:
	var forward := Vector3(0, 0, -1)
	var at := func(deg: float, speed: float) -> Vector3:
		return forward.rotated(Vector3.UP, deg_to_rad(deg)) * speed
	assert_almost(StuntScore.drift_rate(at.call(30.0, 20.0), forward), StuntScore.DRIFT_RATE, 0.5, "30° : le barème")
	assert_eq(StuntScore.drift_rate(at.call(10.0, 20.0), forward), 0.0, "trop droit")
	assert_eq(StuntScore.drift_rate(at.call(30.0, 8.0), forward), 0.0, "trop lent")
	assert_eq(StuntScore.drift_rate(at.call(150.0, 20.0), forward), 0.0, "en marche arrière")
	assert_almost(StuntScore.drift_rate(at.call(80.0, 20.0), forward), StuntScore.DRIFT_RATE * 2.0, 0.5, "plafond ×2")
	assert_true(StuntScore.drift_rate(at.call(-45.0, 20.0), forward) > StuntScore.DRIFT_RATE, "dans les deux sens")


func test_two_wheels() -> void:
	var wheels: Array = []
	for i in 4:
		var w := Vehicle.Wheel.new()
		w.left = i % 2 == 0
		wheels.append(w)
	var tilt := deg_to_rad(25.0)
	(wheels[0] as Vehicle.Wheel).grounded = true
	(wheels[2] as Vehicle.Wheel).grounded = true
	assert_true(StuntScore.on_two_wheels(wheels, tilt), "deux roues du même côté")
	assert_false(StuntScore.on_two_wheels(wheels, deg_to_rad(5.0)), "pas assez penchée")
	(wheels[1] as Vehicle.Wheel).grounded = true
	assert_false(StuntScore.on_two_wheels(wheels, tilt), "trois roues au sol")
	(wheels[2] as Vehicle.Wheel).grounded = false
	assert_false(StuntScore.on_two_wheels(wheels, tilt), "une de chaque côté")


func test_wrong_way() -> void:
	assert_true(StuntScore.wrong_way([&"avenue", -3.0, 6.0], 20.0), "à gauche sur l'avenue")
	assert_false(StuntScore.wrong_way([&"avenue", 3.0, 6.0], 20.0), "sur sa voie")
	assert_false(StuntScore.wrong_way([&"avenue", -0.5, 6.0], 20.0), "au milieu")
	assert_false(StuntScore.wrong_way([&"avenue", -3.0, 6.0], 10.0), "trop lent")
	assert_false(StuntScore.wrong_way([&"piste", -3.0, 6.0], 20.0), "pas sur une piste")
	assert_false(StuntScore.wrong_way([], 20.0), "hors de la route")


func test_lane_side_on_a_real_avenue() -> void:
	var traffic := Traffic.new()
	traffic.map = IslandTests._map()
	add_node(traffic)
	var checked := 0
	for i in traffic.map.roads.size():
		var r := traffic.map.roads[i]
		if traffic._road_ok[i] == 0 or r.type != &"avenue" or r.length() < 80.0:
			continue
		var s := r.length() * 0.5
		var pose: Array = IslandBuilder.road_point(r, s)
		var center: Vector3 = pose[0]
		var along: Vector3 = pose[1]
		var right := Vector3(-along.z, 0.0, along.x)
		var good := traffic.lane_side(center + right * 2.5, along)
		var bad := traffic.lane_side(center - right * 2.5, along)
		var across := traffic.lane_side(center, right)
		assert_false(good.is_empty(), "%s : sur la chaussée" % r.name)
		if good.is_empty() or bad.is_empty():
			continue
		assert_true(float(good[1]) > 2.0, "%s : sur sa voie" % r.name)
		assert_true(float(bad[1]) < -2.0, "%s : en face" % r.name)
		assert_true(StuntScore.wrong_way(bad, 20.0), "%s : contresens" % r.name)
		assert_true(across.is_empty(), "%s : en travers, pas de sens" % r.name)
		checked += 1
	assert_true(checked >= 3, "plusieurs avenues")


func test_near_miss() -> void:
	GameState.new_game()
	var s := _score()
	s.track_pass(1, true, 0.6, 20.0)
	s.track_pass(1, true, 0.4, 20.0)
	assert_eq(s.multiplier, 0, "compté à la fin du passage")
	s.track_pass(1, false, INF, 0.0)
	assert_eq(s.multiplier, 1, "frôlé !")
	assert_almost(s.points, StuntScore.NEAR_POINTS)
	# La même voiture juste après : pas deux fois.
	s.track_pass(1, true, 0.5, 20.0)
	s.track_pass(1, false, INF, 0.0)
	assert_eq(s.multiplier, 1, "pas deux fois de suite")
	# Trop loin, trop lent : rien.
	s.track_pass(2, true, 2.5, 20.0)
	s.track_pass(2, false, INF, 0.0)
	s.track_pass(3, true, 0.5, 5.0)
	s.track_pass(3, false, INF, 0.0)
	assert_eq(s.multiplier, 1, "ni trop loin ni trop lent")
	# Un choc pendant le passage : perdu.
	s.track_pass(4, true, 0.5, 20.0)
	s.crash()
	s.track_pass(4, false, INF, 0.0)
	assert_eq(s.multiplier, 0, "accroché : pas de frôlé")


func test_between_two_cops() -> void:
	assert_true(StuntScore.between(Vector2(-2.2, 0.5), Vector2(2.4, -0.3)), "une de chaque côté")
	assert_false(StuntScore.between(Vector2(2.2, 0.5), Vector2(4.4, -0.3)), "du même côté")
	assert_false(StuntScore.between(Vector2(-4.0, 0.0), Vector2(4.0, 0.0)), "trop écartées")
	assert_false(StuntScore.between(Vector2(-2.0, 6.0), Vector2(2.0, 6.0)), "devant elle, pas encore")


func test_air_landing_and_roll() -> void:
	GameState.new_game()
	var s := _score()
	var v := Vehicle.create(load(SEDAN))
	v.position = Vector3(0, 50, 0)
	v.freeze = true
	add_node(v)
	v.set_physics_process(false)
	var now: Array[StringName] = []
	v.grounded_wheels = 0
	for i in 30:
		now.clear()
		s._check_air(v, 1.0 / 60.0, now)
	assert_eq(s.multiplier, 0, "0,5 s en l'air : pas encore")
	for i in 30:
		now.clear()
		s._check_air(v, 1.0 / 60.0, now)
	assert_true(now.has(StuntScore.AIR), "vol plané")
	assert_almost(s.points, StuntScore.AIR_RATE * 1.0, 1.0, "les premières secondes comptent")
	v.grounded_wheels = 4
	now.clear()
	s._check_air(v, 1.0 / 60.0, now)
	assert_eq(s.last_figure, StuntScore.LANDING, "atterrissage parfait")
	assert_almost(s.points, StuntScore.AIR_RATE * (1.0 + StuntScore.AIR_BONUS), 1.0, "bonus")
	# Un tonneau : un tour sur le côté, retombée sur les roues.
	var before := s.points
	v.grounded_wheels = 0
	v.angular_velocity = -v.global_basis.z * TAU
	for i in 60:
		s._check_air(v, 1.0 / 60.0, now)
	v.grounded_wheels = 4
	s._check_air(v, 1.0 / 60.0, now)
	assert_true(s.points >= before + StuntScore.ROLL_POINTS, "tonneau")


func test_drifting_sedan_scores() -> void:
	GameState.new_game()
	var ground := StaticBody3D.new()
	ground.set_meta(Surfaces.META_KEY, Surfaces.Type.ASPHALT)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 2, 600)
	shape.shape = box
	shape.position.y = -1.0
	ground.add_child(shape)
	add_node(ground)
	var s := _score()
	var v := Vehicle.create(load(SEDAN))
	v.position = Vector3(0, 0.3, 0)
	add_node(v)
	await physics_frames(30)
	v.linear_velocity = -v.global_basis.z * 22.0
	v.input_throttle = 1.0
	v.input_steer = 1.0
	v.input_handbrake = true
	var drifted := false
	for i in 120:
		await tree.physics_frame
		var now: Array[StringName] = []
		s._check_drift(v, 1.0 / 60.0, now)
		drifted = drifted or now.has(StuntScore.DRIFT)
	assert_true(drifted, "frein à main en virage : drift")
	assert_true(s.points > 20.0, "des points")


func test_crash_into_a_wall_breaks_the_combo() -> void:
	GameState.new_game()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 400)
	shape.shape = box
	shape.position.y = -1.0
	ground.add_child(shape)
	add_node(ground)
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(20, 4, 1)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.position = Vector3(0, 2, -40)
	add_node(wall)
	var s := _score()
	var v := Vehicle.create(load(SEDAN))
	v.position = Vector3(0, 0.3, 0)
	add_node(v)
	s._watch(v)
	await physics_frames(30)
	s.trick(StuntScore.NEAR_MISS, 100.0)
	s.chain_left = 60.0
	v.input_handbrake = false
	v.input_throttle = 1.0
	for i in 400:
		await tree.physics_frame
		if s.multiplier == 0:
			break
	assert_eq(s.multiplier, 0, "le mur a cassé le combo")
	s._watch(null)


func test_hud_texts() -> void:
	assert_eq(StuntHud.thousands(1240), "1 240")
	assert_eq(StuntHud.thousands(12), "12")
	assert_eq(StuntHud.thousands(1234567), "1 234 567")
	assert_eq(StuntHud.total_text(1240, 3), "1 240 × 3")
	var live: Array[StringName] = [StuntScore.DRIFT, StuntScore.WRONG_WAY]
	assert_eq(StuntHud.figures_text(live, StuntScore.NEAR_MISS), "DRIFT  ·  CONTRESENS")
	var none: Array[StringName] = []
	assert_eq(StuntHud.figures_text(none, StuntScore.NEAR_MISS), "FRÔLÉ !", "la dernière figure")
	# Les sons existent.
	assert_true(SoundKit.SHORT.has(&"cascade") and SoundKit.SHORT.has(&"caisse"))
