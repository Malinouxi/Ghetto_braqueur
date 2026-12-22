extends TestSuite
## Police en mer et dans les airs (J7) : sous l'eau, personne ne la voit ni ne
## la touche ; des garde-côtes arrivent du large quand elle est recherchée en
## mer, la serrent et tirent, contournent les hauts-fonds, attendent au bord
## quand elle est à terre et repartent ; à quatre étoiles, un hélicoptère
## tourne au-dessus d'elle, la voit, tire, l'éclaire la nuit, peut être abattu
## et s'en va ; à cinq étoiles, le port et l'aérodrome sont bouclés.

const IslandTests := preload("res://tests/unit/test_island.gd")
const CIGARETTE := "res://data/boats/cigarro_veloz.tres"
const DT := 1.0 / 60.0
## Mer d'essai : de -500 à 500 m, fond à SEA_BOTTOM ; terre au-delà de LAND_X.
const SEA_BOTTOM := -12.0
const LAND_X := 200.0

var _shots := {}
var _crimes: Array = []
var _sea_map: IslandMap


func cleanup() -> void:
	InputRouter.touch_move = Vector2.ZERO
	for action: StringName in [&"jump", &"interact"]:
		Input.action_release(action)
	super.cleanup()
	Sea.reset()
	DayNight.night = 0.0
	GameState.new_game()


# --- Scènes d'essai ---------------------------------------------------------------

## Une mer calme de 1 km de côté (fond à SEA_BOTTOM), une plage au-delà de
## LAND_X (dessus à 2 m, avec son sol) et, si `shoal`, un haut-fond (dessus à
## 0,5 m sous l'eau) de x 70 à 130, z -60 à 60.
func _sea_scene(shoal := false) -> IslandMap:
	var map := IslandMap.new()
	map.setup(Vector2(-500.0, -500.0), 8.0, Vector2i(125, 125))
	map.coast.fill(0.0)
	for j in map.depth:
		for i in map.width:
			var p := map.vertex_position(i, j)
			var h := SEA_BOTTOM
			if p.x >= LAND_X:
				h = 2.0
			elif shoal and p.x >= 70.0 and p.x <= 130.0 and absf(p.y) <= 60.0:
				h = -0.5
			map.heights[map.index(i, j)] = h
	Sea.setup(map)
	add_node(Sea.new())
	_box(Vector3(300.0, 4.0, 1000.0), Vector3(LAND_X + 150.0, 0.0, 0.0))
	_sea_map = map
	return map


## Un grand sol plat à y = 0 (sans mer), sa carte (hauteur 0 partout).
func _land_scene() -> IslandMap:
	var map := IslandMap.new()
	map.setup(Vector2(-1000.0, -1000.0), 16.0, Vector2i(125, 125))
	map.heights.fill(0.0)
	map.coast.fill(50.0)
	_box(Vector3(2000.0, 1.0, 2000.0), Vector3(0.0, -0.5, 0.0))
	return map


func _box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_node(body)


func _player(at: Vector3) -> Player:
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = at
	add_node(player)
	return player


func _boat(at: Vector3, yaw := 0.0) -> Boat:
	var boat := Boat.create_boat(load(CIGARETTE))
	boat.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_node(boat)
	return boat


## La police (sans circulation ni passants) ; `running` : elle vit toute seule.
func _units(map: IslandMap, running: bool) -> PoliceUnits:
	var units := PoliceUnits.new()
	units.map = map
	if not running:
		units.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(units)
	return units


## Une vedette posée à la main (comptée par la police).
func _guard(units: PoliceUnits, at: Vector3, yaw := 0.0) -> CoastGuard:
	var guard := CoastGuard.new()
	units.add_child(guard)
	guard.setup(units, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, Sea.height_at(at.x, at.z), at.z)))
	units.coast_guards.append(guard)
	return guard


## Recherchée à `n` étoiles (on en ajoute : sans passer par « semée »).
func _stars(n: int, at := Vector3.ZERO) -> void:
	while GameState.wanted.stars < n:
		GameState.wanted.add_star(at)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await physics_frames(2)
	Input.action_release(action)
	await physics_frames(1)


