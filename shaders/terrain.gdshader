// Terrain de l'île : couleurs par sommet (sol, quartier) et ombrage plat
// « low poly » : la normale de chaque facette est recalculée à partir des
// dérivées de la position, sans dupliquer les sommets.
shader_type spatial;
render_mode cull_back;

#define LIGHT_NO_SPECULAR

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	// Toujours tournée vers la caméra (les faces arrière ne sont pas dessinées).
	if (dot(n, VERTEX) > 0.0) {
		n = -n;
	}
	NORMAL = n;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
}

#include "res://shaders/include/lighting.gdshaderinc"
