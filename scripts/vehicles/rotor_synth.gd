class_name RotorSynth
extends EngineSynth
## Son de l'hélicoptère (J7), sans fichier audio : le « tchop-tchop » des
## pales (à chaque passage, une claque de bruit filtré qui retombe vite, avec
## un coup sourd), le sifflement de la turbine qui monte avec le régime, un
## souffle. `spin` (0 à 1) est le régime du rotor (Helicopter.rotor) ;
## `throttle` (montée, joystick) durcit les claques.

## Passages de pales par seconde à plein régime, et au démarrage.
const SLAP_HZ_FULL := 13.0
const SLAP_HZ_START := 1.5
## Retombée d'une claque (1/s).
const SLAP_DECAY := 55.0
const SLAP_CUTOFF := 520.0
const THUMP_CUTOFF := 90.0
## Sifflement de la turbine (Hz) au ralenti et à plein régime.
const WHINE_LOW := 380.0
const WHINE_HIGH := 1250.0
const HISS_CUTOFF := 1800.0

## Régime du rotor, 0 à 1.
var spin := 0.0

var _slap_phase := 0.0
var _slap := 0.0
var _whine_phase := 0.0
var _s1 := 0.0
var _s2 := 0.0
var _t1 := 0.0
var _h1 := 0.0
var _hp_in := 0.0
var _hp_out := 0.0


## Passages de pales par seconde à ce régime.
func slap_hz() -> float:
	return lerpf(SLAP_HZ_START, SLAP_HZ_FULL, clampf(spin, 0.0, 1.0))


func render(frames: int, out: PackedVector2Array) -> void:
	out.resize(frames)
	var s := clampf(spin, 0.0, 1.0)
	var t := clampf(throttle, 0.0, 1.0)
	var step := slap_hz() / mix_rate
	var slap_fall := exp(-SLAP_DECAY / mix_rate)
	var a_slap := _one_pole(SLAP_CUTOFF + 300.0 * t)
	var a_thump := _one_pole(THUMP_CUTOFF)
	var a_hiss := _one_pole(HISS_CUTOFF)
	var whine_step := lerpf(WHINE_LOW, WHINE_HIGH, s) / mix_rate
	var level := s * s
	var slap_gain := level * lerpf(1.1, 1.6, t)
	var thump_gain := level * 2.2
	var whine_gain := s * 0.05
	var hiss_gain := s * 0.08
	var hp := 1.0 - TAU * 20.0 / mix_rate
	for i in frames:
		_slap_phase += step
		if _slap_phase >= 1.0:
			_slap_phase -= 1.0
			_slap = 1.0 - JITTER * _rng.randf()
		else:
			_slap *= slap_fall
		var noise := _rng.randf() * 2.0 - 1.0
		_s1 += (noise * _slap - _s1) * a_slap
		_s2 += (_s1 - _s2) * a_slap
		_t1 += (_slap - _t1) * a_thump
		_h1 += (noise - _h1) * a_hiss
		_whine_phase = fmod(_whine_phase + whine_step, 1.0)
		var sample := _s2 * slap_gain + _t1 * thump_gain + sin(_whine_phase * TAU) * whine_gain + _h1 * hiss_gain
		# Retire la composante continue (le coup sourd en a).
		_hp_out = sample - _hp_in + hp * _hp_out
		_hp_in = sample
		sample = _hp_out / (1.0 + absf(_hp_out))
		out[i] = Vector2(sample, sample)
