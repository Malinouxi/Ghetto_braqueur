class_name CharacterVisual
extends MeshInstance3D
## Un personnage affiché : maillage de sa silhouette, ligne de palette, et les
## 5 nombres d'animation envoyés au shader (phase du pas, allure, pose, poids,
## apparence). Voir shaders/character.gdshader.
##
## Le « devant » est l'axe -Z, les pieds à l'origine.

enum Pose { NONE, SIT, LIE, PHONE, HANDS_UP, SUNBATHE, DRIVE, EAT, TALK, COWER, SWIM, DANCE, JUMP, FLAIL,
		HANDS_UP_SEATED, AIM_ONE, AIM_TWO, PUNCH, SWING, RIDE, IDLE_HIPS, IDLE_FAN, IDLE_LOOK, IDLE_ADJUST, WAVE,
		LEAN_WALL, CLIMB, TREAD, RELOAD }
## De AIM_ONE à SWING, seul le haut du corps bouge : on peut marcher en visant.
## RIDE (à moto) est une pose complète. Jalon « Vie » : attentes de l'héroïne
## (IDLE_HIPS, IDLE_FAN, IDLE_LOOK, IDLE_ADJUST), salut (WAVE), adossé au mur
## (LEAN_WALL). Refonte des animations : échelle (CLIMB), surplace dans l'eau
## (TREAD), recharge (RELOAD, haut du corps seulement).
const FIRST_UPPER_POSE := Pose.AIM_ONE
const LAST_UPPER_POSE := Pose.SWING

## Diamètre de l'ombre en disque (m).
const BLOB_SIZE := 0.85
## Poses sans ombre au sol : assise dans un véhicule, à la nage.
const NO_BLOB_POSES: Array[Pose] = [Pose.DRIVE, Pose.RIDE, Pose.HANDS_UP_SEATED, Pose.SWIM, Pose.TREAD]

## Longueur d'un cycle de pas (deux pas) en marchant et en courant (m).
const WALK_STRIDE := 1.35
const RUN_STRIDE := 2.6
## Vitesse (m/s) d'une marche franche, et à partir de laquelle on court.
const WALK_SPEED := 1.5
const RUN_FROM := 2.4
const RUN_FULL := 5.0
## Élan : radians par m/s², plafond, lissage (penche en démarrant, se redresse
## en freinant).
const MOMENTUM_GAIN := 0.022
const MAX_MOMENTUM := 0.17
const MOMENTUM_SMOOTH := 7.0
## Gestes brefs (s) : recul d'une arme, choc encaissé, réception d'un saut.
const RECOIL_TIME := 0.14
const FLINCH_TIME := 0.35
const LAND_TIME := 0.32
## Poses où un coup part (voir `strike`).
const STRIKE_POSES: Array[Pose] = [Pose.PUNCH, Pose.SWING]

var look: CharacterLook
var phase := 0.0
var gait := 0.0
var pose := Pose.NONE
## Vitesse de passage d'une pose à l'autre (poids par seconde).
var blend_speed := 4.0
## Pose que l'on quitte pendant un passage direct d'une pose à l'autre.
var from_pose := Pose.NONE
## Une arme en main : pas de mains dans les poches ni de bras croisés.
var armed := false:
	set(value):
		if armed != value:
			armed = value
			_push_body()
## Panique : elle court les bras au ciel.
var panic := false:
	set(value):
		if panic != value:
			panic = value
			_push_body()

## Ombre en disque (rendu rétro), ou null (assis dans un véhicule de la
## circulation : pas d'ombre portée non plus).
var blob: BlobShadow
var _row := -1
var _seed := 0.0
var _style := 0
var _body := Vector2.ZERO
var _momentum := 0.0
var _last_speed := 0.0
var _sent_body := Vector4.ZERO
var _act := Vector4.ZERO
var _recoil := 0.0
var _flinch := 0.0
var _land := 0.0
var _land_force := 0.0
## Coup en cours : durée, temps écoulé (négatif : aucun), poing gauche.
var _strike_time := 0.0
var _strike_at := -1.0
var _strike_left := false
var _axis := 0.0
var _target := Pose.NONE
var _weight := 0.0


