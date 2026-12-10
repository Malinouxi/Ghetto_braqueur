extends TestSuite
## Courses et sauts du J7 : le Tour de l'île en bateau (portes en eau
## profonde, loin des côtes, du yacht et des bateaux au large ; bouées), le
## Circuit des Anneaux (anneaux au-dessus de tout, montées à la portée d'une
## avionnette ; passer dans l'anneau, pas à côté), les tremplins flottants
## (eau profonde devant et derrière ; le jet-ski monte la pente et décolle ;
## sauts uniques payés une fois) ; GPS des courses à vol d'oiseau, sans
## « Vous êtes arrivée » à chaque porte.

const IslandTests := preload("res://tests/unit/test_island.gd")
const SeaTests := preload("res://tests/unit/test_sea.gd")
const JETSKI := "res://data/boats/delfin_900.tres"

var _world: IslandWorld
var _toasts: Array[String] = []


func cleanup() -> void:
	Input.action_release(&"accelerate")
	if EventBus.toast_requested.is_connected(_on_toast):
		EventBus.toast_requested.disconnect(_on_toast)
	_toasts.clear()
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	super()
	Sea.reset()
	SeaJumps.ramps.clear()
	Engine.time_scale = 1.0
	SaveGame.erase()
	GameState.new_game()


static func _map() -> IslandMap:
	return IslandTests._map()


func _on_toast(text: String) -> void:
	_toasts.append(text)


## Un monde réduit (comme test_wilds) : la carte, l'héroïne, le GPS, les
## missions et une course.
func _race_world(race: Race) -> Race:
	GameState.new_game()
	_world = IslandWorld.new()
	_world.map = _map()
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	_world.gps = Gps.new()
	_world.gps.map = _map()
	_world.gps.tracked = _world.actor_position
	add_node(_world.gps)
	_world.is_ready = true
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	race.missions = missions
	race.map = _map()
	add_node(race)
	EventBus.toast_requested.connect(_on_toast)
	return race


func _drive(v: Vehicle, at: Vector3) -> void:
	v.global_position = at
	v.freeze = true
	_world.player.enter_vehicle(v)


func _place(at: Vector3) -> void:
	_world.player.vehicle.global_position = at


## Distance (m) de `p` à la coque de La Dolce Mafia (rectangle à plat).
static func _yacht_gap(map: IslandMap, p: Vector3) -> float:
	var yacht: Dictionary = map.marina["mafia"]
	var local := Transform3D(Basis(Vector3.UP, yacht["yaw"]), yacht["position"]).affine_inverse() * p
	var dx := maxf(absf(local.x) - float(yacht["beam"]) * 0.5, 0.0)
	var dz := maxf(absf(local.z) - float(yacht["length"]) * 0.5, 0.0)
	return Vector2(dx, dz).length()


## Distance (m, à plat) de `p` à la boucle des bateaux au large.
static func _sea_lane_gap(p: Vector3) -> float:
	var best := INF
	var route := IslandLayout.SEA_ROUTE
	for i in route.size():
		var a := route[i]
		var b := route[(i + 1) % route.size()]
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a, b)
		best = minf(best, q.distance_to(Vector2(p.x, p.z)))
	return best


# --- Tour de l'île --------------------------------------------------------------

