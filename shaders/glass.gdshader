shader_type spatial;
// Vitres teintées des voitures : on voit le conducteur à travers.
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform float opacity = 0.45;

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = opacity;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}

#include "res://shaders/include/lighting.gdshaderinc"