## `row` : ligne de palette imposée (l'héroïne), sinon une ligne libre.
func setup(new_look: CharacterLook, row := -1) -> void:
	release()
	look = new_look
	mesh = CharacterModel.mesh_for(look)
	if row >= 0:
		_row = row
		CharacterModel.write_row(row, look)
	else:
		_row = CharacterModel.allocate_row(look)
	_seed = randf() * 0.98
	scale = Vector3.ONE * look.height
	set_instance_shader_parameter(&"look", _row + _seed)
	if blob:
		blob.resize(Vector2(BLOB_SIZE, BLOB_SIZE) / look.height)
	_style = 1 if look.body == &"femme" else (2 if look.body == &"costaud" else 0)
	_reset_gestures()
	_push_body()
	_push()


func _ready() -> void:
	if cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and blob == null:
		var h := look.height if look else 1.0
		blob = BlobShadow.attach(self, Vector2(BLOB_SIZE, BLOB_SIZE) / h, self)


## Rend la ligne de palette (à appeler avant de libérer le personnage).
func release() -> void:
	if _row > CharacterModel.PLAYER_ROW:
		CharacterModel.free_row(_row)
	_row = -1


# Pas sur _exit_tree : un personnage déplacé d'un parent à l'autre (entrer
# dans une voiture) garde sa ligne.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		release()


## Change de pose en douceur (Pose.NONE : revient à la marche).
## `instant` : tout de suite, sans transition ; `direct` : passe directement
## à la nouvelle pose sans repasser par la marche (chute, choc).
func set_pose(new_pose: Pose, instant := false, direct := false) -> void:
	_target = new_pose
	if new_pose in STRIKE_POSES and pose != new_pose and _strike_at < 0.0:
		strike(0.4)
	if instant:
		from_pose = Pose.NONE
		pose = new_pose
		_weight = 0.0 if new_pose == Pose.NONE else 1.0
		_push()
	elif direct and new_pose != Pose.NONE and new_pose != pose:
		_cross_to(new_pose)


## Fondu de la pose affichée vers une autre. En plein fondu, on garde le poids
## (la nouvelle remplace celle qui arrivait).
func _cross_to(new_pose: Pose) -> void:
	if pose != Pose.NONE and _weight >= 0.99:
		from_pose = pose
		_weight = 0.0
	pose = new_pose


## Poids de la pose affichée (0 : marche normale, 1 : pose complète).
func pose_weight() -> float:
	return _weight


func get_target_pose() -> Pose:
	return _target


## À appeler à chaque image avec la vitesse horizontale (m/s).
func animate(delta: float, speed: float) -> void:
	var target_gait := clampf(speed / WALK_SPEED, 0.0, 1.0) + clampf((speed - RUN_FROM) / (RUN_FULL - RUN_FROM), 0.0, 1.0)
	gait = move_toward(gait, target_gait, delta * 5.0)
	# À petite allure, de petits pas (sinon les pieds glissent).
	var stride := lerpf(WALK_STRIDE, RUN_STRIDE, clampf(gait - 1.0, 0.0, 1.0)) * lerpf(0.45, 1.0, clampf(gait, 0.0, 1.0))
	if speed > 0.05:
		phase = fmod(phase + speed * delta / stride * TAU, TAU)
	elif gait < 0.05:
		phase = move_toward(phase, 0.0 if phase < PI else TAU, delta * 3.0)
	_blend(delta)
	_animate_gestures(delta, speed)
	if blob:
		blob.set_suppressed(_target in NO_BLOB_POSES or pose in NO_BLOB_POSES)
	_push()


## Inclinaison dans les virages (radians, vers sa gauche si positif) et
## épaules rentrées (0 à 1) : héroïne seulement. Envoyé seulement s'il change.
func set_body(lean: float, tuck: float) -> void:
	_body = Vector2(snappedf(lean, 0.005), snappedf(tuck, 0.02))
	_push_body()


func body() -> Vector2:
	return _body


## D'une pose à l'autre : fondu direct si l'ancienne est bien installée, sinon
## on la quitte d'abord.
func _blend(delta: float) -> void:
	var step := delta * blend_speed
	if from_pose != Pose.NONE:
		_weight = move_toward(_weight, 1.0, step)
		if _weight >= 1.0:
			from_pose = Pose.NONE
	elif _target == pose:
		_weight = move_toward(_weight, 1.0, step) if pose != Pose.NONE else 0.0
	elif pose == Pose.NONE:
		pose = _target
		_weight = minf(step, 1.0)
	elif _target != Pose.NONE and _weight >= 0.99:
		_cross_to(_target)
		_weight = minf(step, 1.0)
	else:
		_weight = move_toward(_weight, 0.0, step)
		if _weight <= 0.0:
			pose = _target


