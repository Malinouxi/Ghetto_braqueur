// Personnages low-poly (héroïne et PNJ).
//
// Pas de squelette : le maillage est fait de pièces rigides (bassin, torse,
// tête, bras, avant-bras, cuisses, tibias) et c'est ce vertex shader qui les
// fait tourner autour de leurs articulations. Le processeur ne calcule aucune
// animation : il envoie seulement 5 nombres par personnage. C'est ce qui permet
// une foule sur téléphone.
//
// Couleur des sommets : r = case de la palette (peau, cheveux, haut...),
// g = os (voir les constantes), b = nuance (0.5 = normale, moins = plus sombre),
// a = matière (1 − CharacterModel.Kind / 255) : visage, mèches, tissu... peints
// dans fragment() d'après la position au repos `rest_pos`, qui suit le corps
// quand il bouge.
// Chaque personnage a sa ligne de couleurs dans la texture `palette`.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/include/retro.gdshaderinc"
#include "res://shaders/include/detail.gdshaderinc"

global uniform float night;

uniform sampler2D palette : source_color, filter_nearest;
// x : phase du pas (radians), y : allure (0 arrêt, 1 marche, 2 course),
// z : pose spéciale (CharacterVisual.Pose) + 64 × la pose d'où elle vient (fondu
// de l'une à l'autre), w : poids de cette pose (0 à 1).
instance uniform vec4 anim = vec4(0.0);
// Partie entière : ligne de la palette ; partie décimale : graine (variations).
instance uniform float look = 0.0;
// Jalon « Vie » (héroïne) : x = inclinaison dans les virages (radians, vers
// sa gauche si positif), y = épaules rentrées dans la foule (0 à 1).
// y négatif : panique, les bras en l'air. z = démarche (0 homme, 1 femme,
// 2 costaud ; + 4 : armé, pas d'attente fantaisiste), w = élan (radians : penche
// en avant quand on démarre, en arrière quand on freine).
instance uniform vec4 body = vec4(0.0);
// Gestes : x = avancement d'un coup (0 à 1, négatif : du poing gauche),
// y = recul de l'arme (0 à 1) ou, négatif, choc encaissé, z = jambes fléchies à
// la réception d'un saut, w = volant (assis) ou vitesse verticale (en l'air).
instance uniform vec4 act = vec4(0.0);

varying vec3 tint;
varying vec3 rest_pos;
varying vec3 rest_normal;
varying flat ivec4 part; // matière, os, ligne de palette, motif du haut
varying flat float grain; // graine du personnage (0 à 1)

// CharacterModel.Kind.
const int FACE_MAN = 1;
const int FACE_WOMAN = 2;
const int HAIR = 3;
const int SKIN = 4;
const int PANTS = 5;
const int TSHIRT = 6;
const int HAWAI = 7;
const int SHIRT = 8;
const int JACKET = 9;
const int TANK = 10;
const int SKIRT = 11;
const int SHOE = 12;
const int CROP = 13;
const int BELTED = 14;

// CharacterLook.Motif.
const int STRIPES = 1;
const int BAND = 2;
const int SUNSET = 3;
const int BOLT = 4;
const int SPLIT = 5;
const int CHECKS = 6;
const int TIE = 7;
const int BADGE = 8;
const int REFLECTIVE = 9;

const int PELVIS = 0;
const int TORSO = 1;
const int HEAD = 2;
const int ARM_L = 3;
const int FOREARM_L = 4;
const int ARM_R = 5;
const int FOREARM_R = 6;
const int THIGH_L = 7;
const int SHIN_L = 8;
const int THIGH_R = 9;
const int SHIN_R = 10;

// Articulations au repos (m). Le personnage regarde vers -Z ; sa droite est
// en +X (côté gauche : x opposé).
const vec3 P_PELVIS = vec3(0.0, 0.92, 0.0);
const vec3 P_WAIST = vec3(0.0, 1.0, 0.0);
const vec3 P_NECK = vec3(0.0, 1.5, 0.0);
const vec3 P_SHOULDER = vec3(0.2, 1.42, 0.0);
const vec3 P_ELBOW = vec3(0.225, 1.16, 0.0);
const vec3 P_HIP = vec3(0.09, 0.9, 0.0);
const vec3 P_KNEE = vec3(0.095, 0.5, 0.0);
const vec3 MIRROR = vec3(-1.0, 1.0, 1.0);

// Angles en radians. Bras et jambes : x = balancement vers l'avant,
// y = écartement vers l'extérieur. Coudes : flexion. Genoux : négatif = plié.
struct Pose {
	vec3 lift;
	vec3 pelvis;
	vec3 torso; // x penché, y tourné, z de côté
	vec2 head;
	vec2 arm_l;
	vec2 arm_r;
	vec2 hip_l;
	vec2 hip_r;
	vec4 bends; // coude gauche, coude droit, genou gauche, genou droit
	vec2 feet; // chevilles : gauche, droite (positif : pointe levée)
};

mat3 rot_x(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
}

mat3 rot_y(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
}

mat3 rot_z(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0));
}

Pose rest() {
	Pose p;
	p.lift = vec3(0.0);
	p.pelvis = vec3(0.0);
	p.torso = vec3(0.0);
	p.head = vec2(0.0);
	p.arm_l = vec2(0.0, 0.08);
	p.arm_r = vec2(0.0, 0.08);
	p.hip_l = vec2(0.0);
	p.hip_r = vec2(0.0);
	p.bends = vec4(0.12, 0.12, -0.04, -0.04);
	p.feet = vec2(0.0);
	return p;
}

// Poses du haut du corps (viser, frapper) : les jambes gardent la marche.
const int FIRST_UPPER_POSE = 15;
const int LAST_UPPER_POSE = 18;
const int RELOAD = 28;

bool is_upper(int id) {
	return (id >= FIRST_UPPER_POSE && id <= LAST_UPPER_POSE) || id == RELOAD;
}

Pose mix_upper(Pose a, Pose b, float t) {
	Pose p = a;
	p.torso = mix(a.torso, b.torso, t);
	p.head = mix(a.head, b.head, t);
	p.arm_l = mix(a.arm_l, b.arm_l, t);
	p.arm_r = mix(a.arm_r, b.arm_r, t);
	p.bends.xy = mix(a.bends.xy, b.bends.xy, t);
	return p;
}

Pose mix_pose(Pose a, Pose b, float t) {
	Pose p;
	p.lift = mix(a.lift, b.lift, t);
	p.pelvis = mix(a.pelvis, b.pelvis, t);
	p.torso = mix(a.torso, b.torso, t);
	p.head = mix(a.head, b.head, t);
	p.arm_l = mix(a.arm_l, b.arm_l, t);
	p.arm_r = mix(a.arm_r, b.arm_r, t);
	p.hip_l = mix(a.hip_l, b.hip_l, t);
	p.hip_r = mix(a.hip_r, b.hip_r, t);
	p.bends = mix(a.bends, b.bends, t);
	p.feet = mix(a.feet, b.feet, t);
	return p;
}

// Une jambe dans son cycle : x = hanche, y = genou, z = cheville. `ph` = 0 quand
// elle passe sous le corps vers l'avant, π/2 quand le talon se pose, 3π/2 quand
// la pointe pousse.
vec3 leg_cycle(float ph, float walk, float run) {
	float s = sin(ph);
	float c = cos(ph);
	float hip = (mix(0.4, 0.74, run) * s + mix(0.03, 0.2, run) + run * 0.22 * max(c, 0.0)) * walk;
	float swing = max(cos(ph + 0.55), 0.0);
	float load = max(s, 0.0) * max(-c, 0.0) * 2.0;
	float knee = -0.04 - (mix(0.86, 1.8, run) * swing * swing + mix(0.24, 0.55, run) * load) * walk;
	// Pied à plat pendant l'appui ; talon d'abord, puis il déroule sur la pointe.
	float planted = smoothstep(0.35, -0.2, c);
	float heel = pow(max(s, 0.0), 4.0) * mix(0.34, 0.12, run);
	float toe = pow(max(-s, 0.0), 3.0) * mix(0.6, 0.85, run);
	float ankle = mix(-0.12, -(hip + knee), planted) + (heel - toe) * walk;
	return vec3(hip, knee, mix(-(hip + knee), ankle, walk));
}

