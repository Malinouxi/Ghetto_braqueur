// Intérieurs visitables (refaits après la 1.9) : l'éclairage est peint. Une
// carte de lumière vue de dessus (InteriorLight, une bande par étage) donne
// les halos des plafonniers et l'ombre au pied des murs et des meubles ; les
// matières sont devinées à la couleur et à l'étiquette (alpha du sommet) :
// 1 objet, 0,9 mur (plinthe, soubassement, corniche), 0,8 sol (parquet,
// carrelage, moquette), 0,7 plafond (dalles), 0,6 ce qui est allumé.
shader_type spatial;
render_mode cull_back, unshaded;
#include "res://shaders/include/retro.gdshaderinc"
#include "res://shaders/include/detail.gdshaderinc"

// R : lumière / 2 ; G : ombre au sol ; B : hauteur sous plafond / 16.
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 floors = vec4(0.0);
uniform int floor_count = 1;
uniform vec4 wainscot : source_color = vec4(0.4, 0.28, 0.2, 0.0);
uniform vec3 lamp_tint = vec3(1.0, 0.95, 0.86);

varying vec3 at;
varying vec3 face;
varying vec3 eye;

void vertex() {
	at = VERTEX;
	face = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	RETRO_VERTEX
}

vec4 plan(vec2 p, int level) {
	vec2 uv = clamp((p - area.xy) / area.zw, vec2(0.01), vec2(0.99));
	return textureLod(light_map, vec2(uv.x, (uv.y + float(level)) / float(floor_count)), 0.0);
}

void fragment() {
	vec3 n = normalize(face);
	int level = 0;
	for (int i = 1; i < floor_count; i++) {
		if (at.y > floors[i] - 0.06) {
			level = i;
		}
	}
	float rel = at.y - floors[level];
	vec4 map = plan(at.xz + n.xz * 0.35, level);
	float height = max(map.b * 16.0, 2.4);
	float light = map.r * 2.0;
	// Couleurs plus denses que dehors : pas de soleil pour les laver.
	vec3 color = pow(COLOR.rgb, vec3(1.3));
	float dist = length(VERTEX);
	float near = d_near(dist, 26.0);
	vec3 shine = vec3(0.0);
	int tag = int(round(COLOR.a * 10.0));
	bool flat_up = n.y > 0.7;
	if (tag == 8 && flat_up) {
		float high = max(color.r, max(color.g, color.b));
		float low = min(color.r, min(color.g, color.b));
		float chroma = (high - low) / max(high, 0.001);
		vec2 away = at.xz - eye.xz + vec2(0.0001);
		vec2 view_dir = normalize(away);
		float steep = max(eye.y - at.y, 0.3) / max(length(away), 0.3);
		// Ce que le plafond renvoie : la lumière là où le rayon le touche.
		float glow = plan(at.xz + view_dir * min(height / max(steep, 0.12), 9.0), level).r * 2.0;
		float gloss = 0.0;
		if (color.r > 0.3 && color.g < color.r * 0.45 && color.b < color.r * 0.5) {
			// Moquette : grain serré, liseré de peluche.
			color *= 1.0 + 0.1 * d_grain(at.xz, 0.06) * near;
		} else if (chroma > 0.3 && color.r > color.b * 1.25) {
			// Parquet : lames de 16 cm, coupées tous les 1,6 m.
			float lane = floor(at.x / 0.16);
			float cut = at.z / 1.6 + d_hash(vec2(lane, 3.0));
			color *= 0.88 + 0.26 * d_hash(vec2(lane, floor(cut)));
			float seam = max(step(fract(at.x / 0.16), 0.07), step(fract(cut), 0.012));
			color *= 1.0 - 0.38 * seam * near;
			gloss = 0.16;
		} else {
			// Carrelage : carreaux de 50 cm, joints.
			vec2 cell = at.xz / 0.5;
			color *= 0.95 + 0.09 * d_hash(floor(cell));
			vec2 edge = abs(fract(cell) - 0.5);
			color *= 1.0 - 0.3 * step(0.47, max(edge.x, edge.y)) * near;
			gloss = 0.24;
		}
		shine = lamp_tint * gloss * smoothstep(0.75, 1.7, glow) * (1.0 - clamp(steep * 0.5, 0.0, 0.8));
	} else if (tag == 9 && abs(n.y) < 0.5) {
		// Mur : crépi léger, soubassement, plinthe, corniche.
		float along = abs(n.x) > abs(n.z) ? at.z : at.x;
		color *= 0.97 + 0.05 * d_noise(vec2(along, at.y) * 1.7);
		if (wainscot.a > 0.0 && rel < 1.05) {
			vec2 board = vec2(fract(along / 0.9), rel);
			color = mix(color, wainscot.rgb, wainscot.a);
			float frame = step(0.1, board.x) * step(board.x, 0.9) * step(0.24, rel) * step(rel, 0.9);
			float inner = step(0.13, board.x) * step(board.x, 0.87) * step(0.28, rel) * step(rel, 0.86);
			color *= 1.0 - 0.3 * (frame - inner) - 0.06 * inner;
		}
		if (wainscot.a > 0.0) {
			color = mix(color, wainscot.rgb * 1.35 + 0.05, step(1.05, rel) * step(rel, 1.13));
		}
		color = mix(color, color * 0.45, step(rel, 0.14));
		float top = height - rel;
		color *= 1.0 + 0.12 * step(top, 0.16) - 0.22 * step(0.16, top) * step(top, 0.2);
	} else if ((tag == 7 || tag == 8) && n.y < -0.5) {
		// Plafond : dalles de 1,2 m.
		vec2 edge = abs(fract(at.xz / 1.2) - 0.5);
		color *= 1.0 - 0.14 * step(0.485, max(edge.x, edge.y)) * near;
	}
	// Lumière : face, hauteur, halo ; ombre de contact au sol et en bas.
	float side = n.y > 0.5 ? 1.0 : (n.y < -0.5 ? 0.66 : (abs(n.x) > abs(n.z) ? 0.86 : 0.74));
	float shade = mix(1.0, map.g, flat_up ? smoothstep(0.5, 0.0, rel) : 0.35 * smoothstep(0.6, 0.0, rel));
	if (tag == 9) {
		side *= mix(0.86, 1.08, clamp(rel / height, 0.0, 1.0));
	}
	color *= side * light * shade * lamp_tint * 0.8;
	if (tag == 6) {
		// Lampes, néons, vitraux, écrans : leur propre lumière.
		color = pow(clamp(COLOR.rgb * 1.6, vec3(0.0), vec3(1.0)), vec3(1.3));
		shine = vec3(0.0);
	}
	ALBEDO = color + shine * shade;
}
