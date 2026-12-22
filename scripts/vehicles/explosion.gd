class_name Explosion
extends Node3D
## Explosion d'une épave (J9) : boule de feu, éclair, fumée noire, détonation ;
## blesse ce qui est autour (`RADIUS`), abîme les véhicules voisins (qui
## peuvent sauter à leur tour) et fait fuir les passants. Se retire seule.
## Particules au matériau des fumées de roues (déjà compilé), lumière simple.
## Depuis la v1.1, aussi les roquettes et grenades de l'héroïne (`offender` :
## leurs morts sont des meurtres), avec leur rayon ; chaque explosion laisse
## une trace noire au sol (ScorchMarks).

const RADIUS := 7.0
## Dégâts au centre (les personnes : de quoi tuer ; l'héroïne : 90 sur 100).
const PERSON_DAMAGE := 120.0
const PLAYER_DAMAGE := 90.0
const VEHICLE_DAMAGE := 0.6
const LIFE := 5.0
## Boule de feu pixelisée (refonte « Rétro ») : durée, taille par mètre de rayon.
const FIREBALL_TIME := 1.6
const FIREBALL_SCALE := 1.1
const FIREBALL_SHADER := preload("res://shaders/fireball.gdshader")

static var _fireball_mesh: QuadMesh

var source: Node3D
## Qui l'a provoquée (l'héroïne, pour ses armes lourdes), ou null.
var offender: Node3D
var radius := RADIUS
var _flash: OmniLight3D
var _fireball: MeshInstance3D
var _age := 0.0


static var _blast_weapon: WeaponData


static func spawn(parent: Node, at: Vector3, from: Node3D = null, blast_radius := RADIUS) -> Explosion:
	var e := Explosion.new()
	e.name = "Explosion"
	e.source = from
	e.radius = blast_radius
	parent.add_child(e)
	e.global_position = at
	return e


func _ready() -> void:
	var fire := _particles(40, 1.1, 8.0, [Color(1.0, 0.97, 0.75), Color(1.0, 0.6, 0.12), Color(0.8, 0.25, 0.03), Color(0.2, 0.08, 0.03)], 3.6)
	fire.gravity = Vector3(0, 3.0, 0)
	var smoke := _particles(26, 4.0, 3.5, [Color(0.2, 0.17, 0.15), Color(0.07, 0.07, 0.07)], 4.5)
	smoke.gravity = Vector3(0, 2.5, 0)
	smoke.position.y = 1.0
	_fireball = fireball(radius * FIREBALL_SCALE)
	_fireball.position.y = 1.4
	add_child(_fireball)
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


## La boule de feu (carré face à la caméra, matériau partagé, préparé au
## chargement : `warm_up_material`).
static func fireball(size: float) -> MeshInstance3D:
	var ball := MeshInstance3D.new()
	ball.name = "BouleDeFeu"
	ball.mesh = fireball_mesh()
	ball.scale = Vector3.ONE * size
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.extra_cull_margin = size
	ball.set_instance_shader_parameter(&"seed", randf())
	return ball


static func fireball_mesh() -> QuadMesh:
	if _fireball_mesh == null:
		_fireball_mesh = QuadMesh.new()
		var m := ShaderMaterial.new()
		m.shader = FIREBALL_SHADER
		_fireball_mesh.material = m
	return _fireball_mesh


func _particles(amount: int, lifetime: float, speed: float, colors: Array, size: float) -> CPUParticles3D:
	var p := VehicleModel.build_wheel_particles()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
	ParticleBuffer.blank(p)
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
	# (Appel différé : l'épave ou le tireur ont pu disparaître entre-temps.)
	if not is_instance_valid(source):
		source = null
	if not is_instance_valid(offender):
		offender = null
	var at := global_position
	EventBus.stimulus_emitted.emit(&"coup_de_feu", at, 60.0, offender if offender else source)
	CameraRig.shake_near(get_tree(), at, 0.9, 40.0)
	ScorchMarks.add_at(self, at, radius * 0.45)
	# Lampadaires, cabines, vitres et pare-brise tout près.
	var casse := get_tree().get_first_node_in_group(Breakables.GROUP) as Breakables
	if casse:
		casse.smash_around(at, radius * 0.6, offender)
	for node in get_tree().get_nodes_in_group(Combat.TARGET_GROUP):
		var n := node as Node3D
		if n == null or not n.has_method(&"take_hit") or not n.call(&"can_take_hit"):
			continue
		var d := n.global_position.distance_to(at)
		if d < radius:
			var killed: bool = n.call(&"take_hit", PERSON_DAMAGE * falloff(d, radius), at, (n.global_position - at).normalized(), blast_weapon())
			if killed and offender:
				EventBus.crime_committed.emit(&"meurtre", n.global_position, 3, offender)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player:
		var body: Node3D = player.vehicle if player.vehicle else player
		var d := body.global_position.distance_to(at)
		if d < radius and (player.vehicle == null or player.vehicle == source):
			var how := "Partie en fumée avec la voiture." if source else "Soufflée par sa propre explosion. Recule, la prochaine fois."
			player.hurt(PLAYER_DAMAGE * falloff(d, radius), how)
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or v == source:
			continue
		var d := v.global_position.distance_to(at)
		if d < radius:
			var f := falloff(d, radius)
			v.damage(VEHICLE_DAMAGE * f)
			if v.driver is TrafficCar:
				# Sur rails, elle repasse en physique pour être soufflée.
				if v.on_rails and f > 0.25:
					(v.driver as TrafficCar).to_physics()
				if offender:
					(v.driver as TrafficCar).panic(at)
			if not v.on_rails:
				v.sleeping = false
				v.apply_central_impulse((v.global_position - at + Vector3.UP * 2.0).normalized() * v.mass * 3.0 * f)


## Dégâts selon la distance au centre (1 au centre, 0 au bord de `reach`).
static func falloff(d: float, reach := RADIUS) -> float:
	return clampf(1.0 - d / reach, 0.0, 1.0)


## Le souffle vu comme une arme : il projette loin les corps.
static func blast_weapon() -> WeaponData:
	if _blast_weapon == null:
		_blast_weapon = WeaponData.new()
		_blast_weapon.id = &"souffle"
		_blast_weapon.knockback = 9.0
	return _blast_weapon


func _process(delta: float) -> void:
	_age += delta
	_flash.light_energy = maxf(9.0 * (1.0 - _age / 0.6), 0.0)
	if _fireball:
		if _age < FIREBALL_TIME:
			_fireball.set_instance_shader_parameter(&"age", _age / FIREBALL_TIME)
		else:
			_fireball.queue_free()
			_fireball = null
	if _age >= LIFE:
		queue_free()
