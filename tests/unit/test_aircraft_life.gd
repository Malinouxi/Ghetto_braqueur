extends TestSuite
## Retours d'après la 1.9 : les appareils de fuite (toits, terrains, eau),
## créés quand elle approche, et les passants autour d'un hélicoptère bas.

const IslandTests := preload("res://tests/unit/test_island.gd")


func test_escape_craft_are_all_over_the_island() -> void:
	var map: IslandMap = IslandTests._map()
	var count := {&"toit": 0, &"sol": 0, &"mer": 0}
	for spot in map.aircraft_spots:
		if spot.get("lazy", false):
			count[spot["where"]] += 1
	assert_eq(count[&"toit"], Helipads.ROOF_SPOTS.size(), "un hélicoptère par toit choisi")
	assert_eq(count[&"sol"], Helipads.GROUND_SPOTS.size(), "une place dégagée par coin choisi")
	assert_eq(count[&"mer"], Helipads.WATER_SPOTS.size(), "un hydravion par côte")


func test_roof_craft_have_a_ladder() -> void:
	var map: IslandMap = IslandTests._map()
	for spot in map.aircraft_spots:
		if spot.get("where") != &"toit":
			continue
		var at: Vector3 = spot["position"]
		var found := false
		for ladder: Dictionary in map.ladders:
			var top: Vector3 = ladder["position"]
			if ladder["site"] == &"toit" and absf(top.y - at.y) < 0.1 and top.distance_to(at) < 25.0:
				found = true
				assert_true(float(ladder["ground"]) < top.y - 5.0, "le pied est dans la rue")
				var foot := top + (ladder["out"] as Vector3) * 0.6
				assert_true(map.road_clearance_at(foot.x, foot.z).x > 0.0, "pas sur la chaussée")
				assert_true(absf(map.ground_at(foot.x, foot.z) - float(ladder["ground"])) < 0.6, "le pied touche le sol")
		assert_true(found, "%s : une échelle monte à son toit" % at)


func test_lazy_craft_come_and_go() -> void:
	var spots := AircraftSpots.new()
	var map := IslandMap.new()
	map.aircraft_spots = [{"position": Vector3(10, 0, 10), "yaw": 0.0, "file": "colibri", "lazy": true}]
	spots.map = map
	add_node(spots)
	assert_eq(spots.crafts[0], null, "rien tant qu'elle est loin")
	spots.refresh(0, Vector3(300, 0, 0))
	assert_true(spots.crafts[0] != null, "elle approche : il attend")
	spots.refresh(0, Vector3(5, 0, 0))
	assert_true(spots.crafts[0] != null, "toujours là de près")
	spots.refresh(0, Vector3(900, 0, 0))
	assert_eq(spots.crafts[0], null, "loin et inutilisé : il disparaît")


# --- Passants -----------------------------------------------------------------------------

func _crowd(n: int) -> Pedestrians:
	var peds := Pedestrians.new()
	peds.map = IslandTests._map()
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in n:
		var p := _beach() + Vector3(4.0 + i % 8 * 4.0, 0.0, (i / 8) * 3.0 - 4.0)
		var ped := peds._take(peds.map.zone_at(p.x, p.z), &"plage")
		ped.reset(CharacterLook.random(&"plage", rng), p, 0.0)
		ped.start_wandering(p)
	peds._player_pos = _beach()
	return peds


static func _beach() -> Vector3:
	for spot in IslandTests._map().aircraft_spots:
		if spot["file"] == "murcielago" and spot["where"] == &"sol" if spot.has("where") else false:
			return spot["position"]
	return Vector3.ZERO


func _heli(at: Vector3, gap: float) -> Helicopter:
	var heli := VehicleCatalog.instantiate(VehicleCatalog.aircraft("colibri")) as Helicopter
	heli.freeze = true
	heli.position = at + Vector3.UP * gap
	add_node(heli)
	heli.set_physics_process(false)
	heli.rotor = 1.0
	heli.ground_gap = gap
	return heli


func test_low_helicopter_clears_a_ring_and_draws_a_crowd() -> void:
	var peds := _crowd(32)
	peds._aircraft._rng.seed = 11
	var heli := _heli(_beach(), 3.0)
	var wind := AircraftWatch.wind_radius(heli)
	for i in 60 * 12:
		if i % AircraftWatch.EVERY == 0:
			peds._aircraft.update()
		for ped in peds.active():
			ped.step(1.0 / 60.0)
	var watching := 0
	for ped in peds.active():
		var d := Vector2(ped.global_position.x - heli.position.x, ped.global_position.z - heli.position.z).length()
		assert_true(d > wind - 0.6, "personne sous les pales (%.1f m)" % d)
		if ped.state == Pedestrian.State.WATCH:
			watching += 1
			var to := (heli.position - ped.global_position) * Vector3(1, 0, 1)
			assert_true((-ped.global_basis.z).dot(to.normalized()) > 0.8, "il regarde l'appareil")
	assert_between(watching, 4, 28, "des curieux restent, pas tout le monde")
	# Il s'en va : les curieux se lassent.
	heli.rotor = 0.0
	for i in 60 * 14:
		if i % AircraftWatch.EVERY == 0:
			peds._aircraft.update()
		for ped in peds.active():
			ped.step(1.0 / 60.0)
	for ped in peds.active():
		assert_true(ped.state != Pedestrian.State.WATCH, "le spectacle est fini")


func test_parked_or_high_craft_bother_nobody() -> void:
	var peds := _crowd(16)
	var heli := _heli(_beach(), 3.0)
	heli.rotor = 0.0
	peds._aircraft.update()
	heli.rotor = 1.0
	heli.ground_gap = 60.0
	peds._aircraft.update()
	for ped in peds.active():
		assert_eq(ped.state, Pedestrian.State.WANDER, "la plage continue")
	assert_eq(heli.downwash(), 0.0, "pas de souffle à cette hauteur")


func test_low_fast_pass_scares_people() -> void:
	var peds := _crowd(16)
	var heli := _heli(_beach(), 4.0)
	heli.freeze = false
	heli.linear_velocity = Vector3(25, 0, 0)
	peds._aircraft.update()
	var scared := 0
	for ped in peds.active():
		if ped.state in [Pedestrian.State.FLEE, Pedestrian.State.COWER]:
			scared += 1
	assert_true(scared >= 2, "au ras des têtes : ils détalent (%d)" % scared)
