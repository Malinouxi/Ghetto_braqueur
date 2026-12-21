extends TestSuite
## Cabines (5/6) : le Pêcheur Philosophe (pêche à la grenade, dauphin,
## coffres au fond, fusil-harpon) et le Caddie (tournée du golf sans
## renverser personne, mauvais payeurs au Fer 7, défense du club-house,
## balles de golf explosives).

const IslandTests := preload("res://tests/unit/test_island.gd")
const SeaTests := preload("res://tests/unit/test_sea.gd")

var _world: IslandWorld


func cleanup() -> void:
	if _world and is_instance_valid(_world):
		_world.free()
	_world = null
	Sea.reset()
	SaveGame.erase()
	GameState.new_game()
	super()


static func _map() -> IslandMap:
	return IslandTests._map()


func _missions() -> Missions:
	GameState.new_game()
	_world = IslandWorld.new()
	_world.map = _map()
	_world.player = (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(_world.player)
	_world.gps = Gps.new()
	_world.gps.map = _map()
	_world.gps.tracked = _world.actor_position
	add_node(_world.gps)
	_world.parked_cars = ParkedCars.new()
	_world.parked_cars.map = _map()
	_world.parked_cars.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(_world.parked_cars)
	_world.is_ready = true
	var missions := Missions.new()
	missions.world = _world
	add_node(missions)
	DayNight.clock = 12.0
	return missions


func _start(missions: Missions, id: StringName) -> void:
	for data in missions.catalog:
		if data.id == id:
			for need in data.requires:
				GameState.flags["mission_%s" % need] = true
			missions._update_givers()
			missions.start(data)
	while missions.is_talking():
		missions.skip_line()


## Passe les étapes de dialogue du début (le club donné).
func _past_talk(missions: Missions) -> void:
	for i in 10:
		await physics_frames(1)
		while missions.is_talking():
			missions.skip_line()
		if missions.run.current() is StepConvince:
			return


func _place(at: Vector3) -> void:
	var p := _world.player
	if p.vehicle:
		p.vehicle.global_position = at
	else:
		p.global_position = at
	p.velocity = Vector3.ZERO


func _data(id: StringName) -> MissionData:
	for data in MissionCatalog.load_all():
		if data.id == id:
			return data
	return null


## Une mer calme au-dessus d'un fond plat à `bottom` (pour la nage et les
## grenades qui coulent).
func _calm_sea(bottom := -8.0) -> void:
	Sea.setup(SeaTests._flat_map(bottom))
	add_node(Sea.new())


# --- Donneurs et missions ------------------------------------------------------------

func test_givers_on_the_quay_and_at_the_club() -> void:
	var missions := _missions()
	var map := _map()
	var grid := Collectibles.building_grid(map)
	for id: StringName in [&"pecheur", &"caddie"]:
		var g := missions.giver(id)
		assert_true(g != null, "%s est placé" % id)
		var at := g.global_position
		assert_true(map.is_land(at.x, at.z) and map.coast_distance_at(at.x, at.z) > 0.5, "%s : au sec" % id)
		assert_false(Collectibles.in_building(map, at, 0.3, grid), "%s : pas dans un mur" % id)
	var quay: Array = map.marina["quay"]
	var fisher := missions.giver(&"pecheur").global_position
	assert_between(fisher.x, (quay[0] as Vector3).x - 12.0, (quay[0] as Vector3).x, "le Pêcheur sur le quai (x %.1f)" % fisher.x)
	var club: Vector3 = map.golf["clubhouse"]["position"]
	assert_true(missions.giver(&"caddie").global_position.distance_to(club) < 20.0, "le Caddie devant le club-house")
	assert_eq(missions.available_for(&"pecheur"), null, "le Pêcheur attend l'acte 2")
	GameState.flags["mission_morue_1"] = true
	GameState.flags["mission_chatarra_2"] = true
	missions._update_givers()
	assert_eq(missions.available_for(&"pecheur").id, &"pecheur_1", "puis la pêche à la dynamite")
	assert_eq(missions.available_for(&"caddie").id, &"caddie_1", "et le parcours")


func test_chains_rewards_and_paco() -> void:
	var chain := {&"pecheur_2": &"pecheur_1", &"pecheur_3": &"pecheur_2", &"caddie_2": &"caddie_1", &"caddie_3": &"caddie_2"}
	for id: StringName in chain:
		assert_true(_data(id).requires.has(chain[id]), "%s après %s" % [id, chain[id]])
	var rewards := {&"pecheur_3": &"harpon", &"caddie_2": &"fer_7", &"caddie_3": &"balles_golf"}
	for id: StringName in rewards:
		var given := false
		for s: Variant in _data(id).steps:
			if s is StepGive and (s as StepGive).weapon == rewards[id]:
				given = true
		assert_true(given, "%s : %s en récompense" % [id, rewards[id]])
	for id: StringName in [&"pecheur_1", &"pecheur_2", &"pecheur_3", &"caddie_1", &"caddie_2", &"caddie_3"]:
		assert_eq(_data(id).act, 0, "%s : mission annexe" % id)
	var sold := {}
	for item in ShopData.find(&"paco").items:
		sold[item.weapon] = item.unlock
	assert_eq(sold.get(&"harpon"), "mission_pecheur_3", "Paco revend le harpon")
	assert_eq(sold.get(&"fer_7"), "mission_caddie_2", "le Fer 7")
	assert_eq(sold.get(&"balles_golf"), "mission_caddie_3", "et les balles explosives")
	for id: StringName in [&"fer_7", &"harpon", &"balles_golf"]:
		assert_true(WeaponCatalog.order_of(id) >= 0, "%s dans la liste des armes" % id)
		assert_true(WeaponModel.mesh(id) != null, "%s a un modèle" % id)


# --- Armes --------------------------------------------------------------------------

func test_harpoon_fires_underwater_and_pins() -> void:
	var harpoon := WeaponCatalog.find(&"harpon")
	assert_true(harpoon.underwater, "le harpon tire sous l'eau")
	assert_false(WeaponCatalog.find(&"pistolet").underwater, "pas le pistolet")
	var peds := Pedestrians.new()
	peds.map = _map()
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	var rng := RandomNumberGenerator.new()
	var at: Vector3 = _map().landmark("Centre-ville")["position"]
	var ped := peds._take(_map().zones[0], &"trottoir")
	ped.reset(CharacterLook.random(&"moyen", rng), at, 0.0)
	ped.health = 500.0
	ped.take_hit(harpoon.damage, at + Vector3(5, 0, 0), Vector3(-1, 0, 0), harpoon)
	assert_true(ped.state == Pedestrian.State.FLYING or ped.state == Pedestrian.State.DOWN, "cloué au sol")
	# À la nage, le combat continue avec le harpon (pas avec le pistolet).
	_calm_sea()
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	add_node(player)
	player.global_position = Vector3(0, -0.5, 0)
	GameState.arsenal.give(&"harpon", 5)
	await physics_frames(4)
	assert_true(player.is_swimming(), "elle nage")
	player.combat._aim_hold = 1.0
	await physics_frames(1)
	assert_true(player.combat._aim_hold < 1.0, "le harpon reste en main dans l'eau")
	GameState.arsenal.give(&"pistolet", 20)
	player.combat._aim_hold = 1.0
	await physics_frames(1)
	assert_eq(player.combat._aim_hold, 0.0, "le pistolet, lui, se range")


func test_iron_seven_sends_people_flying() -> void:
	var iron := WeaponCatalog.find(&"fer_7")
	var bat := WeaponCatalog.find(&"batte")
	assert_true(iron.melee, "un club, ça se manie")
	assert_true(iron.knockback > bat.knockback * 2.0, "il fait décoller (%.0f contre %.0f)" % [iron.knockback, bat.knockback])
	assert_eq(iron.knockdown, 1.0, "à tous les coups")


func test_grenade_sinks_and_blows_up_underwater() -> void:
	_calm_sea(-8.0)
	var blasts: Array = []
	var on_blast := func(at: Vector3, _r: float) -> void: blasts.append(at)
	EventBus.underwater_blast.connect(on_blast)
	var holder := Node3D.new()
	add_node(holder)
	var w := WeaponCatalog.find(&"grenade")
	var g := Projectile.launch(holder, w, Vector3(0, 3, 0), Vector3(2, -2, 0), null)
	for i in 60 * 4:
		await physics_frames(1)
		if not is_instance_valid(g):
			break
	EventBus.underwater_blast.disconnect(on_blast)
	assert_eq(blasts.size(), 1, "un boum sous l'eau")
	if blasts.size() == 1:
		var at: Vector3 = blasts[0]
		assert_true(at.y < Sea.height_at(at.x, at.z) - 1.0, "sous la surface (%.1f m)" % at.y)
		assert_true(at.y >= -8.0, "pas sous le fond")
	assert_eq(holder.get_children().filter(func(n: Node) -> bool: return n is Explosion).size(), 0, "pas de boule de feu sous l'eau")


func test_golf_ball_bounces_flat_and_explodes() -> void:
	var w := WeaponCatalog.find(&"balles_golf")
	assert_eq(w.projectile, &"golf", "une balle de golf")
	var holder := Node3D.new()
	add_node(holder)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	add_node(floor_body)
	await physics_frames(2)
	var ball := Projectile.launch(holder, w, Vector3(0, 1.2, 0), Vector3(0, Combat.GOLF_LOFT, -w.projectile_speed), null)
	var bounced := false
	var last_vy := ball.velocity.y
	var top := 0.0
	for i in 60 * 3:
		await physics_frames(1)
		if not is_instance_valid(ball) or ball.exploded:
			break
		top = maxf(top, ball.global_position.y)
		if ball.velocity.y > 0.5 and last_vy < 0.0:
			bounced = true
		last_vy = ball.velocity.y
	assert_true(bounced, "elle rebondit")
	assert_true(top < 3.0, "presque à plat (%.1f m au plus haut)" % top)
	assert_false(is_instance_valid(ball), "elle a explosé au bout de sa mèche")
	assert_eq(holder.get_children().filter(func(n: Node) -> bool: return n is Explosion).size(), 1, "boum")
	# La trace noire est posée dans la racine : on l'enlève (les autres tests
	# comptent les leurs).
	await physics_frames(1)
	for marks in holder.get_tree().get_nodes_in_group(ScorchMarks.GROUP):
		marks.free()


# --- La pêche à la dynamite -----------------------------------------------------------

func test_shoals_swim_within_a_throw_of_the_pontoons() -> void:
	var map := _map()
	Sea.setup(map)
	var step := _data(&"pecheur_1").steps[0] as StepDynamite
	var origin: Vector3 = map.landmark(step.place)["position"]
	for offset in step.points:
		var c := origin + offset
		assert_true(Sea.depth_at(c.x, c.z) > 4.0, "en eau profonde (%.1f m)" % Sea.depth_at(c.x, c.z))
		var best := INF
		for p: Dictionary in map.marina["pontoons"]:
			best = minf(best, Vector2(c.x - float(p["to"]), c.z - float(p["z"])).length())
		assert_true(best - FishShoal.ORBIT < 24.0, "à un jet de grenade du bout d'un ponton (%.0f m)" % best)


func test_shoal_blown_up_by_a_nearby_blast() -> void:
	var shoal := FishShoal.create(Vector3(50, 0, 50))
	add_node(shoal)
	EventBus.underwater_blast.emit(shoal.position + Vector3(FishShoal.KILL_RADIUS + 3.0, -2, 0), 6.0)
	assert_false(shoal.blasted, "trop loin : les mérous rigolent")
	EventBus.underwater_blast.emit(shoal.position + Vector3(2, -3, 0), 6.0)
	assert_true(shoal.blasted, "le banc remonte, le ventre en l'air")
	var p := shoal.position
	shoal._process(1.0)
	assert_almost(Vector2(shoal.position.x, shoal.position.z).distance_to(Vector2(p.x, p.z)), 0.0, 0.1, "il ne nage plus")


func test_dynamite_fishing_mission() -> void:
	var missions := _missions()
	assert_false(GameState.arsenal.has(&"grenade"), "pas de grenades")
	_start(missions, &"pecheur_1")
	var step := missions.run.current() as StepDynamite
	assert_true(step != null, "« La pêche à la dynamite » commence")
	assert_eq(GameState.arsenal.total_ammo(&"grenade"), 6, "six grenades prêtées")
	var shoals := step.shoals(missions.run)
	assert_eq(shoals.size(), 3, "trois bancs")
	for s: Variant in shoals:
		EventBus.underwater_blast.emit((s as FishShoal).position + Vector3(1, -3, 0), 6.0)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "trois bancs pêchés")
	assert_false(GameState.arsenal.has(&"grenade"), "les grenades sont rendues")
	missions.abandon()