func _listen() -> void:
	_shots.clear()
	_crimes.clear()
	EventBus.stimulus_emitted.connect(_on_stimulus)
	EventBus.crime_committed.connect(_on_crime)


func _stop_listening() -> void:
	EventBus.stimulus_emitted.disconnect(_on_stimulus)
	EventBus.crime_committed.disconnect(_on_crime)


func _on_stimulus(kind: StringName, _at: Vector3, _radius: float, source: Node) -> void:
	if kind != &"coup_de_feu":
		return
	var key := "CoastGuard" if source is CoastGuard else ("PoliceHeli" if source is PoliceHeli else "autre")
	_shots[key] = int(_shots.get(key, 0)) + 1


func _on_crime(kind: StringName, _at: Vector3, _severity: int, _offender: Node) -> void:
	_crimes.append(kind)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- Sous l'eau ---------------------------------------------------------------------

func test_diving_hides_her_from_the_police() -> void:
	GameState.new_game()
	var map := _sea_scene()
	var player := _player(Vector3(0.0, -0.6, 0.0))
	await physics_frames(40)
	assert_true(player.is_swimming(), "elle nage au large")
	var units := _units(map, false)
	units._update_heroine(DT)
	assert_true(units.heroine_at_sea(), "à la nage en eau profonde : en mer")
	var guard := _guard(units, Vector3(-40.0, 0.0, 0.0), -PI * 0.5)
	units._update_sight()
	assert_true(guard.sees, "à 40 m sur l'eau, la vedette la voit")
	assert_true(units.witnessed(player.global_position), "un délit sous ses yeux")
	var health := GameState.health
	await _tap(&"jump")
	assert_true(player.is_diving(), "elle plonge")
	units._update_heroine(DT)
	units._update_sight()
	assert_false(guard.sees, "sous l'eau : plus vue")
	assert_true(units.heroine_hidden(), "cachée")
	for i in 30:
		units.fire_at(guard.muzzle(), units.heroine_chest(), guard, CoastGuard.SHOOT_RANGE, 10.0, guard.boat)
	assert_eq(GameState.health, health, "aucune balle ne la touche sous l'eau")
	await physics_frames(roundi(Player.DIVE_TIME * 60.0) + 60)
	assert_false(player.is_diving(), "elle remonte")
	units._update_heroine(DT)
	units._update_sight()
	assert_true(guard.sees, "en surface, on la revoit")


func test_at_sea_only_afloat_or_swimming_offshore() -> void:
	GameState.new_game()
	var map := _sea_scene()
	var boat := _boat(Vector3(-60.0, 0.0, 0.0))
	var player := _player(Vector3(LAND_X + 30.0, 2.2, 0.0))
	await physics_frames(20)
	var units := _units(map, false)
	units._update_heroine(DT)
	assert_false(units.heroine_at_sea(), "sur la plage : à terre")
	player.enter_vehicle(boat)
	await physics_frames(10)
	units._update_heroine(DT)
	assert_true(units.heroine_at_sea(), "à bord d'un bateau à flot : en mer")
	assert_almost(units.ground_height(Vector3(-60.0, 0.0, 0.0)), Sea.height_at(-60.0, 0.0), 0.01, "sous l'hélico, la mer compte")
	assert_almost(units.ground_height(Vector3(LAND_X + 50.0, 0.0, 0.0)), 2.0, 0.05, "et le sol à terre")


# --- Garde-côtes --------------------------------------------------------------------