func test_boat_race_course_stays_in_open_water() -> void:
	var map := _map()
	var gates := BoatRace.gates()
	assert_true(gates.size() >= 25, "portes (%d)" % gates.size())
	var length := 0.0
	var shallowest := INF
	var closest_coast := INF
	var closest_yacht := INF
	for i in gates.size():
		var a := gates[i]
		var b := gates[(i + 1) % gates.size()]
		length += a.distance_to(b)
		for k in 41:
			var p := a.lerp(b, k / 40.0)
			shallowest = minf(shallowest, -map.height_at(p.x, p.z))
			closest_coast = minf(closest_coast, -map.coast_distance_at(p.x, p.z))
			closest_yacht = minf(closest_yacht, _yacht_gap(map, p))
		for buoy in BoatRace.buoys_of(i):
			assert_true(map.height_at(buoy.x, buoy.y) < -3.0, "bouée de la porte %d en eau profonde" % i)
	assert_between(length, 7000.0, 10000.0, "un vrai tour de l'île (%d m)" % length)
	assert_true(shallowest > 2.5, "toujours assez d'eau (%.1f m au plus bas)" % shallowest)
	assert_true(closest_coast > 30.0, "loin des côtes (%.0f m au plus près)" % closest_coast)
	assert_true(closest_yacht > 30.0, "loin du yacht (%.0f m)" % closest_yacht)
	# Le départ est à la sortie de la marina, au large des pontons.
	var marina := Vector2(L_marina().x, L_marina().y)
	assert_true(Vector2(gates[0].x, gates[0].z).distance_to(marina) < 600.0, "départ près de la marina")
	# Une porte face à la course : les bouées de part et d'autre du chemin.
	var pair := BoatRace.buoys_of(5)
	var mid := (pair[0] + pair[1]) * 0.5
	assert_true(mid.distance_to(Vector2(gates[5].x, gates[5].z)) < 0.1, "porte centrée")
	assert_almost(pair[0].distance_to(pair[1]), BoatRace.GATE_HALF * 2.0, 0.01, "largeur de la porte")
	var along := BoatRace.gate_along(5)
	assert_almost((pair[1] - pair[0]).normalized().dot(Vector2(along.x, along.z)), 0.0, 0.01, "en travers de la course")


static func L_marina() -> Vector2:
	for l: Dictionary in IslandLayout.LANDMARKS:
		if l["name"] == "Marina":
			return l["at"]
	return Vector2.ZERO


func test_boat_race() -> void:
	var race := _race_world(BoatRace.new()) as BoatRace
	var missions := race.missions
	var start := race.start_point()
	var car := Vehicle.create(load("res://data/vehicles/mulo_4x4.tres"))
	add_node(car)
	_drive(car, start + Vector3(4.0, 0.5, 0.0))
	assert_eq(race.button_text(car), "", "en voiture : pas de bouton")
	_world.player.exit_vehicle()
	var boat := Boat.create_boat(load("res://data/boats/cigarro_veloz.tres"))
	add_node(boat)
	_drive(boat, start + Vector3(200.0, 0.0, 0.0))
	assert_eq(race.button_text(boat), "", "loin du départ : pas de bouton")
	assert_eq(Race.button_for(boat), null, "aucune course ici")
	_place(start + Vector3(5.0, 0.0, 0.0))
	assert_eq(race.button_text(boat), "Tour de l'île", "au départ : le bouton")
	assert_eq(Race.button_for(boat), race, "le HUD le trouve")
	await physics_frames(1)
	assert_eq(race.buoys.filter(func(b: MeshInstance3D) -> bool: return b.visible).size(), 2, "avant la course : les bouées du départ")
	var money := GameState.money
	race.press(boat)
	assert_true(missions.is_running(), "course lancée")
	assert_eq(race.button_text(boat), "Abandonner la course", "le bouton permet d'abandonner")
	var count := missions.run.data.steps.size()
	assert_eq(count, BoatRace.gates().size(), "une étape par porte, retour au départ")
	for i in count:
		var go := missions.run.current() as StepGoTo
		await physics_frames(2)
		assert_true(go.direct, "porte %d : GPS à vol d'oiseau" % i)
		if i == 0:
			assert_true(_world.gps.held and _world.gps.direct, "GPS tenu par la course")
			assert_eq(_world.gps.route.size(), 2, "une ligne droite")
			# Bouées de la porte visée et de la suivante.
			var shown := BoatRace.buoys_of(1)
			assert_true(race.buoys[2].visible and race.buoys[3].visible, "bouées de la porte visée")
			assert_true(Vector2(race.buoys[2].position.x, race.buoys[2].position.z).distance_to(shown[0]) < 0.1, "à leur place")
			assert_true(race.buoys[4].visible, "et de la suivante")
		# À 20 m de la porte, le GPS ne dit pas « Vous êtes arrivée ».
		_place(go.point + Vector3(go.radius + 3.0, 0.0, 0.0))
		await physics_frames(2)
		assert_eq(missions.run.step, i, "pas encore passée")
		_place(go.point)
		await physics_frames(2)
		if missions.run:
			assert_eq(missions.run.step, i + 1, "porte %d passée" % (i + 1))
	assert_eq(missions.run, null, "arrivée")
	assert_false(_toasts.has("Vous êtes arrivée."), "pas de « Vous êtes arrivée » aux portes")
	assert_true(BoatRace.record() > 0.0, "record noté")
	assert_eq(GameState.money, money + Race.FIRST_REWARD, "prime de la première arrivée")
	assert_false(GameState.flags.has("mission_job_tour_ile"), "pas de progression de l'histoire")
	await physics_frames(1)
	assert_false(race.buoys[2].visible, "course finie : plus de bouées de porte")
	# Course perdue : les bateaux ne « coulent » pas dans les creux de la houle.
	_place(start)
	race.press(boat)
	_place(Vector3(start.x, -1.2, start.z))
	await physics_frames(3)
	assert_false(missions.run.failed, "un bateau dans un creux n'est pas au fond de l'eau")
	race.press(boat)
	assert_eq(missions.run, null, "abandonnée")