// Hauteur du point le plus bas d'une jambe : c'est ce qui règle celle du bassin,
// pour que le pied d'appui touche vraiment le sol.
float lowest(vec3 leg) {
	float k = leg.x + leg.y;
	float a = k + leg.z;
	float ankle = 0.9 - 0.4 * cos(leg.x) - 0.42 * cos(k);
	return ankle - 0.08 * cos(a) + min(-0.085 * sin(a), 0.17 * sin(a));
}

// Arrêt, marche et course, selon l'allure. Le bras droit, le torse et le bassin
// sont recopiés dans CharacterPoses (GDScript) : changer les deux.
Pose locomotion(float ph, float gait, float t, float seed) {
	Pose p = rest();
	float walk = clamp(gait, 0.0, 1.0);
	float run = clamp(gait - 1.0, 0.0, 1.0);
	float idle = 1.0 - walk;
	float s = sin(ph);
	float c = cos(ph);
	int style = int(body.z + 0.5) & 3;
	bool armed = body.z > 3.5;
	float fem = style == 1 ? 1.0 : 0.0;
	float big = style == 2 ? 1.0 : 0.0;

	vec3 left = leg_cycle(ph, walk, run);
	vec3 right = leg_cycle(ph + 3.14159, walk, run);
	// Réception d'un saut : tout fléchit.
	float crouch = act.z;
	left += vec3(0.75, -1.5, 0.75) * crouch;
	right += vec3(0.6, -1.3, 0.7) * crouch;

	// Hanches : elles accompagnent la jambe, tombent du côté levé, passent
	// au-dessus du pied d'appui.
	float drop = (0.04 + 0.05 * fem + 0.03 * big) * c * walk;
	p.pelvis.y = -(0.09 + 0.07 * fem) * s * walk;
	p.pelvis.z = drop;
	p.lift.x = (0.012 + 0.008 * fem + 0.02 * big) * c * walk;
	// À l'arrêt, le poids passe lentement d'une jambe à l'autre (pas l'héroïne :
	// PlayerIdle s'occupe d'elle).
	bool her = look < 1.0;
	float shift = her ? 0.6 : clamp(sin(t * 0.31 + seed * 60.0) * 3.0, -1.0, 1.0);
	float stance = 0.055 * shift * idle;
	p.pelvis.z += stance;
	p.lift.x += 0.35 * stance;
	left.xy += vec2(0.22, -0.44) * max(shift, 0.0) * idle * (1.0 - crouch);
	right.xy += vec2(0.22, -0.44) * max(-shift, 0.0) * idle * (1.0 - crouch);
	left.z += 0.22 * max(shift, 0.0) * idle;
	right.z += 0.22 * max(-shift, 0.0) * idle;
	float apart = 0.03 + 0.05 * big - 0.05 * fem * walk;
	p.hip_l = vec2(left.x, apart + p.pelvis.z);
	p.hip_r = vec2(right.x, apart - p.pelvis.z);
	p.bends.zw = vec2(left.y, right.y);
	p.feet = vec2(left.z, right.z);
	p.lift.y = -min(lowest(left), lowest(right)) + 0.075 * run * pow(abs(s), 3.0);

	// Épaules : à l'opposé des hanches. Respiration, plus forte en courant.
	p.torso.y = (0.19 + 0.07 * big + 0.05 * run) * s * walk;
	p.torso.z = -1.15 * p.pelvis.z + 0.05 * big * c * walk;
	p.torso.x = -0.03 * walk - 0.17 * run - 0.3 * crouch + 0.018 * sin(t * 1.7 + seed * 40.0) * idle;
	// Bras : un peu en retard sur les jambes, coudes pliés en courant.
	float swing = sin(ph - 0.3);
	float arm = mix(0.36 + 0.06 * fem, 0.78, run) * walk;
	float spread = 0.08 + 0.05 * fem * walk + 0.12 * big + 0.06 * run + 0.5 * crouch;
	p.arm_l = vec2(-arm * swing - 0.1 * run, spread);
	p.arm_r = vec2(arm * swing - 0.1 * run, spread);
	float elbow = mix(0.24, 1.5, run);
	p.bends.x = mix(0.14, elbow + 0.32 * max(-swing, 0.0), walk);
	p.bends.y = mix(0.14, elbow + 0.32 * max(swing, 0.0), walk);

	// La tête reste droite, tournée vers où l'on va ; à l'arrêt elle regarde
	// ailleurs de temps en temps.
	float glance = smoothstep(0.25, 0.6, abs(sin(t * 0.23 + seed * 31.0))) * sign(sin(t * 0.23 + seed * 31.0));
	p.head.y = -(p.torso.y + p.pelvis.y) * 0.85 + 0.55 * glance * idle;
	p.head.x = 0.13 * run - 0.02 * abs(c) * walk + 0.25 * crouch;

	// Attentes des passants : mains dans les poches, bras croisés, main sur la
	// hanche, mains dans le dos.
	if (!her && !armed && idle > 0.01) {
		int habit = int(seed * 6.0);
		vec2 l = p.arm_l;
		vec2 rr = p.arm_r;
		vec2 e = p.bends.xy;
		if (habit == 1) {
			l = vec2(-0.32, 0.22);
			rr = l;
			e = vec2(0.78);
		} else if (habit == 2) {
			l = vec2(0.55, -0.35);
			rr = vec2(0.5, -0.4);
			e = vec2(1.75, 1.8);
		} else if (habit == 3) {
			l = vec2(-0.25, 0.6);
			e.x = 1.95;
		} else if (habit == 4) {
			l = vec2(-0.5, -0.02);
			rr = l;
			e = vec2(0.35);
			p.torso.x += 0.05 * idle;
		}
		float k = idle * idle * idle;
		p.arm_l = mix(p.arm_l, l, k);
		p.arm_r = mix(p.arm_r, rr, k);
		p.bends.xy = mix(p.bends.xy, e, k);
	}
	return p;
}

Pose sit_pose(float t, float seed) {
	Pose p = rest();
	p.lift = vec3(0.0, -0.45, 0.06);
	p.hip_l = vec2(1.5, 0.1);
	p.hip_r = vec2(1.5, 0.1);
	p.arm_l = vec2(0.4, 0.12);
	p.arm_r = vec2(0.4, 0.12);
	p.bends = vec4(0.85, 0.85, -1.45, -1.45);
	p.head.y = 0.5 * sin(t * 0.3 + seed * 23.0);
	p.torso.x = 0.02 * sin(t * 1.6 + seed * 9.0);
	int way = int(fract(seed * 9.7) * 4.0);
	if (way == 1) {
		// Coudes sur les genoux.
		p.torso.x -= 0.42;
		p.arm_l = vec2(0.85, 0.02);
		p.arm_r = vec2(0.85, 0.02);
		p.bends.xy = vec2(0.95);
		p.head.x = 0.3;
	} else if (way == 2) {
		// Jambes croisées, le pied qui bat la mesure.
		p.hip_r = vec2(1.72, -0.2);
		p.bends.w = -1.25 + 0.05 * sin(t * 5.0);
		p.feet.y = 0.2 * sin(t * 5.0);
		p.arm_l = vec2(0.5, -0.05);
		p.arm_r = vec2(0.45, -0.1);
		p.bends.xy = vec2(1.1);
	} else if (way == 3) {
		// Vautré, jambes allongées.
		p.torso.x += 0.2;
		p.hip_l.x = 1.4;
		p.hip_r.x = 1.35;
		p.bends.zw = vec2(-0.75, -0.95);
		p.feet = vec2(-0.2, -0.1);
		p.head.x = -0.15;
	}
	return p;
}

