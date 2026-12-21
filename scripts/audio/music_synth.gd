class_name MusicSynth
extends RefCounted
## Musique d'ambiance synthétisée (J9), façon synthé des années 80 : une boucle
## de huit mesures par humeur, calculée une fois (dans un fil, voir
## MusicDirector) : basse, nappe d'accords, arpège, mélodie, boîte à rythmes.
## - calme : nuit tiède, Puerto au ralenti (la mineur, 92 battements/min) ;
## - mission : ça avance (ré mineur, 112) ;
## - poursuite : sirènes et sueur (mi mineur, 140).
## Les notes qui dépassent la fin reviennent au début : la boucle ne claque pas.
## Refonte « Rétro » (étape 5) : couleur synthwave de 1986 : basse qui saute
## d'octave en croches (`octave`), caisse claire énorme à réverbération coupée
## net (`gated`), nappe qui « pompe » à chaque grosse caisse (`duck`).

const RATE := 22050
const MOODS: Array[StringName] = [&"calme", &"mission", &"poursuite"]

## Accords : [fondamentale MIDI, mineur ?], deux mesures chacun.
## Motifs sur seize doubles-croches par mesure : x = coup, o = coup accentué.
const SONGS := {
	&"calme": {
		"bpm": 92.0, "chords": [[57, true], [53, false], [48, false], [55, false]],
		"bass": "x.x.x.x.x.x.x.x.", "kick": "x.......x.......", "snare": "....o.......o...",
		"hat": "..x...x...x...x.", "arp": "", "lead": true, "pad": 0.32, "seed": 11,
		"octave": true, "gated": true, "duck": 0.35,
	},
	&"mission": {
		"bpm": 112.0, "chords": [[50, true], [46, false], [48, false], [45, false]],
		"bass": "xxxxxxxxxxxxxxxx", "kick": "x...x...x...x...", "snare": "....o.......o..x",
		"hat": "x.x.x.x.x.x.x.x.", "arp": "x.xxx.xxx.xxx.xx", "lead": false, "pad": 0.22, "seed": 23,
		"octave": true, "gated": true, "duck": 0.45,
	},
	&"poursuite": {
		"bpm": 140.0, "chords": [[52, true], [48, false], [50, false], [47, false]],
		"bass": "xxxxxxxxxxxxxxxx", "kick": "x...x...x...x.x.", "snare": "....o.......o...",
		"hat": "xxxxxxxxxxxxxxxx", "arp": "xxxxxxxxxxxxxxxx", "lead": false, "pad": 0.18, "seed": 37,
		"octave": false, "gated": true, "duck": 0.5,
	},
	# Vie (2/6) : la salsa des boombox (`Boomboxes`) ; montuno de piano en
	# arpège, clave en caisse claire, basse qui anticipe.
	&"salsa": {
		"bpm": 104.0, "chords": [[55, true], [50, false], [48, false], [50, false]],
		"bass": "x..x..x.x..x..x.", "kick": "x.......x.......", "snare": "x..x..x...x.x...",
		"hat": "x.x.x.x.x.x.x.x.", "arp": "x.xx.xx.x.xx.xx.", "lead": false, "pad": 0.12, "seed": 41,
		"octave": false, "gated": false, "duck": 0.0,
	},
	# Cabines (2/6) : les chansons des cassettes, à la radio des voitures
	# (débloquées toutes les six cassettes, voir Collection.SONGS).
	&"italo": {
		"bpm": 120.0, "chords": [[45, true], [41, false], [43, false], [40, false]],
		"bass": "x.x.x.x.x.x.x.x.", "kick": "x...x...x...x...", "snare": "....o.......o...",
		"hat": "..x...x...x...x.", "arp": "xxxxxxxxxxxxxxxx", "lead": true, "pad": 0.2, "seed": 53,
		"octave": true, "gated": false, "duck": 0.3,
	},
	&"hiphop": {
		"bpm": 92.0, "chords": [[43, true], [43, true], [46, false], [41, false]],
		"bass": "x......x..x.....", "kick": "x......x..x.....", "snare": "....o.......o...",
		"hat": "x.x.x.x.x.x.x.xx", "arp": "", "lead": false, "pad": 0.1, "seed": 59,
		"octave": false, "gated": true, "duck": 0.0,
	},
	&"merengue": {
		"bpm": 136.0, "chords": [[48, false], [43, false], [48, false], [43, false]],
		"bass": "x...x...x...x...", "kick": "x...x...x...x...", "snare": "..x...x..xx...x.",
		"hat": "xxxxxxxxxxxxxxxx", "arp": "x.x.xx.x.x.xx.x.", "lead": false, "pad": 0.1, "seed": 61,
		"octave": false, "gated": false, "duck": 0.0,
	},
	&"ballade": {
		"bpm": 76.0, "chords": [[50, false], [47, true], [43, false], [45, false]],
		"bass": "x.......x.......", "kick": "x.........x.....", "snare": "....o.......o...",
		"hat": "x...x...x...x...", "arp": "x...x...x...x...", "lead": true, "pad": 0.4, "seed": 67,
		"octave": false, "gated": true, "duck": 0.15,
	},
	&"puerto_nights": {
		"bpm": 104.0, "chords": [[52, true], [48, false], [43, false], [50, false]],
		"bass": "x.x.x.x.x.x.x.x.", "kick": "x...x...x...x...", "snare": "....o.......o...",
		"hat": "..x...x...x...x.", "arp": "x.xxx.xxx.xxx.xx", "lead": true, "pad": 0.28, "seed": 71,
		"octave": true, "gated": true, "duck": 0.4,
	},
}
## Les boucles calculées au chargement en plus des humeurs : (id, mesures).
const EXTRA := {&"salsa": 4}


