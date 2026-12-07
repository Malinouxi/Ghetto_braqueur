shader_type spatial;
// Flaque de lumière d'un lampadaire, la nuit : un disque additif posé au sol.
// Bien moins cher qu'une vraie lumière (des centaines de lampadaires).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Allumé par JourNuit (comme la tête des lampadaires).
instance uniform float lights_on = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.72, 0.4);
uniform float energy = 0.36;

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float f = max(1.0 - dot(c, c), 0.0);
	ALBEDO = color * (energy * f * f * lights_on);
}
