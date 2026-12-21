class_name Traffic
extends Node3D
## La circulation autour de l'héroïne.
##
## Les voitures roulent « sur rails » : leur position est calculée le long de
## leur voie (à droite), sans physique, ce qui ne coûte presque rien. Elles ne
## touchent ni les voitures garées ni entre elles ; seuls l'héroïne et les
## véhicules conduits les heurtent. Juste avant un choc, une voiture repasse
## en vraie physique (TrafficCar.to_physics) : la collision est réelle.
##
## Aux carrefours (3 routes ou plus), on réserve le passage : une seule
## direction d'arrivée à la fois, le plus ancien en attente d'abord.
##
## Le nombre de voitures dépend du quartier (ZoneData.traffic_density) et
## de l'heure (Commute : pointes du matin et du soir, rues vides la nuit sauf
## là où l'on sort) ; les modèles, de la richesse (comme les voitures garées).
## Aux heures de pointe, la plupart des voitures vont vers le travail (le
## matin) ou vers la maison (le soir) : `TrafficCar.commute_to`.

const MAX_CARS := 14
## Part des voitures gardée sous une averse (Weather.rain = 1).
const RAIN_TRAFFIC := 0.8
const SPAWN_NEAR := 70.0
const SPAWN_FAR := 165.0
const DESPAWN := 200.0
## En dessous de cette distance, on n'apparaît pas dans le champ de la caméra.
const HIDDEN_SPAWN := 130.0
const TICK := 0.5
const SAMPLE_STEP := 20.0
const GRID := 64.0
## Vitesse de croisière (m/s) par type de route.
const SPEEDS := {&"voie_rapide": 19.0, &"avenue": 14.0, &"route": 16.5, &"rue": 10.5, &"piste": 8.0}
## Décalage de chaque voie depuis l'axe de la route (m), à droite du sens de
## marche. Assez près du milieu pour passer à côté des voitures garées.
const LANES := {&"voie_rapide": [1.6, 3.4], &"avenue": [1.6, 3.4], &"route": [1.45], &"rue": [1.25], &"piste": [1.35]}
const TURN_SPEED := 6.0
## Ronds-points (jalon « Monde ») : vitesse sur l'anneau, voitures engagées à
## la fois, écart (s) entre deux entrées ; on entre et on sort de l'anneau à
## cet angle (rad) de la branche.
const RING_SPEED := 7.0
const RING_CAPACITY := 3
const RING_GAP := 1.3
const RING_MERGE := 0.45
const U_TURN_SPEED := 3.5
## Une voiture qui attend depuis si longtemps passe quand même (sur rails, elle
## traverse les autres : c'est la soupape contre les blocages).
const MAX_WAIT := 9.0
## Distance de prévention d'un choc (repasse en physique en dessous).
const CONTACT_MARGIN := 0.35
## Rayon dans lequel on cherche les obstacles devant une voiture (m).
const OBSTACLE_RANGE := 30.0
## Une dépanneuse sur deux emmène une voiture (en panne, en fourrière...).
const TOW_CARRY_CHANCE := 0.5
## Jalon « Monde » : on se rabat sur l'autre voie à moins de ça (m) d'un
## chantier ; on double une voiture plus lente que cette fraction de son
## allure à moins de `OVERTAKE_GAP` m ; voie libre sur ça derrière et devant.
const WORKS_MERGE := 45.0
const OVERTAKE_GAP := 18.0
const OVERTAKE_RATIO := 0.6
const LANE_CLEAR_BACK := 10.0
const LANE_CLEAR_FRONT := 14.0
## Sirène (police, ambulance, pompiers) derrière une voiture à moins de ça (m) :
## elle se range à droite et ralentit.
const YIELD_RANGE := 45.0
const YIELD_HOLD := 1.5

var map: IslandMap
var pedestrians: Pedestrians
## Temps de calcul moyen par image (ms), pour le menu de debug.
var cost_ms := 0.0

var _rng := RandomNumberGenerator.new()
var _catalog := {}
var _cars: Array[TrafficCar] = []
var _road_ok := PackedByteArray()
var _road_lanes: Array = []
## Nœud → [[route, commence_ici]].
var _node_roads := {}
## Carrefours réservés : nœud → voitures autorisées ; origine et date.
var _locks := {}
var _lock_origin := {}
var _lock_time := {}
var _waiting := {}
var _waiting_next := {}
var _by_track := {}
var _sample_road := PackedInt32Array()
var _sample_s := PackedFloat32Array()
var _sample_pos := PackedVector3Array()
var _sample_weight := PackedFloat32Array()
## Quartier de chaque échantillon (pour la densité selon l'heure).
var _sample_zone: Array[StringName] = []
## Centre de chaque quartier (moyenne de ses échantillons de route).
var _zone_centers := {}
var _sample_grid := {}
var _timer := 0.0
var _frame := 0
var _clock := 0.0
## Carrefours à feux qui marchent : nœud → Junction ; groupe de feux de chaque
## bout de tronçon (route * 2 + 1 si c'est son début).
var _signals := {}
## Ronds-points : nœud → Junction.
var _rings := {}
var _signal_groups := {}
var _player: Node3D
## Voies fermées par un chantier : Vector3i(tronçon, sens, voie) → [Roadworks.Site].
var _works := {}
## Véhicules dont la sirène hurle, et vite (vus à chaque image).
var _sirens: Array[Vehicle] = []
var _player_pos := Vector3.ZERO


func _ready() -> void:
	_rng.randomize()
	for path in VehicleCatalog.PATHS:
		_catalog[path.get_file().get_basename()] = load(path)
	_index_roads()
	EventBus.stimulus_emitted.connect(_on_stimulus)