// Étendu sur le dos, membres en vrac (renversé, assommé...).
Pose lie_pose(float seed) {
	Pose p = rest();
	float r1 = fract(seed * 7.13);
	float r2 = fract(seed * 3.71 + 0.3);
	float r3 = fract(seed * 11.7 + 0.6);
	p.pelvis = vec3(1.5708, 0.0, (r1 - 0.5) * 0.3);
	p.lift = vec3(0.0, -0.8, 0.0);
	p.arm_l = vec2(0.6 * r3, 0.5 + 1.7 * r1);
	p.arm_r = vec2(0.4 * r1, 0.3 + 1.9 * r2);
	p.hip_l = vec2(0.3 * r2, 0.15 + 0.35 * r3);
	p.hip_r = vec2(0.1, 0.1 + 0.4 * r1);
	p.bends = vec4(0.2 + 1.2 * r2, 0.2 + 1.4 * r3, -1.0 * r1, -0.3 * r3);
	p.head.y = (r3 - 0.5) * 1.8;
	return p;
}

// Coup de poing : 0 = armé, 1 = bras tendu (au moment du choc, vers 0,37).
float strike_curve(float t) {
	return smoothstep(0.1, 0.36, t) * (1.0 - 0.75 * smoothstep(0.55, 1.0, t));
}

// Recul de l'arme : les bras montent, les épaules encaissent.
void kick_back(inout Pose p) {
	float k = max(act.y, 0.0);
	p.arm_r.x += 0.22 * k;
	p.arm_l.x += 0.16 * k;
	p.bends.y += 0.2 * k;
	p.torso.x += 0.07 * k;
	p.head.x -= 0.05 * k;
}

