class_name CombatSounds
extends RefCounted
## Bruits de combat synthétisés (pas de fichier) : détonations selon l'arme,
## coup de poing, coup de batte, cliquetis du chargeur vide, rechargement ;
## et la casse : verre brisé, tôle froissée, jet d'eau (en boucle).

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
		&"silencieux":
			return _thud(rng, 0.09, 340.0, 60.0, 0.5)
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
		&"verre":
			return _glass(rng)
		&"tole":
			return _crunch(rng)
		&"bois":
			return _splinter(rng, 0.35, 5)
		&"craquement":
			return _splinter(rng, 1.3, 26)
		&"chute_arbre":
			return _shot(rng, 1.1, 5.0, 48.0, 0.8)
		&"jet_eau":
			return _water(rng)
		&"explosion":
			return _shot(rng, 1.8, 2.2, 42.0, 1.0)
		&"roquette":
			return _rocket(rng)
		&"lancer":
			return _whoosh(rng)
		&"rebond":
			return _click(rng, 0.08, 1900.0)
		&"minigun":
			return _shot(rng, 0.09, 26.0, 260.0, 0.6)
		&"moulinet":
			return _spin(rng)
		&"flammes":
			return _flames(rng)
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


## Départ d'une roquette : un claquement sec puis le souffle du moteur qui
## s'éloigne (v1.1).
static func _rocket(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(RATE * 1.1)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.08)
		mid = lerpf(mid, noise, 0.35)
		var crack := noise * exp(-t * 40.0)
		var hiss := (mid - low) * smoothstep(0.0, 0.05, t) * exp(-t * 2.2)
		var thump := sin(TAU * 70.0 * t) * exp(-t * 14.0)
		samples[i] = (crack * 0.7 + hiss * 1.4 + low * exp(-t * 3.0) * 0.6 + thump * 0.6) * 0.85
	return _wav(samples)


## Le barillet du minigun qui se lance : un sifflement qui monte (v1.1).
static func _spin(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(RATE * 0.55)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * lerpf(90.0, 420.0, t / 0.55) / RATE
		var whine := sin(phase) * 0.5 + sin(phase * 6.0) * 0.18
		samples[i] = (whine + rng.randf_range(-0.15, 0.15)) * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.45, 0.55, t)) * 0.6
	return _wav(samples)


## Le jet du lance-flammes, en boucle : un grondement de souffle (v1.1).
static func _flames(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := RATE
	var fade := 1200
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low := 0.0
	var mid := 0.0
	for i in raw.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.05)
		mid = lerpf(mid, noise, 0.3)
		raw[i] = (low * 2.2 + (mid - low) * 0.6) * (0.85 + 0.15 * sin(TAU * 7.0 * t))
	var samples := raw.slice(0, n)
	for i in fade:
		var f := float(i) / fade
		samples[i] = raw[i] * f + raw[n + i] * (1.0 - f)
	return SoundKit.loop(_wav(samples), n)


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


## Vitre qui éclate : un craquement aigu, puis des éclats qui tintent en tombant.
static func _glass(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(RATE * 0.9)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		# Bruit « blanc moins sa moyenne » : il ne reste que les aigus.
		var hiss := noise - last
		last = noise
		samples[i] = hiss * 0.55 * exp(-t * 14.0)
	for k in 26:
		var start := rng.randf_range(0.02, 0.75)
		var freq := rng.randf_range(2800.0, 6500.0)
		var gain := rng.randf_range(0.12, 0.3) * (1.0 - start)
		var first := int(start * RATE)
		for i in range(first, mini(first + int(RATE * 0.06), n)):
			var u := float(i - first) / RATE
			samples[i] += sin(TAU * freq * u) * exp(-u * 70.0) * gain
	return _wav(samples)


## Tôle froissée et poteau qui plie : choc sourd, grincement métallique.
static func _crunch(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(RATE * 0.6)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.18)
		var bang := low * exp(-t * 9.0)
		var groan := sin(TAU * (330.0 - t * 160.0) * t + sin(TAU * 23.0 * t) * 2.0) * exp(-t * 4.0) * 0.35
		var ring := sin(TAU * 1240.0 * t) * exp(-t * 12.0) * 0.2
		samples[i] = (bang + groan + ring) * 0.9
	return _wav(samples)


## Bois qui casse : une rafale de craquements secs sur un choc sourd.
static func _splinter(rng: RandomNumberGenerator, length: float, cracks: int) -> AudioStreamWAV:
	var n := int(RATE * length)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.12)
		samples[i] = low * exp(-t * 12.0) * 1.2
	for k in cracks:
		var first := int(pow(rng.randf(), 1.6) * (length - 0.08) * RATE) if k > 0 else 0
		var gain := rng.randf_range(0.25, 0.7)
		var tone := rng.randf_range(500.0, 1700.0)
		for i in range(first, mini(first + int(RATE * 0.05), n)):
			var u := float(i - first) / RATE
			samples[i] += (rng.randf_range(-1.0, 1.0) * 0.7 + sin(TAU * tone * u) * 0.5) * exp(-u * 130.0) * gain
	return _wav(samples)


## Jet d'eau d'une bouche d'incendie : souffle continu (joué en boucle).
static func _water(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := RATE
	var fade := 600
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low := 0.0
	var mid := 0.0
	for i in raw.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.08)
		mid = lerpf(mid, noise, 0.4)
		raw[i] = (low * 1.2 + (mid - low) * 0.5) * (0.85 + 0.15 * sin(TAU * 3.0 * t))
	# Fondu enchaîné de la fin sur le début : la boucle ne claque pas.
	var samples := raw.slice(0, n)
	for i in fade:
		var f := float(i) / fade
		samples[i] = raw[i] * f + raw[n + i] * (1.0 - f)
	return SoundKit.loop(_wav(samples), n)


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
