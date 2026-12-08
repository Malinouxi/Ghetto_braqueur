// Fumée et brume (J6) : bouffées rondes et douces tournées vers la caméra
// (particules), sans éclairage (bon marché), assombries la nuit pour ne pas
// briller dans le noir. La couleur et l'opacité viennent des particules.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

global uniform float night;
// Luminosité gardée en pleine nuit.
uniform float night_dim = 0.18;

void vertex() {
	// Comme BILLBOARD_PARTICLES en gardant l'échelle de la particule.
	mat4 world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * world * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = COLOR.rgb * mix(1.0, night_dim, night);
	ALPHA = COLOR.a * (1.0 - smoothstep(0.2, 1.0, r));
}
