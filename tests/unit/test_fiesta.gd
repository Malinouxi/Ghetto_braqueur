extends TestSuite
## Acte 4 (5/6) : la fête sur *La Dolce Mafia*. Le noir et la vue des gardes,
## l'équipe qui aide, l'hélicoptère qui cueille le Don, et les trois fins.

const IslandTests := preload("res://tests/unit/test_island.gd")
const MISSION := "res://data/missions/chucho_10.tres"

var _world: IslandWorld


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	Sea.reset()
	GameState.new_game()
	super()


func _setup() -> Missions:
	GameState.new_game()
	var map := IslandTests._map()
	Sea.setup(map)
	_world = IslandWorld.new()
	_world.map = map
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	_world.player.process_mode = Node.PROCESS_MODE_DISABLED
	_world.player.global_position = StepServe.deck(map, Vector2(1.5, 21.0))
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.night = 1.0
	return missions


func _at(missions: Missions, step: int) -> MissionRun:
	var data: MissionData = load(MISSION)
	missions.start(data)
	missions.run.step = step
	missions._begin_step(false)
	return missions.run


func _recruit(role: StringName) -> void:
	GameState.flags["mission_%s" % Specialists.ROLES[role]["mission"]] = true


func test_mission_is_wired() -> void:
	var data: MissionData = load(MISSION)
	assert_true(MissionCatalog.PATHS.has(MISSION), "au catalogue")
	assert_true(data.requires.has(&"chucho_9"), "après le repérage")
	var serve := data.steps[2] as StepServe
	assert_eq(serve.spots.size(), serve.spot_texts.size())
	assert_eq(serve.spots.size(), serve.gossip.size())
	GameState.new_game()
	assert_eq(serve.needed(), 3, "seule, elle sabote le tableau")
	_recruit(Specialists.PIRATE)
	assert_eq(serve.needed(), 2, "Luz s'en charge")


## Invités et Don posés sur le pont ou la terrasse, dans les bords, pas dans
## la superstructure.
func test_guests_stand_on_the_yacht() -> void:
	var spots: Array = YachtParty.GUESTS.map(func(g: Array) -> Vector3: return g[0])
	spots.append(YachtParty.DON_AT)
	for p: Vector3 in spots:
		var under := Seaside.MAFIA_DECK
		for deck: Array in SeasideBuilder.MAFIA_DECKS:
			if absf(p.x) < float(deck[0]) * 0.5 and absf(p.z - float(deck[4])) < float(deck[2]) * 0.5:
				under = maxf(under, float(deck[3]) + float(deck[1]))
		assert_almost(p.y, under, 0.05, "invité en %s" % p)


func test_unmasked_starts_the_brawl() -> void:
	var missions := _setup()
	var run := _at(missions, 2)
	await physics_frames(2)
	var serve := run.data.steps[2] as StepServe
	assert_true(YachtParty.of(run) != null, "la fête bat son plein")
	serve.guards(run).disguise.blown = true
	await physics_frames(3)
	assert_eq(run.step, 3, "démasquée : fusillade, pas un échec")
	assert_true(bool(run.vars["demasquee"]) and not run.failed)
	assert_false((run.data.steps[3] as StepFiesta).is_dark(run), "et en pleine lumière")
	assert_true(StepFiesta.guards(run).hostile, "ils tirent")
	assert_eq(StepFiesta.guards(run).sight, GangCrew.SIGHT)


func test_blackout_and_crew_help() -> void:
	var missions := _setup()
	for role: StringName in Specialists.ROLES:
		_recruit(role)
	var run := _at(missions, 3)
	var step := run.data.steps[3] as StepFiesta
	await physics_frames(3)
	assert_almost(float(run.vars["noir"]), step.dark_time_luz, 0.5, "Luz : plus longtemps")
	assert_true(YachtParty.of(run).dark)
	assert_eq(StepFiesta.guards(run).sight, StepFiesta.DARK_SIGHT, "ils n'y voient rien")
	assert_true(run.vehicle(StepFiesta.BOAT) is Boat, "le hors-bord de Concha")
	assert_true(run.vars.get("mudo_yacht") is Marksman, "El Mudo sur son chalutier")
	run.elapsed += step.reinforcements_after
	await physics_frames(3)
	assert_eq((run.vars["yacht_renfort"] as SiteGuards).members.size(), 4, "du renfort")
	StepFiesta.dim(run, 100.0)
	assert_false(YachtParty.of(run).dark, "la lumière revient")
	assert_eq(StepFiesta.guards(run).sight, GangCrew.SIGHT)


func test_alone_no_help() -> void:
	var missions := _setup()
	var run := _at(missions, 3)
	await physics_frames(2)
	assert_true(run.vehicle(StepFiesta.BOAT) == null and not run.vars.has("mudo_yacht"), "personne à recruter, personne pour aider")
	assert_true(GameState.arsenal.has(&"pm"), "sous les crevettes")


