// Reflets peints (carrosseries, chromes et vitres) : à la place d'une vraie
// carte de réflexion, trop chère, le ciel du moment, une ligne d'immeubles et
// le bitume, comme sur les chromes peints à l'aérographe des années 80.
// `night` doit être déclarée par le shader qui inclut ce fichier.
// Couleurs du ciel : DayNight, à chaque image.
global uniform vec3 sky_high;
global uniform vec3 sky_low;

float r_hash(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

// Ce que reflète un rayon `r` (monde) parti de `at` : la ville défile sur la
// tôle quand la voiture avance.
vec3 painted_world(vec3 r, vec3 at) {
	float turn = atan(r.x, r.z) * 2.2 + (at.x + at.z) * 0.06;
	float block = floor(turn * 2.0);
	float roof = 0.05 + 0.16 * r_hash(block);
	vec3 sky = mix(sky_low * 1.25, sky_high, smoothstep(0.05, 0.75, r.y));
	// La nuit, les enseignes : une rayure rose ou turquoise sur un immeuble sur deux.
	vec3 neon = mix(vec3(1.0, 0.12, 0.5), vec3(0.08, 0.8, 0.9), step(0.5, r_hash(block + 7.0)))
			* step(0.5, r_hash(block + 3.0)) * (smoothstep(0.02, 0.035, r.y) - smoothstep(0.06, 0.075, r.y));
	vec3 town = sky_low * (0.12 + 0.14 * r_hash(block + 1.0)) + neon * night * 0.9;
	vec3 ground = sky_low * mix(0.2, 0.04, smoothstep(0.0, -0.5, r.y));
	return r.y < 0.0 ? ground : mix(town, sky, smoothstep(roof, roof + 0.02, r.y));
}

// Part réfléchie : `base` de face, tout en rasant.
float mirror(float facing, float base) {
	return base + (1.0 - base) * pow(1.0 - clamp(facing, 0.0, 1.0), 5.0);
}
