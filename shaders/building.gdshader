// Bâtiments « maquette » : une boîte par bâtiment (MultiMesh), avec fenêtres
// dessinées en coordonnées du monde, toit plus sombre, et fenêtres allumées
// au hasard la nuit.
// INSTANCE_CUSTOM : r = taille des fenêtres (+ 2 : fenêtres aussi au
// rez-de-chaussée, bâtiment sans vitrine), g = graine, b = altitude du sol,
// a = altitude du toit. Alpha de la couleur d'instance = saleté du quartier
// (ZoneData.grime) : dose du crépi taché sur les murs.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/include/retro.gdshaderinc"

global uniform float night;
// Crépi taché en gris (0,5 = couleur inchangée), un motif tous les WALL_TILE m.
// Pixels nets, comme les textures des consoles de 1999.
uniform sampler2D wall_grime : filter_nearest_mipmap, repeat_enable, hint_default_white;
const float WALL_TILE = 6.0;

varying vec3 world_pos;
varying vec3 world_normal;
// « flat » : la même valeur exacte sur toute la face. Interpolée, elle varie
// d'un chouïa d'un pixel à l'autre, et le hachage transforme ce chouïa en
// fenêtres rayées.
varying flat vec4 custom;
// Réflectance (vitres plus brillantes que les murs), passée à light().
varying float reflectance;

// Hachage sans sinus (stable sur tous les GPU, y compris mobiles).
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	custom = INSTANCE_CUSTOM;
	RETRO_VERTEX
}

void fragment() {
	vec3 base = COLOR.rgb;
	float lit = 0.0;
	float glass = 0.0;
	// r ≥ 2 : rez-de-chaussée d'habitation (pas de vitrine) : fenêtres dès le
	// premier niveau et pas de bande sombre au pied.
	bool ground_windows = custom.r >= 2.0;
	float win = ground_windows ? custom.r - 2.0 : custom.r;
	vec2 tangent = normalize(vec2(-world_normal.z, world_normal.x));
	float along = dot(world_pos.xz, tangent);
	float grime = COLOR.a;
	if (world_normal.y <= 0.5 && grime > 0.0) {
		float stain = texture(wall_grime, vec2(along, -world_pos.y) / WALL_TILE).r * 2.0;
		base *= mix(1.0, stain, grime * 0.85);
	}
	vec3 col = base;
	if (world_normal.y > 0.5) {
		col = base * 0.72;
	} else if (win > 0.0) {
		float up = world_pos.y - custom.b;
		vec2 cell = vec2(along / 3.6, up / 3.2);
		vec2 f = fract(cell);
		vec2 id = floor(cell) + vec2(custom.g * 97.0, 0.0);
		float margin = mix(0.4, 0.12, win);
		// Étage entier ou rien : couper au milieu d'une fenêtre laissait un
		// liseré de vitre au-dessus de la bande sombre (bas « masqué »).
		float first_floor = ground_windows ? 0.0 : 1.0;
		bool inside = f.x > margin && f.x < 1.0 - margin && f.y > 0.3 && f.y < 0.85
				&& cell.y >= first_floor && up > 0.4 && world_pos.y < custom.a - 1.0;
		if (inside) {
			glass = 1.0;
			float sky = clamp(world_normal.y + 0.5, 0.0, 1.0);
			col = mix(vec3(0.1, 0.14, 0.2), vec3(0.42, 0.55, 0.7), 0.3 + 0.2 * hash(id));
			// Reflets peints (refonte « Rétro ») : ciel plus clair en haut de
			// la vitre, et une bande en biais qui court d'une fenêtre à l'autre.
			float sheen = (f.y - 0.3) / 0.55;
			float band = fract((along + up * 0.8) / 11.0 + custom.g);
			float streak = step(band, 0.09) + 0.5 * step(0.14, band) * step(band, 0.17);
			vec3 sky_tint = mix(vec3(1.0, 0.82, 0.9), vec3(0.45, 0.3, 0.62), night);
			col = mix(col, sky_tint, clamp(0.12 * sheen + 0.45 * streak, 0.0, 0.6));
			lit = step(0.5, hash(id + 0.37)) * night;
			col = mix(col, vec3(1.0, 0.82, 0.5), lit);
		}
		// Bande sombre au pied (porches, vitrines).
		if (!ground_windows && up < 2.5 && up > 0.4) {
			col = mix(col, base * 0.55, 0.6);
		}
	}
	ALBEDO = col;
	EMISSION = col * lit * 1.4;
	ROUGHNESS = mix(0.85, 0.45, glass);
	SPECULAR = mix(0.12, 0.5, glass);
	reflectance = 0.08 * SPECULAR;
}

#define LIGHT_F0 vec3(reflectance)
#include "res://shaders/include/lighting.gdshaderinc"
