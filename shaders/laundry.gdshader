// Linge qui sèche aux façades (refonte « Rétro ») : couleur des sommets, vu
// des deux côtés ; l'alpha de la couleur dit combien le sommet pend sous le
// fil (0 au fil, 1 en bas), et le vent le balance d'autant. Phase tirée de la
// position de l'instance : deux fils voisins ne battent pas ensemble.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/include/retro.gdshaderinc"

uniform float roughness = 0.9;
uniform float sway = 0.12;
global uniform float wetness;

void vertex() {
	float hang = COLOR.a;
	vec3 at = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.6 + at.x * 0.37 + at.z * 0.23 + VERTEX.x * 0.8;
	VERTEX.z += hang * sway * (sin(t) + 0.45 * sin(t * 2.3 + 1.7));
	VERTEX.x += hang * sway * 0.3 * sin(t * 1.3 + 0.5);
	RETRO_VERTEX
}

void fragment() {
	ALBEDO = COLOR.rgb * (1.0 - 0.25 * clamp(wetness, 0.0, 1.0));
	ROUGHNESS = roughness;
}

#include "res://shaders/include/lighting.gdshaderinc"
