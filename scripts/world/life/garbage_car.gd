class_name GarbageCar
extends TrafficCar
## Le camion poubelle (jalon « Vie », étape 3) : un camion de la circulation
## (sur rails) qui fait sa tournée. Tous les `STOP_EVERY` mètres, il s'arrête
## le long du trottoir ; les deux éboueurs descendent du marchepied, vont
## chercher les sacs posés au bord, les jettent dans la gueule de la benne,
## remontent ; la benne compacte (la trémie se lève, le vérin geint), et il
## repart. Volable comme un autre (les éboueurs s'enfuient alors, comme au
## moindre choc).

enum Phase { RIDE, OUT, PICK, BACK, THROW, CLIMB, DONE }

## Distance entre deux arrêts (m).
const STOP_EVERY := Vector2(45.0, 85.0)
## À cette distance de l'arrêt, les sacs sont posés sur le trottoir.
const BAGS_AHEAD := 35.0
const WALK_SPEED := 1.9
const PICK_TIME := 0.7
const THROW_TIME := 0.5
const COMPACT_TIME := SoundKit.COMPACTOR_TIME
## Angle de la trémie au plus haut (vers l'arrière).
const HOPPER_LIFT := -0.75
## Le bord du trottoir, au-delà du bord de la voie (m).
const CURB_OUT := 0.9

static var _bag_mesh: ArrayMesh

## Les éboueurs : [{visual, look, side, phase, timer, bag}] (bag : son sac).
var crew: Array = []
## Distance restante jusqu'à l'arrêt.
var to_stop := 60.0
## Arrêté pour la collecte.
var collecting := false
var compact_left := 0.0
## Sacs posés pour le prochain arrêt.
var bags: Array[Node3D] = []
var stops_done := 0
var _rng := RandomNumberGenerator.new()
var _compactor: AudioStreamPlayer3D


func setup(new_traffic: Traffic, new_vehicle: Vehicle, new_look: CharacterLook) -> void:
	super(new_traffic, new_vehicle, new_look)
	_rng.randomize()
	to_stop = _rng.randf_range(STOP_EVERY.x * 0.5, STOP_EVERY.y)
	for side: float in [-1.0, 1.0]:
		var worker_look := CharacterLook.random(&"eboueur", _rng)
		var v := CharacterVisual.new()
		v.name = "Eboueur"
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.visibility_range_end = 80.0
		vehicle.seat_parent().add_child(v)
		v.setup(worker_look)
		v.position = VehicleModel.garbage_step(vehicle.data, side)
		crew.append({"visual": v, "look": worker_look, "side": side, "phase": Phase.RIDE, "timer": 0.0, "bag": null})
	_compactor = AudioStreamPlayer3D.new()
	_compactor.name = "Compacteur"
	_compactor.stream = SoundKit.get_sound(&"compacteur")
	_compactor.unit_size = 8.0
	_compactor.max_distance = 70.0
	vehicle.add_child(_compactor)


func step_rail(delta: float) -> void:
	if crew.is_empty():
		stop_gap = INF
		super(delta)
		return
	if collecting:
		stop_gap = 0.0
		super(delta)
		_collect(delta)
		return
	# Pas d'arrêt dans un carrefour ni juste avant : on le repousse.
	if in_junction or distance_to_end() < to_stop + 12.0:
		to_stop = maxf(to_stop, 14.0)
		if in_junction:
			stop_gap = INF
	stop_gap = to_stop + MIN_GAP if not in_junction else INF
	if bags.is_empty() and to_stop < BAGS_AHEAD and not in_junction and distance_to_end() > to_stop + 12.0:
		_drop_bags()
	var before := speed
	super(delta)
	to_stop -= (before + speed) * 0.5 * delta
	if to_stop < 2.5 and speed < 0.3 and not in_junction:
		_start_collecting()


## Le côté du trottoir (droite du camion) et l'endroit où se garer.
func _curb_point(ahead: float) -> Vector3:
	var a := point_ahead(ahead)
	var b := point_ahead(ahead + 1.0)
	var t := (b - a)
	t.y = 0.0
	t = t.normalized()
	var right := Vector3(-t.z, 0.0, t.x)
	var lanes: Array = traffic._lanes(road)
	var lane_off: float = lanes[mini(lane, lanes.size() - 1)]
	var hw: float = traffic.map.roads[road].half_width
	var p := a + right * (hw - lane_off + CURB_OUT)
	p.y = traffic.map.walk_height_at(p.x, p.z)
	return p