Pose special_pose(int id, float ph, float t, float seed) {
	Pose p = rest();
	if (id == 1) {
		// Assis (banc, terrasse).
		p = sit_pose(t, seed);
	} else if (id == 2) {
		p = lie_pose(seed);
	} else if (id == 3) {
		// Au téléphone : combiné à l'oreille, l'autre main s'agite, il se balance.
		p.arm_r = vec2(0.35, -0.15);
		p.bends.y = 2.75;
		p.head = vec2(0.1 + 0.06 * sin(t * 2.3 + seed * 4.0), -0.25);
		float word = max(sin(t * 0.9 + seed * 8.0), 0.0);
		p.arm_l = vec2(0.2 + 0.45 * word, 0.1 + 0.1 * word);
		p.bends.x = 0.3 + word * (0.9 + 0.3 * sin(t * 6.0));
		p.torso.y = 0.12 * sin(t * 0.7 + seed * 9.0);
		p.pelvis.z = 0.05 * sin(t * 0.5 + seed * 6.0);
		p.torso.z = -p.pelvis.z;
		p.hip_l.y = p.pelvis.z;
		p.hip_r.y = -p.pelvis.z;
	} else if (id == 4) {
		// Mains en l'air, qui tremblent.
		float shake = 0.03 * sin(t * 23.0 + seed * 9.0);
		p.arm_l = vec2(0.15 + shake, 2.75);
		p.arm_r = vec2(0.15 - shake, 2.75);
		p.bends.xy = vec2(0.45 + shake);
		p.torso.x = 0.08;
		p.head.x = 0.06 * sin(t * 9.0);
		p.head.y = 0.2 * sin(t * 1.7);
		p.hip_l.x = 0.1;
		p.hip_r.x = 0.1;
		p.bends.zw = vec2(-0.2 - shake, -0.2 + shake);
		p.feet = vec2(0.1);
		p.lift.y = -0.01;
	} else if (id == 5) {
		// Bronzage : sur le dos, mains derrière la tête, un genou plié.
		p.pelvis = vec3(1.5708, 0.0, 0.0);
		p.lift = vec3(0.0, -0.8, 0.0);
		p.arm_l = vec2(0.3, 2.5);
		p.arm_r = vec2(0.3, 2.5);
		p.bends = vec4(2.1, 2.1, -0.04, -0.04);
		if (fract(seed * 5.3) > 0.5) {
			p.hip_l.x = 0.7;
			p.bends.z = -1.4;
		}
	} else if (id == 6) {
		// Au volant : les mains suivent le volant (act.w, positif = à droite).
		p.lift = vec3(0.0, -0.5, 0.1);
		p.hip_l = vec2(1.35, 0.15);
		p.hip_r = vec2(1.35, 0.15);
		p.arm_l = vec2(1.05 + 0.32 * act.w, 0.15 - 0.12 * act.w);
		p.arm_r = vec2(1.05 - 0.32 * act.w, 0.15 + 0.12 * act.w);
		p.bends = vec4(0.55, 0.55, -1.15, -1.15);
		p.torso = vec3(0.1, -0.06 * act.w, 0.05 * act.w);
		p.head = vec2(0.012 * sin(t * 1.3 + seed * 6.0), -0.3 * act.w + 0.12 * sin(t * 0.4 + seed * 20.0));
	} else if (id == 7) {
		// Mange (sandwich, glace) : une bouchée, puis il mâche.
		float bite = smoothstep(0.55, 0.9, sin(t * 1.5 + seed * 5.0));
		p.arm_r = vec2(0.4 + 0.12 * bite, -0.12);
		p.bends.y = 1.75 + 0.8 * bite;
		p.arm_l = vec2(0.3, 0.02);
		p.bends.x = 1.3;
		p.head.x = -0.16 * bite + 0.035 * sin(t * 9.0) * (1.0 - bite);
		p.torso.x = -0.05 * bite;
	} else if (id == 8) {
		// Discute avec les mains : il s'emporte, écoute, hausse les épaules.
		float mood = 0.5 + 0.5 * sin(t * 0.55 + seed * 19.0);
		float left_hand = sin(t * 2.1 + seed * 7.0);
		float right_hand = sin(t * 2.7 + seed * 3.0);
		p.arm_l = vec2(0.15 + (0.3 + 0.35 * left_hand) * mood, 0.15 + 0.2 * mood);
		p.arm_r = vec2(0.15 + (0.35 + 0.4 * right_hand) * mood, 0.15 + 0.25 * mood);
		p.bends.xy = vec2(0.6 + mood * (0.8 + 0.4 * sin(t * 3.3)), 0.5 + mood * (0.9 + 0.5 * sin(t * 2.9 + 1.0)));
		p.head = vec2(0.09 * sin(t * 3.1 + seed * 5.0) * (1.2 - mood), 0.25 * sin(t * 0.9 + seed * 11.0));
		p.torso.xy = vec2(-0.07 * mood * right_hand, 0.14 * sin(t * 1.1));
		p.pelvis.z = 0.05 * sin(t * 0.43 + seed * 13.0);
		p.torso.z = -p.pelvis.z;
		p.hip_l.y = p.pelvis.z;
		p.hip_r.y = -p.pelvis.z;
	} else if (id == 9) {
		// Accroupi, mains sur la tête (panique) : il se balance et tremble.
		float fear = 0.03 * sin(t * 21.0 + seed * 7.0);
		p.lift = vec3(0.0, -0.42, 0.05);
		p.hip_l = vec2(1.75, 0.25);
		p.hip_r = vec2(1.75, 0.25);
		p.bends = vec4(2.3 + fear, 2.3 - fear, -2.2, -2.2);
		p.feet = vec2(0.45);
		p.arm_l = vec2(0.5, 1.9);
		p.arm_r = vec2(0.5, 1.9);
		p.torso.x = -0.45 + 0.07 * sin(t * 2.4 + seed * 5.0);
		p.torso.z = fear;
		p.head = vec2(-0.35 + 0.05 * sin(t * 14.0), 0.35 * smoothstep(0.8, 1.0, sin(t * 0.8 + seed * 12.0)));
	} else if (id == 10) {
		// Nage le crawl, sur le ventre : épaules qui roulent, battements serrés.
		float roll = sin(ph);
		p.pelvis = vec3(-1.5708, 0.0, 0.2 * roll);
		p.lift = vec3(0.0, -1.0 + 0.02 * sin(ph * 2.0), 0.0);
		p.arm_l = vec2(mod(ph, 6.2832), 0.15);
		p.arm_r = vec2(mod(ph + 3.1416, 6.2832), 0.15);
		// Coude plié quand le bras revient au-dessus de l'eau.
		p.bends.x = 0.15 + 1.1 * max(-sin(ph), 0.0);
		p.bends.y = 0.15 + 1.1 * max(sin(ph), 0.0);
		float kick = sin(ph * 3.0);
		p.hip_l.x = 0.24 * kick;
		p.hip_r.x = -0.24 * kick;
		p.bends.zw = vec2(-0.2 - 0.22 * kick, -0.2 + 0.22 * kick);
		p.feet = vec2(-0.7);
		p.torso.y = 0.18 * roll;
		p.head = vec2(0.35, 0.75 * smoothstep(0.35, 0.95, roll));
	} else if (id == 11) {
		// Danse années 80 : pas de côté, doigt au ciel façon disco, ou robot.
		float beat = t * 4.2 + seed * 3.0;
		float hop = abs(sin(beat));
		float sway = sin(beat * 0.5);
		int moves = int(mod(floor(beat / 25.13) + floor(seed * 9.0), 3.0));
		p.pelvis = vec3(0.0, 0.25 * sway, 0.12 * sin(beat));
		p.torso = vec3(0.0, -0.3 * sway, -0.18 * sin(beat));
		p.lift = vec3(0.05 * sway, -0.045 * hop, 0.0);
		p.hip_l = vec2(0.3 * hop, 0.12 + 0.12 * sin(beat));
		p.hip_r = vec2(0.3 * hop, 0.12 - 0.12 * sin(beat));
		p.bends.zw = vec2(-0.6 * hop);
		p.feet = vec2(0.3 * hop);
		p.head = vec2(0.14 * sin(beat * 2.0), 0.3 * sway);
		if (moves == 0) {
			p.arm_l = vec2(0.6 + 0.6 * sin(beat), 0.9 + 0.7 * sway);
			p.arm_r = vec2(0.6 - 0.6 * sin(beat), 0.9 - 0.7 * sway);
			p.bends.xy = vec2(1.2);
		} else if (moves == 1) {
			float up = smoothstep(-0.3, 0.3, sin(beat));
			p.arm_r = vec2(mix(0.7, 0.35, up), mix(-0.55, 2.35, up));
			p.bends.y = 0.1;
			p.arm_l = vec2(-0.25, 0.6);
			p.bends.x = 1.95;
			p.head.y = mix(0.5, -0.5, up);
		} else {
			float tick = floor(mod(beat / 1.5708, 4.0));
			p.arm_l = vec2(tick < 2.0 ? 1.5 : 0.1, 0.1);
			p.arm_r = vec2(tick < 2.0 ? 0.1 : 1.5, 0.1);
			p.bends.xy = vec2(1.57);
			p.torso.y = mod(tick, 2.0) < 0.5 ? 0.4 : -0.4;
			p.head.y = -p.torso.y;
		}
	} else if (id == 12) {
		// Saut : ramassée en montant, bras et jambes ouverts pour retomber
		// (act.w : vitesse verticale, 1 monte, −1 tombe).
		float fall = clamp(0.5 - act.w * 0.8, 0.0, 1.0);
		p.hip_l.x = mix(0.95, 0.35, fall);
		p.hip_r.x = mix(-0.25, 0.1, fall);
		p.bends.zw = mix(vec2(-1.35, -0.55), vec2(-0.55, -0.3), fall);
		p.feet = mix(vec2(-0.2, -0.6), vec2(0.15, 0.1), fall);
		p.arm_l = mix(vec2(-0.5, 0.45), vec2(0.35, 1.35), fall);
		p.arm_r = mix(vec2(1.1, 0.4), vec2(0.2, 1.25), fall);
		p.bends.xy = vec2(mix(0.9, 0.45, fall));
		p.torso.x = mix(-0.2, 0.04, fall);
		p.head.x = mix(0.12, -0.2, fall);
	} else if (id == 14) {
		// Au volant, les mains en l'air (braqué).
		p.lift = vec3(0.0, -0.5, 0.1);
		p.hip_l = vec2(1.35, 0.15);
		p.hip_r = vec2(1.35, 0.15);
		p.arm_l = vec2(2.3, 0.35);
		p.arm_r = vec2(2.3, 0.35);
		p.bends = vec4(1.0, 1.0, -1.15, -1.15);
		p.torso.x = 0.12;
		p.head.x = 0.1 * sin(t * 9.0);
	} else if (id == 15) {
		// Vise à une main (pistolet). Mêmes valeurs dans CharacterPoses (GDScript).
		p.arm_r = vec2(1.55, 0.0);
		p.bends.y = 0.05;
		p.arm_l = vec2(0.15, 0.12);
		p.bends.x = 0.35;
		p.torso.y = 0.15;
		p.head.y = -0.15;
		kick_back(p);
	} else if (id == 16) {
		// Vise à deux mains (pistolet-mitrailleur, fusil à pompe).
		p.arm_r = vec2(1.4, 0.05);
		p.bends.y = 0.3;
		p.arm_l = vec2(1.45, -0.3);
		p.bends.x = 0.8;
		p.torso.y = 0.4;
		p.head = vec2(-0.08, -0.4);
		kick_back(p);
	} else if (id == 17) {
		// Coup de poing : bras droit tendu, garde à gauche.
		p.arm_r = vec2(1.5, 0.0);
		p.bends.y = 0.05;
		p.arm_l = vec2(0.9, 0.25);
		p.bends.x = 2.0;
		p.torso = vec3(-0.12, 0.35, 0.0);
		p.head.y = -0.35;
		if (act.x > 0.0) {
			// Armé derrière l'épaule, lancé, ramené en garde.
			float hit = strike_curve(act.x);
			p.arm_r = mix(vec2(0.35, 0.35), p.arm_r, hit);
			p.bends.y = mix(2.3, p.bends.y, hit);
			p.torso = mix(vec3(0.02, -0.45, 0.0), p.torso, hit);
			p.head.y = -p.torso.y;
		} else if (act.x < 0.0) {
			// Le gauche.
			float hit = strike_curve(-act.x);
			p.arm_l = mix(vec2(0.35, 0.35), vec2(1.5, 0.0), hit);
			p.bends.x = mix(2.3, 0.05, hit);
			p.arm_r = vec2(0.9, 0.25);
			p.bends.y = 2.0;
			p.torso = mix(vec3(0.02, 0.45, 0.0), vec3(-0.12, -0.35, 0.0), hit);
			p.head.y = -p.torso.y;
		}
	} else if (id == 18) {
		// Coup de batte : fin du mouvement, élan vers la gauche.
		p.arm_r = vec2(1.3, -0.1);
		p.bends.y = 0.15;
		p.arm_l = vec2(1.2, 0.3);
		p.bends.x = 0.5;
		p.torso = vec3(-0.15, 0.85, 0.0);
		p.head.y = -0.7;
		if (act.x > 0.0) {
			// Levée derrière la tête, abattue en travers, l'élan l'emporte.
			float back = 1.0 - smoothstep(0.12, 0.4, act.x);
			float after = smoothstep(0.42, 0.85, act.x);
			p.arm_r = mix(mix(p.arm_r, vec2(0.95, -0.55), after), vec2(1.7, 0.75), back);
			p.bends.y = mix(mix(p.bends.y, 0.7, after), 1.7, back);
			p.arm_l = mix(p.arm_l, vec2(1.6, -0.2), back);
			p.bends.x = mix(p.bends.x, 1.6, back);
			p.torso = mix(mix(p.torso, vec3(-0.2, 1.05, -0.08), after), vec3(0.08, -0.7, 0.0), back);
			p.head.y = -p.torso.y * 0.85;
		}
	} else if (id == 19) {
		// À moto : à califourchon, penché vers le guidon, la tête relevée ; il
		// tourne le guidon et garde la tête droite dans les virages.
		p.lift = vec3(0.0, -0.3, 0.0);
		p.hip_l = vec2(0.95, 0.28);
		p.hip_r = vec2(0.95, 0.28);
		p.bends = vec4(0.45 - 0.2 * act.w, 0.45 + 0.2 * act.w, -1.55, -1.55);
		p.arm_l = vec2(1.05 + 0.1 * act.w, 0.22);
		p.arm_r = vec2(1.05 - 0.1 * act.w, 0.22);
		p.torso = vec3(-0.3, -0.08 * act.w, -0.12 * act.w);
		p.head = vec2(0.25, -0.35 * act.w);
	} else if (id == 20) {
		// Attente : mains sur les hanches, le poids sur une jambe.
		p.arm_l = vec2(-0.25, 0.6);
		p.arm_r = vec2(-0.25, 0.6);
		p.bends.xy = vec2(1.95);
		p.pelvis.z = 0.08;
		p.torso.z = -0.09;
		p.hip_l = vec2(0.3, 0.14);
		p.hip_r.y = -0.05;
		p.bends.z = -0.55;
		p.feet.x = 0.25 + 0.12 * max(sin(t * 7.0), 0.0);
		p.torso.x = -0.04;
		p.head = vec2(-0.05, 0.3 * sin(t * 0.45 + seed * 9.0));
	} else if (id == 21) {
		// Attente : s'évente de la main, il fait chaud.
		p.arm_r = vec2(0.55, -0.05);
		p.bends.y = 2.3 + 0.35 * sin(t * 11.0);
		p.arm_l = vec2(-0.1, 0.55);
		p.bends.x = 1.9;
		p.head = vec2(-0.18, -0.15);
		p.torso.x = -0.05;
	} else if (id == 22) {
		// Attente : regarde autour d'elle, la main en visière.
		float look_around = sin(t * 0.8 + seed * 5.0);
		p.head = vec2(-0.05, 0.85 * look_around);
		p.torso.y = 0.3 * look_around;
		p.arm_r = vec2(1.0, -0.45);
		p.bends.y = 2.05;
		p.pelvis.y = 0.1 * look_around;
	} else if (id == 23) {
		// Attente : ajuste son haut, regarde ses vêtements.
		float tug = sin(t * 4.0);
		p.arm_l = vec2(0.35, 0.05);
		p.arm_r = vec2(0.35, 0.05);
		p.bends.xy = vec2(1.45 + 0.15 * tug, 1.45 - 0.15 * tug);
		p.head.x = 0.45;
		p.torso.x = 0.06 + 0.03 * tug;
	} else if (id == 24) {
		// Salut de la main (et le passant lui répond).
		p.arm_r = vec2(0.25, 2.55);
		p.bends.y = 0.55 + 0.45 * sin(t * 10.0);
		p.head = vec2(-0.05, 0.0);
		p.torso = vec3(0.0, -0.08, 0.1);
	} else if (id == 25) {
		// Adossé au mur : bras croisés, un pied à plat contre la façade.
		p.lift = vec3(0.0, -0.02, 0.06);
		p.torso.x = -0.1;
		p.arm_l = vec2(0.55, -0.35);
		p.arm_r = vec2(0.5, -0.4);
		p.bends.xy = vec2(1.75, 1.8);
		p.hip_r = vec2(0.55, 0.05);
		p.bends.w = -1.5;
		p.feet.y = 0.5;
		p.head = vec2(-0.05, 0.4 * sin(t * 0.3 + seed * 13.0));
	} else if (id == 26) {
		// Grimpe à l'échelle : une main après l'autre, le genou opposé monte.
		float reach = 0.5 + 0.5 * sin(ph);
		p.arm_l = vec2(mix(1.75, 2.7, reach), 0.05);
		p.arm_r = vec2(mix(2.7, 1.75, reach), 0.05);
		p.bends.xy = vec2(mix(1.25, 0.25, reach), mix(0.25, 1.25, reach));
		p.hip_l.x = mix(1.25, 0.25, reach);
		p.hip_r.x = mix(0.25, 1.25, reach);
		p.bends.zw = vec2(mix(-1.6, -0.45, reach), mix(-0.45, -1.6, reach));
		p.feet = vec2(0.2);
		p.pelvis.z = 0.09 * cos(ph);
		p.torso = vec3(-0.06, 0.12 * cos(ph), -0.12 * cos(ph));
		p.head.x = 0.25;
	} else if (id == 27) {
		// Fait du surplace dans l'eau : les bras brassent, les jambes pédalent.
		float w = t * 2.6 + seed * 9.0;
		p.lift.y = -1.38 + 0.04 * sin(w);
		p.arm_l = vec2(0.75 + 0.2 * sin(w), 0.75 + 0.35 * cos(w));
		p.arm_r = vec2(0.75 + 0.2 * sin(w), 0.75 + 0.35 * cos(w));
		p.bends.xy = vec2(0.6 + 0.25 * sin(w));
		p.hip_l = vec2(0.55 + 0.4 * sin(w * 1.4), 0.15);
		p.hip_r = vec2(0.55 - 0.4 * sin(w * 1.4), 0.15);
		p.bends.zw = vec2(-0.9 - 0.4 * cos(w * 1.4), -0.9 + 0.4 * cos(w * 1.4));
		p.feet = vec2(-0.5);
		p.torso.x = -0.12;
		p.head = vec2(0.12, 0.35 * sin(t * 0.5));
	} else if (id == RELOAD) {
		// Recharge : l'arme contre elle, la main gauche va et vient au chargeur.
		p.arm_r = vec2(0.5, -0.05);
		p.bends.y = 1.35;
		float pull = 0.5 + 0.5 * sin(t * 9.0);
		p.arm_l = vec2(mix(0.2, 0.62, pull), -0.2);
		p.bends.x = mix(1.0, 1.5, pull);
		p.torso = vec3(-0.08, 0.15, 0.0);
		p.head = vec2(-0.3, 0.0);
	} else if (id == 13) {
		// Projeté en l'air : tout s'agite.
		float f = t * 13.0 + seed * 9.0;
		p.arm_l = vec2(0.8 * sin(f), 1.6 + 0.6 * sin(f * 1.3));
		p.arm_r = vec2(0.8 * cos(f * 1.1), 1.6 + 0.6 * cos(f));
		p.hip_l = vec2(0.7 * sin(f * 0.9), 0.3);
		p.hip_r = vec2(-0.7 * sin(f * 0.9), 0.3);
		p.bends = vec4(1.0, 1.0, -0.8 - 0.5 * sin(f), -0.8 - 0.5 * cos(f));
		p.head.x = 0.4 * sin(f * 0.7);
	}
	return p;
}

