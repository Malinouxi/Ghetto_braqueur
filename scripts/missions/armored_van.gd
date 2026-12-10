class_name ArmoredVan
extends Node3D
## Le fourgon blindé des Transportes Fortaleza (J8) : une voiture de la
## circulation (Traffic.add_car), conduite par un convoyeur, que la mission
## garde (meta « mission » : jamais retirée de loin). Arrêté (bloqué, braqué,
## défoncé, chauffeur parti), le chauffeur s'enfuit et les convoyeurs de
## l'arrière sortent l'arme au poing (SiteGuards, enfants de ce nœud) ;
## alors on perce les portes arrière en restant collée derrière (`drill`).
## Retiré de la circulation avec la mission (sauf si elle le conduit).

enum Phase { DRIVING, STOPPED, OPEN }

## Arrêté : moins vite que ça (m/s) pendant STOP_TIME, elle à moins de NEAR.
const STOP_SPEED := 0.8
const STOP_TIME := 2.5
const NEAR := 30.0
## En dessous de cet état, le moteur lâche : il s'arrête.
const STALL_HEALTH := 0.35
## Pour percer : à pied, à moins de ça des portes arrière (m).
const DRILL_REACH := 1.8
## Bruit de perceuse : un stimulus toutes les DRILL_NOISE s.
const DRILL_NOISE := 1.0
const KILL_TEXT := "Abattue par les convoyeurs de Fortaleza. Le transport de fonds, c'est aussi le transport de plomb."

var traffic: Traffic
var car: TrafficCar
var van: Vehicle
var phase := Phase.DRIVING
var drill := 0.0
var drill_time := 10.0
var guard_count := 3
var guards: SiteGuards
var _still := 0.0
var _noise := 0.0
var _world: IslandWorld


## Le fourgon dans la circulation, sur la voie la plus proche de `at` ; null
## s'il n'y a pas de route.
static func spawn(world: IslandWorld, at: Vector3, data: VehicleData, mission: StringName) -> ArmoredVan:
	if world == null or world.traffic == null:
		return null
	var track := world.traffic.nearest_track(at, Vector3.FORWARD)
	if track.x < 0:
		return null
	var node := ArmoredVan.new()
	node.name = "FourgonBlinde"
	node._world = world
	node.traffic = world.traffic
	node.car = TrafficCar.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	node.van = world.traffic.add_car(node.car, data, SiteGuards.guard_look(rng), track.x,
			world.traffic.project(track.x, at), track.y)
	node.van.set_meta(&"mission", mission)
	# Un convoyeur ne traîne pas, mais ne fonce pas non plus.
	node.car.cruise *= 0.85
	return node


func _exit_tree() -> void:
	if not is_instance_valid(van):
		return
	if van.is_player_driven():
		van.remove_meta(&"mission")
	elif is_instance_valid(traffic):
		traffic.remove_car(car)


func is_valid() -> bool:
	return is_instance_valid(van) and not van.is_queued_for_deletion()


## Devant les portes arrière, au sol (le fourgon regarde −Z).
func rear_point() -> Vector3:
	return van.global_transform * Vector3(0.0, 0.0, van.data.body_size.z * 0.5 + 0.7)


## Une image : `heroine` (où elle est), `on_foot`.
func step(delta: float, heroine: Vector3, on_foot: bool) -> void:
	if not is_valid():
		return
	match phase:
		Phase.DRIVING:
			var gone := car.mode == TrafficCar.Mode.GONE or van.driver != car
			var near := van.global_position.distance_to(heroine) < NEAR
			_still = _still + delta if absf(van.speed) < STOP_SPEED and near else 0.0
			if gone or _still > STOP_TIME or van.health < STALL_HEALTH:
				stop(heroine)
		Phase.STOPPED:
			var d := rear_point() - heroine
			if on_foot and Vector2(d.x, d.z).length() < DRILL_REACH and absf(d.y) < 1.5:
				drill = minf(drill + delta / drill_time, 1.0)
				_noise -= delta
				if _noise <= 0.0:
					_noise = DRILL_NOISE
					EventBus.stimulus_emitted.emit(&"agression", rear_point(), 25.0, self)
				if drill >= 1.0:
					phase = Phase.OPEN


## Le fourgon s'arrête : le chauffeur file, les convoyeurs sortent et tirent.
func stop(heroine: Vector3) -> void:
	if phase != Phase.DRIVING:
		return
	phase = Phase.STOPPED
	if car.mode != TrafficCar.Mode.GONE and van.driver == car:
		if car.mode == TrafficCar.Mode.RAIL:
			van.set_on_rails(false, Vector3.ZERO)
		car._leave_car(heroine, false)
	var posts: Array = []
	var yaws: Array = []
	var half := van.data.body_size * 0.5
	var spots := [Vector3(half.x + 0.9, 0, half.z - 0.6), Vector3(-half.x - 0.9, 0, half.z - 0.6),
			Vector3(half.x + 0.9, 0, -half.z + 1.0), Vector3(-half.x - 0.9, 0, 0.0)]
	for i in mini(guard_count, spots.size()):
		var p := van.global_transform * (spots[i] as Vector3)
		if _world and _world.map:
			p.y = _world.map.ground_at(p.x, p.z)
		posts.append(p)
		yaws.append(van.global_rotation.y)
	guards = SiteGuards.create_site(_world, "Convoyeurs", posts, yaws)
	guards.kill_text = KILL_TEXT
	add_child(guards)
	guards.spawn_posts()
	guards.provoke()


func guards_left() -> int:
	return guards.alive_count() if is_instance_valid(guards) else 0
