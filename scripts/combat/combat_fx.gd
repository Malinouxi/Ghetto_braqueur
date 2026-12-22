class_name CombatFx
extends Node3D
## Effets de combat, en réserve (pas d'allocation pendant les fusillades) :
## flash au bout du canon, traînée de la balle, éclaboussure de sang ou de
## poussière à l'impact, et les bruits (détonation, coups).
## Le sang respecte le réglage Settings.blood (de la poussière sinon).

const TRACERS := 10
const IMPACTS := 6
const VOICES := 6
const FLASH_TIME := 0.05
const TRACER_TIME := 0.06
const FLASH_COLOR := Color(1.0, 0.85, 0.35)
const TRACER_COLOR := Color(1.0, 0.9, 0.6)
const BLOOD_COLOR := Color(0.55, 0.0, 0.02)
const DUST_COLOR := Color(0.62, 0.58, 0.5)

var _flash: MeshInstance3D
var _flash_time := 0.0
var _tracers: Array[MeshInstance3D] = []
var _tracer_time: Array[float] = []
var _tracer_next := 0
var _blood: Array[CPUParticles3D] = []
var _dust: Array[CPUParticles3D] = []
var _impact_next := 0
var _voices: Array[AudioStreamPlayer3D] = []
var _voice_next := 0
var _rng := RandomNumberGenerator.new()

static var _flash_mesh: ArrayMesh
static var _tracer_mesh: BoxMesh
static var _glow: StandardMaterial3D


func _ready() -> void:
	_rng.randomize()
	top_level = true
	_flash = MeshInstance3D.new()
	_flash.mesh = flash_mesh()
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	add_child(_flash)
	for i in TRACERS:
		var t := MeshInstance3D.new()
		t.mesh = _tracer()
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.visible = false
		add_child(t)
		_tracers.append(t)
		_tracer_time.append(0.0)
	for i in IMPACTS:
		_blood.append(_particles(BLOOD_COLOR, 14, 3.0))
		_dust.append(_particles(DUST_COLOR, 8, 2.0))
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 12.0
		voice.max_distance = 180.0
		voice.attenuation_filter_cutoff_hz = 6000.0
		add_child(voice)
		_voices.append(voice)


func _process(delta: float) -> void:
	if _flash.visible:
		_flash_time -= delta
		if _flash_time <= 0.0:
			_flash.visible = false
	for i in TRACERS:
		if _tracers[i].visible:
			_tracer_time[i] -= delta
			if _tracer_time[i] <= 0.0:
				_tracers[i].visible = false


## Flash en `at`, dans la direction du tir.
func muzzle_flash(at: Vector3, direction: Vector3, size := 1.0) -> void:
	_flash.global_transform = Transform3D(_basis_toward(direction).rotated(direction.normalized(), _rng.randf() * TAU)
			.scaled(Vector3.ONE * size * _rng.randf_range(0.8, 1.2)), at)
	_flash.visible = true
	_flash_time = FLASH_TIME


## Traînée lumineuse de `from` à `to`.
func tracer(from: Vector3, to: Vector3) -> void:
	var d := to - from
	var length := d.length()
	if length < 0.5:
		return
	var t := _tracers[_tracer_next]
	_tracer_time[_tracer_next] = TRACER_TIME
	_tracer_next = (_tracer_next + 1) % TRACERS
	# Un bout de traînée seulement (pas toute la ligne d'un coup).
	var piece := minf(length, 6.0)
	var center := from + d * ((length - piece * 0.5) / length) * _rng.randf_range(0.4, 1.0)
	var basis := _basis_toward(d)
	basis.z *= piece
	t.global_transform = Transform3D(basis, center)
	t.visible = true


## Éclaboussure à l'impact : sang (une personne touchée) ou poussière.
func impact(at: Vector3, normal: Vector3, flesh: bool) -> void:
	var bloody := flesh and Settings.blood
	var list := _blood if bloody else _dust
	var p := list[_impact_next % IMPACTS]
	_impact_next += 1
	p.global_position = at
	p.direction = normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	p.restart()


## Joue le son `id` (CombatSounds) en `at`.
func play(id: StringName, at: Vector3, volume_db := 0.0) -> void:
	var voice := _voices[_voice_next]
	_voice_next = (_voice_next + 1) % VOICES
	voice.stream = CombatSounds.get_sound(id)
	voice.volume_db = volume_db
	voice.pitch_scale = _rng.randf_range(0.93, 1.07)
	voice.global_position = at
	voice.play()


func _particles(color: Color, amount: int, speed: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	ParticleBuffer.blank(p)
	p.lifetime = 0.5
	p.local_coords = false
	p.spread = 35.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.color = color
	var quad := BoxMesh.new()
	quad.size = Vector3.ONE * 0.05
	quad.material = _glow_material()
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	add_child(p)
	return p


## Repère dont le -Z va vers `direction`.
static func _basis_toward(direction: Vector3) -> Basis:
	var d := direction.normalized()
	var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
	return Basis.looking_at(d, up)


## Étoile à 4 branches, en croix (on la voit de tous les côtés).
static func flash_mesh() -> ArrayMesh:
	if _flash_mesh == null:
		var kit := MeshKit.new()
		for k in 4:
			var a := TAU * k / 4.0
			var side := Vector3(cos(a), sin(a), 0.0)
			var cross := Vector3(-sin(a), cos(a), 0.0) * 0.035
			# Branche vers l'extérieur, et le dard vers l'avant (-Z).
			kit.add_triangle(cross, -cross, side * 0.14, FLASH_COLOR)
			kit.add_triangle(-cross, cross, side * 0.14, FLASH_COLOR)
			kit.add_triangle(side * 0.04, -side * 0.04, Vector3(0, 0, -0.3), Color(1.0, 0.95, 0.7))
			kit.add_triangle(-side * 0.04, side * 0.04, Vector3(0, 0, -0.3), Color(1.0, 0.95, 0.7))
		_flash_mesh = kit.commit(_glow_material())
	return _flash_mesh


static func _tracer() -> BoxMesh:
	if _tracer_mesh == null:
		_tracer_mesh = BoxMesh.new()
		_tracer_mesh.size = Vector3(0.025, 0.025, 1.0)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = TRACER_COLOR
		_tracer_mesh.material = m
	return _tracer_mesh


## Matériau lumineux (non éclairé) qui prend la couleur des sommets.
static func _glow_material() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.vertex_color_use_as_albedo = true
		_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glow
