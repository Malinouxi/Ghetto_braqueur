class_name TowHitch
extends Node
## Attelage de la dépanneuse : le bras de levage soulève un bout d'une voiture
## (ses roues dans les berceaux), l'autre bout roule sur ses roues.
##
## En physique (l'héroïne au volant, ou après un choc) : une vraie articulation
## (Generic6DOFJoint3D) relie les deux carrosseries ; la voiture suit, tangue
## et se met en travers dans les virages serrés (débattement limité).
## Sur rails (circulation) : la voiture suit comme une remorque, sans physique,
## et passe en physique avec la dépanneuse au premier choc.

## Distance maximale (m) entre la traverse et le bout de la voiture à accrocher.
const REACH := 2.6
## La voiture doit être à peu près dans l'axe (cosinus de l'écart maximal).
const ALIGN := 0.6
## Plus vite que ça (m/s), on n'accroche pas.
const MAX_SPEED := 2.5
## Le pare-chocs de la voiture s'arrête à cette distance derrière la traverse.
const GAP := 0.15
## Débattement de la voiture remorquée (rad) : lacet, tangage, roulis.
const YAW_LIMIT := 0.7
const PITCH_LIMIT := 0.3
const ROLL_LIMIT := 0.1
## Sur rails : écart de lacet maximal avec la dépanneuse.
const RAIL_YAW := 0.6

var truck: Vehicle
## La voiture accrochée (null si aucune).
var towed: Vehicle
## Bout soulevé : -1 l'avant (la voiture regarde la dépanneuse), +1 l'arrière.
var end := -1

var _joint: Generic6DOFJoint3D
## Voiture créée avec la dépanneuse (circulation) : partira avec elle.
var _owns := false
## Voitures créées avec elle puis lâchées : parties avec elle aussi.
var _released: Array[Vehicle] = []
## Sur rails : milieu de l'essieu resté au sol (suivi façon remorque).
var _trail := Vector3.ZERO
var _lift: Node3D


func _ready() -> void:
	truck = get_parent() as Vehicle
	_lift = truck.get_node_or_null(^"Modele/Levage") as Node3D


func _exit_tree() -> void:
	# La dépanneuse s'en va (retirée de la circulation) : ce qu'elle a amené
	# part avec elle ; une voiture du quartier est simplement lâchée.
	if is_instance_valid(towed):
		if _owns:
			towed.queue_free()
		else:
			_unhook()
	for car in _released:
		if is_instance_valid(car) and car.driver == null and car.towed_by == null:
			car.queue_free()
	_released.clear()
	towed = null


func _physics_process(_delta: float) -> void:
	if towed == null:
		return
	if not is_instance_valid(towed):
		towed = null
		_clear_joint()
		_set_raised(false)
		EventBus.tow_changed.emit(truck, false)
		return
	if towed.on_rails:
		return
	# Voiture retournée ou arrachée : elle se décroche.
	var anchor := towed.global_transform * anchor_point(towed.data, end)
	if towed.global_basis.y.dot(Vector3.UP) < 0.3 or anchor.distance_to(hitch_world()) > 1.5:
		release()


## Accroche ou lâche (bouton « Remorquer »). Renvoie vrai si quelque chose a changé.
func toggle() -> bool:
	if towed:
		release()
		return true
	var target := find_target()
	if target.is_empty():
		return false
	attach(target[0], target[1])
	return true


## La voiture à accrocher : [Vehicle, bout] ou [] s'il n'y en a pas.
func find_target() -> Array:
	if towed or absf(truck.speed) > MAX_SPEED:
		return []
	var hitch := truck.global_transform * VehicleModel.tow_lift_rest(truck.data)
	var back := truck.global_basis.z
	back.y = 0.0
	back = back.normalized()
	var best: Array = []
	var best_distance := REACH
	for node in truck.get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if not can_tow(v):
			continue
		var hl := v.data.body_size.z * 0.5
		for e: int in [-1, 1]:
			var tip := v.global_transform * Vector3(0, 0, e * hl)
			var distance := Vector2(tip.x - hitch.x, tip.z - hitch.z).length()
			if distance >= best_distance:
				continue
			# Du bout vers le centre : la voiture s'étend derrière la dépanneuse.
			var along := v.global_basis.z * -e
			along.y = 0.0
			if along.normalized().dot(back) < ALIGN:
				continue
			best_distance = distance
			best = [v, e]
	return best


