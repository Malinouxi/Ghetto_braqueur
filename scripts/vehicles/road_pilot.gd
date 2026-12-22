class_name RoadPilot
extends RefCounted
## Quelqu'un qui conduit une voiture en physique le long des rues (Acte 4,
## 4/6) : Concha au volant pour elle (`Chauffeur`), les tueurs de Don Fortuna
## à ses trousses (`ChaseCar`). Il suit l'itinéraire du réseau
## (`map.graph.route`) sur la voie de droite, freine avant les virages,
## contourne ce qui est devant (trois rayons) et recule quand il est coincé.

## Freinage prévu avant un virage (m/s²), vitesse d'un virage à angle droit.
const BRAKING := 5.5
const BEND_SPEED := 9.0
const BEND := 0.35
## Décalage vers la voie de droite (m).
const LANE := 2.3
const ROUTE_EVERY := 1.2
const STUCK_TIME := 1.6
const REVERSE_TIME := 1.3
## Rayons devant : écart de côté, et portée (m, plus loin en vitesse).
const FEELER_SIDE := 1.5
const FEELER_REACH := 9.0

var map: IslandMap
var vehicle: Vehicle
## Vitesse en ligne droite (m/s).
var top := 24.0
## Freine et s'arrête à l'arrivée.
var stops := true
## Vitesse d'un virage à angle droit (m/s).
var bend := BEND_SPEED
## Temps passé sans avancer (s).
var stuck_for := 0.0

var _route := PackedVector2Array()
var _index := 0
var _goal := Vector2.INF
var _route_cd := 0.0
var _stuck := 0.0
var _reverse := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func _init(on: IslandMap, car: Vehicle) -> void:
	map = on
	vehicle = car
	_ray.collision_mask = 1 | Vehicle.LAYER_VEHICLES | Vehicle.LAYER_TRAFFIC


## Coupe tout et freine.
func halt() -> void:
	vehicle.input_throttle = 0.0
	vehicle.input_steer = 0.0
	vehicle.input_brake = 1.0 if vehicle.speed > 0.5 else 0.0
	vehicle.input_handbrake = absf(vehicle.speed) < 1.0


## Une image de conduite vers `target` ; vrai une fois arrivé à `reach` m
## (et arrêté, si `stops`). `ignore` : ce qu'il ne contourne pas (sa proie).
func drive(target: Vector3, delta: float, reach := 10.0, ignore: Vehicle = null) -> bool:
	var xf := vehicle.global_transform
	var at := Vector2(xf.origin.x, xf.origin.z)
	var goal := Vector2(target.x, target.z)
	if at.distance_to(goal) < reach:
		if not stops:
			return true
		halt()
		return absf(vehicle.speed) < 1.0
	var aim := _aim(at, goal, delta)
	var local := xf.affine_inverse() * Vector3(aim.x, xf.origin.y, aim.y)
	var angle := atan2(local.x, -local.z)
	var max_steer := deg_to_rad(vehicle.data.max_steer_deg)
	var target_speed := minf(top, _bend_speed(at))
	target_speed = minf(target_speed, lerpf(top, 5.5, clampf((absf(angle) - 0.12) / 0.9, 0.0, 1.0)))
	if stops:
		target_speed = minf(target_speed, sqrt(2.0 * BRAKING * maxf(at.distance_to(goal) - reach * 0.6, 0.0)) + 1.0)
	stuck_for = stuck_for + delta if absf(vehicle.speed) < 1.5 else maxf(stuck_for - delta * 3.0, 0.0)
	vehicle.input_handbrake = false
	if _reverse > 0.0:
		_reverse -= delta
		vehicle.input_throttle = 0.0
		vehicle.input_brake = 1.0
		vehicle.input_steer = clampf(-angle / max_steer, -1.0, 1.0)
		return false
	var dodge := _dodge(xf, ignore)
	angle += dodge.x
	target_speed = minf(target_speed, dodge.y)
	vehicle.input_steer = clampf(angle / max_steer * 1.4, -1.0, 1.0)
	var error := target_speed - vehicle.speed
	vehicle.input_throttle = clampf(error * 0.4, 0.0, 1.0)
	vehicle.input_brake = clampf(-error * 0.25, 0.0, 1.0) if vehicle.speed > 1.0 else 0.0
	if absf(angle) > 2.0 and absf(vehicle.speed) < 3.0:
		_reverse = REVERSE_TIME
	if absf(vehicle.speed) < 0.8:
		_stuck += delta
		if _stuck > STUCK_TIME:
			_stuck = 0.0
			_reverse = REVERSE_TIME
	else:
		_stuck = maxf(_stuck - delta, 0.0)
	return false


