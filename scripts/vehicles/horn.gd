class_name Horn
extends RefCounted
## Klaxon : un son à deux tons (sol et si, un peu nasillard, très années 80)
## synthétisé une seule fois, joué par un lecteur 3D posé sur la voiture.

const RATE := 22050
const LENGTH := 0.45

static var _stream: AudioStreamWAV


static func stream() -> AudioStreamWAV:
	if _stream == null:
		var count := int(RATE * LENGTH)
		var bytes := PackedByteArray()
		bytes.resize(count * 2)
		for i in count:
			var t := float(i) / RATE
			var envelope := clampf(t / 0.02, 0.0, 1.0) * clampf((LENGTH - t) / 0.06, 0.0, 1.0)
			var v := (_buzz(t * 392.0) + _buzz(t * 494.0)) * 0.3 * envelope
			bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
		_stream = AudioStreamWAV.new()
		_stream.format = AudioStreamWAV.FORMAT_16_BITS
		_stream.mix_rate = RATE
		_stream.stereo = false
		_stream.data = bytes
	return _stream


## Onde presque carrée (plus douce qu'un vrai carré).
static func _buzz(cycles: float) -> float:
	return tanh(sin(TAU * cycles) * 3.0)


static func play(vehicle: Node3D) -> void:
	var player := vehicle.get_node_or_null(^"Klaxon") as AudioStreamPlayer3D
	if player == null:
		player = AudioStreamPlayer3D.new()
		player.name = "Klaxon"
		player.stream = stream()
		player.bus = VehicleAudio.BUS if AudioServer.get_bus_index(VehicleAudio.BUS) >= 0 else &"Master"
		player.unit_size = 12.0
		player.max_distance = 90.0
		player.position = Vector3(0.0, 0.8, -1.5)
		# Chaque voiture a sa note.
		player.pitch_scale = 0.85 + float(vehicle.get_instance_id() % 7) * 0.05
		vehicle.add_child(player)
	player.play()
