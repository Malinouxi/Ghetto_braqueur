extends TestSuite
## Police (J4) : chaleur et étoiles, zone de recherche et comment la semer,
## témoins qui courent à la cabine pour appeler (et qu'on peut arrêter).

const IslandTests := preload("res://tests/unit/test_island.gd")
const DT := 1.0 / 60.0

var _player_pos := Vector3.ZERO


static func _map() -> IslandMap:
	return IslandTests._map()


# --- Étoiles et zone de recherche ---------------------------------------------------

func test_crimes_give_stars() -> void:
	var w := Wanted.new()
	var changes: Array[int] = []
	w.stars_changed.connect(func(stars: int, _previous: int) -> void: changes.append(stars))
	assert_false(w.is_wanted(), "personne ne la cherche au départ")
	assert_eq(w.report(&"agression", Vector3(10, 0, 5)), 1, "une agression : une étoile")
	assert_eq(w.zone_center, Vector3(10, 0, 5), "on la cherche là où on l'a vue")
	assert_eq(w.zone_radius, Wanted.ZONE_RADIUS[1], "zone d'une étoile")
	assert_eq(w.report(&"coups_de_feu", Vector3.ZERO), 1, "des coups de feu : deux étoiles")
	assert_eq(w.stars, 2, "deux étoiles")
	for i in 4:
		w.report(&"meurtre", Vector3.ZERO)
	assert_eq(w.stars, 3, "une série de meurtres fait monter la chaleur : trois étoiles")
	for i in 20:
		w.report(&"meurtre", Vector3.ZERO)
	assert_eq(w.stars, Wanted.MAX_STARS, "cinq étoiles au plus")
	assert_eq(changes, [1, 2, 3, 4, 5] as Array[int], "chaque étoile est annoncée")
	assert_eq(w.report(&"inconnu", Vector3.ZERO, 1), 0, "délit inconnu : sa gravité")
	assert_eq(Wanted.stars_for_heat(0.0), 0, "pas de chaleur, pas d'étoile")
	assert_eq(Wanted.stars_for_heat(0.5), 1, "un peu de chaleur : une étoile")


func test_leaving_the_search_zone_loses_the_police() -> void:
	var w := Wanted.new()
	var reasons: Array[StringName] = []
	w.cleared.connect(func(reason: StringName) -> void: reasons.append(reason))
	w.report(&"agression", Vector3.ZERO)
	for i in 60 * 30:
		w.step(DT, Vector3(20, 0, 0))
	assert_eq(w.stars, 1, "rester dans la zone ne suffit pas")
	assert_false(w.outside, "dans la zone")
	var far := Vector3(Wanted.ZONE_RADIUS[1] + 10.0, 0, 0)
	for i in int(60 * (w.escape_time() - 1.0)):
		w.step(DT, far)
	assert_true(w.outside, "hors de la zone")
	assert_eq(w.stars, 1, "pas encore semée")
	assert_between(w.time_left(), 0.5, 1.5, "plus qu'une seconde")
	# Elle y revient un instant : le compteur redescend.
	for i in 30:
		w.step(DT, Vector3.ZERO)
	assert_true(w.time_left() > 1.5, "revenir dans la zone fait perdre du temps")
	w.seen = true
	w.step(DT, far)
	assert_eq(w.zone_center, far, "vue par la police : la zone la suit")
	w.seen = false
	for i in int(60 * (w.escape_time() + 0.5)):
		w.step(DT, far + Vector3(200, 0, 0))
	assert_eq(w.stars, 0, "semée")
	assert_eq(reasons, [&"semee"] as Array[StringName], "on sait pourquoi")
	assert_eq(w.heat, 0.0, "la chaleur retombe")