void turn(inout vec3 v, inout vec3 n, vec3 pivot, mat3 r) {
	v = r * (v - pivot) + pivot;
	n = r * n;
}

void vertex() {
	int slot = int(COLOR.r * 255.0 + 0.5);
	int bone = int(COLOR.g * 255.0 + 0.5);
	float seed = fract(look);
	int row = int(look);
	tint = texelFetch(palette, ivec2(slot, row), 0).rgb * (COLOR.b * 2.0);
	rest_pos = VERTEX;
	rest_normal = NORMAL;
	grain = seed;
	part = ivec4(int((1.0 - COLOR.a) * 255.0 + 0.5), bone, row, int((1.0 - texelFetch(palette, ivec2(7, row), 0).a) * 255.0 + 0.5));

	int kind = part.x;
	Pose p = locomotion(anim.x, anim.y, TIME, seed);
	if (anim.w > 0.001) {
		int code = int(anim.z + 0.5);
		int id = code & 63;
		int from = code >> 6;
		// Départ et arrivée en douceur.
		float w = anim.w * anim.w * (3.0 - 2.0 * anim.w);
		Pose s = special_pose(id, anim.x, TIME, seed);
		if (from > 0) {
			// D'une pose à l'autre, sans repasser par la marche.
			Pose q = special_pose(from, anim.x, TIME, seed);
			q = is_upper(from) ? mix_upper(p, q, 1.0) : q;
			s = is_upper(id) ? mix_upper(p, s, 1.0) : s;
			p = mix_pose(q, s, w);
		} else {
			p = is_upper(id) ? mix_upper(p, s, w) : mix_pose(p, s, w);
		}
	}
	// Choc encaissé : le buste part en arrière, la tête suit.
	float flinch = max(-act.y, 0.0);
	p.torso += vec3(0.4, 0.3, 0.0) * flinch;
	p.head.x -= 0.35 * flinch;
	p.arm_l.y += 0.6 * flinch;
	p.arm_r.y += 0.6 * flinch;

	// Panique : elle court les bras au ciel.
	float panic = clamp(-body.y, 0.0, 1.0) * clamp(anim.y, 0.0, 1.0);
	if (panic > 0.001) {
		float wave = sin(anim.x * 2.0);
		p.arm_l = mix(p.arm_l, vec2(0.35 + 0.4 * wave, 2.45), panic);
		p.arm_r = mix(p.arm_r, vec2(0.35 - 0.4 * wave, 2.45), panic);
		p.bends.xy = mix(p.bends.xy, vec2(0.7 + 0.4 * wave, 0.7 - 0.4 * wave), panic);
		p.head.x += 0.1 * panic;
	}

	// Dans la foule : épaules rentrées, bras serrés, petits pas.
	float tuck = clamp(body.y, 0.0, 1.0);
	if (tuck > 0.001) {
		p.arm_l = mix(p.arm_l, vec2(p.arm_l.x * 0.35, -0.12), tuck);
		p.arm_r = mix(p.arm_r, vec2(p.arm_r.x * 0.35, -0.12), tuck);
		p.bends.xy = mix(p.bends.xy, vec2(1.2), tuck);
		p.torso.x += 0.14 * tuck;
		p.head.x += 0.1 * tuck;
	}

	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float walk = clamp(anim.y, 0.0, 1.0);
	float run = clamp(anim.y - 1.0, 0.0, 1.0);
	if (bone == HEAD && kind == HAIR && v.z > 0.09 && v.y < 1.7) {
		// Queue de cheval, mulet, cheveux longs : ils suivent avec du retard.
		float loose = clamp((1.7 - v.y) / 0.3, 0.0, 1.0);
		loose *= loose;
		v.x += loose * (0.05 * walk + 0.05 * run) * sin(anim.x - 0.9);
		v.z += loose * (0.012 * sin(TIME * 1.3 + seed * 9.0) + 0.035 * walk + 0.13 * run - 0.25 * body.w);
		v.y += loose * (0.07 * run + 0.02 * walk) * abs(sin(anim.x - 0.5));
	} else if (bone == TORSO && v.z < 0.0) {
		// La poitrine se soulève.
		v.z -= 0.007 * sin(TIME * 1.7 + seed * 40.0) * smoothstep(1.1, 1.28, v.y) * (1.0 - smoothstep(1.32, 1.44, v.y));
	} else if (kind == SKIRT) {
		// La jupe suit les cuisses : devant celle qui avance, derrière l'autre.
		float side = smoothstep(-0.09, 0.09, v.x);
		float h = mix(p.hip_l.x, p.hip_r.x, side);
		float follow = v.z < 0.0 ? max(h, 0.0) : min(h, 0.0);
		follow = mix(follow, h, smoothstep(0.9, 1.3, h));
		turn(v, n, P_HIP, rot_x(follow * smoothstep(0.98, 0.8, v.y)));
		v.x += 0.02 * sin(anim.x) * walk * smoothstep(0.95, 0.55, v.y);
	} else if (kind == SHOE) {
		// Chevilles.
		turn(v, n, vec3(0.095, 0.08, 0.0), rot_x(bone == SHIN_L ? p.feet.x : p.feet.y));
	}
	// Du bout des membres vers le bassin : chaque pièce suit ses parents.
	if (bone == SHIN_L) {
		turn(v, n, P_KNEE * MIRROR, rot_x(p.bends.z));
	} else if (bone == SHIN_R) {
		turn(v, n, P_KNEE, rot_x(p.bends.w));
	} else if (bone == FOREARM_L) {
		turn(v, n, P_ELBOW * MIRROR, rot_x(p.bends.x));
	} else if (bone == FOREARM_R) {
		turn(v, n, P_ELBOW, rot_x(p.bends.y));
	}
	if (bone == THIGH_L || bone == SHIN_L) {
		turn(v, n, P_HIP * MIRROR, rot_z(-p.hip_l.y) * rot_x(p.hip_l.x));
	} else if (bone == THIGH_R || bone == SHIN_R) {
		turn(v, n, P_HIP, rot_z(p.hip_r.y) * rot_x(p.hip_r.x));
	} else if (bone == ARM_L || bone == FOREARM_L) {
		turn(v, n, P_SHOULDER * MIRROR, rot_z(-p.arm_l.y) * rot_x(p.arm_l.x));
	} else if (bone == ARM_R || bone == FOREARM_R) {
		turn(v, n, P_SHOULDER, rot_z(p.arm_r.y) * rot_x(p.arm_r.x));
	} else if (bone == HEAD) {
		turn(v, n, P_NECK, rot_y(p.head.y) * rot_x(p.head.x));
	}
	if (bone >= TORSO && bone <= FOREARM_R) {
		turn(v, n, P_WAIST, rot_y(p.torso.y) * rot_x(p.torso.x) * rot_z(p.torso.z));
	}
	turn(v, n, P_PELVIS, rot_y(p.pelvis.y) * rot_x(p.pelvis.x) * rot_z(p.pelvis.z));
	v += p.lift;
	// Penchée dans les virages, autour des pieds.
	if (abs(body.x) + abs(body.w) > 0.001) {
		turn(v, n, vec3(0.0), rot_z(body.x) * rot_x(body.w));
	}
	VERTEX = v;
	NORMAL = n;
	RETRO_VERTEX
}

