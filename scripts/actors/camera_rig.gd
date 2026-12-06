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

var yaw := 0.0
var pitch := deg_to_rad(-15.0)

var _target: Node3D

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
		global_position = _target.global_position + Vector3.UP * height
	rotation = Vector3(pitch, yaw, 0.0)


## Orientation horizontale de la caméra : sert à convertir le joystick en direction.
func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, yaw)


func _process(delta: float) -> void:
	var sensitivity := drag_sensitivity * Settings.camera_sensitivity
	var drag := InputRouter.consume_look_delta()
	var stick := InputRouter.get_look_stick()
	yaw -= drag.x * sensitivity + stick.x * stick_speed * delta
	pitch -= drag.y * sensitivity + stick.y * stick_speed * delta
	pitch = clampf(pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	yaw = wrapf(yaw, -PI, PI)
	rotation = Vector3(pitch, yaw, 0.0)

	if _target:
		var goal := _target.get_global_transform_interpolated().origin + Vector3.UP * height
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_sharpness * delta))
