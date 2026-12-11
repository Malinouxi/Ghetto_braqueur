extends TestSuite
## Son du moteur : il doit rester doux (le premier essai était « énervant »).
##
## « Brillance » = RMS de la dérivée ÷ RMS du signal : plus c'est haut, plus il
## y a d'aigus. L'ancien son mesurait 0,25 à 0,32 à fond et 0,56 en crissement.

const SettingsScript := preload("res://scripts/core/settings.gd")
const RATE := 22050.0
## Cylindres, ralenti, zone rouge des 4 voitures du jeu.
const ENGINES := {
	"Sedanita": [4, 850.0, 6200.0],
	"Grosso": [8, 650.0, 4800.0],
	"Vendetta": [12, 1000.0, 7500.0],
	"Mulo": [6, 750.0, 5000.0],
}


func _render(cylinders: int, idle: float, rpm: float, throttle: float,
		squeal := 0.0, gravel := 0.0) -> PackedFloat32Array:
	var synth := EngineSynth.new(RATE, cylinders, idle, 7)
	synth.rpm = rpm
	synth.throttle = throttle
	synth.squeal = squeal
	synth.gravel = gravel
	var buffer := PackedVector2Array()
	var out := PackedFloat32Array()
	for i in 24:
		synth.render(512, buffer)
		if i >= 4:  # on laisse les filtres se stabiliser
			for v in buffer:
				out.append(v.x)
	return out


static func _rms(x: PackedFloat32Array) -> float:
	var sum := 0.0
	for v in x:
		sum += v * v
	return sqrt(sum / x.size())


static func _brightness(x: PackedFloat32Array) -> float:
	var sum := 0.0
	for i in range(1, x.size()):
		sum += (x[i] - x[i - 1]) ** 2
	return sqrt(sum / (x.size() - 1)) / maxf(_rms(x), 1e-6)


func test_output_is_finite_and_never_clips() -> void:
	for name: String in ENGINES:
		var e: Array = ENGINES[name]
		var x := _render(e[0], e[1], e[2], 1.0, 1.0, 1.0)
		var peak := 0.0
		for v in x:
			assert_true(is_finite(v), "%s : échantillon invalide" % name)
			peak = maxf(peak, absf(v))
		assert_between(peak, 0.01, 0.99, "%s : crête" % name)


func test_full_throttle_stays_mellow() -> void:
	for name: String in ENGINES:
		var e: Array = ENGINES[name]
		var b := _brightness(_render(e[0], e[1], e[2] * 0.95, 1.0))
		print("      %s à fond : brillance %.3f (ancien son : 0,25 à 0,32)" % [name, b])
		assert_true(b < 0.2, "%s trop aigu à fond (%.3f)" % [name, b])


func test_throttle_brightens_the_sound() -> void:
	var idle := _brightness(_render(4, 850.0, 3000.0, 0.0))
	var full := _brightness(_render(4, 850.0, 3000.0, 1.0))
	assert_true(full > idle * 1.2, "l'accélérateur doit ouvrir le son (%.3f → %.3f)" % [idle, full])


func test_tire_squeal_is_not_shrill() -> void:
	var b := _brightness(_render(4, 850.0, 3000.0, 0.5, 1.0))
	assert_true(b < 0.25, "crissement trop strident (%.3f)" % b)


func test_pitch_is_compressed_at_high_rpm() -> void:
	var synth := EngineSynth.new(RATE, 12, 1000.0)
	synth.rpm = 7500.0
	var real_hz := 7500.0 / 60.0 * 6.0
	assert_true(synth.firing_hz() < real_hz * 0.7, "la V12 ne doit pas siffler (%.0f Hz)" % synth.firing_hz())
	synth.rpm = 1000.0
	assert_almost(synth.firing_hz(), 100.0, 0.01)


