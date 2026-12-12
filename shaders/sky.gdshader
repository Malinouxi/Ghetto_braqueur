// Ciel des années 80 (refonte « Rétro », DayNight) : dégradé en trois teintes
// (horizon, bande rose au-dessus, haut du ciel), grand soleil rétro rayé de
// bandes horizontales quand il est bas, coupé par l'horizon, étoiles la nuit.
// Les reflets (passe du cubemap) n'ont que le dégradé : plus doux.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.2, 0.45, 0.9);
uniform vec3 band_color : source_color = vec3(0.6, 0.75, 0.95);
uniform vec3 horizon_color : source_color = vec3(0.85, 0.88, 0.95);
uniform vec3 ground_horizon : source_color = vec3(0.85, 0.88, 0.95);
uniform vec3 ground_bottom : source_color = vec3(0.4, 0.6, 0.85);
// Direction vers le soleil (monde), sa couleur et sa visibilité (0 à 1).
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color : source_color = vec3(1.0);
uniform float sun_visible = 1.0;
// 0 = soleil haut (petit disque blanc), 1 = soleil couchant (grand, rayé).
uniform float sunset = 0.0;
uniform float stars = 0.0;

float star_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col;
	if (d.y >= 0.0) {
		float low = mix(0.14, 0.24, sunset);
		col = mix(horizon_color, band_color, smoothstep(0.0, low, d.y));
		col = mix(col, top_color, smoothstep(low * 0.6, 0.65, d.y));
	} else {
		col = mix(ground_horizon, ground_bottom, smoothstep(0.0, 0.25, -d.y));
	}
	if (!AT_CUBEMAP_PASS && d.y >= 0.0) {
		vec3 s = normalize(sun_dir);
		float angle = acos(clamp(dot(d, s), -1.0, 1.0));
		float radius = mix(0.045, 0.11, sunset);
		float disc = 1.0 - smoothstep(radius * 0.94, radius, angle);
		// Bandes rétro dans la moitié basse, de plus en plus larges vers le bas.
		float dy = (d.y - s.y) / radius;
		if (dy < 0.05) {
			float gap = clamp(-dy, 0.0, 1.0) * 0.55 * sunset;
			disc *= step(gap, fract(dy * 4.5));
		}
		// Dégradé du disque : jaune en haut, rose en bas au couchant.
		vec3 hot = mix(vec3(1.0, 0.98, 0.9), vec3(1.0, 0.78, 0.12), sunset);
		vec3 warm = mix(vec3(1.0, 0.95, 0.85), vec3(1.0, 0.08, 0.42), sunset);
		vec3 disc_col = mix(warm, hot, clamp(dy * 0.5 + 0.5, 0.0, 1.0)) * mix(1.8, 0.8, sunset);
		float halo = exp(-angle * mix(14.0, 5.0, sunset)) * mix(0.35, 0.6, sunset);
		col += sun_color * halo * sun_visible;
		col = mix(col, disc_col, disc * sun_visible);
		if (stars > 0.0) {
			vec3 cell = floor(d * 220.0);
			float h = star_hash(cell);
			float twinkle = step(0.9975, h) * smoothstep(0.02, 0.25, d.y);
			col += vec3(0.9, 0.85, 1.0) * twinkle * stars * (0.5 + 0.5 * fract(h * 97.0));
		}
	}
	COLOR = col;
}
