// Chaussée : asphalte (ou terre) avec marquage dessiné à partir des UV.
// UV.x : -1 à 1 sur la largeur de la chaussée, au-delà c'est le bas-côté.
// UV.y : mètres le long de la route (négatif = carrefour, sans marquage).
shader_type spatial;
render_mode cull_back;

#define LIGHT_NO_SPECULAR
#include "res://shaders/include/detail.gdshaderinc"

uniform vec3 surface_color : source_color = vec3(0.2, 0.2, 0.22);
uniform vec3 shoulder_color : source_color = vec3(0.45, 0.43, 0.4);
uniform vec3 line_color : source_color = vec3(0.92, 0.92, 0.88);
uniform vec3 center_color : source_color = vec3(0.95, 0.75, 0.15);
// 0 : piste (ornières), 1 : ligne médiane pointillée, 2 : avenue (double ligne + voies).
uniform int lines = 1;
// Routes mouillées (Weather, J6) : 0 = sec, 1 = trempé.
global uniform float wetness;
global uniform float night;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float au = abs(u);
	float dist = length(VERTEX);
	float close = d_near(dist, 40.0);
	float mid = d_near(dist, 150.0);
	vec2 p = world_pos.xz;
	// Asphalte : gravillons en petits carrés, grandes zones délavées.
	float grain = d_grain(p, 0.11) * 0.013 * close + d_grain(p, 0.45) * 0.004 * mid
			+ (d_noise(p * 0.12) - 0.5) * 0.035;
	vec3 col = surface_color + grain;
	if (au > 1.0) {
		// Trottoir : dalles de 2 m, une sur trois plus sombre, joints, bordure claire.
		col = shoulder_color * (1.0 + grain * 2.0);
		if (lines > 0) {
			float slab = abs(v) / 2.0;
			col *= 1.0 + 0.07 * (d_hash(vec2(floor(slab), sign(u) * 7.0 + floor(p.x * 0.02))) - 0.5) * mid;
			col *= 1.0 - 0.28 * step(fract(slab), 0.03) * mid;
			col *= 1.0 + 0.14 * step(au, 1.035);
		}
	} else if (v >= 0.0) {
		if (lines == 0) {
			// Ornières des pistes.
			col *= 1.0 - 0.22 * smoothstep(0.12, 0.0, abs(au - 0.45));
		} else {
			// Rapiéçages au goudron frais, fissures, traces de pneus, caniveau.
			vec2 patch_cell = vec2(floor(u * 4.0), floor(v / 5.0));
			vec2 pf = vec2(fract(u * 4.0), fract(v / 5.0));
			float patched = step(d_hash(patch_cell + 13.0), 0.06) * step(0.08, pf.x) * step(pf.x, 0.92)
					* step(0.1, pf.y) * step(pf.y, 0.3 + 0.6 * d_hash(patch_cell));
			col *= 1.0 - 0.28 * patched;
			float crack = abs(d_noise(p * 0.55) + 0.25 * d_noise(p * 2.7) - 0.62);
			col *= 1.0 - 0.45 * smoothstep(0.014, 0.004, crack) * step(0.55, d_noise(p * 0.09 + 40.0)) * mid;
			float lane = lines == 2 ? abs(abs(au - 0.27) - 0.1) : abs(abs(au - 0.48) - 0.2);
			col *= 1.0 - 0.1 * smoothstep(0.06, 0.0, min(lane, lines == 2 ? abs(abs(au - 0.74) - 0.1) : 1.0));
			col *= 1.0 - 0.3 * smoothstep(0.95, 1.0, au);
			// Peinture écaillée.
			float wear = 1.0 - 0.55 * step(0.93, d_hash(floor(p / 0.09))) * close - 0.15 * d_noise(p * 1.3);
			vec3 bare = col;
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
			col = mix(bare, col, wear);
		}
	}
	// Pluie : chaussée sombre et brillante (elle reflète le ciel), flaques
	// dans les creux ; les pistes de terre deviennent de la gadoue, moins lisse.
	float w = clamp(wetness, 0.0, 1.0);
	float puddle = smoothstep(0.6, 0.68, d_noise(world_pos.xz * 0.21 + vec2(17.0, 3.0))) * w;
	float gloss = lines == 0 ? 0.45 : 1.0;
	col *= mix(1.0, 0.7, w) * (1.0 - 0.12 * puddle);
	ALBEDO = col;
	if (night > 0.01) {
		// La nuit, l'asphalte rasant renvoie le violet du ciel ; mouillé, les
		// néons de la rue y coulent en traînées, brouillées par le grain.
		vec3 to_eye = CAMERA_POSITION_WORLD - world_pos;
		float graze = 1.0 - clamp(normalize(to_eye).y, 0.0, 1.0);
		vec3 shine = vec3(0.016, 0.012, 0.036) * graze * graze * (1.0 + 1.4 * w);
		if (w > 0.01 && lines > 0) {
			float ang = atan(to_eye.x, to_eye.z) * 16.0 + d_grain(p, 0.18) * 0.12;
			float streak = d_noise(vec2(ang, 3.0));
			float tone = d_noise(vec2(ang * 0.35, 11.0));
			vec3 neon = tone < 0.42 ? vec3(1.0, 0.16, 0.55) : (tone < 0.6 ? vec3(1.0, 0.6, 0.2) : vec3(0.1, 0.75, 0.95));
			shine += neon * smoothstep(0.55, 0.95, streak) * graze * graze * w * (0.17 + 0.4 * puddle)
					* smoothstep(1.5, 8.0, dist) * mid * (0.8 + 0.2 * d_grain(p, 0.3));
		}
		EMISSION = shine * night;
	}
	ROUGHNESS = mix(0.9, mix(0.3, 0.05, puddle) / gloss, w * gloss);
}

#include "res://shaders/include/lighting.gdshaderinc"
