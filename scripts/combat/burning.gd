class_name Burning
extends Node3D
## Quelqu'un en feu (lance-flammes, v1.1) : des flammes sur lui, des dégâts
## toutes les `TICK` s pendant `DURATION` s (repart à zéro s'il reprend un
## coup de flamme). Une victime de l'héroïne compte comme un meurtre. Enfant
## de la cible ; se retire seul. Au plus `MAX_BURNING` à la fois (on rallume
## les plus anciens plutôt que d'en créer d'autres).

const DURATION := 4.0
const TICK := 0.5
const DAMAGE := 7.0
const MAX_BURNING := 10
const GROUP := &"en_feu"

var offender: Node3D
var time_left := DURATION

var _tick := 0.0
var _fire: CPUParticles3D


## Met `target` en feu (ou ravive ses flammes). Renvoie le feu.
static func ignite(target: Node3D, by: Node3D) -> Burning:
	for c in target.get_children():
		if c is Burning:
			(c as Burning).time_left = DURATION
			return c
	var tree := target.get_tree()
	if tree.get_node_count_in_group(GROUP) >= MAX_BURNING:
		return null
	var b := Burning.new()
	b.name = "EnFeu"
	b.offender = by
	target.add_child(b)
	return b


func _ready() -> void:
	add_to_group(GROUP)
	_fire = VehicleModel.build_wheel_particles()
	_fire.name = "Flammes"
	_fire.amount = 16
	ParticleBuffer.blank(_fire)
	_fire.lifetime = 0.6
	_fire.local_coords = false
	_fire.gravity = Vector3(0, 4.5, 0)
	_fire.spread = 25.0
	_fire.initial_velocity_min = 0.3
	_fire.initial_velocity_max = 1.2
	_fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fire.emission_box_extents = Vector3(0.25, 0.7, 0.25)
	_fire.scale_amount_min = 0.8
	_fire.scale_amount_max = 1.6
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1.0, 0.92, 0.5), Color(1.0, 0.45, 0.05), Color(0.25, 0.1, 0.04)])
	_fire.color_ramp = ramp
	_fire.position = Vector3(0, 0.95, 0)
	add_child(_fire)
	_fire.emitting = true


func _process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		queue_free()
		return
	_fire.emitting = time_left > 0.6
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	var target := get_parent() as Node3D
	if target == null or not target.has_method(&"take_hit") or not bool(target.call(&"can_take_hit")):
		return
	var at := target.global_position
	var killed: bool = target.call(&"take_hit", DAMAGE, at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), Vector3.ZERO, null)
	if killed and offender:
		EventBus.crime_committed.emit(&"meurtre", at, 3, offender)
