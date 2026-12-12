class_name Emergencies
extends Node3D
## Les urgences de Puerto Ghetto (jalon « Vie », étape 4) : de temps en temps,
## quelque chose arrive pas loin de l'héroïne mais hors de sa vue (entre
## `NEAR` et `FAR` m) : une poubelle qui flambe, un malaise sur le trottoir, un
## contrôle de police contre un mur. Les pompiers et l'ambulance viennent de
## plus loin (`ResponderCar`), sirène hurlante, par les routes. Ce qu'elle fait
## elle-même compte aussi : une voiture qui saute (son épave brûle), un passant
## qu'elle laisse à terre.

const NEAR := 40.0
const FAR := 90.0
## Entre deux urgences au hasard (s).
const EVERY := Vector2(70.0, 160.0)
const FIRST := 45.0
## Délai de l'appel (le témoin compose le numéro).
const CALL_DELAY := 5.0
## D'où partent les secours (m d'elle).
const RESPONDER_NEAR := 110.0
const RESPONDER_FAR := 190.0
## Au plus, en même temps.
const MAX_INCIDENTS := 3
## Une urgence finie disparaît hors de sa vue, ou au-delà de cette distance.
const FORGET := 140.0
## Les coups de feu à moins de ça dispersent un contrôle de police.
const DISTURB := 30.0
## Part des passants tués par elle qu'une ambulance vient chercher.
const BODY_PICKUP := 0.5
## Urgences au hasard : [type, poids le jour, poids la nuit].
const KINDS := [[&"feu", 0.35, 0.4], [&"malaise", 0.4, 0.25], [&"bagarre", 0.25, 0.45]]
## Les petites histoires (`StreetStory`, étape 5) : entre deux, la première,
## au plus en même temps. Le jour seulement pour le mariage et le tournage.
const STORY_EVERY := Vector2(80.0, 170.0)
const STORY_FIRST := 25.0
const MAX_STORIES := 2
const DAY_STORIES: Array[StringName] = [&"mariage", &"tournage"]

var map: IslandMap
var traffic: Traffic
var pedestrians: Pedestrians
var pickups: Pickups
var target: Node3D
var incidents: Array[Incident] = []
## Débrayé (tests, menu Debug).
var auto := true
var _next := FIRST
var _next_story := STORY_FIRST
var _calls := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "Urgences"
	_rng.randomize()
	EventBus.stimulus_emitted.connect(_on_stimulus)
	EventBus.vehicle_exploded.connect(_on_vehicle_exploded)


func _exit_tree() -> void:
	if EventBus.stimulus_emitted.is_connected(_on_stimulus):
		EventBus.stimulus_emitted.disconnect(_on_stimulus)
	if EventBus.vehicle_exploded.is_connected(_on_vehicle_exploded):
		EventBus.vehicle_exploded.disconnect(_on_vehicle_exploded)


func _process(delta: float) -> void:
	var here := target.global_position if target else Vector3.ZERO
	var camera := get_viewport().get_camera_3d()
	for inc: Incident in incidents.duplicate():
		inc.tick(delta)
		_dispatch(inc, delta, camera)
		var d := inc.global_position.distance_to(here)
		var hidden := camera == null or not camera.is_position_in_frustum(inc.global_position + Vector3.UP)
		if (inc.finished and (hidden or d > FORGET)) or (d > FORGET * 1.6 and hidden):
			remove(inc)
	if not auto or target == null:
		return
	_next_story -= delta
	if _next_story <= 0.0:
		_next_story = _rng.randf_range(STORY_EVERY.x, STORY_EVERY.y)
		if story_count() < MAX_STORIES:
			start(pick_story(DayNight.night > 0.5), camera)
	_next -= delta
	if _next > 0.0:
		return
	_next = _rng.randf_range(EVERY.x, EVERY.y)
	if incidents.size() - story_count() >= MAX_INCIDENTS:
		return
	start(pick_kind(DayNight.night > 0.5, GameState.wanted.stars if GameState.wanted else 0), camera)


