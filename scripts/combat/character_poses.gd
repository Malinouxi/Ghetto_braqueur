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
const RELOAD := 28


## Vrai si la main est calculable dans cette pose (sinon on cache l'arme).
static func supports(pose: int) -> bool:
	return pose == NONE or pose == JUMP or is_upper(pose)


static func is_upper(pose: int) -> bool:
	return (pose >= FIRST_UPPER and pose <= LAST_UPPER) or pose == RELOAD


## Repère de la main droite (repère de l'arme), dans le repère du maillage
## (avant la mise à l'échelle par la taille du personnage).
## `pose`, `weight`, `phase`, `gait`, `from` (pose quittée), `body` et `act` :
## comme CharacterVisual (paramètres d'instance du shader).
static func right_hand(pose: int, weight: float, phase: float, gait: float, from := NONE,
		body := Vector4.ZERO, act := Vector4.ZERO) -> Transform3D:
	var p := locomotion(phase, gait, int(body.z) & 3, act.z)
	if weight > 0.001 and pose != NONE:
		var w := weight * weight * (3.0 - 2.0 * weight)
		var s := _special(pose, act)
		if from != NONE:
			var q := _special(from, act)
			q = _mix(p, q, 1.0, true) if is_upper(from) else q
			s = _mix(p, s, 1.0, true) if is_upper(pose) else s
			p = _mix(q, s, w, false)
		else:
			p = _mix(p, s, w, is_upper(pose))
	var torso: Vector3 = p["torso"]
	var arm: Vector2 = p["arm"]
	var pelvis: Vector3 = p["pelvis"]
	var flinch := maxf(-act.y, 0.0)
	torso += Vector3(0.4, 0.3, 0.0) * flinch
	arm.y += 0.6 * flinch
	var bend := _turn(P_ELBOW, Basis(Vector3.RIGHT, p["bend"]))
	var shoulder := _turn(P_SHOULDER, Basis(Vector3.BACK, arm.y) * Basis(Vector3.RIGHT, arm.x))
	var waist := _turn(P_WAIST, Basis(Vector3.UP, torso.y) * Basis(Vector3.RIGHT, torso.x) * Basis(Vector3.BACK, torso.z))
	var hips := _turn(P_PELVIS, Basis(Vector3.UP, pelvis.y) * Basis(Vector3.RIGHT, pelvis.x) * Basis(Vector3.BACK, pelvis.z))
	var lift := Transform3D(Basis.IDENTITY, p["lift"])
	var lean := Transform3D(Basis(Vector3.BACK, body.x) * Basis(Vector3.RIGHT, body.w), Vector3.ZERO)
	return lean * lift * hips * waist * shoulder * bend * Transform3D(MOUNT, HAND)


## Rotation autour d'un pivot.
static func _turn(pivot: Vector3, r: Basis) -> Transform3D:
	return Transform3D(r, pivot - r * pivot)


## Une jambe dans son cycle (leg_cycle() du shader) : hanche, genou, cheville.
static func leg_cycle(ph: float, walk: float, run: float) -> Vector3:
	var s := sin(ph)
	var c := cos(ph)
	var hip := (lerpf(0.4, 0.74, run) * s + lerpf(0.03, 0.2, run) + run * 0.22 * maxf(c, 0.0)) * walk
	var swing := maxf(cos(ph + 0.55), 0.0)
	var load := maxf(s, 0.0) * maxf(-c, 0.0) * 2.0
	var knee := -0.04 - (lerpf(0.86, 1.8, run) * swing * swing + lerpf(0.24, 0.55, run) * load) * walk
	var planted := smoothstep(0.35, -0.2, c)
	var heel := pow(maxf(s, 0.0), 4.0) * lerpf(0.34, 0.12, run)
	var toe := pow(maxf(-s, 0.0), 3.0) * lerpf(0.6, 0.85, run)
	var ankle := lerpf(-0.12, -(hip + knee), planted) + (heel - toe) * walk
	return Vector3(hip, knee, lerpf(-(hip + knee), ankle, walk))


## Hauteur du point le plus bas d'une jambe (lowest() du shader).
static func lowest(leg: Vector3) -> float:
	var k := leg.x + leg.y
	var a := k + leg.z
	var ankle := 0.9 - 0.4 * cos(leg.x) - 0.42 * cos(k)
	return ankle - 0.08 * cos(a) + minf(-0.085 * sin(a), 0.17 * sin(a))


