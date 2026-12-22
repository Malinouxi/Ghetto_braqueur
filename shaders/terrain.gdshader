// Terrain de l'île : couleurs par sommet (sol, quartier) et ombrage plat
// « low poly » : la normale de chaque facette est recalculée à partir des
// dérivées de la position, sans dupliquer les sommets.
// Matière (refonte « Matières ») devinée à la couleur : brins et touffes dans
// l'herbe, grain, rides et cailloux dans le sable et la terre, dalles usées
// sur le gris, strates sur les pentes raides.
shader_type spatial;
render_mode cull_back;

#define LIGHT_NO_SPECULAR
#include "res://shaders/include/detail.gdshaderinc"

// Pluie (Weather, J6) : la terre et le sable foncent quand c'est mouillé.
global uniform float wetness;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	// Toujours tournée vers la caméra (les faces arrière ne sont pas dessinées).
	if (dot(n, VERTEX) > 0.0) {
		n = -n;
	}
	NORMAL = n;
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	vec3 col = COLOR.rgb;
	vec2 p = world_pos.xz;
	float dist = length(VERTEX);
	float close = d_near(dist, 45.0);
	float mid = d_near(dist, 260.0);
	float grass = smoothstep(0.015, 0.09, col.g - max(col.r, col.b));
	float warm = smoothstep(0.03, 0.14, col.r - col.b) * (1.0 - grass);
	// Grandes taches : l'herbe sèche par endroits, le sable se tasse.
	float patches = d_noise(p * 0.055) * 0.65 + d_noise(p * 0.21) * 0.35 - 0.5;
	vec3 dry = mix(vec3(1.0), vec3(1.28, 1.08, 0.72), grass);
	col *= mix(vec3(1.0), patches > 0.0 ? dry : vec3(0.72, 0.82, 0.8), abs(patches) * mix(0.55, 1.1, grass) * mix(0.35, 1.0, mid));
	if (mid > 0.0) {
		// Touffes d'herbe (0,5 m) et brins (0,12 m, étirés).
		float tuft = d_grain(p, 0.5) * mid * 0.5 + d_grain(p * vec2(1.0, 0.45), 0.12) * close;
		col *= 1.0 + grass * 0.13 * tuft;
		// Sable et terre : grain, rides du vent, cailloux.
		float ripple = sin(p.x * 1.9 + p.y * 3.1 + d_noise(p * 0.4) * 7.0);
		col *= 1.0 + warm * (0.05 * d_grain(p, 0.14) * close + 0.03 * ripple * mid * 0.7);
		col *= 1.0 - warm * 0.3 * step(0.988, d_hash(floor(p / 0.16) + 71.0)) * close;
		// Le reste (béton, roche) : grain et salissures.
		float grey = (1.0 - grass) * (1.0 - warm);
		col *= 1.0 + grey * (0.055 * d_grain(p, 0.2) * close + 0.05 * d_grain(p, 1.0) * mid);
	}
	// Pentes raides : strates sombres.
	float steep = smoothstep(0.86, 0.62, up);
	col *= 1.0 - steep * (0.16 + 0.12 * step(0.5, fract(world_pos.y * 0.45 + d_noise(p * 0.08) * 1.6)));
	ALBEDO = col * (1.0 - 0.2 * clamp(wetness, 0.0, 1.0));
	AO = d_sky(up);
	ROUGHNESS = 0.95;
}

#include "res://shaders/include/lighting.gdshaderinc"