# --- Circuit des Anneaux ------------------------------------------------------------

func test_air_race_rings_are_flyable() -> void:
	var map := _map()
	var rings := AirRace.rings_of(map)
	assert_eq(rings.size(), IslandLayout.AIR_RACE.size(), "un repère par anneau")
	var start := AirRace.start_of(map)
	var previous := start
	var length := 0.0
	for i in rings.size():
		var ring := rings[i]
		var c := ring.origin
		var spec: Vector3 = IslandLayout.AIR_RACE[i]
		var floor_y := AirRace.floor_under(map, c.x, c.z, AirRace.CLEAR_RADIUS)
		assert_almost(c.y - floor_y, spec.y, 0.01, "anneau %d à sa hauteur au-dessus de tout" % i)
		assert_true(c.y - maxf(map.height_at(c.x, c.z), 0.0) >= AirRace.RING_RADIUS + 2.0, "anneau %d : on passe dessous sans toucher le sol" % i)
		var grid := Rect2(IslandLayout.GRID_ORIGIN, Vector2(IslandLayout.GRID_CELLS) * IslandLayout.CELL)
		assert_true(grid.grow(-100.0).has_point(Vector2(c.x, c.z)), "anneau %d au-dessus de l'île (pas de turbulences)" % i)
		# Il fait face à la course.
		var next := rings[i + 1].origin if i + 1 < rings.size() else c + (c - previous)
		var dir := next - previous
		dir.y = 0.0
		assert_true(ring.basis.z.normalized().dot(dir.normalized()) > 0.95, "anneau %d face à la course" % i)
		# Une avionnette (montée de 6 m/s à 55 m/s) y arrive : au départ, après
		# 350 m de roulage.
		var flat := Vector2(c.x - previous.x, c.z - previous.z).length()
		var run := flat - (350.0 if i == 0 else 0.0)
		assert_true((c.y - previous.y) / run < 0.11, "anneau %d : montée possible (%.0f m sur %.0f m)" % [i, c.y - previous.y, run])
		length += previous.distance_to(c)
		previous = c
	assert_between(length, 5000.0, 10000.0, "longueur du circuit (%d m)" % length)
	var data := AirRace.build_course(map)
	assert_eq(data.steps.size(), rings.size(), "une étape par anneau")
	var last := data.steps[data.steps.size() - 1] as StepGoTo
	assert_true(last.ring and last.time_limit > length / AirRace.MIN_PACE, "anneaux, limite large (%d s)" % last.time_limit)
	assert_eq(AirRace.build_course(null), null, "sans carte : pas de circuit")


