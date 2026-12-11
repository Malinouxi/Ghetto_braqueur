extends TestSuite
## Météo (J6) : averses, brouillard du matin, routes mouillées et leurs effets.

const SEDAN := "res://data/vehicles/sedanita.tres"


func cleanup() -> void:
	super.cleanup()
	Weather.reset()


## Un jour de pluie et un jour de brouillard parmi les 300 premiers.
static func _find_day(rainy: bool, foggy: bool, late := false) -> int:
	for day in range(2, 400):
		var f := Weather.forecast(day)
		var span: Array = f["rain"]
		if rainy != not span.is_empty() or foggy != (float(f["fog"]) > 0.0):
			continue
		if late and (span.is_empty() or float(span[1]) <= 24.5):
			continue
		return day
	return -1


func test_first_day_is_always_fair() -> void:
	var f := Weather.forecast(1)
	assert_true((f["rain"] as Array).is_empty(), "pas d'averse le premier jour")
	assert_eq(float(f["fog"]), 0.0, "pas de brouillard le premier jour")
	for h in 24:
		assert_eq(Weather.rain_at(1, h), 0.0)
		assert_eq(Weather.fog_at(1, h), 0.0)


func test_about_one_day_in_three() -> void:
	var rainy := 0
	var foggy := 0
	var days := 300
	for day in range(2, days + 2):
		var f := Weather.forecast(day)
		var span: Array = f["rain"]
		if not span.is_empty():
			rainy += 1
			var hours := float(span[1]) - float(span[0])
			assert_between(hours, Weather.RAIN_HOURS.x, Weather.RAIN_HOURS.y, "durée d'une averse")
			assert_between(float(f["strength"]), 0.7, 1.0)
		if float(f["fog"]) > 0.0:
			foggy += 1
	print("      %d jours de pluie et %d matins de brouillard sur %d" % [rainy, foggy, days])
	assert_between(float(rainy) / days, 0.26, 0.41, "environ un jour sur trois")
	assert_between(float(foggy) / days, 0.22, 0.38, "brouillard un matin sur trois environ")
	# Même jour, même météo (rien n'est tiré au moment de jouer).
	var before := Weather.forecast(17).duplicate(true)
	Weather._forecasts.clear()
	assert_eq(Weather.forecast(17), before)


func test_shower_and_drying_roads() -> void:
	var day := _find_day(true, false)
	assert_true(day > 0, "un jour de pluie")
	var f := Weather.forecast(day)
	var start := float(f["rain"][0])
	var end := float(f["rain"][1])
	var mid := (start + end) * 0.5
	assert_eq(Weather.rain_at(day, start - 0.5), 0.0, "pas encore")
	assert_almost(Weather.rain_at(day, mid), float(f["strength"]), 0.001, "en plein dedans")
	assert_between(Weather.rain_at(day, start + Weather.RAIN_RAMP * 0.5), 0.01, float(f["strength"]) - 0.01, "ça commence")
	assert_eq(Weather.wet_at(day, start - 0.1), 0.0, "routes sèches avant")
	assert_almost(Weather.wet_at(day, start + Weather.WET_HOURS + 0.05), 1.0, 0.001, "trempées vite")
	assert_almost(Weather.wet_at(day, end + Weather.DRY_HOURS * 0.5), 0.5, 0.01, "elles sèchent")
	assert_eq(Weather.wet_at(day, end + Weather.DRY_HOURS + 0.1), 0.0, "sèches après")


func test_evening_shower_goes_on_after_midnight() -> void:
	var day := _find_day(true, false, true)
	assert_true(day > 0, "une averse du soir qui passe minuit")
	var end := float(Weather.forecast(day)["rain"][1]) - 24.0
	assert_true(Weather.rain_at(day + 1, end * 0.5) > 0.0, "il pleut encore le lendemain à %.1f h" % (end * 0.5))
	assert_true(Weather.wet_at(day + 1, end + 0.5) > 0.0, "routes encore mouillées")


func test_morning_fog_lifts() -> void:
	var day := _find_day(false, true)
	assert_true(day > 0, "un matin de brouillard")
	var thick := float(Weather.forecast(day)["fog"])
	assert_eq(Weather.fog_at(day, 2.0), 0.0, "pas en pleine nuit")
	assert_almost(Weather.fog_at(day, 6.0), thick, 0.001, "épais à l'aube")
	assert_eq(Weather.fog_at(day, 10.5), 0.0, "levé avant 10 h 30")
	assert_eq(Weather.rain_at(day, 12.0), 0.0)


