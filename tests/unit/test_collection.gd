extends TestSuite
## Cabines (2/6) : cassettes et flamants. Placement (nombre, ni dans un mur
## ni à l'eau, écartés, places choisies), ramassage et sauvegarde, musiques
## débloquées, autoradio, flamants cassés (jamais réparés), Don Fortuna.

const IslandTests := preload("res://tests/unit/test_island.gd")

var _toasts: Array[String] = []
var _radio: StringName


func cleanup() -> void:
	for c: Dictionary in EventBus.toast_requested.get_connections():
		if (c["callable"] as Callable).get_object() == self:
			EventBus.toast_requested.disconnect(c["callable"])
	_toasts.clear()
	GameState.new_game()
	super()


func _on_toast(text: String) -> void:
	_toasts.append(text)


## Une petite île : 30 cassettes et 40 flamants en ligne, la collection posée.
func _collection() -> Collection:
	GameState.new_game()
	EventBus.toast_requested.connect(_on_toast)
	var map := IslandMap.new()
	for i in Collectibles.CASSETTES:
		map.cassettes.append({"position": Vector3(i * 10.0, 0.35, 0.0), "where": "ici"})
	for i in Collectibles.FLAMINGOS:
		map.fortuna_flamingos.append(Transform3D(Basis.IDENTITY, Vector3(i * 10.0, 0.0, 50.0)))
	return _collection_on(map)


func _collection_on(map: IslandMap) -> Collection:
	var c := Collection.new()
	add_node(c)
	c.set_physics_process(false)
	c.setup(map)
	return c


func _map() -> IslandMap:
	return IslandTests._map()


func test_cassettes_placed() -> void:
	var map := _map()
	assert_eq(map.cassettes.size(), Collectibles.CASSETTES, "trente cassettes")
	var wheres := {}
	for c in map.cassettes:
		wheres[c["where"]] = int(wheres.get(c["where"], 0)) + 1
	for w: String in ["le toit de l'hôpital", "le pont du cargo", "le fond du cratère", "sous un ponton de la marina",
			"au pied du phare", "au sommet du volcan"]:
		assert_true(wheres.has(w), "une cassette « %s »" % w)
	assert_true(wheres.size() >= 12, "dans des coins variés (%d)" % wheres.size())


func test_cassettes_reachable() -> void:
	var map := _map()
	var raised := ["le toit de l'hôpital", "le pont du cargo", "sous un ponton de la marina", "le ponton de l'îlot"]
	for i in map.cassettes.size():
		var c: Dictionary = map.cassettes[i]
		var p: Vector3 = c["position"]
		for j in range(i + 1, map.cassettes.size()):
			var q: Vector3 = map.cassettes[j]["position"]
			assert_true(Vector2(p.x - q.x, p.z - q.z).length() > 8.0, "cassettes %d et %d écartées" % [i, j])
		if raised.has(c["where"]):
			continue
		assert_true(map.is_land(p.x, p.z), "%s : sur la terre" % c["where"])
		assert_false(Collectibles.in_building(map, p, 0.3), "%s : pas dans un mur" % c["where"])
		assert_true(map.road_clearance_at(p.x, p.z).x > 0.4, "%s : pas sur la chaussée" % c["where"])
		assert_almost(p.y, map.ground_at(p.x, p.z) + 0.35, 0.05, "%s : posée au sol" % c["where"])


func test_flamingos_placed() -> void:
	var map := _map()
	assert_eq(map.fortuna_flamingos.size(), Collectibles.FLAMINGOS, "quarante flamants")
	var rich := 0
	for xf in map.fortuna_flamingos:
		var p := xf.origin
		assert_true(map.is_land(p.x, p.z), "sur la terre")
		assert_false(Collectibles.in_building(map, p, 0.2), "pas dans un mur")
		var zone := map.zone_at(p.x, p.z)
		if zone and zone.wealth >= 0.5:
			rich += 1
	assert_true(rich >= 32, "chez les riches et aux Palmiers (%d / 40)" % rich)