// 1 dans la bande de demi-largeur `w` autour de 0.
float line(float d, float w) {
	return step(abs(d), w);
}

// Visage : p = (écart au milieu, hauteur par rapport aux yeux).
vec3 painted_face(vec3 skin, vec3 hair, bool woman) {
	vec2 p = vec2(rest_pos.x, rest_pos.y - (woman ? 1.645 : 1.655));
	vec2 s = vec2(abs(p.x), p.y);
	vec3 c = skin;
	// Joues roses, creux des yeux, ombre de la mâchoire.
	c *= mix(vec3(1.0), vec3(1.12, 0.82, 0.8), (1.0 - smoothstep(0.0, 0.034, length(s - vec2(0.058, -0.045)))) * (woman ? 0.9 : 0.45));
	c *= 1.0 - 0.2 * (1.0 - smoothstep(0.012, 0.032, length((s - vec2(0.044, 0.004)) * vec2(0.8, 1.0))));
	c *= mix(0.78, 1.0, smoothstep(-0.145, -0.1, p.y));
	// Barbe de trois jours pour un homme sur deux.
	if (!woman && grain > 0.5) {
		float beard = (1.0 - smoothstep(-0.062, -0.04, p.y + 0.12 * max(0.03 - s.x, 0.0) - s.x * 0.25));
		c = mix(c, hair, 0.28 * beard * (1.0 - smoothstep(-0.03, 0.02, rest_pos.z)));
	}
	if (rest_pos.z > -0.045) {
		return c;
	}
	// Yeux : blanc, iris, paupière. Ils clignent, et regardent parfois de côté.
	float clock = TIME * 0.27 + grain * 7.0;
	float open = step(0.035, fract(clock));
	float aside = (d_hash(vec2(floor(clock * 0.7), grain * 31.0)) - 0.5) * 0.013;
	vec2 e = s - vec2(0.044, 0.0);
	float h = woman ? 0.0125 : 0.0105;
	float eye = step(length(e / vec2(0.0215, h)), 1.0) * open;
	float iris = step(length((p - vec2(sign(p.x) * 0.044 + aside, 0.0)) / vec2(0.0092, 0.0115)), 1.0);
	vec3 iris_color = mix(vec3(0.05, 0.025, 0.015), vec3(0.05, 0.13, 0.2), step(0.8, grain));
	c = mix(c, mix(vec3(0.88, 0.87, 0.84), iris_color, iris), eye);
	c = mix(c, vec3(1.0), eye * step(length(p - vec2(sign(p.x) * 0.044 + aside + 0.003, 0.004)), 0.0028));
	float lid = line(e.x, 0.024) * line(e.y - (h + 0.001) * open * (1.0 - 900.0 * e.x * e.x), woman ? 0.0042 : 0.0028);
	c = mix(c, vec3(0.03, 0.02, 0.02), lid * 0.9);
	if (woman) {
		// Fard à paupières, bien visible : on est en 1986.
		vec3 shadow = mix(vec3(0.15, 0.45, 0.65), vec3(0.6, 0.2, 0.5), step(0.5, fract(grain * 5.0)));
		c = mix(c, shadow, 0.45 * line(e.x, 0.022) * step(h, e.y) * step(e.y, 0.024));
	}
	// Sourcils.
	float brow_y = (woman ? 0.034 : 0.029) + 0.25 * (s.x - 0.044) * (s.x < 0.052 ? 1.0 : -1.2);
	c = mix(c, hair * 0.8, 0.9 * line(s.x - 0.046, 0.024) * line(p.y - brow_y, woman ? 0.003 : 0.0058));
	// Bouche.
	float m = p.y + 0.092;
	float mouth = 1.0 - s.x / (woman ? 0.027 : 0.03);
	if (mouth > 0.0) {
		vec3 lips = woman ? mix(skin * 0.6, vec3(0.62, 0.03, 0.09), 0.7) : skin * vec3(0.78, 0.6, 0.58);
		c = mix(c, lips, step(abs(m + 0.001), 0.0125 * sqrt(mouth)));
		c = mix(c, skin * 0.25, line(m - 0.05 * s.x, 0.0022));
	}
	return c;
}

