class_name Seaplane
extends Airplane
## L'hydravion : un avion sur flotteurs. Chaque flotteur porte comme une roue
## (Airplane._update_gear), sur la houle (Sea.height_at) ou sur le sol dur : il
## décolle et se pose sur l'eau comme sur la piste. Sur l'eau il glisse (peu
## d'adhérence de côté), traîne tant qu'il ne déjauge pas, et gaz coupés il
## s'arrête doucement. Sans pilote et presque arrêté, il mouille là où il est
## (`moor` : figé, posé sur la houle, comme un Boat). Retourné ou en épave, il
## coule comme une voiture.

## Adhérence de côté sur l'eau (part de celle des roues).
const WATER_GRIP := 0.35
## Les flotteurs s'enfoncent d'autant avant de porter (m), et au mouillage.
const DRAFT := 0.24
const MOORED_DRAFT := 0.32
## Traînée de l'eau (1/s), pleine à l'arrêt, presque nulle une fois déjaugé
## (part de la vitesse de décrochage).
const HULL_DRAG := 0.28
const PLANING_AT := 0.6
## Freins gaz coupés, sur l'eau : la traînée en plus (1/s).
const IDLE_DRAG := 0.25
const MOOR_SPEED := 0.8
const MOOR_DELAY := 1.5

## Au mouillage : figé, il suit la houle.
var moored := false
## Flotteurs dans l'eau.
var afloat := 0

var _mooring := Vector3.ZERO
var _mooring_yaw := 0.0
var _still_time := 0.0
var _spray: CPUParticles3D


static func create_seaplane(plane_data: VehicleData) -> Seaplane:
	var p := Seaplane.new()
	p.data = plane_data
	p.name = plane_data.display_name.validate_node_name()
	return p


func _ready() -> void:
	super._ready()
	_spray = VehicleModel.build_wheel_particles()
	_spray.name = "Embruns"
	_spray.amount = 24
	ParticleBuffer.blank(_spray)
	_spray.lifetime = 0.9
	_spray.color = Color(0.95, 0.97, 1.0)
	_spray.gravity = Vector3(0, -3.0, 0)
	_spray.initial_velocity_min = 1.0
	_spray.initial_velocity_max = 3.5
	_spray.position = Vector3(0.0, 0.2, 0.8)
	add_child(_spray)


func set_driver(new_driver: Node) -> void:
	if new_driver and moored:
		_cast_off()
	super.set_driver(new_driver)
	_still_time = 0.0


func _physics_process(delta: float) -> void:
	if moored:
		_bob()
		return
	super._physics_process(delta)
	if on_rails:
		return
	if afloat > 0:
		_drag_in_water()
		_update_mooring(delta)
	_spray.emitting = afloat > 0 and speed > 5.0


## Sur l'eau si elle est là et plus haute que le sol, sinon sur le dur.
func _ground_under(xform: Transform3D, foot: Vector3) -> Dictionary:
	var at := xform * foot
	if _in_water(at) and not _sinking(xform):
		var depth := Sea.height_at(at.x, at.z) - DRAFT - at.y
		if depth > 0.0:
			afloat += 1
			return {"point": at, "normal": Vector3.UP, "depth": minf(depth, GEAR_TRAVEL), "grip": WATER_GRIP}
		return {}
	return super._ground_under(xform, foot)


func _update_gear(xform: Transform3D) -> void:
	afloat = 0
	super._update_gear(xform)


static func _in_water(at: Vector3) -> bool:
	return Sea.active() and Sea.floor_at(at.x, at.z) < Sea.height_at(at.x, at.z) - 0.2


func _sinking(xform: Transform3D) -> bool:
	return is_wrecked() or xform.basis.y.y < 0.35


## Les flotteurs le portent : il ne coule que retourné ou en épave.
func _update_water(delta: float, xform: Transform3D) -> void:
	if _sinking(xform):
		super._update_water(delta, xform)
	else:
		submerged = 0.0


func _drag_in_water() -> void:
	var planing := clampf(speed / (data.stall_speed_kmh / 3.6 * PLANING_AT), 0.0, 1.0)
	var drag := HULL_DRAG * (1.0 - 0.85 * planing)
	if _braking():
		drag += IDLE_DRAG
	var share := float(afloat) / _wheels.size()
	var v := linear_velocity
	apply_central_force(-Vector3(v.x, 0.0, v.z) * mass * drag * share)


func _update_mooring(delta: float) -> void:
	if driver != null or speed > MOOR_SPEED or is_wrecked() or afloat < _wheels.size() - 1:
		_still_time = 0.0
		return
	_still_time += delta
	if _still_time >= MOOR_DELAY:
		moor()


func moor() -> void:
	var forward := -global_basis.z
	_mooring_yaw = atan2(-forward.x, -forward.z)
	_mooring = global_position
	moored = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	speed = 0.0
	rpm = 0.0
	landed = true
	_spray.emitting = false
	_bob()


func _cast_off() -> void:
	moored = false
	freeze = false
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	forget_impacts()


## Au mouillage, posé sur la houle ; loin de la caméra, il ne bouge pas.
func _bob() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(_mooring) > 200.0 * 200.0:
		return
	var turn := Basis(Vector3.UP, _mooring_yaw)
	var points: Array[Vector3] = []
	for wheel: Array in _wheels:
		var p := _mooring + turn * Vector3(wheel[0], 0.0, wheel[1])
		p.y = Sea.height_at(p.x, p.z)
		points.append(p)
	# Quatre appuis : arrière gauche, arrière droit, avant gauche, avant droit.
	var back := (points[0] - points[2] + points[1] - points[3]).normalized()
	var right := (points[1] - points[0] + points[3] - points[2]).normalized()
	var up := back.cross(right).normalized()
	var middle := (points[0] + points[1] + points[2] + points[3]) * 0.25
	var basis := Basis(up.cross(back), up, back).orthonormalized()
	var center: float = (float(_wheels[0][1]) + float(_wheels[2][1])) * 0.5
	var at := middle - basis * Vector3(0.0, MOORED_DRAFT, center)
	global_transform = Transform3D(basis, at)
