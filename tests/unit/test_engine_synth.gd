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


## Le générateur du son moteur est commun et survit aux voitures : la lecture le
## relit encore pendant son fondu d'arrêt. Libéré avec la voiture, il faisait
## tourner le mixage sans fin en gardant le verrou audio (tests figés dans la CI).
func test_engine_generator_outlives_the_cars() -> void:
	var holder := add_node(Node3D.new())
	var first := VehicleAudio.new()
	var second := VehicleAudio.new()
	holder.add_child(first)
	holder.add_child(second)
	assert_true(first.stream == second.stream, "un seul générateur pour toutes les voitures")
	assert_true(first.stream == VehicleAudio.shared_generator())
	var id := first.stream.get_instance_id()
	for i in 20:
		var audio := VehicleAudio.new()
		holder.add_child(audio)
		audio.play()
		await tree.process_frame
		audio.free()
	first.free()
	second.free()
	await tree.process_frame
	assert_true(is_instance_id_valid(id), "générateur toujours là après les voitures")
	# Le verrou audio se prend encore : le mixage ne tourne pas en rond.
	var wav := AudioStreamWAV.new()
	wav.data = PackedByteArray([0, 0, 0, 0])
	assert_eq(wav.data.size(), 4)
