// Matériau des objets modélisés en code (voitures, palmiers, accessoires) :
// la couleur vient des sommets. Les feux (emission_energy > 0) ne s'allument
// que si l'instance a `lights_on` à 1 (voiture conduite, de nuit).
shader_type spatial;
render_mode cull_back;

uniform float roughness = 0.8;
uniform float emission_energy = 0.0;
instance uniform float lights_on = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness;
	EMISSION = COLOR.rgb * emission_energy * lights_on;
}

#include "res://shaders/include/lighting.gdshaderinc"
