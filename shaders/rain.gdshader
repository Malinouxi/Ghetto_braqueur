// Pluie (J6) : traits fins tournés vers la caméra autour de l'axe vertical
// (particules), sans éclairage. Plus pâles au loin, assombris la nuit.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

global uniform float night;
uniform vec4 tint : source_color = vec4(0.8, 0.86, 0.94, 0.45);
// Luminosité gardée en pleine nuit (les gouttes accrochent les lampadaires).
uniform float night_dim = 0.35;

varying float fade;

void vertex() {
	// Face à la caméra, mais debout : on ne tourne qu'autour de Y.
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	to_cam.y = 0.0;
	float len = length(to_cam);
	vec3 z = len > 0.001 ? to_cam / len : vec3(0.0, 0.0, 1.0);
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	mat4 world = mat4(vec4(x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * world * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	// Les gouttes collées à l'objectif gênent : elles s'effacent tout près.
	fade = smoothstep(1.2, 3.5, len) * (1.0 - smoothstep(16.0, 26.0, len));
}

void fragment() {
	float edge = 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = tint.rgb * mix(1.0, night_dim, night);
	ALPHA = tint.a * edge * fade * COLOR.a;
}
