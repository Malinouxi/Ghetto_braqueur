class_name VehicleAudio
extends AudioStreamPlayer3D
## Son du moteur et des pneus, synthétisé en temps réel (aucun fichier audio).
##
## Moteur : fréquence d'allumage = tr/min ÷ 60 × cylindres ÷ 2, avec quelques
## harmoniques, une sous-harmonique (le « glouglou » des V8) et du bruit filtré
## qui s'éclaircit à l'accélération. Pneus : bruit + sifflement quand ça glisse.

const MIX_RATE := 22050.0

var _vehicle: Vehicle
var _playback: AudioStreamGeneratorPlayback
var _buffer := PackedVector2Array()
var _rng := RandomNumberGenerator.new()
var _phase := 0.0
var _squeal_phase := 0.0
var _lowpass := 0.0
var _noise_lowpass := 0.0
var _rpm := 0.0
var _throttle := 0.0
var _skid := 0.0


func _ready() -> void:
	_vehicle = get_parent() as Vehicle
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = 0.12
	stream = generator
	unit_size = 14.0
	max_distance = 80.0
	volume_db = -3.0
	position = Vector3(0, 0.6, -1.0)
	if _vehicle:
		_vehicle.driver_changed.connect(_on_driver_changed)


func _on_driver_changed(new_driver: Node) -> void:
	if new_driver and is_inside_tree():
		play()
		_playback = get_stream_playback() as AudioStreamGeneratorPlayback
	else:
		stop()
		_playback = null


func _process(_delta: float) -> void:
	if _playback == null or _vehicle == null:
		return
	_rpm = lerpf(_rpm if _rpm > 0.0 else _vehicle.rpm, _vehicle.rpm, 0.25)
	_throttle = lerpf(_throttle, _vehicle.input_throttle, 0.2)
	var skid_target := _vehicle.skid_amount if _vehicle.grounded_wheels > 0 and absf(_vehicle.speed) > 2.0 else 0.0
	_skid = lerpf(_skid, skid_target, 0.2)

	var frames := _playback.get_frames_available()
	if frames <= 0:
		return
	var firing_hz := _rpm / 60.0 * _vehicle.data.cylinders * 0.5
	var step := TAU * firing_hz / MIX_RATE
	var brightness := lerpf(0.08, 0.35, _throttle)
	var engine_gain := 0.22 + 0.25 * _throttle
	var noise_amount := 0.15 + 0.25 * _throttle
	var skid_gain := clampf((_skid - 0.2) * 1.5, 0.0, 0.6)
	var squeal_step := TAU * 950.0 / MIX_RATE

	_buffer.resize(frames)
	for i in frames:
		_phase = fmod(_phase + step, TAU * 2.0)
		var saw := fmod(_phase, TAU) / TAU - 0.5
		var tone := sin(_phase) * 0.5 + sin(_phase * 2.0) * 0.25 + sin(_phase * 0.5) * 0.3 + saw * 0.4
		var noise := _rng.randf() * 2.0 - 1.0
		_lowpass += (tone + noise * noise_amount - _lowpass) * brightness
		var sample := _lowpass * engine_gain
		if skid_gain > 0.0:
			_noise_lowpass += (noise - _noise_lowpass) * 0.5
			_squeal_phase = fmod(_squeal_phase + squeal_step, TAU)
			sample += (_noise_lowpass * 0.6 + sin(_squeal_phase) * 0.4) * skid_gain
		sample = clampf(sample, -1.0, 1.0)
		_buffer[i] = Vector2(sample, sample)
	_playback.push_buffer(_buffer)