func test_hud_says_what_to_do() -> void:
	var w := Wanted.new()
	assert_eq(WantedHud.status_text(w), "", "rien à dire")
	w.report(&"agression", Vector3.ZERO)
	assert_eq(WantedHud.status_text(w), "Sors de la zone de recherche", "dans la zone")
	w.step(0.5, Vector3(500, 0, 0))
	assert_true(WantedHud.status_text(w).begins_with("Planque-toi encore"), "hors de la zone : le compte à rebours")
	w.seen = true
	assert_eq(WantedHud.status_text(w), "Repérée !", "vue par la police")
	assert_eq(WantedHud.status_text(w, 0.3), "Menottes ! Dégage-toi !", "les menottes, à pied")
	assert_eq(WantedHud.status_text(w, 0.3, true), "On t'arrache de ta voiture ! Fonce !", "coincée en voiture")
	assert_eq(WantedHud.star_points(Vector2.ZERO, 10.0).size(), 10, "une étoile à cinq branches")


# --- Témoins ----------------------------------------------------------------------

func test_witness_runs_to_a_booth_and_calls() -> void:
	GameState.new_game()
	var peds := _peds()
	var police := _police(peds)
	var booth := _booth_near_hideout()
	var ped := _ped(peds, _away_from(booth, 12.0))
	var crime_at := _away_from(booth, 20.0)
	_crime(&"agression", crime_at)
	assert_eq(police.active_calls(), 1, "un témoin va appeler")
	assert_eq(ped.state, Pedestrian.State.CALL_RUN, "il court à la cabine")
	assert_eq(police.callers().size(), 1, "on le voit sur le radar")
	var reached := false
	var stars_seen := 0
	for i in 60 * 30:
		ped.step(DT)
		police._process(DT)
		if ped.state == Pedestrian.State.CALL:
			reached = true
			assert_eq(ped.visual.get_target_pose(), CharacterVisual.Pose.PHONE, "au téléphone")
		if police.active_calls() == 0:
			break
		stars_seen = maxi(stars_seen, GameState.wanted.stars)
	assert_true(reached, "il est arrivé à la cabine")
	assert_eq(stars_seen, 0, "pas d'étoile avant la fin de l'appel")
	assert_eq(GameState.wanted.stars, 1, "appel passé : une étoile")
	assert_eq(GameState.wanted.zone_center, _player_pos, "la police cherche là où il l'a vue")
	assert_false(ped.is_calling(), "il raccroche")
	assert_eq(ped.call_id, 0, "appel terminé")
	GameState.new_game()


func test_stopping_the_witness_prevents_the_call() -> void:
	GameState.new_game()
	var peds := _peds()
	var police := _police(peds)
	var booth := _booth_near_hideout()
	var ped := _ped(peds, _away_from(booth, 15.0))
	ped.health = 1000.0
	_crime(&"agression", _away_from(booth, 22.0))
	assert_eq(police.active_calls(), 1, "un témoin part appeler")
	for i in 30:
		ped.step(DT)
		police._process(DT)
	# Elle le braque : il lève les mains et oublie la cabine.
	var surrendered := false
	for attempt in 30:
		ped.aimed_at(ped.global_position + Vector3(0, 0, 3), null)
		if ped.is_surrendering():
			surrendered = true
			break
		# Un sur cinq s'enfuit au lieu de lever les mains : ça le coupe aussi.
		if not ped.is_calling():
			break
	police._process(DT)
	assert_eq(police.active_calls(), 0, "appel annulé (%s)" % ("mains en l'air" if surrendered else "il s'enfuit"))
	for i in 60 * 15:
		ped.step(DT)
		police._process(DT)
	assert_eq(GameState.wanted.stars, 0, "pas de signalement")
	# Un autre témoin, abattu en route. (Le premier s'en va : sinon, toujours
	# là, il pourrait aussi partir appeler.)
	ped.global_position += Vector3(400.0, 0.0, 0.0)
	var other := _ped(peds, _away_from(booth, 15.0))
	_crime(&"agression", _away_from(booth, 22.0))
	assert_true(other.is_calling(), "un deuxième témoin")
	other.take_hit(500.0, other.global_position + Vector3(3, 0, 0), Vector3.LEFT, WeaponCatalog.find(&"pistolet"))
	police._process(DT)
	assert_eq(police.active_calls(), 0, "un mort n'appelle personne")
	assert_eq(GameState.wanted.stars, 0, "toujours rien")
	GameState.new_game()