func test_ring_step_counts_only_through_the_ring() -> void:
	var go := StepGoTo.new()
	go.radius = AirRace.PASS_RADIUS
	go.ring = true
	var c := Vector3(10.0, 80.0, 20.0)
	assert_true(go.reached(c + Vector3(3.0, -4.0, 1.0), c), "dans l'anneau")
	assert_false(go.reached(c + Vector3(0.0, 20.0, 0.0), c), "au-dessus : raté")
	assert_false(go.reached(c + Vector3(0.0, -15.0, 0.0), c), "dessous : raté")
	assert_false(go.shows_marker(null), "pas de repère au sol")
	assert_true(go.flies_there(null), "GPS à vol d'oiseau")
	go.ring = false
	assert_true(go.reached(c + Vector3(0.0, 5.0, 0.0), c), "une porte au sol tolère 6 m de haut")
	assert_true(go.shows_marker(null), "repère au sol pour une porte")


func test_air_race() -> void:
	var race := _race_world(AirRace.new()) as AirRace
	var missions := race.missions
	var start := race.start_point()
	assert_eq(race.rings.size(), IslandLayout.AIR_RACE.size(), "anneaux posés")
	var boat := Boat.create_boat(load(JETSKI))
	add_node(boat)
	_drive(boat, start + Vector3(4.0, 0.0, 0.0))
	assert_eq(race.button_text(boat), "", "en jet-ski : pas de bouton")
	_world.player.exit_vehicle()
	var plane := Airplane.create_plane(VehicleCatalog.aircraft("gaviota"))
	add_node(plane)
	_drive(plane, start + Vector3(10.0, 0.05, 0.0))
	assert_eq(race.button_text(plane), "Circuit des Anneaux", "au départ : le bouton")
	_place(start + Vector3(10.0, 40.0, 0.0))
	assert_eq(race.button_text(plane), "", "en l'air au-dessus du départ : pas de bouton")
	_place(start + Vector3(10.0, 0.05, 0.0))
	race.press(plane)
	assert_true(missions.is_running(), "course lancée")
	await physics_frames(2)
	assert_false(missions.marker.visible, "pas de repère au sol pour un anneau")
	assert_true(race._next.visible, "l'anneau visé brille")
	var first := race.rings[0].origin
	# À côté de l'anneau : rien.
	_place(first + Vector3(0.0, AirRace.RING_RADIUS + 6.0, 0.0))
	await physics_frames(2)
	assert_eq(missions.run.step, 0, "au-dessus de l'anneau : pas passé")
	for i in race.rings.size():
		_place(race.rings[i].origin)
		await physics_frames(2)
		if missions.run:
			assert_eq(missions.run.step, i + 1, "anneau %d passé" % (i + 1))
			# Passés, plus celui qui brille (dessiné à part).
			assert_eq(race.hidden_rings.size(), i + 2, "anneaux passés cachés")
			assert_true(race._next.position.distance_to(race.rings[i + 1].origin) < 0.1, "le suivant brille")
	assert_eq(missions.run, null, "arrivée")
	assert_true(AirRace.record() > 0.0, "record noté")
	await physics_frames(1)
	assert_eq(race.hidden_rings.size(), 0, "course finie : tous les anneaux reviennent")
	assert_false(race._next.visible, "plus d'anneau visé")


# --- Tremplins flottants ------------------------------------------------------------

