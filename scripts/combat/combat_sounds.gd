class_name CombatSounds
extends RefCounted
## Bruits de combat synthétisés (pas de fichier) : détonations selon l'arme,
## coup de poing, coup de batte, cliquetis du chargeur vide, rechargement.

const RATE := 22050

static var _cache := {}


## Son `id` (WeaponData.sound, ou &"vide", &"recharge", &"coup_dans_le_vide").
static func get_sound(id: StringName) -> AudioStreamWAV:
	if not _cache.has(id):
		_cache[id] = _make(id)
	return _cache[id]


static func _make(id: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	match id:
		&"pistolet":
			return _shot(rng, 0.32, 9.0, 180.0, 0.9)
		&"pm":
			return _shot(rng, 0.16, 16.0, 220.0, 0.75)
		&"pompe":
			return _shot(rng, 0.55, 5.5, 95.0, 1.0)
		&"poing":
			return _thud(rng, 0.14, 120.0, 30.0, 0.8)
		&"batte":
			return _thud(rng, 0.2, 210.0, 18.0, 0.95)
		&"coup_dans_le_vide":
			return _whoosh(rng)
		&"vide":
			return _click(rng, 0.05, 3200.0)
		&"recharge":
			return _reload(rng)
	return _click(rng, 0.05, 1500.0)


## Détonation : craquement de bruit blanc qui s'éteint, plus une basse sourde.
static func _shot(rng: RandomNumberGenerator, length: float, decay: float, bass: float, gain: float) -> AudioStreamWAV:
	var n := int(RATE * length)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		# Bruit filtré (plus grave en fin de son) : l'écho dans la rue.
		low = lerpf(low, noise, clampf(0.9 - t * 2.0, 0.08, 0.9))
		var crack := noise * exp(-t * decay * 3.0)
		var body := low * exp(-t * decay)
		var thump := sin(TAU * bass * t * (1.0 - t)) * exp(-t * decay * 1.5)
		samples[i] = (crack * 0.6 + body * 0.8 + thump * 0.7) * gain
	return _wav(samples)


## Choc mat (poing, batte).
static func _thud(rng: RandomNumberGenerator, length: float, freq: float, decay: float, gain: float) -> AudioStreamWAV:
	var n := int(RATE * length)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.25)
		var tone := sin(TAU * freq * t * (1.0 - t * 2.0))
		samples[i] = (tone * 0.8 + low * 0.9) * exp(-t * decay) * gain
	return _wav(samples)


## Coup dans le vide : souffle bref.
static func _whoosh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(RATE * 0.22)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.12)
		samples[i] = low * sin(PI * t / 0.22) * 0.5
	return _wav(samples)


## Petit déclic métallique.
static func _click(rng: RandomNumberGenerator, length: float, freq: float) -> AudioStreamWAV:
	var n := int(RATE * length)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / RATE
		samples[i] = (sin(TAU * freq * t) * 0.6 + rng.randf_range(-0.4, 0.4)) * exp(-t * 90.0)
	return _wav(samples)


## Chargeur qui sort, chargeur qui rentre.
static func _reload(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(RATE * 0.45)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for start: float in [0.0, 0.3]:
			if t >= start:
				var u := t - start
				v += (sin(TAU * 2400.0 * u) * 0.5 + rng.randf_range(-0.5, 0.5)) * exp(-u * 70.0)
		samples[i] = v * 0.7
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
