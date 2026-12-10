extends TestSuite
## Vie en mer (J7) : la boucle des bateaux au large reste loin des côtes ;
## les bateaux de la flotte suivent leur voie sur la houle, s'arrêtent devant
## elle, et leur patron saute à l'eau quand elle monte à bord ; on passe d'un
## bateau à l'autre ; les bateaux amarrés sont des copies de loin et de vrais
## bateaux près d'elle ; la location se paie, ou se vole.

const SeaTests := preload("res://tests/unit/test_sea.gd")
const IslandTests := preload("res://tests/unit/test_island.gd")
const L := preload("res://scripts/world/island/island_layout.gd")
const JETSKI := "res://data/boats/delfin_900.tres"
const CIGARETTE := "res://data/boats/cigarro_veloz.tres"
## Petite boucle carrée de la mer d'essai (200 m de côté).
const LOOP := [Vector2(-80, -80), Vector2(80, -80), Vector2(80, 80), Vector2(-80, 80)]

var _crimes: Array[StringName] = []


func cleanup() -> void:
	if EventBus.crime_committed.is_connected(_on_crime):
		EventBus.crime_committed.disconnect(_on_crime)
	_crimes.clear()
	Input.action_release(&"interact")
	GameState.new_game()
	super.cleanup()
	Sea.reset()


func _on_crime(kind: StringName, _position: Vector3, _severity: int, _offender: Node) -> void:
	_crimes.append(kind)


func _sea() -> void:
	Sea.setup(SeaTests._flat_map(-12.0))
	add_node(Sea.new())
	EventBus.crime_committed.connect(_on_crime)


func _boat(path: String, at: Vector3, yaw := 0.0) -> Boat:
	var boat := Boat.create_boat(load(path))
	boat.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_node(boat)
	return boat


func _player(at: Vector3) -> Player:
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = at
	add_node(player)
	return player


## Une flotte d'un seul chalutier sur la boucle d'essai.
func _traffic(speed := 4.5) -> SeaTraffic:
	var traffic := SeaTraffic.new()
	traffic.route = LOOP
	traffic.fleet = [{"file": "pescadora", "speed": speed, "dir": 1, "lane": 8.0, "start": 0.1, "style": &"marin"}]
	add_node(traffic)
	return traffic


func test_sea_route_stays_offshore() -> void:
	var map := IslandTests._map()
	var traffic := SeaTraffic.new()
	traffic.build_path(L.SEA_ROUTE)
	assert_true(traffic.length > 8000.0, "le tour de l'île (%d m)" % traffic.length)
	var lanes := {}
	for entry: Dictionary in SeaTraffic.FLEET:
		lanes[Vector2(entry["dir"], entry["lane"])] = true
	var yacht := Vector2(L.MAFIA_YACHT_AT.x, L.MAFIA_YACHT_AT.y)
	var closest := INF
	var at := 0.0
	while at < traffic.length:
		for key: Vector2 in lanes:
			var p := traffic.lane_point(at, int(key.x), key.y)
			closest = minf(closest, -map.coast_distance_at(p.x, p.y))
			assert_true(map.height_at(p.x, p.y) < -6.0, "de l'eau profonde en %s" % p)
			assert_true(p.distance_to(yacht) > 50.0, "pas dans La Dolce Mafia (%s)" % p)
		at += 25.0
	traffic.free()
	assert_true(closest > 90.0, "loin des côtes (au plus près : %d m)" % closest)


func test_fleet_boat_follows_its_lane_on_the_swell() -> void:
	_sea()
	var traffic := _traffic()
	assert_eq(traffic.skippers.size(), 1, "un bateau dans la flotte")
	var skipper := traffic.skippers[0]
	var boat := skipper.boat
	assert_true(boat.on_rails, "sur rails")
	assert_eq(boat.driver, skipper, "son patron à la barre")
	var start := skipper.s
	await physics_frames(120)
	assert_between(skipper.s - start, 7.0, 11.0, "il avance à sa vitesse de croisière")
	var lane := traffic.lane_point(skipper.s, skipper.dir, skipper.lane)
	var p := boat.global_position
	assert_true(Vector2(p.x, p.z).distance_to(lane) < 1.0, "dans sa voie (%s, voie %s)" % [p, lane])
	assert_true(absf(p.y - Sea.height_at(p.x, p.z)) < 0.3, "posé sur la houle")
	# Le long du bord z = -80, vers +X : sa voie est à droite (côté +Z).
	var center := traffic.point_at(skipper.s)
	assert_between(lane.y - center.y, 7.5, 8.5, "à droite de la route (%s, route %s)" % [lane, center])
	assert_true((-boat.global_basis.z).dot(Vector3(1, 0, 0)) > 0.9, "proue dans le sens de marche")


