// Rampe de gyrophares des voitures de police : moitié gauche rouge, moitié
// droite bleue. Éteinte, elle reste sombre ; allumée (`active`), les deux
// moitiés clignotent à tour de rôle, avec un double éclat façon années 80.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

instance uniform float active = 0.0;
// Décalage du clignotement (deux voitures ne clignotent pas ensemble).
instance uniform float phase = 0.0;

varying float side;

const vec3 RED = vec3(1.0, 0.06, 0.04);
const vec3 BLUE = vec3(0.08, 0.28, 1.0);

void vertex() {
	side = VERTEX.x;
}

void fragment() {
	float t = fract(TIME * 1.6 + phase);
	// Deux éclats par demi-période.
	float flash_a = step(0.0, t) * step(t, 0.12) + step(0.2, t) * step(t, 0.32);
	float flash_b = step(0.5, t) * step(t, 0.62) + step(0.7, t) * step(t, 0.82);
	float on = side < 0.0 ? flash_a : flash_b;
	vec3 base = side < 0.0 ? RED : BLUE;
	float lit = mix(0.22, mix(0.3, 2.2, on), active);
	ALBEDO = base * lit;
}
