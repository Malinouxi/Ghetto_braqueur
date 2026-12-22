class_name StepSmash
extends MissionStep
## Raser une haie au volant (Cabines 4/6, « La haie » de Mamie Paulette) :
## la haie trop haute d'un voisin déborde sur le trottoir, devant le muret
## d'un pavillon (le plus proche du lieu `place`, à au moins `min_distance`
## m). Chaque bout de haie touché par un véhicule qui roule à plus de
## `min_speed` m/s part en feuilles. À pied, rien à faire : il faut un engin.
## `cart_model` : un engin prêté, garé près du lieu (la « tondeuse » de
## Mamie : sa voiturette de golf), retenu sous `cart_tag`.

@export var place := ""
@export var min_distance := 25.0
@export var min_speed := 3.0
## Au plus tant de bouts de haie (1,5 m chacun).
@export var max_segments := 8
@export var done_toast := "Haie rasée : %d / %d"
@export var cart_model: VehicleData
@export var cart_tag: StringName = &"tondeuse"
@export var cart_paint := Color(0, 0, 0, 0)

const SEGMENT := 1.5
const HEIGHT := 2.3
const DEPTH := 0.9
## Distance du muret au milieu de la haie (sur le trottoir, m).
const FROM_WALL := 0.85
const GREEN := Color(0.16, 0.36, 0.12)

static var _mesh: ArrayMesh


func begin(run: MissionRun) -> void:
	var map := run.world().map if run.world() else null
	var at := run.resolve(place)
	if cart_model and run.vehicle(cart_tag) == null:
		run.spawn_parked(cart_tag, cart_model, at, 8.0, cart_paint)
	var spots := hedge_spots(map, at, min_distance, max_segments)
	var segments: Array = []
	var root := Node3D.new()
	root.name = "Haie"
	run.missions.add_child(root)
	run.add_prop(root)
	for xform: Transform3D in spots:
		var m := MeshInstance3D.new()
		m.mesh = hedge_mesh()
		m.visibility_range_end = 160.0
		m.transform = xform
		root.add_child(m)
		segments.append(m)
	run.vars["haie"] = segments
	run.vars["haie_rasee"] = 0


## Les bouts de haie (repères : origine au pied, +Z vers la rue) devant le
## muret du pavillon le plus proche de `at` (au moins `min_d` m), sur le
## trottoir, de part et d'autre du portillon.
static func hedge_spots(map: IslandMap, at: Vector3, min_d: float, most: int) -> Array:
	var out: Array = []
	if map == null:
		return out
	var best := -1
	var best_d := INF
	for i in map.pavilions.size():
		var garden: IslandMap.Garden = map.gardens[int(map.pavilions[i]["garden"])]
		if garden.half_width < 4.0:
			continue
		var d := Vector2(garden.gate.x - at.x, garden.gate.z - at.z).length()
		if d >= min_d and d < best_d:
			best_d = d
			best = i
	if best < 0:
		return out
	var garden: IslandMap.Garden = map.gardens[int(map.pavilions[best]["garden"])]
	var house: IslandMap.Building = map.buildings[garden.building]
	var frame := garden.frame(house)
	var z := house.size.z * 0.5 + garden.depth + FROM_WALL
	var x := -garden.half_width + SEGMENT * 0.5
	while x <= garden.half_width - SEGMENT * 0.5 and out.size() < most:
		if absf(x) > StreetInfra.GATE * 0.5 + SEGMENT * 0.5:
			var p := frame * Vector3(x, 0.0, z)
			if map.road_clearance_at(p.x, p.z).x > 0.3:
				p.y = map.height_at(p.x, p.z)
				out.append(Transform3D(frame.basis, p))
		x += SEGMENT
	return out