func test_skipper_stops_for_her_and_jumps_overboard() -> void:
	_sea()
	var traffic := _traffic()
	var skipper := traffic.skippers[0]
	var boat := skipper.boat
	# Elle nage dans sa voie, 30 m devant lui.
	var ahead := traffic.lane_point(skipper.s + 30.0, 1, skipper.lane)
	var player := _player(Vector3(ahead.x, -0.4, ahead.y))
	await physics_frames(360)
	assert_true(player.is_swimming(), "elle nage")
	assert_true(skipper.speed < 0.2, "il s'arrête devant elle (%.1f m/s)" % skipper.speed)
	var gap := traffic._heroine_gap(skipper, player.global_position, 0.0)
	assert_true(gap > 2.0, "sans l'écraser (%.1f m)" % gap)
	assert_true(skipper.can_be_carjacked(), "arrêté : on peut monter à bord")
	# Elle nage jusqu'à la coque : « Braquer ».
	var side := boat.global_transform * Vector3(-boat.data.body_size.x * 0.5 - 1.0, 0.0, 0.0)
	player.global_position = Vector3(side.x, -0.4, side.z)
	await physics_frames(3)
	assert_eq(player.boat_near(), boat, "à portée")
	assert_eq(Player.boat_hint(boat, "Monter"), "Braquer : %s" % boat.data.display_name, "on braque le patron")
	player.enter_vehicle(boat)
	await physics_frames(2)
	assert_eq(boat.driver, player, "elle à la barre")
	assert_false(boat.on_rails, "le bateau repasse en physique")
	assert_false(is_instance_valid(skipper), "le patron a sauté à l'eau")
	assert_true(_crimes.has(&"braquage_bateau"), "c'est un braquage")
	assert_true(traffic.skippers.is_empty(), "plus dans la flotte")
	assert_true(traffic.loose.has(boat), "un bateau comme un autre")
	assert_true(traffic._respawn.has(0), "sa place sera reprise")
	# Plus tard, loin d'elle, un autre chalutier reprend la place.
	traffic.respawn_far = 60.0
	traffic._respawn[0] = 0.0
	await physics_frames(2)
	assert_eq(traffic.skippers.size(), 1, "un nouveau bateau")
	var fresh := traffic.skippers[0].boat
	assert_true(fresh.global_position.distance_to(player.global_position) > 60.0, "loin d'elle")


func test_board_one_boat_from_another() -> void:
	_sea()
	var jetski := _boat(JETSKI, Vector3(0.0, 0.0, 0.0))
	var cigarette := _boat(CIGARETTE, Vector3(jetski.data.body_size.x * 0.5 + 1.2 + 1.2, 0.0, 0.0))
	var player := _player(Vector3(-4.0, -0.4, 0.0))
	await physics_frames(30)
	player.enter_vehicle(jetski)
	await physics_frames(5)
	assert_eq(player.boat_near(jetski.data.body_size.x * 0.5 + 0.5), cigarette, "le hors-bord est à côté")
	Input.action_press(&"interact")
	await physics_frames(2)
	Input.action_release(&"interact")
	await physics_frames(2)
	assert_eq(player.vehicle, cigarette, "elle saute dans le hors-bord")
	assert_eq(cigarette.driver, player, "à la barre")
	assert_eq(jetski.driver, null, "le jet-ski n'a plus de pilote")
	assert_false(player.is_swimming(), "pas tombée à l'eau")


func test_moorings_swap_copies_for_real_boats_near_her() -> void:
	_sea()
	var moorings := Moorings.new()
	moorings.map = SeaTests._flat_map(-12.0)
	moorings._add_spot("cigarro_veloz", Vector3(0.0, 0.0, 20.0), 0.0, 0)
	moorings._add_spot("delfin_900", Vector3(12.0, 0.0, 20.0), 0.0, 40)
	add_node(moorings)
	assert_eq(moorings.spots.size(), 2, "deux places")
	var player := _player(Vector3(0.0, -0.4, -60.0))
	await physics_frames(2)
	moorings.refresh()
	assert_eq(moorings.boat_at(0), null, "de loin : une copie")
	player.global_position = Vector3(6.0, -0.4, 4.0)
	moorings.refresh()
	var cigarette := moorings.boat_at(0)
	var rental := moorings.boat_at(1)
	assert_true(cigarette != null and rental != null, "de près : de vrais bateaux")
	assert_true(cigarette.moored, "au mouillage")
	assert_true(moorings._hidden(0), "sa copie est cachée")
	assert_eq(int(rental.get_meta(&"rental_price")), 40, "le jet-ski se loue")
	# Elle loue le jet-ski : 40 $, pas de délit.
	GameState.money = 100
	player.enter_vehicle(rental)
	await physics_frames(2)
	assert_eq(GameState.money, 60, "location payée")
	assert_true(_crimes.is_empty(), "rien d'illégal")
	moorings.refresh()
	assert_eq(moorings.boat_at(1), null, "parti de sa place")
	# Loin, le vrai hors-bord redevient une copie ; la place du jet-ski reste vide.
	player.exit_vehicle()
	player.global_position = Vector3(0.0, -0.4, -60.0)
	moorings.refresh()
	assert_eq(moorings.boat_at(0), null, "le hors-bord rendu à sa copie")
	assert_true(moorings._hidden(1), "la place louée reste vide")
	player.global_position = Vector3(0.0, -0.4, 400.0)
	moorings.refresh()
	assert_false(moorings._hidden(1), "de très loin, la place se regarnit")


func test_rental_without_money_is_theft() -> void:
	_sea()
	var moorings := Moorings.new()
	moorings.map = SeaTests._flat_map(-12.0)
	moorings._add_spot("delfin_900", Vector3(0.0, 0.0, 10.0), 0.0, 40)
	add_node(moorings)
	var player := _player(Vector3(3.0, -0.4, 10.0))
	await physics_frames(2)
	moorings.refresh()
	var rental := moorings.boat_at(0)
	assert_true(rental != null, "le jet-ski est là")
	GameState.money = 10
	assert_eq(Player.rental_hint(rental), "Voler : %s" % rental.data.display_name, "pas de quoi payer")
	player.enter_vehicle(rental)
	await physics_frames(2)
	assert_eq(GameState.money, 10, "rien payé")
	assert_true(_crimes.has(&"vol_bateau"), "le loueur crie au voleur")