func test_wrecked_booth_stops_or_moves_the_call() -> void:
	GameState.new_game()
	var peds := _peds()
	var police := _police(peds)
	var booth := _booth_near_hideout()
	var ped := _ped(peds, _away_from(booth, 12.0))
	_crime(&"agression", _away_from(booth, 20.0))
	assert_eq(police.active_calls(), 1, "un témoin part appeler")
	var first: int = police._calls[0].booth
	for i in 20:
		ped.step(DT)
		police._process(DT)
	# Elle démolit la cabine en voiture : il court à une autre, ou laisse tomber.
	Breakables.set_point_broken(first, true)
	police._process(DT)
	if police.active_calls() == 1:
		assert_true(police._calls[0].booth != first, "il vise une autre cabine")
		assert_true(ped.is_calling(), "et il y court")
	assert_true(police.find_booth(booth.position) != first, "une cabine démolie ne sert plus")
	# Toutes les cabines du coin démolies : l'appel tombe à l'eau.
	for idx in police._booths:
		Breakables.set_point_broken(idx, true)
	police._process(DT)
	assert_eq(police.active_calls(), 0, "plus de cabine : plus d'appel")
	assert_false(ped.is_calling(), "il raccroche avant d'avoir appelé")
	for i in 60 * 10:
		ped.step(DT)
		police._process(DT)
	assert_eq(GameState.wanted.stars, 0, "pas de signalement")
	for idx in police._booths:
		Breakables.set_point_broken(idx, false)
	GameState.new_game()


func test_only_those_who_see_or_hear_call() -> void:
	GameState.new_game()
	var peds := _peds()
	var police := _police(peds)
	var booth := _booth_near_hideout()
	var ped_at := _away_from(booth, 10.0)
	var ped := _ped(peds, ped_at)
	var away := ped_at - booth.position
	away.y = 0.0
	away = away.normalized()
	_crime(&"agression", ped_at + away * (Police.SEE_RANGE + 10.0))
	assert_eq(police.active_calls(), 0, "trop loin pour voir")
	# Un mur entre lui et elle.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 5.0, 0.5)
	shape.shape = box
	wall.add_child(shape)
	add_node(wall)
	wall.global_position = ped_at + away * 4.0 + Vector3.UP * 1.5
	wall.look_at(wall.global_position + away, Vector3.UP)
	await physics_frames(3)
	_crime(&"agression", ped_at + away * 8.0)
	assert_eq(police.active_calls(), 0, "derrière un mur, il ne voit rien")
	_crime(&"coups_de_feu", ped_at + away * 8.0)
	assert_eq(police.active_calls(), 1, "mais les coups de feu, ça s'entend")
	assert_true(ped.is_calling(), "il part appeler")
	GameState.new_game()


func test_a_crime_is_reported_once() -> void:
	GameState.new_game()
	var peds := _peds()
	var police := _police(peds)
	var booth := _booth_near_hideout()
	var a := _ped(peds, _away_from(booth, 10.0))
	var b := _ped(peds, _away_from(booth, 14.0))
	_crime(&"agression", _away_from(booth, 18.0))
	assert_eq(police.active_calls(), 2, "deux témoins appellent")
	assert_true(a.is_calling() and b.is_calling(), "chacun sa cabine")
	for i in 60 * 40:
		a.step(DT)
		b.step(DT)
		police._process(DT)
		if police.active_calls() == 0:
			break
	assert_eq(police.active_calls(), 0, "les deux ont appelé")
	assert_eq(GameState.wanted.stars, 1, "une étoile")
	assert_almost(GameState.wanted.heat, 1.0, 0.001, "le même délit ne compte qu'une fois")
	GameState.new_game()