// Le tissu du haut et son motif. `u` fait le tour du corps (m), `y` la hauteur.
vec3 painted_top(vec3 base, vec3 extra, int kind, int motif, float u, float y, float front) {
	bool torso = part.y == TORSO;
	vec3 c = base;
	if (kind == HAWAI) {
		// Fleurs, feuilles : une par case, un peu de travers.
		vec2 q = vec2(u, y) / 0.075;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 id = floor(q);
		vec2 f = fract(q) - 0.5 - 0.18 * (vec2(d_hash(id), d_hash(id + 9.0)) - 0.5);
		float a = atan(f.y, f.x) + 6.28 * d_hash(id + 3.0);
		float r = length(f);
		c = mix(c, vec3(0.05, 0.3, 0.16), step(r, 0.42 * abs(sin(a))) * step(0.72, abs(sin(a))));
		c = mix(c, extra, step(r, 0.24 + 0.1 * cos(5.0 * a)));
		c = mix(c, vec3(0.95, 0.65, 0.1), step(r, 0.07));
	} else if (motif == STRIPES) {
		c = kind == SHIRT ? mix(c, extra, 0.6 * step(0.8, fract(u / 0.028))) : mix(c, extra, step(0.55, fract(y / 0.056)));
	} else if (motif == BAND && torso) {
		c = mix(c, extra, line(y - 1.27, 0.034));
		c = mix(c, vec3(0.95), line(abs(y - 1.27) - 0.043, 0.005));
	} else if (motif == SPLIT) {
		c = torso ? mix(c, extra, step(1.27 + 0.35 * u * front, y)) : extra;
	} else if (motif == CHECKS) {
		c = mix(c, extra, 0.45 * step(0.5, fract(u / 0.058)));
		c = mix(c, extra * 0.7, 0.45 * step(0.5, fract(y / 0.058)));
	} else if (motif == REFLECTIVE) {
		float bands = torso ? min(abs(y - 1.09), abs(y - 1.25)) : abs(y - 1.1);
		c = mix(c, vec3(1.0, 0.85, 0.1), step(bands, 0.03));
		c = mix(c, extra, step(bands, 0.018));
	}
	if (torso && front > 0.0) {
		vec2 p = vec2(rest_pos.x, y - 1.275);
		if (motif == SUNSET && kind == TSHIRT) {
			// Imprimé : un coucher de soleil rayé derrière un palmier.
			float r = length(p);
			if (r < 0.072) {
				vec3 sun = mix(vec3(1.0, 0.12, 0.45), vec3(1.0, 0.78, 0.15), smoothstep(-0.06, 0.06, p.y));
				float slit = step(p.y, 0.005) * step(0.62, fract(p.y / 0.017));
				c = mix(sun, c, slit);
				float trunk = line(p.x - 0.018 - 3.0 * p.y * p.y, 0.0045) * step(p.y, 0.022);
				vec2 leaf = p - vec2(0.02, 0.024);
				float la = atan(leaf.y, leaf.x);
				float palm = step(length(leaf), 0.034 * abs(cos(la * 2.5)));
				c = mix(c, vec3(0.03, 0.02, 0.05), max(trunk, palm));
			}
		} else if (motif == BOLT && kind == TSHIRT) {
			float shift = p.y > 0.0 ? 0.014 : -0.014;
			float bolt = line(p.x - 0.42 * p.y + shift, 0.019) * step(abs(p.y), 0.07);
			c = mix(c, extra, bolt);
		} else if (motif == TIE) {
			float w = y > 1.405 ? 0.017 : mix(0.028, 0.012, smoothstep(1.08, 1.4, y));
			float tie = line(p.x, w) * step(1.05, y);
			c = mix(c, extra * (0.8 + 0.35 * step(0.6, fract((y + p.x) / 0.05))), tie);
		} else if (motif == BADGE) {
			c = mix(c, vec3(0.05, 0.07, 0.16), line(p.x, 0.018) * step(1.06, y));
			vec2 b = p - vec2(-0.082, 0.045);
			c = mix(c, vec3(1.0, 0.72, 0.15), step(length(b), 0.017 + 0.005 * cos(atan(b.y, b.x) * 6.0)));
			c = mix(c, vec3(0.75, 0.78, 0.82), line(p.x - 0.082, 0.026) * line(p.y - 0.04, 0.006));
		}
		if (kind == SHIRT || kind == HAWAI) {
			// Patte de boutonnage et poche.
			if (motif != TIE && motif != BADGE) {
				c *= 1.0 - 0.22 * line(abs(p.x) - 0.017, 0.002);
				c = mix(c, vec3(0.92), step(length(vec2(p.x, mod(y, 0.066) - 0.033)), 0.0058));
			}
			vec2 k = abs(p - vec2(0.088, 0.025));
			c *= 1.0 - 0.2 * step(max(k.x - 0.034, k.y - 0.034), 0.0) * step(-0.003, max(k.x - 0.034, k.y - 0.034));
		} else if (kind == JACKET) {
			c *= 1.0 - 0.35 * line(p.x - 0.008, 0.002) * step(y, 1.17);
			c = mix(c, vec3(0.08, 0.06, 0.05), step(length(vec2(p.x - 0.02, mod(y, 0.075) - 0.03)), 0.009) * step(y, 1.17));
			c = mix(c, extra, line(rest_pos.x - 0.115, 0.024) * line(y - 1.325, 0.008));
			c *= 1.0 - 0.25 * line(abs(rest_pos.x) - 0.095, 0.036) * line(y - 1.085, 0.003);
		}
	}
	return c;
}