## Une voiture qu'on peut emmener : libre, posée sur ses roues, pas un camion.
func can_tow(v: Vehicle) -> bool:
	return v != null and v != truck and v.driver == null and v.towed_by == null and not v.on_rails \
			and v.tow == null and VehicleCatalog.is_car(v.data) and v.global_basis.y.dot(Vector3.UP) > 0.7 \
			and absf(v.global_position.y - truck.global_position.y) < 1.5


## Accroche `car` par son bout `which` (-1 avant, +1 arrière) : la voiture est
## posée dans les berceaux, le bras levé.
func attach(car: Vehicle, which := -1) -> void:
	if towed:
		release()
	towed = car
	end = which
	car.towed_by = truck
	car.input_handbrake = false
	car.input_brake = 0.0
	car.input_throttle = 0.0
	car.sleeping = false
	_set_raised(true)
	var pose := towed_pose(truck.global_transform, truck.data, car.data, end, _flat(truck.global_basis.z * -1.0))
	car.global_transform = pose
	car.reset_physics_interpolation()
	_trail = pose * Vector3(0, 0, -end * car.data.wheelbase * 0.5)
	if truck.on_rails:
		car.set_on_rails(true)
		follow_rails()
	else:
		car.linear_velocity = truck.linear_velocity
		car.angular_velocity = Vector3.ZERO
		_make_joint()
	EventBus.tow_changed.emit(truck, true)


## Circulation : la dépanneuse part avec une voiture déjà accrochée.
func carry(car: Vehicle) -> void:
	attach(car, -1)
	_owns = true


## Lâche la voiture (elle reste où elle est, frein à main serré).
func release() -> void:
	if towed == null:
		return
	var car := towed
	_unhook()
	if is_instance_valid(car) and _owns:
		_released.append(car)
	_owns = false
	EventBus.tow_changed.emit(truck, false)


func _unhook() -> void:
	_clear_joint()
	_set_raised(false)
	var car := towed
	towed = null
	if not is_instance_valid(car):
		return
	car.towed_by = null
	if car.on_rails:
		car.set_on_rails(false, truck.linear_velocity if not truck.on_rails else -truck.global_basis.z * truck.speed)
	car.input_handbrake = car.driver == null


## La dépanneuse passe sur rails ou en revient (choc, braquage).
func rails_changed(on: bool, velocity: Vector3) -> void:
	if not is_instance_valid(towed):
		return
	if on:
		_clear_joint()
		_trail = towed.global_transform * Vector3(0, 0, -end * towed.data.wheelbase * 0.5)
		towed.set_on_rails(true)
		follow_rails()
	elif towed.on_rails:
		towed.set_on_rails(false, velocity)
		_make_joint()


## Sur rails : la voiture suit comme une remorque (l'essieu au sol traîne
## derrière la traverse).
func follow_rails() -> void:
	if not is_instance_valid(towed) or not towed.on_rails:
		return
	var hitch := hitch_world()
	var reach := anchor_reach(towed.data, end)
	var heading := Vector3(hitch.x - _trail.x, 0.0, hitch.z - _trail.z)
	var forward := _flat(-truck.global_basis.z)
	if heading.length() > reach + 4.0 or heading.length() < 0.5:
		heading = forward
	heading = heading.normalized()
	# Pas plus de RAIL_YAW d'écart avec la dépanneuse.
	var angle := clampf(forward.signed_angle_to(heading, Vector3.UP), -RAIL_YAW, RAIL_YAW)
	heading = forward.rotated(Vector3.UP, angle)
	var pose := towed_pose(truck.global_transform, truck.data, towed.data, end, heading)
	_trail = pose * Vector3(0, 0, -end * towed.data.wheelbase * 0.5)
	towed.rail_move(pose, truck.speed, 0.0)


