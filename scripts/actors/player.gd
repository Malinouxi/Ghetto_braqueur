class_name Player
extends CharacterBody3D
## Personnage joueur à la troisième personne : course, sprint, saut, et
## conduite des véhicules (on monte dans n'importe lequel : c'est du vol).
##
## Le saut pardonne : on peut sauter un court instant après avoir quitté le sol
## (« coyote time ») et un appui juste avant l'atterrissage est mémorisé.

## Distance maximale à la carrosserie pour monter dans un véhicule.
const ENTER_DISTANCE := 1.6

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
## Véhicule conduit, ou null à pied.
var vehicle: Vehicle = null

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _coyote := 0.0
var _jump_buffer := 0.0
var _nearby_vehicle: Vehicle = null
var _hint := ""

@onready var model: Node3D = $Model
## Marisol, animée par le shader des personnages.
var visual: CharacterVisual
@onready var camera_rig: CameraRig = $CameraRig
@onready var _collision: CollisionShape3D = $Collision


func _ready() -> void:
	add_to_group(&"player")
	visual = CharacterVisual.new()
	visual.name = "Marisol"
	model.add_child(visual)
	visual.setup(CharacterLook.marisol(), CharacterModel.PLAYER_ROW)
	spawn_transform = global_transform
	EventBus.respawn_requested.connect(respawn)
	EventBus.player_spawned.emit(self)


func _physics_process(delta: float) -> void:
	if vehicle:
		_drive()
		return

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
	_animate(delta, on_floor)

	if global_position.y < fall_limit:
		respawn()

	_update_nearby_vehicle()
	if _nearby_vehicle and Input.is_action_just_pressed(&"interact"):
		enter_vehicle(_nearby_vehicle)


func respawn() -> void:
	if vehicle:
		exit_vehicle()
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	camera_rig.snap()
	EventBus.player_spawned.emit(self)


# --- Véhicules -----------------------------------------------------------------

func enter_vehicle(target: Vehicle) -> void:
	# Quelqu'un au volant : on le sort (sans ménagement).
	var npc := target.driver as TrafficCar
	if npc:
		npc.carjacked(self)
	vehicle = target
	target.set_driver(self)
	model.visible = false
	# Marisol au volant, visible à travers les vitres.
	visual.reparent(target, false)
	visual.position = TrafficCar.seat_position(target.data, visual.look.height)
	visual.rotation = Vector3.ZERO
	visual.set_pose(CharacterVisual.Pose.DRIVE, true)
	_collision.set_deferred(&"disabled", true)
	velocity = Vector3.ZERO
	camera_rig.set_target(target, true)
	InputRouter.calibrate_tilt()
	_set_hint("")
	EventBus.vehicle_entered.emit(target)


func exit_vehicle() -> void:
	var target := vehicle
	vehicle = null
	target.set_driver(null)
	visual.reparent(model, false)
	visual.position = Vector3.ZERO
	visual.rotation = Vector3.ZERO
	visual.set_pose(CharacterVisual.Pose.NONE, true)
	global_position = _find_exit_position(target)
	reset_physics_interpolation()
	model.visible = true
	model.rotation.y = target.global_rotation.y
	_collision.set_deferred(&"disabled", false)
	velocity = Vector3.ZERO
	camera_rig.set_target(self, false)
	EventBus.vehicle_exited.emit(target)


func _drive() -> void:
	vehicle.input_throttle = InputRouter.get_throttle()
	vehicle.input_brake = InputRouter.get_brake()
	vehicle.input_steer = InputRouter.get_steer()
	vehicle.input_handbrake = InputRouter.is_handbrake()
	global_position = vehicle.global_position
	if Input.is_action_just_pressed(&"interact"):
		exit_vehicle()


## Côté conducteur d'abord, puis passager, arrière, avant, et le toit en dernier recours.
func _find_exit_position(target: Vehicle) -> Vector3:
	var data := target.data
	var side := data.body_size.x * 0.5 + 0.7
	var ends := data.body_size.z * 0.5 + 0.8
	var candidates: Array[Vector3] = [
		Vector3(-side, 0, -0.3), Vector3(side, 0, -0.3),
		Vector3(0, 0, ends), Vector3(0, 0, -ends),
	]
	var space := get_world_3d().direct_space_state
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = _collision.shape
	shape.collision_mask = collision_mask
	shape.exclude = [get_rid()]
	for offset in candidates:
		var point := target.global_transform * offset
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				point + Vector3.UP * 2.0, point + Vector3.DOWN * 3.0, 1))
		if not ground.is_empty():
			point = ground["position"]
		shape.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.95)
		if space.intersect_shape(shape, 1).is_empty():
			return point + Vector3.UP * 0.05
	return target.global_position + Vector3.UP * (data.ground_clearance + data.body_size.y + data.cabin_size.y + 0.5)


func _update_nearby_vehicle() -> void:
	var best: Vehicle = null
	var best_distance := ENTER_DISTANCE
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or not _can_take(v):
			continue
		# Distance à la boîte de la carrosserie, dans le repère du véhicule.
		var local := v.global_transform.affine_inverse() * global_position
		var half := v.data.body_size * 0.5
		var closest := Vector3(clampf(local.x, -half.x, half.x), local.y, clampf(local.z, -half.z, half.z))
		var distance := Vector2(local.x - closest.x, local.z - closest.z).length()
		if distance < best_distance:
			best_distance = distance
			best = v
	_nearby_vehicle = best
	if best == null:
		_set_hint("")
	elif best.driver is TrafficCar:
		_set_hint("Braquer : %s" % best.data.display_name)
	else:
		_set_hint("Voler : %s" % best.data.display_name)


## Libre, ou avec un conducteur qu'on peut sortir (voiture presque arrêtée).
func _can_take(v: Vehicle) -> bool:
	if v.driver == null:
		return true
	var npc := v.driver as TrafficCar
	return npc != null and npc.can_be_carjacked()


func _set_hint(text: String) -> void:
	if text != _hint:
		_hint = text
		EventBus.interaction_hint_changed.emit(text)


func _animate(delta: float, on_floor: bool) -> void:
	var airborne := not on_floor and absf(velocity.y) > 1.5
	visual.set_pose(CharacterVisual.Pose.JUMP if airborne else CharacterVisual.Pose.NONE, false, airborne)
	visual.blend_speed = 7.0
	visual.animate(delta, Vector2(velocity.x, velocity.z).length())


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
