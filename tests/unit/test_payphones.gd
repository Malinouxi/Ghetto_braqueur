extends TestSuite
## Cabines (1/6) : les cabines qui sonnent. Catalogue des défis, sonnerie
## (cabine cassée muette, fréquence, une fois par jour, jamais en mission ni
## recherchée, raccroche de loin), décrocher et refuser, chaque genre de défi
## réussi et raté, l'arme prêtée rendue, les records.

const IslandTests := preload("res://tests/unit/test_island.gd")

var _world: IslandWorld
var _offers: Array[MissionData] = []
var _toasts: Array[String] = []


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	for s: Signal in [EventBus.mission_offered, EventBus.toast_requested]:
		for c: Dictionary in s.get_connections():
			if (c["callable"] as Callable).get_object() == self:
				s.disconnect(c["callable"])
	_offers.clear()
	_toasts.clear()
	Breakables._broken_points.clear()
	SaveGame.erase()
	GameState.new_game()
	super()


func _on_offer(data: Resource, _giver: Node3D) -> void:
	_offers.append(data as MissionData)


func _on_toast(text: String) -> void:
	_toasts.append(text)


## Un monde réduit : l'héroïne (figée), les missions, les cabines ; avec
## `traffic` : la circulation et les passants (le type en chemise jaune).
func _setup(traffic := false) -> PayphoneCalls:
	GameState.new_game()
	GameState.flags[PayphoneCalls.UNLOCK_FLAG] = true
	var map := IslandTests._map()
	_world = IslandWorld.new()
	_world.map = map
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	_world.player.process_mode = Node.PROCESS_MODE_DISABLED
	_world.gps = Gps.new()
	_world.gps.map = map
	_world.gps.tracked = _world.actor_position
	add_node(_world.gps)
	_world.parked_cars = ParkedCars.new()
	_world.parked_cars.map = map
	_world.parked_cars.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(_world.parked_cars)
	if traffic:
		var t := Traffic.new()
		t.map = map
		add_node(t)
		t.set_process(false)
		var peds := Pedestrians.new()
		peds.map = map
		peds.process_mode = Node.PROCESS_MODE_DISABLED
		add_node(peds)
		t.pedestrians = peds
		_world.traffic = t
		_world.pedestrians = peds
	_world.is_ready = true
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	var node := PayphoneCalls.new()
	node.world = _world
	node.setup(map)
	add_node(node)
	node.set_physics_process(false)
	EventBus.mission_offered.connect(_on_offer)
	EventBus.toast_requested.connect(_on_toast)
	return node


func _center() -> Vector3:
	return IslandTests._map().landmark("Centre-ville")["position"]


## Une cabine près d'un lieu (le centre-ville), et elle devant.
func _at_booth(node: PayphoneCalls, place := "Centre-ville") -> int:
	var idx := node.booth_near(IslandTests._map().landmark(place)["position"], 400.0)
	assert_true(idx >= 0, "une cabine près de « %s »" % place)
	_world.player.global_position = node.booth_front(idx)
	return idx