func test_dynamite_fishing_fails_without_grenades() -> void:
	var missions := _missions()
	_start(missions, &"pecheur_1")
	GameState.arsenal.reserve[&"grenade"] = 0
	GameState.arsenal.clip[&"grenade"] = 0
	for i in 60 * int(StepDynamite.EMPTY_GRACE + 1.0):
		await physics_frames(1)
		if missions.run.failed:
			break
	assert_true(missions.run.failed, "plus rien à lancer : raté")
	missions.retry()
	assert_eq(GameState.arsenal.total_ammo(&"grenade"), 6, "« Réessayer » : six grenades à nouveau")
	await physics_frames(2)
	assert_eq(GameState.arsenal.total_ammo(&"grenade"), 6, "toujours là après l'image")
	missions.abandon()
	assert_false(GameState.arsenal.has(&"grenade"), "rendues à l'abandon")


# --- Le dauphin ----------------------------------------------------------------------

func test_dolphin_flees_through_deep_water() -> void:
	var map := _map()
	Sea.setup(map)
	var home: Vector3 = map.landmark("Pontons")["position"] + Vector3(200, 0, 0)
	assert_true(Sea.depth_at(home.x, home.z) > Dolphin.MIN_DEPTH, "il attend en eau profonde")
	var d := Dolphin.create(home)
	add_node(d)
	d.advance(0.1, home + Vector3(100, 0, 0))
	assert_eq(d.mode, Dolphin.Mode.PLAY, "elle est loin : il joue")
	var her := home + Vector3(25, 0, 0)
	var rested := false
	var leaped := false
	for i in 60 * 20:
		var to := Vector3(d.position.x - her.x, 0, d.position.z - her.z)
		if to.length() > 2.0:
			# Elle le suit en bateau de pêche (moins vite que lui).
			her += to.normalized() * 8.0 / 60.0
		d.advance(1.0 / 60.0, her)
		rested = rested or d.mode == Dolphin.Mode.REST
		leaped = leaped or d.leap > 0.5
		assert_true(Sea.depth_at(d.position.x, d.position.z) >= Dolphin.MIN_DEPTH - 0.5, "jamais au bord")
	assert_true(rested, "il s'arrête pour faire le malin")
	assert_true(leaped, "il saute hors de l'eau")
	assert_true(d.position.distance_to(home) < Dolphin.LEASH + 40.0, "il reste dans le coin")


