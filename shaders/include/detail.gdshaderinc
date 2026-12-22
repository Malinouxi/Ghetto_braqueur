// Détail des surfaces (refonte « Matières ») : grain et taches calculés en
// coordonnées du monde, en carrés nets comme les textures des consoles des
// années 90. Rien à charger ; tout s'efface au loin (sinon ça scintille).

// Hachage sans sinus : stable sur tous les GPU, y compris mobiles.
float d_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Bruit doux (0 à 1), une bosse par unité.
float d_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(d_hash(i), d_hash(i + vec2(1.0, 0.0)), f.x),
			mix(d_hash(i + vec2(0.0, 1.0)), d_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Carrés de `size` m tirés au hasard (−1 à 1).
float d_grain(vec2 p, float size) {
	return d_hash(floor(p / size)) * 2.0 - 1.0;
}

// 1 de près, 0 au-delà de `end` m.
float d_near(float dist, float end) {
	return 1.0 - smoothstep(end * 0.35, end, dist);
}

// Occlusion bon marché : ce qui regarde le sol reçoit moins de ciel que ce
// qui regarde en l'air (`up` = hauteur de la normale dans le monde).
float d_sky(float up) {
	return mix(0.62, 1.0, clamp(up * 0.5 + 0.5, 0.0, 1.0));
}