## Un bout de haie taillé au carré... sauf le dessus, qui déborde.
static func hedge_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var kit := MeshKit.new()
	kit.add_box(Vector3(SEGMENT, HEIGHT, DEPTH), Transform3D(Basis.IDENTITY, Vector3(0, HEIGHT * 0.5, 0)), GREEN)
	kit.add_box(Vector3(SEGMENT * 0.98, 0.25, DEPTH * 1.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0)), GREEN.darkened(0.35))
	for k in 3:
		var bump := Vector3((k - 1) * 0.5, HEIGHT + 0.12 + (k % 2) * 0.08, 0.05 * (k - 1))
		kit.add_box(Vector3(0.55, 0.35, DEPTH * 0.8), Transform3D(Basis(Vector3.UP, 0.3 * k), bump), GREEN.lightened(0.12))
	# Une branche rebelle, côté rue.
	kit.add_box(Vector3(0.12, 0.5, 0.5), Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(0.3, HEIGHT - 0.2, DEPTH * 0.6)), GREEN.lightened(0.05))
	_mesh = kit.commit(MeshKit.vertex_color_material(0.9))
	return _mesh


func _segments(run: MissionRun) -> Array:
	return run.vars.get("haie", [])


func remaining(run: MissionRun) -> int:
	var n := 0
	for m: Variant in _segments(run):
		if is_instance_valid(m) and (m as Node3D).visible:
			n += 1
	return n


func tick(run: MissionRun, _delta: float) -> Result:
	var all := _segments(run)
	if all.is_empty():
		run.fail_reason = "Pas de haie à raser par ici."
		return Result.FAILED
	var p := run.player()
	var v := p.vehicle if p else null
	if v and v.linear_velocity.length() >= min_speed:
		var inverse := v.global_transform.affine_inverse()
		var half := v.data.body_size * 0.5
		for m: Variant in all:
			if not is_instance_valid(m) or not (m as Node3D).visible:
				continue
			var seg := m as Node3D
			var local := inverse * (seg.global_position + Vector3.UP * 0.8)
			if absf(local.x) < half.x + DEPTH * 0.6 and absf(local.z) < half.z + SEGMENT * 0.5 and absf(local.y) < 2.5:
				smash(run, seg)
	return Result.DONE if remaining(run) == 0 else Result.RUNNING


## Un bout de haie part en feuilles.
func smash(run: MissionRun, seg: Node3D) -> void:
	seg.visible = false
	var leaves := VehicleModel.build_wheel_particles()
	leaves.name = "Feuilles"
	leaves.amount = 26
	ParticleBuffer.blank(leaves)
	leaves.lifetime = 1.4
	leaves.one_shot = true
	leaves.explosiveness = 0.9
	leaves.spread = 70.0
	leaves.direction = Vector3.UP
	leaves.initial_velocity_min = 2.0
	leaves.initial_velocity_max = 5.0
	leaves.gravity = Vector3(0, -4.0, 0)
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(SEGMENT * 0.5, HEIGHT * 0.4, DEPTH * 0.5)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([GREEN.lightened(0.2), GREEN, Color(GREEN, 0.0)])
	leaves.color_ramp = ramp
	seg.get_parent().add_child(leaves)
	leaves.global_position = seg.global_position + Vector3.UP * HEIGHT * 0.5
	leaves.emitting = true
	var sound := AudioStreamPlayer3D.new()
	sound.stream = SoundKit.get_sound(&"crac")
	sound.unit_size = 6.0
	seg.get_parent().add_child(sound)
	sound.global_position = seg.global_position
	sound.play()
	var total := _segments(run).size()
	if not done_toast.is_empty():
		EventBus.toast_requested.emit(done_toast % [total - remaining(run), total])


func objective(run: MissionRun) -> String:
	var total := _segments(run).size()
	return "%s (%d / %d)" % [text, total - remaining(run), total] if total > 0 else text


func target(run: MissionRun) -> Vector3:
	var her := run.actor_position()
	var best := Vector3.INF
	for m: Variant in _segments(run):
		if not is_instance_valid(m) or not (m as Node3D).visible:
			continue
		var at := (m as Node3D).global_position
		if best == Vector3.INF or at.distance_to(her) < best.distance_to(her):
			best = at
	return best


func target_radius(_run: MissionRun) -> float:
	return 2.0
