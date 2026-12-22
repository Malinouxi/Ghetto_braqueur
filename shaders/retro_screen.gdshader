// Image 3D rétro (RetroRenderer) : la petite image est agrandie sans flou
// (pixels nets) et ses couleurs ramenées à 32 niveaux par canal (15 bits),
// tramées par une matrice de Bayer 4 × 4 pour que les dégradés du ciel ne
// fassent pas d'escaliers.
shader_type canvas_item;

// Niveaux par canal moins un (31 : 32 niveaux), 0 = pas de réduction.
uniform float levels = 31.0;
// Étalonnage (refonte « Matières ») : couleurs plus franches, ombres violettes,
// coins un peu plus sombres. Fait ici : cette passe existe de toute façon.
// 0 : déjà fait par l'environnement (réglage « Lueur »).
uniform float grade = 1.0;
uniform float vignette = 0.13;

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float luma = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, mix(vec3(luma), c.rgb, 1.16), grade);
	c.rgb = mix(c.rgb, c.rgb * c.rgb * (3.0 - 2.0 * c.rgb), 0.22 * grade);
	c.rgb += vec3(0.018, 0.0, 0.035) * (1.0 - smoothstep(0.0, 0.5, luma)) * grade;
	vec2 corner = UV - 0.5;
	c.rgb *= 1.0 - vignette * smoothstep(0.18, 0.55, dot(corner, corner) * 1.2);
	if (levels > 0.0) {
		ivec2 px = ivec2(floor(UV * vec2(textureSize(TEXTURE, 0))));
		float t = (BAYER[(px.y & 3) * 4 + (px.x & 3)] + 0.5) / 16.0 - 0.5;
		c.rgb = clamp(floor(c.rgb * levels + 0.5 + t) / levels, 0.0, 1.0);
	}
	COLOR = vec4(c.rgb, 1.0);
}
