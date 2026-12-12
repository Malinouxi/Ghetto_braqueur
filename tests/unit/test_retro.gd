extends TestSuite
## Refonte « Rétro » (1/4) : petite image 3D agrandie en pixels nets, ciel des
## années 80, HUD néon.

const RetroScript := preload("res://scripts/core/retro_renderer.gd")


## La petite image garde la forme de l'écran, jamais plus grande que lui.
func test_internal_size() -> void:
	assert_eq(RetroScript.internal_size(Vector2i(2400, 1080), 360), Vector2i(800, 360), "Poco F5 en hybride")
	assert_eq(RetroScript.internal_size(Vector2i(2400, 1080), 240), Vector2i(533, 240), "PS1")
	assert_eq(RetroScript.internal_size(Vector2i(1280, 720), 360), Vector2i(640, 360))
	assert_eq(RetroScript.internal_size(Vector2i(400, 200), 360), Vector2i(400, 200), "écran plus petit : tel quel")
	assert_eq(RetroScript.internal_size(Vector2i(1280, 720), 0), Vector2i(1280, 720), "rétro coupé")
	assert_eq(RetroScript.internal_size(Vector2i.ZERO, 360), Vector2i.ZERO, "fenêtre pas encore là")


## Grille du tremblement : une case d'un pixel en hybride, de deux en PS1.
func test_snap_grid() -> void:
	assert_eq(RetroScript.snap_grid(Vector2i(800, 360), 1.0), Vector2(400, 180))
	assert_eq(RetroScript.snap_grid(Vector2i(800, 360), 2.0), Vector2(200, 90))
	assert_eq(RetroScript.snap_grid(Vector2i(800, 360), 0.0), Vector2.ZERO, "pas de tremblement")
	assert_eq(RetroScript.HEIGHTS.size(), Settings.RETRO_LABELS.size(), "une hauteur par mode")
	assert_eq(RetroScript.SNAP_PIXELS.size(), Settings.RETRO_LABELS.size(), "un tremblement par mode")


## Le réglage allume ou éteint la petite image, et la fenêtre ne dessine plus
## de 3D quand elle est allumée.
func test_settings_switch_the_renderer() -> void:
	var before: int = Settings.retro
	var root := tree.root
	Settings.retro = Settings.Retro.HYBRID
	Settings.apply()
	assert_true(RetroRenderer.active, "hybride : allumé")
	assert_true(root.disable_3d, "la fenêtre ne dessine plus la 3D")
	assert_eq(RetroRenderer.viewport.size, RetroScript.internal_size(root.size, 360))
	assert_eq(RetroRenderer.viewport.render_target_update_mode, SubViewport.UPDATE_ALWAYS)
	assert_eq(RetroRenderer.render_viewports().size(), 2, "mesures : fenêtre et petite image")
	assert_true(RetroRenderer.describe().begins_with("rétro "), "statistiques")
	Settings.retro = Settings.Retro.PURE
	Settings.apply()
	assert_eq(RetroRenderer.viewport.size.y, mini(240, root.size.y), "PS1 : 240 lignes")
	Settings.retro = Settings.Retro.OFF
	Settings.apply()
	assert_false(RetroRenderer.active, "coupé")
	assert_false(root.disable_3d, "la fenêtre redessine la 3D")
	assert_eq(RetroRenderer.viewport.render_target_update_mode, SubViewport.UPDATE_DISABLED, "plus de petite image")
	assert_eq(RetroRenderer.render_viewports().size(), 1)
	Settings.retro = before
	Settings.apply()


## La caméra de la petite image suit la caméra en cours du jeu.
func test_camera_is_copied() -> void:
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 1234.0
	cam.position = Vector3(10, 20, 30)
	cam.rotation = Vector3(-0.3, 1.2, 0.0)
	add_node(cam)
	cam.make_current()
	RetroRenderer.copy_camera()
	var copy: Camera3D = RetroRenderer.camera
	assert_true(copy.global_transform.is_equal_approx(cam.global_transform), "même position, même regard")
	assert_almost(copy.fov, 55.0)
	assert_almost(copy.far, 1234.0)
	assert_true(copy.current, "caméra de la petite image")
	assert_eq(tree.root.get_camera_3d(), cam, "le jeu ne connaît que la sienne")


