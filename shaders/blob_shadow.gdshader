// Ombre en disque (refonte « Rétro », comme sur les consoles des années 90) :
// un carré posé sous les gens et les voitures, noir au centre, en paliers
// vers le bord. Remplace leur ombre portée (moins cher sur téléphone).
// UV : -1..1 sur le carré (un disque elliptique si le carré est allongé).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform float strength = 0.55;
// La nuit, l'ombre s'efface (pas de soleil pour la faire).
global uniform float night;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	// Trois paliers nets, pas de dégradé lisse.
	float a = 1.0 - floor(r * 3.0) / 3.0;
	ALBEDO = vec3(0.0);
	ALPHA = strength * a * mix(1.0, 0.45, clamp(night, 0.0, 1.0));
}