## Voitures de la circulation ordinaire (sans la police).
func car_count() -> int:
	var n := 0
	for car in _cars:
		if car.mode != TrafficCar.Mode.GONE and not (car is PoliceCar):
			n += 1
	return n


func cars() -> Array[TrafficCar]:
	return _cars


## Après une téléportation : on retire tout et on remplit tout de suite.
func refresh_now() -> void:
	_update_player()
	for car in _cars.duplicate():
		if not car.vehicle.is_player_driven() and not car.vehicle.has_meta(&"mission"):
			_remove(car)
	var wanted := mini(_wanted_cars(), max_cars())
	for i in max_cars() * 3:
		if car_count() >= wanted:
			break
		_spawn(null, 35.0)


func _physics_process(delta: float) -> void:
	var started := Time.get_ticks_usec()
	_update_player()
	_frame += 1
	_clock += delta
	TrafficSignals.set_time(_clock)
	_timer -= delta
	if _timer <= 0.0:
		_timer = TICK
		_tick()
	_prevent_collisions(delta)
	_find_leaders()
	var obstacles := _gather_obstacles()
	if not _sirens.is_empty():
		for car in _cars:
			if car.mode == TrafficCar.Mode.RAIL and not car.in_junction:
				_check_sirens(car)
	var heroine := _heroine_on_foot()
	_waiting_next = {}
	for i in _cars.size():
		var car := _cars[i]
		if car.mode == TrafficCar.Mode.GONE:
			continue
		if heroine and car.mode == TrafficCar.Mode.RAIL:
			car.watch_heroine(_player_pos, heroine.velocity, delta)
		# Les obstacles ne sont regardés qu'une image sur trois (en décalé).
		if (_frame + i) % 3 == 0:
			_check_obstacles(car, obstacles)
		else:
			car.obstacle_gap -= car.speed * delta
		if car.mode == TrafficCar.Mode.RAIL:
			car.step_rail(delta)
		else:
			car.step_physics(delta)
	_waiting = _waiting_next
	cost_ms = lerpf(cost_ms, (Time.get_ticks_usec() - started) / 1000.0, 0.05)


func _update_player() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if _player:
		# Dans un intérieur : la rue reste vivante devant la porte.
		_player_pos = Interiors.surface(_player.global_position)


# --- Apparition et disparition ---------------------------------------------------

func _tick() -> void:
	for car in _cars.duplicate():
		if not is_instance_valid(car.vehicle):
			_cars.erase(car)
			continue
		# La police gère ses voitures (PoliceUnits) ; une mission, les siennes.
		if car.vehicle.is_player_driven() or car is PoliceCar or car.vehicle.has_meta(&"mission"):
			continue
		# Les secours en route ou sur place : seulement une fois repartis.
		if car is ResponderCar and (car as ResponderCar).task != ResponderCar.Task.LEAVING:
			continue
		if car.vehicle.global_position.distance_to(_player_pos) > DESPAWN:
			_remove(car)
	var wanted := mini(_wanted_cars(), max_cars())
	if car_count() < wanted:
		_spawn(get_viewport().get_camera_3d(), SPAWN_NEAR)


## Plafond de voitures autour d'elle à cette heure (plus haut aux pointes).
func max_cars() -> int:
	return Commute.max_cars(MAX_CARS, DayNight.clock)


func _wanted_cars() -> int:
	var total := 0.0
	var hour := DayNight.clock
	var factors := {}
	for idx in _grid_near(_player_pos, SPAWN_FAR):
		if _sample_pos[idx].distance_to(_player_pos) <= SPAWN_FAR:
			var zone := _sample_zone[idx]
			if not factors.has(zone):
				factors[zone] = Commute.density(zone, hour)
			total += _sample_weight[idx] * float(factors[zone])
	# Selon l'heure et le quartier (Commute) ; un peu moins sous la pluie.
	return roundi(total * lerpf(1.0, RAIN_TRAFFIC, Weather.rain))


## Où va une voiture qui part de `p` à cette heure : le centre du quartier de
## travail (le matin) ou de maison (le soir) le plus proche. [] hors des pointes.
func commute_goal(p: Vector3, hour: float) -> Array:
	var best: Array = []
	var best_d := INF
	for zone: StringName in Commute.goal_zones(hour):
		if not _zone_centers.has(zone):
			continue
		var c: Vector3 = _zone_centers[zone]
		var d := c.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = [c]
	return best


## Centre d'un quartier (moyenne de ses routes), ou Vector3.INF.
func zone_center(zone: StringName) -> Vector3:
	return _zone_centers.get(zone, Vector3.INF)


