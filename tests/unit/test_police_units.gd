extends TestSuite
## Police dans les rues (J4) : commissariat et hôpital, voiture de police
## (gyrophare, sirène), policiers (cibles, témoins), menottes et sortie du
## commissariat, réveil à l'hôpital, renforts, tirs selon les étoiles,
## barrages, et une voiture en poursuite qui pile à côté de l'héroïne à pied.

const IslandTests := preload("res://tests/unit/test_island.gd")
const DT := 1.0 / 60.0

var _crimes: Array = []
var _shots := 0


static func _map() -> IslandMap:
	return IslandTests._map()


# --- Commissariat et hôpital --------------------------------------------------------

func test_services_stand_in_town_off_the_roads() -> void:
	var map := _map()
	var kinds := map.services.map(func(s: IslandMap.Service) -> StringName: return s.kind)
	assert_eq(kinds.count(ServiceModel.COMMISSARIAT), 1, "un commissariat")
	assert_eq(kinds.count(ServiceModel.HOPITAL), 1, "un hôpital")
	for kind: StringName in [ServiceModel.COMMISSARIAT, ServiceModel.HOPITAL]:
		var svc := map.service(kind)
		assert_true(svc != null, "%s placé" % kind)
		if svc == null:
			continue
		var size := ServiceModel.size_of(kind)
		# Pas d'immeuble sur l'emprise.
		var footprint := IslandMap.Building.new()
		footprint.position = svc.position
		footprint.size = size
		footprint.yaw = svc.yaw
		var overlaps := 0
		for b in map.buildings:
			if b.position.distance_to(svc.position) < 80.0 and IslandTests._footprints_overlap(footprint, b):
				overlaps += 1
		assert_eq(overlaps, 0, "%s : aucun immeuble dessus" % svc.name)
		# Ni sur la chaussée (coins et milieu des bords de l'emprise).
		var xf := svc.transform()
		var on_road := 0
		for lx: float in [-0.5, 0.0, 0.5]:
			for lz: float in [-0.5, 0.0, 0.5]:
				var p := xf * Vector3(lx * size.x, 0.0, lz * size.z)
				if map.road_clearance_at(p.x, p.z).x < 0.0:
					on_road += 1
		assert_eq(on_road, 0, "%s : pas sur la route" % svc.name)
		# On ressort dans la cour, au bord de la rue, face à elle.
		var exit := svc.exit
		var clearance := _road_edge_distance(map, exit)
		assert_between(clearance, 0.5, 14.0, "%s : sortie près de la rue, pas dessus" % svc.name)
		var ahead := svc.exit_transform() * Vector3(0.0, 0.0, -4.0)
		assert_true(_road_edge_distance(map, ahead) < clearance - 3.0, "%s : on sort face à la rue" % svc.name)
		assert_almost(exit.y, map.height_at(exit.x, exit.z), 0.05, "%s : sortie au sol" % svc.name)
		# Les enseignes sont devant leurs panneaux (pas cachées dedans).
		for sign: Array in ServiceModel.signs(kind):
			var at: Vector3 = sign[1]
			assert_true(at.z < ServiceModel.facade_z(kind) - 0.15, "%s : enseigne « %s » devant la façade" % [svc.name, sign[0]])
		var built := ServiceModel.build(kind, svc.foundation)
		assert_true((built["mesh"] as ArrayMesh).get_surface_count() >= 2, "%s : maillage" % svc.name)
		assert_true((built["shapes"] as Array).size() >= 1, "%s : on ne traverse pas les murs" % svc.name)
	var spots := ServiceModel.parking_spots(ServiceModel.COMMISSARIAT)
	assert_eq(spots.size(), 2, "deux voitures de patrouille garées devant le commissariat")
	var fz := ServiceModel.facade_z(ServiceModel.COMMISSARIAT)
	for spot in spots:
		assert_between(spot.origin.z, fz - ServiceModel.COURTYARD, fz - 1.0, "garée dans la cour")
	assert_true(ServiceModel.parking_spots(ServiceModel.HOPITAL).is_empty(), "pas de police à l'hôpital")