func test_sea_jumps_sit_in_deep_water() -> void:
	var map := _map()
	var ramps := SeaJumps.from_layout()
	assert_eq(ramps.size(), 6, "six tremplins")
	var gates := BoatRace.gates()
	for i in ramps.size():
		var r := ramps[i]
		for k in 21:
			# De 45 m avant (l'élan) à 45 m après la lèvre (la retombée).
			var p := r.position + r.forward * lerpf(-45.0 - SeaJumps.LENGTH * 0.5, SeaJumps.LENGTH * 0.5 + 45.0, k / 20.0)
			for s in [-3.0, 0.0, 3.0]:
				var q: Vector3 = p + r.right() * s
				assert_true(map.height_at(q.x, q.z) < -2.0, "tremplin %d : assez d'eau (%.1f m en %s)" % [i, -map.height_at(q.x, q.z), q])
		assert_true(-map.coast_distance_at(r.position.x, r.position.z) > 30.0, "tremplin %d loin du rivage" % i)
		assert_true(_sea_lane_gap(r.position) > 60.0, "tremplin %d hors de la route des bateaux" % i)
		var race_gap := INF
		for g in gates.size():
			var q := Geometry2D.get_closest_point_to_segment(Vector2(r.position.x, r.position.z),
					Vector2(gates[g].x, gates[g].z), Vector2(gates[(g + 1) % gates.size()].x, gates[(g + 1) % gates.size()].z))
			race_gap = minf(race_gap, q.distance_to(Vector2(r.position.x, r.position.z)))
		assert_true(race_gap > 20.0, "tremplin %d à côté du tour de l'île, pas dessus (%.0f m)" % [i, race_gap])


func test_ramp_surface() -> void:
	var jumps := SeaJumps.new()
	add_node(jumps)
	assert_eq(SeaJumps.ramps.size(), IslandLayout.SEA_JUMPS.size(), "tremplins en service")
	var r := SeaJumps.ramps[0]
	var back := r.position - r.forward * (SeaJumps.LENGTH * 0.5 - 0.01)
	var lip := r.position + r.forward * (SeaJumps.LENGTH * 0.5 - 0.01)
	assert_almost(SeaJumps.surface_at(back.x, back.z), SeaJumps.BASE, 0.01, "le bas trempe")
	assert_almost(SeaJumps.surface_at(lip.x, lip.z), SeaJumps.LIP, 0.01, "la lèvre")
	var beside := r.position + r.right() * (SeaJumps.WIDTH * 0.5 + 0.5)
	assert_eq(SeaJumps.surface_at(beside.x, beside.z), -INF, "à côté : rien")
	assert_true(r.lip().distance_to(Vector3(lip.x, SeaJumps.LIP, lip.z)) < 0.05, "milieu de la lèvre")
	jumps.free()
	assert_eq(SeaJumps.ramps.size(), 0, "plus de tremplins sans île")
	assert_eq(SeaJumps.surface_at(back.x, back.z), -INF, "plus de surface")


## Un jet-ski lancé monte la pente et décolle : il vole loin, retombe à plat.
func test_jet_ski_jumps_off_a_ramp() -> void:
	SeaTests_sea()
	var jumps := SeaJumps.new()
	add_node(jumps)
	var ramp := SeaJumps.Ramp.new()
	ramp.position = Vector3(0.0, 0.0, -20.0)
	ramp.forward = Vector3.FORWARD
	SeaJumps.ramps.clear()
	SeaJumps.ramps.append(ramp)
	var ski := Boat.create_boat(load(JETSKI))
	ski.transform = Transform3D(Basis(), Vector3(0.0, 0.0, 40.0))
	add_node(ski)
	var skipper := Node.new()
	add_node(skipper)
	await physics_frames(20)
	ski.set_driver(skipper)
	ski.input_throttle = 1.0
	var took_off := false
	var top := -INF
	var air_frames := 0
	var landed_at := Vector3.INF
	for i in 600:
		await physics_frames(1)
		top = maxf(top, ski.global_position.y)
		if ski.in_air():
			took_off = true
			air_frames += 1
		elif took_off:
			landed_at = ski.global_position
			break
	assert_true(took_off, "il décolle de la lèvre")
	assert_true(top > SeaJumps.LIP, "il passe au-dessus de la lèvre (%.1f m)" % top)
	var airtime := air_frames / float(Engine.physics_ticks_per_second)
	print("      saut : %.2f s en l'air, %.1f m après la lèvre, %.1f m de haut" % [airtime, ramp.lip().z - landed_at.z, top])
	assert_true(airtime >= SeaJumps.MIN_AIRTIME, "assez longtemps en l'air (%.2f s)" % airtime)
	assert_true(landed_at != Vector3.INF and ramp.lip().z - landed_at.z >= SeaJumps.MIN_DISTANCE,
			"retombé loin de la lèvre (%.1f m)" % (ramp.lip().z - landed_at.z))
	await physics_frames(10)
	assert_true(ski.global_basis.y.dot(Vector3.UP) > 0.7, "à plat")