func _spawn(camera: Camera3D, near: float) -> bool:
	var candidates := _grid_near(_player_pos, SPAWN_FAR)
	if candidates.is_empty():
		return false
	for attempt in 8:
		var idx := candidates[_rng.randi() % candidates.size()]
		var p := _sample_pos[idx]
		var d := p.distance_to(_player_pos)
		if d < near or d > SPAWN_FAR:
			continue
		if camera and d < HIDDEN_SPAWN and camera.is_position_in_frustum(p + Vector3.UP):
			continue
		var road := _sample_road[idx]
		if not _track_free(road, _sample_s[idx], 18.0):
			continue
		# Près d'une frontière, la voiture vient peut-être du quartier d'à côté.
		var zone := map.mixed_zone_at(p.x, p.z, _rng)
		if zone == null or zone.vehicle_weights.is_empty():
			continue
		var model := zone.pick_vehicle(_rng)
		if not _catalog.has(model):
			continue
		var v := Vehicle.create(_catalog[model])
		v.paint = zone.pick_vehicle_color(_rng)
		add_child(v)
		var car := TrafficCar.new()
		var styles := zone.pedestrian_styles
		var style := StringName(styles[_rng.randi() % styles.size()]) if not styles.is_empty() else &"moyen"
		car.setup(self, v, CharacterLook.random(style, _rng))
		car.road = road
		car.dir = 1 if _rng.randf() < 0.5 else -1
		# Heure de pointe : la plupart vont dans le sens du flux.
		var goal := commute_goal(p, DayNight.clock)
		if not goal.is_empty():
			car.commute_to = goal[0]
			car.commuting = true
			var ahead: Vector3 = lane_pose(road, 1, 0, _sample_s[idx])[1]
			var toward := ahead.dot(car.commute_to - p) >= 0.0
			var with_flow := _rng.randf() < Commute.FLOW_SHARE
			car.dir = 1 if toward == with_flow else -1
			if not with_flow:
				car.commuting = false
		car.lane = 0 if _lanes(road).size() == 1 or _rng.randf() < 0.65 else 1
		car.s = _sample_s[idx]
		if lane_closed(road, car.dir, car.lane, car.s, 8.0):
			car.lane = 1 - car.lane
		car.temper = _rng.randf_range(0.85, 1.15)
		choose_next(car)
		car.cruise = cruise_speed(car)
		car.speed = car.cruise * 0.8
		car.step_rail(0.0)
		v.reset_physics_interpolation()
		_cars.append(car)
		if v.tow and _rng.randf() < TOW_CARRY_CHANCE:
			_tow_a_car(v, zone)
		return true
	return false


## Un point de route pour faire apparaître une voiture : entre `near` et `far`
## mètres de l'héroïne, hors de la vue de `camera` (si donnée), voie libre.
## `toward` (facultatif) : on préfère les points dans cette direction.
## Renvoie [tronçon, abscisse, position] ou [].
func find_spawn(near: float, far: float, camera: Camera3D, toward := Vector3.ZERO) -> Array:
	var candidates := _grid_near(_player_pos, far)
	if candidates.is_empty():
		return []
	var best: Array = []
	var best_score := -INF
	for attempt in 14:
		var idx := candidates[_rng.randi() % candidates.size()]
		var p := _sample_pos[idx]
		var d := p.distance_to(_player_pos)
		if d < near or d > far:
			continue
		if camera and camera.is_position_in_frustum(p + Vector3.UP):
			continue
		if not _track_free(_sample_road[idx], _sample_s[idx], 14.0):
			continue
		var score := _rng.randf()
		if toward != Vector3.ZERO:
			var to := p - _player_pos
			to.y = 0.0
			score += to.normalized().dot(toward.normalized()) * 2.0
		if score > best_score:
			best_score = score
			best = [_sample_road[idx], _sample_s[idx], p]
	return best


## Une dépanneuse de la circulation part avec une voiture du quartier accrochée.
func _tow_a_car(truck: Vehicle, zone: ZoneData) -> void:
	var data: VehicleData = null
	for attempt in 6:
		var candidate := _catalog.get(zone.pick_vehicle(_rng)) as VehicleData
		if candidate and VehicleCatalog.is_car(candidate):
			data = candidate
			break
	if data == null:
		data = _catalog.get("sedanita") as VehicleData
	if data == null:
		return
	var wreck := Vehicle.create(data)
	wreck.paint = zone.pick_vehicle_color(_rng)
	add_child(wreck)
	truck.tow.carry(wreck)


## Ajoute une voiture créée ailleurs (police) sur le tronçon `road`, en `at_s`,
## dans le sens `direction`. Le conducteur `car` est prêt (setup fait ici).
func add_car(car: TrafficCar, data: VehicleData, look: CharacterLook, road: int, at_s: float, direction: int) -> Vehicle:
	var v := Vehicle.create(data)
	add_child(v)
	car.setup(self, v, look)
	car.road = road
	car.dir = direction
	car.lane = 0
	car.s = at_s
	car.temper = 1.05
	choose_next(car)
	car.cruise = cruise_speed(car)
	car.speed = car.cruise * 0.8
	car.step_rail(0.0)
	v.reset_physics_interpolation()
	_cars.append(car)
	return v


## Un véhicule hors des routes (le quad de la police de la plage) : posé à
## `xform`, en physique dès le départ, sans tronçon (`road` = -1). Son
## conducteur le mène lui-même (BeachPatrol), jamais sur rails.
func add_free_car(car: TrafficCar, data: VehicleData, look: CharacterLook, xform: Transform3D) -> Vehicle:
	var v := Vehicle.create(data)
	v.transform = xform
	add_child(v)
	car.setup(self, v, look)
	car.road = -1
	car.mode = TrafficCar.Mode.PHYSICS
	car.speed = 0.0
	v.set_on_rails(false)
	v.reset_physics_interpolation()
	_cars.append(car)
	return v


## Vitesse réelle d'une voiture de la circulation : sur rails, elle n'a pas de
## vitesse physique (elle est posée à chaque image) ; on prend celle de sa voie.
static func car_velocity(car: TrafficCar) -> Vector3:
	var v := car.vehicle
	if v.on_rails:
		return -v.global_basis.z * car.speed
	return v.linear_velocity


