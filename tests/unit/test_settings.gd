extends TestSuite

const SettingsScript := preload("res://scripts/core/settings.gd")


func test_sanitize_clamps_invalid_values() -> void:
	var s: Node = SettingsScript.new()
	s.render_scale = 4.0
	s.max_fps = 7
	s.msaa = 9
	s.camera_sensitivity = -1.0
	s.sanitize()
	assert_almost(s.render_scale, 1.0)
	assert_eq(s.max_fps, 60)
	assert_eq(s.msaa, 2)
	assert_almost(s.camera_sensitivity, 0.2)
	s.free()


func test_next_in_cycles_and_wraps() -> void:
	assert_eq(SettingsScript.next_in([30, 60, 120], 60), 120)
	assert_eq(SettingsScript.next_in([30, 60, 120], 120), 30)
	assert_eq(SettingsScript.next_in([30, 60, 120], 45), 30, "valeur inconnue → première option")


func test_quality_presets() -> void:
	var s: Node = SettingsScript.new()
	s.set_quality(SettingsScript.Quality.LOW)
	assert_almost(s.render_scale, 0.6)
	assert_false(s.shadows, "bas : sans ombres")
	assert_eq(s.msaa, 0)
	s.next_quality()
	assert_eq(s.quality, SettingsScript.Quality.MEDIUM)
	assert_true(s.shadows)
	s.next_quality()
	assert_eq(s.quality, SettingsScript.Quality.HIGH)
	assert_almost(s.render_scale, 1.0)
	s.next_quality()
	assert_eq(s.quality, SettingsScript.Quality.LOW, "haut → bas")
	s.shadows = true
	s.sanitize()
	assert_eq(s.quality, SettingsScript.Quality.CUSTOM, "réglé à la main : perso")
	s.next_quality()
	assert_eq(s.quality, SettingsScript.Quality.LOW, "perso → bas")
	s.master_volume = 3.0
	s.sanitize()
	assert_almost(s.master_volume, 1.0)
	s.free()


## Le menu pause arrête le jeu, ne s'ouvre pas par-dessus un autre menu,
## et ses réglages changent vraiment les réglages.
func test_pause_menu() -> void:
	var menu := PauseMenu.new()
	add_node(menu)
	assert_false(menu.is_open())
	menu.open()
	assert_true(menu.is_open() and tree.paused, "pause")
	menu.close()
	assert_false(menu.is_open() or tree.paused, "reprise")
	tree.paused = true
	menu.open()
	assert_false(menu.is_open(), "pas par-dessus une boutique ou la carte")
	tree.paused = false
	var asked := [0]
	menu.title_requested.connect(func() -> void: asked[0] += 1)
	menu.open()
	menu._on_title()
	assert_eq(asked[0], 1, "écran titre demandé")
	assert_false(tree.paused, "plus en pause")
	# Réglages : le premier bouton fait défiler la qualité (remis comme avant).
	var before: int = Settings.quality
	var scale: float = Settings.render_scale
	var shadows: bool = Settings.shadows
	var msaa: int = Settings.msaa
	menu.open()
	menu._on_settings()
	assert_true(menu.settings.visible, "réglages ouverts")
	menu.settings.button(0).pressed.emit()
	assert_true(menu.settings.button(0).text.begins_with("Qualité : "), "libellé")
	assert_true(Settings.quality != before or before == SettingsScript.Quality.CUSTOM, "qualité changée")
	menu.settings.close()
	assert_true(menu.is_open(), "retour à la pause")
	menu.close()
	Settings.render_scale = scale
	Settings.shadows = shadows
	Settings.msaa = msaa
	Settings.quality = before
	Settings.apply()
	Settings.save_settings()