# --- Gestes ---------------------------------------------------------------------------

## Un coup part : `seconds` pour armer, frapper et ramener ; `left` : du poing
## gauche ; `from` : déjà lancé (0 à 1).
func strike(seconds: float, left := false, from := 0.0) -> void:
	_strike_time = maxf(seconds, 0.01)
	_strike_at = _strike_time * from
	_strike_left = left
	_push_act()


## Une arme à feu part : `force` de 0 à 1.
func recoil(force := 0.6) -> void:
	_recoil = clampf(force, 0.0, 1.0)


## Elle encaisse un coup ou une balle sans tomber.
func flinch() -> void:
	_flinch = 1.0


## Réception d'un saut : `force` de 0 à 1.
func land(force: float) -> void:
	_land = 1.0
	_land_force = clampf(force, 0.0, 1.0)


## Assis : volant (−1 à gauche, 1 à droite). En l'air : vitesse verticale
## (1 monte, −1 tombe).
func set_axis(value: float) -> void:
	_axis = snappedf(clampf(value, -1.0, 1.0), 0.04)
	_push_act()


func gestures() -> Vector4:
	return _act


func momentum() -> float:
	return _momentum


func _reset_gestures() -> void:
	from_pose = Pose.NONE
	panic = false
	armed = false
	_momentum = 0.0
	_last_speed = 0.0
	_recoil = 0.0
	_flinch = 0.0
	_land = 0.0
	_strike_at = -1.0
	_axis = 0.0
	_push_act()


func _animate_gestures(delta: float, speed: float) -> void:
	# Un saut de vitesse énorme est une téléportation, pas un élan.
	var accel := (speed - _last_speed) / maxf(delta, 0.0001)
	_last_speed = speed
	var wanted := clampf(-accel * MOMENTUM_GAIN, -MAX_MOMENTUM, MAX_MOMENTUM) if absf(accel) < 200.0 else 0.0
	_momentum = lerpf(_momentum, wanted, 1.0 - exp(-MOMENTUM_SMOOTH * delta))
	_recoil = move_toward(_recoil, 0.0, delta / RECOIL_TIME)
	_flinch = move_toward(_flinch, 0.0, delta / FLINCH_TIME)
	_land = move_toward(_land, 0.0, delta / LAND_TIME)
	if _strike_at >= 0.0:
		_strike_at = minf(_strike_at + delta, _strike_time)
		if _target not in STRIKE_POSES and _weight <= 0.0:
			_strike_at = -1.0
	_push_body()
	_push_act()


func _push_act() -> void:
	var hit := 0.0
	if _strike_at >= 0.0:
		hit = clampf(_strike_at / _strike_time, 0.02, 1.0) * (-1.0 if _strike_left else 1.0)
	# Réception : vite en bas, puis elle se relève.
	var crouch := sin(clampf(1.0 - _land, 0.0, 1.0) * PI) * _land_force if _land > 0.0 else 0.0
	var a := Vector4(snappedf(hit, 0.01), snappedf(_recoil - _flinch, 0.02), snappedf(crouch, 0.02), _axis)
	if a != _act:
		_act = a
		set_instance_shader_parameter(&"act", a)


func _push_body() -> void:
	var b := Vector4(_body.x, -1.0 if panic else _body.y, _style + (4 if armed else 0), snappedf(_momentum, 0.01))
	if b != _sent_body:
		_sent_body = b
		set_instance_shader_parameter(&"body", b)


## La main droite est-elle calculable en ce moment ? (sinon on cache l'arme)
func hand_known() -> bool:
	return CharacterPoses.supports(pose) and CharacterPoses.supports(from_pose)


## Repère de l'arme dans sa main droite, gestes compris.
func hand() -> Transform3D:
	return CharacterPoses.right_hand(pose, _weight, phase, gait, from_pose, _sent_body, _act)


func _push() -> void:
	set_instance_shader_parameter(&"anim", Vector4(phase, gait, float(pose + 64 * from_pose), _weight))