func test_coast_guard_comes_from_offshore_and_closes_in() -> void:
	GameState.new_game()
	var map := _sea_scene()
	var boat := _boat(Vector3.ZERO)
	var player := _player(Vector3(3.0, 1.0, 0.0))
	await physics_frames(20)
	player.enter_vehicle(boat)
	await physics_frames(10)
	var units := _units(map, false)
	units._update_heroine(DT)
	_stars(1)
	units._maintain_sea()
	assert_eq(units.coast_guards.size(), PoliceUnits.SEA_UNITS[1], "une étoile en mer : une vedette")
	units._maintain_sea()
	assert_eq(units.coast_guards.size(), 1, "pas une de plus tout de suite")
	var guard := units.coast_guards[0]
	var start := guard.boat.global_position
	assert_between(_flat_distance(start, boat.global_position), PoliceUnits.SEA_SPAWN.x - 1.0, PoliceUnits.SEA_SPAWN.y + 1.0, "au large")
	assert_true(Sea.depth_at(start.x, start.z) >= PoliceUnits.SEA_SPAWN_DEPTH, "dans assez d'eau")
	var to_her := (boat.global_position - start).normalized()
	assert_true((-guard.boat.global_basis.z).dot(to_her) > 0.95, "cap sur elle")
	assert_true(guard.boat.siren_on, "gyrophare et sirène")
	assert_true(guard.boat.find_child("Gyrophare", true, false) != null, "le gyrophare sur l'arceau")
	# Deux étoiles : elle la rejoint et son tireur fait feu.
	_stars(2)
	units.process_mode = Node.PROCESS_MODE_INHERIT
	_listen()
	var closest := INF
	for i in 20:
		await physics_frames(60)
		closest = minf(closest, _flat_distance(guard.boat.global_position, boat.global_position))
	_stop_listening()
	assert_true(guard.is_active(), "toujours en état")
	assert_true(closest < 30.0, "elle la rejoint (%.0f m au plus près)" % closest)
	assert_true(guard.sees, "elle la voit")
	assert_true(int(_shots.get("CoastGuard", 0)) >= 2, "le tireur fait feu (%d coups)" % int(_shots.get("CoastGuard", 0)))
	assert_eq(guard.gunner.pose, CharacterVisual.Pose.AIM_TWO, "il la met en joue")


func test_coast_guard_goes_around_a_shoal() -> void:
	GameState.new_game()
	var map := _sea_scene(true)
	var boat := _boat(Vector3(170.0, 0.0, 0.0))
	var player := _player(Vector3(173.0, 1.0, 0.0))
	await physics_frames(20)
	player.enter_vehicle(boat)
	await physics_frames(10)
	var units := _units(map, true)
	_stars(1)
	units._sea_timer = 100.0
	# Le haut-fond est entre elles deux.
	var guard := _guard(units, Vector3(0.0, 0.0, 0.0), -PI * 0.5)
	assert_true(CoastGuard.clear_heading(Vector3(40.0, 0.0, 0.0), Vector3.RIGHT).dot(Vector3.RIGHT) < 0.99, "tout droit : le haut-fond")
	var shallowest := INF
	var closest := INF
	for i in 25:
		await physics_frames(60)
		var p := guard.boat.global_position
		shallowest = minf(shallowest, Sea.depth_at(p.x, p.z))
		closest = minf(closest, _flat_distance(p, boat.global_position))
	assert_true(shallowest > 1.0, "jamais échouée (%.1f m d'eau au moins)" % shallowest)
	assert_true(closest < 30.0, "elle a contourné le haut-fond (%.0f m au plus près)" % closest)


func test_coast_guard_waits_at_the_shore_then_leaves() -> void:
	GameState.new_game()
	var map := _sea_scene()
	var player := _player(Vector3(LAND_X + 12.0, 2.2, 0.0))
	await physics_frames(20)
	var units := _units(map, true)
	_stars(1, player.global_position)
	units._sea_timer = 100.0
	var guard := _guard(units, Vector3(20.0, 0.0, 10.0), -PI * 0.5)
	var wait := CoastGuard.water_near(player.global_position, guard.boat.global_position)
	assert_true(wait.x < LAND_X + 4.0 and wait.x > LAND_X - 20.0, "le point d'attente est au bord de l'eau (x = %.0f)" % wait.x)
	assert_true(Sea.depth_at(wait.x, wait.z) > CoastGuard.MIN_DEPTH, "dans assez d'eau")
	var shallowest := INF
	for i in 14:
		await physics_frames(60)
		var p := guard.boat.global_position
		shallowest = minf(shallowest, Sea.depth_at(p.x, p.z))
	var p := guard.boat.global_position
	assert_true(p.x > LAND_X - 30.0, "elle attend au plus près du rivage (x = %.0f)" % p.x)
	assert_true(shallowest > 1.0, "sans s'échouer (%.1f m)" % shallowest)
	assert_false(units.heroine_at_sea(), "elle est à terre")
	# Recherche finie : la vedette repart au large.
	GameState.wanted.clear(&"debug")
	assert_true(guard.leaving, "elle s'en va")
	assert_false(guard.is_active(), "plus en poursuite")
	# (Face au rivage, elle fait d'abord demi-tour sur place.)
	await physics_frames(600)
	var away := _flat_distance(guard.boat.global_position, player.global_position)
	assert_true(away > _flat_distance(p, player.global_position) + 40.0, "vers le large (%.0f m)" % away)


