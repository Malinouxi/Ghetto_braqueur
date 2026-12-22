class_name FallingPalm
extends Node3D
## Un palmier qui tombe pour de bon (jalon « Rues vivantes ») : le tronc casse
## au pied et bascule, de plus en plus vite, dans le sens du choc. Il écrase ce
## qui est dessous (passants, police, héroïne à pied, voitures), lâche ses noix
## de coco et reste couché, sur le sol ou contre un mur, jusqu'à ce que
## Breakables le replante, loin de l'héroïne.

const GRAVITY := 1.5
## Dégâts : personnes sous le tronc, héroïne, voitures (fraction).
const PERSON_DAMAGE := 150.0
const PLAYER_DAMAGE := 55.0
const VEHICLE_DAMAGE := 0.3
## Demi-largeur de ce que le tronc écrase (m).
const CRUSH := 0.8
const COCONUTS := 4
const COCONUT_TIME := 25.0
const LINES := ["Un palmier sur la tête. Le paradis, c'est dangereux.", "Écrasée par le décor.", "Morte à l'ombre d'un cocotier."]

var species := 0
var direction := Vector3.FORWARD
## Le véhicule qui l'a renversé : il ne le reçoit pas sur le toit.
var by: Node3D
var offender: Node3D
var ground := Callable()
var landed := false
var angle := 0.0

var _speed := 0.0
var _mesh: MeshInstance3D
var _planted := Basis.IDENTITY
var _axis := Vector3.RIGHT
var _nuts: Array[RigidBody3D] = []
var _age := 0.0


## `planted` : où il poussait ; `push` : vitesse de ce qui l'a cassé.
func setup(kind: int, planted: Transform3D, push: Vector3) -> void:
	species = kind
	position = planted.origin
	_planted = planted.basis
	var flat := Vector3(push.x, 0.0, push.z)
	direction = flat.normalized() if flat.length_squared() > 0.01 else Vector3.FORWARD
	_axis = Vector3.UP.cross(direction).normalized()
	_speed = clampf(0.15 + flat.length() * 0.02, 0.2, 0.7)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = Palms.mesh(kind)
	_mesh.basis = _planted
	_mesh.visibility_range_end = 320.0
	add_child(_mesh)
	var stump := MeshInstance3D.new()
	stump.mesh = Palms.stump_mesh()
	stump.scale = Vector3.ONE * planted.basis.get_scale().y
	stump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stump.visibility_range_end = 140.0
	add_child(stump)


## Point du tronc (courbe comprise) à la fraction `t` de sa hauteur, à
## l'inclinaison actuelle.
func along(t: float) -> Vector3:
	return _mesh.global_position + _mesh.basis * Palms.along(species, t)


func _physics_process(delta: float) -> void:
	if landed:
		_age += delta
		if _age > COCONUT_TIME:
			for nut in _nuts:
				nut.queue_free()
			_nuts.clear()
			set_physics_process(false)
		return
	_speed += GRAVITY * maxf(sin(angle), 0.12) * delta
	angle += _speed * delta
	_mesh.basis = Basis(_axis, angle) * _planted
	_mesh.position = Vector3.UP * 0.25 * minf(angle * 2.0, 1.0)
	if angle > 0.35 and _touches():
		_land()


## Le tronc touche le sol, ou un mur en travers de sa chute.
func _touches() -> bool:
	if angle >= 1.95:
		return true
	for t: float in [0.45, 0.75, 1.0]:
		var p := along(t)
		var floor_y: float = ground.call(p.x, p.z) if ground.is_valid() else global_position.y
		if p.y <= floor_y + (0.75 if t == 1.0 else 0.3):
			return true
	var query := PhysicsRayQueryParameters3D.create(along(0.15), along(0.95), 1)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _land() -> void:
	landed = true
	# (La voiture a pu disparaître pendant la chute.)
	if not is_instance_valid(by):
		by = null
	if not is_instance_valid(offender):
		offender = null
	var heavy := clampf(_speed / 1.6, 0.3, 1.0)
	CameraRig.shake_near(get_tree(), along(0.6), 0.55 * heavy, 28.0)
	var casse := get_parent() as Breakables
	if casse:
		casse.palm_landed(self)
	EventBus.stimulus_emitted.emit(&"accident", along(0.6), 25.0, by if by else offender)
	_crush(heavy)
	if species == Palms.Species.COCONUT:
		_drop_nuts()


func _crush(heavy: float) -> void:
	var a := along(0.05)
	var b := along(1.05)
	for node in get_tree().get_nodes_in_group(Combat.TARGET_GROUP):
		var n := node as Node3D
		if n == null or not n.has_method(&"take_hit") or not bool(n.call(&"can_take_hit")):
			continue
		if _under(n.global_position, a, b) > CRUSH:
			continue
		var killed: bool = n.call(&"take_hit", PERSON_DAMAGE * heavy, along(0.3), direction, Explosion.blast_weapon())
		if killed and offender:
			EventBus.crime_committed.emit(&"meurtre", n.global_position, 3, offender)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player and player.vehicle == null and _under(player.global_position, a, b) <= CRUSH:
		player.hurt(PLAYER_DAMAGE * heavy, LINES[randi() % LINES.size()])
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or v == by or _under(v.global_position, a, b) > CRUSH + v.data.body_size.x * 0.5:
			continue
		var at := Geometry3D.get_closest_point_to_segment(v.global_position, a, b)
		v.damage(VEHICLE_DAMAGE * heavy)
		if v.driver is TrafficCar and v.on_rails:
			(v.driver as TrafficCar).to_physics()
		if v.shows_damage():
			var top := v.data.ground_clearance + v.data.body_size.y
			var local := v.to_local(at)
			v.add_dent(Vector3(clampf(local.x, -0.7, 0.7), top + 0.3, clampf(local.z, -v.data.body_size.z * 0.4, v.data.body_size.z * 0.4)), 0.25)
			v._apply_damage_visuals()
			v.shatter_glass(v.to_global(Vector3(0, top + 0.3, v.data.cabin_offset_z - v.data.cabin_size.z * 0.4)))


## Écart à plat entre `p` et le tronc couché (grand s'il est au-dessus ou loin dessous).
static func _under(p: Vector3, a: Vector3, b: Vector3) -> float:
	var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z))
	var c := Geometry3D.get_closest_point_to_segment(p, a, b)
	if p.y > c.y + 1.0 or p.y < c.y - 3.5:
		return INF
	return Vector2(p.x - q.x, p.z - q.z).length()


func _drop_nuts() -> void:
	for k in COCONUTS:
		var nut := RigidBody3D.new()
		nut.mass = 1.5
		nut.collision_layer = 0
		nut.collision_mask = 1
		nut.top_level = true
		var shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.14
		shape.shape = ball
		nut.add_child(shape)
		var mesh := MeshInstance3D.new()
		mesh.mesh = Palms.coconut_mesh()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.visibility_range_end = 60.0
		nut.add_child(mesh)
		add_child(nut)
		var side := _axis * (0.35 * (k - 1.5))
		nut.global_position = along(0.93) + side + Vector3.UP * 0.35
		nut.linear_velocity = direction * randf_range(1.0, 3.5) + side * 3.0 + Vector3.UP * randf_range(1.0, 2.5)
		_nuts.append(nut)