func test_police_car_has_light_bar_and_siren() -> void:
	assert_eq(Services.PATROL_CAR.body_style, &"police", "voiture de police")
	var v := Vehicle.create(Services.PATROL_CAR)
	add_node(v)
	var bar := v.find_child("Gyrophare", true, false) as GeometryInstance3D
	assert_true(bar != null, "un gyrophare sur le toit")
	assert_false(v.siren_on, "éteint au départ")
	v.set_siren(true)
	assert_true(v.siren_on, "sirène allumée")
	assert_eq(bar.get_instance_shader_parameter(&"active"), 1.0, "les gyrophares tournent")
	var siren := v.find_child("Sirene", true, false) as AudioStreamPlayer3D
	assert_true(siren != null, "on l'entend")
	var wail := PoliceSounds.get_sound(&"sirene") as AudioStreamWAV
	assert_eq(wail.loop_mode, AudioStreamWAV.LOOP_FORWARD, "la sirène boucle")
	v.set_siren(false)
	assert_eq(bar.get_instance_shader_parameter(&"active"), 0.0, "gyrophares coupés")
	var plain := Vehicle.create(VehicleCatalog.load_all()[0])
	add_node(plain)
	plain.set_siren(true)
	assert_true(plain.find_child("Sirene", true, false) == null, "pas de sirène sur une voiture normale")


func test_attacking_the_police_is_serious() -> void:
	var w := Wanted.new()
	w.report(&"policier_agresse", Vector3.ZERO)
	assert_eq(w.stars, 1, "frapper un policier : une étoile")
	var w2 := Wanted.new()
	w2.report(&"policier_tue", Vector3.ZERO)
	assert_eq(w2.stars, 2, "tuer un policier : deux étoiles d'emblée")
	w2.report(&"policier_tue", Vector3.ZERO)
	assert_eq(w2.stars, 3, "un deuxième : une étoile de plus")


# --- Les policiers à pied -----------------------------------------------------------

func test_cop_is_a_target_and_hurting_one_is_a_crime() -> void:
	GameState.new_game()
	var at := _center()
	var player := _heroine_at(at)
	var units := _units(_peds())
	units._update_heroine(DT)
	var cop := units._new_cop(at + Vector3(3.0, 0.0, 0.0), 0.0)
	var buddy := units._new_cop(at + Vector3(12.0, 0.0, 0.0), 0.0)
	buddy.patrol(0, 1.0, 0.0, 1.0)
	assert_true(cop.is_in_group(Combat.TARGET_GROUP), "on peut le viser")
	assert_true(cop.is_target_valid() and cop.can_take_hit(), "il encaisse")
	assert_true(cop.is_threat(), "armé : une menace")
	_listen_crimes()
	# (Une arme à feu : pas de chute au hasard comme avec les poings.)
	var gun := WeaponCatalog.find(&"pistolet")
	assert_false(cop.take_hit(10.0, player.global_position, Vector3.RIGHT, gun), "une égratignure ne le tue pas")
	assert_eq(_crime_kinds(), [&"policier_agresse"], "blesser un policier est un délit")
	assert_eq(buddy.state, Cop.State.CHASE, "son collègue lui court après")
	assert_true(cop.take_hit(500.0, player.global_position, Vector3.RIGHT, gun), "une balle de trop")
	assert_eq(_crime_kinds(), [&"policier_agresse", &"policier_tue"], "tuer un policier aussi")
	assert_false(cop.is_target_valid(), "à terre, on ne le vise plus")
	_stop_listening()


func test_crime_under_police_eyes_is_reported_at_once() -> void:
	GameState.new_game()
	var at := _center()
	var peds := _peds()
	var police := Police.new()
	police.map = _map()
	police.pedestrians = peds
	police.tracked = func() -> Vector3: return at
	police.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(police)
	police.units._new_cop(at + Vector3(60.0, 0.0, 0.0), 0.0)
	_crime(&"agression", at)
	assert_eq(GameState.wanted.stars, 0, "trop loin : le policier n'a rien vu")
	police.units._new_cop(at + Vector3(10.0, 0.0, 4.0), 0.0)
	_crime(&"agression", at)
	assert_eq(GameState.wanted.stars, 1, "sous ses yeux : une étoile tout de suite")
	assert_eq(police.active_calls(), 0, "pas besoin de cabine")
	GameState.new_game()