func test_sinking_a_coast_guard_counts_as_killing_a_cop() -> void:
	GameState.new_game()
	var map := _sea_scene()
	var boat := _boat(Vector3.ZERO)
	var player := _player(Vector3(3.0, 1.0, 0.0))
	await physics_frames(20)
	player.enter_vehicle(boat)
	await physics_frames(5)
	var units := _units(map, false)
	units._update_heroine(DT)
	_stars(2)
	var guard := _guard(units, Vector3(-40.0, 0.0, 0.0))
	_listen()
	guard.boat.damage(1.0)
	units._maintain_sea()
	_stop_listening()
	assert_true(guard.downed, "coulée")
	assert_true(_crimes.has(&"policier_tue"), "un policier tué")
	assert_false(guard.is_active(), "elle ne la poursuit plus")


# --- L'hélicoptère ------------------------------------------------------------------

func test_police_helicopter_at_four_stars() -> void:
	GameState.new_game()
	var map := _land_scene()
	var player := _player(Vector3(0.0, 0.1, 0.0))
	await physics_frames(10)
	var units := _units(map, false)
	units._update_heroine(DT)
	_stars(3)
	units._maintain_air()
	assert_true(units.heli == null, "trois étoiles : pas d'hélicoptère")
	_stars(4)
	units._maintain_air()
	var police := units.heli
	assert_true(police != null, "quatre étoiles : l'hélicoptère arrive")
	if police == null:
		return
	assert_true(police.is_in_group(Combat.TARGET_GROUP), "on peut lui tirer dessus")
	assert_true(Combat.is_airborne(police), "une cible en l'air")
	assert_true(police.heli.data.is_police(), "aux couleurs de la police")
	assert_almost(_flat_distance(police.heli.global_position, player.global_position), PoliceUnits.HELI_SPAWN, 1.0, "il vient de loin")
	assert_almost(police.heli.global_position.y, PoliceUnits.HELI_SPAWN_ALT, 1.0, "en altitude")
	assert_true(police.noise.playing, "on l'entend")
	units.process_mode = Node.PROCESS_MODE_INHERIT
	_listen()
	var lowest := INF
	for i in 18:
		await physics_frames(60)
		if i >= 12:
			lowest = minf(lowest, police.heli.global_position.y)
	assert_true(police.is_active(), "il vole toujours")
	var d := _flat_distance(police.heli.global_position, player.global_position)
	assert_true(d < PoliceHeli.ORBIT + 25.0, "il tourne au-dessus d'elle (%.0f m)" % d)
	var h := police.heli.global_position.y
	assert_between(h, PoliceHeli.HOVER - 12.0, PoliceHeli.HOVER + 15.0, "à sa hauteur de ronde (%.0f m)" % h)
	assert_true(lowest > PoliceHeli.MIN_GAP - 6.0, "jamais trop bas (%.0f m)" % lowest)
	assert_true(police.sees, "il la voit")
	assert_true(GameState.wanted.seen, "la zone de recherche la suit")
	assert_true(int(_shots.get("PoliceHeli", 0)) >= PoliceHeli.BURST, "rafales depuis la porte (%d coups)" % int(_shots.get("PoliceHeli", 0)))
	assert_false(police.light.visible, "le jour, pas de projecteur")
	# La nuit, le projecteur la suit.
	DayNight.night = 1.0
	await physics_frames(5)
	assert_true(police.light.visible and police.beam.visible, "la nuit, le projecteur s'allume")
	var from := police.beam.global_position
	var to_her := (player.global_position - from).normalized()
	assert_true((-police.beam.global_basis.z).normalized().dot(to_her) > 0.98, "le pinceau tombe sur elle")
	assert_true((-police.light.global_basis.z).dot(to_her) > 0.98, "la lumière aussi")
	assert_almost(police.beam.global_basis.z.length(), from.distance_to(player.global_position), 2.0, "jusqu'à elle")
	_stop_listening()