## Lance le défi `id` depuis la cabine `idx` (comme si elle avait accepté).
func _start(node: PayphoneCalls, id: StringName, idx: int) -> MissionRun:
	var c := PayphoneCalls.find(id)
	assert_true(c != null, "défi %s" % id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var data := PayphoneCalls.build(c, node.booth_point(idx).position, IslandTests._map(), rng)
	assert_true(data != null, "%s possible au centre-ville" % id)
	node.offered = c
	Missions.current.start(data)
	return Missions.current.run


func _kill(crew: GangCrew, count := 1000) -> void:
	for g in crew.members:
		if count <= 0:
			return
		if g.alive:
			g.take_hit(1000.0, g.global_position + Vector3(0, 0, 3), Vector3(0, 0, -1), null)
			count -= 1


func test_catalog() -> void:
	var list := PayphoneCalls.load_catalog()
	assert_eq(list.size(), PayphoneCalls.PATHS.size(), "tous les défis se chargent")
	var ids := {}
	var kinds := {}
	for c in list:
		assert_false(ids.has(c.id), "%s : identifiant unique" % c.id)
		ids[c.id] = true
		kinds[c.kind] = true
		assert_false(c.pitch.is_empty(), "%s : une proposition" % c.id)
		assert_false(c.objective.is_empty(), "%s : un objectif" % c.id)
		assert_between(c.reward, 200, 1500, "%s : prime de 200 à 1 500 $" % c.id)
		if c.weapon != &"":
			assert_true(WeaponCatalog.find(c.weapon) != null, "%s : arme %s connue" % [c.id, c.weapon])
	for k: StringName in [ChallengeData.CARNAGE, ChallengeData.DEMOLITION, ChallengeData.TARGET,
			ChallengeData.FRAGILE, ChallengeData.RUSH, ChallengeData.COPS]:
		assert_true(kinds.has(k), "un défi « %s »" % k)


func test_booths_found() -> void:
	var node := _setup()
	assert_true(node.booths.size() > 20, "des cabines sur toute l'île (%d)" % node.booths.size())


func test_broken_booth_never_rings() -> void:
	var node := _setup()
	var idx := _at_booth(node)
	Breakables.set_point_broken(idx, true)
	assert_eq(node.booth_near(node.booth_point(idx).position, 1.0), -1, "une cabine cassée ne compte pas")
	for i in 60:
		node._rolled.clear()
		node._quiet_until = 0.0
		node.update(node.booth_point(idx).position, 0.5)
	assert_ne_ring(node, idx)


func assert_ne_ring(node: PayphoneCalls, idx: int) -> void:
	assert_true(node.ringing != idx, "la cabine cassée ne sonne pas")


## Un tirage par passage, environ RING_CHANCE.
func test_ring_frequency() -> void:
	var node := _setup()
	var idx := _at_booth(node)
	var at := node.booth_point(idx).position
	var rings := 0
	var tries := 300
	for i in tries:
		node.stop_ring()
		node._rolled.clear()
		node._quiet_until = 0.0
		GameState.flags.erase(PayphoneCalls.CALLED_FLAG)
		node.update(at, 0.5)
		node.update(at, 0.5)
		if node.ringing == idx:
			rings += 1
	assert_between(float(rings) / tries, PayphoneCalls.RING_CHANCE - 0.12, PayphoneCalls.RING_CHANCE + 0.12, "fréquence")
	# Un seul tirage par passage : rester devant ne la fait pas sonner.
	node.stop_ring()
	GameState.flags.erase(PayphoneCalls.CALLED_FLAG)
	node._quiet_until = 0.0
	node._rolled[idx] = true
	for i in 50:
		node.update(at, 0.5)
	assert_eq(node.ringing, -1, "pas de nouveau tirage sans s'éloigner")


func test_once_per_day() -> void:
	var node := _setup()
	var idx := _at_booth(node)
	var at := node.booth_point(idx).position
	node.ring(idx)
	assert_true(PayphoneCalls.called_today(idx), "elle a sonné aujourd'hui")
	node.stop_ring()
	for i in 80:
		node._rolled.clear()
		node._quiet_until = 0.0
		node.update(at, 0.5)
	assert_eq(node.ringing, -1, "pas deux fois le même jour")
	GameState.day += 1
	assert_false(PayphoneCalls.called_today(idx), "le lendemain, si")


func test_refusals() -> void:
	var node := _setup()
	assert_eq(node.ring_refusal(), "", "elle peut sonner")
	GameState.flags.erase(PayphoneCalls.UNLOCK_FLAG)
	assert_ne(node.ring_refusal(), "", "pas avant la première mission de Chucho")
	GameState.flags[PayphoneCalls.UNLOCK_FLAG] = true
	GameState.wanted.add_star(_center())
	assert_ne(node.ring_refusal(), "", "pas recherchée")
	GameState.wanted.clear(&"test")
	var data := MissionData.new()
	data.id = &"essai"
	data.steps = [StepTalk.new()]
	Missions.current.start(data)
	assert_ne(node.ring_refusal(), "", "pas en mission")
	Missions.current.abandon()
	assert_eq(node.ring_refusal(), "")
	# Après un défi, un moment de calme.
	node.challenge = PayphoneCalls.find(&"assurance")
	node._end()
	assert_ne(node.ring_refusal(), "", "pas juste après un défi")
	node._clock += PayphoneCalls.COOLDOWN + 1.0
	assert_eq(node.ring_refusal(), "")


func test_hangs_up_when_far_or_on_a_mission() -> void:
	var node := _setup()
	var idx := _at_booth(node)
	var at := node.booth_point(idx).position
	node.ring(idx)
	node.update(at + Vector3(PayphoneCalls.HANG_UP_RANGE + 5.0, 0, 0), 0.5)
	assert_eq(node.ringing, -1, "elle s'est éloignée : ça raccroche")
	GameState.day += 1
	node.ring(idx)
	for i in int(PayphoneCalls.RING_TIME / 0.5) + 1:
		node.update(at, 0.5)
	assert_eq(node.ringing, -1, "personne ne décroche : ça s'arrête")


func test_answer_and_decline() -> void:
	var node := _setup()
	var idx := _at_booth(node)
	assert_false(node.can_answer(_world.player.global_position), "rien ne sonne")
	node.ring(idx)
	assert_true(node.can_answer(_world.player.global_position), "« Décrocher » devant la cabine")
	assert_false(node.can_answer(_world.player.global_position + Vector3(6, 0, 0)), "pas à 6 m")
	var data := node.answer()
	assert_true(data != null, "un défi proposé")
	assert_eq(node.ringing, -1, "décroché")
	assert_eq(_offers.size(), 1, "le panneau s'ouvre")
	assert_eq(data.job, PayphoneCalls.JOB)
	assert_false(data.retry, "pas de « Réessayer »")
	assert_true(node.offered != null)
	_toasts.clear()
	Missions.current.decline(data)
	assert_true(node.offered == null, "refusé")
	assert_true(PayphoneCalls.HANG_UP_LINES.has(_toasts[-1]), "la voix raccroche")
	assert_ne(node.ring_refusal(), "", "pas tout de suite une autre")


## Pas deux fois de suite le même défi.
func test_choose_varies() -> void:
	var node := _setup()
	var at := _center()
	var first: Array = node.choose(at)
	assert_false(first.is_empty())
	for i in 10:
		node._last_id = (first[0] as ChallengeData).id
		var next: Array = node.choose(at)
		assert_ne((next[0] as ChallengeData).id, node._last_id, "un autre défi")


func test_carnage_with_the_bat() -> void:
	var node := _setup()
	var idx := _at_booth(node)
	assert_false(GameState.arsenal.has(&"batte"))
	var run := _start(node, &"carnage_batte", idx)
	assert_eq(GameState.arsenal.current, &"batte", "la batte prêtée, en main")
	await physics_frames(2)
	var crew := run.crew(&"carnage")
	assert_true(crew != null and crew.hostile, "les Requins arrivent")
	assert_eq(crew.alive_count(), 6)
	assert_true(Missions.current.run.current().objective(run).contains("(6)"), "le compte dans l'objectif")
	var money := GameState.money
	node._clock += 42.0
	_kill(crew)
	await physics_frames(3)
	assert_true(Missions.current.run == null, "réussi")
	assert_eq(GameState.money, money + 800, "la prime")
	assert_false(GameState.arsenal.has(&"batte"), "la batte est rendue")
	assert_eq(GameState.arsenal.current, Arsenal.FISTS)
	assert_true(PayphoneCalls.record_of(&"carnage_batte") > 0.0, "un record")
	assert_eq(int(GameState.flags.get(PayphoneCalls.count_flag(&"carnage_batte"), 0)), 1)
	assert_eq(int(GameState.flags.get(PayphoneCalls.DONE_FLAG, 0)), 1)
	assert_true(node.challenge == null)
	assert_ne(node.ring_refusal(), "", "un moment de calme après")


## À la batte, les Requins aussi : ils frappent de près, ne tirent pas.
func test_carnage_melee_crew() -> void:
	var node := _setup()
	var run := _start(node, &"carnage_batte", _at_booth(node))
	await physics_frames(2)
	var crew := run.crew(&"carnage")
	assert_true(crew.melee, "au corps à corps")
	var g := crew.members[0]
	var health := GameState.health
	g.global_position = _world.player.global_position + Vector3(Gangster.MELEE_REACH + 3.0, 0, 0)
	crew.strike(g)
	assert_eq(GameState.health, health, "trop loin pour frapper")
	g.global_position = _world.player.global_position + Vector3(1.0, 0, 0)
	crew._heroine = _world.player.global_position
	crew.strike(g)
	assert_almost(GameState.health, health - GangCrew.MELEE_DAMAGE, 0.01, "un coup de batte")


func test_carnage_wrong_weapon_fails() -> void:
	var node := _setup()
	var idx := _at_booth(node)
	GameState.arsenal.give(&"pistolet", 30, false)
	var run := _start(node, &"carnage_batte", idx)
	await physics_frames(2)
	GameState.arsenal.select(&"pistolet")
	_kill(run.crew(&"carnage"), 1)
	await physics_frames(3)
	assert_true(Missions.current.run == null, "raté : la mission s'arrête")
	assert_false(GameState.arsenal.has(&"batte"), "la batte est reprise")
	assert_true(GameState.arsenal.has(&"pistolet"), "son pistolet, elle le garde")
	assert_eq(PayphoneCalls.record_of(&"carnage_batte"), 0.0, "pas de record")


func test_carnage_lent_gun_keeps_her_ammo() -> void:
	var node := _setup()
	var idx := _at_booth(node)
	GameState.arsenal.give(&"pompe", 10, false)
	var before := GameState.arsenal.total_ammo(&"pompe")
	_start(node, &"carnage_pompe", idx)
	assert_true(GameState.arsenal.total_ammo(&"pompe") > before, "des cartouches en plus")
	Missions.current.abandon()
	assert_true(GameState.arsenal.has(&"pompe"), "son fusil reste à elle")
	assert_eq(GameState.arsenal.total_ammo(&"pompe"), before, "les cartouches prêtées repartent")


func test_carnage_too_slow() -> void:
	var node := _setup()
	var run := _start(node, &"carnage_batte", _at_booth(node))
	await physics_frames(2)
	run.elapsed += 200.0
	await physics_frames(2)
	assert_true(Missions.current.run == null, "trop tard")


func test_demolition() -> void:
	var node := _setup()
	var run := _start(node, &"assurance", _at_booth(node))
	assert_eq(GameState.arsenal.current, &"grenade", "les grenades de l'assureur")
	await physics_frames(2)
	Vehicle.explosions += 3
	await physics_frames(1)
	assert_true(Missions.current.run != null, "encore deux")
	assert_true(run.current().objective(run).contains("(2)"))
	Vehicle.explosions += 2
	node._clock += 30.0
	await physics_frames(3)
	assert_true(Missions.current.run == null, "cinq voitures : réussi")
	assert_false(GameState.arsenal.has(&"grenade"), "grenades reprises")
	assert_true(PayphoneCalls.record_of(&"assurance") > 0.0)


func test_demolition_too_slow() -> void:
	var node := _setup()
	var run := _start(node, &"assurance", _at_booth(node))
	await physics_frames(2)
	Vehicle.explosions += 4
	run.elapsed += 130.0
	await physics_frames(2)
	assert_true(Missions.current.run == null, "raté")
	assert_eq(PayphoneCalls.record_of(&"assurance"), 0.0)


func test_rush_to_hospital() -> void:
	var node := _setup()
	var map := IslandTests._map()
	var idx := _at_booth(node, "Port")
	var c := PayphoneCalls.find(&"accouchement")
	var rng := RandomNumberGenerator.new()
	var at := node.booth_point(idx).position
	var data := PayphoneCalls.build(c, at, map, rng)
	var go := data.steps[0] as StepGoTo
	assert_eq(go.place, "Hôpital")
	var trip := Vector2(at.x, at.z).distance_to(Vector2(map.landmark("Hôpital")["position"].x, map.landmark("Hôpital")["position"].z))
	assert_true(go.time_limit > trip / c.pace, "le temps d'y aller")
	assert_between(data.reward, 200, 1500)
	# Trop près : pas de défi.
	var near: Vector3 = map.landmark("Hôpital")["position"]
	assert_true(PayphoneCalls.build(c, near, map, rng) == null, "pas depuis la porte de l'hôpital")
	node.offered = c
	Missions.current.start(data)
	await physics_frames(2)
	_world.player.global_position = near
	node._clock += 60.0
	await physics_frames(3)
	assert_true(Missions.current.run == null, "arrivée")
	assert_true(PayphoneCalls.record_of(&"accouchement") > 0.0)


func test_rush_late() -> void:
	var node := _setup()
	var run := _start(node, &"pizza", _at_booth(node))
	await physics_frames(2)
	run.elapsed += 2000.0
	await physics_frames(2)
	assert_true(Missions.current.run == null, "froide")


func test_fragile_delivery_breaks() -> void:
	var node := _setup()
	var run := _start(node, &"porcelaine", _at_booth(node))
	await physics_frames(2)
	var car := run.vehicle(&"valise")
	assert_true(car != null, "la voiture à la valise, garée près de la cabine")
	assert_true(car.global_position.distance_to(node.booth_point(_at_booth(node)).position) < 60.0)
	# Elle monte : l'étape suivante.
	run.step = 1
	Missions.current._begin_step(false)
	var go := run.current() as StepGoTo
	assert_eq(go.health_label, "Porcelaine")
	assert_almost(go.cargo(run), 1.0, 0.01, "porcelaine intacte")
	car.health = (1.0 + go.min_health) * 0.5
	assert_almost(go.cargo(run), 0.5, 0.02, "à moitié cassée")
	car.health = go.min_health - 0.01
	await physics_frames(3)
	assert_true(Missions.current.run == null, "crac")
	assert_true(_toasts.has(go.health_text), "la raison : la porcelaine")


func test_fragile_needs_a_destination() -> void:
	var c := PayphoneCalls.find(&"porcelaine").duplicate() as ChallengeData
	c.distance = Vector2(50000.0, 60000.0)
	assert_true(PayphoneCalls.build(c, _center(), IslandTests._map(), RandomNumberGenerator.new()) == null, "nulle part où aller")


func test_cops() -> void:
	var node := _setup()
	var run := _start(node, &"flics", _at_booth(node))
	await physics_frames(2)
	assert_eq(GameState.wanted.stars, 3, "trois étoiles d'un coup")
	run.elapsed += 125.0
	await physics_frames(3)
	assert_true(Missions.current.run == null, "deux minutes tenues")
	assert_eq(int(GameState.flags.get(PayphoneCalls.count_flag(&"flics"), 0)), 1, "compté")
	assert_eq(GameState.wanted.stars, 3, "les étoiles restent")


func test_cops_lost_too_soon() -> void:
	var node := _setup()
	_start(node, &"flics", _at_booth(node))
	await physics_frames(2)
	GameState.wanted.clear(&"test")
	await physics_frames(3)
	assert_true(Missions.current.run == null, "semés trop tôt : raté")
	assert_eq(int(GameState.flags.get(PayphoneCalls.count_flag(&"flics"), 0)), 0)


func test_yellow_shirt() -> void:
	var node := _setup(true)
	var idx := _at_booth(node)
	var run := _start(node, &"chemise_jaune", idx)
	await physics_frames(2)
	var step := run.current() as StepMark
	var car := step.car(run)
	assert_true(car != null, "sa voiture")
	var v := car.vehicle
	var d := v.global_position.distance_to(node.booth_point(idx).position)
	assert_between(d, 30.0, 140.0, "pas loin de la cabine")
	assert_eq(step.phase(run), StepMark.Phase.WAITING, "il attend")
	# Elle approche : il démarre.
	_world.player.global_position = v.global_position + Vector3(8, 0, 0)
	await physics_frames(2)
	assert_eq(step.phase(run), StepMark.Phase.DRIVING, "il file")
	assert_true(car.task == ResponderCar.Task.GOING)
	# Sa voiture criblée : il sort et court.
	v.health = 0.2
	await physics_frames(2)
	assert_eq(step.phase(run), StepMark.Phase.ON_FOOT, "à pied")
	var ped := step.runner(run)
	assert_true(ped != null and ped.marked, "un passant marqué")
	ped.alive = false
	node._clock += 50.0
	await physics_frames(3)
	assert_true(Missions.current.run == null, "réussi")
	assert_true(PayphoneCalls.record_of(&"chemise_jaune") > 0.0)
	assert_false(v.has_meta(&"mission"), "sa voiture n'est plus à la mission")


func test_yellow_shirt_gets_home() -> void:
	var node := _setup(true)
	var run := _start(node, &"chemise_jaune", _at_booth(node))
	await physics_frames(2)
	var step := run.current() as StepMark
	var car := step.car(run)
	_world.player.global_position = car.vehicle.global_position + Vector3(8, 0, 0)
	await physics_frames(2)
	car.task = ResponderCar.Task.PARKED
	await physics_frames(2)
	assert_true(Missions.current.run == null, "arrivé chez sa mère")
	assert_true(_toasts.has(step.home_text))


func test_arsenal_loan() -> void:
	GameState.new_game()
	var loan := GameState.arsenal.lend(&"pm", 60)
	assert_true(GameState.arsenal.has(&"pm"))
	assert_eq(GameState.arsenal.current, &"pm")
	GameState.arsenal.take_back(loan)
	assert_false(GameState.arsenal.has(&"pm"), "rendu")
	assert_eq(GameState.arsenal.current, Arsenal.FISTS)


func assert_ne(actual: Variant, other: Variant, message := "") -> void:
	assert_true(actual != other, "%s (%s)" % [message, str(actual)])
