// Grillage des clôtures : mailles en losange dessinées dans le shader, sur des
// panneaux verticaux (abscisse le long du panneau, comme les fenêtres des
// immeubles). De loin, les mailles deviennent un tramage régulier : le
// grillage reste à moitié transparent au lieu de scintiller.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/include/retro.gdshaderinc"

#define LIGHT_NO_SPECULAR

uniform vec3 wire_color : source_color = vec3(0.52, 0.54, 0.55);
// Pas des mailles (m).
uniform float mesh_size = 0.11;
// Demi-épaisseur du fil, en fraction de maille.
uniform float wire = 0.09;

varying vec2 plane;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	plane = vec2(dot(world.xz, vec2(-n.z, n.x)), world.y);
	RETRO_VERTEX
}

void fragment() {
	vec2 p = plane / mesh_size;
	vec2 diag = vec2(p.x + p.y, p.x - p.y);
	// Distance au fil le plus proche, dans chaque diagonale.
	vec2 dist = 0.5 - abs(fract(diag) - 0.5);
	vec2 fw = max(fwidth(diag), vec2(1e-4));
	vec2 sharp = 1.0 - smoothstep(vec2(wire) - fw, vec2(wire) + fw, dist);
	float cover = max(sharp.x, sharp.y);
	// Couverture moyenne quand les mailles sont plus petites qu'un pixel.
	float mean = 1.0 - (1.0 - 2.0 * wire) * (1.0 - 2.0 * wire);
	cover = mix(cover, mean, clamp(max(fw.x, fw.y) * 1.5 - 0.5, 0.0, 1.0));
	// Tramage stable à l'écran (bruit à gradient entrelacé).
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (cover < dither * 0.98 + 0.01) {
		discard;
	}
	ALBEDO = wire_color;
	ROUGHNESS = 0.6;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

#include "res://shaders/include/lighting.gdshaderinc"