## Un à trois sacs sur le trottoir, à hauteur de l'arrière du camion à l'arrêt.
func _drop_bags() -> void:
	var count := _rng.randi_range(1, 3)
	var rear := to_stop - half_length() - rear_length() * 0.0
	for k in count:
		var p := _curb_point(rear + _rng.randf_range(-2.5, 2.5) + k * 0.6)
		var bag := MeshInstance3D.new()
		bag.name = "Sac"
		bag.mesh = bag_mesh()
		bag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bag.visibility_range_end = 70.0
		add_child(bag)
		bag.global_position = p
		bag.rotation.y = _rng.randf() * TAU
		bags.append(bag)


func _start_collecting() -> void:
	collecting = true
	speed = 0.0
	if bags.is_empty():
		_drop_bags()
	# Chaque éboueur prend un sac (le premier en prend deux s'il y en a trois).
	for i in crew.size():
		var w: Dictionary = crew[i]
		w["phase"] = Phase.OUT if i < bags.size() else Phase.DONE
		w["timer"] = 0.25 * i
		if w["phase"] == Phase.OUT:
			var v: CharacterVisual = w["visual"]
			v.reparent(self)


func _collect(delta: float) -> void:
	var busy := false
	for i in crew.size():
		if _step_worker(crew[i], i, delta):
			busy = true
	if busy:
		return
	if compact_left <= 0.0 and not bags.is_empty():
		# Un sac de reste (trois sacs) : on refait un tour.
		for i in crew.size():
			if i < bags.size():
				crew[i]["phase"] = Phase.OUT
				(crew[i]["visual"] as CharacterVisual).reparent(self)
		return
	if compact_left <= 0.0:
		compact_left = COMPACT_TIME
		_compactor.play()
	compact_left -= delta
	var hopper := vehicle.get_node_or_null(^"Modele/Benne") as Node3D
	if hopper:
		hopper.rotation.x = HOPPER_LIFT * sin(PI * clampf(1.0 - compact_left / COMPACT_TIME, 0.0, 1.0))
	if compact_left <= 0.0:
		if hopper:
			hopper.rotation.x = 0.0
		collecting = false
		compact_left = 0.0
		stops_done += 1
		to_stop = _rng.randf_range(STOP_EVERY.x, STOP_EVERY.y)
		for w: Dictionary in crew:
			w["phase"] = Phase.RIDE


## Fait avancer un éboueur ; vrai tant qu'il n'est pas remonté.
func _step_worker(w: Dictionary, index: int, delta: float) -> bool:
	var v: CharacterVisual = w["visual"]
	var phase: int = w["phase"]
	if phase == Phase.RIDE or phase == Phase.DONE:
		v.animate(delta, 0.0)
		return false
	w["timer"] = float(w["timer"]) - delta
	if float(w["timer"]) > 0.0 and phase == Phase.OUT:
		v.animate(delta, 0.0)
		return true
	var xf := vehicle.global_transform
	var side: float = w["side"]
	match phase:
		Phase.OUT:
			var bag := _bag_for(index)
			if bag == null:
				w["phase"] = Phase.CLIMB
				return true
			if _walk(v, bag.global_position, delta):
				w["phase"] = Phase.PICK
				w["timer"] = PICK_TIME
				v.set_pose(CharacterVisual.Pose.COWER)
		Phase.PICK:
			v.animate(delta, 0.0)
			if float(w["timer"]) <= 0.0:
				var bag := _bag_for(index)
				if bag:
					bags.erase(bag)
					bag.reparent(v, false)
					bag.position = Vector3(0.28 * side, 0.55, -0.1)
					w["bag"] = bag
				v.set_pose(CharacterVisual.Pose.NONE)
				w["phase"] = Phase.BACK
		Phase.BACK:
			var mouth := xf * (VehicleModel.garbage_mouth(vehicle.data) + Vector3(side * 0.35, 0.0, 0.55))
			mouth.y = traffic.map.walk_height_at(mouth.x, mouth.z)
			if _walk(v, mouth, delta):
				_face(v, xf * VehicleModel.garbage_mouth(vehicle.data) - v.global_position)
				w["phase"] = Phase.THROW
				w["timer"] = THROW_TIME
				v.set_pose(CharacterVisual.Pose.WAVE)
		Phase.THROW:
			v.animate(delta, 0.0)
			if float(w["timer"]) <= 0.0:
				var bag: Node3D = w["bag"]
				if is_instance_valid(bag):
					bag.queue_free()
				w["bag"] = null
				v.set_pose(CharacterVisual.Pose.NONE)
				w["phase"] = Phase.CLIMB
		Phase.CLIMB:
			var step := xf * VehicleModel.garbage_step(vehicle.data, side)
			var foot := Vector3(step.x, traffic.map.walk_height_at(step.x, step.z), step.z)
			if _walk(v, foot + xf.basis.z * 0.3, delta):
				v.reparent(vehicle.seat_parent())
				v.position = VehicleModel.garbage_step(vehicle.data, side)
				v.rotation = Vector3.ZERO
				w["phase"] = Phase.DONE
				return false
	return true


