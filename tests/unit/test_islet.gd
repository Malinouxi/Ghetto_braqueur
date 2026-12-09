extends TestSuite
## L'Îlot des Contrebandiers (J7) : colline coiffée d'un phare, crique et
## ponton bas (on s'y hisse ; hors-bord noir amarré à côté), cabane et magot
## au sec, caisses et gardes sur l'îlot, lieu pour s'y rendre.

const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


func test_islet_is_placed() -> void:
	var map := _map()
	assert_false(map.islet.is_empty(), "l'îlot est aménagé")
	for key: String in ["jetty", "boat", "shack", "stash", "crates", "lighthouse", "guards", "guard_yaws"]:
		assert_true(map.islet.has(key), "il a : %s" % key)


func test_lighthouse_crowns_the_hill() -> void:
	var map := _map()
	var at: Vector3 = map.islet["lighthouse"]["position"]
	assert_true(at.y > L.ISLET_HILL_HEIGHT * 0.8, "en haut de la colline (%.1f m)" % at.y)
	assert_eq(map.zone_at(at.x, at.z).id, &"ilot", "sur l'îlot")
	for o: Vector2 in [Vector2(3.5, 0), Vector2(-3.5, 0), Vector2(0, 3.5), Vector2(0, -3.5)]:
		assert_true(absf(map.height_at(at.x + o.x, at.z + o.y) - at.y) < 0.6, "socle à plat")
	assert_almost(Islet.hill_height(L.ISLET_HILL + Vector2(L.ISLET_HILL_RADIUS + 1.0, 0.0)), 0.0, 0.001, "la colline a un bord")


func test_jetty_runs_from_the_sand_into_the_cove() -> void:
	var map := _map()
	var jetty: Dictionary = map.islet["jetty"]
	var from: Vector3 = jetty["from"]
	var to: Vector3 = jetty["to"]
	var ground := map.height_at(from.x, from.z)
	assert_between(ground, Islet.JETTY_DECK - 0.6, Islet.JETTY_DECK, "le pied du ponton est sur le sable, à hauteur")
	assert_true(map.height_at(to.x, to.z) < -1.5, "le bout trempe dans assez d'eau (%.1f m)" % map.height_at(to.x, to.z))
	assert_between(from.distance_to(to), Islet.JETTY_REACH, Islet.JETTY_REACH + 40.0, "longueur")
	assert_true(Islet.JETTY_DECK < Player.HOIST_HEIGHT - 0.4, "assez bas pour s'y hisser depuis l'eau")


func test_smugglers_boat_is_moored_beside_the_jetty() -> void:
	var map := _map()
	var boat: Dictionary = map.islet["boat"]
	var p: Vector3 = boat["position"]
	var data := VehicleCatalog.boat(boat["file"])
	assert_true(data != null, "un vrai bateau")
	var jetty: Dictionary = map.islet["jetty"]
	var from: Vector3 = jetty["from"]
	var to: Vector3 = jetty["to"]
	var axis := Vector2(to.x - from.x, to.z - from.z).normalized()
	var rel := Vector2(p.x - from.x, p.z - from.z)
	var lateral := absf(rel.x * -axis.y + rel.y * axis.x)
	assert_true(lateral > float(jetty["width"]) * 0.5 + data.body_size.x * 0.5, "à côté du ponton, pas dessus (%.1f m)" % lateral)
	assert_true(lateral < float(jetty["width"]) * 0.5 + data.body_size.x * 0.5 + 1.5, "contre le ponton")
	var half := data.body_size.z * 0.5
	for k: float in [-half, 0.0, half]:
		var q := Vector2(p.x, p.z) + Vector2(-sin(boat["yaw"]), -cos(boat["yaw"])) * k
		assert_true(map.height_at(q.x, q.y) < data.ground_clearance - 0.8, "assez d'eau sous la coque")
	var moorings := Moorings.new()
	moorings.map = map
	moorings._collect()
	var found := false
	for spot: Dictionary in moorings.spots:
		if (spot["position"] as Vector3).distance_to(Vector3(p.x, 0.0, p.z)) < 0.1:
			found = true
			assert_eq(spot["paint"], Islet.BOAT_PAINT, "noir, forcément")
			assert_eq(int(spot["price"]), 0, "pas à louer")
	assert_true(found, "Moorings le pose")
	moorings.free()


func test_shack_crates_and_guards_are_on_dry_land() -> void:
	var map := _map()
	var shack: Dictionary = map.islet["shack"]
	var at: Vector3 = shack["position"]
	var basis := Basis(Vector3.UP, shack["yaw"])
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p := at + basis * Vector3(c.x * Islet.SHACK_SIZE.x * 0.5, 0, c.y * Islet.SHACK_SIZE.z * 0.5)
		assert_true(map.height_at(p.x, p.z) > 0.6, "cabane au sec")
	var stash: Vector3 = map.islet["stash"]
	var local := basis.inverse() * (stash - at)
	assert_true(absf(local.x) < Islet.SHACK_SIZE.x * 0.5 - 0.4 and absf(local.z) < Islet.SHACK_SIZE.z * 0.5 - 0.3, "le magot est dans la cabane")
	var jetty: Dictionary = map.islet["jetty"]
	var from: Vector3 = jetty["from"]
	assert_true(Vector2(at.x - from.x, at.z - from.z).length() > 6.0, "la cabane n'est pas sur le ponton")
	var crates: Array[IslandMap.Box] = map.islet["crates"]
	assert_true(crates.size() >= 5, "des caisses")
	for box in crates:
		assert_true(map.height_at(box.position.x, box.position.z) > 0.3, "caisse au sec")
	var guards: Array[Vector3] = map.islet["guards"]
	assert_eq(guards.size(), 3, "trois gardes")
	assert_eq(Islet.guard_headings(map).size(), 3, "chacun son cap")
	for g in guards:
		assert_true(map.height_at(g.x, g.z) > 0.2, "garde au sec")
		assert_eq(map.zone_at(g.x, g.z).id, &"ilot", "garde sur l'îlot")
	for palm in map.palms:
		assert_true(Vector2(palm.origin.x - at.x, palm.origin.z - at.z).length() > Islet.CLEARING - 0.01, "pas de cocotier dans la cabane")


func test_landmark_and_smugglers_look() -> void:
	var map := _map()
	var spot := map.landmark(Islet.LANDMARK)
	assert_false(spot.is_empty(), "un lieu pour s'y rendre")
	var p: Vector3 = spot["position"]
	assert_true(map.is_land(p.x, p.z), "sur la terre ferme")
	var guards := SiteGuards.create_site(null, "Contrebandiers", Islet.guard_posts(map), Islet.guard_headings(map), &"contrebandier")
	assert_true(guards.kill_text.contains("contrebandiers"), "message de mort à eux")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var look := SiteGuards.guard_look(rng, &"contrebandier")
	assert_true(look.top == &"debardeur" or look.top == &"hawai", "pas d'uniforme")
	guards.free()