# --- Menottes et hôpital ------------------------------------------------------------

func test_arrest_takes_her_to_the_station() -> void:
	GameState.new_game()
	GameState.money = 200
	GameState.arsenal.give(&"pistolet", 24)
	var at := _center()
	var player := _heroine_at(at)
	var station := Transform3D(Basis.IDENTITY, player.global_position + Vector3(30.0, 0.0, 0.0))
	player.station_transform = station
	GameState.wanted.report(&"agression", at)
	var units := _units(_peds())
	units._update_heroine(DT)
	var cop := units._new_cop(player.global_position + Vector3(1.0, 0.0, 0.0), 0.0)
	cop.state = Cop.State.CHASE
	var peak := 0.0
	for i in int(PoliceUnits.ARREST_TIME / DT) + 5:
		units._check_arrest(DT)
		peak = maxf(peak, units.arrest_progress())
		if player.is_arrested():
			break
	assert_true(peak > 0.8, "la jauge des menottes se remplit")
	assert_true(player.is_arrested(), "menottée")
	assert_true(player.is_down(), "elle ne fait plus rien")
	await physics_frames(int(Player.ARREST_TIME * 60.0) + 20)
	assert_false(player.is_arrested(), "libérée")
	assert_true(player.global_position.distance_to(station.origin) < 1.5, "elle ressort du commissariat")
	assert_eq(GameState.wanted.stars, 0, "plus recherchée")
	assert_eq(GameState.money, 170, "amende : 15 % de son argent")
	assert_false(GameState.arsenal.has(&"pistolet"), "armes confisquées")
	GameState.new_game()


func test_arrest_needs_a_cop_right_next_to_her() -> void:
	GameState.new_game()
	var at := _center()
	var player := _heroine_at(at)
	var units := _units(_peds())
	units._update_heroine(DT)
	var cop := units._new_cop(player.global_position + Vector3(4.0, 0.0, 0.0), 0.0)
	cop.state = Cop.State.CHASE
	for i in 120:
		units._check_arrest(DT)
	assert_eq(units.arrest_progress(), 0.0, "pas recherchée : pas de menottes")
	GameState.wanted.report(&"agression", at)
	for i in 120:
		units._check_arrest(DT)
	assert_eq(units.arrest_progress(), 0.0, "à 4 m, il ne la tient pas")
	assert_false(player.is_arrested(), "libre")
	GameState.new_game()


func test_death_wakes_her_at_the_hospital() -> void:
	GameState.new_game()
	GameState.money = 100
	var player := _heroine_at(_center())
	var hospital := Transform3D(Basis.IDENTITY, player.global_position + Vector3(-25.0, 0.0, 10.0))
	player.hospital_transform = hospital
	player.hurt(1000.0, "Test")
	assert_true(player.is_dead(), "morte")
	await physics_frames(int(Player.DEATH_TIME * 60.0) + 30)
	assert_false(player.is_dead(), "réveillée")
	assert_true(player.global_position.distance_to(hospital.origin) < 1.5, "à l'hôpital, pas à la planque")
	assert_eq(GameState.health, GameState.MAX_HEALTH, "soignée")
	GameState.new_game()


# --- Poursuite ------------------------------------------------------------------------