static func midi_hz(note: float) -> float:
	return 440.0 * pow(2.0, (note - 69.0) / 12.0)


## Nombre d'échantillons d'une boucle de `bars` mesures de l'humeur `mood`.
static func loop_samples(mood: StringName, bars := 8) -> int:
	var song: Dictionary = SONGS[mood]
	return int(RATE * 60.0 / float(song["bpm"]) * 4.0 * bars)


## La boucle de l'humeur `mood` (`bars` mesures ; moins pour les tests).
static func render(mood: StringName, bars := 8) -> AudioStreamWAV:
	var song: Dictionary = SONGS[mood]
	var n := loop_samples(mood, bars)
	var step_len := float(n) / (bars * 16)
	var out := PackedFloat32Array()
	out.resize(n)
	# La nappe à part : elle « pompe » sous la grosse caisse (voir plus bas).
	var pads := PackedFloat32Array()
	pads.resize(n)
	var kicks := PackedInt32Array()
	var octave: bool = song.get("octave", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(song["seed"])
	var chords: Array = song["chords"]
	for bar in bars:
		var chord: Array = chords[(bar / 2) % chords.size()]
		var root: int = chord[0]
		var third := 3 if chord[1] else 4
		var tones := [0, third, 7]
		var bar_start := bar * 16
		# Nappe : l'accord sur deux mesures, attaque lente.
		if bar % 2 == 0:
			for k in tones.size():
				_pad(pads, int(bar_start * step_len), int(step_len * 32), midi_hz(root + 12 + tones[k]),
						float(song["pad"]) / tones.size())
		for s in 16:
			var at := int((bar_start + s) * step_len)
			if _hit(song["bass"], s):
				var note := root - 12 + (12 if s % 2 == 1 and not octave else 0)
				if octave:
					# Synthwave : grave, aigu, grave, aigu (en croches ou en doubles).
					var hits := song["bass"].count("x") as int
					note += 12 if (s % 4 == 2 if hits <= 8 else s % 2 == 1) else 0
				_bass(out, at, int(step_len * (1.8 if mood == &"calme" else 1.6)), midi_hz(note), 0.42)
			if _hit(song["arp"], s):
				var tone: int = tones[s % 3] + 12 * ((s / 3) % 2)
				_pluck(out, at, int(step_len * 1.4), midi_hz(root + 12 + tone), 0.11)
			if _hit(song["kick"], s):
				_kick(out, at, 0.7)
				kicks.append(at)
			if _hit(song["snare"], s):
				var accent: bool = song["snare"][s] == "o"
				if accent and song.get("gated", false):
					_gated_snare(out, at, rng, 0.4)
				else:
					_snare(out, at, rng, 0.42 if accent else 0.3)
			if _hit(song["hat"], s):
				_hat(out, at, rng, 0.07 if s % 2 == 0 else 0.045)
		# Mélodie (calme) : quelques notes de la gamme pentatonique, en cloche.
		if song["lead"] and bar % 2 == 1:
			# Pentatonique de la tonalité (le premier accord), à partir du la 57.
			var key: int = chords[0][0]
			while key < 57:
				key += 12
			var scale := [0, 3, 5, 7, 10, 12, 15] if chords[0][1] else [0, 2, 4, 7, 9, 12, 14]
			for k in 3:
				var s: int = [0, 6, 10][k]
				var note := key + 12 + int(scale[rng.randi_range(0, scale.size() - 1)])
				_bell(out, int((bar_start + s) * step_len), int(step_len * 6), midi_hz(note), 0.12)
	_mix_ducked(out, pads, kicks, float(song.get("duck", 0.0)), RATE * 60.0 / float(song["bpm"]))
	_normalize(out, 0.8)
	return _wav(out)


## Ajoute la nappe en la baissant après chaque grosse caisse (de `amount`,
## remontée en un temps) : le « pompage » des disques de 1986.
static func _mix_ducked(out: PackedFloat32Array, pads: PackedFloat32Array, kicks: PackedInt32Array, amount: float, beat: float) -> void:
	var n := out.size()
	var k := 0
	var last := kicks[kicks.size() - 1] - n if not kicks.is_empty() else -n
	for i in n:
		while k < kicks.size() and kicks[k] <= i:
			last = kicks[k]
			k += 1
		var since := float(i - last) / beat
		out[i] += pads[i] * (1.0 - amount * exp(-since * 5.0))


## Caisse claire « gated » : un claquement, puis une réverbération épaisse
## coupée net au bout de 0,28 s (le son de Phil Collins, en moins cher).
static func _gated_snare(out: PackedFloat32Array, start: int, rng: RandomNumberGenerator, gain: float) -> void:
	var length := int(RATE * 0.28)
	var low := 0.0
	var tail := 0.0
	for i in length:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.45
		tail += (noise - tail) * 0.18
		var tone := sin(TAU * 185.0 * t) * exp(-t * 28.0)
		var gate := 1.0 if i < length - 200 else float(length - i) / 200.0
		var body := low * exp(-t * 18.0) + tone * 0.5 + tail * 0.55 * exp(-t * 2.5) * gate
		_add(out, start + i, body * gain)


static func _hit(pattern: String, s: int) -> bool:
	return s < pattern.length() and pattern[s] != "."


## Ajoute `v` à l'échantillon `i` (modulo : la fin revient au début).
static func _add(out: PackedFloat32Array, i: int, v: float) -> void:
	out[i % out.size()] += v


static func _bass(out: PackedFloat32Array, start: int, length: int, hz: float, gain: float) -> void:
	var phase := 0.0
	var low := 0.0
	var step := hz / RATE
	for i in length:
		phase = fmod(phase + step, 1.0)
		var saw := phase * 2.0 - 1.0
		low += (saw - low) * 0.12
		var env := minf(i / 80.0, 1.0) * exp(-float(i) / length * 2.2)
		_add(out, start + i, low * env * gain)


static func _pad(out: PackedFloat32Array, start: int, length: int, hz: float, gain: float) -> void:
	var a := 0.0
	var b := 0.0
	var low := 0.0
	var step_a := hz * 1.004 / RATE
	var step_b := hz * 0.996 / RATE
	var attack := length * 0.25
	for i in length:
		a = fmod(a + step_a, 1.0)
		b = fmod(b + step_b, 1.0)
		low += ((a + b - 1.0) - low) * 0.05
		var env := minf(i / attack, 1.0) * minf((length - i) / attack, 1.0)
		_add(out, start + i, low * env * gain)


static func _pluck(out: PackedFloat32Array, start: int, length: int, hz: float, gain: float) -> void:
	var phase := 0.0
	var step := hz / RATE
	for i in length:
		phase = fmod(phase + step, 1.0)
		var square := 1.0 if phase < 0.5 else -1.0
		_add(out, start + i, square * exp(-float(i) / length * 4.0) * gain)


static func _bell(out: PackedFloat32Array, start: int, length: int, hz: float, gain: float) -> void:
	for i in length:
		var t := float(i) / RATE
		var v := sin(TAU * hz * t) + 0.3 * sin(TAU * hz * 2.76 * t) * exp(-t * 6.0)
		_add(out, start + i, v * exp(-t * 3.0) * minf(i / 60.0, 1.0) * gain)


static func _kick(out: PackedFloat32Array, start: int, gain: float) -> void:
	var length := int(RATE * 0.25)
	var phase := 0.0
	for i in length:
		var t := float(i) / RATE
		phase += (50.0 + 110.0 * exp(-t * 30.0)) / RATE
		_add(out, start + i, sin(TAU * phase) * exp(-t * 12.0) * gain)


static func _snare(out: PackedFloat32Array, start: int, rng: RandomNumberGenerator, gain: float) -> void:
	var length := int(RATE * 0.2)
	var low := 0.0
	for i in length:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.5
		var tone := sin(TAU * 190.0 * t) * exp(-t * 30.0)
		_add(out, start + i, (low * exp(-t * 16.0) + tone * 0.5) * gain)


static func _hat(out: PackedFloat32Array, start: int, rng: RandomNumberGenerator, gain: float) -> void:
	var length := int(RATE * 0.05)
	var prev := 0.0
	for i in length:
		var noise := rng.randf_range(-1.0, 1.0)
		# Bruit dérivé : ne garde que l'aigu.
		_add(out, start + i, (noise - prev) * exp(-float(i) / length * 5.0) * gain)
		prev = noise


static func _normalize(out: PackedFloat32Array, peak: float) -> void:
	var top := 0.0
	for v in out:
		top = maxf(top, absf(v))
	if top <= 0.0:
		return
	var k := peak / top
	for i in out.size():
		out[i] *= k


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return SoundKit.loop(wav, samples.size())