## Le type d'urgence tiré au sort (pas de contrôle de police si elle est déjà
## recherchée : les agents ont mieux à faire).
func pick_kind(night: bool, stars: int) -> StringName:
	var total := 0.0
	for k: Array in KINDS:
		if k[0] == &"bagarre" and stars > 0:
			continue
		total += float(k[2] if night else k[1])
	var roll := _rng.randf() * total
	for k: Array in KINDS:
		if k[0] == &"bagarre" and stars > 0:
			continue
		roll -= float(k[2] if night else k[1])
		if roll <= 0.0:
			return k[0]
	return &"feu"


func story_count() -> int:
	var n := 0
	for inc in incidents:
		if inc is StreetStory:
			n += 1
	return n


## L'histoire tirée au sort (pas de mariage ni de tournage la nuit).
func pick_story(night: bool) -> StringName:
	var pool: Array[StringName] = []
	for k in StreetStory.KINDS:
		if night and k in DAY_STORIES:
			continue
		pool.append(k)
	return pool[_rng.randi() % pool.size()]


## Lance une urgence (ou une histoire, `StreetStory.KINDS`) de type `kind` hors de la vue de `camera` (null : où que
## ce soit, `at` imposé si donné). Renvoie l'urgence, ou null.
func start(kind: StringName, camera: Camera3D, at := Vector3.INF) -> Incident:
	var here := target.global_position if target else Vector3.ZERO
	var inc: Incident
	match kind:
		&"feu":
			var spot := at if at != Vector3.INF else _sidewalk_spot(here, camera, 0.6)
			if spot == Vector3.INF:
				return null
			inc = FireIncident.new()
			inc.position = spot
		&"malaise":
			var spot := at if at != Vector3.INF else _sidewalk_spot(here, camera, 1.6)
			if spot == Vector3.INF:
				return null
			inc = MedicalIncident.new()
			inc.position = spot
		&"bagarre":
			var point := _wall_point(here, camera, at)
			if point == null:
				return null
			var arrest := ArrestIncident.new()
			arrest.position = point.position
			arrest.facing = point.yaw
			arrest.heroine = target
			inc = arrest
		_:
			if not kind in StreetStory.KINDS:
				return null
			var spot := at if at != Vector3.INF else _sidewalk_spot(here, camera, 1.4)
			if spot == Vector3.INF:
				return null
			var story := StreetStory.new()
			story.kind = kind
			story.position = spot
			story.heroine = target
			story.pickups = pickups
			inc = story
	_adopt(inc)
	return inc


func _adopt(inc: Incident) -> void:
	inc.map = map
	inc.traffic = traffic
	inc.pedestrians = pedestrians
	add_child(inc)
	incidents.append(inc)
	_calls[inc] = CALL_DELAY


func remove(inc: Incident) -> void:
	incidents.erase(inc)
	_calls.erase(inc)
	if inc.has_responder():
		inc.responder.crew_out = false
		# Oublié en route (elle est partie loin) : il rentre, la circulation
		# le fera disparaître.
		if inc.responder.task != ResponderCar.Task.LEAVING:
			inc.send_back()
	inc.queue_free()


## Envoie le véhicule de secours une fois l'appel passé.
func _dispatch(inc: Incident, delta: float, camera: Camera3D) -> void:
	if inc.finished or inc.responder_file() == "" or inc.has_responder():
		return
	if inc.responder != null:
		# Le véhicule est perdu (volé, trop loin) avant d'arriver : un autre.
		inc.responder = null
		_calls[inc] = CALL_DELAY * 2.0
	_calls[inc] = float(_calls.get(inc, 0.0)) - delta
	if float(_calls[inc]) > 0.0:
		return
	_calls[inc] = 4.0
	send_responder(inc, RESPONDER_NEAR, RESPONDER_FAR, camera)


## Fait partir le véhicule d'`inc` d'un point de route entre `near` et `far`
## d'elle (hors de la vue de `camera`). Vrai s'il est parti.
func send_responder(inc: Incident, near: float, far: float, camera: Camera3D) -> bool:
	if traffic == null:
		return false
	var spot := traffic.find_spawn(near, far, camera, inc.global_position - (target.global_position if target else Vector3.ZERO))
	if spot.is_empty():
		return false
	var data := VehicleCatalog.service(inc.responder_file())
	var car := ResponderCar.new()
	var look := CharacterLook.random(inc.crew_style(), _rng)
	var v := traffic.add_car(car, data, look, spot[0], spot[1], 1 if _rng.randf() < 0.5 else -1)
	v.set_meta(&"service", StringName(inc.responder_file()))
	car.go(_curb_goal(inc.parking_spot()))
	inc.attach_responder(car)
	return true