func test_shooting_down_the_police_helicopter() -> void:
	GameState.new_game()
	var map := _land_scene()
	_player(Vector3(0.0, 0.1, 0.0))
	await physics_frames(10)
	var units := _units(map, false)
	units._update_heroine(DT)
	_stars(4)
	units._maintain_air()
	var police := units.heli
	assert_true(police != null, "l'hélicoptère est là")
	if police == null:
		return
	var gun := WeaponCatalog.find(&"pistolet")
	assert_false(police.take_hit(gun.damage, Vector3.ZERO, Vector3.UP, gun), "une balle ne le « tue » pas")
	assert_true(police.heli.health < 1.0 and police.heli.health > 0.9, "mais l'abîme (%.3f)" % police.heli.health)
	# Au-dessus d'elle, elle l'abat.
	police.heli.global_position = Vector3(20.0, 30.0, 0.0)
	_listen()
	police.take_hit(10000.0, Vector3.ZERO, Vector3.UP, gun)
	assert_true(police.heli.is_wrecked(), "abattu")
	units._maintain_air()
	_stop_listening()
	assert_true(_crimes.has(&"policier_tue"), "un policier tué")
	assert_true(units.heli == null, "plus d'hélicoptère en chasse")
	assert_eq(units.heli_wrecks.size(), 1, "l'épave reste un moment")
	assert_false(police.is_target_valid(), "on ne vise plus l'épave")
	units._maintain_air()
	assert_true(units.heli == null, "pas de nouveau tout de suite")
	units._heli_cd = 0.0
	units._maintain_air()
	assert_true(units.heli != null, "un autre, plus tard")


func test_police_helicopter_leaves_under_four_stars() -> void:
	GameState.new_game()
	var map := _land_scene()
	var player := _player(Vector3(0.0, 0.1, 0.0))
	await physics_frames(10)
	var units := _units(map, true)
	_stars(4)
	units._update_heroine(DT)
	var police := units.spawn_heli()
	police.heli.global_position = Vector3(20.0, 32.0, 0.0)
	police.heli.linear_velocity = Vector3.ZERO
	police.heli.forget_impacts()
	await physics_frames(60)
	assert_false(police.leaving, "quatre étoiles : il reste")
	GameState.wanted.stars = 3
	await physics_frames(70)
	assert_true(police.leaving, "trois étoiles : il s'en va")
	var d0 := _flat_distance(police.heli.global_position, player.global_position)
	await physics_frames(240)
	var d1 := _flat_distance(police.heli.global_position, player.global_position)
	assert_true(d1 > d0 + 40.0, "il s'éloigne (%.0f → %.0f m)" % [d0, d1])
	assert_false(police.sees and police.light.visible, "il ne l'éclaire plus")


func test_combat_aims_up_at_flying_targets() -> void:
	var eye := Vector3(0.0, 1.35, 0.0)
	var above := Vector3(0.0, 33.0, -28.0)
	var reach := 38.0
	assert_true(is_inf(Combat.target_score(eye, Vector3.FORWARD, above, reach)), "une personne si haut : non")
	assert_false(is_inf(Combat.target_score(eye, Vector3.FORWARD, above, reach * Combat.AIR_REACH, true)), "un hélicoptère : oui")
	assert_true(is_inf(Combat.target_score(eye, Vector3.FORWARD, above * 3.0, reach * Combat.AIR_REACH, true)), "pas trop loin")


# --- Cinq étoiles -------------------------------------------------------------------