func test_dolphin_mission_needs_a_boat() -> void:
	var missions := _missions()
	Sea.setup(_map())
	_start(missions, &"pecheur_2")
	var jet := missions.run.vehicle(&"jetski")
	assert_true(jet is Boat, "un jet-ski à flot")
	jet.freeze = true
	_world.player.enter_vehicle(jet)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "en selle : la poursuite")
	var step := missions.run.current() as StepDolphin
	var d := step.dolphin(missions.run)
	assert_true(d != null, "Fidel attend")
	assert_true(step.close_enough(missions.run, d) == false, "loin de lui")
	d.mode = Dolphin.Mode.REST
	d.timer = 10.0
	_place(d.position + Vector3(step.boat_reach - 1.5, 0, 0))
	await physics_frames(3)
	assert_eq(missions.run.step, 2, "accosté : la casquette est reprise")
	missions.abandon()


# --- Le trésor -----------------------------------------------------------------------

func test_treasure_chests_lie_on_a_divable_bottom() -> void:
	var map := _map()
	Sea.setup(map)
	var step := _data(&"pecheur_3").steps[0] as StepCollect
	assert_true(step.on_floor, "au fond")
	var origin: Vector3 = map.landmark(step.place)["position"]
	var spots: Array[Vector3] = []
	for offset in step.points:
		var p := StepCollect.floor_spot(origin + Vector3(offset.x, 0, offset.z))
		var depth := Sea.depth_at(p.x, p.z)
		assert_between(depth, StepCollect.DIVE_MIN - 0.5, StepCollect.DIVE_MAX + 0.5, "assez d'eau pour plonger, pas trop (%.1f m)" % depth)
		for other in spots:
			assert_true(other.distance_to(p) > 10.0, "des coffres bien séparés")
		spots.append(p)


