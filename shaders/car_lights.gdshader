// Halos des phares et traînées rouges des feux arrière, la nuit (refonte
// « Rétro »). Un seul maillage par modèle de véhicule (CarLights) :
// - halos (UV2.x = 0 : phare blanc, 1 : feu rouge) : carrés tournés vers la
//   caméra autour de VERTEX (centre de la lampe), UV = coin (-1..1), plus
//   forts quand on regarde la lampe en face ;
// - traînées (UV2.x = 2) : rubans qui partent du feu arrière vers +Z, d'autant
//   plus longs que la voiture roule vite (`trail`), UV.y = 0 au feu, 1 au bout.
// Éteint (`lights_on` à 0) : rien n'est dessiné.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

instance uniform float lights_on = 0.0;
instance uniform float trail = 0.0;
uniform float halo_size = 0.75;
uniform float trail_length = 7.0;

varying float v_kind;
varying float v_face;
varying vec2 v_uv;

void vertex() {
	v_kind = UV2.x;
	v_uv = UV;
	v_face = 1.0;
	if (lights_on < 0.5 || (v_kind > 1.5 && trail < 0.02)) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else if (v_kind < 1.5) {
		vec4 center = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		// La lampe regarde -Z (phare) ou +Z (feu arrière) du véhicule.
		vec3 axis = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, v_kind < 0.5 ? -1.0 : 1.0, 0.0)).xyz);
		v_face = clamp(dot(normalize(-center.xyz), axis), 0.0, 1.0);
		float size = halo_size * (v_kind < 0.5 ? 1.0 : 0.4) * (0.5 + 0.8 * v_face);
		center.xy += UV * size;
		// Un peu vers la caméra : la carrosserie ne le coupe pas.
		center.xyz += normalize(-center.xyz) * 0.35;
		POSITION = PROJECTION_MATRIX * center;
	} else {
		vec3 v = VERTEX + vec3(0.0, 0.0, UV.y * trail * trail_length);
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(v, 1.0));
	}
}

void fragment() {
	float a;
	vec3 color;
	if (v_kind < 1.5) {
		float r = length(v_uv);
		if (r > 1.0) {
			discard;
		}
		// Paliers : un halo « peint », pas un dégradé lisse.
		a = (1.0 - floor(r * 4.0) / 4.0) * (0.15 + 0.85 * v_face) * (v_kind < 0.5 ? 1.0 : 0.6);
		color = v_kind < 0.5 ? vec3(1.0, 0.93, 0.75) : vec3(1.0, 0.08, 0.1);
	} else {
		a = (1.0 - v_uv.y) * 0.8 * (1.0 - abs(v_uv.x));
		color = vec3(1.0, 0.05, 0.08);
	}
	ALBEDO = color;
	ALPHA = clamp(a, 0.0, 1.0);
}