func test_vehicle_volume_bus() -> void:
	var bus := &"TestBusVolume"
	SettingsScript.set_bus_volume(bus, 0.5)
	var index := AudioServer.get_bus_index(bus)
	assert_true(index >= 0, "bus créé")
	assert_almost(AudioServer.get_bus_volume_db(index), linear_to_db(0.5), 0.01)
	assert_false(AudioServer.is_bus_mute(index))
	SettingsScript.set_bus_volume(bus, 0.0)
	assert_true(AudioServer.is_bus_mute(index), "0 = coupé")
	AudioServer.remove_bus(index)
	assert_eq(SettingsScript.volume_label(0.0), "coupé")
	assert_eq(SettingsScript.volume_label(0.75), "75 %")


## v1.0.5 : plus de générateur (le fil audio du téléphone plantait en le
## lisant) : des boucles enregistrées, jouées plus ou moins aiguës.
func test_engine_loops() -> void:
	var data := load("res://data/vehicles/sedanita.tres") as VehicleData
	var loops := EngineLoops.loops_for(data)
	for id: StringName in [&"ralenti", &"charge"]:
		var wav: AudioStreamWAV = loops[id]
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, String(id))
		assert_eq(wav.loop_end, int(EngineLoops.RATE * EngineLoops.LENGTH), "boucle entière")
		assert_eq(wav.data.size(), (wav.loop_end + SoundKit.LOOP_PAD) * 2, "marge après la boucle")
		assert_true(_level(wav) > 0.02, "on l'entend")
	assert_true(EngineLoops.loops_for(data) == loops, "calculées une fois")
	assert_true(_level(EngineLoops.tire(&"crissement")) > 0.01)
	assert_true(_level(EngineLoops.tire(&"gravier")) > 0.01)
	var heli := VehicleCatalog.aircraft("colibri")
	assert_true(EngineLoops.loops_for(heli).has(&"rotor"), "hélicoptère : le rotor")
	assert_almost(EngineLoops.pitch_ratio(data, data.idle_rpm), 1.0)
	assert_true(EngineLoops.pitch_ratio(data, data.redline_rpm) > 2.0, "plus aigu dans les tours")
	# Plus aucun générateur dans le jeu.
	for path in ["res://scripts/vehicles/vehicle_audio.gd", "res://scripts/vehicles/engine_loops.gd"]:
		assert_false(FileAccess.get_file_as_string(path).contains("AudioStreamGenerator.new"), path)


func test_engine_sound_follows_the_driver() -> void:
	var data := load("res://data/vehicles/sedanita.tres") as VehicleData
	var car := VehicleCatalog.instantiate(data)
	add_node(car)
	var audio: VehicleAudio = null
	for c in car.get_children():
		if c is VehicleAudio:
			audio = c
	assert_true(audio != null, "chaque véhicule a son lecteur")
	assert_false(audio.is_processing(), "personne au volant : rien")
	audio.start()
	assert_true(audio.playing, "le ralenti")
	assert_true(audio.stream is AudioStreamWAV, "une boucle, pas un générateur")
	car.rpm = data.idle_rpm
	for i in 30:
		audio._process(0.016)
	var idle_pitch := audio.pitch_scale
	var idle_db := audio.volume_db
	car.rpm = data.redline_rpm * 0.9
	car.input_throttle = 1.0
	for i in 60:
		audio._process(0.016)
	assert_true(audio.pitch_scale > idle_pitch * 1.8, "monte dans les tours")
	var load_layer := audio.get_node(^"Charge") as AudioStreamPlayer3D
	assert_true(load_layer.volume_db > audio.volume_db, "pied au plancher : la boucle en charge")
	assert_true(audio.volume_db < idle_db, "le ralenti s'efface")
	audio.stop_all()
	assert_false(audio.playing or load_layer.playing, "elle descend : silence")


func _level(wav: AudioStreamWAV) -> float:
	var top := 0
	for i in range(0, wav.data.size(), 2):
		top = maxi(top, absi(wav.data.decode_s16(i)))
	return top / 32767.0
