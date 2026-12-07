// Comme vertex_color.gdshader, mais visible des deux côtés (feuilles, toiles).
shader_type spatial;
render_mode cull_disabled;

uniform float roughness = 0.8;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness;
}

#include "res://shaders/include/lighting.gdshaderinc"
