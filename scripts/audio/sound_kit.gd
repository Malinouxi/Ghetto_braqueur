class_name SoundKit
extends RefCounted
## Ambiances et petits bruits synthétisés (J9), sans fichier : boucles
## d'ambiance (ville, mer, jungle, grillons), pas (sol dur ou mou), portières,
## clic des menus, petites fanfares de mission (réussite, échec).
## Les boucles se calculent dans un fil (MusicDirector) ; les bruits courts au
## chargement (`prepare_short`).

const RATE := 22050
const AMBIENCES: Array[StringName] = [&"ville", &"mer", &"jungle", &"grillons"]
const SHORT: Array[StringName] = [&"pas_dur", &"pas_mou", &"portiere_ouvre", &"portiere_ferme",
		&"clic", &"reussite", &"echec", &"radio", &"compacteur", &"neon", &"cascade", &"caisse",
		&"nitro", &"bipeur", &"sonnerie", &"decroche", &"cassette", &"crac"]

static var _cache := {}
static var _ui: AudioStreamPlayer


## Échantillons ajoutés après la fin d'une boucle (voir `loop`).
const LOOP_PAD := 16
## Durée de la boucle du bourdonnement des néons (s).
const NEON_TIME := 2.0
## Durée du grésillement de l'autoradio (s).
const RADIO_TIME := 0.7


## Fait boucler un son (16 bits, mono) de `begin` à `end` (en échantillons).
## Godot 4.7 lit la boucle jusqu'à `loop_end` compris, sans marge après les
## données : une boucle qui finissait pile au bout de ses données lisait un
## échantillon de trop, et sur le téléphone, quand le tampon touchait une page
## protégée, le jeu plantait (v1.0.6). On recopie donc le début de la boucle
## après sa fin.
static func loop(wav: AudioStreamWAV, end: int, begin := 0) -> AudioStreamWAV:
	var data := wav.data
	var frames := data.size() / 2
	var span := maxi(end - begin, 1)
	if frames < end + LOOP_PAD:
		data.resize((end + LOOP_PAD) * 2)
		for j in range(frames, end + LOOP_PAD):
			var src := begin + posmod(j - end, span)
			data.encode_s16(j * 2, data.decode_s16(src * 2) if src < frames else 0)
		wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = begin
	wav.loop_end = end
	return wav


static func prepare_short() -> void:
	for id in SHORT:
		get_sound(id)


static func get_sound(id: StringName) -> AudioStreamWAV:
	if not _cache.has(id):
		_cache[id] = make(id)
	return _cache[id]