## Où le véhicule s'arrête : sur la chaussée la plus proche de l'urgence.
func _curb_goal(p: Vector3) -> Vector3:
	var best := p
	var best_c := map.road_clearance_at(p.x, p.z).x
	for k in 16:
		var a := TAU * k / 16.0
		for r: float in [3.0, 6.0, 9.0]:
			var q := p + Vector3(cos(a), 0, sin(a)) * r
			var c := map.road_clearance_at(q.x, q.z).x
			if c < best_c:
				best_c = c
				best = q
		if best_c <= 0.0:
			break
	return best


## Un point de trottoir entre NEAR et FAR d'elle, hors de la vue de `camera`,
## à `margin` m du bord de la chaussée (sur le trottoir), ou INF.
func _sidewalk_spot(here: Vector3, camera: Camera3D, margin: float) -> Vector3:
	if traffic == null:
		return Vector3.INF
	for attempt in 6:
		var spot := traffic.find_spawn(NEAR, FAR, camera)
		if spot.is_empty():
			continue
		var road := map.roads[spot[0]]
		var pose: Array = traffic.lane_pose(spot[0], 1, 0, spot[1])
		var t: Vector3 = pose[1]
		var center: Vector3 = pose[0]
		var right := Vector3(-t.z, 0, t.x)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		# Du centre de la route vers le bord, puis sur le trottoir.
		var lanes: Array = traffic._lanes(spot[0])
		var mid := center - right * float(lanes[0])
		var at := mid + right * side * (road.half_width + margin)
		if not map.is_land(at.x, at.z) or map.road_clearance_at(at.x, at.z).x < margin * 0.5:
			continue
		if camera and camera.is_position_in_frustum(at + Vector3.UP):
			continue
		at.y = map.walk_height_at(at.x, at.z)
		return at
	return Vector3.INF


## Un mur où s'adosser (points « mur » de StreetLife) libre, entre NEAR et FAR
## d'elle et hors de sa vue ; près de `at` s'il est donné.
func _wall_point(here: Vector3, camera: Camera3D, at: Vector3) -> IslandMap.ScenarioPoint:
	var best: IslandMap.ScenarioPoint = null
	var best_d := INF
	for p in map.scenario_points:
		if p.kind != &"mur" and p.kind != &"perron":
			continue
		var ref: Vector3 = here if at == Vector3.INF else at
		var d := p.position.distance_to(ref)
		if at == Vector3.INF:
			if d < NEAR or d > FAR:
				continue
			if camera and camera.is_position_in_frustum(p.position + Vector3.UP):
				continue
			d = _rng.randf()
		if d < best_d:
			best_d = d
			best = p
	return best


func _on_stimulus(kind: StringName, origin: Vector3, _radius: float, source: Node) -> void:
	if kind == &"coup_de_feu" or kind == &"agression" or kind == &"mort":
		for inc: Incident in incidents.duplicate():
			if inc.global_position.distance_to(origin) < DISTURB:
				inc.disturb(origin)
	if kind == &"mort" and source is Pedestrian and target:
		if origin.distance_to(target.global_position) > FAR * 1.5 or _rng.randf() > BODY_PICKUP:
			return
		for inc in incidents:
			if inc is MedicalIncident:
				return
		var med := MedicalIncident.new()
		med.position = origin
		med.set_body(source as Pedestrian)
		_adopt(med)
		_calls[med] = CALL_DELAY * 3.0


func _on_vehicle_exploded(vehicle: Node3D) -> void:
	if target == null or not vehicle is Vehicle or vehicle.global_position.distance_to(target.global_position) > FAR * 1.6:
		return
	for inc in incidents:
		if inc is FireIncident and (inc as FireIncident).from_wreck and is_instance_valid((inc as FireIncident).wreck) \
				and (inc as FireIncident).wreck == vehicle:
			return
	var fire := FireIncident.new()
	fire.wreck = vehicle as Vehicle
	fire.position = vehicle.global_position
	_adopt(fire)
