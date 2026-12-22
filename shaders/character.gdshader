// Personnages low-poly (héroïne et PNJ).
//
// Pas de squelette : le maillage est fait de pièces rigides (bassin, torse,
// tête, bras, avant-bras, cuisses, tibias) et c'est ce vertex shader qui les
// fait tourner autour de leurs articulations. Le processeur ne calcule aucune
// animation : il envoie seulement 5 nombres par personnage. C'est ce qui permet
// une foule sur téléphone.
//
// Couleur des sommets : r = case de la palette (peau, cheveux, haut...),
// g = os (voir les constantes), b = nuance (0.5 = normale, moins = plus sombre).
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
	tint = texelFetch(palette, ivec2(slot, int(look)), 0).rgb * (COLOR.b * 2.0);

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

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.85;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	AO = d_sky(up);
	// Liseré du ciel sur les contours : on se détache du décor, surtout la nuit.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = (tint * 0.6 + 0.08) * rim * mix(vec3(0.16, 0.15, 0.14), vec3(0.55, 0.45, 0.9), night)
			+ tint * 0.09 * night;
}

#include "res://shaders/include/lighting.gdshaderinc"
