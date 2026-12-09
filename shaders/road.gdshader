// Chaussée : asphalte (ou terre) avec marquage dessiné à partir des UV.
// UV.x : -1 à 1 sur la largeur de la chaussée, au-delà c'est le bas-côté.
// UV.y : mètres le long de la route (négatif = carrefour, sans marquage).
shader_type spatial;
render_mode cull_back;

#define LIGHT_NO_SPECULAR

uniform vec3 surface_color : source_color = vec3(0.2, 0.2, 0.22);
uniform vec3 shoulder_color : source_color = vec3(0.45, 0.43, 0.4);
uniform vec3 line_color : source_color = vec3(0.92, 0.92, 0.88);
uniform vec3 center_color : source_color = vec3(0.95, 0.75, 0.15);
// 0 : piste (ornières), 1 : ligne médiane pointillée, 2 : avenue (double ligne + voies).
uniform int lines = 1;
// Routes mouillées (Weather, J6) : 0 = sec, 1 = trempé.
global uniform float wetness;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Bruit doux (interpolé) : taches de goudron rapiécé plutôt que carreaux.
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float au = abs(u);
	// Asphalte rapiécé : grandes taches douces et grain plus fin.
	float grain = (value_noise(world_pos.xz * 0.35) - 0.5) * 0.04
			+ (value_noise(world_pos.xz * 2.3) - 0.5) * 0.02;
	vec3 col = surface_color + grain;
	if (au > 1.0) {
		col = shoulder_color + grain;
	} else if (v >= 0.0) {
		if (lines == 0) {
			// Ornières des pistes.
			col *= 1.0 - 0.22 * smoothstep(0.12, 0.0, abs(au - 0.45));
		} else {
			if (au > 0.9 && au < 0.95) {
				col = line_color;
			}
			bool dash = mod(v, 9.0) < 4.5;
			if (lines == 1 && au < 0.03 && dash) {
				col = line_color;
			}
			if (lines == 2) {
				if (abs(au - 0.035) < 0.015) {
					col = center_color;
				}
				if (abs(au - 0.5) < 0.018 && dash) {
					col = line_color;
				}
			}
		}
	}
	// Pluie : chaussée sombre et brillante (elle reflète le ciel), flaques
	// dans les creux ; les pistes de terre deviennent de la gadoue, moins lisse.
	float w = clamp(wetness, 0.0, 1.0);
	float puddle = smoothstep(0.6, 0.68, value_noise(world_pos.xz * 0.21 + vec2(17.0, 3.0))) * w;
	float gloss = lines == 0 ? 0.45 : 1.0;
	col *= mix(1.0, 0.7, w) * (1.0 - 0.12 * puddle);
	ALBEDO = col;
	ROUGHNESS = mix(0.9, mix(0.3, 0.05, puddle) / gloss, w * gloss);
}

#include "res://shaders/include/lighting.gdshaderinc"
