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
// z : pose spéciale (CharacterVisual.Pose), w : poids de cette pose (0 à 1).
instance uniform vec4 anim = vec4(0.0);
// Partie entière : ligne de la palette ; partie décimale : graine (variations).
instance uniform float look = 0.0;
// Jalon « Vie » (héroïne) : x = inclinaison dans les virages (radians, vers
// sa gauche si positif), y = épaules rentrées dans la foule (0 à 1).
instance uniform vec4 body = vec4(0.0);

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
	vec2 torso;
	vec2 head;
	vec2 arm_l;
	vec2 arm_r;
	vec2 hip_l;
	vec2 hip_r;
	vec4 bends; // coude gauche, coude droit, genou gauche, genou droit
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
	p.torso = vec2(0.0);
	p.head = vec2(0.0);
	p.arm_l = vec2(0.0, 0.08);
	p.arm_r = vec2(0.0, 0.08);
	p.hip_l = vec2(0.0);
	p.hip_r = vec2(0.0);
	p.bends = vec4(0.12, 0.12, -0.04, -0.04);
	return p;
}

// Poses du haut du corps (viser, frapper) : les jambes gardent la marche.
const int FIRST_UPPER_POSE = 15;
const int LAST_UPPER_POSE = 18;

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
	return p;
}

