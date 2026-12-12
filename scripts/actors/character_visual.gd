class_name CharacterVisual
extends MeshInstance3D
## Un personnage affiché : maillage de sa silhouette, ligne de palette, et les
## 5 nombres d'animation envoyés au shader (phase du pas, allure, pose, poids,
## apparence). Voir shaders/character.gdshader.
##
## Le « devant » est l'axe -Z, les pieds à l'origine.

enum Pose { NONE, SIT, LIE, PHONE, HANDS_UP, SUNBATHE, DRIVE, EAT, TALK, COWER, SWIM, DANCE, JUMP, FLAIL,
		HANDS_UP_SEATED, AIM_ONE, AIM_TWO, PUNCH, SWING, RIDE, IDLE_HIPS, IDLE_FAN, IDLE_LOOK, IDLE_ADJUST, WAVE,
		LEAN_WALL }
## De AIM_ONE à SWING, seul le haut du corps bouge : on peut marcher en visant.
## RIDE (à moto) est une pose complète. Jalon « Vie » : attentes de l'héroïne
## (IDLE_HIPS, IDLE_FAN, IDLE_LOOK, IDLE_ADJUST), salut (WAVE), adossé au mur
## (LEAN_WALL).
const FIRST_UPPER_POSE := Pose.AIM_ONE
const LAST_UPPER_POSE := Pose.SWING

## Diamètre de l'ombre en disque (m).
const BLOB_SIZE := 0.85
## Poses sans ombre au sol : assise dans un véhicule, à la nage.
const NO_BLOB_POSES: Array[Pose] = [Pose.DRIVE, Pose.RIDE, Pose.HANDS_UP_SEATED, Pose.SWIM]

## Longueur d'un cycle de pas (deux pas) en marchant et en courant (m).
const WALK_STRIDE := 1.35
const RUN_STRIDE := 2.6
## Vitesse (m/s) d'une marche franche, et à partir de laquelle on court.
const WALK_SPEED := 1.5
const RUN_FROM := 2.4
const RUN_FULL := 5.0

var look: CharacterLook
var phase := 0.0
var gait := 0.0
var pose := Pose.NONE
## Vitesse de passage d'une pose à l'autre (poids par seconde).
var blend_speed := 4.0

## Ombre en disque (rendu rétro), ou null (assis dans un véhicule de la
## circulation : pas d'ombre portée non plus).
var blob: BlobShadow
var _row := -1
var _seed := 0.0
var _body := Vector2.ZERO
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
	if instant:
		pose = new_pose
		_weight = 0.0 if new_pose == Pose.NONE else 1.0
		_push()
	elif direct and new_pose != Pose.NONE:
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
	var stride := lerpf(WALK_STRIDE, RUN_STRIDE, clampf(gait - 1.0, 0.0, 1.0))
	if speed > 0.05:
		phase = fmod(phase + speed * delta / stride * TAU, TAU)
	elif gait < 0.05:
		phase = move_toward(phase, 0.0 if phase < PI else TAU, delta * 3.0)
	# On sort de l'ancienne pose avant d'entrer dans la nouvelle.
	if _target != pose:
		_weight = move_toward(_weight, 0.0, delta * blend_speed)
		if _weight <= 0.0:
			pose = _target
	elif pose != Pose.NONE:
		_weight = move_toward(_weight, 1.0, delta * blend_speed)
	else:
		_weight = 0.0
	if blob:
		blob.set_suppressed(_target in NO_BLOB_POSES or pose in NO_BLOB_POSES)
	_push()


## Inclinaison dans les virages (radians, vers sa gauche si positif) et
## épaules rentrées (0 à 1) : héroïne seulement. Envoyé seulement s'il change.
func set_body(lean: float, tuck: float) -> void:
	var b := Vector2(snappedf(lean, 0.005), snappedf(tuck, 0.02))
	if b != _body:
		_body = b
		set_instance_shader_parameter(&"body", Vector4(b.x, b.y, 0.0, 0.0))


func body() -> Vector2:
	return _body


func _push() -> void:
	set_instance_shader_parameter(&"anim", Vector4(phase, gait, float(pose), _weight))