func test_treasure_is_picked_up_by_diving() -> void:
	var missions := _missions()
	Sea.setup(_map())
	_start(missions, &"pecheur_3")
	var step := missions.run.current() as StepCollect
	var chests := step.remaining(missions.run)
	assert_eq(chests.size(), 3, "trois coffres")
	var chest := chests[0] as Node3D
	var surface := Sea.height_at(chest.global_position.x, chest.global_position.z)
	assert_true(chest.global_position.y < surface - StepCollect.DIVE_MIN + 0.6, "posé au fond")
	assert_true(chest.has_meta(&"buoy"), "une bouée au-dessus")
	_world.player.set_physics_process(false)
	_place(Vector3(chest.global_position.x, surface + 0.05, chest.global_position.z))
	await physics_frames(2)
	assert_eq(step.remaining(missions.run).size(), 3, "à la surface, on ne l'attrape pas")
	_place(Vector3(chest.global_position.x, surface - Player.DIVE_DEPTH, chest.global_position.z))
	await physics_frames(2)
	assert_eq(step.remaining(missions.run).size(), 2, "en plongée, si")
	missions.abandon()


# --- Le parcours ---------------------------------------------------------------------

func test_golf_places_and_course_is_feasible() -> void:
	var missions := _missions()
	var map := _map()
	var run := MissionRun.new(missions, _data(&"caddie_1"))
	var holes: Array = map.golf["holes"]
	for n in holes.size():
		assert_true(run.resolve("golf:%d" % (n + 1)).distance_to(holes[n]["flag"]) < 0.1, "golf:%d : au drapeau" % (n + 1))
	var club := run.resolve("golf:club")
	var grid := Collectibles.building_grid(map)
	assert_false(Collectibles.in_building(map, club, 0.5, grid), "devant le club-house, pas dedans")
	var total := 0.0
	var at := club
	var limit := 0.0
	for s: Variant in _data(&"caddie_1").steps:
		var go := s as StepGoTo
		if go and go.shared_clock:
			var next := run.resolve(go.place)
			total += Vector2(next.x - at.x, next.z - at.z).length()
			at = next
			limit = go.time_limit
	var cart := load("res://data/vehicles/birdie_royal.tres") as VehicleData
	var speed := cart.top_speed_kmh / 3.6
	assert_true(total / speed < limit * 0.8, "six trous en voiturette : %d m en %d s" % [int(total), int(limit)])


