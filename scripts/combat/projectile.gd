class_name Projectile
extends Node3D
## Roquette ou grenade de l'héroïne (armes lourdes, v1.1).
##
## - Roquette : part tout droit (`WeaponData.projectile_speed`), traînée de
##   fumée ; explose au premier obstacle : décor, véhicule, personne (capsules
##   des cibles), l'eau, ou au bout de sa portée.
## - Grenade : lancée en cloche, rebondit sur le décor et les véhicules,
##   roule, explose au bout de sa mèche (`FUSE`) ; dans l'eau, elle coule et
##   explose au fond (Cabines 5/6) : grande gerbe, boum sourd, et
##   `EventBus.underwater_blast` (la pêche à la dynamite).
## - Balle de golf explosive (Cabines 5/6) : frappée au fer, part presque à
##   plat, rebondit beaucoup, explose sur la première personne touchée ou au
##   bout de sa mèche (`GOLF_FUSE`) ; dans l'eau, comme la grenade.
## - Cocktail Molotov (Cabines 4/6) : lancé en cloche comme la grenade, se
##   brise au premier contact (décor, véhicule, personne) et laisse une
##   flaque de feu (FirePool) ; dans l'eau, il s'éteint.
## Avance à chaque image de physique par un rayon de l'ancienne position à la
## nouvelle (pas de corps physique). L'explosion (Explosion) est signée par
## l'héroïne : un mort compte comme un meurtre.

const FUSE := 2.6
const GRAVITY := 9.8
## Ce que garde une grenade de sa vitesse à chaque rebond : de face (rebond)
## et le long de la surface (elle roule peu).
const BOUNCE := 0.42
const SLIDE := 0.3
const ROCKET_LIFE := 4.0
const ROCKET_COLOR := Color(0.32, 0.36, 0.24)
const GRENADE_COLOR := Color(0.25, 0.3, 0.18)
const MOLOTOV_LIFE := 4.0
const GOLF_FUSE := 2.2
## La balle de golf garde plus de sa vitesse aux rebonds.
const GOLF_BOUNCE := 0.62
const GOLF_SLIDE := 0.8
## Sous l'eau : vitesse de chute (m/s), freinage.
const SINK_SPEED := 1.6
const WATER_DRAG := 4.0

var kind: StringName = &"roquette"
var velocity := Vector3.ZERO
var blast_radius := 7.0
var offender: Node3D
## Temps avant l'explosion (grenade) ou la fin de course (roquette).
var timer := 0.0
var exploded := false

var _ray := PhysicsRayQueryParameters3D.new()
var _resting := false
## Tombée à l'eau : elle coule vers le fond (grenade, balle de golf).
var sunk := false
var _bounce_cd := 0.0

static var _meshes := {}


## Tire un projectile de l'arme `w` depuis `from`, à la vitesse `velocity`.
static func launch(parent: Node, w: WeaponData, from: Vector3, start_velocity: Vector3, by: Node3D, exclude: Array[RID] = []) -> Projectile:
	var p := Projectile.new()
	p.name = {&"roquette": "Roquette", &"molotov": "Molotov", &"golf": "BalleDeGolf"}.get(w.projectile, "Grenade")
	p.kind = w.projectile
	p.velocity = start_velocity
	p.blast_radius = w.blast_radius
	p.offender = by
	p.timer = {&"grenade": FUSE, &"molotov": MOLOTOV_LIFE, &"golf": GOLF_FUSE}.get(w.projectile, ROCKET_LIFE)
	p._ray.collision_mask = Combat.SHOT_MASK
	p._ray.exclude = exclude
	parent.add_child(p)
	p.global_position = from
	p._orient()
	return p


func _ready() -> void:
	var body := MeshInstance3D.new()
	body.mesh = mesh(kind)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	if kind == &"molotov":
		var wick := Incident.flames(8)
		wick.name = "Meche"
		wick.local_coords = false
		wick.lifetime = 0.35
		wick.scale_amount_min = 0.3
		wick.scale_amount_max = 0.6
		wick.emission_sphere_radius = 0.05
		wick.position = Vector3(0, 0.12, 0)
		add_child(wick)
		wick.emitting = true
	if kind == &"roquette":
		var trail := VehicleModel.build_wheel_particles()
		trail.name = "Fumee"
		trail.amount = 30
		ParticleBuffer.blank(trail)
		trail.lifetime = 0.9
		trail.local_coords = false
		trail.spread = 8.0
		trail.initial_velocity_min = 0.3
		trail.initial_velocity_max = 1.0
		trail.gravity = Vector3(0, 0.6, 0)
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(1.0, 0.8, 0.35), Color(0.75, 0.72, 0.68), Color(0.5, 0.5, 0.5)])
		trail.color_ramp = ramp
		trail.position = Vector3(0, 0, 0.45)
		add_child(trail)
		trail.emitting = true