func test_reinforcements_come_after_the_response_delay() -> void:
	GameState.new_game()
	var at := _center()
	var traffic := _traffic(at)
	var units := _units(null, traffic)
	units.tracked = func() -> Vector3: return at
	units._update_heroine(DT)
	GameState.wanted.add_star(at)
	GameState.wanted.add_star(at)
	assert_eq(GameState.wanted.stars, 2, "deux étoiles")
	units._on_wanted()
	var response := _map().zone_at(at.x, at.z).police_response_s
	for i in int((response - 0.5) / DT):
		units._dispatch(DT)
	assert_eq(units.pursuing_count(), 0, "personne avant le délai d'intervention du quartier")
	for i in int((PoliceUnits.REINFORCE_EVERY[2] * (PoliceUnits.UNITS[2] - 1) + 1.5) / DT):
		units._dispatch(DT)
	assert_eq(units.pursuing_count(), PoliceUnits.UNITS[2], "trois voitures à deux étoiles, une à la fois")
	for car in units.cars:
		assert_true(car.vehicle.siren_on, "sirène hurlante")
		assert_eq(car.mode, TrafficCar.Mode.PHYSICS, "en poursuite, elle conduit vraiment")
	for i in 120:
		units._dispatch(DT)
	assert_eq(units.pursuing_count(), PoliceUnits.UNITS[2], "pas plus de voitures que les étoiles n'en demandent")
	GameState.wanted.clear(&"debug")
	for car in units.cars:
		assert_eq(car.task, PoliceCar.Task.PATROL, "semée : elles rentrent dans le rang")
		assert_false(car.vehicle.siren_on, "sirène coupée")
	GameState.new_game()


func test_police_shoot_from_two_stars() -> void:
	GameState.new_game()
	var at := _center()
	var player := _heroine_at(at)
	var units := _units(_peds())
	units._update_heroine(DT)
	var cop := units._new_cop(player.global_position + Vector3(16.0, 0.0, 0.0), 0.0)
	cop.state = Cop.State.CHASE
	cop.sees = true
	_shots = 0
	EventBus.stimulus_emitted.connect(_on_stimulus)
	GameState.wanted.add_star(at)
	for i in 180:
		cop.sees = true
		units._step_cops(DT)
	assert_eq(_shots, 0, "une étoile : on ne tire pas")
	GameState.wanted.add_star(at)
	cop.global_position = player.global_position + Vector3(16.0, 0.0, 0.0)
	for i in 240:
		cop.sees = true
		units._step_cops(DT)
	EventBus.stimulus_emitted.disconnect(_on_stimulus)
	assert_true(_shots >= 2, "deux étoiles : ça tire (%d coups)" % _shots)
	GameState.new_game()


func test_roadblock_blocks_the_road_ahead() -> void:
	GameState.new_game()
	var at := _center()
	var traffic := _traffic(at)
	traffic.refresh_now()
	var units := _units(_peds(), traffic)
	units.tracked = func() -> Vector3: return at
	units._update_heroine(DT)
	var heading := Vector3.ZERO
	for h: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]:
		if units.place_roadblock(h):
			heading = h
			break
	assert_true(heading != Vector3.ZERO, "un barrage trouvé devant elle")
	if heading == Vector3.ZERO:
		return
	assert_eq(units.roadblocks.size(), 1, "un barrage")
	var block: Dictionary = units.roadblocks[0]
	var center: Vector3 = block["at"]
	var to := center - at
	to.y = 0.0
	assert_between(to.length(), PoliceUnits.ROADBLOCK_AHEAD.x - 5.0, PoliceUnits.ROADBLOCK_AHEAD.y + 5.0, "assez loin pour le voir venir")
	assert_true(to.normalized().dot(heading) > 0.7, "devant elle")
	var cars: Array = block["cars"]
	assert_eq(cars.size(), 2, "deux voitures")
	var track := traffic.nearest_track(center, heading)
	var along: Vector3 = traffic.lane_pose(track.x, 1, 0, traffic.project(track.x, center))[1]
	along.y = 0.0
	for car: PoliceCar in cars:
		assert_eq(car.task, PoliceCar.Task.BLOCK, "garée en barrage")
		var forward := -car.vehicle.global_basis.z
		forward.y = 0.0
		assert_true(absf(forward.normalized().dot(along.normalized())) < 0.6, "en travers de la route")
	var guards := 0
	for cop in units.cops:
		if cop.state == Cop.State.GUARD:
			guards += 1
	assert_eq(guards, 2, "un policier en faction derrière chaque voiture")
	for car in traffic.cars():
		if not car is PoliceCar:
			assert_true(car.vehicle.global_position.distance_to(center) >= 12.0, "pas de voiture coincée dans le barrage")
	GameState.new_game()


