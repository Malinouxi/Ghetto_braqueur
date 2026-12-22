// Carrosserie des voitures (J9) : comme vertex_color.gdshader (couleur des
// sommets, feux allumés par `lights_on`, pluie), plus les dégâts visibles
// (creux, pare-chocs arrachés, brûlé : include/vehicle_damage.gdshaderinc).
// À part pour ne pas donner ces paramètres d'instance à toute la ville.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/include/retro.gdshaderinc"
#include "res://shaders/include/detail.gdshaderinc"

uniform float roughness = 0.8;
global uniform float wetness;
uniform float emission_energy = 0.0;
instance uniform float lights_on = 0.0;

#include "res://shaders/include/vehicle_damage.gdshaderinc"

varying vec3 v_local;

void vertex() {
	VERTEX = damaged_vertex(VERTEX);
	v_local = VERTEX;
	RETRO_VERTEX
}

void fragment() {
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float wet = clamp(wetness, 0.0, 1.0) * smoothstep(0.55, 0.9, up);
	ALBEDO = scorched(COLOR.rgb, v_local) * (1.0 - 0.3 * wet);
	AO = d_sky(up);
	ROUGHNESS = mix(mix(roughness, 0.95, scorch), 0.22, wet);
	EMISSION = COLOR.rgb * emission_energy * lights_on * (1.0 - scorch);
}

#include "res://shaders/include/lighting.gdshaderinc"