void fragment() {
	int kind = part.x;
	int bone = part.y;
	float y = rest_pos.y;
	float front = -rest_normal.z;
	float near = d_near(length(VERTEX), 26.0);
	vec3 c = tint;
	float soft = 0.0; // brillance
	// Axe de la pièce : `u` fait le tour du torse ou du membre.
	float axis = bone >= ARM_L && bone <= FOREARM_R ? sign(rest_pos.x) * 0.222 : (bone >= THIGH_L ? sign(rest_pos.x) * 0.093 : 0.0);
	float u = atan(rest_pos.x - axis, -rest_pos.z) * (axis == 0.0 ? 0.15 : 0.055);
	bool leg = bone >= THIGH_L;

	if (kind == FACE_MAN || kind == FACE_WOMAN) {
		c = painted_face(tint, texelFetch(palette, ivec2(1, part.z), 0).rgb, kind == FACE_WOMAN);
	} else if (kind == HAIR) {
		// Mèches, racines sombres et reflet en couronne.
		float lock = d_noise(vec2(atan(rest_pos.x, rest_pos.z) * 11.0, y * 7.0));
		float fine = d_hash(vec2(floor(atan(rest_pos.x, rest_pos.z) * 34.0), 3.0));
		c *= mix(1.0, 0.62 + 0.55 * lock + 0.3 * fine, max(near, 0.4));
		float shine = 1.0 - smoothstep(0.0, 0.022, abs(y - 1.735 + 0.02 * lock));
		c += (c * 1.2 + 0.035) * shine * 0.7;
		soft = 0.25;
	} else if (kind == SKIN) {
		if (bone == TORSO && front > 0.2) {
			// Pectoraux, abdominaux, nombril (peau nue).
			float ax = abs(rest_pos.x);
			c *= 1.0 - 0.16 * line(ax, 0.004) * step(1.07, y) * step(y, 1.38);
			c *= 1.0 - 0.18 * line(y - 1.262 - 0.5 * ax * ax, 0.005) * step(ax, 0.13);
			c *= 1.0 - 0.5 * step(length(vec2(ax, (y - 1.055) * 0.7)), 0.0075);
		} else if (leg) {
			c *= 1.0 - 0.14 * step(0.0, front) * (1.0 - smoothstep(0.01, 0.045, abs(y - 0.5)));
		}
		soft = 0.12;
	} else if (kind == PANTS || kind == BELTED) {
		bool denim = tint.b > tint.r * 1.35 && tint.b > 0.03;
		if (leg) {
			// Coutures sur les côtés, plis derrière et devant le genou, ourlet.
			float seam = line(rest_pos.z, 0.0035) * step(0.0, (rest_pos.x - axis) * sign(rest_pos.x));
			c = mix(c, denim ? vec3(0.75, 0.42, 0.12) : c * 0.6, seam * 0.7 * near);
			float knee = 1.0 - smoothstep(0.03, 0.13, abs(y - 0.5));
			float crease = d_noise(vec2(u * 22.0, y * 44.0 + u * 30.0));
			c *= 1.0 + (crease - 0.5) * (0.12 + 0.4 * knee + 0.35 * smoothstep(0.78, 0.92, y) + 0.3 * (1.0 - smoothstep(0.08, 0.2, y)));
			if (denim) {
				// Délavé devant.
				c = mix(c, c * 1.35 + 0.035, step(0.0, front) * front * (1.0 - smoothstep(0.05, 0.3, abs(y - 0.66))));
			} else {
				c *= 1.0 + 0.1 * line(u, 0.004) * step(0.3, front);
			}
			c *= 1.0 - 0.3 * line(y - (y > 0.54 ? 0.59 : 0.085), 0.0025) * near;
		} else {
			// Braguette, poches.
			c *= 1.0 - 0.3 * line(rest_pos.x - 0.004, 0.0028) * step(0.0, front);
			float pocket = abs(rest_pos.x) - 0.1 - 0.4 * (0.98 - y);
			c *= 1.0 - 0.3 * line(pocket, 0.003) * step(0.9, y) * step(0.2, front);
			vec2 k = abs(vec2(abs(rest_pos.x) - 0.075, y - 0.915)) - vec2(0.045, 0.04);
			c *= 1.0 - 0.28 * step(max(k.x, k.y), 0.0) * step(-0.004, max(k.x, k.y)) * step(front, -0.2);
			if (kind == BELTED && y > 0.982) {
				// Ceinture (la couleur des chaussures) et boucle dorée.
				c = texelFetch(palette, ivec2(4, part.z), 0).rgb * 0.7;
				vec2 b = vec2(abs(rest_pos.x), abs(y - 1.0));
				float buckle = step(b.x, 0.026) * step(b.y, 0.016) * step(0.0, front);
				c = mix(c, vec3(0.9, 0.62, 0.15), buckle * (1.0 - step(b.x, 0.017) * step(b.y, 0.008)));
			}
		}
	} else if (kind == SKIRT) {
		c *= 0.86 + 0.24 * smoothstep(0.2, 0.8, 0.5 + 0.5 * sin(u * 150.0));
		c *= 1.0 - 0.3 * line(y - 0.985, 0.003);
	} else if (kind == SHOE) {
		// Lacets, bout, liseré.
		float toe = step(rest_pos.z, -0.115);
		c *= 1.0 - 0.16 * toe;
		float laces = line(rest_pos.x - axis, 0.022) * step(-0.112, rest_pos.z) * step(rest_pos.z, -0.045) * step(0.5, fract(rest_pos.z / 0.016));
		c = mix(c, dot(tint, vec3(0.333)) > 0.4 ? c * 0.55 : vec3(0.6), laces * near * step(0.05, y));
		// Semelle.
		c = mix(tint * 0.45 + 0.02, c, step(0.024, y));
		soft = 0.35;
	} else if (kind >= TSHIRT) {
		c = painted_top(tint, texelFetch(palette, ivec2(7, part.z), 0).rgb, kind, part.w, u, y, front);
		if (bone == TORSO && (kind == TANK || kind == CROP)) {
			// Bras nus, encolure ronde, bretelles ; ventre à l'air sous le crop top.
			float ax = abs(rest_pos.x);
			float neckline = kind == CROP ? 1.335 : 1.35;
			float strap = line(ax - 0.092, 0.021);
			float cut = neckline - 0.02 * (1.0 - smoothstep(0.0, 0.08, ax));
			float cloth = max(step(y, cut), strap) * (kind == CROP ? step(1.135, y) : 1.0);
			vec3 skin = texelFetch(palette, ivec2(0, part.z), 0).rgb;
			skin *= 1.0 - 0.25 * line(y - cut, 0.004) - 0.5 * step(length(vec2(ax, (y - 1.055) * 0.7)), 0.0075) * step(0.2, front);
			skin *= 1.0 - 0.22 * step(1.115, y) * step(y, 1.135);
			c *= 1.0 - 0.2 * line(y - cut + 0.008, 0.0025) * (1.0 - strap);
			c = mix(skin, c, cloth);
		}
		// Plis : à la taille, sous les bras, au coude.
		float fold = d_noise(vec2(u * 24.0 + y * 9.0, y * 30.0 - abs(u) * 26.0));
		float where = kind == CROP ? 0.06 : bone == TORSO ? 0.12 + 0.3 * (1.0 - smoothstep(1.0, 1.16, y)) + 0.25 * smoothstep(0.1, 0.18, abs(rest_pos.x)) * step(y, 1.36)
				: 0.14 + 0.35 * (1.0 - smoothstep(0.02, 0.09, abs(y - 1.17)));
		c *= 1.0 + (fold - 0.5) * where;
		// Ourlets et poignets.
		float hem = bone == TORSO ? y - 1.022 : (bone >= ARM_L && y < 1.1 ? y - 0.965 : y - 1.282);
		c *= 1.0 - (kind == CROP ? 0.0 : 0.22) * line(hem, 0.0025) * near;
		c *= 1.0 - 0.25 * line(length(vec2(rest_pos.x, y - 1.475)) - 0.07, 0.004) * step(0.0, front) * (kind == TSHIRT ? 1.0 : 0.0);
	}

	// Ombres douces des creux : entre les jambes, sous les bras, au sol.
	float hollow = 1.0;
	if (leg) {
		hollow = mix(0.68, 1.0, smoothstep(-0.02, 0.05, (rest_pos.x - axis) * sign(rest_pos.x) + 0.045)) * mix(0.8, 1.0, smoothstep(0.0, 0.25, y));
	} else if (bone == PELVIS) {
		hollow = mix(0.6, 1.0, smoothstep(0.79, 0.9, y));
	} else if (bone == TORSO) {
		hollow = mix(1.0, 0.76, smoothstep(0.5, 0.95, abs(rest_normal.x)) * step(y, 1.38));
	} else if (bone >= ARM_L) {
		hollow = mix(0.74, 1.0, smoothstep(-0.8, 0.1, rest_normal.x * sign(rest_pos.x)));
	}

	ALBEDO = c * mix(1.0, hollow, 0.8);
	ROUGHNESS = 0.85 - soft;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	AO = d_sky(up) * hollow;
	// Liseré du ciel sur les contours : on se détache du décor, surtout la nuit.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = (c * 0.6 + 0.08) * rim * mix(vec3(0.16, 0.15, 0.14), vec3(0.55, 0.45, 0.9), night)
			+ c * 0.09 * night;
	if (part.w == REFLECTIVE && kind >= TSHIRT && kind <= SHIRT) {
		// Les bandes accrochent la lumière la nuit.
		EMISSION += c * step(0.55, min(c.r, c.g)) * 0.35 * night;
	}
}

#include "res://shaders/include/lighting.gdshaderinc"