func test_five_stars_seal_the_port_and_the_airfield() -> void:
	GameState.new_game()
	var map := IslandTests._map()
	var at := Vector3(-700.0, 0.0, -500.0)
	at.y = map.ground_at(at.x, at.z)
	var traffic := Traffic.new()
	traffic.map = map
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(traffic)
	traffic._player_pos = at
	var peds := Pedestrians.new()
	peds.map = map
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	var units := PoliceUnits.new()
	units.map = map
	units.traffic = traffic
	units.pedestrians = peds
	units.process_mode = Node.PROCESS_MODE_DISABLED
	units.tracked = func() -> Vector3: return at
	add_node(units)
	units._update_heroine(DT)
	for seal: Array in PoliceUnits.SEALS:
		assert_false(PoliceUnits.seal_spot(map, seal).is_empty(), "%s : sur le plan" % seal[0])
	_stars(4, at)
	units._update_seals()
	assert_true(units.roadblocks.is_empty(), "quatre étoiles : rien de bouclé")
	_stars(5, at)
	units._update_seals()
	assert_eq(units.roadblocks.size(), PoliceUnits.SEALS.size(), "cinq étoiles : trois routes bouclées")
	for seal: Array in PoliceUnits.SEALS:
		var block := units.sealed(seal[0])
		assert_false(block.is_empty(), "%s : barrée" % seal[0])
		if block.is_empty():
			continue
		var cars: Array = block["cars"]
		assert_eq(cars.size(), int(seal[3]), "%s : %d voitures" % [seal[0], int(seal[3])])
		var spot := PoliceUnits.seal_spot(map, seal)
		var road := map.roads[spot[0]]
		var center: Vector3 = block["at"]
		for car: PoliceCar in cars:
			var p := car.vehicle.global_position
			assert_true(_flat_distance(p, center) < road.half_width + 1.0, "%s : en travers de la route" % seal[0])
			assert_eq(car.task, PoliceCar.Task.BLOCK, "%s : en barrage" % seal[0])
		var guards := 0
		for cop in units.cops:
			if cars.has(cop.car):
				guards += 1
		assert_eq(guards, cars.size(), "%s : un policier en faction par voiture" % seal[0])
	# La piste est barrée à l'est des avionnettes.
	var runway: Vector3 = units.sealed("Piste d'envol")["at"]
	for plane: Dictionary in map.airfield["planes"]:
		if plane["kind"] == &"avionnette":
			assert_true(runway.x > (plane["position"] as Vector3).x + 20.0, "barrage à l'est des avionnettes")
	for spot in AircraftSpots.spots_of(map):
		assert_true(_flat_distance(runway, spot["position"]) > 25.0, "%s : pas sous le barrage" % spot["file"])
	# Loin d'elle, les policiers en faction restent à leur poste.
	units._despawn_far()
	assert_eq(units.roadblocks.size(), PoliceUnits.SEALS.size(), "toujours bouclé")
	var posted := 0
	for cop in units.cops:
		if cop.car and cop.alive:
			posted += 1
	assert_eq(posted, 7, "les sept policiers en faction")
	# Recherche finie : on lève tout (hors de vue).
	GameState.wanted.clear(&"debug")
	units._despawn_far()
	assert_true(units.roadblocks.is_empty(), "plus rien de bouclé")
	assert_true(units.cars.is_empty(), "les voitures sont reparties")


func test_no_seal_right_under_her_nose() -> void:
	GameState.new_game()
	var map := IslandTests._map()
	var spot := PoliceUnits.seal_spot(map, PoliceUnits.SEALS[0])
	var at: Vector3 = IslandBuilder.road_point(map.roads[spot[0]], spot[1])[0] + Vector3(30.0, 0.0, 0.0)
	var traffic := Traffic.new()
	traffic.map = map
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(traffic)
	var units := PoliceUnits.new()
	units.map = map
	units.traffic = traffic
	units.process_mode = Node.PROCESS_MODE_DISABLED
	units.tracked = func() -> Vector3: return at
	add_node(units)
	units._update_heroine(DT)
	_stars(5, at)
	units._update_seals()
	assert_true(units.sealed(PoliceUnits.SEALS[0][0]).is_empty(), "pas de barrage qui apparaît sous ses yeux")
