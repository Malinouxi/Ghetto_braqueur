class_name JetSynth
extends EngineSynth
## Son d'un réacteur, sans fichier audio : un souffle grave et large, et le
## sifflement du compresseur (deux notes proches qui battent), dont la hauteur
## suit le régime ; plein gaz, le souffle gronde.

const WHINE_HZ := 640.0
const ROAR_IDLE := 260.0
const ROAR_FULL := 700.0

var _whine_a := 0.0
var _whine_b := 0.0
var _roar1 := 0.0
var _roar2 := 0.0


func render(frames: int, out: PackedVector2Array) -> void:
	out.resize(frames)
	var t := clampf(throttle, 0.0, 1.0)
	var hz := WHINE_HZ * pow(maxf(rpm, 1.0) / idle_rpm, PITCH_CURVE)
	var a := _one_pole(lerpf(ROAR_IDLE, ROAR_FULL, t))
	var roar_gain := lerpf(1.3, 2.6, t)
	var whine_gain := lerpf(0.05, 0.035, t)
	for i in frames:
		var noise := _rng.randf() * 2.0 - 1.0
		_roar1 += (noise - _roar1) * a
		_roar2 += (_roar1 - _roar2) * a
		_whine_a = fmod(_whine_a + hz / mix_rate, 1.0)
		_whine_b = fmod(_whine_b + hz * 1.507 / mix_rate, 1.0)
		var sample := _roar2 * roar_gain + sin(_whine_a * TAU) * whine_gain + sin(_whine_b * TAU) * whine_gain * 0.6
		sample = sample / (1.0 + absf(sample))
		out[i] = Vector2(sample, sample)
