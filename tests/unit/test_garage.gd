extends TestSuite
## Garage de la planque (Bitume 5/6) : places devant la laverie, ranger et
## reprendre (mêmes pièces, même couleur, même état), sauvegarde et version 1,
## plein et agrandissement, refus, carrossier du lendemain.

const IslandTests := preload("res://tests/unit/test_island.gd")
const SEDAN := "res://data/vehicles/sedanita.tres"
const COP := "res://data/vehicles/patrulla.tres"


func cleanup() -> void:
	SaveGame.erase()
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


## Un garage sur une rue droite : six places le long du trottoir.
func _garage() -> Garage:
	_ground()
	var map := IslandMap.new()
	for i in 6:
		var spot := IslandMap.ParkingSpot.new()
		spot.position = Vector3(i * 7.0, 0.0, 0.0)
		spot.yaw = PI * 0.5
		map.parking.append(spot)
	var g := Garage.new()
	g.setup(Vector3(-2.0, 0.0, 3.0), map, null)
	add_node(g)
	g.set_physics_process(false)
	return g


## Couleurs égales à un octet près (la fiche les garde en « rrggbb »).
func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.005 and absf(a.g - b.g) < 0.005 and absf(a.b - b.b) < 0.005


func _car(at := Vector3(0, 0.4, 0)) -> Vehicle:
	var v := Vehicle.create(load(SEDAN))
	v.position = at
	add_node(v)
	return v


func test_places_in_front_of_the_hideout() -> void:
	var map := IslandTests._map()
	var door := Vector3.ZERO
	for svc in map.services:
		if svc.kind == LandmarkModel.PLANQUE:
			door = svc.transform() * LandmarkModel.door_local(svc.kind)
	var g := Garage.new()
	g.setup(door, map, null)
	assert_eq(g.slots.size(), Garage.MAX_PLACES, "quatre places")
	assert_true(g.bay.origin.distance_to(door) < 25.0, "l'anneau est devant la porte (%.1f m)" % g.bay.origin.distance_to(door))
	var all: Array[Vector3] = [g.bay.origin]
	var edge := map.road_clearance_at(g.bay.origin.x, g.bay.origin.z).x
	for s in g.slots:
		assert_true(s.origin.distance_to(door) <= Garage.SLOT_STEP * Garage.SLOT_TRIES + 1.0, "près de la porte")
		var here := map.road_clearance_at(s.origin.x, s.origin.z)
		assert_almost(here.x, edge, Garage.SLOT_TOLERANCE, "sur la même voie que l'anneau")
		assert_true(here.x < 0.0, "sur la chaussée (voie de stationnement)")
		assert_almost(s.origin.y, here.y, 0.3, "à la hauteur de la chaussée")
		all.append(s.origin)
	for i in all.size():
		for j in range(i + 1, all.size()):
			assert_true(all[i].distance_to(all[j]) > 4.0, "places distinctes")
	g.free()


func test_store_and_take_out() -> void:
	GameState.new_game()
	var g := _garage()
	assert_eq(g.slots.size(), Garage.MAX_PLACES, "l'anneau + quatre places")
	assert_true(g.bay.origin.distance_to(Vector3.ZERO) < 0.1, "l'anneau : la place la plus proche")
	var v := _car(g.bay.origin + Vector3.UP * 0.4)
	await physics_frames(30)
	assert_true(g.in_bay(v), "sur l'anneau, arrêtée")
	var t := VehicleTuning.new()
	t.engine = 2
	t.nitro = true
	v.retune(t)
	v.repaint(Color(0.85, 0.08, 0.12))
	v.damage(0.3)
	var health := v.health
	assert_eq(g.hint_for(v), Garage.HINT_STORE % [0, 2])
	var result := g.store(v)
	assert_true(result[0], "rangée")
	assert_eq(Garage.records().size(), 1)
	await physics_frames(2)
	assert_false(is_instance_valid(v), "la voiture conduite disparaît")
	var parked := g.car_at(0)
	assert_true(parked != null, "elle est sur sa place")
	assert_true(parked.global_position.distance_to(g.slots[0].origin) < 1.0)
	assert_eq(parked.tuning.engine, 2, "mêmes pièces")
	assert_true(Nitro.of(parked) != null, "nitro compris")
	assert_true(_close(parked.paint, Color(0.85, 0.08, 0.12)), "même couleur")
	assert_almost(parked.health, health, 0.02, "même état")
	assert_true(parked.input_handbrake, "frein à main serré")
	# Elle monte dedans et s'en va : la fiche s'efface.
	parked.set_driver(Node3D.new())
	g.refresh(Vector3.ZERO)
	assert_eq(Garage.records().size(), 1, "monter dedans ne la sort pas")
	parked.global_position += Vector3(0, 0, 10)
	g.refresh(Vector3.ZERO)
	assert_eq(Garage.records().size(), 0, "partie avec : plus rangée")
	assert_true(g.car_at(0) == null)
	assert_true(is_instance_valid(parked), "la voiture reste où elle est")
	parked.driver.free()