// Arrêt, marche et course, selon l'allure.
Pose locomotion(float ph, float gait, float t, float seed) {
	Pose p = rest();
	float walk = clamp(gait, 0.0, 1.0);
	float run = clamp(gait - 1.0, 0.0, 1.0);
	float s = sin(ph);
	float c = cos(ph);
	// Respiration et petits mouvements de tête à l'arrêt.
	float idle = 1.0 - walk;
	p.torso.x = 0.025 * sin(t * 1.7 + seed * 40.0) * idle;
	p.head.y = 0.35 * sin(t * 0.37 + seed * 17.0) * idle;
	float leg = mix(0.42, 0.78, run) * walk;
	p.hip_l.x = leg * s;
	p.hip_r.x = -leg * s;
	float knee = mix(0.8, 1.6, run);
	p.bends.z = -(0.05 + knee * pow(max(c, 0.0), 2.0)) * walk - 0.04 * idle;
	p.bends.w = -(0.05 + knee * pow(max(-c, 0.0), 2.0)) * walk - 0.04 * idle;
	float arm = mix(0.32, 0.65, run) * walk;
	p.arm_l.x = -arm * s;
	p.arm_r.x = arm * s;
	float elbow = mix(0.2, 1.45, run);
	p.bends.x = mix(0.12, elbow + 0.25 * max(-s, 0.0), walk);
	p.bends.y = mix(0.12, elbow + 0.25 * max(s, 0.0), walk);
	p.pelvis.y = 0.08 * s * walk;
	p.torso.y = -0.12 * s * walk;
	p.torso.x = mix(p.torso.x, -0.25, run);
	p.lift.y = (abs(c) - 0.6) * mix(0.03, 0.07, run) * walk;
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

Pose special_pose(int id, float ph, float t, float seed) {
	Pose p = rest();
	if (id == 1) {
		// Assis (banc, terrasse).
		p = sit_pose(t, seed);
	} else if (id == 2) {
		p = lie_pose(seed);
	} else if (id == 3) {
		// Au téléphone.
		p.arm_r = vec2(0.35, -0.15);
		p.bends.y = 2.75;
		p.head = vec2(0.1, -0.25);
		p.arm_l = vec2(0.2, 0.1);
		p.bends.x = 0.3 + 0.15 * sin(t * 1.3);
		p.torso.y = 0.08 * sin(t * 0.7 + seed * 9.0);
	} else if (id == 4) {
		// Mains en l'air.
		p.arm_l = vec2(0.15, 2.75);
		p.arm_r = vec2(0.15, 2.75);
		p.bends.xy = vec2(0.35);
		p.torso.x = 0.08;
		p.head.x = 0.1 * sin(t * 9.0);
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
		// Au volant.
		p.lift = vec3(0.0, -0.5, 0.1);
		p.hip_l = vec2(1.35, 0.15);
		p.hip_r = vec2(1.35, 0.15);
		p.arm_l = vec2(1.05, 0.15);
		p.arm_r = vec2(1.05, 0.15);
		p.bends = vec4(0.55, 0.55, -1.15, -1.15);
		p.torso.x = 0.1;
	} else if (id == 7) {
		// Mange (sandwich, glace).
		p.arm_r = vec2(0.45, -0.1);
		p.bends.y = 2.25 + 0.35 * sin(t * 2.6 + seed * 5.0);
		p.head.x = 0.12;
	} else if (id == 8) {
		// Discute avec les mains.
		p.arm_l = vec2(0.35 + 0.25 * sin(t * 2.1 + seed * 7.0), 0.2);
		p.arm_r = vec2(0.35 + 0.3 * sin(t * 2.7 + seed * 3.0), 0.25);
		p.bends.xy = vec2(1.2 + 0.4 * sin(t * 3.3), 1.1 + 0.5 * sin(t * 2.9 + 1.0));
		p.head.y = 0.25 * sin(t * 0.9 + seed * 11.0);
		p.torso.y = 0.1 * sin(t * 1.1);
	} else if (id == 9) {
		// Accroupi, mains sur la tête (panique).
		p.lift = vec3(0.0, -0.42, 0.05);
		p.hip_l = vec2(1.75, 0.25);
		p.hip_r = vec2(1.75, 0.25);
		p.bends = vec4(2.3, 2.3, -2.2, -2.2);
		p.arm_l = vec2(0.5, 1.9);
		p.arm_r = vec2(0.5, 1.9);
		p.torso.x = -0.45;
		p.head.x = -0.35 + 0.05 * sin(t * 14.0);
	} else if (id == 10) {
		// Nage le crawl, sur le ventre.
		p.pelvis = vec3(-1.5708, 0.0, 0.12 * sin(ph));
		p.lift = vec3(0.0, -1.0, 0.0);
		p.arm_l = vec2(mod(ph, 6.2832), 0.15);
		p.arm_r = vec2(mod(ph + 3.1416, 6.2832), 0.15);
		p.bends = vec4(0.3, 0.3, -0.2 - 0.2 * sin(ph * 2.0), -0.2 + 0.2 * sin(ph * 2.0));
		p.hip_l.x = 0.25 * sin(ph * 2.0);
		p.hip_r.x = -0.25 * sin(ph * 2.0);
		p.head.y = 0.6 * sin(ph);
	} else if (id == 11) {
		// Danse années 80.
		float beat = t * 4.2 + seed * 3.0;
		p.lift.y = -0.05 * abs(sin(beat));
		p.pelvis.y = 0.3 * sin(beat * 0.5);
		p.arm_l = vec2(0.6 + 0.6 * sin(beat), 0.9 + 0.7 * sin(beat * 0.5));
		p.arm_r = vec2(0.6 - 0.6 * sin(beat), 0.9 - 0.7 * sin(beat * 0.5));
		p.bends = vec4(1.2, 1.2, -0.35 * abs(sin(beat)), -0.35 * abs(cos(beat)));
		p.head.x = 0.15 * sin(beat * 2.0);
	} else if (id == 12) {
		// Saut.
		p.hip_l.x = 0.75;
		p.hip_r.x = -0.15;
		p.bends = vec4(0.6, 0.6, -1.2, -0.5);
		p.arm_l = vec2(-0.4, 0.6);
		p.arm_r = vec2(0.6, 0.6);
		p.torso.x = -0.1;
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
	} else if (id == 16) {
		// Vise à deux mains (pistolet-mitrailleur, fusil à pompe).
		p.arm_r = vec2(1.4, 0.05);
		p.bends.y = 0.3;
		p.arm_l = vec2(1.45, -0.3);
		p.bends.x = 0.8;
		p.torso.y = 0.4;
		p.head.y = -0.4;
	} else if (id == 17) {
		// Coup de poing : bras droit tendu, garde à gauche.
		p.arm_r = vec2(1.5, 0.0);
		p.bends.y = 0.05;
		p.arm_l = vec2(0.9, 0.25);
		p.bends.x = 2.0;
		p.torso = vec2(-0.12, 0.35);
		p.head.y = -0.35;
	} else if (id == 18) {
		// Coup de batte : fin du mouvement, élan vers la gauche.
		p.arm_r = vec2(1.3, -0.1);
		p.bends.y = 0.15;
		p.arm_l = vec2(1.2, 0.3);
		p.bends.x = 0.5;
		p.torso = vec2(-0.15, 0.85);
		p.head.y = -0.7;
	} else if (id == 19) {
		// À moto : à califourchon, penché vers le guidon, la tête relevée.
		p.lift = vec3(0.0, -0.3, 0.0);
		p.hip_l = vec2(0.95, 0.28);
		p.hip_r = vec2(0.95, 0.28);
		p.bends = vec4(0.45, 0.45, -1.55, -1.55);
		p.arm_l = vec2(1.05, 0.22);
		p.arm_r = vec2(1.05, 0.22);
		p.torso.x = -0.3;
		p.head.x = 0.25;
	} else if (id == 20) {
		// Attente : mains sur les hanches, le poids sur une jambe.
		p.arm_l = vec2(-0.25, 0.6);
		p.arm_r = vec2(-0.25, 0.6);
		p.bends.xy = vec2(1.95);
		p.pelvis.z = 0.07;
		p.hip_l.y = 0.12;
		p.bends.w = -0.25;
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
		p.torso.y = -0.08;
	} else if (id == 25) {
		// Adossé au mur : bras croisés, un pied à plat contre la façade.
		p.lift = vec3(0.0, -0.02, 0.06);
		p.torso.x = -0.1;
		p.arm_l = vec2(0.55, -0.35);
		p.arm_r = vec2(0.5, -0.4);
		p.bends.xy = vec2(1.75, 1.8);
		p.hip_r = vec2(0.55, 0.05);
		p.bends.w = -1.5;
		p.head = vec2(-0.05, 0.4 * sin(t * 0.3 + seed * 13.0));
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

	Pose p = locomotion(anim.x, anim.y, TIME, seed);
	if (anim.w > 0.001) {
		int id = int(anim.z + 0.5);
		Pose s = special_pose(id, anim.x, TIME, seed);
		bool upper = id >= FIRST_UPPER_POSE && id <= LAST_UPPER_POSE;
		p = upper ? mix_upper(p, s, anim.w) : mix_pose(p, s, anim.w);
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
		turn(v, n, P_WAIST, rot_y(p.torso.y) * rot_x(p.torso.x));
	}
	turn(v, n, P_PELVIS, rot_y(p.pelvis.y) * rot_x(p.pelvis.x) * rot_z(p.pelvis.z));
	v += p.lift;
	// Penchée dans les virages, autour des pieds.
	if (abs(body.x) > 0.001) {
		turn(v, n, vec3(0.0), rot_z(body.x));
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
