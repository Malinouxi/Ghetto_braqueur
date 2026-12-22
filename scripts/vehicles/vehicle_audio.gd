class_name VehicleAudio
extends AudioStreamPlayer3D
## Son du véhicule conduit par l'héroïne : moteur, crissements, grondement sur sol meuble.
##
## Depuis la v1.0.5, des boucles enregistrées une fois par moteur
## (EngineLoops) : ce nœud joue la boucle du ralenti, un enfant celle « en
## charge », en fondu selon les gaz, plus ou moins aiguës selon le régime ;
## deux enfants pour les pneus (crissement sur le dur, gravier sur le meuble).
## L'hélicoptère : la boucle du rotor, qui monte avec son régime. Plus de
## générateur (le fil audio du téléphone plantait en le lisant). Le volume
## passe par le bus « Vehicules » (réglage du menu).

const BUS := &"Vehicules"
const BASE_DB := -4.0
## En dessous, une couche est muette (dB).
const QUIET_DB := -50.0

## Régime, gaz, crissement et gravier lissés (ce qu'on entend).
var rpm := 0.0
var throttle := 0.0
var squeal := 0.0
var gravel := 0.0

var _vehicle: Vehicle
var _loops: Dictionary = {}
var _load: AudioStreamPlayer3D
var _squeal: AudioStreamPlayer3D
var _gravel: AudioStreamPlayer3D


func _ready() -> void:
	_vehicle = get_parent() as Vehicle
	bus = _bus()
	unit_size = 10.0
	max_distance = 60.0
	volume_db = BASE_DB
	position = Vector3(0, 0.6, -1.0)
	set_process(false)
	if _vehicle:
		if _vehicle is Helicopter:
			# Le rotor s'entend de loin.
			unit_size = 18.0
			max_distance = 140.0
			position = HeliModel.hub(_vehicle.data)
		elif _vehicle is Airplane:
			# Le moteur et l'hélice, à l'avant ; on l'entend de loin.
			unit_size = 16.0
			max_distance = 120.0
			position = PlaneModel.engine_position(_vehicle.data)
		_vehicle.driver_changed.connect(_on_driver_changed)


static func _bus() -> StringName:
	return BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"


## Seule la voiture de l'héroïne a un son de moteur (pas toute la circulation).
func _on_driver_changed(new_driver: Node) -> void:
	if new_driver and new_driver.is_in_group(&"player") and is_inside_tree():
		start()
	else:
		stop_all()


## Le moteur démarre (l'héroïne au volant).
func start() -> void:
	if _vehicle == null:
		return
	_loops = EngineLoops.loops_for(_vehicle.data)
	rpm = _vehicle.rpm
	throttle = 0.0
	if _loops.has(&"rotor"):
		_play(self, _loops[&"rotor"])
	else:
		_play(self, _loops[&"ralenti"])
		_load = _layer(_load, "Charge", _loops[&"charge"])
		_squeal = _layer(_squeal, "Crissement", EngineLoops.tire(&"crissement"))
		_gravel = _layer(_gravel, "Gravier", EngineLoops.tire(&"gravier"))
	_mix()
	set_process(true)


## Tout se tait (elle descend, ou la voiture s'en va).
func stop_all() -> void:
	set_process(false)
	stop()
	for layer in [_load, _squeal, _gravel]:
		if is_instance_valid(layer):
			(layer as AudioStreamPlayer3D).stop()


## Une couche de plus, sur le même point que le moteur.
func _layer(existing: AudioStreamPlayer3D, layer_name: String, loop: AudioStreamWAV) -> AudioStreamPlayer3D:
	var layer := existing
	if not is_instance_valid(layer):
		layer = AudioStreamPlayer3D.new()
		layer.name = layer_name
		layer.bus = bus
		layer.unit_size = unit_size
		layer.max_distance = max_distance
		add_child(layer)
	layer.volume_db = QUIET_DB
	_play(layer, loop)
	return layer


## Lance une boucle d'un endroit au hasard (arrêtée avant de changer de son).
static func _play(player: AudioStreamPlayer3D, loop: AudioStreamWAV) -> void:
	player.stop()
	player.stream = loop
	player.play(randf() * loop.get_length())


func _process(_delta: float) -> void:
	if _vehicle == null:
		return
	rpm = lerpf(rpm, _vehicle.rpm, 0.25)
	throttle = lerpf(throttle, clampf(_vehicle.input_throttle, 0.0, 1.0), 0.15)
	_update_tires()
	_mix()


## Hauteur et volume de chaque couche.
func _mix() -> void:
	if _loops.has(&"rotor"):
		var spin := clampf((_vehicle as Helicopter).rotor if _vehicle is Helicopter else 1.0, 0.0, 1.0)
		pitch_scale = lerpf(0.35, 1.0, spin) * lerpf(0.97, 1.03, throttle)
		volume_db = BASE_DB + linear_to_db(maxf(spin * spin, 0.003))
		return
	var data := _vehicle.data
	var ratio := EngineLoops.pitch_ratio(data, rpm)
	var load_ratio := ratio / pow(EngineLoops.LOAD_RPM, EngineSynth.PITCH_CURVE)
	pitch_scale = clampf(ratio, 0.25, 4.0)
	_load.pitch_scale = clampf(load_ratio, 0.25, 4.0)
	# Pied au plancher ou haut dans les tours : la boucle « en charge ».
	var span := maxf(data.redline_rpm - data.idle_rpm, 1.0)
	var w := clampf(throttle * 0.7 + (rpm - data.idle_rpm) / span * 0.5, 0.0, 1.0)
	volume_db = BASE_DB + linear_to_db(maxf(1.0 - w, 0.003))
	_load.volume_db = BASE_DB + linear_to_db(maxf(w, 0.003))
	_squeal.volume_db = BASE_DB + linear_to_db(maxf(squeal * 0.16, 0.003))
	_gravel.volume_db = BASE_DB + linear_to_db(maxf(gravel * 0.5, 0.003))


## Crissement sur le dur quand les pneus glissent, grondement sur le meuble
## selon la vitesse.
func _update_tires() -> void:
	var squeal_sum := 0.0
	var loose := 0
	var grounded := 0
	for w in _vehicle.wheels:
		if not w.grounded:
			continue
		grounded += 1
		if Surfaces.is_loose(w.surface):
			loose += 1
		else:
			squeal_sum += clampf((w.slip - Vehicle.SKID_THRESHOLD) * 2.0, 0.0, 1.0)
	var moving := absf(_vehicle.speed) > 2.0
	var squeal_target := squeal_sum / grounded if grounded > 0 and moving else 0.0
	var gravel_target := 0.0
	if grounded > 0:
		gravel_target = float(loose) / grounded * clampf(absf(_vehicle.speed) / 20.0, 0.0, 1.0)
	squeal = lerpf(squeal, squeal_target, 0.2)
	gravel = lerpf(gravel, gravel_target, 0.1)


func _exit_tree() -> void:
	stop_all()
