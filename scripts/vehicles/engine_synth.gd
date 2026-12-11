class_name EngineSynth
extends RefCounted
## Synthèse du son du moteur et des pneus, sans aucun fichier audio.
##
## Moteur : à chaque allumage d'un cylindre, une « bouffée » d'échappement qui
## retombe aussitôt. Chaque cylindre a sa propre intensité, avec un peu de
## hasard en plus : un vrai moteur n'est jamais parfaitement régulier, et c'est
## ce qui évite le bourdonnement de rasoir électrique. Un filtre passe-bas à
## deux pôles garde le grondement et coupe les aigus ; il s'ouvre quand on
## accélère. La hauteur est compressée dans les tours : la V12 chante sans
## siffler.
## Pneus : crissement en bruit filtré (pas un sifflement pur) sur le dur,
## grondement sourd sur la terre, le sable ou la boue.

## Exposant qui compresse la hauteur du son quand les tours montent.
const PITCH_CURVE := 0.72
## Retombée de la bouffée d'échappement, par période d'allumage.
const PULSE_DECAY := 6.0
## Irrégularité aléatoire de chaque allumage (0 = métronome).
const JITTER := 0.18
const ENGINE_CUTOFF_IDLE := 200.0
const ENGINE_CUTOFF_FULL := 650.0
const ENGINE_CUTOFF_MAX := 1500.0
const SQUEAL_HZ := 720.0
const GRAVEL_CUTOFF := 260.0

var mix_rate: float
var cylinders: int
var idle_rpm: float

## Paramètres mis à jour à chaque image par VehicleAudio.
var rpm := 0.0
## Accélérateur, de 0 à 1 : ouvre le filtre et monte le volume.
var throttle := 0.0
## Glissement des pneus sur le dur, de 0 à 1.
var squeal := 0.0
## Roulage sur sol meuble, de 0 à 1 (selon la vitesse).
var gravel := 0.0
## Faux : seulement les pneus (boucles de crissement et de gravier).
var engine_on := true

var _rng := RandomNumberGenerator.new()
var _cylinder_gain := PackedFloat32Array()
var _cylinder := 0
var _phase := 0.0
var _pulse := 0.0
var _lp1 := 0.0
var _lp2 := 0.0
var _dc_in := 0.0
var _dc_out := 0.0
var _gravel1 := 0.0
var _gravel2 := 0.0
var _sv_low := 0.0
var _sv_band := 0.0
var _wobble := 0.0


func _init(rate := 22050.0, cylinder_count := 4, idle := 800.0, random_seed := 0) -> void:
	mix_rate = rate
	cylinders = maxi(cylinder_count, 1)
	idle_rpm = maxf(idle, 100.0)
	rpm = idle_rpm
	_rng.seed = random_seed
	# Chaque cylindre « tape » un peu différemment : c'est le caractère du moteur.
	_cylinder_gain.resize(cylinders)
	for i in cylinders:
		_cylinder_gain[i] = _rng.randf_range(0.7, 1.0)


## Fréquence des allumages entendue, en Hz.
func firing_hz() -> float:
	var base := idle_rpm / 60.0 * cylinders * 0.5
	return base * pow(maxf(rpm, 1.0) / idle_rpm, PITCH_CURVE)


## Fréquence de coupure du filtre du moteur, en Hz.
func engine_cutoff() -> float:
	var cutoff := lerpf(ENGINE_CUTOFF_IDLE, ENGINE_CUTOFF_FULL, clampf(throttle, 0.0, 1.0))
	return minf(cutoff + firing_hz() * 0.6, ENGINE_CUTOFF_MAX)


## Remplit `out` de `frames` échantillons stéréo.
func render(frames: int, out: PackedVector2Array) -> void:
	out.resize(frames)
	var t := clampf(throttle, 0.0, 1.0)
	var step := firing_hz() / mix_rate
	var pulse_fall := exp(-PULSE_DECAY * step)
	var a_engine := _one_pole(engine_cutoff())
	var a_gravel := _one_pole(GRAVEL_CUTOFF)
	var engine_gain := lerpf(0.55, 1.0, t) * lerpf(1.6, 1.0, t)
	var intake := 0.25 * t
	var squeal_gain := clampf(squeal, 0.0, 1.0) * 0.16
	var gravel_gain := clampf(gravel, 0.0, 1.0) * 0.5
	var dc := 1.0 - TAU * 15.0 / mix_rate
	for i in frames:
		# Moteur : bouffée à chaque allumage, puis filtre passe-bas à deux pôles.
		_phase += step
		if _phase >= 1.0:
			_phase -= 1.0
			_cylinder = (_cylinder + 1) % cylinders
			_pulse = _cylinder_gain[_cylinder] * (1.0 - JITTER * _rng.randf())
		else:
			_pulse *= pulse_fall
		var noise := _rng.randf() * 2.0 - 1.0
		var excitation := _pulse + noise * intake * _pulse
		_lp1 += (excitation - _lp1) * a_engine
		_lp2 += (_lp1 - _lp2) * a_engine
		# Retire la composante continue (sinon le haut-parleur « pousse » pour rien).
		_dc_out = _lp2 - _dc_in + dc * _dc_out
		_dc_in = _lp2
		var sample := _dc_out * engine_gain if engine_on else 0.0
		if squeal_gain > 0.0:
			sample += _squeal_sample(noise) * squeal_gain
		if gravel_gain > 0.0:
			_gravel1 += (noise - _gravel1) * a_gravel
			_gravel2 += (_gravel1 - _gravel2) * a_gravel
			sample += _gravel2 * gravel_gain
		# Saturation douce plutôt qu'un écrêtage brutal.
		sample = sample / (1.0 + absf(sample))
		out[i] = Vector2(sample, sample)


## Crissement : bruit dans un filtre passe-bande étroit dont la fréquence
## vacille un peu (une gomme qui glisse ne siffle jamais sur une note fixe).
func _squeal_sample(noise: float) -> float:
	_wobble = fmod(_wobble + 6.0 / mix_rate, 1.0)
	var hz := SQUEAL_HZ + sin(_wobble * TAU) * 60.0
	var f := 2.0 * sin(PI * hz / mix_rate)
	var q := 0.12
	_sv_low += f * _sv_band
	var high := noise - _sv_low - q * _sv_band
	_sv_band += f * high
	return _sv_band


func _one_pole(cutoff_hz: float) -> float:
	return 1.0 - exp(-TAU * cutoff_hz / mix_rate)