## Marche et course (locomotion() du shader, sans les petits mouvements à
## l'arrêt ni les attentes des passants : armé, on n'en a pas).
## `style` : 0 homme, 1 femme, 2 costaud ; `crouch` : réception d'un saut.
static func locomotion(phase: float, gait: float, style := 0, crouch := 0.0) -> Dictionary:
	var walk := clampf(gait, 0.0, 1.0)
	var run := clampf(gait - 1.0, 0.0, 1.0)
	var idle := 1.0 - walk
	var s := sin(phase)
	var c := cos(phase)
	var fem := 1.0 if style == 1 else 0.0
	var big := 1.0 if style == 2 else 0.0
	var left := leg_cycle(phase, walk, run) + Vector3(0.75, -1.5, 0.75) * crouch
	var right := leg_cycle(phase + 3.14159, walk, run) + Vector3(0.6, -1.3, 0.7) * crouch
	var stance := 0.055 * 0.6 * idle
	var pelvis := Vector3(0.0, -(0.09 + 0.07 * fem) * s * walk, (0.04 + 0.05 * fem + 0.03 * big) * c * walk + stance)
	left += Vector3(0.22 * (1.0 - crouch), -0.44 * (1.0 - crouch), 0.22) * 0.6 * idle
	var lift := Vector3((0.012 + 0.008 * fem + 0.02 * big) * c * walk + 0.35 * stance,
			-minf(lowest(left), lowest(right)) + 0.075 * run * pow(absf(s), 3.0), 0.0)
	var swing := sin(phase - 0.3)
	var elbow := lerpf(0.24, 1.5, run)
	return {
		"torso": Vector3(-0.03 * walk - 0.17 * run - 0.3 * crouch, (0.19 + 0.07 * big + 0.05 * run) * s * walk,
				-1.15 * pelvis.z + 0.05 * big * c * walk),
		"arm": Vector2(lerpf(0.36 + 0.06 * fem, 0.78, run) * walk * swing - 0.1 * run,
				0.08 + 0.05 * fem * walk + 0.12 * big + 0.06 * run + 0.5 * crouch),
		"bend": lerpf(0.14, elbow + 0.32 * maxf(swing, 0.0), walk),
		"pelvis": pelvis,
		"lift": lift,
	}


## strike_curve() du shader : 0 = armé, 1 = bras tendu.
static func strike_curve(t: float) -> float:
	return smoothstep(0.1, 0.36, t) * (1.0 - 0.75 * smoothstep(0.55, 1.0, t))


## Poses spéciales (special_pose() du shader), partant du repos.
static func _special(pose: int, act := Vector4.ZERO) -> Dictionary:
	var p := {"torso": Vector3.ZERO, "arm": Vector2(0.0, 0.08), "bend": 0.12, "pelvis": Vector3.ZERO, "lift": Vector3.ZERO}
	match pose:
		JUMP:
			var fall := clampf(0.5 - act.w * 0.8, 0.0, 1.0)
			p["arm"] = Vector2(1.1, 0.4).lerp(Vector2(0.2, 1.25), fall)
			p["bend"] = lerpf(0.9, 0.45, fall)
			p["torso"] = Vector3(lerpf(-0.2, 0.04, fall), 0.0, 0.0)
		15:
			# Vise à une main.
			p["arm"] = Vector2(1.55, 0.0)
			p["bend"] = 0.05
			p["torso"] = Vector3(0.0, 0.15, 0.0)
			_kick_back(p, act.y)
		16:
			# Vise à deux mains.
			p["arm"] = Vector2(1.4, 0.05)
			p["bend"] = 0.3
			p["torso"] = Vector3(0.0, 0.4, 0.0)
			_kick_back(p, act.y)
		17:
			# Coup de poing.
			p["arm"] = Vector2(1.5, 0.0)
			p["bend"] = 0.05
			p["torso"] = Vector3(-0.12, 0.35, 0.0)
			if act.x > 0.0:
				var hit := strike_curve(act.x)
				p["arm"] = Vector2(0.35, 0.35).lerp(p["arm"], hit)
				p["bend"] = lerpf(2.3, p["bend"], hit)
				p["torso"] = Vector3(0.02, -0.45, 0.0).lerp(p["torso"], hit)
			elif act.x < 0.0:
				p["arm"] = Vector2(0.9, 0.25)
				p["bend"] = 2.0
				p["torso"] = Vector3(0.02, 0.45, 0.0).lerp(Vector3(-0.12, -0.35, 0.0), strike_curve(-act.x))
		18:
			# Coup de batte.
			p["arm"] = Vector2(1.3, -0.1)
			p["bend"] = 0.15
			p["torso"] = Vector3(-0.15, 0.85, 0.0)
			if act.x > 0.0:
				var back := 1.0 - smoothstep(0.12, 0.4, act.x)
				var after := smoothstep(0.42, 0.85, act.x)
				p["arm"] = (p["arm"] as Vector2).lerp(Vector2(0.95, -0.55), after).lerp(Vector2(1.7, 0.75), back)
				p["bend"] = lerpf(lerpf(p["bend"], 0.7, after), 1.7, back)
				p["torso"] = (p["torso"] as Vector3).lerp(Vector3(-0.2, 1.05, -0.08), after).lerp(Vector3(0.08, -0.7, 0.0), back)
		RELOAD:
			# Recharge.
			p["arm"] = Vector2(0.5, -0.05)
			p["bend"] = 1.35
			p["torso"] = Vector3(-0.08, 0.15, 0.0)
	return p


## Recul de l'arme (kick_back() du shader).
static func _kick_back(p: Dictionary, amount: float) -> void:
	var k := maxf(amount, 0.0)
	p["arm"] += Vector2(0.22 * k, 0.0)
	p["bend"] += 0.2 * k
	p["torso"] += Vector3(0.07 * k, 0.0, 0.0)


## mix_upper() / mix_pose() du shader : le haut du corps seulement pour les
## poses de visée (les jambes gardent la marche).
static func _mix(a: Dictionary, b: Dictionary, t: float, upper: bool) -> Dictionary:
	var out := a.duplicate()
	out["torso"] = (a["torso"] as Vector3).lerp(b["torso"], t)
	out["arm"] = (a["arm"] as Vector2).lerp(b["arm"], t)
	out["bend"] = lerpf(a["bend"], b["bend"], t)
	if not upper:
		out["pelvis"] = (a["pelvis"] as Vector3).lerp(b["pelvis"], t)
		out["lift"] = (a["lift"] as Vector3).lerp(b["lift"], t)
	return out