func test_witness_out_of_sight_still_calls() -> void:
	GameState.new_game()
	var peds := _peds()
	var police := _police(peds)
	var booth := _booth_near_hideout()
	var ped := _ped(peds, _away_from(booth, 30.0))
	_crime(&"coups_de_feu", _away_from(booth, 35.0))
	assert_true(ped.is_calling(), "il part appeler")
	peds._despawn(ped)
	assert_eq(police.active_calls(), 1, "trop loin pour être simulé, mais l'appel continue")
	assert_eq(police.callers().size(), 0, "plus de point sur le radar")
	for i in 60 * 20:
		police._process(DT)
	assert_eq(police.active_calls(), 0, "appel passé")
	assert_eq(GameState.wanted.stars, 2, "coups de feu signalés : deux étoiles")
	EventBus.player_died.emit("test")
	assert_eq(GameState.wanted.stars, 0, "morte : plus d'étoiles")
	GameState.new_game()


func test_booths_are_never_far_in_town() -> void:
	var map := _map()
	var peds := _peds()
	var police := _police(peds)
	var booth := police.find_booth(map.landmark(IslandWorld.SPAWN)["position"])
	assert_true(booth >= 0, "une cabine près de la planque")
	# Dans le ghetto et au centre-ville, presque partout une cabine à portée.
	var total := 0
	var covered := 0
	for i in range(0, peds._sample_pos.size(), 7):
		var p := peds._sample_pos[i]
		var zone := map.zone_at(p.x, p.z)
		if zone == null or not (zone.id in [&"ghetto", &"centre"]):
			continue
		total += 1
		for idx in police._booths:
			if map.scenario_points[idx].position.distance_to(p) < Police.BOOTH_RANGE:
				covered += 1
				break
	assert_true(total > 20, "on a testé des trottoirs (%d)" % total)
	assert_true(covered >= total * 0.85, "cabines à portée : %d / %d" % [covered, total])


# --- Outils -------------------------------------------------------------------------

func _peds() -> Pedestrians:
	var peds := Pedestrians.new()
	peds.map = _map()
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	return peds


func _police(peds: Pedestrians) -> Police:
	var police := Police.new()
	police.map = _map()
	police.pedestrians = peds
	police.call_chance = 1.0
	police.tracked = func() -> Vector3: return _player_pos
	police.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(police)
	return police


## Un passant planté là, qui attend.
func _ped(peds: Pedestrians, at: Vector3) -> Pedestrian:
	var rng := RandomNumberGenerator.new()
	var ped := peds._take(_map().zones[0], &"trottoir")
	ped.reset(CharacterLook.random(&"moyen", rng), at, 0.0)
	ped.state = Pedestrian.State.IDLE
	ped.timer = 1000.0
	return ped


## L'héroïne commet un délit en `at`.
func _crime(kind: StringName, at: Vector3) -> void:
	var heroine := Node3D.new()
	heroine.add_to_group(&"player")
	add_node(heroine)
	_player_pos = at
	EventBus.crime_committed.emit(kind, at, 1, heroine)
	heroine.remove_from_group(&"player")


func _booth_near_hideout() -> IslandMap.ScenarioPoint:
	var map := _map()
	var home: Vector3 = map.landmark(IslandWorld.SPAWN)["position"]
	var best: IslandMap.ScenarioPoint = null
	for p in map.scenario_points:
		if p.kind == &"cabine" and (best == null or p.position.distance_to(home) < best.position.distance_to(home)):
			best = p
	return best


## Un point à `distance` m de la cabine, côté rue, au niveau du sol.
func _away_from(booth: IslandMap.ScenarioPoint, distance: float) -> Vector3:
	var out := Police.booth_front(booth) - booth.position
	out.y = 0.0
	var p := booth.position + out.normalized() * distance
	p.y = _map().height_at(p.x, p.z)
	return p
