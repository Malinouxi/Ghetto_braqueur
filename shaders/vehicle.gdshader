// Carrosserie des voitures (J9) : comme vertex_color.gdshader (couleur des
// sommets, feux allumés par `lights_on`, pluie), plus les dégâts visibles
// (creux, pare-chocs arrachés, brûlé : include/vehicle_damage.gdshaderinc).
// À part pour ne pas donner ces paramètres d'instance à toute la ville.
//
// L'alpha de la couleur dit la matière (BlenderModel.finish_of) : 1 = mate
// (plastique, pneus, sièges), 0,5 = laque (la peinture), 0 = chrome. Laque et
// chromes portent un reflet peint du ciel et de la ville (reflection.gdshaderinc).
shader_type spatial;
render_mode cull_back;
#include "res://shaders/include/retro.gdshaderinc"
#include "res://shaders/include/detail.gdshaderinc"

uniform float roughness = 0.8;
global uniform float wetness;
global uniform float night;
uniform float emission_energy = 0.0;
instance uniform float lights_on = 0.0;

#include "res://shaders/include/vehicle_damage.gdshaderinc"
#include "res://shaders/include/reflection.gdshaderinc"

varying vec3 v_local;
varying vec3 v_rest;

void vertex() {
	v_rest = VERTEX;
	VERTEX = damaged_vertex(VERTEX);
	v_local = VERTEX;
	RETRO_VERTEX
}

void fragment() {
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float up = n.y;
	float wet = clamp(wetness, 0.0, 1.0) * smoothstep(0.55, 0.9, up);
	float clean = 1.0 - scorch;
	float chrome = (1.0 - smoothstep(0.1, 0.3, COLOR.a)) * clean;
	float gloss = (1.0 - smoothstep(0.6, 0.8, COLOR.a)) * clean;
	float facing = dot(NORMAL, VIEW);
	float near = d_near(length(VERTEX), 40.0);

	// Poussière de la rue au bas de caisse, lavée par la pluie.
	float dust = (1.0 - smoothstep(0.12, 0.62, v_rest.y + 0.12 * d_noise(v_rest.zy * 7.0 + v_rest.x)))
			* step(0.02, v_rest.y) * (1.0 - 0.7 * wetness) * clean * (1.0 - 0.8 * chrome);
	vec3 base = mix(COLOR.rgb, COLOR.rgb * 0.45 + vec3(0.13, 0.105, 0.08), 0.5 * dust);
	base = scorched(base, v_local) * (1.0 - 0.3 * wet);

	vec3 glow = vec3(0.0);
	if (gloss > 0.0) {
		vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		vec3 world = painted_world(r, at);
		float part = mix(mirror(facing, 0.06) * 0.85, 0.95, chrome) * (1.0 - 0.6 * dust);
		// Sur les chromes, le reflet prend la couleur du métal.
		glow = world * mix(vec3(1.0), COLOR.rgb, chrome) * part * gloss;
		base *= 1.0 - part * gloss * 0.9;
	} else if (emission_energy > 0.0) {
		// Verre des phares et des feux : strié, comme sur les vraies optiques.
		float rib = step(0.5, fract((v_rest.x + v_rest.z) * 26.0));
		base *= mix(1.0, 0.72 + 0.4 * rib, near);
	}
	ALBEDO = base;
	AO = d_sky(up);
	ROUGHNESS = mix(mix(mix(roughness, 0.95, scorch), 0.3, gloss), 0.22, wet);
	EMISSION = COLOR.rgb * emission_energy * lights_on * clean + glow;
}

#include "res://shaders/include/lighting.gdshaderinc"