func test_pursuit_car_stops_beside_her_on_foot() -> void:
	# Droit devant la voiture, à trois étoiles (la poursuite la plus rapide).
	for lateral: float in [0.0, 4.0]:
		GameState.new_game()
		var chase := await _chase_on_foot(lateral, 3)
		var car: PoliceCar = chase["car"]
		if car == null:
			assert_true(false, "une patrouille")
			return
		var units: PoliceUnits = chase["units"]
		var what := "à %.0f m de côté" % lateral
		assert_true(car.sees, "elle la voit (%s)" % what)
		assert_true(chase["dismounted"], "arrivée près d'elle, l'équipage descend (%s)" % what)
		assert_true(float(chase["closest"]) > 0.8, "elle s'arrête à côté d'elle, sans l'écraser (%.1f m, %s)" % [chase["closest"], what])
		assert_true(float(chase["distance"]) < PoliceCar.DISMOUNT_RANGE + 6.0, "tout près d'elle (%.1f m, %s)" % [chase["distance"], what])
		assert_eq(car.task, PoliceCar.Task.PARKED, "la voiture reste là (%s)" % what)
		assert_eq(units.cops.size(), 2, "deux policiers (%s)" % what)
		for cop in units.cops:
			assert_eq(cop.state, Cop.State.CHASE, "ils lui courent après (%s)" % what)
		cleanup()
	GameState.new_game()


func test_pursuit_car_stuck_in_traffic_crew_runs_on() -> void:
	GameState.new_game()
	# Arrêtée dans un bouchon, à 18 m d'elle.
	var chase := await _chase_on_foot(0.0, 1, true, 18.0)
	var car: PoliceCar = chase["car"]
	if car == null:
		assert_true(false, "une patrouille")
		return
	assert_true(chase["dismounted"], "bouchée par une voiture, l'équipage descend quand même")
	assert_true(float(chase["distance"]) > PoliceCar.DISMOUNT_RANGE, "de plus loin que d'habitude (%.1f m)" % chase["distance"])
	assert_eq(car.task, PoliceCar.Task.PARKED, "la voiture reste là")
	GameState.new_game()


func test_stuck_in_her_car_the_police_pull_her_out() -> void:
	GameState.new_game()
	var stuck := await _stuck_in_car(false)
	if stuck.is_empty():
		assert_true(false, "une patrouille")
		return
	assert_true(stuck["pushed"] < 1.0, "la patrouille se gare contre elle sans la tamponner (poussée de %.1f m)" % stuck["pushed"])
	assert_true(stuck["pinned"], "arrêtée, une patrouille collée à elle : coincée")
	assert_true(stuck["dismounted"], "l'équipage descend")
	assert_true(stuck["peak"] > 0.9, "un policier à sa portière : la jauge se remplit")
	assert_true(stuck["arrested"], "sortie de sa voiture et menottée")
	assert_true(stuck["player"].vehicle == null, "plus au volant")
	GameState.new_game()


func test_stuck_in_her_car_she_can_still_drive_off() -> void:
	GameState.new_game()
	var stuck := await _stuck_in_car(true)
	if stuck.is_empty():
		assert_true(false, "une patrouille")
		return
	assert_true(stuck["fled"], "la jauge monte, elle redémarre")
	assert_false(stuck["arrested"], "elle s'en sort")
	assert_eq(stuck["progress"], 0.0, "la jauge retombe")
	assert_false(stuck["units"].heroine_pinned(), "plus coincée")
	assert_true(stuck["player"].vehicle != null, "toujours au volant")
	GameState.new_game()


