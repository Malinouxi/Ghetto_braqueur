// La mer : couleur selon la profondeur (lue dans la carte des altitudes, sans
// tampon de profondeur, donc bon marché sur téléphone), écume au bord,
// petites vagues animées dans la normale.
shader_type spatial;
render_mode cull_back;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform vec2 map_origin = vec2(0.0);
uniform vec2 map_size = vec2(1.0);
uniform vec3 deep_color : source_color = vec3(0.02, 0.22, 0.38);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.68, 0.68);
uniform vec3 foam_color : source_color = vec3(0.95, 0.97, 0.95);
global uniform float night;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (world_pos.xz - map_origin) / map_size;
	float ground = -30.0;
	if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		ground = texture(height_map, uv).r;
	}
	float depth = max(-ground, 0.0);
	vec3 col = mix(deep_color, shallow_color, exp(-depth * 0.22));
	vec2 p = world_pos.xz;
	float t = TIME;
	float a = p.x * 0.31 + t * 1.3;
	float b = p.y * 0.23 - t * 1.05;
	float c = (p.x + p.y) * 0.57 + t * 2.1;
	float wave = sin(a) * 0.5 + sin(b) * 0.5 + sin(c) * 0.25;
	// Les vagues s'effacent au loin : sinon elles crénellent (moiré).
	float fade = 1.0 - smoothstep(60.0, 300.0, length(world_pos - CAMERA_POSITION_WORLD));
	vec3 n = normalize(vec3((cos(a) * 0.05 + cos(c) * 0.04) * fade, 1.0, (cos(b) * 0.05 + cos(c) * 0.04) * fade));
	float foam = smoothstep(0.7, 0.05, depth + wave * 0.12);
	col = mix(col, foam_color, foam * 0.85);
	col *= mix(1.0, 0.35, night);
	ALBEDO = col;
	ROUGHNESS = mix(0.12, 0.6, foam);
	SPECULAR = 0.6;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}

#include "res://shaders/include/lighting.gdshaderinc"
