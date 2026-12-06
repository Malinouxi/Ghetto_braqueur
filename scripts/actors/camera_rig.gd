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
@export var base_fov := 70.0
## FOV ajouté à pleine vitesse (sensation de vitesse).
@export var speed_fov := 14.0

var yaw := 0.0
var pitch := deg_to_rad(-15.0)

var _target: Node3D
var _vehicle_mode := false
var _idle_time := 0.0

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	top_level = true
	# La caméra est déplacée dans _process : pas d'interpolation physique en plus.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_target = get_node_or_null(target_path) as Node3D
	spring_arm.spring_length = distance
	if _target is CollisionObject3D:
		spring_arm.add_excluded_object((_target as CollisionObject3D).get_rid())
	snap()


## Place la caméra immédiatement sur la cible (sans lissage).
func snap() -> void:
	if _target:
		global_position = _target.global_position + Vector3.UP * _current_height()
	rotation = Vector3(pitch, yaw, 0.0)


## Change la cible suivie (le joueur à pied ou un véhicule).
func set_target(node: Node3D, vehicle_mode: bool) -> void:
	_target = node
	_vehicle_mode = vehicle_mode
	spring_arm.clear_excluded_objects()
	if node is CollisionObject3D:
		spring_arm.add_excluded_object((node as CollisionObject3D).get_rid())
	spring_arm.spring_length = vehicle_distance if vehicle_mode else distance
	_idle_time = recenter_delay


func _current_height() -> float:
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
	else:
		_idle_time += delta
	yaw -= drag.x * sensitivity + stick.x * stick_speed * delta
	pitch -= drag.y * sensitivity + stick.y * stick_speed * delta

	var vehicle := _target as Vehicle
	if _vehicle_mode and vehicle:
		_follow_vehicle(vehicle, delta)

	pitch = clampf(pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	yaw = wrapf(yaw, -PI, PI)
	rotation = Vector3(pitch, yaw, 0.0)

	if _target:
		var goal := _target.get_global_transform_interpolated().origin + Vector3.UP * _current_height()
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_sharpness * delta))
	if not _vehicle_mode:
		camera.fov = lerpf(camera.fov, base_fov, 1.0 - exp(-2.0 * delta))


func _follow_vehicle(vehicle: Vehicle, delta: float) -> void:
	# Sans geste du joueur, la caméra revient derrière le véhicule.
	if _idle_time > recenter_delay and absf(vehicle.speed) > 2.0:
		var forward := -vehicle.global_basis.z
		var heading := atan2(-forward.x, -forward.z)
		var t := 1.0 - exp(-3.0 * delta)
		yaw = lerp_angle(yaw, heading, t)
		pitch = lerpf(pitch, deg_to_rad(vehicle_pitch_deg), t)
	var speed_ratio := clampf(absf(vehicle.speed) / 50.0, 0.0, 1.0)
	camera.fov = lerpf(camera.fov, base_fov + speed_fov * speed_ratio, 1.0 - exp(-2.0 * delta))
