extends TestSuite
## Garage de Tío Fredo (J5) : état des voitures (chocs, balles, fumée, panne),
## atelier (réparer, repeindre et semer la police, revendre).

const SEDANITA := "res://data/vehicles/sedanita.tres"
const PATROL := "res://data/vehicles/patrulla.tres"
const TOW := "res://data/vehicles/grua_paco.tres"


func cleanup() -> void:
	GameState.new_game()
	super()


func _ground() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 400)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_node(body)


func _wall(z: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 4, 1)
	shape.shape = box
	body.add_child(shape)
	add_node(body)
	body.global_position = Vector3(0, 2, z)


func _car(path := SEDANITA, at := Vector3(0, 0.3, 0)) -> Vehicle:
	var v := Vehicle.create(load(path))
	v.position = at
	add_node(v)
	return v


func _workshop() -> Workshop:
	var w := Workshop.new()
	w.bay = Vector3(0, 0, 0)
	add_node(w)
	return w


func test_crash_damages_the_car() -> void:
	_ground()
	_wall(-30.0)
	var v := _car()
	await physics_frames(20)
	assert_eq(v.health, 1.0, "neuve, posée sans dégât")
	v.input_handbrake = false
	v.input_throttle = 1.0
	for i in 240:
		await tree.physics_frame
		if v.global_position.z < -27.0:
			break
	await physics_frames(10)
	assert_true(v.health < 0.95, "le mur l'a abîmée (%.2f)" % v.health)
	assert_true(v.health > 0.0, "pas une épave pour un choc")


func test_wear_smoke_and_breakdown() -> void:
	_ground()
	var v := _car()
	var seen: Array[float] = []
	v.health_changed.connect(func(h: float) -> void: seen.append(h))
	v.damage(0.3)
	assert_almost(v.health, 0.7, 0.001, "abîmée")
	assert_eq(seen, [0.7] as Array[float], "on prévient")
	assert_true(v._smoke == null or not v._smoke.emitting, "pas de fumée tant que ça va")
	v.damage(0.35)
	assert_true(v._smoke != null and v._smoke.emitting, "le capot fume")
	assert_eq(v.engine_factor(), 1.0, "le moteur tient encore")
	v.damage(0.2)
	assert_eq(v.engine_factor(), 0.55, "moteur affaibli")
	v.damage(5.0)
	assert_true(v.is_wrecked(), "épave")
	assert_eq(v.engine_factor(), 0.0, "plus de moteur")
	v.repair()
	assert_eq(v.health, 1.0, "réparée")
	assert_false(v._smoke.emitting, "plus de fumée")


func test_teleport_is_not_a_crash() -> void:
	_ground()
	var v := _car()
	await physics_frames(20)
	v.linear_velocity = Vector3(0, 0, -30)
	v.forget_impacts()
	await physics_frames(1)
	v.global_position = Vector3(0, 0.3, 0)
	v.linear_velocity = Vector3.ZERO
	v.forget_impacts()
	await physics_frames(5)
	assert_eq(v.health, 1.0, "arrêt net après une téléportation : pas de dégât")


func test_repair_price_and_payment() -> void:
	_ground()
	var v := _car()
	var w := _workshop()
	assert_eq(Workshop.repair_price(v), 0, "neuve : rien à réparer")
	v.damage(0.5)
	var price := Workshop.repair_price(v)
	assert_between(float(price), 20.0, 400.0, "prix raisonnable (%d $)" % price)
	GameState.money = price - 1
	assert_false(w.repair(v), "pas assez d'argent")
	assert_almost(v.health, 0.5, 0.001, "toujours abîmée")
	GameState.money = price + 10
	assert_true(w.repair(v), "réparée")
	assert_eq(v.health, 1.0, "comme neuve")
	assert_eq(GameState.money, 10, "payé")