## Longueur ajoutée derrière la caisse de la dépanneuse (bras, voiture).
func extra_length() -> float:
	var extra := VehicleModel.TOW_ARM
	if is_instance_valid(towed):
		extra += GAP + towed.data.body_size.z
	return extra


## Point d'accroche (traverse levée), dans le monde.
func hitch_world() -> Vector3:
	return truck.global_transform * hitch_point(truck.data)


## Traverse levée, repère de la dépanneuse.
static func hitch_point(truck_data: VehicleData) -> Vector3:
	return VehicleModel.tow_lift_rest(truck_data) + Vector3(0, VehicleModel.TOW_RAISE, 0)


## Point de la voiture tenu par la traverse (bas du pare-chocs `which`), dans
## son repère.
static func anchor_point(car: VehicleData, which: int) -> Vector3:
	return Vector3(0, car.ground_clearance, which * (car.body_size.z * 0.5 + GAP))


## Distance (à plat) du point tenu à l'essieu resté au sol.
static func anchor_reach(car: VehicleData, which: int) -> float:
	return absf(anchor_point(car, which).z) + car.wheelbase * 0.5


## Pose de la voiture remorquée : son bout `which` à la traverse, l'autre
## essieu au sol, dans la direction `heading` (de l'essieu vers la traverse).
static func towed_pose(truck_xform: Transform3D, truck_data: VehicleData, car: VehicleData, which: int, heading: Vector3) -> Transform3D:
	var hitch := truck_xform * hitch_point(truck_data)
	var a := anchor_point(car, which)
	# Hauteur de la traverse au-dessus du sol de la dépanneuse, et du point tenu
	# au-dessus du sol de la voiture au repos : la différence soulève ce bout.
	var lift_height := hitch_point(truck_data).y - VehicleModel.rest_ground(truck_data)
	var rise := lift_height - (a.y - VehicleModel.rest_ground(car))
	var pitch := asin(clampf(rise / anchor_reach(car, which), -0.5, 0.5))
	# Le bout soulevé regarde la dépanneuse : -Z de la voiture (avant) ou +Z.
	var yaw := atan2(-heading.x, -heading.z) if which < 0 else atan2(heading.x, heading.z)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -which * pitch)
	return Transform3D(basis, hitch - basis * a)


func _make_joint() -> void:
	_clear_joint()
	var joint := Generic6DOFJoint3D.new()
	joint.name = "Accroche"
	truck.add_child(joint)
	joint.global_transform = Transform3D(truck.global_basis, hitch_world())
	# Translations bloquées (réglage par défaut), rotations limitées.
	joint.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	joint.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -PITCH_LIMIT)
	joint.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, PITCH_LIMIT)
	joint.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	joint.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -YAW_LIMIT)
	joint.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, YAW_LIMIT)
	joint.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	joint.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -ROLL_LIMIT)
	joint.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, ROLL_LIMIT)
	joint.node_a = joint.get_path_to(truck)
	joint.node_b = joint.get_path_to(towed)
	_joint = joint


func _clear_joint() -> void:
	if _joint and is_instance_valid(_joint):
		# Vider les nœuds défait l'articulation tout de suite (pas à la fin de l'image).
		_joint.node_a = NodePath()
		_joint.node_b = NodePath()
		_joint.queue_free()
	_joint = null


func _set_raised(raised: bool) -> void:
	if _lift:
		_lift.position = VehicleModel.tow_lift_rest(truck.data) + Vector3(0, VehicleModel.TOW_RAISE if raised else 0.0, 0)


static func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.FORWARD
