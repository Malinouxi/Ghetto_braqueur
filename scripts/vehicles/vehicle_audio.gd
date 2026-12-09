class_name VehicleAudio
extends AudioStreamPlayer3D
## Son du véhicule conduit par l'héroïne : moteur, crissements, grondement sur sol meuble.
##
## La synthèse elle-même est dans EngineSynth ; ce nœud lit l'état du
## véhicule, règle la synthèse et pousse les échantillons vers le moteur
## audio. Le volume passe par le bus « Vehicules » (réglage du menu).

const MIX_RATE := 22050.0
const BUS := &"Vehicules"

## Un seul générateur pour tous les véhicules, jamais libéré. La lecture garde
## un simple pointeur vers son générateur (moteur Godot) et le relit encore pendant
## le fondu d'arrêt, sur le fil audio : libéré avec la voiture, il donnait un débit
## délirant, le mixage tournait sans fin en gardant le verrou audio, et le jeu se
## figeait au premier son créé ensuite (tests bloqués dans la CI pendant le J6).
static var _generator: AudioStreamGenerator

var _vehicle: Vehicle
var _synth: EngineSynth
var _playback: AudioStreamGeneratorPlayback
var _buffer := PackedVector2Array()


static func shared_generator() -> AudioStreamGenerator:
	if _generator == null:
		_generator = AudioStreamGenerator.new()
		_generator.mix_rate = MIX_RATE
		_generator.buffer_length = 0.12
	return _generator


func _ready() -> void:
	_vehicle = get_parent() as Vehicle
	stream = shared_generator()
	bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"
	unit_size = 10.0
	max_distance = 60.0
	volume_db = -4.0
	position = Vector3(0, 0.6, -1.0)
	if _vehicle:
		var d := _vehicle.data
		if _vehicle is Helicopter:
			# Le rotor s'entend de loin.
			_synth = RotorSynth.new(MIX_RATE, d.cylinders, d.idle_rpm, _vehicle.get_instance_id())
			unit_size = 18.0
			max_distance = 140.0
			position = HeliModel.hub(d)
		elif _vehicle is Airplane:
			# Le moteur et l'hélice, à l'avant ; on l'entend de loin.
			_synth = EngineSynth.new(MIX_RATE, d.cylinders, d.idle_rpm, _vehicle.get_instance_id())
			unit_size = 16.0
			max_distance = 120.0
			position = PlaneModel.PROP_HUB
		else:
			_synth = EngineSynth.new(MIX_RATE, d.cylinders, d.idle_rpm, _vehicle.get_instance_id())
		_vehicle.driver_changed.connect(_on_driver_changed)


## Seule la voiture de l'héroïne a un moteur synthétisé (la synthèse coûte
## cher : pas pour toute la circulation).
func _on_driver_changed(new_driver: Node) -> void:
	if new_driver and new_driver.is_in_group(&"player") and is_inside_tree():
		_synth.rpm = _vehicle.rpm
		play()
		_playback = get_stream_playback() as AudioStreamGeneratorPlayback
	else:
		stop()
		_playback = null


func _exit_tree() -> void:
	# Sans ça, le flux de lecture survit à la fermeture du jeu (fuite signalée).
	stop()
	_playback = null


func _process(_delta: float) -> void:
	if _playback == null or _vehicle == null:
		return
	_synth.rpm = lerpf(_synth.rpm, _vehicle.rpm, 0.25)
	_synth.throttle = lerpf(_synth.throttle, _vehicle.input_throttle, 0.15)
	if _synth is RotorSynth:
		(_synth as RotorSynth).spin = (_vehicle as Helicopter).rotor
	_update_tires()
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return
	_synth.render(frames, _buffer)
	_playback.push_buffer(_buffer)


## Crissement sur le dur quand les pneus glissent, grondement sur le meuble
## selon la vitesse.
func _update_tires() -> void:
	var squeal := 0.0
	var loose := 0
	var grounded := 0
	for w in _vehicle.wheels:
		if not w.grounded:
			continue
		grounded += 1
		if Surfaces.is_loose(w.surface):
			loose += 1
		else:
			squeal += clampf((w.slip - Vehicle.SKID_THRESHOLD) * 2.0, 0.0, 1.0)
	var moving := absf(_vehicle.speed) > 2.0
	var squeal_target := squeal / grounded if grounded > 0 and moving else 0.0
	var gravel_target := 0.0
	if grounded > 0:
		gravel_target = float(loose) / grounded * clampf(absf(_vehicle.speed) / 20.0, 0.0, 1.0)
	_synth.squeal = lerpf(_synth.squeal, squeal_target, 0.2)
	_synth.gravel = lerpf(_synth.gravel, gravel_target, 0.1)