## Réglage enregistré, remis dans les bornes.
func test_retro_setting() -> void:
	var s: Node = (load("res://scripts/core/settings.gd") as GDScript).new()
	assert_eq(s.retro, s.Retro.HYBRID, "hybride par défaut")
	assert_true("retro" in s._keys(), "enregistré")
	s.retro = 9
	s.sanitize()
	assert_eq(s.retro, s.RETRO_LABELS.size() - 1)
	s.free()
	assert_true(SettingsPanel._resolution_label().begins_with("Résolution 3D : "))


## Ciel des années 80 : brume rose le jour, violette la nuit, coucher rose qui
## dure, grand soleil rayé seulement quand il est bas.
func test_miami_sky() -> void:
	for key: Array in DayNight.KEYS:
		assert_eq(key.size(), 8, "heure, ciel, horizon, soleil, énergie, ambiance, bande, brume")
	var noon := DayNight._keyframe(12.0)
	var noon_fog: Color = noon[7]
	assert_true(noon_fog.r > noon_fog.g and noon_fog.r > 0.85, "brume rose pâle à midi")
	var night_fog: Color = DayNight._keyframe(23.0)[7]
	assert_true(night_fog.b > night_fog.g and night_fog.b > night_fog.r, "brume violette la nuit")
	var dusk_band: Color = DayNight._keyframe(18.0)[6]
	assert_true(dusk_band.r > 0.9 and dusk_band.b > dusk_band.g, "bande rose magenta au couchant")
	assert_almost(DayNight.sunset_amount(0.9), 0.0, 0.0001, "soleil haut : petit disque")
	assert_almost(DayNight.sunset_amount(0.0), 1.0, 0.0001, "sur l'horizon : grand soleil rayé")
	assert_true(DayNight.sunset_amount(0.2) > DayNight.sunset_amount(0.3), "grossit en descendant")
	var clock := DayNight.clock
	var night := DayNight.night
	var dn: DayNight = add_node(DayNight.new())
	dn.time_scale = 0.0
	dn.set_hour(17.8)
	var sky := dn.environment().sky.sky_material as ShaderMaterial
	assert_true(sky != null, "ciel en shader")
	assert_true(float(sky.get_shader_parameter(&"sunset")) > 0.5, "17 h 48 : soleil couchant")
	assert_eq(dn.environment().fog_light_color, DayNight.overcast(DayNight._keyframe(17.8)[7], 0.0), "brume colorée")
	dn.set_hour(12.0)
	assert_almost(float(sky.get_shader_parameter(&"stars")), 0.0, 0.0001, "pas d'étoiles à midi")
	dn.set_hour(1.0)
	assert_true(float(sky.get_shader_parameter(&"stars")) > 0.5, "étoiles la nuit")
	DayNight.clock = clock
	DayNight.night = night


## HUD néon : étoiles rose et bleu en alternance, police penchée.
func test_neon_hud() -> void:
	assert_eq(WantedHud.star_color(0.0, 0), WantedHud.ON)
	assert_eq(WantedHud.star_color(0.0, 1), WantedHud.ON_ALT, "une étoile sur deux décalée")
	assert_eq(WantedHud.star_color(1.0 / WantedHud.FLASH_RATE + 0.01, 0), WantedHud.ON_ALT, "gyrophare")
	var font := UiStyle.retro_font()
	assert_eq(font, UiStyle.retro_font(), "une seule police")
	assert_almost(font.variation_transform.y.x, UiStyle.SLANT, 0.0001, "penchée")
	assert_true(font.variation_embolden > 0.0, "grasse")
	var hud_script := load("res://scripts/ui/hud.gd") as GDScript
	assert_eq(hud_script.get_script_constant_map()["MONEY_COLOR"], UiStyle.MONEY, "argent vert fluo")
	assert_eq(hud_script.get_script_constant_map()["HEALTH_COLOR"], UiStyle.HEALTH, "vie rose néon")