func test_save_and_reload() -> void:
	GameState.new_game()
	var g := _garage()
	var v := _car(g.bay.origin + Vector3.UP * 0.4)
	var t := VehicleTuning.new()
	t.armor = 1
	t.tires = Surfaces.Tire.OFFROAD
	v.retune(t)
	v.repaint(Color(0.15, 0.75, 0.75))
	g.store(v)
	var before: Dictionary = Garage.records()[0].duplicate(true)
	assert_true(SaveGame.write(SaveGame.capture(12.0)))
	GameState.new_game()
	assert_eq(Garage.records().size(), 0, "nouvelle partie : garage vide")
	SaveGame.apply(SaveGame.read())
	assert_eq(Garage.records().size(), 1, "relu")
	var after: Dictionary = Garage.records()[0]
	assert_eq(String(after["modele"]), "sedanita")
	assert_eq(String(after["couleur"]), String(before["couleur"]))
	var parts := VehicleTuning.from_dict(after["pieces"])
	assert_eq(parts.armor, 1, "pièces relues (le JSON rend des nombres à virgule)")
	assert_eq(parts.tires, Surfaces.Tire.OFFROAD)
	var rebuilt := Garage.build(after)
	add_node(rebuilt)
	Garage.finish(rebuilt, after)
	assert_eq(rebuilt.tuning.armor, 1)
	assert_true(_close(rebuilt.paint, Color(0.15, 0.75, 0.75)), "couleur relue")


func test_version_1_has_an_empty_garage() -> void:
	var old := SaveGame.migrate({"version": 1, "money": 50, "flags": {"mission_fredo_1": true}})
	assert_eq(int(old["version"]), SaveGame.VERSION)
	assert_eq(SaveGame.VERSION, 2)
	assert_true(old["flags"]["garage"] is Array and (old["flags"]["garage"] as Array).is_empty(), "garage vide")
	assert_true(old["flags"]["mission_fredo_1"], "le reste ne bouge pas")


func test_full_then_bigger() -> void:
	GameState.new_game()
	var g := _garage()
	for i in 2:
		assert_true(g.store(_car(g.bay.origin + Vector3(0, 0.4, 0)))[0])
	assert_eq(g.free_place(), -1, "deux places : plein")
	assert_eq(g.hint_for(null), Garage.HINT_FULL % Garage.AGRANDIR_PRICE)
	GameState.money = 1000
	var poor := g.store(_car(g.bay.origin + Vector3(0, 0.4, 0)))
	assert_false(poor[0], "pas de quoi agrandir")
	assert_eq(Garage.capacity(), Garage.PLACES)
	GameState.money = 6000
	assert_true(g.store(_car(g.bay.origin + Vector3(0, 0.4, 0)))[0], "agrandi et rangée")
	assert_eq(GameState.money, 1000)
	assert_eq(Garage.capacity(), Garage.MAX_PLACES)
	assert_true(g.store(_car(g.bay.origin + Vector3(0, 0.4, 0)))[0])
	assert_false(g.store(_car(g.bay.origin + Vector3(0, 0.4, 0)))[0], "quatre : plein pour de bon")
	assert_eq(Garage.records().size(), 4)
	var places := {}
	for r: Dictionary in Garage.records():
		places[int(r["place"])] = true
	assert_eq(places.size(), 4, "chacune sa place")


func test_refusals() -> void:
	GameState.new_game()
	var g := _garage()
	var cop := Vehicle.create(load(COP))
	cop.position = Vector3(0, 0.4, 5)
	add_node(cop)
	assert_false(g.store(cop)[0], "pas la police")
	var job := _car(Vector3(0, 0.4, -5))
	job.set_meta(&"mission", true)
	assert_false(g.store(job)[0], "pas une voiture de mission")
	var wreck := _car(Vector3(10, 0.4, -5))
	wreck.health = 0.0
	assert_false(g.store(wreck)[0], "pas une épave")
	assert_eq(Garage.records().size(), 0)


