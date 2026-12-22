class_name CameraRig
extends Node3D
## Caméra à la troisième personne.
##
## Elle pivote autour de la cible (doigt, souris ou stick droit) et se
## rapproche automatiquement devant un mur grâce au SpringArm3D.

@export var target_path: NodePath = ^".."
@export var height := 1.55
@export var distance := 4.2
## Plus c'est grand, plus la caméra colle à la cible.
@export var follow_sharpness := 18.0
## Radians par pixel glissé.
@export var drag_sensitivity := 0.0045
## Radians par seconde au stick.
@export var stick_speed := 3.0
@export var min_pitch_deg := -70.0
@export var max_pitch_deg := 35.0

@export_group("Véhicule")
@export var vehicle_distance := 6.5
@export var vehicle_height := 1.9
@export var vehicle_pitch_deg := -12.0
## Secondes sans toucher la caméra avant qu'elle se recale derrière le véhicule.
@export var recenter_delay := 1.0
## Hélicoptère (J7) : plus loin, plus haut, regard plus plongeant.
@export var heli_distance := 13.0
@export var heli_height := 3.4
@export var heli_pitch_deg := -16.0
## Avion : encore plus loin derrière, regard moins plongeant (on voit l'horizon).
@export var plane_distance := 16.0
@export var plane_height := 4.0
@export var plane_pitch_deg := -9.0
## Vue en hélicoptère (m) : toute l'île et la mer autour (quartiers simplifiés
## de loin : FarDistricts). À pied et en voiture, celle de la scène.
const HELI_FAR := 6000.0
## Dans un intérieur (m) : rien de l'île, 500 m au-dessus, n'est dessiné.
const INDOOR_FAR := 150.0
## Caméra plus près d'elle dans un intérieur (m).
const INDOOR_DISTANCE := 3.4
## Recul de la caméra à pleine vitesse, en conduite assistée (m).
const FAST_DISTANCE := 1.4
@export var base_fov := 70.0
## FOV ajouté à pleine vitesse (sensation de vitesse).
@export var speed_fov := 14.0

var yaw := 0.0
var pitch := deg_to_rad(-15.0)

var _target: Node3D
var _vehicle_mode := false
## Hélicoptère ou avion (Aircraft) : vue lointaine ; distance, hauteur et
## angle de l'un ou de l'autre.
var _heli_mode := false
## En hélicoptère, regarder ce qu'il y a dessous (treuil, StepWinch) : la
## caméra plonge de WINCH_PITCH, sauf si le joueur la tourne.
var look_down := false
const WINCH_PITCH := -45.0
var _air_distance := 0.0
var _air_height := 0.0
var _air_pitch := 0.0
var _idle_time := 0.0
var _ground_far := 0.0
var _indoors := false
## Secousse (J9) : de 0 à 1, s'éteint en SHAKE_DECAY par seconde ; l'écart
## suit le carré (une petite secousse reste petite).
var trauma := 0.0
var _shake_time := 0.0
const SHAKE_DECAY := 1.4
## Écart maximal de l'image (m) et rotation (rad) à trauma = 1.
const SHAKE_OFFSET := 0.35
const SHAKE_ROLL := 0.05
## Caméra de saut (Bitume 2/6) : de côté, plus bas, tant que `_stunt_left` > 0 ;
## un geste du joueur la rend tout de suite.
const STUNT_SIDE := deg_to_rad(105.0)
const STUNT_PITCH := deg_to_rad(-4.0)
const STUNT_SHARPNESS := 4.0
var _stunt_left := 0.0
var _stunt_side := 1.0
## Champ de vision élargi (nitro, Bitume 4/6) : degrés en plus, secondes.
var _fov_kick := 0.0
var _fov_kick_left := 0.0

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	top_level = true
	# La caméra est déplacée dans _process : pas d'interpolation physique en plus.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_target = get_node_or_null(target_path) as Node3D
	_ground_far = camera.far
	spring_arm.spring_length = distance
	if _target is CollisionObject3D:
		spring_arm.add_excluded_object((_target as CollisionObject3D).get_rid())
	snap()


