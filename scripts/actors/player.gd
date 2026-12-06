class_name Player
extends CharacterBody3D
## Personnage joueur à la troisième personne : course, sprint, saut.
##
## Le saut pardonne : on peut sauter un court instant après avoir quitté le sol
## (« coyote time ») et un appui juste avant l'atterrissage est mémorisé.

@export var run_speed := 5.5
@export var sprint_speed := 8.5
@export var ground_acceleration := 35.0
@export var ground_deceleration := 45.0
@export var air_acceleration := 8.0
@export var jump_velocity := 6.2
## Part de la vitesse verticale gardée si on lâche le saut tôt (petit saut).
@export var jump_cut := 0.5
@export var turn_sharpness := 14.0
@export var coyote_time := 0.12
@export var jump_buffer_time := 0.15
## Force avec laquelle on pousse les objets dynamiques (caisses...).
@export var push_force := 2.5
## En dessous de cette altitude, on réapparaît.
@export var fall_limit := -40.0

var spawn_transform: Transform3D

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _coyote := 0.0
var _jump_buffer := 0.0

@onready var model: Node3D = $Model
@onready var camera_rig: CameraRig = $CameraRig


func _ready() -> void:
	spawn_transform = global_transform
	EventBus.respawn_requested.connect(respawn)
	EventBus.player_spawned.emit(self)


func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()
	_coyote = coyote_time if on_floor else maxf(_coyote - delta, 0.0)
	if Input.is_action_just_pressed(&"jump"):
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	if not on_floor:
		velocity.y -= _gravity * delta
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
	elif Input.is_action_just_released(&"jump") and velocity.y > 0.0:
		velocity.y *= jump_cut

	var input := InputRouter.get_move_vector()
	var max_speed := sprint_speed if Input.is_action_pressed(&"sprint") else run_speed
	var target := camera_rig.get_yaw_basis() * Vector3(input.x, 0.0, input.y) * max_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var accel := air_acceleration
	if on_floor:
		accel = ground_acceleration if target.length_squared() > 0.01 else ground_deceleration
	horizontal = horizontal.move_toward(target, accel * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()
	_push_bodies()
	_turn_model(delta)

	if global_position.y < fall_limit:
		respawn()


func respawn() -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	camera_rig.snap()
	EventBus.player_spawned.emit(self)


func _turn_model(delta: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length_squared() < 0.05:
		return
	# Le « devant » du modèle est l'axe -Z.
	var angle := atan2(-flat.x, -flat.z)
	model.rotation.y = lerp_angle(model.rotation.y, angle, 1.0 - exp(-turn_sharpness * delta))


func _push_bodies() -> void:
	var speed_factor := Vector2(velocity.x, velocity.z).length() / run_speed
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var body := collision.get_collider() as RigidBody3D
		if body == null:
			continue
		var push := -collision.get_normal()
		push.y = 0.0
		if push.length_squared() < 0.001:
			continue
		body.apply_impulse(push.normalized() * push_force * speed_factor,
				collision.get_position() - body.global_position)
