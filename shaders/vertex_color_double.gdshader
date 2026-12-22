// Comme vertex_color.gdshader, mais visible des deux côtés (feuilles, toiles).
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/include/retro.gdshaderinc"
#include "res://shaders/include/detail.gdshaderinc"

uniform float roughness = 0.8;
// Pluie (Weather, J6) : ce qui regarde le ciel est mouillé (trottoirs, toits, capots).
global uniform float wetness;

void vertex() {
	RETRO_VERTEX
}

void fragment() {
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float wet = clamp(wetness, 0.0, 1.0) * smoothstep(0.55, 0.9, up);
	ALBEDO = COLOR.rgb * (1.0 - 0.3 * wet);
	AO = d_sky(up);
	ROUGHNESS = mix(roughness, 0.22, wet);
}

#include "res://shaders/include/lighting.gdshaderinc"
