shader_type spatial;
// Flaque de lumière d'un lampadaire, la nuit : un disque additif posé au sol.
// Bien moins cher qu'une vraie lumière (des centaines de lampadaires).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Allumé par JourNuit (comme la tête des lampadaires).
instance uniform float lights_on = 0.0;
// Teinte de chaque flaque : couleur d'instance du MultiMesh (quartier, spot).
uniform vec3 color : source_color = vec3(1.0);
uniform float energy = 0.36;
// Route mouillée (Weather, J6) : la flaque de lumière brille plus et s'étire
// en reflet vers la caméra, comme sur l'asphalte sous la pluie.
global uniform float wetness;

varying vec3 world_pos;
varying vec3 center;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	center = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r2 = dot(c, c);
	float f = max(1.0 - r2, 0.0);
	float w = clamp(wetness, 0.0, 1.0);
	float glow = f * f * (1.0 + 0.4 * w);
	if (w > 0.01) {
		// Même repère que le disque (-1 à 1), orienté vers la caméra.
		vec2 rel = world_pos.xz - center.xz;
		float len = length(rel);
		vec2 rn = len > 0.0001 ? rel / len * sqrt(r2) : vec2(0.0);
		vec2 to_cam = CAMERA_POSITION_WORLD.xz - center.xz;
		vec2 dir = length(to_cam) > 0.0001 ? normalize(to_cam) : vec2(0.0, 1.0);
		float across = dot(rn, vec2(-dir.y, dir.x));
		float along = dot(rn, dir);
		float streak = exp(-across * across * 60.0) * smoothstep(1.0, 0.1, abs(along)) * smoothstep(-0.4, 0.5, along);
		glow += streak * w * 1.6;
	}
	ALBEDO = color * COLOR.rgb * (energy * glow * lights_on);
}
