// Mobilier urbain (jalon « Rues vivantes ») : couleur des sommets, et une
// matière par l'alpha de cette couleur (PropMeshes.TAG_*) : peinture, bois,
// métal, pierre, feuillage. Veines, rouille, coulures et taches sont calculées
// en carrés nets dans le repère de l'objet ; chaque exemplaire a son usure
// (tirée de sa position). Rien à charger, tout s'efface au loin.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/include/retro.gdshaderinc"
#include "res://shaders/include/detail.gdshaderinc"

global uniform float wetness;

varying vec3 at;
varying flat float wear;
varying flat float seed;

void vertex() {
	at = VERTEX;
	seed = d_hash(floor(MODEL_MATRIX[3].xz * 4.0));
	wear = d_hash(floor(MODEL_MATRIX[3].xz * 4.0) + 7.3);
	RETRO_VERTEX
}

void fragment() {
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float close = d_near(-VERTEX.z, 34.0);
	vec3 c = COLOR.rgb;
	float tag = COLOR.a;
	float rough = 0.72;
	float metal = 0.0;
	vec2 side = vec2(at.x + at.z * 1.7, at.y);
	// D'un exemplaire à l'autre, un peu plus clair ou plus passé.
	c *= 0.93 + 0.14 * seed;
	float grain = d_grain(side + at.zx * 0.31, 0.035);
	if (tag > 0.95) {
		// Peinture : éclats qui laissent voir la tôle, plus nombreux en bas.
		float chip = d_noise(side * 9.0 + seed * 40.0) + 0.25 * d_hash(floor(side * 28.0));
		float low = 1.0 - smoothstep(0.0, 0.9, at.y);
		float bare = step(1.2 - 0.2 * wear - 0.13 * low, chip) * close;
		c = mix(c * (1.0 + 0.05 * grain * close), vec3(0.3, 0.17, 0.1), bare * 0.75);
		rough = 0.5;
	} else if (tag > 0.85) {
		// Bois : veines dans la longueur, nœuds.
		float vein = d_hash(vec2(floor((at.x + at.z) * 2.5), floor((at.y * 1.0 + at.z * 0.9) * 46.0)));
		float knot = step(0.965, d_hash(floor(side * 13.0)));
		c *= 1.0 + close * (0.2 * (vein - 0.5) + 0.06 * grain) - 0.3 * knot * close;
		rough = 0.88;
	} else if (tag > 0.75) {
		// Métal : reflet, piqûres de rouille au pied.
		float low = 1.0 - smoothstep(0.05, 1.1, at.y);
		float rust = smoothstep(0.72 - 0.35 * low * wear, 0.95 - 0.3 * low * wear, d_noise(side * 7.0 + seed * 60.0));
		c = mix(c * (1.0 + 0.06 * grain * close), vec3(0.36, 0.19, 0.1), rust * 0.8);
		rough = mix(0.38, 0.9, rust);
		metal = 0.35 * (1.0 - rust);
	} else if (tag > 0.65) {
		// Pierre, béton, terre cuite.
		float spots = d_noise(side * 5.0 + seed * 30.0);
		c *= 0.9 + 0.2 * spots + close * 0.09 * grain;
		rough = 0.95;
	} else if (tag < 0.55) {
		// Lisse : vitre, tissu, plastique souple.
		c *= 1.0 + 0.05 * grain * close;
		rough = 0.45;
	} else {
		// Feuillage et fleurs : taches claires et sombres.
		float leaf = d_hash(floor(at.xz * 11.0) + floor(at.y * 11.0) * 3.7);
		c *= 0.8 + 0.42 * leaf * close + 0.21 * (1.0 - close);
		rough = 0.9;
	}
	// Éclaboussures de la rue au ras du sol.
	float dirt = (1.0 - smoothstep(0.0, 0.32, at.y)) * (0.25 + 0.35 * d_noise(side * 11.0));
	c = mix(c, vec3(0.17, 0.14, 0.11), dirt * 0.7);
	float wet = clamp(wetness, 0.0, 1.0) * smoothstep(0.55, 0.9, up);
	ALBEDO = c * (1.0 - 0.3 * wet);
	AO = d_sky(up);
	ROUGHNESS = mix(rough, 0.22, wet);
	METALLIC = metal;
}

#include "res://shaders/include/lighting.gdshaderinc"
