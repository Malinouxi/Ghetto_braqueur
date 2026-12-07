// Flaque de sang : disque au bord irrégulier qui s'étale (`spread` de 0 à 1).
// Découpé (discard) plutôt que transparent : reste dans le rendu opaque.
shader_type spatial;
render_mode cull_back;

instance uniform float spread = 1.0;
instance uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float edge = 0.72 + 0.12 * sin(a * 3.0 + seed * 40.0) + 0.08 * sin(a * 7.0 + seed * 13.0)
			+ 0.05 * sin(a * 13.0 + seed * 5.0);
	float r = length(p);
	if (r > edge * spread) {
		discard;
	}
	// Plus sombre au centre, là où c'est épais.
	ALBEDO = mix(vec3(0.22, 0.01, 0.02), vec3(0.42, 0.03, 0.04), r / max(edge * spread, 0.01));
	ROUGHNESS = 0.2;
}

#include "res://shaders/include/lighting.gdshaderinc"
