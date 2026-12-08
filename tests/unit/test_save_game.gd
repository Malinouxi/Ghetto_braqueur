extends TestSuite
## Sauvegarde (J5) : aller-retour de l'état de la partie, fichier, versions,
## et la planque où l'on dort pour sauvegarder.

const IslandTests := preload("res://tests/unit/test_island.gd")


func cleanup() -> void:
	SaveGame.erase()
	GameState.new_game()
	super()


func test_round_trip_keeps_the_game() -> void:
	GameState.new_game()
	GameState.money = 1234
	GameState.day = 4
	GameState.damage(30.0)
	GameState.arsenal.give(&"pistolet", 40)
	GameState.arsenal.give(&"batte", 0, false)
	GameState.flags["mission_fredo_1"] = true
	GameState.flags["respect_ghetto"] = 12
	var data := SaveGame.capture(21.5)
	assert_eq(data["version"], SaveGame.VERSION, "numéro de version écrit")
	assert_true(SaveGame.write(data), "écriture réussie")
	assert_false(FileAccess.file_exists(SaveGame.path + ".tmp"), "pas de fichier temporaire qui traîne")
	var clip := GameState.arsenal.clip_ammo(&"pistolet")
	GameState.new_game()
	assert_eq(GameState.money, GameState.START_MONEY, "partie remise à zéro avant de relire")
	var hour := SaveGame.apply(SaveGame.read())
	assert_almost(hour, 21.5, 0.01, "heure relue")
	assert_eq(GameState.money, 1234, "argent relu")
	assert_eq(GameState.day, 4, "jour relu")
	assert_almost(GameState.health, GameState.MAX_HEALTH - 30.0, 0.2, "vie relue")
	assert_true(GameState.arsenal.has(&"pistolet") and GameState.arsenal.has(&"batte"), "armes relues")
	assert_eq(GameState.arsenal.clip_ammo(&"pistolet"), clip, "chargeur relu")
	assert_eq(GameState.arsenal.total_ammo(&"pistolet"), 40, "munitions relues")
	assert_eq(GameState.arsenal.current, &"pistolet", "arme en main relue")
	assert_eq(GameState.flags.get("mission_fredo_1"), true, "progression relue")
	assert_eq(int(GameState.flags.get("respect_ghetto")), 12, "nombres de la progression relus")


func test_overwrite_and_erase() -> void:
	GameState.new_game()
	GameState.money = 100
	assert_true(SaveGame.save(10.0), "première sauvegarde")
	GameState.money = 200
	assert_true(SaveGame.save(11.0), "la deuxième remplace la première")
	assert_eq(int(SaveGame.read()["money"]), 200, "c'est la dernière qui compte")
	SaveGame.erase()
	assert_false(SaveGame.exists(), "effacée")
	assert_true(SaveGame.read().is_empty(), "plus rien à relire")


func test_bad_or_future_saves_are_ignored() -> void:
	var file := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	file.store_string("{ pas du json")
	file.close()
	assert_true(SaveGame.read().is_empty(), "un fichier abîmé ne fait pas planter")
	assert_true(SaveGame.migrate({"version": SaveGame.VERSION + 1}).is_empty(), "une version future est refusée")
	var old := SaveGame.migrate({"money": 50})
	assert_eq(old["version"], SaveGame.VERSION, "une sauvegarde sans version est mise à jour")
	GameState.new_game()
	SaveGame.apply({"money": 50, "arsenal": {"owned": ["poings", "arme_inexistante", "pistolet"], "current": "arme_inexistante"}})
	assert_eq(GameState.money, 50, "argent repris")
	assert_false(GameState.arsenal.has(&"arme_inexistante"), "arme inconnue ignorée")
	assert_true(GameState.arsenal.has(&"pistolet"), "arme connue gardée")
	assert_eq(GameState.arsenal.current, Arsenal.FISTS, "arme en main inconnue : les poings")


