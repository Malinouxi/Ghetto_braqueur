// Dégâts visibles d'une voiture (J9, voir VehicleDamage) :
// - quatre creux (`dent_a` à `dent_d` : centre dans le repère du modèle,
//   profondeur en w ; 0 = rien) : les sommets autour sont enfoncés vers
//   l'axe de la voiture, un peu froissés ;
// - pare-chocs arrachés (`cut_z` : avant, arrière ; 0 = en place) : ce qui
//   dépasse est ramené à plat ;
// - carrosserie brûlée (`scorch`, 0 à 1) : noircie, mate.
instance uniform vec4 dent_a = vec4(0.0);
instance uniform vec4 dent_b = vec4(0.0);
instance uniform vec4 dent_c = vec4(0.0);
instance uniform vec4 dent_d = vec4(0.0);
instance uniform vec2 cut_z = vec2(0.0);
instance uniform float scorch = 0.0;

vec3 dent_offset(vec3 v, vec4 d) {
	if (d.w <= 0.0) {
		return vec3(0.0);
	}
	float r = 0.55 + d.w * 1.6;
	float f = 1.0 - smoothstep(0.0, r, distance(v, d.xyz));
	vec3 inward = normalize(vec3(-d.x, -0.35, -d.z) + vec3(0.0, 0.0, 0.0001));
	float crumple = 1.0 + 0.35 * sin(dot(v, vec3(17.0, 23.0, 13.0)));
	return inward * d.w * f * f * crumple;
}

vec3 damaged_vertex(vec3 v) {
	if (cut_z.x > 0.0) {
		v.z = max(v.z, -cut_z.x);
	}
	if (cut_z.y > 0.0) {
		v.z = min(v.z, cut_z.y);
	}
	if (dent_a.w + dent_b.w + dent_c.w + dent_d.w > 0.0) {
		v += dent_offset(v, dent_a) + dent_offset(v, dent_b) + dent_offset(v, dent_c) + dent_offset(v, dent_d);
	}
	return v;
}

// Noirci, avec des traînées de rouille et de suie (bruit doux, pas de damier).
vec3 scorched(vec3 albedo, vec3 v) {
	if (scorch <= 0.0) {
		return albedo;
	}
	float n = 0.5 + 0.25 * sin(v.x * 7.1 + v.y * 3.3) * sin(v.z * 5.3 - v.y * 4.7)
			+ 0.25 * sin(v.x * 17.0 + v.z * 13.0);
	vec3 soot = mix(vec3(0.03, 0.027, 0.025), vec3(0.1, 0.05, 0.025), smoothstep(0.8, 1.0, n));
	return mix(albedo, soot, scorch * 0.96);
}
