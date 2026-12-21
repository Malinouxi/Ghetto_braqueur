class_name FirePool
extends Node3D
## Flaque de feu d'un cocktail Molotov (Cabines 4/6) : elle brûle `DURATION`
## s dans un disque de `radius` m. Toutes les `TICK` s, ce qui s'y tient prend
## feu (Burning : les gens ; `catch_fire()` : ce qui sait brûler, comme les
## bûchers du Prophète) et les véhicules s'abîment. Les flammes sont celles
## des urgences (Incident.flames). Au plus `MAX_POOLS` à la fois : la plus
## vieille s'éteint.

const DURATION := 7.0
const TICK := 0.4
## Dégâts à un véhicule dans les flammes à chaque passage (santé de 0 à 1).
const VEHICLE_DAMAGE := 0.035
const MAX_POOLS := 6
const GROUP := &"flaques_de_feu"
## Hauteur au-dessus du sol où le feu touche encore (m).
const REACH_UP := 2.0

var radius := 3.0
var offender: Node3D
var time_left := DURATION

var _tick := 0.0
var _flames: CPUParticles3D
var _light: OmniLight3D
var _sound: AudioStreamPlayer3D


## Une flaque de feu en `at` (au sol), allumée par `by`.
static func spawn(parent: Node, at: Vector3, size: float, by: Node3D) -> FirePool:
	var tree := parent.get_tree()
	var pools: Array[FirePool] = []
	for p in tree.get_nodes_in_group(GROUP):
		if not (p as Node).is_queued_for_deletion():
			pools.append(p)
	if pools.size() >= MAX_POOLS:
		var oldest := pools[0]
		for p in pools:
			if p.time_left < oldest.time_left:
				oldest = p
		oldest.queue_free()
	var pool := FirePool.new()
	pool.name = "FlaqueDeFeu"
	pool.radius = size
	pool.offender = by
	pool.position = at
	parent.add_child(pool)
	return pool


func _ready() -> void:
	add_to_group(GROUP)
	_flames = Incident.flames(maxi(int(radius * 14.0), 20))
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flames.emission_box_extents = Vector3(radius * 0.7, 0.1, radius * 0.7)
	_flames.scale_amount_min = 1.2
	_flames.scale_amount_max = 2.4
	_flames.position = Vector3.UP * 0.2
	add_child(_flames)
	_flames.emitting = true
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = radius * 2.5
	_light.light_energy = 2.0
	_light.shadow_enabled = false
	_light.position = Vector3.UP * 0.8
	add_child(_light)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = CombatSounds.get_sound(&"flammes")
	_sound.unit_size = 5.0
	_sound.max_distance = 40.0
	_sound.volume_db = -6.0
	add_child(_sound)
	_sound.play()
	ScorchMarks.add_at(self, global_position, radius * 0.9)


func _process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		queue_free()
		return
	var fading := clampf(time_left / 1.5, 0.0, 1.0)
	_flames.emitting = time_left > 0.8
	_light.light_energy = (1.6 + 0.6 * sin(time_left * 23.0) * sin(time_left * 7.0)) * fading
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	burn_around()


## Ce qui est dans les flammes prend feu (personnes), s'allume (bûchers) ou
## s'abîme (véhicules).
func burn_around() -> void:
	var at := global_position
	for node in get_tree().get_nodes_in_group(Combat.TARGET_GROUP):
		var t := node as Node3D
		if t == null or not t.is_visible_in_tree() or not covers(t.global_position):
			continue
		if t.has_method(&"catch_fire"):
			t.call(&"catch_fire")
		elif bool(t.call(&"can_take_hit")):
			Burning.ignite(t, offender)
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or not covers(v.global_position, 1.5):
			continue
		v.damage(VEHICLE_DAMAGE)
		if v.driver is TrafficCar:
			(v.driver as TrafficCar).panic(at)


## `point` est dans les flammes (disque du sol, plus `margin` m).
func covers(point: Vector3, margin := 0.0) -> bool:
	var at := global_position
	if point.y < at.y - 1.0 or point.y > at.y + REACH_UP:
		return false
	return Vector2(point.x - at.x, point.z - at.z).length() <= radius + margin
