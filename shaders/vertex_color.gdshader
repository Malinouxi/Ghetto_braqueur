// Matériau des objets modélisés en code (voitures, palmiers, accessoires) :
// la couleur vient des sommets. Les feux (emission_energy > 0) ne s'allument
// que si l'instance a `lights_on` à 1 (voiture conduite, de nuit).
shader_type spatial;
render_mode cull_back;
#include "res://shaders/include/retro.gdshaderinc"
#include "res://shaders/include/detail.gdshaderinc"

uniform float roughness = 0.8;
// Pluie (Weather, J6) : ce qui regarde le ciel est mouillé (trottoirs, toits, capots).
global uniform float wetness;
uniform float emission_energy = 0.0;
instance uniform float lights_on = 0.0;

void vertex() {
	RETRO_VERTEX
}

void fragment() {
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float wet = clamp(wetness, 0.0, 1.0) * smoothstep(0.55, 0.9, up);
	ALBEDO = COLOR.rgb * (1.0 - 0.3 * wet);
	AO = d_sky(up);
	ROUGHNESS = mix(roughness, 0.22, wet);
	EMISSION = COLOR.rgb * emission_energy * lights_on;
}

#include "res://shaders/include/lighting.gdshaderinc"