## Ce qui est devant : [angle de côté pour l'éviter, vitesse permise].
func _dodge(xf: Transform3D, ignore: Vehicle) -> Vector2:
	if not vehicle.is_inside_tree() or vehicle.speed < 1.0:
		return Vector2(0.0, INF)
	var skip: Array[RID] = [vehicle.get_rid()]
	if ignore:
		skip.append(ignore.get_rid())
	_ray.exclude = skip
	var ahead := -xf.basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var right := Vector3(-ahead.z, 0.0, ahead.x)
	var nose := xf.origin + Vector3.UP * 0.9 + ahead * vehicle.data.body_size.z * 0.5
	var reach := FEELER_REACH + vehicle.speed * 0.6
	var gaps: Array[float] = []
	var space := vehicle.get_world_3d().direct_space_state
	for side: float in [-1.0, 0.0, 1.0]:
		var from := nose + right * side * FEELER_SIDE
		_ray.from = from
		_ray.to = from + ahead * reach
		var hit := space.intersect_ray(_ray)
		gaps.append(reach if hit.is_empty() or (hit["normal"] as Vector3).y > 0.6 else from.distance_to(hit["position"]))
	var nearest := minf(gaps[1], minf(gaps[0], gaps[2]))
	if nearest >= reach:
		return Vector2(0.0, INF)
	# Du côté le plus dégagé (à gauche à égalité : on double).
	var way := 1.0 if gaps[2] > gaps[0] + 0.5 else -1.0
	var k := 1.0 - nearest / reach
	return Vector2(way * (0.12 + 0.45 * k), maxf(sqrt(2.0 * BRAKING * maxf(nearest - 2.0, 0.0)), 4.0) if gaps[1] < reach else INF)


func _aim(at: Vector2, goal: Vector2, delta: float) -> Vector2:
	_route_cd -= delta
	if _route.size() < 2 or _route_cd <= 0.0 or goal.distance_to(_goal) > 8.0:
		_route_cd = ROUTE_EVERY
		_goal = goal
		_route = map.graph.route(at, goal)
		_route.append(goal)
		_index = 0
	var look := 6.0 + absf(vehicle.speed) * 0.5
	while _index < _route.size() - 1 and _route[_index].distance_to(at) < look:
		_index += 1
	var p := _route[_index]
	if _index >= _route.size() - 1:
		return p
	var from := _route[_index - 1] if _index > 0 else at
	var along := (p - from).normalized()
	return p + Vector2(-along.y, along.x) * LANE


## Vitesse permise par le prochain virage serré de l'itinéraire.
func _bend_speed(at: Vector2) -> float:
	var walked := 0.0
	var p := at
	for i in range(maxi(_index, 1), _route.size() - 1):
		walked += p.distance_to(_route[i])
		p = _route[i]
		if walked > 90.0:
			break
		var turn := absf((_route[i] - _route[i - 1]).angle_to(_route[i + 1] - _route[i]))
		if turn > BEND:
			var corner := lerpf(top, bend, clampf((turn - BEND) / 0.9, 0.0, 1.0))
			return sqrt(corner * corner + 2.0 * BRAKING * maxf(walked - 7.0, 0.0))
	return INF


## Pose la voiture sur la route, `ahead` m plus loin vers `target` (coincée).
func skip_ahead(target: Vector3, ahead := 18.0) -> void:
	var at := vehicle.global_position
	var line := map.graph.route(Vector2(at.x, at.z), Vector2(target.x, target.z))
	if line.size() < 2:
		return
	var left := ahead
	for i in range(1, line.size()):
		var seg := line[i - 1].distance_to(line[i])
		if seg >= left and seg > 0.01:
			var spot := line[i - 1].lerp(line[i], left / seg)
			var way := (line[i] - line[i - 1]).normalized()
			put(spot, way)
			return
		left -= seg


func put(spot: Vector2, way: Vector2) -> void:
	var p := Vector3(spot.x, map.ground_at(spot.x, spot.y) + 0.6, spot.y)
	vehicle.global_transform = Transform3D(Basis.looking_at(Vector3(way.x, 0.0, way.y), Vector3.UP), p)
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.forget_impacts()
	vehicle.reset_physics_interpolation()
	_route = PackedVector2Array()
	stuck_for = 0.0