## Maillage de la roquette (vers −Z) ou de la grenade (mis en cache).
static func mesh(id: StringName) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var kit := MeshKit.new()
	var along := Basis(Vector3.RIGHT, -PI * 0.5)
	if id == &"roquette":
		kit.add_cylinder(0.045, 0.045, 0.6, 7, Transform3D(along, Vector3(0, 0, 0.05)), ROCKET_COLOR)
		kit.add_cylinder(0.0, 0.045, 0.22, 7, Transform3D(along, Vector3(0, 0, -0.36)), Color(0.55, 0.12, 0.1))
		for k in 4:
			var fin := Basis(Vector3.BACK, TAU * k / 4.0)
			kit.add_box(Vector3(0.01, 0.16, 0.12), Transform3D(fin, fin * Vector3(0, 0.07, 0) + Vector3(0, 0, 0.3)), ROCKET_COLOR.darkened(0.3))
	elif id == &"golf":
		var white := Color(0.97, 0.97, 0.94)
		kit.add_cylinder(0.05, 0.05, 0.05, 8, Transform3D(Basis.IDENTITY, Vector3.ZERO), white)
		kit.add_cylinder(0.05, 0.025, 0.025, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.037, 0)), white)
		kit.add_cylinder(0.025, 0.05, 0.025, 8, Transform3D(Basis.IDENTITY, Vector3(0, -0.037, 0)), white)
		kit.add_box(Vector3(0.02, 0.02, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Color(0.8, 0.1, 0.08))
	elif id == &"molotov":
		kit.add_cylinder(0.035, 0.035, 0.15, 8, Transform3D(Basis.IDENTITY, Vector3.ZERO), WeaponModel.BOTTLE)
		kit.add_cylinder(0.014, 0.035, 0.05, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)), WeaponModel.BOTTLE)
		kit.add_box(Vector3(0.03, 0.06, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), WeaponModel.RAG)
	else:
		kit.add_cylinder(0.045, 0.045, 0.1, 8, Transform3D(Basis.IDENTITY, Vector3.ZERO), GRENADE_COLOR)
		kit.add_cylinder(0.028, 0.045, 0.03, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.065, 0)), GRENADE_COLOR)
		kit.add_cylinder(0.028, 0.0, 0.03, 8, Transform3D(Basis.IDENTITY, Vector3(0, -0.065, 0)), GRENADE_COLOR)
		kit.add_box(Vector3(0.02, 0.035, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.095, 0)), Color(0.6, 0.6, 0.62))
	var m := kit.commit(MeshKit.vertex_color_material(0.5))
	_meshes[id] = m
	return m


func _physics_process(delta: float) -> void:
	if exploded:
		return
	timer -= delta
	_bounce_cd = maxf(_bounce_cd - delta, 0.0)
	if timer <= 0.0:
		if kind == &"molotov":
			shatter(global_position)
		elif sunk:
			underwater_blast(global_position)
		else:
			explode(global_position)
		return
	if sunk:
		_sink(delta)
		return
	if _resting:
		return
	var from := global_position
	if kind != &"roquette":
		velocity.y -= GRAVITY * delta
		if kind == &"molotov":
			rotate_x(-9.0 * delta)
	var to := from + velocity * delta
	_ray.from = from
	_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if kind == &"roquette":
		var stop: Vector3 = hit["position"] if not hit.is_empty() else to
		var person := _person_on(from, stop)
		if person >= 0.0:
			explode(from.lerp(stop, person))
			return
		if not hit.is_empty():
			explode(stop - velocity.normalized() * 0.2)
			return
	elif kind == &"molotov":
		var stop: Vector3 = hit["position"] if not hit.is_empty() else to
		var person := _person_on(from, stop)
		if person >= 0.0:
			shatter(from.lerp(stop, person))
			return
		if not hit.is_empty():
			shatter(stop)
			return
	else:
		if kind == &"golf":
			var person := _person_on(from, hit["position"] if not hit.is_empty() else to)
			if person >= 0.0:
				explode(from.lerp(hit["position"] if not hit.is_empty() else to, person))
				return
		if not hit.is_empty():
			_bounce(hit)
			return
	global_position = to
	_orient()
	if _in_water():
		if kind == &"roquette":
			explode(global_position)
		elif kind == &"molotov":
			# Le Molotov s'éteint.
			Sea.splash(global_position, 0.6)
			queue_free()
		else:
			# Grenade ou balle de golf : plouf, elle coule (explose au fond).
			Sea.splash(global_position, 0.6)
			sunk = true
			_resting = false