func test_repaint_loses_the_police() -> void:
	_ground()
	var v := _car()
	var w := _workshop()
	GameState.money = 1000
	GameState.wanted.add_star(Vector3.ZERO)
	GameState.wanted.seen = true
	assert_false(Workshop.repaint_refusal(v).is_empty(), "les flics la voient : pas de peinture")
	assert_eq(w.repaint(v), "", "refusé")
	assert_eq(GameState.money, 1000, "rien payé")
	GameState.wanted.seen = false
	var before := v.paint
	var said := w.repaint(v)
	assert_false(said.is_empty(), "repeinte")
	assert_false(v.paint.is_equal_approx(before), "autre couleur")
	assert_eq(GameState.wanted.stars, 0, "les flics perdent sa trace")
	assert_eq(GameState.money, 1000 - Workshop.REPAINT_PRICE, "payé")
	var tow := _car(TOW, Vector3(8, 0.3, 0))
	assert_false(Workshop.repaint_refusal(tow).is_empty(), "une livrée ne se repeint pas")
	assert_false(tow.repaint(Color.RED), "la voiture refuse aussi")
	var police := _car(PATROL, Vector3(-8, 0.3, 0))
	assert_false(Workshop.repaint_refusal(police).is_empty(), "pas de voiture de police")


func test_selling_cars_to_fredo() -> void:
	_ground()
	var w := _workshop()
	GameState.money = 0
	var cars: Array[Vehicle] = []
	for i in Workshop.SALES_PER_DAY + 1:
		cars.append(_car(SEDANITA, Vector3(i * 4.0, 0.3, 0)))
	var price := Workshop.sale_price(cars[0])
	cars[1].damage(0.6)
	assert_true(Workshop.sale_price(cars[1]) < price, "abîmée : moins chère")
	assert_eq(w.sell(cars[0], null), price, "vendue")
	assert_true(cars[0].is_queued_for_deletion(), "elle disparaît")
	assert_eq(GameState.money, price, "payée")
	for i in range(1, Workshop.SALES_PER_DAY):
		assert_true(w.sell(cars[i], null) > 0, "vente %d" % (i + 1))
	var last := cars[Workshop.SALES_PER_DAY]
	assert_false(Workshop.sale_refusal(last).is_empty(), "l'atelier est plein pour aujourd'hui")
	assert_eq(w.sell(last, null), 0, "refusée")
	GameState.day += 1
	assert_true(Workshop.sale_refusal(last).is_empty(), "le lendemain, ça repart")
	var police := _car(PATROL, Vector3(-6, 0.3, 0))
	assert_false(Workshop.sale_refusal(police).is_empty(), "pas de voiture de police")
	last.set_meta(&"mission", &"fredo_1")
	assert_false(Workshop.sale_refusal(last).is_empty(), "pas la voiture d'une mission")


func test_bay_needs_a_stopped_car() -> void:
	_ground()
	var w := _workshop()
	var v := _car(SEDANITA, Vector3(1.0, 0.3, 0.5))
	await physics_frames(10)
	assert_true(w.in_bay(v), "arrêtée sur l'emplacement")
	v.linear_velocity = Vector3(0, 0, -10)
	await physics_frames(1)
	assert_false(w.in_bay(v), "trop vite")
	v.linear_velocity = Vector3.ZERO
	v.global_position = Vector3(10, 0.3, 0)
	assert_false(w.in_bay(v), "trop loin")


func test_workshop_sits_at_the_garage() -> void:
	var map: IslandMap = preload("res://tests/unit/test_island.gd")._map()
	for svc in map.services:
		if svc.kind != LandmarkModel.GARAGE:
			continue
		var w := Workshop.new()
		w.setup(svc, map)
		var garage: Vector3 = map.landmark("Garage de Tío Fredo")["position"]
		assert_true(w.bay.distance_to(garage) < 10.0, "l'emplacement est dans la cour du garage")
		assert_true(map.road_clearance_at(w.bay.x, w.bay.z).x > 1.0, "pas sur la route")
		w.free()
		return
	_fail("pas de garage sur l'île")
