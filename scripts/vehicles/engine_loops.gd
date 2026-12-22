class_name EngineLoops
extends RefCounted
## Boucles du son des véhicules (v1.0.5) : le synthétiseur (EngineSynth,
## RotorSynth) enregistre une fois quelques boucles par moteur, que
## VehicleAudio joue plus ou moins aiguës selon le régime.
##
## Avant, la synthèse tournait à chaque image et remplissait un
## AudioStreamGenerator : sur le téléphone, le fil audio plantait en lisant
## ce générateur (en moto, en accélérant dans le camion de « Le coup de sa
## vie »). Une boucle enregistrée est la lecture la plus simple qui soit, et
## le téléphone ne calcule plus le son du moteur à chaque image.
##
## Par moteur : `ralenti` (régime de ralenti, pied levé) et `charge`
## (LOAD_RPM × le ralenti, pied au plancher) ; un hélicoptère : `rotor`. Pour
## tous : `crissement` et `gravier` (les pneus seuls). Préparées dans un fil au
## chargement (`prepare`), sinon calculées à la première montée.

const RATE := 22050
## Durée d'une boucle (s), après une mise en route (filtres établis).
const LENGTH := 0.8
const WARM_UP := 0.25
## Fondu de la fin de boucle dans son début (s) : pas de claquement.
const SEAM := 0.03
## Régime de la boucle « charge », en multiple du ralenti.
const LOAD_RPM := 2.6

static var _cache := {}
static var _mutex := Mutex.new()
## Vrai : `prepare` s'arrête au prochain moteur (on quitte l'île).
static var cancel := false


## Clé d'un moteur : même son pour même genre, cylindres et ralenti.
static func key(data: VehicleData) -> String:
	return "%s:%d:%d" % ["rotor" if data.is_heli() else ("reacteur" if data.is_jet() else "moteur"), data.cylinders, int(data.idle_rpm)]


## Boucles d'un véhicule : {ralenti, charge} ou {rotor}.
static func loops_for(data: VehicleData) -> Dictionary:
	return _cached(key(data), func() -> Dictionary: return make(data))


## Boucle des pneus : &"crissement" ou &"gravier".
static func tire(id: StringName) -> AudioStreamWAV:
	var loops := _cached("pneus", make_tires)
	return loops[id]


## Prépare tout (dans un fil : rien n'est partagé pendant le calcul).
static func prepare(datas: Array) -> void:
	var start := Time.get_ticks_msec()
	tire(&"crissement")
	for d: VehicleData in datas:
		if cancel:
			return
		if d != null:
			loops_for(d)
	print("Sons des moteurs prêts après %d ms" % (Time.get_ticks_msec() - start))


static func _cached(k: String, compute: Callable) -> Dictionary:
	_mutex.lock()
	var got: Variant = _cache.get(k)
	_mutex.unlock()
	if got != null:
		return got
	var made: Dictionary = compute.call()
	_mutex.lock()
	if not _cache.has(k):
		_cache[k] = made
	got = _cache[k]
	_mutex.unlock()
	return got


## Hauteur relative du moteur à `rpm` par rapport au ralenti (même courbe que
## le synthétiseur : compressée dans les tours).
static func pitch_ratio(data: VehicleData, rpm: float) -> float:
	var idle := maxf(data.idle_rpm, 100.0)
	return pow(maxf(rpm, 1.0) / idle, EngineSynth.PITCH_CURVE)


## Calcule les boucles d'un moteur (sans cache : sûr dans un fil).
static func make(data: VehicleData) -> Dictionary:
	var seed_value := hash(key(data))
	if data.is_heli():
		var rotor := RotorSynth.new(float(RATE), data.cylinders, data.idle_rpm, seed_value)
		rotor.spin = 1.0
		rotor.throttle = 0.4
		return {&"rotor": _record(rotor)}
	var idle := _engine(data, seed_value)
	idle.rpm = data.idle_rpm
	idle.throttle = 0.1
	var full := _engine(data, seed_value)
	full.rpm = data.idle_rpm * LOAD_RPM
	full.throttle = 1.0
	return {&"ralenti": _record(idle), &"charge": _record(full)}


## Un moteur à pistons, ou les réacteurs du jet.
static func _engine(data: VehicleData, seed_value: int) -> EngineSynth:
	if data.is_jet():
		return JetSynth.new(float(RATE), data.cylinders, data.idle_rpm, seed_value)
	return EngineSynth.new(float(RATE), data.cylinders, data.idle_rpm, seed_value)


static func make_tires() -> Dictionary:
	var squeal := EngineSynth.new(float(RATE), 4, 800.0, 11)
	squeal.engine_on = false
	squeal.squeal = 1.0
	var gravel := EngineSynth.new(float(RATE), 4, 800.0, 13)
	gravel.engine_on = false
	gravel.gravel = 1.0
	return {&"crissement": _record(squeal, 1.2), &"gravier": _record(gravel, 1.2)}


## Enregistre une boucle : mise en route, puis LENGTH s dont la fin se fond
## dans le début.
static func _record(synth: EngineSynth, seconds := LENGTH) -> AudioStreamWAV:
	var buffer := PackedVector2Array()
	synth.render(int(RATE * WARM_UP), buffer)
	var seam := int(RATE * SEAM)
	var n := int(RATE * seconds)
	synth.render(n + seam, buffer)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := buffer[i].x
		if i < seam:
			var f := float(i) / seam
			v = v * f + buffer[n + i].x * (1.0 - f)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return SoundKit.loop(wav, n)