func test_placement_is_deterministic() -> void:
	var a := _map()
	var b := IslandGenerator.new().generate()
	for i in a.cassettes.size():
		assert_eq(b.cassettes[i]["position"], a.cassettes[i]["position"])
	for i in a.fortuna_flamingos.size():
		assert_eq(b.fortuna_flamingos[i], a.fortuna_flamingos[i])


func test_cassette_picked_up_and_saved() -> void:
	var c := _collection()
	assert_eq(c.cassette_nodes.size(), 30, "trente cassettes posées")
	c.collect(4)
	assert_true(Collection.has_cassette(4), "notée dans la progression")
	assert_false(c.cassette_nodes.has(4), "elle disparaît")
	assert_true(_toasts.back().begins_with("Cassette pirate 1/30"), "« Cassette 1/30 » (%s)" % _toasts.back())
	c.collect(4)
	assert_eq(Collection.found().size(), 1, "pas deux fois la même")
	# Sauvegarde : la liste revient (nombres JSON en flottants).
	var saved := JSON.parse_string(JSON.stringify(GameState.flags)) as Dictionary
	GameState.flags = saved
	assert_true(Collection.has_cassette(4), "relue après la sauvegarde")
	var again := _collection_on(c.map)
	assert_eq(again.cassette_nodes.size(), 29, "une partie rechargée ne la repose pas")


func test_pickup_reach() -> void:
	var at := Vector3(10, 0.35, 0)
	assert_true(Collection._touches(Vector3(11.2, 0, 0), at, Collection.FOOT_REACH), "à pied, en passant dessus")
	assert_false(Collection._touches(Vector3(12.0, 0, 0), at, Collection.FOOT_REACH), "pas à deux mètres")
	assert_true(Collection._touches(Vector3(12.0, 0.5, 0), at, Collection.CAR_REACH), "en voiture, un peu plus large")
	assert_false(Collection._touches(Vector3(10, 4.0, 0), at, Collection.CAR_REACH), "pas trois étages au-dessus")


func test_songs_unlocked_every_six() -> void:
	_radio = Settings.radio
	var c := _collection()
	assert_true(Collection.songs_unlocked().is_empty(), "aucune chanson au début")
	assert_eq(Collection.songs_unlocked(11).size(), 1, "une à six cassettes")
	assert_eq(Collection.songs_unlocked(30).size(), Collection.SONGS.size(), "toutes à trente")
	for i in 6:
		c.collect(i)
	assert_eq(Collection.songs_unlocked(), [&"italo"] as Array[StringName], "l'italo-disco à la sixième")
	assert_true(_toasts.back().contains("Amore Turbo"), "annoncée (%s)" % _toasts.back())
	assert_eq(Settings.radio, &"italo", "elle passe à la radio")
	assert_eq(Collection.station(), &"italo")
	assert_eq(Collection.next_station(), &"", "bouton Radio : retour à l'ambiance")
	assert_eq(Collection.next_station(), &"italo", "puis la chanson")
	Settings.radio = &"ballade"
	assert_eq(Collection.station(), &"", "une chanson pas encore trouvée ne joue pas")
	Settings.radio = _radio
	Settings.save_settings()


func test_radio_only_in_cars() -> void:
	var car := Vehicle.new()
	car.data = VehicleCatalog.load_all()[0]
	assert_eq(MusicDirector.radio_for(car, &"italo"), &"italo", "en voiture : l'autoradio")
	assert_eq(MusicDirector.radio_for(null, &"italo"), &"", "à pied : la musique de l'île")
	assert_eq(MusicDirector.radio_for(car, &""), &"", "station Ambiance")
	car.free()