## Où l'on roule sur la route (avec circulation) la plus proche de `p`, en
## allant vers `heading` : [type de route, décalage depuis l'axe (m, > 0 : à
## droite du sens de marche, la bonne voie), demi-largeur] ; [] hors de la
## chaussée ou en travers (carrefour, demi-tour).
func lane_side(p: Vector3, heading: Vector3) -> Array:
	var best := -1
	var best_d := INF
	for idx in _grid_near(p, SAMPLE_STEP):
		var d := _sample_pos[idx].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = idx
	if best < 0:
		return []
	var road := _sample_road[best]
	var r := map.roads[road]
	var pose: Array = IslandBuilder.road_point(r, project(road, p))
	var center: Vector3 = pose[0]
	var along: Vector3 = pose[1]
	along.y = 0.0
	var flat := Vector3(heading.x, 0.0, heading.z)
	if along.length_squared() < 0.0001 or flat.length_squared() < 0.0001:
		return []
	along = along.normalized()
	flat = flat.normalized()
	var alignment := flat.dot(along)
	if absf(alignment) < 0.8:
		return []
	var h := along * signf(alignment)
	var offset := (p - center).dot(Vector3(-h.z, 0.0, h.x))
	# Au-delà du bout de la voie (dans un carrefour) : pas de sens qui tienne.
	if absf(offset) > r.half_width or absf((p - center).dot(h)) > 3.0:
		return []
	return [r.type, offset, r.half_width]


## Retire une voiture (et son véhicule).
func remove_car(car: TrafficCar) -> void:
	_remove(car)


## La voie la plus proche de `p` dans le sens de `heading` :
## Vector3i(tronçon, sens, voie), ou x = -1.
func nearest_track(p: Vector3, heading: Vector3) -> Vector3i:
	var best := -1
	var best_d := INF
	for idx in _grid_near(p, GRID):
		var d := _sample_pos[idx].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = idx
	if best < 0:
		return Vector3i(-1, 1, 0)
	var road := _sample_road[best]
	var at := project(road, p)
	var forward: Vector3 = lane_pose(road, 1, 0, at)[1]
	var direction := 1 if forward.dot(heading) >= 0.0 else -1
	return Vector3i(road, direction, 0)


func _remove(car: TrafficCar) -> void:
	release_junction(car)
	_cars.erase(car)
	if is_instance_valid(car.vehicle):
		car.vehicle.queue_free()


## Personne sur ce tronçon à moins de `clearance` mètres de `s` ?
func _track_free(road: int, at_s: float, clearance: float) -> bool:
	for car in _cars:
		if car.mode != TrafficCar.Mode.GONE and car.road == road and absf(car.s - at_s) < clearance:
			return false
	return true


# --- Voies et carrefours (utilisé par TrafficCar) -----------------------------------

## Portion du tronçon où l'on roule (hors carrefours).
func drive_range(road: int) -> Vector2:
	var r := map.roads[road]
	return Vector2(r.trim_start, r.length() - r.trim_end)


func entry_s(road: int, dir: int) -> float:
	var range_s := drive_range(road)
	return range_s.x if dir > 0 else range_s.y


func end_node(road: int, dir: int) -> StringName:
	var r := map.roads[road]
	return r.to_node if dir > 0 else r.from_node


func _lanes(road: int) -> Array:
	return _road_lanes[road]


## Point de la voie et direction de marche : [position, direction].
func lane_pose(road: int, dir: int, lane: int, at_s: float) -> Array:
	var r := map.roads[road]
	var at: Array = IslandBuilder.road_point(r, at_s)
	var p: Vector3 = at[0]
	var d: Vector3 = (at[1] as Vector3) * dir
	var lanes := _lanes(road)
	var offset: float = lanes[clampi(lane, 0, lanes.size() - 1)]
	return [p + Vector3(-d.z, 0.0, d.x) * offset + Vector3.UP * IslandMap.ROAD_LIFT, d]


## Choisit le tronçon suivant au bout de la voie (tout droit plus souvent).
func choose_next(car: TrafficCar) -> void:
	var node := end_node(car.road, car.dir)
	var end_pose := lane_pose(car.road, car.dir, car.lane, entry_s(car.road, -car.dir))
	var heading: Vector3 = end_pose[1]
	var options: Array = []
	var weights: Array[float] = []
	for entry: Array in _node_roads.get(node, []):
		var other: int = entry[0]
		if other == car.road or _road_ok[other] == 0:
			continue
		var next_dir := 1 if entry[1] else -1
		var pose := lane_pose(other, next_dir, 0, entry_s(other, next_dir))
		var angle := heading.angle_to(pose[1])
		options.append([other, next_dir])
		var w := 3.0 if angle < 0.5 else (1.5 if angle < 2.3 else 0.3)
		# Qui va au travail ou rentre chez soi prend la route qui y mène.
		if car.commuting:
			var to_goal := car.commute_to - (end_pose[0] as Vector3)
			to_goal.y = 0.0
			if to_goal.length() > 1.0:
				w *= 1.0 + Commute.GOAL_PULL * maxf((pose[1] as Vector3).dot(to_goal.normalized()), 0.0)
		weights.append(w)
	if options.is_empty():
		# Cul-de-sac : demi-tour.
		car.next_road = car.road
		car.next_dir = -car.dir
	else:
		var pick: Array = options[_rng.rand_weighted(PackedFloat32Array(weights))]
		car.next_road = pick[0]
		car.next_dir = pick[1]
	var lanes := _lanes(car.next_road).size()
	car.next_lane = mini(car.lane, lanes - 1) if _rng.randf() < 0.8 else _rng.randi() % lanes
	var entry := lane_pose(car.next_road, car.next_dir, car.next_lane, entry_s(car.next_road, car.next_dir))
	car.junction_length = (end_pose[0] as Vector3).distance_to(entry[0])
	car.turn_angle = heading.angle_to(entry[1])