## Au guidon, gaz à fond : le saut unique est compté (prime, compteur) et le
## ralenti s'arrête à la retombée.
func test_player_jump_is_tracked() -> void:
	GameState.new_game()
	SeaTests_sea()
	var jumps := SeaJumps.new()
	add_node(jumps)
	var ramp := SeaJumps.Ramp.new()
	ramp.position = Vector3(0.0, 0.0, -20.0)
	ramp.forward = Vector3.FORWARD
	SeaJumps.ramps.clear()
	SeaJumps.ramps.append(ramp)
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = Vector3(3.0, 0.5, 40.0)
	add_node(player)
	var ski := Boat.create_boat(load(JETSKI))
	ski.transform = Transform3D(Basis(), Vector3(0.0, 0.0, 40.0))
	add_node(ski)
	await physics_frames(20)
	player.enter_vehicle(ski)
	var money := GameState.money
	Input.action_press(&"accelerate")
	var slowed := false
	for i in 600:
		await physics_frames(1)
		slowed = slowed or Engine.time_scale < 1.0
		if SeaJumps.done(0):
			break
	Input.action_release(&"accelerate")
	assert_true(slowed, "ralenti pendant le premier saut")
	assert_true(SeaJumps.done(0), "saut unique compté")
	assert_eq(GameState.money, money + SeaJumps.REWARD, "prime")
	assert_eq(Engine.time_scale, 1.0, "ralenti fini à la retombée")


func SeaTests_sea() -> void:
	var map := SeaTests._flat_map(-10.0)
	# Grille plus grande que celle de test_sea (le jet-ski prend de l'élan).
	map.setup(Vector2(-200.0, -200.0), 8.0, Vector2i(50, 50))
	map.heights.fill(-10.0)
	map.coast.fill(0.0)
	Sea.setup(map)
	add_node(Sea.new())


func test_sea_jump_rewards() -> void:
	GameState.new_game()
	var jumps := SeaJumps.new()
	add_node(jumps)
	EventBus.toast_requested.connect(_on_toast)
	var money := GameState.money
	assert_false(jumps.land(2, 0.5, 30.0, true), "trop court en l'air")
	assert_false(jumps.land(2, 1.2, 8.0, true), "trop près")
	assert_false(jumps.land(2, 1.2, 30.0, false), "retombé sur le dos")
	assert_eq(GameState.money, money, "pas de prime")
	assert_true(jumps.land(2, 1.2, 30.0, true), "saut réussi")
	assert_true(SeaJumps.done(2), "noté")
	assert_eq(GameState.money, money + SeaJumps.REWARD, "prime")
	assert_true(_toasts.back().begins_with("SAUT EN MER ! 1/6"), "compteur (%s)" % _toasts.back())
	assert_true(jumps.land(2, 1.2, 30.0, true), "encore réussi")
	assert_eq(GameState.money, money + SeaJumps.REWARD, "une seule prime par tremplin")
	assert_false(SeaJumps.done(0), "les autres restent à faire")
