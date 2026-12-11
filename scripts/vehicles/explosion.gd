class_name Explosion
extends Node3D
## Explosion d'une épave (J9) : boule de feu, éclair, fumée noire, détonation ;
## blesse ce qui est autour (`RADIUS`), abîme les véhicules voisins (qui
## peuvent sauter à leur tour) et fait fuir les passants. Se retire seule.
## Particules au matériau des fumées de roues (déjà compilé), lumière simple.

const RADIUS := 7.0
## Dégâts au centre (les personnes : de quoi tuer ; l'héroïne : 90 sur 100).
const PERSON_DAMAGE := 120.0
const PLAYER_DAMAGE := 90.0
const VEHICLE_DAMAGE := 0.6
const LIFE := 5.0

var source: Node3D
var _flash: OmniLight3D
var _age := 0.0


static func spawn(parent: Node, at: Vector3, from: Node3D = null) -> Explosion:
	var e := Explosion.new()
	e.name = "Explosion"
	e.source = from
	parent.add_child(e)
	e.global_position = at
	return e


func _ready() -> void:
	var fire := _particles(40, 1.1, 8.0, [Color(1.0, 0.97, 0.75), Color(1.0, 0.6, 0.12), Color(0.8, 0.25, 0.03), Color(0.2, 0.08, 0.03)], 3.6)
	fire.gravity = Vector3(0, 3.0, 0)
	var smoke := _particles(26, 4.0, 3.5, [Color(0.2, 0.17, 0.15), Color(0.07, 0.07, 0.07)], 4.5)
	smoke.gravity = Vector3(0, 2.5, 0)
	smoke.position.y = 1.0
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.6, 0.25)
	_flash.light_energy = 9.0
	_flash.omni_range = 22.0
	_flash.shadow_enabled = false
	_flash.position.y = 1.5
	add_child(_flash)
	var boom := AudioStreamPlayer3D.new()
	boom.stream = CombatSounds.get_sound(&"explosion")
	boom.unit_size = 18.0
	boom.max_distance = 260.0
	add_child(boom)
	boom.play()
	_blast.call_deferred()


func _particles(amount: int, lifetime: float, speed: float, colors: Array, size: float) -> CPUParticles3D:
	var p := VehicleModel.build_wheel_particles()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
	p.lifetime = lifetime
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(colors)
	p.color_ramp = ramp
	add_child(p)
	p.emitting = true
	return p


## Le souffle : personnes, véhicules, passants.
func _blast() -> void:
	var at := global_position
	EventBus.stimulus_emitted.emit(&"coup_de_feu", at, 60.0, source)
	CameraRig.shake_near(get_tree(), at, 0.9, 40.0)
	for node in get_tree().get_nodes_in_group(Combat.TARGET_GROUP):
		var n := node as Node3D
		if n == null or not n.has_method(&"take_hit") or not n.call(&"can_take_hit"):
			continue
		var d := n.global_position.distance_to(at)
		if d < RADIUS:
			n.call(&"take_hit", PERSON_DAMAGE * falloff(d), at, (n.global_position - at).normalized(), null)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player:
		var body: Node3D = player.vehicle if player.vehicle else player
		var d := body.global_position.distance_to(at)
		if d < RADIUS and (player.vehicle == null or player.vehicle == source):
			player.hurt(PLAYER_DAMAGE * falloff(d), "Partie en fumée avec la voiture.")
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or v == source:
			continue
		var d := v.global_position.distance_to(at)
		if d < RADIUS:
			v.damage(VEHICLE_DAMAGE * falloff(d))
			if not v.on_rails:
				v.sleeping = false
				v.apply_central_impulse((v.global_position - at + Vector3.UP * 2.0).normalized() * v.mass * 3.0 * falloff(d))


## Dégâts selon la distance au centre (1 au centre, 0 au bord).
static func falloff(d: float) -> float:
	return clampf(1.0 - d / RADIUS, 0.0, 1.0)


func _process(delta: float) -> void:
	_age += delta
	_flash.light_energy = maxf(9.0 * (1.0 - _age / 0.6), 0.0)
	if _age >= LIFE:
		queue_free()