func test_wake_time() -> void:
	assert_eq(Hideout.wake_time(22.0), Vector2(8.0, 1.0), "couchée le soir : réveil à 8 h le lendemain")
	assert_eq(Hideout.wake_time(2.0), Vector2(8.0, 0.0), "couchée après minuit : 8 h, même jour")
	assert_eq(Hideout.wake_time(10.0), Vector2(16.0, 0.0), "sieste de jour : six heures")
	assert_eq(Hideout.wake_time(19.0), Vector2(1.0, 1.0), "sieste qui passe minuit : jour suivant")


func test_sleeping_heals_advances_time_and_saves() -> void:
	GameState.new_game()
	GameState.wanted.add_star(Vector3.ZERO)
	assert_false(Hideout.refusal().is_empty(), "pas de dodo avec une étoile")
	GameState.wanted.clear(&"debug")
	assert_true(Hideout.refusal().is_empty(), "sans étoile, on peut dormir")
	var hideout: Hideout = add_node(Hideout.new())
	assert_eq(Hideout.current, hideout, "planque courante")
	GameState.damage(60.0)
	GameState.money = 777
	var saved: Array[bool] = []
	EventBus.game_saved.connect(func(ok: bool) -> void: saved.append(ok), CONNECT_ONE_SHOT)
	assert_true(hideout.rest(), "sauvegarde réussie")
	assert_eq(saved, [true] as Array[bool], "le HUD est prévenu")
	assert_eq(GameState.health, GameState.MAX_HEALTH, "vie pleine au réveil")
	assert_eq(int(SaveGame.read()["money"]), 777, "l'argent est dans la sauvegarde")


func test_day_advances_at_midnight() -> void:
	GameState.new_game()
	var clock := DayNight.clock
	var night := DayNight.night
	var dn: DayNight = add_node(DayNight.new())
	dn.set_hour(23.995)
	dn.time_scale = 1.0
	dn._process(1.0)
	assert_eq(GameState.day, 2, "minuit passé : jour 2")
	assert_true(dn.hour < 1.0, "l'heure repart de zéro")
	# Les autres tests (boutiques ouvertes...) lisent l'heure globale.
	DayNight.clock = clock
	DayNight.night = night


func test_hideout_is_at_the_spawn() -> void:
	var map := IslandTests._map()
	var found: IslandMap.Service = null
	for svc in map.services:
		if svc.kind == LandmarkModel.PLANQUE:
			found = svc
	assert_true(found != null, "la planque est construite")
	if found == null:
		return
	assert_eq(map.zone_at(found.position.x, found.position.z).id, &"ghetto", "au ghetto")
	var spawn: Vector3 = map.landmark(IslandWorld.SPAWN)["position"]
	assert_true(Vector2(spawn.x - found.exit.x, spawn.z - found.exit.z).length() < 0.1, "on apparaît devant sa porte")
	var hideout := Hideout.new()
	hideout.setup(found)
	assert_true(hideout.is_near(spawn), "la porte est à portée en apparaissant")
	assert_false(hideout.is_near(spawn + Vector3(6.0, 0.0, 0.0)), "pas de loin")
	assert_true(map.road_clearance_at(spawn.x, spawn.z).x > 0.0, "devant la porte : pas sur la chaussée")
	hideout.free()


func test_sleep_fades_and_saves() -> void:
	GameState.new_game()
	GameState.damage(50.0)
	var hideout: Hideout = add_node(Hideout.new())
	hideout.sleep()
	assert_true(hideout.sleeping, "elle dort")
	assert_false(SaveGame.exists(), "pas encore sauvegardé pendant le fondu")
	await tree.create_timer(Hideout.FADE + Hideout.HOLD + Hideout.FADE + 0.3).timeout
	assert_false(hideout.sleeping, "réveillée")
	assert_true(SaveGame.exists(), "partie sauvegardée")
	assert_eq(GameState.health, GameState.MAX_HEALTH, "reposée")
	GameState.wanted.add_star(Vector3.ZERO)
	hideout.sleep()
	assert_false(hideout.sleeping, "pas de dodo avec la police aux trousses")
	GameState.wanted.clear(&"debug")