func test_body_shop_overnight() -> void:
	GameState.new_game()
	var g := _garage()
	var v := _car(g.bay.origin + Vector3(0, 0.4, 0))
	v.damage(0.5)
	g.store(v)
	var damaged := g.car_at(0)
	assert_true(damaged.health < 0.6, "le même jour : toujours abîmée")
	var price := Garage.overnight_price(damaged)
	assert_true(price > 0 and price < Workshop.repair_price(damaged), "la moitié du prix de Fredo")
	# Le lendemain, elle revient (la voiture réapparaît).
	g.refresh(Vector3(1000, 0, 0))
	await physics_frames(2)
	assert_true(g.car_at(0) == null, "loin : effacée, la fiche reste")
	assert_eq(Garage.records().size(), 1)
	GameState.day += 1
	GameState.money = 0
	g.refresh(Vector3.ZERO)
	assert_true(g.car_at(0).health < 0.6, "sans argent : pas réparée")
	g.refresh(Vector3(1000, 0, 0))
	await physics_frames(2)
	GameState.money = 5000
	g.refresh(Vector3.ZERO)
	assert_almost(g.car_at(0).health, 1.0, 0.001, "réparée")
	assert_eq(GameState.money, 5000 - price, "payée au carrossier")
	assert_almost(float(Garage.records()[0]["etat"]), 1.0, 0.001, "fiche à jour")


func test_parked_cars_keep_off() -> void:
	var map := IslandMap.new()
	for i in 6:
		var spot := IslandMap.ParkingSpot.new()
		spot.position = Vector3(i * 7.0, 0.0, 0.0)
		spot.yaw = PI * 0.5
		map.parking.append(spot)
	var parked := ParkedCars.new()
	parked.map = map
	add_node(parked)
	parked.set_physics_process(false)
	var g := Garage.new()
	g.setup(Vector3.ZERO, map, parked)
	assert_eq(g.spot_indices, [0, 1, 2] as Array[int], "l'anneau et les places qui tombent sur le garage")
	for idx in g.spot_indices:
		assert_true(parked.is_reserved(idx), "place %d gardée pour elle" % idx)
	assert_false(parked.is_reserved(3), "les autres restent à la ville")
	g.free()


## Retours (2/5) : un garage qui se comprend : compteur, places numérotées,
## prix des places à acheter, astuce en passant devant.
func test_signs_and_tip() -> void:
	GameState.new_game()
	var g := _garage()
	assert_eq(g._sign.text, "GARAGE\n0/2", "compteur vide")
	assert_eq(g._slot_labels.size(), g.slots.size(), "un numéro par place peinte")
	assert_eq(g._slot_labels[0].text, "1")
	assert_eq(g._slot_labels[1].text, "2")
	assert_eq(g._slot_labels[2].text, "%d $" % Garage.AGRANDIR_PRICE, "les places à acheter montrent leur prix")
	var v := _car(g.bay.origin + Vector3(0, 0.4, 0))
	assert_true(g.store(v)[0], "rangée")
	g.refresh_signs()
	assert_eq(g._sign.text, "GARAGE\n1/2", "le compteur suit")
	GameState.flags[Garage.PLACES_FLAG] = Garage.MAX_PLACES
	g.refresh_signs()
	assert_eq(g._slot_labels[2].text, "3", "agrandi : la place est à elle")
	# L'astuce, en passant à côté de l'anneau.
	var tips: Array[StringName] = []
	var on_tip := func(id: StringName) -> void: tips.append(id)
	EventBus.tip_requested.connect(on_tip)
	var player := Node3D.new()
	player.add_to_group(&"player")
	player.position = g.bay.origin + Vector3(Garage.TIP_RADIUS + 5.0, 0, 0)
	add_node(player)
	g._timer = 0.0
	g._physics_process(1.0)
	assert_true(tips.is_empty(), "pas de loin")
	player.position = g.bay.origin + Vector3(5.0, 0, 0)
	g._timer = 0.0
	g._physics_process(1.0)
	EventBus.tip_requested.disconnect(on_tip)
	assert_eq(tips, [&"garage"] as Array[StringName], "astuce près de l'anneau")
	assert_true(Tutorial.TIPS.has(&"garage"), "le texte de l'astuce existe")
