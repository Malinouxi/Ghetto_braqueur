shader_type spatial;
// Vitres teintées (voitures, vitrines des supérettes) : on voit au travers.
// Brisées autour d'un point (`shatter` : centre dans le repère du maillage et
// rayon, voir Vehicle.shatter_glass et ShopSite.shatter) : un trou au milieu,
// des éclats fendillés de blanc sur les bords.
render_mode blend_mix, depth_draw_opaque, cull_back;
#include "res://shaders/include/retro.gdshaderinc"

uniform float opacity = 0.45;
global uniform float night;
instance uniform vec4 shatter = vec4(0.0, 0.0, 0.0, -1.0);

// Les vitres des voitures suivent les creux de la carrosserie (J9).
#include "res://shaders/include/vehicle_damage.gdshaderinc"
#include "res://shaders/include/reflection.gdshaderinc"

varying vec3 v_local;

void vertex() {
	VERTEX = damaged_vertex(VERTEX);
	v_local = VERTEX;
	RETRO_VERTEX
}

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

void fragment() {
	ALBEDO = scorched(COLOR.rgb, v_local);
	ALPHA = mix(opacity, 0.95, scorch);
	// Reflet peint : le ciel et la ville, plus forts en rasant, et une bande
	// claire en biais (refonte « Rétro »).
	vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float part = mirror(dot(NORMAL, VIEW), 0.2) * (1.0 - scorch);
	float band = fract(v_local.x * 0.4 + v_local.y * 0.65 + v_local.z * 0.25);
	float streak = (step(band, 0.1) + 0.5 * step(0.13, band) * step(band, 0.16)) * (1.0 - scorch);
	vec3 glow = painted_world(r, at) * (part + 0.22 * streak);
	ALPHA = min(ALPHA + (1.0 - ALPHA) * (part * 0.8 + 0.12 * streak), 1.0);
	EMISSION = glow;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	if (shatter.w > 0.0) {
		float d = distance(v_local, shatter.xyz) / shatter.w;
		if (d < 1.0) {
			// Éclats : cellules de Voronoï d'une douzaine de centimètres.
			vec3 p = v_local * 7.0;
			vec3 cell = floor(p);
			float best = 8.0;
			float second = 8.0;
			vec3 id = cell;
			for (int x = -1; x <= 1; x++) {
				for (int y = -1; y <= 1; y++) {
					for (int z = -1; z <= 1; z++) {
						vec3 c = cell + vec3(float(x), float(y), float(z));
						float dd = length(p - c - hash3(c));
						if (dd < best) {
							second = best;
							best = dd;
							id = c;
						} else if (dd < second) {
							second = dd;
						}
					}
				}
			}
			// Près de l'impact presque tout est tombé ; au bord, il en reste.
			if (hash3(id + 17.0).x > smoothstep(0.25, 1.0, d)) {
				discard;
			}
			if (second - best < 0.09) {
				EMISSION *= 0.3;
				ALBEDO = vec3(0.9, 0.93, 0.95);
				ALPHA = 0.9;
			} else {
				ALPHA = opacity + 0.15;
			}
		}
	}
}

#include "res://shaders/include/lighting.gdshaderinc"
