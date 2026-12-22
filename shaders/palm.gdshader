// Palmiers (jalon « Rues vivantes ») : tronc et palmes dans une seule surface.
// Alpha de la couleur du sommet = souplesse : 0 pour le tronc (écorce à
// anneaux), de plus en plus jusqu'au bout des palmes, que le vent balance.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/include/retro.gdshaderinc"
#include "res://shaders/include/detail.gdshaderinc"

global uniform float wetness;

varying vec3 at;
varying float soft;

void vertex() {
	at = VERTEX;
	soft = COLOR.a;
	vec3 base = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.1 + base.x * 0.13 + base.z * 0.19;
	float swing = soft * soft * 0.34;
	VERTEX.y += swing * (sin(t * 1.7 + at.x * 1.3 + at.z * 1.1) * 0.8);
	VERTEX.x += swing * (0.4 + 0.6 * sin(t));
	VERTEX.z += swing * 0.6 * sin(t * 1.3 + 1.0);
	RETRO_VERTEX
}

void fragment() {
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float close = d_near(-VERTEX.z, 45.0);
	vec3 c = COLOR.rgb;
	if (soft < 0.02) {
		// Écorce : fibres en long, taches de lichen.
		float fibre = d_hash(floor(vec2(atan(at.z, at.x) * 9.0, at.y * 5.0)));
		c *= 1.0 + close * 0.24 * (fibre - 0.5);
		c = mix(c, vec3(0.42, 0.42, 0.36), 0.35 * smoothstep(0.62, 0.8, d_noise(vec2(at.x + at.z, at.y) * 2.3)));
		ROUGHNESS = 0.95;
	} else {
		// Folioles : rayures claires et sombres, bouts jaunis.
		float stripe = d_hash(floor(vec2(length(at.xz) * 9.0, at.y * 3.0)));
		c *= 1.0 + close * 0.22 * (stripe - 0.5);
		c = mix(c, vec3(0.62, 0.55, 0.2), smoothstep(0.86, 1.0, soft) * 0.45);
		// La lumière traverse un peu la palme.
		if (!FRONT_FACING) {
			c *= 0.82;
		}
		ROUGHNESS = 0.62;
	}
	ALBEDO = c * (1.0 - 0.2 * clamp(wetness, 0.0, 1.0));
	AO = d_sky(up);
}

#include "res://shaders/include/lighting.gdshaderinc"
