class_name CharacterPoses
extends RefCounted
## Position de la main droite d'un personnage, calculée comme dans
## shaders/character.gdshader (mêmes articulations, mêmes angles), pour y
## accrocher une arme : les personnages n'ont pas de squelette, c'est le
## shader qui plie les membres.
##
## Seules les poses où l'on tient une arme sont recopiées ici : marche et
## course (Pose.NONE), saut, et les poses du haut du corps (viser, frapper).
## Si on change une de ces poses dans le shader, il faut la changer ici aussi.

const P_PELVIS := Vector3(0.0, 0.92, 0.0)
const P_WAIST := Vector3(0.0, 1.0, 0.0)
const P_SHOULDER := Vector3(0.2, 1.42, 0.0)
const P_ELBOW := Vector3(0.225, 1.16, 0.0)
## Paume de la main droite, bras au repos (le long du corps).
const HAND := Vector3(0.215, 0.87, -0.005)
## Repère de l'arme dans la main : canon (-Z de l'arme) dans le prolongement de
## l'avant-bras, dessus de l'arme (+Y) vers l'avant quand le bras pend.
const MOUNT := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))

const NONE := 0
const JUMP := 12
const FIRST_UPPER := 15
const LAST_UPPER := 18


## Vrai si la main est calculable dans cette pose (sinon on cache l'arme).
static func supports(pose: int) -> bool:
	return pose == NONE or pose == JUMP or (pose >= FIRST_UPPER and pose <= LAST_UPPER)


## Repère de la main droite (repère de l'arme), dans le repère du maillage
## (avant la mise à l'échelle par la taille du personnage).
## `pose`, `weight`, `phase`, `gait` : comme CharacterVisual.
static func right_hand(pose: int, weight: float, phase: float, gait: float) -> Transform3D:
	var p := _locomotion(phase, gait)
	if weight > 0.001 and pose != NONE:
		var s := _special(pose)
		p = _mix(p, s, weight, pose >= FIRST_UPPER)
	var torso: Vector2 = p["torso"]
	var arm: Vector2 = p["arm"]
	var pelvis: Vector3 = p["pelvis"]
	var bend := _turn(P_ELBOW, Basis(Vector3.RIGHT, p["bend"]))
	var shoulder := _turn(P_SHOULDER, Basis(Vector3.BACK, arm.y) * Basis(Vector3.RIGHT, arm.x))
	var waist := _turn(P_WAIST, Basis(Vector3.UP, torso.y) * Basis(Vector3.RIGHT, torso.x))
	var hips := _turn(P_PELVIS, Basis(Vector3.UP, pelvis.y) * Basis(Vector3.RIGHT, pelvis.x) * Basis(Vector3.BACK, pelvis.z))
	var lift := Transform3D(Basis.IDENTITY, p["lift"])
	return lift * hips * waist * shoulder * bend * Transform3D(MOUNT, HAND)


## Rotation autour d'un pivot.
static func _turn(pivot: Vector3, r: Basis) -> Transform3D:
	return Transform3D(r, pivot - r * pivot)


## Marche et course (locomotion() du shader, sans les petits mouvements à l'arrêt).
static func _locomotion(phase: float, gait: float) -> Dictionary:
	var walk := clampf(gait, 0.0, 1.0)
	var run := clampf(gait - 1.0, 0.0, 1.0)
	var s := sin(phase)
	var c := cos(phase)
	var arm := lerpf(0.32, 0.65, run) * walk
	var elbow := lerpf(0.2, 1.45, run)
	return {
		"torso": Vector2(lerpf(0.0, -0.25, run), -0.12 * s * walk),
		"arm": Vector2(arm * s, 0.08),
		"bend": lerpf(0.12, elbow + 0.25 * maxf(s, 0.0), walk),
		"pelvis": Vector3(0.0, 0.08 * s * walk, 0.0),
		"lift": Vector3(0.0, (absf(c) - 0.6) * lerpf(0.03, 0.07, run) * walk, 0.0),
	}


## Poses spéciales (special_pose() du shader), partant du repos.
static func _special(pose: int) -> Dictionary:
	var p := {"torso": Vector2.ZERO, "arm": Vector2(0.0, 0.08), "bend": 0.12, "pelvis": Vector3.ZERO, "lift": Vector3.ZERO}
	match pose:
		JUMP:
			p["arm"] = Vector2(0.6, 0.6)
			p["bend"] = 0.6
			p["torso"] = Vector2(-0.1, 0.0)
		15:
			# Vise à une main.
			p["arm"] = Vector2(1.55, 0.0)
			p["bend"] = 0.05
			p["torso"] = Vector2(0.0, 0.15)
		16:
			# Vise à deux mains.
			p["arm"] = Vector2(1.4, 0.05)
			p["bend"] = 0.3
			p["torso"] = Vector2(0.0, 0.4)
		17:
			# Coup de poing.
			p["arm"] = Vector2(1.5, 0.0)
			p["bend"] = 0.05
			p["torso"] = Vector2(-0.12, 0.35)
		18:
			# Coup de batte.
			p["arm"] = Vector2(1.3, -0.1)
			p["bend"] = 0.15
			p["torso"] = Vector2(-0.15, 0.85)
	return p


## mix_upper() / mix_pose() du shader : le haut du corps seulement pour les
## poses de visée (les jambes gardent la marche).
static func _mix(a: Dictionary, b: Dictionary, t: float, upper: bool) -> Dictionary:
	var out := a.duplicate()
	out["torso"] = (a["torso"] as Vector2).lerp(b["torso"], t)
	out["arm"] = (a["arm"] as Vector2).lerp(b["arm"], t)
	out["bend"] = lerpf(a["bend"], b["bend"], t)
	if not upper:
		out["pelvis"] = (a["pelvis"] as Vector3).lerp(b["pelvis"], t)
		out["lift"] = (a["lift"] as Vector3).lerp(b["lift"], t)
	return out
