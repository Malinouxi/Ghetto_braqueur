// Radar rond : un morceau de la carte de l'île, centré sur l'héroïne et
// tourné comme la caméra (le haut du radar = devant la caméra).
shader_type canvas_item;

uniform sampler2D map_texture : source_color, filter_linear_mipmap, repeat_disable;
// Coin de la carte et taille couverte (m).
uniform vec2 map_origin;
uniform vec2 map_size = vec2(1.0);
// Centre du radar (x, z, en m), angle de la caméra, rayon montré (m).
uniform vec2 center;
uniform float angle;
uniform float radius_m = 120.0;
// Part du rayon occupée par la carte (le reste est l'anneau).
uniform float inner = 0.9;
uniform vec4 sea_color : source_color = vec4(0.1, 0.22, 0.42, 1.0);
uniform vec4 ring_color : source_color = vec4(0.07, 0.04, 0.1, 0.9);
// Zone de recherche de la police (x, z, rayon en m ; 0 = aucune) et
// clignotement rouge / bleu (0 à 1).
uniform vec2 zone_center;
uniform float zone_radius = 0.0;
uniform float zone_blink = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = fwidth(r) * 1.5;
	// Droite et bas de l'écran exprimés dans le monde (plan x, z).
	vec2 right = vec2(cos(angle), -sin(angle));
	vec2 down = vec2(sin(angle), cos(angle));
	vec2 world = center + (p.x * right + p.y * down) * (radius_m / inner);
	vec2 uv = (world - map_origin) / map_size;
	vec4 col = texture(map_texture, uv);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		col = sea_color;
	}
	col.a = 1.0;
	if (zone_radius > 0.0) {
		float dz = length(world - zone_center);
		float edge = fwidth(dz) * 1.5;
		vec3 zone_col = mix(vec3(1.0, 0.12, 0.18), vec3(0.2, 0.4, 1.0), zone_blink);
		float inside = 1.0 - smoothstep(zone_radius - edge, zone_radius, dz);
		col.rgb = mix(col.rgb, zone_col, inside * 0.3);
		float border = 1.0 - smoothstep(edge, edge * 2.5, abs(dz - zone_radius));
		col.rgb = mix(col.rgb, zone_col, border * 0.9);
	}
	col = mix(col, ring_color, smoothstep(inner - aa, inner, r));
	col.a *= 1.0 - smoothstep(1.0 - aa, 1.0, r);
	COLOR = col;
}
