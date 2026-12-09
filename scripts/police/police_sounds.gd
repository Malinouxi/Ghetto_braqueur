class_name PoliceSounds
extends RefCounted
## Signaux sonores de la police, synthétisés (pas de fichier) :
## « etoile » (une étoile de plus : coup de sirène qui monte), « semee » (la
## police a perdu sa trace : deux notes qui descendent), « sirene » (la sirène
## des voitures en poursuite, en boucle), « menottes » (arrestation),
## « alarme » (la sonnerie d'un magasin braqué, en boucle), « alarme_auto »
## (l'alarme d'une sportive volée, en boucle), « rotor » (l'hélicoptère de la
## police, en boucle : J7).

const RATE := 22050

static var _cache := {}


## Tous les sons, synthétisés d'un coup au chargement (PoliceUnits) : la
## sirène seule prend 25 ms, la première poursuite figeait le jeu.
static func prepare() -> void:
	for id: StringName in [&"etoile", &"semee", &"sirene", &"menottes", &"alarme", &"alarme_auto", &"rotor"]:
		get_sound(id)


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
		&"sirene":
			return _wail()
		&"menottes":
			return _notes([392.0, 330.0, 262.0], 0.22)
		&"alarme":
			return _bell()
		&"alarme_auto":
			return _car_alarm()
		&"rotor":
			return _rotor()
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


## Sirène « wail » en boucle : la fréquence monte et descend (deux cycles,
## la boucle retombe juste).
static func _wail() -> AudioStreamWAV:
	var cycle := 1.4
	var n := int(RATE * cycle * 2.0)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 900.0 - 330.0 * cos(TAU * t / cycle)
		phase = fmod(phase + TAU * f / RATE, TAU)
		samples[i] = (sin(phase) * 0.65 + sin(phase * 2.0) * 0.2 + sin(phase * 3.0) * 0.08) * 0.45
	var wav := _wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


## Sonnerie d'alarme en boucle : une cloche frappée vite (18 coups par seconde),
## avec ses partiels un peu faux.
static func _bell() -> AudioStreamWAV:
	var length := 1.0
	var n := int(RATE * length)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var strike := 1.0 / 18.0
	for i in n:
		var t := float(i) / RATE
		var since := fmod(t, strike)
		var env := exp(-since * 22.0) * 0.7 + 0.3
		var tone := sin(TAU * 1180.0 * t) * 0.6 + sin(TAU * 2950.0 * t) * 0.25 + sin(TAU * 4410.0 * t) * 0.1
		samples[i] = tone * env * 0.4
	var wav := _wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


## Alarme de voiture des années 80, en boucle de deux secondes : une seconde
## de bips qui alternent vite entre deux notes, puis trois coups de sirène qui
## montent. Signal presque carré : ça grince, c'est voulu.
static func _car_alarm() -> AudioStreamWAV:
	var length := 2.0
	var n := int(RATE * length)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f: float
		if t < 1.0:
			f = 1500.0 if fmod(t, 0.125) < 0.0625 else 1050.0
		else:
			f = lerpf(650.0, 1600.0, fmod(t - 1.0, 1.0 / 3.0) * 3.0)
		phase = fmod(phase + TAU * f / RATE, TAU)
		var tone := clampf(sin(phase) * 2.5, -1.0, 1.0) * 0.55 + sin(phase * 2.0) * 0.15
		samples[i] = tone * 0.4
	var wav := _wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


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


## L'hélicoptère de la police (J7), en boucle : RotorSynth à plein régime,
## une seconde pile (treize passages de pales, la boucle retombe juste), après
## une demi-seconde de mise en route (filtres établis). Préparé au chargement
## (PoliceUnits) : la synthèse prend quelques dizaines de millisecondes.
static func _rotor() -> AudioStreamWAV:
	var synth := RotorSynth.new(float(RATE), 4, 900.0, 7)
	synth.spin = 1.0
	synth.throttle = 0.4
	var buffer := PackedVector2Array()
	synth.render(int(RATE * 0.5), buffer)
	synth.render(RATE, buffer)
	var samples := PackedFloat32Array()
	samples.resize(RATE)
	for i in RATE:
		samples[i] = buffer[i].x * 0.9
	var wav := _wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = RATE
	return wav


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