## L'héroïne attend dans sa voiture arrêtée, 35 m devant une patrouille lancée
## à sa poursuite (une étoile), sur un grand sol plat. Si `escape`, elle
## redémarre dès que la jauge des menottes dépasse 40 %.
func _stuck_in_car(escape: bool) -> Dictionary:
	var at := _center()
	var traffic := _traffic(at)
	var units := _units(_peds(), traffic)
	var car := units.spawn_car(false, 10.0, 60.0)
	if car == null:
		return {}
	var pv := car.vehicle
	pv.process_mode = Node.PROCESS_MODE_PAUSABLE
	var ground_y: float = traffic.lane_pose(car.road, car.dir, car.lane, car.s)[0].y
	_ground(Vector3(pv.global_position.x, ground_y, pv.global_position.z))
	var forward := -pv.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var mine := Vehicle.create(load("res://data/vehicles/sedanita.tres") as VehicleData)
	add_node(mine)
	var spot := Vector3(pv.global_position.x, ground_y + 1.0, pv.global_position.z) + forward * 35.0
	mine.global_transform = Transform3D(Basis(Vector3.UP, pv.global_rotation.y), spot)
	var player := _player()
	player.global_position = spot
	player.enter_vehicle(mine)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	units.tracked = func() -> Vector3: return mine.global_position
	# Elle se pose sur ses roues.
	await physics_frames(40)
	GameState.wanted.add_star(mine.global_position)
	car.start_pursuit()
	var pinned := false
	var dismounted := false
	var peak := 0.0
	var fled := false
	var settled := mine.global_position
	var pushed := 0.0
	for i in 60 * 20:
		await physics_frames(1)
		units._update_heroine(DT)
		units._update_pin(DT)
		units._update_sight()
		if car.mode != TrafficCar.Mode.GONE and car.task == PoliceCar.Task.PURSUIT:
			car.step_physics(DT)
		units._step_cops(DT)
		units._check_arrest(DT)
		if not fled:
			pushed = maxf(pushed, Vector2(mine.global_position.x - settled.x, mine.global_position.z - settled.z).length())
		pinned = pinned or units.heroine_pinned()
		dismounted = dismounted or not units.cops.is_empty()
		peak = maxf(peak, units.arrest_progress())
		if escape and not fled and units.arrest_progress() > 0.4:
			# Elle écrase l'accélérateur.
			fled = true
			mine.input_throttle = 1.0
		if player.is_arrested() or (fled and mine.global_position.distance_to(spot) > 30.0):
			break
	return {"units": units, "player": player, "pinned": pinned, "dismounted": dismounted,
			"peak": peak, "fled": fled, "arrested": player.is_arrested(),
			"progress": units.arrest_progress(), "pushed": pushed}


## Une voiture de police lancée vers l'héroïne immobile, à pied, `ahead` m
## devant elle (et `lateral` m de côté), sur un grand sol plat. Renvoie la
## voiture, l'équipage descendu ou non, la plus petite distance entre elle et
## la carrosserie, et la distance finale. Si `jam`, une voiture de la
## circulation lui bouche le passage.
func _chase_on_foot(lateral: float, stars: int, jam := false, ahead := 40.0) -> Dictionary:
	var at := _center()
	var traffic := _traffic(at)
	var units := _units(_peds(), traffic)
	var car := units.spawn_car(false, 10.0, 60.0)
	if car == null:
		return {"car": null}
	var v := car.vehicle
	# (La circulation est à l'arrêt : on fait rouler cette voiture-là.)
	v.process_mode = Node.PROCESS_MODE_PAUSABLE
	var ground_y: float = traffic.lane_pose(car.road, car.dir, car.lane, car.s)[0].y
	_ground(Vector3(v.global_position.x, ground_y, v.global_position.z))
	var forward := -v.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var player := _player()
	player.global_position = Vector3(v.global_position.x, ground_y + 0.05, v.global_position.z) + forward * ahead + forward.cross(Vector3.UP) * lateral
	player.process_mode = Node.PROCESS_MODE_DISABLED
	units.tracked = func() -> Vector3: return player.global_position
	for i in stars:
		GameState.wanted.add_star(player.global_position)
	if jam:
		# Dans un bouchon, la voiture est déjà à l'arrêt.
		car.speed = 0.0
	car.start_pursuit()
	var dismounted := false
	var closest := INF
	var half := v.data.body_size * 0.5
	for i in 60 * 15:
		await physics_frames(1)
		units._update_heroine(DT)
		units._update_sight()
		if jam:
			car.obstacle_gap = 1.0
			car.obstacle_is_player = false
		car.step_physics(DT)
		var local := v.global_transform.affine_inverse() * player.global_position
		closest = minf(closest, Vector2(maxf(absf(local.x) - half.x, 0.0), maxf(absf(local.z) - half.z, 0.0)).length())
		if not units.cops.is_empty():
			dismounted = true
			break
	return {"car": car, "units": units, "dismounted": dismounted, "closest": closest,
			"distance": v.global_position.distance_to(player.global_position)}


