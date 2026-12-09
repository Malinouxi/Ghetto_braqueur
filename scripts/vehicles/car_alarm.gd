class_name CarAlarm
extends Node3D
## Alarme d'une sportive (VehicleData.alarm) volée sur sa place de parking
## (ParkedCars) : elle hurle et fait clignoter ses feux un moment. Les passants
## l'entendent sans rien voir (délit « vol_voiture », voir Police.HEARD) ; la
## sécurité privée des Hauts aussi (SiteGuards).

const DURATION := 14.0
## Demi-période du clignotement des feux (s).
const BLINK := 0.3

var vehicle: Vehicle
var time_left := DURATION
var _blink := 0.0
var _sound: AudioStreamPlayer3D


## Déclenche l'alarme de `target`, volée par `by`.
static func ring(target: Vehicle, by: Node) -> CarAlarm:
	var alarm := CarAlarm.new()
	alarm.name = "Alarme"
	alarm.vehicle = target
	target.add_child(alarm)
	EventBus.crime_committed.emit(&"vol_voiture", target.global_position, 1, by)
	return alarm


func _ready() -> void:
	_sound = AudioStreamPlayer3D.new()
	_sound.name = "Sirene"
	_sound.stream = PoliceSounds.get_sound(&"alarme_auto")
	_sound.unit_size = 12.0
	_sound.max_distance = 150.0
	_sound.volume_db = -3.0
	_sound.position = Vector3(0.0, 0.8, 0.0)
	add_child(_sound)
	_sound.play()


func _process(delta: float) -> void:
	time_left -= delta
	_blink -= delta
	if _blink <= 0.0:
		_blink = BLINK
		vehicle.flashing = not vehicle.flashing
		vehicle.refresh_lights()
	if time_left <= 0.0:
		stop()


func ringing() -> bool:
	return time_left > 0.0


func stop() -> void:
	time_left = 0.0
	if is_instance_valid(vehicle):
		vehicle.flashing = false
		vehicle.refresh_lights()
	_sound.stop()
	queue_free()