## Vitesse de passage du prochain carrefour.
func turn_speed(car: TrafficCar) -> float:
	if _rings.has(end_node(car.road, car.dir)):
		return RING_SPEED
	if car.next_road == car.road:
		return U_TURN_SPEED
	var angle := car.turn_angle
	return car.cruise if angle < 0.35 else lerpf(TURN_SPEED * 1.4, TURN_SPEED, clampf(angle / 1.6, 0.0, 1.0))


## Vitesse de croisière : celle de la route, selon le caractère du conducteur,
## sans dépasser ce que l'engin peut faire (voiturette de golf, scooter).
func cruise_speed(car: TrafficCar) -> float:
	# Route mouillée : on lève le pied (Weather.caution).
	# Aux heures de pointe, on se traîne (Commute.pace).
	var road := float(SPEEDS.get(map.roads[car.road].type, 10.0)) * car.temper * Weather.caution() * Commute.pace(DayNight.clock)
	return minf(road, car.vehicle.data.top_speed_kmh / 3.6 * 0.8)


## Peut-on s'engager dans le carrefour au bout de la voie ? Réserve le
## passage quand on approche (assez tôt pour freiner en douceur sinon).
## Heure des feux tricolores (secondes de circulation).
func signal_time() -> float:
	return _clock


## Feux d'un carrefour cassés (un poteau plié) : on y passe chacun son tour,
## comme aux feux en panne du ghetto ; réparés, ils comptent de nouveau.
func set_signals_working(j: IslandMap.Junction, working: bool) -> void:
	if working and j.has_signals() and not j.signal_broken:
		_signals[j.node] = j
	else:
		_signals.erase(j.node)


## Feu rouge devant la voiture (ou orange quand elle peut encore s'arrêter avant
## la ligne). Pas pour les sirènes, ni pour qui fuit une fusillade, ni pour qui
## a déjà passé la ligne ou s'est déjà engagé.
func red_light(car: TrafficCar, to_end: float) -> bool:
	if _signals.is_empty() or car.panic_time > 0.0 or car.vehicle.siren_on:
		return false
	var node := end_node(car.road, car.dir)
	var j: IslandMap.Junction = _signals.get(node)
	if j == null or (_locks.get(node, []) as Array).has(car):
		return false
	var before_line := to_end - car.half_length() - TrafficSignals.STOP_LINE
	if before_line < -0.5:
		return false
	var at_start := car.dir < 0
	var key := car.road * 2 + (1 if at_start else 0)
	if not _signal_groups.has(key):
		var away: Vector2 = TrafficSignals.arm_point(map.roads[car.road], at_start, TrafficSignals.POLE_AT)[1]
		_signal_groups[key] = j.signal_group(away)
	var state := TrafficSignals.state(_clock, j.signal_offset, _signal_groups[key])
	if state == TrafficSignals.GREEN:
		return false
	if state == TrafficSignals.AMBER:
		return before_line > car.speed * car.speed / (2.0 * TrafficCar.COMFORT_BRAKE)
	return true


func may_enter(car: TrafficCar, to_end: float) -> bool:
	var node := end_node(car.road, car.dir)
	if _node_roads.get(node, []).size() < 3 and not _rings.has(node):
		return true
	var holders: Array = _locks.get(node, [])
	if holders.has(car):
		return true
	var reserve_at := car.speed * car.speed / (2.0 * TrafficCar.COMFORT_BRAKE) + 8.0
	if to_end > reserve_at:
		return true
	if _rings.has(node):
		# Rond-point : on cède le passage à ceux qui y tournent déjà ; on
		# s'engage s'il reste de la place et que le dernier entré a pris de l'avance.
		var room := holders.size() < RING_CAPACITY and _clock - float(_lock_time.get(node, -99.0)) > RING_GAP
		if room or car.wait_time > MAX_WAIT:
			release_junction(car)
			holders.append(car)
			_locks[node] = holders
			_lock_time[node] = _clock
			car.junction_node = node
			return true
		return false
	var granted := false
	if car.wait_time > MAX_WAIT:
		granted = true
	elif holders.is_empty():
		# Le plus ancien en attente passe d'abord.
		var oldest: Array = _waiting.get(node, [])
		granted = oldest.is_empty() or oldest[0] == car or float(oldest[1]) <= car.wait_time + 0.3
	elif _lock_origin.get(node) == car.track() and _clock - float(_lock_time.get(node, 0.0)) < 3.0 and holders.size() < 4:
		# On suit la voiture de devant dans la foulée.
		granted = true
	if granted:
		release_junction(car)
		if holders.is_empty():
			_lock_origin[node] = car.track()
			_lock_time[node] = _clock
		holders.append(car)
		_locks[node] = holders
		car.junction_node = node
		return true
	var best: Array = _waiting_next.get(node, [])
	if best.is_empty() or float(best[1]) < car.wait_time:
		_waiting_next[node] = [car, car.wait_time]
	return false


func occupy_junction(car: TrafficCar, node: StringName) -> void:
	car.junction_node = node


func release_junction(car: TrafficCar) -> void:
	if car.junction_node == &"":
		return
	var holders: Array = _locks.get(car.junction_node, [])
	holders.erase(car)
	if holders.is_empty():
		_locks.erase(car.junction_node)
	car.junction_node = &""


## Trajectoire à travers le carrefour `node` : une courbe de Bézier, ou le
## tour de l'anneau d'un rond-point.
func junction_path(node: StringName, p0: Vector3, t0: Vector3, p3: Vector3, t3: Vector3) -> PackedVector3Array:
	var j: IslandMap.Junction = _rings.get(node)
	if j == null:
		return junction_curve(p0, t0, p3, t3)
	return ring_curve(j.position, j.ring_lane(), p0, t0, p3, t3)