func test_running_over_a_golfer_fails_the_round() -> void:
	var missions := _missions()
	_start(missions, &"caddie_1")
	var cart := missions.run.vehicle(&"voiturette")
	assert_true(cart != null and cart.data.body_style == &"golfcart", "la voiturette du Caddie")
	cart.freeze = true
	_world.player.enter_vehicle(cart)
	await physics_frames(2)
	assert_eq(missions.run.step, 1, "en route vers le trou n° 1")
	await physics_frames(2)
	assert_false(missions.run.failed, "personne de renversé")
	Stats.add(Stats.RUN_OVER)
	await physics_frames(2)
	assert_true(missions.run.failed, "un golfeur renversé : raté")
	assert_true(missions.run.fail_reason.contains("golfeur"), "le club a ses règles")
	missions.retry()
	await physics_frames(3)
	assert_false(missions.run.failed, "« Réessayer » repart sans compter l'ancien")
	missions.abandon()


# --- Le recouvrement -----------------------------------------------------------------

func test_debtor_pays_after_two_club_hits() -> void:
	var map := _map()
	var at: Vector3 = map.golf["holes"][1]["flag"]
	var d := Debtor.create(map, at, null, 1)
	add_node(d)
	var paid := [false]
	d.convinced.connect(func() -> void: paid[0] = true)
	var iron := WeaponCatalog.find(&"fer_7")
	d.advance(0.1, at + Vector3(5, 0, 0))
	assert_eq(d.state, Debtor.State.WALK, "elle approche : il s'éloigne")
	assert_false(d.take_hit(iron.damage, at, Vector3.RIGHT, iron), "un coup ne tue pas")
	assert_eq(d.state, Debtor.State.DOWN, "à terre")
	var before := d.position
	for i in 60 * 2:
		d.advance(1.0 / 60.0, at + Vector3(30, 0, 0))
	assert_true(d.position.distance_to(before) > 1.0, "il glisse sur le gazon")
	assert_false(d.is_paid(), "pas encore convaincu")
	d.take_hit(iron.damage, at, Vector3.RIGHT, iron)
	for i in 60 * 2:
		d.advance(1.0 / 60.0, at + Vector3(30, 0, 0))
	assert_true(d.is_paid() and paid[0], "au deuxième, il paie")
	assert_eq(d.state, Debtor.State.PAID, "les mains en l'air")
	paid[0] = false
	d.take_hit(iron.damage, at, Vector3.RIGHT, iron)
	for i in 60 * 2:
		d.advance(1.0 / 60.0, at + Vector3(30, 0, 0))
	assert_false(paid[0], "il ne paie pas deux fois")


