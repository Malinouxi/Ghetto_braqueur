// Éclairage du jeu : diffus de Lambert + reflet GGX, calculés en pleine précision.
//
// Pourquoi ne pas garder l'éclairage par défaut de Godot ? Sur téléphone (rendu
// Mobile en demi-précision), il calcule normalize(VIEW + LIGHT). Quand on
// regarde pile vers le soleil à travers un objet, VIEW + LIGHT est nul, le
// pixel devient NaN et s'affiche en noir : un « soleil noir » sur les immeubles.
// Une fonction light() maison est exécutée en pleine précision, et on protège
// le demi-vecteur.
//
// À définir avant l'include, si besoin :
//   LIGHT_NO_SPECULAR : pas de reflet du soleil (sol, routes) ;
//   LIGHT_F0 : réflectance à incidence normale (vec3), 0.04 par défaut.
#ifndef LIGHT_F0
#define LIGHT_F0 vec3(0.04)
#endif

void light() {
	float n_dot_l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 incoming = ATTENUATION * LIGHT_COLOR;
	DIFFUSE_LIGHT += n_dot_l * incoming / PI;
#ifndef LIGHT_NO_SPECULAR
	vec3 h = VIEW + LIGHT;
	float h_len2 = dot(h, h);
	if (n_dot_l > 0.0 && h_len2 > 1e-6) {
		vec3 half_dir = h * inversesqrt(h_len2);
		float n_dot_h = clamp(dot(NORMAL, half_dir), 0.0, 1.0);
		float l_dot_h = clamp(dot(LIGHT, half_dir), 0.0, 1.0);
		float a = max(ROUGHNESS * ROUGHNESS, 0.01);
		float a2 = a * a;
		float d = n_dot_h * n_dot_h * (a2 - 1.0) + 1.0;
		float distribution = a2 / (PI * d * d);
		// Visibilité de Kelemen : bon marché et sans division par NdotV.
		float visibility = 0.25 / max(l_dot_h * l_dot_h, 0.05);
		vec3 f0 = mix(LIGHT_F0, ALBEDO, METALLIC);
		vec3 fresnel = f0 + (1.0 - f0) * pow(1.0 - l_dot_h, 5.0);
		SPECULAR_LIGHT += min(distribution * visibility, 100.0) * fresnel * n_dot_l * incoming * SPECULAR_AMOUNT;
	}
#endif
}