## Le sac que va chercher l'éboueur `index` (le plus proche de lui), ou null.
func _bag_for(index: int) -> Node3D:
	if bags.is_empty():
		return null
	var v: CharacterVisual = crew[index]["visual"]
	var best: Node3D = null
	var best_d := INF
	for k in bags.size():
		# Chacun le sien : le premier prend les sacs pairs, l'autre les impairs.
		if bags.size() > 1 and k % crew.size() != index:
			continue
		var d := bags[k].global_position.distance_to(v.global_position)
		if d < best_d:
			best_d = d
			best = bags[k]
	return best if best else bags[0]


## Un pas vers `target` ; vrai une fois arrivé.
func _walk(v: CharacterVisual, target: Vector3, delta: float) -> bool:
	var to := target - v.global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.35:
		v.animate(delta, 0.0)
		return true
	var step := minf(WALK_SPEED * delta, d)
	var p := v.global_position + to / d * step
	p.y = traffic.map.walk_height_at(p.x, p.z)
	v.global_position = p
	_face(v, to)
	v.animate(delta, WALK_SPEED)
	return false


static func _face(v: Node3D, dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		v.global_rotation = Vector3(0.0, atan2(-dir.x, -dir.z), 0.0)


## Les éboueurs sautent du camion et s'enfuient (vol, choc) ; les sacs restent.
func release_crew(danger: Vector3) -> void:
	for w: Dictionary in crew:
		var v: CharacterVisual = w["visual"]
		if is_instance_valid(v):
			var at := v.global_position
			at.y = traffic.map.walk_height_at(at.x, at.z)
			if v.get_parent() != self:
				# Du marchepied : il saute derrière le camion.
				at = vehicle.global_transform * (VehicleModel.garbage_step(vehicle.data, w["side"]) + Vector3(0, 0, 0.8))
				at.y = traffic.map.walk_height_at(at.x, at.z)
			traffic.driver_left(w["look"], at, v.global_rotation.y, danger, false)
			v.queue_free()
	crew.clear()
	collecting = false
	stop_gap = INF


func _leave_car(danger: Vector3, thrown: bool) -> void:
	release_crew(danger)
	super(danger, thrown)


func to_physics() -> void:
	if mode == Mode.RAIL:
		release_crew(vehicle.global_position)
	super()


## Sac poubelle noir noué (partagé).
static func bag_mesh() -> ArrayMesh:
	if _bag_mesh == null:
		var kit := MeshKit.new()
		var black := Color(0.06, 0.06, 0.07)
		kit.add_frustum(Vector2(0.24, 0.2), Vector2(0.2, 0.17), 0.0, 0.42, black, 0.0, 0.0)
		kit.add_frustum(Vector2(0.2, 0.17), Vector2(0.05, 0.05), 0.42, 0.55, black.lightened(0.05), 0.0, 0.0)
		kit.add_box(Vector3(0.1, 0.08, 0.04), Transform3D(Basis.IDENTITY, Vector3(0, 0.58, 0)), black)
		_bag_mesh = kit.commit(MeshKit.vertex_color_material(0.35))
	return _bag_mesh
