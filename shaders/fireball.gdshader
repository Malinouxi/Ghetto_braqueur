// Boule de feu pixelisée (refonte « Rétro ») : un carré tourné vers la
// caméra, dessiné en gros pixels (`pixels` par côté) comme une image de jeu
// des années 90 : flammes jaunes au cœur, orange puis rouges, fumée noire à
// la fin. `age` va de 0 (éclair) à 1 (fumée dissipée).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform float age = 0.0;
instance uniform float seed = 0.0;
uniform float pixels = 18.0;

void vertex() {
	// Toujours face à la caméra, sans pencher.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (floor(UV * pixels) + 0.5) / pixels * 2.0 - 1.0;
	float t = clamp(age, 0.0, 1.0);
	// La boule grossit vite puis monte en fumée.
	p.y -= t * 0.35;
	float n = noise(p * 3.0 + vec2(seed * 17.0, -t * 4.0)) * 0.45 + noise(p * 7.0 - vec2(0.0, t * 6.0)) * 0.25;
	float radius = mix(0.35, 0.95, sqrt(t)) * (0.75 + n);
	float r = length(p * vec2(1.0, 0.9));
	if (r > radius) {
		discard;
	}
	float heat = (1.0 - r / radius) * (1.0 - t * 1.2) + n * 0.3;
	vec3 color;
	if (heat > 0.65) {
		color = vec3(1.0, 0.95, 0.55);
	} else if (heat > 0.42) {
		color = vec3(1.0, 0.62, 0.1);
	} else if (heat > 0.2) {
		color = vec3(0.86, 0.2, 0.04);
	} else {
		color = vec3(0.12, 0.1, 0.1);
	}
	// Fin : des trous dans la fumée (pixels qui s'éteignent).
	if (hash(floor(UV * pixels) + seed) < smoothstep(0.55, 1.0, t)) {
		discard;
	}
	ALBEDO = color;
	ALPHA = 1.0;
}
