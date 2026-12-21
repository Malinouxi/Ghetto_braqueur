class_name FishShoal
extends Node3D
## Banc de mérous de « La pêche à la dynamite » (Cabines 5/6) : une dizaine
## de dos argentés qui affleurent et tournent en rond autour de `center`
## (`ORBIT` m), deux mouettes qui tournent au-dessus (on le repère de loin).
## Une grenade qui explose sous l'eau à moins de `KILL_RADIUS` m
## (EventBus.underwater_blast) : le banc remonte, le ventre en l'air
## (`blasted`, signal `blown_up`). Il suit la houle (Sea.height_at).

signal blown_up

const ORBIT := 4.0
## Tour complet en tant de secondes.
const LAP := 28.0
const KILL_RADIUS := 7.0
const FISH := 12
## Les mouettes : hauteur et rayon de leur ronde (m).
const GULL_HEIGHT := 5.0
const GULL_RADIUS := 3.5
const SCALES := Color(0.55, 0.62, 0.66)
const BACK := Color(0.22, 0.3, 0.36)
const BELLY := Color(0.95, 0.94, 0.88)

var center := Vector3.ZERO
var phase := 0.0
var blasted := false

var _fish: MeshInstance3D
var _gulls: Array[MeshInstance3D] = []
var _time := 0.0

static var _live_mesh: ArrayMesh
static var _dead_mesh: ArrayMesh
static var _gull_mesh: ArrayMesh


static func create(at: Vector3, start_phase := 0.0) -> FishShoal:
	var s := FishShoal.new()
	s.name = "BancDePoissons"
	s.center = at
	s.phase = start_phase
	s.position = s.spot_at(0.0)
	return s


func _ready() -> void:
	_fish = MeshInstance3D.new()
	_fish.mesh = live_mesh()
	_fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fish.visibility_range_end = 200.0
	add_child(_fish)
	for k in 2:
		var gull := MeshInstance3D.new()
		gull.mesh = gull_mesh()
		gull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gull.visibility_range_end = 260.0
		add_child(gull)
		_gulls.append(gull)
	EventBus.underwater_blast.connect(_on_blast)
	_place()


func _exit_tree() -> void:
	if EventBus.underwater_blast.is_connected(_on_blast):
		EventBus.underwater_blast.disconnect(_on_blast)


## Où est le banc au temps `t` (sur sa ronde, à la surface).
func spot_at(t: float) -> Vector3:
	var a := phase + TAU * t / LAP
	var p := center + Vector3(cos(a), 0.0, sin(a)) * ORBIT
	p.y = Sea.height_at(p.x, p.z)
	return p


func _process(delta: float) -> void:
	_time += delta
	_place()


func _place() -> void:
	if blasted:
		position.y = Sea.height_at(position.x, position.z)
		_fish.rotation.y += 0.002
	else:
		var next := spot_at(_time)
		var along := next - spot_at(_time - 0.1)
		position = next
		if Vector2(along.x, along.z).length_squared() > 0.0001:
			_fish.rotation.y = atan2(-along.x, -along.z)
		# Les dos qui affleurent, puis replongent un peu.
		_fish.position.y = -0.08 + sin(_time * 1.7) * 0.06
	for k in _gulls.size():
		var a := _time * (0.9 + k * 0.25) + k * PI
		var gull := _gulls[k]
		gull.position = Vector3(cos(a) * GULL_RADIUS, GULL_HEIGHT + k * 0.8 + sin(_time * 2.0 + k) * 0.3, sin(a) * GULL_RADIUS)
		gull.rotation = Vector3(0.0, -a, 0.35)
		# Après le boum, elles descendent se servir.
		if blasted:
			gull.position.y = 1.2 + k * 0.5


func _on_blast(at: Vector3, _radius: float) -> void:
	if blasted:
		return
	if Vector2(at.x - position.x, at.z - position.z).length() <= KILL_RADIUS:
		blast()


## Le banc remonte, le ventre en l'air.
func blast() -> void:
	if blasted:
		return
	blasted = true
	_fish.mesh = dead_mesh()
	_fish.position.y = 0.0
	blown_up.emit()


## Dos de mérous (vers −Z), dispersés sur un disque.
static func live_mesh() -> ArrayMesh:
	if _live_mesh == null:
		_live_mesh = _school(false)
	return _live_mesh


## Les mêmes, le ventre blanc en l'air.
static func dead_mesh() -> ArrayMesh:
	if _dead_mesh == null:
		_dead_mesh = _school(true)
	return _dead_mesh


static func _school(dead: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1313
	for i in FISH:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 2.6
		var yaw := rng.randf_range(-0.4, 0.4) if not dead else rng.randf() * TAU
		var basis := Basis(Vector3.UP, yaw)
		if dead:
			basis = basis * Basis(Vector3.BACK, PI * 0.5)
		var at := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var size := rng.randf_range(0.8, 1.2)
		kit.add_box(Vector3(0.18, 0.16, 0.6) * size, Transform3D(basis, at), SCALES if not dead else BELLY)
		kit.add_box(Vector3(0.12, 0.06, 0.5) * size, Transform3D(basis, at + basis * Vector3(0, 0.09 * size, 0)), BACK)
		# Nageoire dorsale et queue.
		kit.add_box(Vector3(0.03, 0.12, 0.2) * size, Transform3D(basis, at + basis * Vector3(0, 0.16 * size, 0.02)), BACK)
		kit.add_box(Vector3(0.03, 0.2, 0.1) * size, Transform3D(basis, at + basis * Vector3(0, 0.0, 0.34 * size)), BACK)
		if dead:
			# L'œil en croix (façon dessin animé).
			kit.add_box(Vector3(0.04, 0.04, 0.04) * size, Transform3D(basis, at + basis * Vector3(0.1 * size, 0.0, -0.2 * size)), Color(0.1, 0.1, 0.1))
	# De l'écume autour.
	for i in 8:
		var a := TAU * i / 8.0 + 0.3
		kit.add_box(Vector3(0.5, 0.02, 0.18), Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 3.0, 0.04, sin(a) * 3.0)), Color(0.95, 0.97, 1.0))
	return kit.commit(MeshKit.vertex_color_material(0.4))


## Une mouette, ailes ouvertes (vers −Z).
static func gull_mesh() -> ArrayMesh:
	if _gull_mesh:
		return _gull_mesh
	var kit := MeshKit.new()
	var white := Color(0.97, 0.97, 0.95)
	kit.add_box(Vector3(0.14, 0.12, 0.42), Transform3D(Basis.IDENTITY, Vector3.ZERO), white)
	kit.add_box(Vector3(0.05, 0.04, 0.1), Transform3D(Basis.IDENTITY, Vector3(0, 0.0, -0.26)), Color(1.0, 0.75, 0.15))
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.5, 0.02, 0.16), Transform3D(Basis(Vector3.BACK, side * 0.25), Vector3(side * 0.3, 0.06, 0.0)), white)
		kit.add_box(Vector3(0.16, 0.021, 0.12), Transform3D(Basis(Vector3.BACK, side * 0.25), Vector3(side * 0.52, 0.12, 0.0)), Color(0.25, 0.25, 0.28))
	_gull_mesh = kit.commit(MeshKit.vertex_color_material(0.7))
	return _gull_mesh