## Autour d'un rond-point (centre `c`, voie à `r` m du centre) : on rejoint
## l'anneau, on tourne l'îlot à gauche (l'angle atan2(z, x) diminue), on sort.
static func ring_curve(c: Vector3, r: float, p0: Vector3, t0: Vector3, p3: Vector3, t3: Vector3) -> PackedVector3Array:
	var a_in := Vector2(p0.x - c.x, p0.z - c.z).angle() - RING_MERGE
	var a_out := Vector2(p3.x - c.x, p3.z - c.z).angle() + RING_MERGE
	var sweep := fposmod(a_in - a_out, TAU)
	if sweep < 0.3:
		sweep += TAU
	var y := (p0.y + p3.y) * 0.5
	var on_ring := func(a: float) -> Vector3: return Vector3(c.x + cos(a) * r, y, c.z + sin(a) * r)
	var tangent := func(a: float) -> Vector3: return Vector3(sin(a), 0.0, -cos(a))
	var points := junction_curve(p0, t0, on_ring.call(a_in), tangent.call(a_in))
	points.remove_at(points.size() - 1)
	var steps := maxi(ceili(sweep / 0.25), 2)
	for k in steps + 1:
		points.append(on_ring.call(a_in - sweep * k / steps))
	var out := junction_curve(on_ring.call(a_out), tangent.call(a_out), p3, t3)
	points.append_array(out.slice(1))
	return points


## Courbe de Bézier d'une voie à l'autre à travers un carrefour.
static func junction_curve(p0: Vector3, t0: Vector3, p3: Vector3, t3: Vector3) -> PackedVector3Array:
	var handle := maxf(p0.distance_to(p3) * 0.45, 1.5)
	if t0.dot(t3) < -0.5:
		handle = maxf(handle, 4.0)
	var p1 := p0 + t0 * handle
	var p2 := p3 - t3 * handle
	var points := PackedVector3Array()
	for i in 11:
		var t := i / 10.0
		var u := 1.0 - t
		points.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	return points