func test_don_boards_then_flies_away() -> void:
	var map := IslandTests._map()
	var h := DonHeli.fetch(map, Vector3(1300, 50, 600), Vector3(1400, 15, 520), Vector3(1200, 6, 520))
	add_node(h)
	h.take_hit(9999.0, Vector3.ZERO, Vector3.FORWARD, null)
	assert_false(h.is_down(), "blindé tant que le Don n'est pas à bord")
	h.health = DonHeli.HULL
	for i in 1200:
		h.advance(1.0 / 60.0, Vector3.ZERO)
	assert_eq(h.leg, DonHeli.Leg.HOLD, "il attend au-dessus de la terrasse")
	assert_almost(h.position.x, 1400.0, 0.6)
	h.aboard = true
	for i in 3600:
		h.advance(1.0 / 60.0, Vector3.ZERO)
	assert_eq(h.leg, DonHeli.Leg.DOWN, "posé à l'aérodrome")
	assert_almost(h.position.y, 6.0, 0.1)
	assert_false(h.is_target_valid(), "vide : plus une cible")


## Les trois roquettes prêtées suffisent, une seule non.
func test_rockets_bring_it_down() -> void:
	var h := DonHeli.fetch(IslandTests._map(), Vector3(1400, 60, 520), Vector3(1400, 60, 520), Vector3.ZERO)
	add_node(h)
	h.aboard = true
	for i in 2:
		assert_false(h.is_down(), "après %d roquette(s), il vole" % i)
		Explosion.spawn(tree.root, h.aim_point() + Vector3(1.5, 0, 0), null, 8.0)
		await physics_frames(3)
	assert_true(h.is_down(), "deux roquettes : il tombe (coque %.0f)" % h.health)


func test_landing_spot_is_free() -> void:
	var map := IslandTests._map()
	var at := StepFiesta.airfield_spot(map)
	for spot: Dictionary in AircraftSpots.spots_of(map):
		assert_true((spot["position"] as Vector3).distance_to(at) > 12.0, "loin de %s" % spot["file"])
	assert_true(at.distance_to(map.landmark("Aérodrome")["position"]) < 150.0, "à l'aérodrome")


func test_ending_shot_down() -> void:
	var missions := _setup()
	var run := _at(missions, 4)
	await physics_frames(2)
	assert_true(GameState.arsenal.has(&"roquettes"), "lance-roquettes prêté")
	var money := GameState.money
	var h := StepFiesta.heli(run)
	assert_eq(h.leg, DonHeli.Leg.GO, "il file")
	h.position.y = 4.0
	h.take_hit(9999.0, Vector3.ZERO, Vector3.FORWARD, null)
	await physics_frames(90)
	assert_eq(String(GameState.flags.get("fin_fortuna", "")), "abattu")
	assert_eq(GameState.money, money + (run.data.steps[4] as StepDonFlight).bonus + run.data.reward, "la prime, et la mission finie (pas d'étoiles)")
	assert_true(run.step > 5, "l'aérodrome est sauté")


func test_ending_skids() -> void:
	var missions := _setup()
	var run := _at(missions, 4)
	var step := run.data.steps[4] as StepDonFlight
	await physics_frames(2)
	var h := StepFiesta.heli(run)
	h.position += Vector3(0, 60, 0)
	assert_eq(missions.action_text(), "", "à pied : pas de bouton")
	var mine := Helicopter.create_heli(VehicleCatalog.aircraft("padrino"))
	mine.transform = Transform3D(Basis(), h.position + Vector3(0, 5, 7))
	add_node(mine)
	mine.rotor = 1.0
	_world.player.process_mode = Node.PROCESS_MODE_INHERIT
	_world.player.enter_vehicle(mine)
	assert_eq(missions.action_text(), StepDonFlight.JUMP_TEXT, "tout près : on saute")
	step.act(run)
	var taken := _world.player.vehicle
	assert_true(taken is Helicopter and taken != mine, "aux commandes du sien")
	assert_eq(String(GameState.flags.get("fin_fortuna", "")), "patins")
	await physics_frames(20)
	assert_true(_world.player.vehicle == taken and not taken.is_wrecked(), "et ça vole")
	assert_false(run.failed)


func test_ending_on_the_ground() -> void:
	var missions := _setup()
	var run := _at(missions, 5)
	var step := run.data.steps[5] as StepDonLast
	await physics_frames(2)
	assert_eq(step.crew(run).members.size(), step.guards + 1, "le Don et ses gardes")
	var don := step.don(run)
	assert_true(don.boss and don.health == step.health)
	don.take_hit(9999.0, don.global_position + Vector3.RIGHT, Vector3.LEFT, WeaponCatalog.find(&"pm"))
	await physics_frames(3)
	assert_eq(String(GameState.flags.get("fin_fortuna", "")), "aerodrome")
	missions.abandon()
	run = _at(missions, 5)
	run.vars["avion"] = 0.01
	await physics_frames(3)
	assert_true(run.failed, "trop tard : il a eu son avion")


## « Réessayer » après l'envol : l'hélicoptère repart de la terrasse.
func test_retry_in_flight() -> void:
	var missions := _setup()
	var run := _at(missions, 4)
	await physics_frames(2)
	missions.fail("essai")
	missions.retry()
	await physics_frames(5)
	assert_false(run.failed, "reprise (%s)" % run.fail_reason)
	assert_eq(StepFiesta.heli(run).leg, DonHeli.Leg.GO)
	assert_false(YachtParty.of(run).don.visible, "le Don est à bord")
