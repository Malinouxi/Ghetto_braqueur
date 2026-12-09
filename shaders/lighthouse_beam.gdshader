shader_type spatial;
// Faisceau du phare de l'Îlot des Contrebandiers (J7) : deux pinceaux de
// lumière additive, la nuit. Ils tournent ici même (rien à animer sur le
// processeur) ; l'instance a une boîte englobante large (IsletBuilder).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Allumé par JourNuit (groupe des lampadaires).
instance uniform float lights_on = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.9, 0.62);
uniform float energy = 0.8;
// Vitesse de rotation (rad/s).
uniform float speed = 0.8;

void vertex() {
	float a = TIME * speed;
	float c = cos(a);
	float s = sin(a);
	VERTEX.xz = vec2(c * VERTEX.x - s * VERTEX.z, s * VERTEX.x + c * VERTEX.z);
}

void fragment() {
	// UV.x : 0 à la lanterne, 1 au bout du pinceau ; UV.y : en travers.
	float across = abs(UV.y * 2.0 - 1.0);
	float fade = (1.0 - UV.x) * (1.0 - UV.x);
	ALBEDO = color * (energy * fade * (1.0 - across * across) * lights_on);
}