## Rebond d'une grenade sur ce qu'elle touche (elle finit par s'arrêter).
func _bounce(hit: Dictionary) -> void:
	var n: Vector3 = hit["normal"]
	var at: Vector3 = hit["position"]
	var normal_part := n * velocity.dot(n)
	var golf := kind == &"golf"
	velocity = (velocity - normal_part) * (GOLF_SLIDE if golf else SLIDE) - normal_part * (GOLF_BOUNCE if golf else BOUNCE)
	global_position = at + n * 0.06
	if _bounce_cd <= 0.0 and velocity.length() > 1.5:
		_bounce_cd = 0.15
		_clink(at)
	if velocity.length() < 1.2 and n.y > 0.6:
		velocity = Vector3.ZERO
		_resting = true


func _clink(at: Vector3) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = CombatSounds.get_sound(&"rebond")
	p.unit_size = 6.0
	p.max_distance = 40.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = at
	p.play()


## Position (0 à 1) le long du segment où il touche une personne, ou -1.
func _person_on(from: Vector3, to: Vector3) -> float:
	var best := -1.0
	for node in get_tree().get_nodes_in_group(Combat.TARGET_GROUP):
		var t := node as Node3D
		if t == null or not t.is_visible_in_tree() or not bool(t.call(&"can_take_hit")):
			continue
		var c := Geometry3D.get_closest_point_to_segment(t.global_position + Vector3.UP, from, to)
		if c.distance_squared_to(t.global_position + Vector3.UP) > 9.0:
			continue
		var capsule: Array = t.call(&"hit_capsule")
		var along := Combat.ray_hits_capsule(from, to, capsule[0], capsule[1], capsule[2])
		if along >= 0.0 and (best < 0.0 or along < best):
			best = along
	return best


## Elle coule : freinée par l'eau, jusqu'au fond.
func _sink(delta: float) -> void:
	var p := global_position
	var bottom := Sea.floor_at(p.x, p.z) + 0.08
	velocity.x = move_toward(velocity.x, 0.0, WATER_DRAG * delta)
	velocity.z = move_toward(velocity.z, 0.0, WATER_DRAG * delta)
	velocity.y = move_toward(velocity.y, -SINK_SPEED, WATER_DRAG * 2.0 * delta)
	p += velocity * delta
	if p.y <= bottom:
		p.y = bottom
		velocity = Vector3.ZERO
	global_position = p


func _in_water() -> bool:
	return Sea.current != null and global_position.y < Sea.height_at(global_position.x, global_position.z)


func _orient() -> void:
	if kind == &"roquette" and velocity.length_squared() > 0.01:
		var up := Vector3.UP if absf(velocity.normalized().y) < 0.95 else Vector3.RIGHT
		global_basis = Basis.looking_at(velocity, up)


## Le Molotov se brise : verre cassé et flaque de feu posée au sol sous le
## point d'impact (sur ce qu'il y a dessous : trottoir, toit, capot).
func shatter(at: Vector3) -> void:
	if exploded:
		return
	exploded = true
	var ground := at
	if is_inside_tree():
		_ray.from = at + Vector3.UP * 0.3
		_ray.to = at + Vector3.DOWN * 4.0
		var below := get_world_3d().direct_space_state.intersect_ray(_ray)
		if not below.is_empty():
			ground = below["position"]
	var parent := get_parent()
	FirePool.spawn(parent, ground, blast_radius, offender)
	var p := AudioStreamPlayer3D.new()
	p.stream = CombatSounds.get_sound(&"verre")
	p.unit_size = 6.0
	p.max_distance = 45.0
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = at
	p.play()
	queue_free()


## Boum sous l'eau : une grande gerbe à la surface, un boum sourd, et ceux
## qui l'écoutent (bancs de poissons) le savent.
func underwater_blast(at: Vector3) -> void:
	if exploded:
		return
	exploded = true
	Sea.splash(at, 3.0)
	var boom := AudioStreamPlayer3D.new()
	boom.stream = CombatSounds.get_sound(&"explosion")
	boom.unit_size = 10.0
	boom.max_distance = 160.0
	boom.pitch_scale = 0.55
	boom.volume_db = -4.0
	boom.finished.connect(boom.queue_free)
	get_parent().add_child(boom)
	boom.global_position = at
	boom.play()
	EventBus.underwater_blast.emit(at, blast_radius)
	EventBus.stimulus_emitted.emit(&"coup_de_feu", at, 40.0, offender)
	queue_free()


## Boum : l'explosion (signée par l'héroïne), et le projectile disparaît.
func explode(at: Vector3) -> void:
	if exploded:
		return
	exploded = true
	var e := Explosion.spawn(get_parent(), at, null, blast_radius)
	e.offender = offender
	queue_free()
