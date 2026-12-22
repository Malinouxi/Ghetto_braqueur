class_name Nitro
extends Node3D
## Nitro (Bitume 4/6) : pièce montée chez Fredo (`VehicleTuning.nitro`),
## enfant « Nitro » du véhicule (`Vehicle.retune` le crée ou le retire).
## Trois charges ; une charge pousse pendant BURN_TIME s (seulement roues au
## sol) jusqu'à TOP_BONUS × la vitesse de pointe, flammes bleues aux
## échappements, souffle, champ de vision élargi pour elle. Les charges
## reviennent une par une, une toutes les RECHARGE s.

signal fired

const NODE_NAME := &"Nitro"
const CHARGES := 3
const BURN_TIME := 2.5
const RECHARGE := 20.0
## Poussée en plus (m/s², × la masse), qui s'efface en approchant de la
## vitesse visée (sur les derniers FADE × la vitesse visée).
const ACCEL := 7.0
const FADE := 0.15
const TOP_BONUS := 1.25
## Champ de vision en plus pour elle (degrés).
const FOV_KICK := 12.0

var vehicle: Vehicle
var charges := CHARGES
## Secondes de poussée qui restent (0 : éteint).
var burning := 0.0
## Secondes avant la prochaine charge (quand il en manque).
var recharge_left := 0.0
## Charges lancées depuis la pose (le bonus « Nitro ! » des cascades : une
## fois par charge).
var shots := 0

var _flames: Array[CPUParticles3D] = []
var _sound: AudioStreamPlayer3D


## Met (ou retire) le nitro du véhicule selon ses pièces. Renvoie le nœud,
## ou null.
static func fit(v: Vehicle) -> Nitro:
	var current := v.get_node_or_null(NodePath(NODE_NAME)) as Nitro
	var wanted := v.tuning != null and v.tuning.nitro
	if wanted and current == null:
		current = Nitro.new()
		current.name = NODE_NAME
		current.vehicle = v
		v.add_child(current)
	elif not wanted and current:
		v.remove_child(current)
		current.queue_free()
		current = null
	return current


## Le nitro du véhicule, ou null.
static func of(v: Vehicle) -> Nitro:
	if v == null or not is_instance_valid(v):
		return null
	return v.get_node_or_null(NodePath(NODE_NAME)) as Nitro


func _ready() -> void:
	if vehicle == null:
		vehicle = get_parent() as Vehicle
	_build_flames()
	_sound = AudioStreamPlayer3D.new()
	_sound.name = "Souffle"
	_sound.stream = SoundKit.get_sound(&"nitro")
	_sound.unit_size = 8.0
	_sound.volume_db = -2.0
	add_child(_sound)


## Deux jets aux échappements : le matériau des fumées de roues (déjà prêt
## au chargement, aucune compilation), teinté de bleu.
func _build_flames() -> void:
	var d := vehicle.model_data() if vehicle else null
	var size := d.body_size if d else Vector3(1.8, 1.2, 4.2)
	var height := (d.ground_clearance if d else 0.2) + 0.25
	var sides := [0.0] if d and d.two_wheels() else [-0.32, 0.32]
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.6, 0.8, 1.0, 0.95))
	ramp.add_point(0.3, Color(0.2, 0.4, 1.0, 0.75))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.15, 0.1, 0.85, 0.0))
	for side: float in sides:
		var p := VehicleModel.build_wheel_particles()
		p.name = "Flamme"
		p.amount = 20
		ParticleBuffer.blank(p)
		p.lifetime = 0.14
		# Attachées à la voiture : un jet, pas une traînée de bouffées.
		p.local_coords = true
		p.direction = Vector3(0, 0, 1)
		p.spread = 8.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 6.0
		p.initial_velocity_max = 9.0
		p.damping_min = 0.0
		p.damping_max = 0.0
		p.scale_amount_min = 0.14
		p.scale_amount_max = 0.24
		p.color_ramp = ramp
		p.position = Vector3(side * size.x, height, size.z * 0.5 + 0.05)
		add_child(p)
		_flames.append(p)


## Lance une charge. Faux s'il n'en reste pas, si une charge brûle déjà ou
## si le véhicule est une épave.
func fire() -> bool:
	if charges <= 0 or burning > 0.0 or vehicle == null or vehicle.health <= 0.0:
		return false
	charges -= 1
	shots += 1
	if recharge_left <= 0.0:
		recharge_left = RECHARGE
	burning = BURN_TIME
	vehicle.sleeping = false
	if _sound and _sound.is_inside_tree():
		_sound.play()
	var p := vehicle.driver as Player
	if p and p.camera_rig:
		p.camera_rig.fov_kick(FOV_KICK, BURN_TIME)
	fired.emit()
	return true


## Texte du bouton du HUD : un rond plein par charge.
func button_text() -> String:
	var dots := ""
	for i in CHARGES:
		dots += "●" if i < charges else "○"
	return ("¡ NITRO ! " if is_burning() else "NITRO ") + dots


func is_burning() -> bool:
	return burning > 0.0


## Vitesse visée sous nitro (m/s).
func top_speed() -> float:
	return vehicle.data.top_speed_kmh / 3.6 * TOP_BONUS


## Poussée (N) à la vitesse `speed`, roues au sol ou non.
func thrust(speed: float, grounded: bool) -> float:
	if burning <= 0.0 or not grounded:
		return 0.0
	var top := top_speed()
	var fade := clampf((top - speed) / maxf(top * FADE, 0.1), 0.0, 1.0)
	return vehicle.mass * ACCEL * fade


func _physics_process(delta: float) -> void:
	if vehicle == null:
		return
	if charges < CHARGES:
		recharge_left -= delta
		if recharge_left <= 0.0:
			charges += 1
			recharge_left = RECHARGE if charges < CHARGES else 0.0
	var on := burning > 0.0
	if on:
		burning = maxf(burning - delta, 0.0)
		var grounded := vehicle.grounded_wheels * 2 >= vehicle.wheels.size() and vehicle.grounded_wheels > 0
		var forward := -vehicle.global_basis.z
		var force := thrust(vehicle.speed, grounded)
		if force > 0.0 and not vehicle.on_rails:
			vehicle.apply_central_force(forward * force)
	for f in _flames:
		f.emitting = on