## Place la caméra immédiatement sur la cible (sans lissage).
## Secoue la caméra (explosion, gros choc) : `amount` de 0 à 1, cumulé.
func shake(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


## La caméra de l'héroïne, secouée selon la distance à `at` (rien au-delà de `reach` m).
static func shake_near(tree: SceneTree, at: Vector3, amount: float, reach: float) -> void:
	var p := tree.get_first_node_in_group(&"player") as Node3D
	if p == null:
		return
	var rig := p.get_node_or_null(^"CameraRig") as CameraRig
	if rig == null:
		return
	var d := p.global_position.distance_to(at)
	if d < reach:
		rig.shake(amount * (1.0 - d / reach))


func _apply_shake(delta: float) -> void:
	if trauma <= 0.0:
		if camera.h_offset != 0.0 or camera.v_offset != 0.0:
			camera.h_offset = 0.0
			camera.v_offset = 0.0
			camera.rotation.z = 0.0
		return
	_shake_time += delta
	var k := trauma * trauma
	camera.h_offset = sin(_shake_time * 37.0) * cos(_shake_time * 23.0) * SHAKE_OFFSET * k
	camera.v_offset = sin(_shake_time * 41.0 + 1.3) * SHAKE_OFFSET * k
	camera.rotation.z = sin(_shake_time * 29.0 + 2.1) * SHAKE_ROLL * k
	trauma = maxf(trauma - SHAKE_DECAY * delta, 0.0)


func snap() -> void:
	if _target:
		global_position = _target.global_position + Vector3.UP * _current_height()
	rotation = Vector3(pitch, yaw, 0.0)


## Dans un intérieur (Interiors) : la caméra ne voit pas plus loin que
## INDOOR_FAR, rien de l'île (500 m au-dessus) n'est dessiné.
func set_indoors(on: bool) -> void:
	_indoors = on
	_apply_far()
	if not _vehicle_mode:
		spring_arm.spring_length = minf(distance, INDOOR_DISTANCE) if on else distance


func _apply_far() -> void:
	if _ground_far <= 0.0:
		return
	if _indoors:
		camera.far = INDOOR_FAR
	else:
		camera.far = HELI_FAR if _heli_mode else _ground_far


## Change la cible suivie (le joueur à pied ou un véhicule).
func set_target(node: Node3D, vehicle_mode: bool) -> void:
	_target = node
	_vehicle_mode = vehicle_mode
	_heli_mode = vehicle_mode and node is Aircraft
	look_down = false
	var plane := node is Airplane
	_air_distance = plane_distance if plane else heli_distance
	_air_height = plane_height if plane else heli_height
	_air_pitch = plane_pitch_deg if plane else heli_pitch_deg
	_apply_far()
	spring_arm.clear_excluded_objects()
	if node is CollisionObject3D:
		spring_arm.add_excluded_object((node as CollisionObject3D).get_rid())
	spring_arm.spring_length = distance
	if vehicle_mode:
		spring_arm.spring_length = _air_distance if _heli_mode else vehicle_distance
	_idle_time = recenter_delay


func _current_height() -> float:
	if _heli_mode:
		return _air_height
	return vehicle_height if _vehicle_mode else height


## Orientation horizontale de la caméra : sert à convertir le joystick en direction.
func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, yaw)


func _process(delta: float) -> void:
	var sensitivity := drag_sensitivity * Settings.camera_sensitivity
	var drag := InputRouter.consume_look_delta()
	var stick := InputRouter.get_look_stick()
	if drag.length_squared() > 0.0 or stick.length_squared() > 0.0:
		_idle_time = 0.0
		_stunt_left = 0.0
	else:
		_idle_time += delta
	yaw -= drag.x * sensitivity + stick.x * stick_speed * delta
	pitch -= drag.y * sensitivity + stick.y * stick_speed * delta

	var vehicle := _target as Vehicle
	if _vehicle_mode and vehicle:
		_follow_vehicle(vehicle, delta)

	pitch = clampf(pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	yaw = wrapf(yaw, -PI, PI)

	if _target:
		var goal := _target.get_global_transform_interpolated().origin + Vector3.UP * _current_height()
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_sharpness * delta))
	rotation = Vector3(_pitch_above_water(), yaw, 0.0)
	_apply_shake(delta)
	if not _vehicle_mode:
		camera.fov = lerpf(camera.fov, base_fov, 1.0 - exp(-2.0 * delta))


## Jamais sous l'eau (J7) : au-dessus de la mer, le pivot reste hors de l'eau
## et la caméra ne descend pas sous la surface (on baisse seulement l'angle
## affiché : celui choisi par le joueur revient à la sortie de l'eau).
func _pitch_above_water() -> float:
	if not Sea.active() or _indoors:
		return pitch
	var pivot := global_position
	var pivot_min := Sea.height_at(pivot.x, pivot.z) + 0.35
	if pivot.y < pivot_min and Sea.floor_at(pivot.x, pivot.z) < pivot_min:
		pivot.y = pivot_min
		global_position = pivot
	var arm := spring_arm.spring_length
	var cam := pivot + Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3(0.0, 0.0, arm)
	var surface := Sea.height_at(cam.x, cam.z)
	if Sea.floor_at(cam.x, cam.z) > surface + 0.5:
		return pitch
	var highest := asin(clampf((pivot.y - surface - 0.45) / arm, -1.0, 1.0))
	return maxf(minf(pitch, highest), deg_to_rad(min_pitch_deg))