## Calcule le son `id` (sans cache : sûr dans un fil).
static func make(id: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	match id:
		&"ville": return _loop(_city(rng, 6.0))
		&"mer": return _loop(_sea(rng, 11.0))
		&"jungle": return _loop(_jungle(rng, 9.0))
		&"grillons": return _loop(_crickets(rng, 6.0))
		&"pas_dur": return _wav(_step(rng, 0.09, 0.55, 1400.0))
		&"pas_mou": return _wav(_step(rng, 0.13, 0.15, 500.0))
		&"portiere_ouvre": return _wav(_door(rng, false))
		&"portiere_ferme": return _wav(_door(rng, true))
		&"clic": return _wav(_click())
		&"radio": return _wav(_radio(rng))
		&"compacteur": return _wav(_compactor(rng))
		&"neon": return _loop(_neon(rng, NEON_TIME))
		&"reussite": return _wav(_fanfare([60, 64, 67, 72, 76], 0.09, 0.6))
		&"echec": return _wav(_fanfare([67, 63, 60, 55], 0.16, 0.7))
		# Score de cascades (Bitume) : palier du multiplicateur, combo encaissé.
		&"cascade": return _wav(_fanfare([72, 79], 0.06, 0.22))
		&"caisse": return _wav(_fanfare([84, 88, 91, 96], 0.05, 0.35))
		&"nitro": return _wav(_nitro(rng))
		&"bipeur": return _wav(_pager())
		# Cabines (1/6) : la sonnerie d'une cabine (boucle), le combiné décroché.
		&"sonnerie": return _ring()
		&"decroche": return _wav(_hook(rng))
		# Cabines (2/6) : une cassette ramassée, un flamant de Don Fortuna cassé.
		&"cassette": return _wav(_cassette(rng))
		&"crac": return _wav(_crack(rng))
	return _wav(_click())


## Clic des menus, joué hors de la scène (pause comprise).
static func ui(id := &"clic", volume_db := -8.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(_ui):
		_ui = AudioStreamPlayer.new()
		_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(_ui)
	_ui.volume_db = volume_db
	_play_ui.call_deferred(get_sound(id))


## Dans l'arbre seulement (ajouté en différé), arrêté avant de changer de son.
static func _play_ui(sound: AudioStreamWAV) -> void:
	if not is_instance_valid(_ui) or not _ui.is_inside_tree():
		return
	_ui.stop()
	_ui.stream = sound
	_ui.play()


# --- Boucles d'ambiance -------------------------------------------------------------

## Rumeur de la ville : grave, avec des voitures qui passent au loin.
static func _city(rng: RandomNumberGenerator, seconds: float) -> PackedFloat32Array:
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var mid := 0.0
	for i in n:
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.02
		mid += (noise - mid) * 0.15
		out[i] = low * 2.2 + (mid - low) * 0.12
	# Trois voitures au loin : un souffle qui monte et descend.
	for k in 3:
		var start := rng.randi_range(0, n)
		var length := int(RATE * rng.randf_range(2.0, 3.5))
		var w := 0.0
		for i in length:
			w += (rng.randf_range(-1.0, 1.0) - w) * 0.06
			var env := sin(PI * float(i) / length)
			out[(start + i) % n] += w * env * env * 0.9
	return out


## Vagues : un ressac toutes les cinq secondes et demie environ.
static func _sea(rng: RandomNumberGenerator, seconds: float) -> PackedFloat32Array:
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / n
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.04
		mid += (noise - mid) * 0.25
		# Deux vagues par boucle : montée lente, retombée.
		var swell := pow(0.5 + 0.5 * sin(TAU * 2.0 * t - 1.2), 3.0)
		out[i] = low * (0.5 + swell * 1.2) + (mid - low) * swell * 0.35
	return out


## Jungle de jour : oiseaux qui sifflent sur un léger souffle de feuilles.
static func _jungle(rng: RandomNumberGenerator, seconds: float) -> PackedFloat32Array:
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.1
		out[i] = low * 0.25
	for k in 14:
		var start := rng.randi_range(0, n)
		var base := rng.randf_range(1800.0, 3600.0)
		var notes := rng.randi_range(1, 4)
		for j in notes:
			var length := int(RATE * rng.randf_range(0.06, 0.16))
			var sweep := rng.randf_range(-0.4, 0.6)
			var phase := 0.0
			for i in length:
				var f := float(i) / length
				phase += base * (1.0 + sweep * f) / RATE
				out[(start + i) % n] += sin(TAU * phase) * sin(PI * f) * 0.22
			start += length + int(RATE * 0.05)
	return out


## Grillons la nuit : trilles aiguës, chaque grillon à son rythme.
static func _crickets(rng: RandomNumberGenerator, seconds: float) -> PackedFloat32Array:
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	for k in 4:
		var hz := rng.randf_range(4200.0, 5200.0)
		var chirp := rng.randf_range(0.35, 0.8)
		var offset := rng.randf()
		var gain := rng.randf_range(0.08, 0.16)
		for i in n:
			var t := float(i) / RATE
			var cycle := fmod(t / chirp + offset, 1.0)
			if cycle > 0.3:
				continue
			# Trois impulsions par trille.
			var pulse := sin(PI * fmod(cycle / 0.1, 1.0))
			out[i] += sin(TAU * hz * t) * pulse * gain
	return out


# --- Bruits courts ------------------------------------------------------------------

## Un pas : choc bref, plus aigu et sec sur le dur, étouffé sur l'herbe ou le sable.
static func _step(rng: RandomNumberGenerator, length: float, crisp: float, hz: float) -> PackedFloat32Array:
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * (0.08 + crisp * 0.3)
		var tap := sin(TAU * hz * 0.1 * t) * exp(-t * 60.0)
		out[i] = (low * 1.5 + tap * 0.6 + noise * crisp * 0.2) * exp(-t * (40.0 + crisp * 30.0)) * 0.6
	return out


## Portière : déclic de la poignée (ouvrir) ou claquement sourd (fermer).
static func _door(rng: RandomNumberGenerator, slam: bool) -> PackedFloat32Array:
	var n := int(RATE * (0.32 if slam else 0.2))
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.18
		var v := 0.0
		if slam:
			v = (sin(TAU * 85.0 * t) * 0.9 + low * 1.2) * exp(-t * 18.0)
			v += noise * exp(-t * 90.0) * 0.3
		else:
			# Deux déclics métalliques.
			for at in [0.0, 0.07]:
				if t >= at:
					v += sin(TAU * 2300.0 * (t - at)) * exp(-(t - at) * 140.0) * 0.6
			v += low * exp(-t * 25.0) * 0.4
		out[i] = v * 0.8
	return out


## Grésillement de l'autoradio quand elle monte en voiture (refonte
## « Rétro ») : souffle et craquements dans une petite bande, sifflement qui
## glisse en cherchant la station, puis plus rien (la musique revient).
static func _radio(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * RADIO_TIME)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var band := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.35
		band += ((noise - low) - band) * 0.5
		var crackle := (rng.randf_range(-1.0, 1.0) if rng.randf() < 0.004 else 0.0) * 1.6
		phase += lerpf(1400.0, 380.0, t / RADIO_TIME) / RATE
		var whistle := sin(TAU * phase) * 0.18 * (0.5 + 0.5 * sin(TAU * 7.0 * t))
		var env := minf(t / 0.02, 1.0) * minf((RADIO_TIME - t) / 0.12, 1.0)
		out[i] = (band * 0.55 + crackle + whistle) * env * 0.6
	return out


## Bipeur (Les Affaires 2/6) : deux salves de trois bips aigus, en créneau
## adouci.
static func _pager() -> PackedFloat32Array:
	var beep := 0.075
	var gap := 0.055
	var salvo := 3 * (beep + gap)
	var total := salvo * 2.0 + 0.18
	var n := int(RATE * total)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var in_salvo := fmod(t, salvo + 0.18)
		if in_salvo >= salvo:
			continue
		var k := fmod(in_salvo, beep + gap)
		if k >= beep:
			continue
		var env := minf(k / 0.004, 1.0) * minf((beep - k) / 0.004, 1.0)
		var square := clampf(sin(TAU * 2900.0 * t) * 3.0, -1.0, 1.0)
		out[i] = square * env * 0.32
	return out


## Sonnerie d'une cabine (Cabines 1/6) : deux « drrring » de cloche (deux
## timbres frappés par un marteau à 25 coups par seconde), puis le silence ;
## une boucle de RING_TIME s.
const RING_TIME := 2.8


static func _ring() -> AudioStreamWAV:
	var n := int(RATE * RING_TIME)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var on := (t < 0.42) or (t > 0.62 and t < 1.04)
		if not on:
			continue
		var k := t if t < 0.42 else t - 0.62
		var env := minf(k / 0.01, 1.0) * minf((0.42 - k) / 0.03, 1.0)
		var hammer := 0.55 + 0.45 * absf(sin(TAU * 12.5 * t))
		var bell := sin(TAU * 1180.0 * t) + 0.7 * sin(TAU * 1460.0 * t) + 0.25 * sin(TAU * 2950.0 * t)
		out[i] = bell * hammer * env * 0.24
	return loop(_wav(out), n)


## Le combiné qu'on décroche : un clac de plastique et un petit cliquetis.
static func _hook(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.16)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var clack := rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.6
		var tick := sin(TAU * 2200.0 * t) * exp(-maxf(t - 0.07, 0.0) * 120.0) * (0.3 if t > 0.07 else 0.0)
		out[i] = clack + tick
	return out


## Une cassette ramassée : le clac du boîtier, puis quatre notes qui montent.
static func _cassette(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var notes := _fanfare([76, 79, 83, 88], 0.07, 0.4)
	var lead := int(RATE * 0.08)
	var out := PackedFloat32Array()
	out.resize(notes.size() + lead)
	for i in out.size():
		var t := float(i) / RATE
		out[i] = rng.randf_range(-1.0, 1.0) * exp(-t * 110.0) * 0.5
		if i >= lead:
			out[i] += notes[i - lead]
	return out


## Plastique creux qui casse : un craquement sec, deux éclats, un rebond.
static func _crack(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.35
		var v := low * exp(-t * 40.0) * 0.9
		for at: float in [0.05, 0.11, 0.27]:
			if t > at:
				v += noise * exp(-(t - at) * 160.0) * 0.35
		v += sin(TAU * 640.0 * t) * exp(-t * 55.0) * 0.3
		out[i] = v
	return out


## Nitro (Bitume 4/6) : un « pschhh » qui part fort, souffle qui monte dans
## les aigus, grondement dessous, et s'éteint en sifflant (durée d'une charge).
const NITRO_TIME := 2.6


static func _nitro(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * NITRO_TIME)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var band := 0.0
	var rumble := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		# Filtre qui s'ouvre : le souffle monte dans les aigus.
		var open := lerpf(0.08, 0.55, minf(t / 0.6, 1.0))
		low += (noise - low) * open
		band += ((noise - low) - band) * 0.6
		rumble += (noise - rumble) * 0.015
		phase += lerpf(900.0, 1500.0, t / NITRO_TIME) / RATE
		var whistle := sin(TAU * phase) * 0.06
		var env := minf(t / 0.03, 1.0) * minf((NITRO_TIME - t) / 0.5, 1.0)
		var burst := 1.0 + 0.8 * exp(-t * 6.0)
		out[i] = (low * 0.45 + band * 0.25 + rumble * 3.0 + whistle) * env * burst * 0.55
	return out


## Benne qui compacte (jalon « Vie ») : vérin hydraulique qui geint en
## montant, craquements de ce qu'on écrase, choc sourd à la fin.
const COMPACTOR_TIME := 2.4


static func _compactor(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * COMPACTOR_TIME)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / COMPACTOR_TIME
		# Le vérin : une note qui monte puis redescend, un peu de souffle.
		phase += lerpf(90.0, 150.0, sin(PI * u)) / RATE
		var whine := (sin(TAU * phase) + 0.35 * sin(TAU * phase * 2.02)) * 0.25
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.08
		var crunch := 0.0
		if u > 0.35 and u < 0.85 and rng.randf() < 0.006:
			crunch = rng.randf_range(-1.0, 1.0) * 1.4
		var thud := sin(TAU * 55.0 * t) * exp(-maxf(t - COMPACTOR_TIME * 0.88, 0.0) * 18.0) * (1.0 if u > 0.88 else 0.0)
		var env := minf(t / 0.1, 1.0) * minf((COMPACTOR_TIME - t) / 0.15, 1.0)
		out[i] = (whine + low * 0.6 + crunch * 0.3 + thud * 0.7) * env * 0.7
	return out


static func _click() -> PackedFloat32Array:
	var n := int(RATE * 0.04)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(TAU * 1500.0 * t) * exp(-t * 120.0) * 0.5
	return out


## Petite fanfare de synthé : notes MIDI enchaînées, la dernière tenue.
static func _fanfare(notes: Array, note_len: float, tail: float) -> PackedFloat32Array:
	var total := note_len * (notes.size() - 1) + tail
	var n := int(RATE * total)
	var out := PackedFloat32Array()
	out.resize(n)
	for k in notes.size():
		var hz := MusicSynth.midi_hz(notes[k])
		var start := int(RATE * note_len * k)
		var length := int(RATE * (tail if k == notes.size() - 1 else note_len * 1.3))
		var phase := 0.0
		for i in length:
			if start + i >= n:
				break
			phase = fmod(phase + hz / RATE, 1.0)
			var square := (1.0 if phase < 0.5 else -1.0) * 0.5 + sin(TAU * phase) * 0.5
			var env := minf(i / 100.0, 1.0) * exp(-float(i) / length * 2.5)
			out[start + i] += square * env * 0.35
	return out


# --- Encodage -----------------------------------------------------------------------

## Boucle : la fin se fond dans le début (pas de claquement).
## Bourdonnement d'une enseigne au néon (jalon « Vie », étape 6) : le 120 Hz
## du transformateur et ses harmoniques, et de temps en temps un grésillement
## (le tube qui hésite).
static func _neon(rng: RandomNumberGenerator, seconds: float) -> PackedFloat32Array:
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var crackle := 0.0
	var hiss := 0.0
	for i in n:
		var t := float(i) / RATE
		var hum := sin(TAU * 120.0 * t) * 0.5 + sin(TAU * 240.0 * t) * 0.3 + sin(TAU * 360.0 * t) * 0.12
		hum += sign(sin(TAU * 120.0 * t)) * 0.06
		if rng.randf() < 0.00012:
			crackle = rng.randf_range(0.6, 1.0)
		crackle *= 0.9993
		hiss += (rng.randf_range(-1.0, 1.0) - hiss) * 0.5
		out[i] = hum * 0.6 + hiss * crackle * (0.5 + 0.5 * sign(sin(TAU * 60.0 * t)))
	return out


static func _loop(raw: PackedFloat32Array) -> AudioStreamWAV:
	var fade := mini(RATE / 4, raw.size() / 4)
	var n := raw.size() - fade
	var samples := raw.slice(0, n)
	for i in fade:
		var f := float(i) / fade
		samples[i] = raw[i] * f + raw[n + i] * (1.0 - f)
	_normalize(samples, 0.7)
	return loop(_wav(samples, false), n)


static func _normalize(samples: PackedFloat32Array, peak: float) -> void:
	var top := 0.0
	for v in samples:
		top = maxf(top, absf(v))
	if top > 0.0:
		for i in samples.size():
			samples[i] *= peak / top


static func _wav(samples: PackedFloat32Array, clamp_only := true) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
