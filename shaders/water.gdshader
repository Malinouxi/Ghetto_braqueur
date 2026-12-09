// La mer (J7) : la grille qui suit la caméra est soulevée par la houle, avec
// exactement les mêmes vagues que Sea.height_at (paramètres envoyés par Sea).
// Couleur selon la profondeur (lue dans la carte des altitudes, sans tampon
// de profondeur : bon marché sur téléphone), écume au bord et sur les crêtes
// du large, petites rides animées dans la normale.
shader_type spatial;
render_mode cull_back;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform vec2 map_origin = vec2(0.0);
uniform vec2 map_size = vec2(1.0);
// Houle de chaque endroit (0 au bord, 1 au large), un octet par sommet de la
// grille de l'île : interpolée comme Sea.swell_at.
uniform sampler2D swell_map : filter_linear, repeat_disable;
uniform vec2 swell_origin = vec2(0.0);
uniform float swell_cell = 8.0;
uniform vec2 swell_size = vec2(0.0);
// Vagues : (direction x, z, nombre d'onde, amplitude) ; (houle ?, effacée
// de… à… mètres du centre de la grille, 0) ; phases du moment.
uniform vec4 waves[4];
uniform vec4 wave_info[4];
uniform vec4 wave_phase = vec4(0.0);
// Part de la houle et du clapot gardée au bord.
uniform vec2 near_factor = vec2(0.12, 0.5);
uniform vec3 deep_color : source_color = vec3(0.02, 0.22, 0.38);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.68, 0.68);
uniform vec3 foam_color : source_color = vec3(0.95, 0.97, 0.95);
global uniform float night;

varying vec3 world_pos;
varying vec3 wave_normal;
varying float crest;

// Une vague : ajoute sa hauteur à h et sa pente à grad.
void wave(vec4 w, vec4 info, float phase, vec2 p, float swell, float grid, inout float h, inout vec2 grad) {
	float near = info.x > 0.5 ? near_factor.x : near_factor.y;
	float a = w.w * mix(near, 1.0, swell) * (1.0 - smoothstep(info.y, info.z, grid));
	float th = w.z * dot(w.xy, p) + phase;
	h += a * sin(th);
	grad += w.xy * (a * w.z * cos(th));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float swell = 0.0;
	if (swell_size.x > 0.5) {
		vec2 uv = ((wp.xz - swell_origin) / swell_cell + 0.5) / swell_size;
		swell = textureLod(swell_map, uv, 0.0).r;
	}
	// Distance au centre en mailles : les mailles grandissent au loin.
	float grid = max(abs(VERTEX.x), abs(VERTEX.z));
	float h = 0.0;
	vec2 grad = vec2(0.0);
	wave(waves[0], wave_info[0], wave_phase.x, wp.xz, swell, grid, h, grad);
	wave(waves[1], wave_info[1], wave_phase.y, wp.xz, swell, grid, h, grad);
	wave(waves[2], wave_info[2], wave_phase.z, wp.xz, swell, grid, h, grad);
	wave(waves[3], wave_info[3], wave_phase.w, wp.xz, swell, grid, h, grad);
	VERTEX.y += h;
	world_pos = vec3(wp.x, wp.y + h, wp.z);
	wave_normal = normalize(vec3(-grad.x, 1.0, -grad.y));
	crest = h;
}

void fragment() {
	vec2 uv = (world_pos.xz - map_origin) / map_size;
	float ground = -30.0;
	if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		ground = texture(height_map, uv).r;
	}
	float depth = max(world_pos.y - ground, 0.0);
	vec3 col = mix(deep_color, shallow_color, exp(-depth * 0.22));
	vec2 p = world_pos.xz;
	float t = TIME;
	float a = p.x * 0.31 + t * 1.3;
	float b = p.y * 0.23 - t * 1.05;
	float c = (p.x + p.y) * 0.57 + t * 2.1;
	float ripple = sin(a) * 0.5 + sin(b) * 0.5 + sin(c) * 0.25;
	// Les rides s'effacent au loin : sinon elles crénellent (moiré).
	float fade = 1.0 - smoothstep(60.0, 300.0, length(world_pos - CAMERA_POSITION_WORLD));
	vec3 n = normalize(wave_normal + vec3((cos(a) * 0.05 + cos(c) * 0.04) * fade, 0.0, (cos(b) * 0.05 + cos(c) * 0.04) * fade));
	float foam = smoothstep(0.7, 0.05, depth + ripple * 0.12);
	// Moutons sur les crêtes de la houle du large.
	foam = max(foam, smoothstep(0.8, 1.35, crest + ripple * 0.08) * 0.55);
	col = mix(col, foam_color, foam * 0.85);
	col *= mix(1.0, 0.35, night);
	ALBEDO = col;
	ROUGHNESS = mix(0.12, 0.6, foam);
	SPECULAR = 0.6;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}

#include "res://shaders/include/lighting.gdshaderinc"