func test_title_screen() -> void:
	var world := Node3D.new()
	add_node(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	var title := TitleScreen.new()
	add_node(title)
	assert_false(TitleScreen.wanted_at_launch(), "jamais pendant les tests")
	title.show_over(world, Vector3(10, 0, 20), false)
	assert_true(title.is_open())
	assert_true(title.camera.current, "caméra du titre")
	assert_almost(title.camera.global_position.distance_to(Vector3(10, TitleScreen.ORBIT_HEIGHT, 20)),
			TitleScreen.ORBIT_RADIUS, 0.01, "en orbite autour de l'héroïne")
	assert_false(title._new.visible, "pas de partie : pas de « Nouvelle partie »")
	assert_eq(title._play.text, "Jouer")
	var played := [0, 0]
	title.play_pressed.connect(func() -> void: played[0] += 1)
	title.new_game_pressed.connect(func() -> void: played[1] += 1)
	title._on_play()
	assert_eq(played[0], 1)
	assert_false(title.is_open())
	await physics_frames(1)
	assert_eq(title.camera, null, "caméra du titre retirée")
	title.show_over(world, Vector3.ZERO, true)
	assert_true(title._new.visible and title._play.text.begins_with("Continuer"), "partie sauvegardée")
	title._on_new()
	assert_true(title._confirm.visible, "confirmation avant d'effacer")
	title._start_new()
	assert_eq(played[1], 1, "nouvelle partie")


func test_glow_follows_presets_and_night() -> void:
	var s: Node = SettingsScript.new()
	s.set_quality(SettingsScript.Quality.LOW)
	assert_false(s.glow, "bas : pas de lueur")
	s.set_quality(SettingsScript.Quality.MEDIUM)
	assert_false(s.glow, "moyen : pas de lueur (30 images/s sur le téléphone)")
	s.set_quality(SettingsScript.Quality.HIGH)
	assert_true(s.glow, "haut : lueur")
	s.glow = false
	s.sanitize()
	assert_eq(s.quality, SettingsScript.Quality.CUSTOM, "lueur coupée à la main : perso")
	s.free()
	assert_almost(DayNight.glow_for(0.0), DayNight.GLOW_DAY)
	assert_almost(DayNight.glow_for(1.0), DayNight.GLOW_NIGHT)
	assert_true(DayNight.GLOW_NIGHT > DayNight.GLOW_DAY * 2.0, "les néons rayonnent la nuit")
	var dn := DayNight.new()
	add_node(dn)
	var env := dn.environment()
	assert_eq(env.adjustment_enabled, Settings.glow, "couleurs des années 80 avec la lueur")
	assert_eq(env.glow_enabled, Settings.glow, "lueur selon le réglage")
	dn.set_hour(23.0)
	assert_almost(env.glow_intensity, DayNight.GLOW_NIGHT, 0.05, "la nuit")
	dn.set_hour(12.0)
	assert_almost(env.glow_intensity, DayNight.GLOW_DAY, 0.05, "le jour")


func test_version_matches_export() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var exported := str(cfg.get_value("preset.0.options", "version/name", ""))
	assert_eq(TitleScreen.version_text(), exported, "même version dans le projet et l'APK")
	assert_true(int(cfg.get_value("preset.0.options", "version/code", 0)) >= 11, "code de version")


func test_old_presets_are_upgraded() -> void:
	var s: Node = SettingsScript.new()
	# Enregistré avant la version 2 : Moyen avec la lueur.
	s.quality = SettingsScript.Quality.MEDIUM
	s.glow = true
	s.upgrade_presets(1)
	assert_false(s.glow, "Moyen reprend le préréglage actuel")
	assert_eq(s.quality, SettingsScript.Quality.MEDIUM)
	s.quality = SettingsScript.Quality.CUSTOM
	s.glow = true
	s.upgrade_presets(1)
	assert_true(s.glow, "Perso : on ne touche à rien")
	s.quality = SettingsScript.Quality.MEDIUM
	s.glow = true
	s.upgrade_presets(SettingsScript.PRESETS_VERSION)
	assert_true(s.glow, "déjà à jour : rien")
	s.free()