func test_effects_scale_with_the_weather() -> void:
	assert_eq(Weather.sight(), 1.0, "beau temps : vue normale")
	assert_eq(Weather.caution(), 1.0)
	assert_eq(Weather.hurry(), 1.0)
	assert_false(Weather.gloomy())
	Weather.rain = 1.0
	Weather.wet = 1.0
	assert_almost(Weather.sight(), Weather.RAIN_SIGHT, 0.001, "la pluie gêne la vue")
	assert_true(Weather.caution() < 0.85, "on lève le pied")
	assert_true(Weather.hurry() > 1.3, "on presse le pas")
	assert_true(Weather.gloomy(), "phares allumés")
	Weather.rain = 0.0
	Weather.fog = 1.0
	assert_almost(Weather.sight(), Weather.FOG_SIGHT, 0.001, "le brouillard encore plus")
	# Grip : l'asphalte mouillé glisse, le sable non.
	var dry := Surfaces.grip(Surfaces.Type.ASPHALT, Surfaces.Tire.ROAD, 0.0)
	var wet := Surfaces.grip(Surfaces.Type.ASPHALT, Surfaces.Tire.ROAD, 1.0)
	assert_true(wet < dry * 0.75, "asphalte mouillé")
	assert_eq(Surfaces.grip(Surfaces.Type.SAND, Surfaces.Tire.ROAD, 1.0),
			Surfaces.grip(Surfaces.Type.SAND, Surfaces.Tire.ROAD, 0.0), "le sable s'en moque")


func test_rain_empties_the_beach_and_the_benches() -> void:
	assert_eq(Pedestrians.rain_factor(&"banc"), 1.0, "beau temps : bancs normaux")
	Weather.rain = 1.0
	for kind: StringName in Pedestrians.RAIN_SHY_POINTS:
		assert_eq(Pedestrians.rain_factor(kind), 0.0, "personne : %s" % kind)
	assert_eq(Pedestrians.rain_factor(&"arret_bus"), 1.0, "on attend toujours le bus")
	assert_eq(Pedestrians.rain_factor(&"cabine"), 1.0)


func test_weather_node_follows_the_debug_menu() -> void:
	var day := GameState.day
	GameState.day = 1
	var weather := Weather.new()
	add_node(weather)
	assert_eq(Weather.rain, 0.0, "premier jour : beau")
	weather.force(Weather.Mode.RAIN, true)
	assert_eq(Weather.rain, 1.0, "pluie forcée")
	assert_eq(Weather.wet, 1.0, "routes trempées tout de suite")
	assert_true(Weather.describe(1, 12.0).begins_with("pluie"), Weather.describe(1, 12.0))
	weather.force(Weather.Mode.DRY)
	await physics_frames(30)
	assert_true(Weather.rain < 1.0, "la pluie s'arrête doucement")
	assert_true(Weather.wet > 0.9, "les routes sèchent lentement")
	weather.next_mode()
	assert_eq(Weather.mode, Weather.Mode.AUTO, "le menu fait le tour des modes")
	weather.force(Weather.Mode.FOG, true)
	assert_eq(Weather.fog, 1.0, "brouillard forcé")
	weather.free()
	assert_eq(Weather.fog, 0.0, "tout revient au beau temps")
	assert_eq(Weather.mode, Weather.Mode.AUTO)
	GameState.day = day


func test_rain_sound_loops() -> void:
	var wav := Weather.rain_sound()
	assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(wav.loop_end, int(Weather.SOUND_RATE * Weather.SOUND_SECONDS))
	assert_eq(wav.data.size(), (wav.loop_end + SoundKit.LOOP_PAD) * 2, "marge après la boucle")
	assert_true(Weather.rain_sound() == wav, "fabriqué une seule fois")


func test_wet_road_lengthens_braking() -> void:
	var dry: float = await _braking_distance()
	cleanup()
	Weather.wet = 1.0
	var wet: float = await _braking_distance()
	print("      Sedanita, de 90 à 0 km/h : %.0f m au sec, %.0f m sous la pluie" % [dry, wet])
	assert_true(wet > dry * 1.15, "on freine plus long sur route mouillée")


func _braking_distance() -> float:
	var body := StaticBody3D.new()
	body.set_meta(Surfaces.META_KEY, Surfaces.Type.ASPHALT)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 2, 4000)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_node(body)
	var v := Vehicle.create(load(SEDAN))
	v.position = Vector3(0, 0.3, 0)
	add_node(v)
	await physics_frames(30)
	v.input_handbrake = false
	v.input_throttle = 1.0
	for i in 900:
		await tree.physics_frame
		if v.get_speed_kmh() >= 90.0:
			break
	var start := v.global_position
	v.input_throttle = 0.0
	v.input_brake = 1.0
	for i in 400:
		await tree.physics_frame
		if absf(v.speed) < 0.3:
			break
	return start.distance_to(v.global_position)


var _toasts: Array[String] = []


func _on_toast(text: String) -> void:
	_toasts.append(text)


func test_shower_is_announced() -> void:
	var day := GameState.day
	GameState.day = 1
	_toasts.clear()
	EventBus.toast_requested.connect(_on_toast)
	var weather := Weather.new()
	add_node(weather)
	weather.force(Weather.Mode.RAIN, true)
	assert_true(_toasts.is_empty(), "pas de message quand on saute directement à la pluie")
	weather.force(Weather.Mode.DRY, true)
	weather.force(Weather.Mode.RAIN)
	await physics_frames(40)
	assert_eq(_toasts.size(), 1, "un message quand l'averse arrive")
	if not _toasts.is_empty():
		assert_true(Weather.RAIN_LINES.has(_toasts[0]))
	EventBus.toast_requested.disconnect(_on_toast)
	GameState.day = day
