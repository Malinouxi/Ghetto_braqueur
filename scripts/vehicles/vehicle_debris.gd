class_name VehicleDebris
extends RigidBody3D
## Pièce arrachée d'une voiture (J9) : pare-chocs qui tombe au choc et rebondit
## sur la route. Au plus MAX à la fois sur l'île (la plus ancienne disparaît),
## chacune s'en va au bout de LIFE s.

const MAX := 10
const LIFE := 40.0

## Pièces sur l'île (non typé : une pièce libérée y reste jusqu'au tri).
static var _alive: Array = []
var _age := 0.0


## Fait tomber une pièce `size` (couleur `color`) de `car`, en `local` (repère
## de la voiture).
static func drop(car: Vehicle, local: Vector3, size: Vector3, color: Color) -> VehicleDebris:
	var parent := car.get_parent()
	if parent == null:
		return null
	_prune()
	while _alive.size() >= MAX:
		(_alive.pop_front() as Node).queue_free()
	var piece := VehicleDebris.new()
	piece.name = "Debris"
	piece.mass = 12.0
	piece.collision_layer = 0
	piece.collision_mask = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	piece.add_child(shape)
	var mesh := MeshInstance3D.new()
	var kit := MeshKit.new()
	kit.add_box(size, Transform3D.IDENTITY, color)
	# Un bout de chrome au milieu.
	kit.add_box(Vector3(size.x * 0.6, size.y * 0.25, size.z * 1.05), Transform3D.IDENTITY, Color(0.75, 0.75, 0.78))
	mesh.mesh = kit.commit(MeshKit.vehicle_material(0.55))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 120.0
	piece.add_child(mesh)
	parent.add_child(piece)
	piece.global_transform = car.global_transform * Transform3D(Basis.IDENTITY, local)
	var v := car.linear_velocity if not car.on_rails else Vector3.ZERO
	piece.linear_velocity = v * 0.6 + Vector3(randf_range(-1, 1), 2.0, randf_range(-1, 1))
	piece.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-2, 2), randf_range(-4, 4))
	_alive.append(piece)
	return piece


static func count() -> int:
	_prune()
	return _alive.size()


static func _prune() -> void:
	var kept: Array = []
	for d: Variant in _alive:
		if is_instance_valid(d):
			kept.append(d)
	_alive = kept


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