func test_songs_render() -> void:
	for s: Array in Collection.SONGS:
		assert_true(MusicSynth.SONGS.has(s[0]), "%s dans MusicSynth" % s[0])
		var wav := MusicSynth.render(s[0], 1)
		var peak := 0
		for i in range(0, wav.data.size() - 1, 64):
			peak = maxi(peak, absi(wav.data.decode_s16(i)))
		assert_true(peak > 1000, "%s : on l'entend" % s[0])


func test_flamingos_break_and_stay_broken() -> void:
	var c := _collection()
	assert_eq(c.flamingo_nodes.size(), 40, "quarante flamants")
	var money := GameState.money
	c.break_flamingo(7)
	c.break_flamingo(9)
	c.break_flamingo(9)
	assert_eq(GameState.money - money, 2 * Collection.FLAMINGO_CASH, "50 $ chacun, une fois")
	assert_true(_toasts.back().contains("2/40"), "compté (%s)" % _toasts.back())
	assert_true(Collection.is_broken(7) and Collection.is_broken(9))
	var again := _collection_on(c.map)
	assert_eq(again.flamingo_nodes.size(), 38, "jamais réparés")
	assert_false(again.flamingo_nodes.has(7))
	assert_true(again.fortuna_wait < 0.0, "Don Fortuna ne bouge pas encore")


func test_last_flamingo_sends_fortuna() -> void:
	var c := _collection()
	for i in 39:
		c.break_flamingo(i)
	assert_true(c.fortuna_wait < 0.0, "pas avant le dernier")
	c.break_flamingo(39)
	assert_true(Collection.all_broken())
	assert_true(c.fortuna_wait > 0.0, "ses hommes arrivent")
	assert_true(_toasts.back().contains("dernier flamant"), _toasts.back())
	# Une partie rechargée sans la vengeance : elle viendra.
	var again := _collection_on(c.map)
	assert_true(again.fortuna_wait > 0.0, "après un rechargement aussi")
	assert_eq(again.fortuna_refusal(Vector3.ZERO), "en mission", "pas sans les missions")


func test_fortuna_mission_and_reward() -> void:
	var data := Collection.build_fortuna()
	assert_eq(data.job, Collection.FORTUNA_JOB)
	assert_false(data.retry, "ratée, elle s'arrête (ils reviendront)")
	var e := data.steps[0] as StepEliminate
	assert_true(e != null and e.count == Collection.FORTUNA_MEN, "une bande à abattre")
	assert_eq(e.style, &"securite", "les hommes en costume de Don Fortuna")
	assert_true(e.hostile and e.clear >= 10.0, "ils arrivent hostiles, pas collés à elle")
	var c := _collection()
	for i in 40:
		c.break_flamingo(i)
	c.fortuna_wait = -1.0
	EventBus.mission_ended.emit()
	assert_eq(c.fortuna_wait, Collection.FORTUNA_RETRY, "ratée : ils reviennent plus tard")
	EventBus.mission_passed.emit(data, data.reward)
	assert_true(GameState.flags.get(Collection.FORTUNA_FLAG, false), "vengeance réglée")
	assert_true(GameState.arsenal.has(&"pistolet_or"), "le pistolet plaqué or")
	assert_true(_collection_on(c.map).fortuna_wait < 0.0, "plus jamais après")


func test_golden_pistol() -> void:
	var gold := WeaponCatalog.find(&"pistolet_or")
	var plain := WeaponCatalog.find(&"pistolet")
	assert_true(gold != null, "le pistolet plaqué or existe")
	assert_almost(gold.damage, plain.damage * 1.5, 0.01, "dégâts ×1,5")
	assert_true(WeaponModel.mesh(&"pistolet_or") != null, "un maillage doré")
	var paco := load("res://data/shops/paco.tres") as ShopData
	var item: ShopItem
	for it: ShopItem in paco.items:
		if it.weapon == &"pistolet_or":
			item = it
	assert_true(item != null and item.unlock == Collection.FORTUNA_FLAG, "munitions chez Paco, après Don Fortuna")
