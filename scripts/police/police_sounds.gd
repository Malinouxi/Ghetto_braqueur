class_name PoliceSounds
extends RefCounted
## Signaux sonores de la police, synthétisés (pas de fichier) :
## « etoile » (une étoile de plus : coup de sirène qui monte), « semee » (la
## police a perdu sa trace : deux notes qui descendent).

const RATE := 22050

static var _cache := {}


static func get_sound(id: StringName) -> AudioStreamWAV:
	if not _cache.has(id):
		_cache[id] = _make(id)
	return _cache[id]


static func _make(id: StringName) -> AudioStreamWAV:
	match id:
		&"etoile":
			return _whoop()
		&"semee":
			return _notes([784.0, 523.0], 0.16)
	return _notes([440.0], 0.1)


## Coup de sirène : glissando 600 → 1300 Hz, un peu rauque.
static func _whoop() -> AudioStreamWAV:
	var length := 0.55
	var n := int(RATE * length)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(600.0, 1300.0, smoothstep(0.0, length * 0.8, t))
		phase += TAU * f / RATE
		var tone := sin(phase) * 0.7 + sin(phase * 2.0) * 0.2 + signf(sin(phase)) * 0.12
		var env := smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(length * 0.7, length, t))
		samples[i] = tone * env * 0.5
	return _wav(samples)


static func _notes(freqs: Array, note: float) -> AudioStreamWAV:
	var n := int(RATE * note) * freqs.size()
	var samples := PackedFloat32Array()
	samples.resize(n)
	var per := int(RATE * note)
	for i in n:
		var k := i / per
		var t := float(i - k * per) / RATE
		var f: float = freqs[k]
		var env := smoothstep(0.0, 0.01, t) * exp(-t * 9.0)
		samples[i] = (sin(TAU * f * t) * 0.8 + sin(TAU * f * 2.0 * t) * 0.15) * env * 0.5
	return _wav(samples)


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
