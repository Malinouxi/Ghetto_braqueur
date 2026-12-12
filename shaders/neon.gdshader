// Néons (refonte « Rétro », NeonSigns) : une lettre par carré, dessinée en
// pixels 5 × 7 dans le shader (pas de texture), ou un ruban de tube plein.
// Le jour, des tubes de verre teinté éteints ; la nuit (`lights_on`, groupe
// STREET_LIGHTS), ils brillent au-delà du seuil de la lueur et certains
// grésillent, voire sont morts (enseignes du ghetto).
//
// UV : (u + 2 × lettre, v + 2 × état) avec u, v de 0 à 1 dans la lettre ;
// lettre 0 à 25 = A à Z, 26 = tube plein ; état 0 = stable, 1 = grésille,
// 2 = mort. COLOR : couleur du tube, alpha = graine du grésillement.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/include/retro.gdshaderinc"

instance uniform float lights_on = 0.0;
uniform float energy = 1.35;
uniform float day_level = 0.45;

const int GLYPHS[189] = int[189](
	14, 17, 17, 31, 17, 17, 17,
	30, 17, 17, 30, 17, 17, 30,
	14, 17, 16, 16, 16, 17, 14,
	30, 17, 17, 17, 17, 17, 30,
	31, 16, 16, 30, 16, 16, 31,
	31, 16, 16, 30, 16, 16, 16,
	14, 17, 16, 23, 17, 17, 15,
	17, 17, 17, 31, 17, 17, 17,
	14, 4, 4, 4, 4, 4, 14,
	7, 2, 2, 2, 2, 18, 12,
	17, 18, 20, 24, 20, 18, 17,
	16, 16, 16, 16, 16, 16, 31,
	17, 27, 21, 21, 17, 17, 17,
	17, 17, 25, 21, 19, 17, 17,
	14, 17, 17, 17, 17, 17, 14,
	30, 17, 17, 30, 16, 16, 16,
	14, 17, 17, 17, 21, 18, 13,
	30, 17, 17, 30, 20, 18, 17,
	15, 16, 16, 14, 1, 1, 30,
	31, 4, 4, 4, 4, 4, 4,
	17, 17, 17, 17, 17, 17, 14,
	17, 17, 17, 17, 17, 10, 4,
	17, 17, 17, 21, 21, 21, 10,
	17, 17, 10, 4, 10, 17, 17,
	17, 17, 10, 4, 4, 4, 4,
	31, 1, 2, 4, 8, 16, 31,
	31, 31, 31, 31, 31, 31, 31);

varying vec4 tube;

void vertex() {
	tube = COLOR;
	RETRO_VERTEX
}

float buzz(float t, float seed) {
	// Coupures brèves et irrégulières, quelques fois par seconde.
	float a = fract(sin(floor(t * 13.0) * 12.9898 + seed * 78.233) * 43758.5453);
	float b = fract(sin(floor(t * 2.3) * 4.1414 + seed * 17.17) * 24634.6345);
	return (a < 0.35 && b < 0.55) ? 0.08 : 1.0;
}

void fragment() {
	int glyph = int(floor(UV.x * 0.5));
	int state = int(floor(UV.y * 0.5));
	vec2 local = vec2(UV.x - float(glyph) * 2.0, UV.y - float(state) * 2.0);
	int col = clamp(int(local.x * 5.0), 0, 4);
	int row = clamp(int(local.y * 7.0), 0, 6);
	int bits = GLYPHS[clamp(glyph, 0, 26) * 7 + row];
	if (((bits >> (4 - col)) & 1) == 0) {
		discard;
	}
	float on = lights_on;
	if (state == 1) {
		on *= buzz(TIME, tube.a);
	} else if (state == 2) {
		on = 0.0;
	}
	vec3 glass = tube.rgb * day_level;
	ALBEDO = mix(glass, tube.rgb * energy, on);
}