static func cumulative(points: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for i in range(1, points.size()):
		out.append(out[i - 1] + points[i - 1].distance_to(points[i]))
	return out


static func sample(points: PackedVector3Array, dist: PackedFloat32Array, d: float) -> Vector3:
	var n := dist.size()
	if d <= 0.0:
		var dir0 := (points[1] - points[0]).normalized() if n > 1 else Vector3.ZERO
		return points[0] + dir0 * d
	if d >= dist[n - 1]:
		var dir1 := (points[n - 1] - points[n - 2]).normalized() if n > 1 else Vector3.ZERO
		return points[n - 1] + dir1 * (d - dist[n - 1])
	var i := clampi(dist.bsearch(d), 1, n - 1)
	var t := (d - dist[i - 1]) / maxf(dist[i] - dist[i - 1], 0.0001)
	return points[i - 1].lerp(points[i], t)


## Abscisse du point du tronçon le plus proche de `p`.
func project(road: int, p: Vector3) -> float:
	var r := map.roads[road]
	var q := Vector2(p.x, p.z)
	var best := 0.0
	var best_d := INF
	for i in range(1, r.points.size()):
		var a := Vector2(r.points[i - 1].x, r.points[i - 1].z)
		var b := Vector2(r.points[i].x, r.points[i].z)
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := q.distance_squared_to(a + ab * t)
		if d < best_d:
			best_d = d
			best = lerpf(r.distances[i - 1], r.distances[i], t)
	var range_s := drive_range(road)
	return clampf(best, range_s.x, range_s.y)


## Une voiture en physique peut-elle remonter sur ses rails ici ?
func can_rejoin(car: TrafficCar) -> bool:
	var p := car.vehicle.global_position
	if p.distance_to(_player_pos) < 8.0:
		return false
	for other in _cars:
		if other != car and other.mode == TrafficCar.Mode.RAIL and other.road == car.road and absf(other.s - car.s) < 9.0:
			return false
	return true


## Coups de feu : les conducteurs tout près paniquent.
func _on_stimulus(kind: StringName, origin: Vector3, radius: float, _source: Node) -> void:
	if kind != &"coup_de_feu":
		return
	var near := minf(radius * 0.5, 30.0)
	for car in _cars:
		if car.mode != TrafficCar.Mode.GONE and car.vehicle.global_position.distance_to(origin) < near:
			car.panic(origin)


## Un conducteur sort de sa voiture : il devient un passant (qui fuit).
func driver_left(look: CharacterLook, at: Vector3, heading: float, danger: Vector3, thrown: bool) -> Pedestrian:
	if pedestrians:
		return pedestrians.spawn_fleeing(look, at, heading, danger, thrown)
	return null


# --- Distances, obstacles, chocs ------------------------------------------------------

## Pour chaque voiture sur rails : la voiture de devant sur sa voie (ou sur
## la voie qu'elle va prendre).
func _find_leaders() -> void:
	_by_track.clear()
	for car in _cars:
		if car.mode != TrafficCar.Mode.RAIL:
			continue
		var key := car.track()
		if not _by_track.has(key):
			_by_track[key] = []
		_by_track[key].append(car)
	for key: Vector3i in _by_track:
		(_by_track[key] as Array).sort_custom(func(a: TrafficCar, b: TrafficCar) -> bool: return a.progress() < b.progress())
	for key: Vector3i in _by_track:
		var list: Array = _by_track[key]
		for i in list.size():
			var car: TrafficCar = list[i]
			car.leader_gap = INF
			car.leader_speed = 0.0
			if i + 1 < list.size():
				var leader: TrafficCar = list[i + 1]
				# Une voiture à sirène passe à côté de celles qui se rangent.
				if car.vehicle.siren_on and leader.yield_time > 0.0:
					continue
				car.leader_gap = leader.progress() - car.progress() - leader.rear_length() - car.half_length()
				car.leader_speed = leader.speed
			elif not car.in_junction:
				var next: Array = _by_track.get(Vector3i(car.next_road, car.next_dir, car.next_lane), [])
				if not next.is_empty():
					var leader: TrafficCar = next[0]
					car.leader_gap = car.distance_to_end() + car.junction_length + leader.progress() - leader.rear_length() - car.half_length()
					car.leader_speed = leader.speed


## L'héroïne si elle est à pied et debout (sinon null).
func _heroine_on_foot() -> Player:
	var player := _player as Player
	if player == null or player.vehicle != null or player.is_down():
		return null
	return player


## Ce qui peut bloquer une voiture : [position, rayon, est_l_heroine].
func _gather_obstacles() -> Array:
	var out: Array = []
	_sirens.clear()
	if _player:
		var player := _player as Player
		if player and player.vehicle:
			if not player.vehicle.on_rails:
				out.append([player.vehicle.global_position, player.vehicle.data.body_size.x * 0.5, true])
		else:
			out.append([_player_pos, 0.4, true])
	if pedestrians:
		for ped in pedestrians.active():
			if ped.state != Pedestrian.State.SWIM and ped.global_position.distance_squared_to(_player_pos) < DESPAWN * DESPAWN:
				out.append([ped.global_position, 0.35, false])
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null:
			continue
		if v.siren_on and v.global_position.distance_squared_to(_player_pos) < DESPAWN * DESPAWN:
			_sirens.append(v)
		if not v.on_rails and not v.is_player_driven() and v.global_position.distance_squared_to(_player_pos) < DESPAWN * DESPAWN:
			out.append([v.global_position, v.data.body_size.x * 0.4, false])
	return out


## Une sirène arrive derrière : on se range (`TrafficCar.yield_time`).
func _check_sirens(car: TrafficCar) -> void:
	var xf := car.vehicle.global_transform
	var forward := -xf.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	for v in _sirens:
		if v == car.vehicle or not is_instance_valid(v):
			continue
		var rel := xf.origin - v.global_position
		if absf(rel.y) > 3.0 or rel.length_squared() > YIELD_RANGE * YIELD_RANGE:
			continue
		# Derrière elle, dans le même sens (ou arrêtée, gyrophare : on laisse la place aussi).
		var behind := rel.dot(forward)
		var side := absf(rel.dot(Vector3(-forward.z, 0.0, forward.x)))
		var heading := v.linear_velocity if not v.on_rails else -v.global_basis.z * 5.0
		if behind > 2.0 and side < 9.0 and heading.dot(forward) > -1.0:
			car.yield_time = YIELD_HOLD
			return


# --- Changements de voie (jalon « Monde ») ----------------------------------------

## Distance (m) jusqu'au prochain chantier sur la voie de `car`, INF sans
## chantier devant ; négative s'il est dedans.
func works_ahead(car: TrafficCar) -> float:
	if car.in_junction:
		return INF
	var best := INF
	for site: Roadworks.Site in _works.get(Vector3i(car.road, car.dir, car.lane), []):
		var d := site.ahead_of(car.s)
		if d > -(site.to - site.from):
			best = minf(best, d)
	return best


## La voie `lane` est-elle fermée par un chantier autour de `at_s` (± `margin`) ?
func lane_closed(road: int, dir: int, lane: int, at_s: float, margin := 0.0) -> bool:
	for site: Roadworks.Site in _works.get(Vector3i(road, dir, lane), []):
		if site.covers(at_s, margin):
			return true
	return false


## Personne sur la voie `lane` de `LANE_CLEAR_BACK` m derrière à
## `LANE_CLEAR_FRONT` m devant `at_s`, et pas de chantier tout près devant.
func lane_free(road: int, dir: int, lane: int, at_s: float) -> bool:
	for site: Roadworks.Site in _works.get(Vector3i(road, dir, lane), []):
		var d := site.ahead_of(at_s)
		if d < WORKS_MERGE + 10.0 and d > -(site.to - site.from) - 2.0:
			return false
	for other in _cars:
		if other.mode != TrafficCar.Mode.RAIL or other.in_junction:
			continue
		if other.road != road or other.dir != dir or other.lane != lane:
			continue
		var ahead := (other.s - at_s) * dir
		if ahead > -LANE_CLEAR_BACK and ahead < LANE_CLEAR_FRONT:
			return false
	return true


## Passe sur l'autre voie si elle est libre (routes à deux voies par sens).
func try_change_lane(car: TrafficCar) -> bool:
	if car.in_junction or _lanes(car.road).size() < 2:
		return false
	var target := 1 - car.lane
	if not lane_free(car.road, car.dir, target, car.s):
		return false
	car.change_lane(target)
	return true


func _check_obstacles(car: TrafficCar, obstacles: Array) -> void:
	var xf := car.vehicle.global_transform
	var forward := -xf.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := Vector3(-forward.z, 0.0, forward.x)
	var half_w := car.vehicle.data.body_size.x * 0.5 + 0.1
	var half_l := car.half_length()
	car.obstacle_gap = INF
	car.obstacle_is_player = false
	for o: Array in obstacles:
		var rel: Vector3 = (o[0] as Vector3) - xf.origin
		var d2 := rel.length_squared()
		# (d2 minuscule : c'est elle-même, en physique.)
		if d2 > OBSTACLE_RANGE * OBSTACLE_RANGE or d2 < 0.01:
			continue
		var ahead := rel.dot(forward)
		# (Sous le viaduc ou dessus : pas sur son chemin.)
		if ahead < 0.0 or absf(rel.y) > 3.0:
			continue
		var radius: float = o[1]
		if absf(rel.dot(right)) > half_w + radius:
			continue
		var gap := ahead - half_l - radius - 1.0
		if gap < car.obstacle_gap:
			car.obstacle_gap = gap
			car.obstacle_is_player = o[2]


## Une voiture sur rails qu'un véhicule en mouvement va toucher repasse en
## physique juste avant le choc.
func _prevent_collisions(delta: float) -> void:
	var movers: Array[Vehicle] = []
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v and not v.on_rails and not v.sleeping and v.linear_velocity.length_squared() > 0.5:
			movers.append(v)
	if movers.is_empty():
		return
	for car in _cars:
		if car.mode != TrafficCar.Mode.RAIL:
			continue
		# Une dépanneuse et la voiture qu'elle remorque passent ensemble en physique.
		var bodies: Array[Vehicle] = [car.vehicle]
		if car.vehicle.tow and is_instance_valid(car.vehicle.tow.towed):
			bodies.append(car.vehicle.tow.towed)
		var hit := false
		for a in bodies:
			for b in movers:
				if a.global_position.distance_squared_to(b.global_position) > 15.0 * 15.0:
					continue
				var rail_velocity := -a.global_basis.z * car.speed
				var closing := (b.linear_velocity - rail_velocity).length()
				if _boxes_touch(a, b, CONTACT_MARGIN + closing * delta * 2.0):
					hit = true
					break
			if hit:
				break
		if hit:
			car.to_physics()


## Les deux carrosseries (vues de dessus) sont-elles à moins de `margin` ?
static func _boxes_touch(a: Vehicle, b: Vehicle, margin: float) -> bool:
	var ca := Vector2(a.global_position.x, a.global_position.z)
	var cb := Vector2(b.global_position.x, b.global_position.z)
	var axes: Array[Vector2] = []
	var halves: Array[Vector2] = []
	for v: Vehicle in [a, b]:
		var x := Vector2(v.global_basis.x.x, v.global_basis.x.z).normalized()
		var z := Vector2(v.global_basis.z.x, v.global_basis.z.z).normalized()
		axes.append(x)
		axes.append(z)
		halves.append(Vector2(v.data.body_size.x, v.data.body_size.z) * 0.5)
	var d := cb - ca
	for axis in axes:
		var ra := halves[0].x * absf(axes[0].dot(axis)) + halves[0].y * absf(axes[1].dot(axis))
		var rb := halves[1].x * absf(axes[2].dot(axis)) + halves[1].y * absf(axes[3].dot(axis))
		if absf(d.dot(axis)) > ra + rb + margin:
			return false
	return true


# --- Index ------------------------------------------------------------------------

func _index_roads() -> void:
	_road_ok.resize(map.roads.size())
	_road_lanes.resize(map.roads.size())
	for i in map.roads.size():
		var r := map.roads[i]
		var ok := LANES.has(r.type) and r.length() - r.trim_start - r.trim_end > 4.0
		_road_ok[i] = 1 if ok else 0
		_road_lanes[i] = LANES.get(r.type, [1.5])
		for end in 2:
			var node := r.from_node if end == 0 else r.to_node
			var list: Array = _node_roads.get(node, [])
			list.append([i, end == 0])
			_node_roads[node] = list
	for site: Roadworks.Site in map.roadworks:
		var key := Vector3i(site.road, site.dir, site.lane)
		var list: Array = _works.get(key, [])
		list.append(site)
		_works[key] = list
	for j in map.junctions:
		if j.has_signals() and not j.signal_broken:
			_signals[j.node] = j
		if j.is_roundabout():
			_rings[j.node] = j
	# Les nœuds qui ne mènent qu'à des routes interdites (piste d'avion) sont
	# comme des culs-de-sac : on ne garde que les routes ouvertes.
	for node: StringName in _node_roads:
		var open: Array = []
		for entry: Array in _node_roads[node]:
			if _road_ok[entry[0]] == 1:
				open.append(entry)
		_node_roads[node] = open
	var sums := {}
	for i in map.roads.size():
		if _road_ok[i] == 0:
			continue
		var range_s := drive_range(i)
		var s := range_s.x + SAMPLE_STEP * 0.5
		while s < range_s.y:
			var p: Vector3 = IslandBuilder.road_point(map.roads[i], s)[0]
			var zone := map.zone_at(p.x, p.z)
			if zone and zone.traffic_density > 0.0:
				var cell := Vector2i(floori(p.x / GRID), floori(p.z / GRID))
				var list: PackedInt32Array = _sample_grid.get(cell, PackedInt32Array())
				list.append(_sample_pos.size())
				_sample_grid[cell] = list
				_sample_road.append(i)
				_sample_s.append(s)
				_sample_pos.append(p)
				_sample_weight.append(zone.traffic_density * SAMPLE_STEP / 150.0)
				_sample_zone.append(zone.id)
				var sum: Array = sums.get(zone.id, [Vector3.ZERO, 0])
				sums[zone.id] = [sum[0] + p, sum[1] + 1]
			s += SAMPLE_STEP
	for id: StringName in sums:
		_zone_centers[id] = sums[id][0] / float(sums[id][1])


func _grid_near(p: Vector3, radius: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var r := ceili(radius / GRID)
	var c := Vector2i(floori(p.x / GRID), floori(p.z / GRID))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			out.append_array(_sample_grid.get(c + Vector2i(dx, dz), PackedInt32Array()))
	return out