func test_debtor_shot_dead_fails_the_collection() -> void:
	var missions := _missions()
	_start(missions, &"caddie_2")
	await _past_talk(missions)
	assert_true(GameState.arsenal.has(&"fer_7"), "le Fer 7 donné")
	var step := missions.run.current() as StepConvince
	assert_true(step != null, "« Le recouvrement » commence")
	var all := step.debtors(missions.run)
	assert_eq(all.size(), 3, "trois mauvais payeurs")
	var map := _map()
	for k in 3:
		var flag: Vector3 = map.golf["holes"][[1, 3, 5][k]]["flag"]
		assert_true((all[k] as Debtor).position.distance_to(flag) < 10.0, "sur son green")
	var iron := WeaponCatalog.find(&"fer_7")
	for d: Variant in all.slice(0, 2):
		(d as Debtor).take_hit(iron.damage, Vector3.ZERO, Vector3.RIGHT, iron)
		(d as Debtor).take_hit(iron.damage, Vector3.ZERO, Vector3.RIGHT, iron)
	await physics_frames(int(60 * (Debtor.DOWN_TIME + 0.3)))
	assert_eq(step.paid_count(missions.run), 2, "deux ont payé")
	var gun := WeaponCatalog.find(&"pistolet")
	assert_true((all[2] as Debtor).take_hit(gun.damage, Vector3.ZERO, Vector3.RIGHT, gun), "une balle le tue")
	await physics_frames(2)
	assert_true(missions.run.failed, "un mort ne rembourse pas")
	missions.abandon()


func test_debtors_all_paid_ends_the_step() -> void:
	var missions := _missions()
	_start(missions, &"caddie_2")
	await _past_talk(missions)
	var step := missions.run.current() as StepConvince
	var iron := WeaponCatalog.find(&"fer_7")
	for d: Variant in step.debtors(missions.run):
		(d as Debtor).take_hit(iron.damage, Vector3.ZERO, Vector3.RIGHT, iron)
		(d as Debtor).take_hit(iron.damage, Vector3.ZERO, Vector3.RIGHT, iron)
	await physics_frames(int(60 * (Debtor.DOWN_TIME + 0.3)))
	assert_false(missions.run.current() is StepConvince, "tout est payé : on rapporte l'argent")
	missions.abandon()


# --- Le 19e trou ---------------------------------------------------------------------

func test_clubhouse_defence_has_two_waves() -> void:
	var waves := 0
	var crews := {}
	for s: Variant in _data(&"caddie_3").steps:
		var e := s as StepEliminate
		if e:
			waves += 1
			assert_eq(e.place, "golf:club", "au club-house")
			assert_eq(e.style, &"securite", "les hommes de Don Fortuna")
			assert_true(e.hostile, "ils attaquent")
			crews[e.crew] = true
	assert_eq(waves, 2, "deux vagues")
	assert_eq(crews.size(), 2, "deux bandes distinctes")