## Caméra de saut : vue de côté pendant `seconds` (prolongée si on la redemande).
func stunt_cam(seconds: float) -> void:
	if _stunt_left <= 0.0:
		_stunt_side = 1.0 if randf() < 0.5 else -1.0
	_stunt_left = maxf(_stunt_left, seconds)


func stunt_cam_active() -> bool:
	return _stunt_left > 0.0


## Élargit le champ de vision de `degrees` pendant `seconds` (nitro) ; il y
## entre et en sort en douceur.
func fov_kick(degrees: float, seconds: float) -> void:
	_fov_kick = degrees
	_fov_kick_left = maxf(_fov_kick_left, seconds)


## Degrés à ajouter au champ de vision en ce moment (0 : pas d'élargissement).
func fov_kick_now() -> float:
	return _fov_kick if _fov_kick_left > 0.0 else 0.0


func _follow_vehicle(vehicle: Vehicle, delta: float) -> void:
	var kick := fov_kick_now()
	_fov_kick_left = maxf(_fov_kick_left - delta, 0.0)
	if _stunt_left > 0.0 and not _heli_mode:
		_stunt_left -= delta
		var ahead := -vehicle.global_basis.z
		var side := atan2(-ahead.x, -ahead.z) + _stunt_side * STUNT_SIDE
		var k := 1.0 - exp(-STUNT_SHARPNESS * delta)
		yaw = lerp_angle(yaw, side, k)
		pitch = lerpf(pitch, STUNT_PITCH, k)
		if _stunt_left <= 0.0:
			# Elle revient derrière le véhicule en douceur.
			_idle_time = recenter_delay + 0.01
		return
	# Passagère (Acte 4, 4/6) : sans geste, elle regarde ce qui la menace.
	var rider := get_parent() as Player
	if rider and rider.is_passenger() and _idle_time > recenter_delay:
		var foe := rider.combat.target()
		if foe and bool(foe.call(&"is_threat")):
			var to := foe.global_position - vehicle.global_position
			var k := 1.0 - exp(-4.0 * delta)
			yaw = lerp_angle(yaw, atan2(-to.x, -to.z), k)
			pitch = lerpf(pitch, deg_to_rad(vehicle_pitch_deg), k)
			camera.fov = lerpf(camera.fov, base_fov, 1.0 - exp(-2.0 * delta))
			return
	# Sans geste du joueur, la caméra revient derrière le véhicule (derrière
	# l'hélicoptère dès qu'il tourne : il se tourne là où on pousse).
	var moving := absf(vehicle.speed) > 2.0
	if _heli_mode:
		moving = moving or absf(vehicle.angular_velocity.y) > 0.15
	if _idle_time > recenter_delay and moving:
		var forward := -vehicle.global_basis.z
		var heading := atan2(-forward.x, -forward.z) + vehicle.look_lead()
		var sharpness := 3.0
		if vehicle.assisted:
			# Plus vive en roulant vite : on voit la sortie du virage.
			sharpness = lerpf(3.0, 5.0, clampf(absf(vehicle.speed) / 25.0, 0.0, 1.0))
		var t := 1.0 - exp(-sharpness * delta)
		yaw = lerp_angle(yaw, heading, t)
		pitch = lerpf(pitch, deg_to_rad(_air_pitch if _heli_mode else vehicle_pitch_deg), t)
	if _heli_mode and look_down and _idle_time > 0.4:
		pitch = lerpf(pitch, deg_to_rad(WINCH_PITCH), 1.0 - exp(-4.5 * delta))
	var speed_ratio := clampf(absf(vehicle.speed) / 50.0, 0.0, 1.0)
	if vehicle.assisted:
		# La voiture s'éloigne un peu avec la vitesse.
		spring_arm.spring_length = lerpf(spring_arm.spring_length, vehicle_distance + FAST_DISTANCE * speed_ratio,
				1.0 - exp(-2.0 * delta))
	camera.fov = lerpf(camera.fov, base_fov + speed_fov * speed_ratio + kick, 1.0 - exp((-5.0 if kick > 0.0 else -2.0) * delta))