# --- Outils ---------------------------------------------------------------------------

## Distance de `p` au bord de la chaussée la plus proche (toutes les routes).
static func _road_edge_distance(map: IslandMap, p: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var best := INF
	for road in map.roads:
		for i in range(1, road.points.size()):
			var a := Vector2(road.points[i - 1].x, road.points[i - 1].z)
			var b := Vector2(road.points[i].x, road.points[i].z)
			if a.distance_to(p2) > 120.0 and b.distance_to(p2) > 120.0:
				continue
			var ab := b - a
			var t := clampf((p2 - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			best = minf(best, p2.distance_to(a + ab * t) - road.half_width)
	return best


func _center() -> Vector3:
	var p: Vector3 = _map().landmark("Centre-ville")["position"]
	return Vector3(p.x, _map().ground_at(p.x, p.z), p.z)


func _peds() -> Pedestrians:
	var peds := Pedestrians.new()
	peds.map = _map()
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	return peds


func _traffic(at: Vector3) -> Traffic:
	var traffic := Traffic.new()
	traffic.map = _map()
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(traffic)
	traffic._player_pos = at
	return traffic


func _units(peds: Pedestrians, traffic: Traffic = null) -> PoliceUnits:
	var units := PoliceUnits.new()
	units.map = _map()
	units.pedestrians = peds
	units.traffic = traffic
	units.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(units)
	return units


func _ground(at: Vector3) -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600.0, 1.0, 600.0)
	shape.shape = box
	ground.add_child(shape)
	add_node(ground)
	ground.global_position = at - Vector3(0.0, 0.5, 0.0)


func _player() -> Player:
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(player)
	return player


## L'héroïne debout sur un grand sol plat, en `at`.
func _heroine_at(at: Vector3) -> Player:
	_ground(at)
	var player := _player()
	player.global_position = at + Vector3.UP * 0.05
	return player


## L'héroïne commet un délit en `at`.
func _crime(kind: StringName, at: Vector3) -> void:
	var heroine := Node3D.new()
	heroine.add_to_group(&"player")
	add_node(heroine)
	EventBus.crime_committed.emit(kind, at, 1, heroine)
	heroine.remove_from_group(&"player")


func _listen_crimes() -> void:
	_crimes.clear()
	EventBus.crime_committed.connect(_on_crime)


func _stop_listening() -> void:
	EventBus.crime_committed.disconnect(_on_crime)


func _on_crime(kind: StringName, _at: Vector3, _severity: int, _offender: Node) -> void:
	_crimes.append(kind)


func _crime_kinds() -> Array:
	return _crimes.duplicate()


func _on_stimulus(kind: StringName, _at: Vector3, _radius: float, source: Node) -> void:
	if kind == &"coup_de_feu" and source is Cop:
		_shots += 1


## Police adoucie : pas de tamponnage à une étoile, un répit après chaque coup,
## et un agent à pied ne la rattrape pas si elle court.
func test_police_is_a_bit_gentler() -> void:
	assert_true(PoliceCar.ram_speed(20.0, 1, 0.0) < 20.0, "une étoile : on la suit sans taper")
	var hit := PoliceCar.ram_speed(20.0, 3, 0.0)
	assert_between(hit, 21.0, 25.0, "un coup de pare-chocs modéré")
	assert_true(PoliceCar.ram_speed(20.0, 5, 1.0) < 20.0, "puis un répit, même à cinq étoiles")
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	assert_true(Cop.RUN_SPEED < player.run_speed, "en courant, elle garde ses distances")
	player.free()
	assert_true(PoliceUnits.ARREST_TIME >= 2.5, "le temps de se dégager des menottes")
	assert_true(PoliceUnits.PULL_TIME > PoliceUnits.ARREST_TIME, "encore plus long en voiture")
