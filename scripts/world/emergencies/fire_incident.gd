class_name FireIncident
extends Incident
## Un feu : une poubelle qui flambe sur le trottoir, ou l'épave d'une voiture
## qui a sauté (`wreck`, y compris celles de l'héroïne). Les pompiers arrivent,
## deux lances sortent du camion, le feu faiblit sous l'eau puis fume blanc ;
## ils remballent et repartent.

enum Phase { BURNING, WALK, SPRAY, BACK, GONE }

const SPRAY_TIME := 7.0
## Distance des lances au feu (m).
const SPRAY_FROM := 4.2
## Sans pompiers, le feu finit par s'éteindre seul (s).
const BURN_OUT := 150.0

static var _bin_mesh: ArrayMesh

var wreck: Vehicle
## Le feu d'une épave (la voiture peut disparaître avant la fin).
var from_wreck := false
var phase := Phase.BURNING
var strength := 1.0
var _flames: CPUParticles3D
var _smoke: CPUParticles3D
var _jets: Array[CPUParticles3D] = []
var _timer := 0.0


func responder_file() -> String:
	return "bomba_furiosa"


func crew_style() -> StringName:
	return &"pompier"


func label() -> String:
	return "feu d'épave" if from_wreck else "poubelle en feu"


func _ready() -> void:
	name = "Feu"
	from_wreck = wreck != null
	if not from_wreck:
		var bin := MeshInstance3D.new()
		bin.name = "Poubelle"
		bin.mesh = bin_mesh()
		add_child(bin)
	_flames = Incident.flames(28 if from_wreck else 22)
	_flames.position = Vector3(0, 1.0 if from_wreck else 0.95, 0)
	add_child(_flames)
	_flames.emitting = true
	_smoke = Incident.smoke()
	_smoke.position = Vector3(0, 1.8, 0)
	add_child(_smoke)
	_smoke.emitting = true


func parking_spot() -> Vector3:
	return global_position


func tick(delta: float) -> void:
	super(delta)
	if from_wreck and is_instance_valid(wreck):
		global_position = wreck.global_position
	match phase:
		Phase.BURNING:
			if crew.is_empty() and has_responder() and responder.arrived():
				unload_crew()
				phase = Phase.WALK
			elif age > BURN_OUT:
				_put_out()
				phase = Phase.GONE
				finished = true
		Phase.WALK:
			var ready := true
			for i in crew.size():
				var v: CharacterVisual = crew[i]["visual"]
				if not walk(v, _spray_spot(i), Incident.WALK * 1.4, delta):
					ready = false
			if ready:
				for i in crew.size():
					var v: CharacterVisual = crew[i]["visual"]
					Incident.face(v, global_position - v.global_position)
					v.set_pose(CharacterVisual.Pose.AIM_TWO)
					_jets.append(_jet(v))
				phase = Phase.SPRAY
				_timer = SPRAY_TIME
		Phase.SPRAY:
			_timer -= delta
			for w: Dictionary in crew:
				(w["visual"] as CharacterVisual).animate(delta, 0.0)
			strength = clampf(_timer / SPRAY_TIME, 0.0, 1.0)
			_flames.scale_amount_max = 1.4 * strength + 0.05
			_flames.scale_amount_min = 0.6 * strength
			if _timer <= 0.0:
				_put_out()
				for j in _jets:
					j.emitting = false
				for w: Dictionary in crew:
					(w["visual"] as CharacterVisual).set_pose(CharacterVisual.Pose.NONE)
				phase = Phase.BACK
		Phase.BACK:
			if board_crew(delta):
				send_back()
				phase = Phase.GONE
				finished = true


## Où se tient le pompier `i` : entre le camion et le feu, côte à côte.
func _spray_spot(i: int) -> Vector3:
	var from := responder.vehicle.global_position if has_responder() else global_position + Vector3(6, 0, 0)
	var dir := from - global_position
	dir.y = 0.0
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0, dir.x) * (1.0 if i == 0 else -1.0)
	return global_position + dir * SPRAY_FROM + side * 1.0


## Le jet d'une lance : gouttes blanches tirées vers le feu, qui retombent.
func _jet(v: CharacterVisual) -> CPUParticles3D:
	var j := jet_particles()
	add_child(j)
	j.top_level = true
	var hand := v.global_position + Vector3(0, 1.15, 0) + (-v.global_basis.z) * 0.5
	j.global_position = hand
	aim_jet(j, global_position + Vector3(0, 0.9, 0) - hand)
	j.emitting = true
	return j


## Le jet tiré dans la direction `to` (du monde), un peu au-dessus (il retombe).
static func aim_jet(j: CPUParticles3D, to: Vector3) -> void:
	var d := to
	d.y += to.length() * 0.18
	j.direction = d.normalized()
	j.initial_velocity_min = clampf(to.length() * 0.85 + 3.0, 8.0, 18.0)
	j.initial_velocity_max = j.initial_velocity_min * 1.15


## Les gouttes d'une lance (à poser, orienter avec `aim_jet`, puis allumer).
static func jet_particles() -> CPUParticles3D:
	var j := VehicleModel.build_wheel_particles()
	j.name = "Lance"
	j.amount = 36
	ParticleBuffer.blank(j)
	j.lifetime = 0.7
	j.spread = 4.0
	j.initial_velocity_min = 8.0
	j.initial_velocity_max = 9.5
	j.gravity = Vector3(0, -9.8, 0)
	j.damping_min = 0.0
	j.damping_max = 0.0
	j.scale_amount_min = 0.25
	j.scale_amount_max = 0.5
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.85, 0.95, 1.0, 0.9), Color(0.7, 0.85, 1.0, 0.0)])
	j.color_ramp = ramp
	return j


func _put_out() -> void:
	strength = 0.0
	_flames.emitting = false
	_smoke.emitting = false
	var steam := Incident.smoke(true)
	steam.amount = 10
	ParticleBuffer.blank(steam)
	steam.position = Vector3(0, 1.2, 0)
	add_child(steam)
	steam.emitting = true


## Poubelle de rue en tôle verte, couvercle de travers, ordures qui débordent.
static func bin_mesh() -> ArrayMesh:
	if _bin_mesh == null:
		var kit := MeshKit.new()
		var green := Color(0.18, 0.32, 0.2)
		kit.add_cylinder(0.32, 0.36, 0.85, 10, Transform3D(Basis.IDENTITY, Vector3(0, 0.425, 0)), green, true, Color(0.08, 0.06, 0.05))
		kit.add_cylinder(0.37, 0.37, 0.05, 10, Transform3D(Basis.IDENTITY, Vector3(0, 0.86, 0)), green.darkened(0.3))
		kit.add_cylinder(0.36, 0.36, 0.04, 10, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(0, 0.6, 0.42)), green.lightened(0.1))
		for k in 4:
			kit.add_box(Vector3(0.2, 0.1, 0.16), Transform3D(Basis(Vector3.UP, k), Vector3(-0.1 + 0.07 * k, 0.9, -0.08 + 0.05 * k)),
					[Color(0.1, 0.1, 0.1), Color(0.75, 0.6, 0.4), Color(0.85, 0.85, 0.8), Color(0.6, 0.15, 0.1)][k])
		_bin_mesh = kit.commit(MeshKit.vertex_color_material(0.7))
	return _bin_mesh
