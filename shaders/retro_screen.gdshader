// Image 3D rétro (RetroRenderer) : la petite image est agrandie sans flou
// (pixels nets) et ses couleurs ramenées à 32 niveaux par canal (15 bits),
// tramées par une matrice de Bayer 4 × 4 pour que les dégradés du ciel ne
// fassent pas d'escaliers.
shader_type canvas_item;

// Niveaux par canal moins un (31 : 32 niveaux), 0 = pas de réduction.
uniform float levels = 31.0;

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (levels > 0.0) {
		ivec2 px = ivec2(floor(UV * vec2(textureSize(TEXTURE, 0))));
		float t = (BAYER[(px.y & 3) * 4 + (px.x & 3)] + 0.5) / 16.0 - 0.5;
		c.rgb = clamp(floor(c.rgb * levels + 0.5 + t) / levels, 0.0, 1.0);
	}
	COLOR = vec4(c.rgb, 1.0);
}
