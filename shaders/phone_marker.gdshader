// Pastille « téléphone » au-dessus d'un témoin qui court appeler la police :
// disque jaune, combiné noir, anneau rouge qui se remplit pendant l'appel.
// Toujours face à la caméra, visible à travers les murs, même taille à l'écran
// au-delà de 9 m.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;

instance uniform float progress = 0.0;
instance uniform float alpha = 1.0;

const vec3 YELLOW = vec3(1.0, 0.84, 0.15);
const vec3 DARK = vec3(0.07, 0.04, 0.1);
const vec3 RED = vec3(1.0, 0.12, 0.18);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	float d = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	VERTEX *= clamp(d * 0.11, 0.9, 14.0);
}

float capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - r;
}

vec2 arc(vec2 o, float radius, float deg) {
	float a = radians(deg);
	return o + vec2(cos(a), sin(a)) * radius;
}

// Combiné de téléphone : une poignée en arc et deux écouteurs plats aux bouts.
float handset(vec2 p) {
	float c = 0.7071;
	p = vec2(c * p.x - c * p.y, c * p.x + c * p.y);
	vec2 o = vec2(0.3, 0.0);
	float r = 0.52;
	float d = 1e3;
	float previous = 135.0;
	for (int i = 1; i <= 4; i++) {
		float next = 135.0 + float(i) * 22.5;
		d = min(d, capsule(p, arc(o, r, previous), arc(o, r, next), 0.1));
		previous = next;
	}
	for (int k = 0; k < 2; k++) {
		float deg = k == 0 ? 135.0 : 225.0;
		vec2 end = arc(o, r, deg);
		vec2 inward = normalize(o - end);
		vec2 along = vec2(-inward.y, inward.x);
		vec2 mid = end + inward * 0.1;
		d = min(d, capsule(p, mid - along * 0.14, mid + along * 0.14, 0.15));
	}
	return d;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	float aa = fwidth(r) * 1.2;
	vec3 col = YELLOW;
	// Anneau : sombre, rouge sur la partie de l'appel déjà passée (sens horaire depuis le haut).
	float ring = smoothstep(0.74 - aa, 0.74, r);
	float turn = fract(atan(p.x, p.y) / 6.2831853 + 1.0);
	vec3 ring_col = turn < progress ? RED : DARK;
	col = mix(col, ring_col, ring);
	float glyph = 1.0 - smoothstep(-aa, aa, handset(p * 0.92));
	col = mix(col, DARK, glyph * (1.0 - ring));
	ALBEDO = col;
	ALPHA = (1.0 - smoothstep(1.0 - aa, 1.0, r)) * alpha;
}
