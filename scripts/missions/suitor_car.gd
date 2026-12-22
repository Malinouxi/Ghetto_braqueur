class_name SuitorCar
extends RacerCar
## Enzo Fortuna en duel (Acte 4, 1/6) : il conduit pour de bon, prudemment
## (c'est la voiture de papa), puis, passé LET_WIN du parcours, il la laisse
## gagner, très mal : il se traîne tant qu'elle n'est pas passée devant. On ne
## lui vole pas sa décapotable pendant la course.

const LET_WIN := 0.6
const CRAWL := 3.5
## Une fois doublé, il suit de loin.
const FOLLOW := 0.55
const BEHIND := 25.0
## Allure de croisière, et celle des virages (m/s).
const CRUISE := 23.0
const BEND_SPEED := 9.0
## Virage : au-delà de cet angle, freiné à cette décélération.
const BEND := 0.5
const BRAKING := 4.0
## Pas avancé de STUCK_GAIN m en STUCK_FOR s (un bouchon, un poteau) : reposé
## plus loin sur la route, si elle est loin ; sous ses yeux, on attend le double.
const STUCK_GAIN := 10.0
const STUCK_FOR := 5.0
const RESCUE_AWAY := 60.0
const RESCUE_AHEAD := 22.0
## Un accrochage ne l'arrête pas ; seule une explosion compte.
const TOUGH := 0.6

var total := 1.0
var _still := 0.0
var _best := 0.0


func is_crawling() -> bool:
	return racing and progress() > total * LET_WIN and heroine_progress < progress() + BEHIND


func max_speed() -> float:
	if is_crawling():
		return CRAWL
	if not racing:
		return super()
	var v := minf(super(), CRUISE)
	if progress() > total * LET_WIN:
		v *= FOLLOW
	return minf(v, _bend_speed())


## Vitesse permise par le prochain virage serré de l'itinéraire.
func _bend_speed() -> float:
	var at := Vector2(vehicle.global_position.x, vehicle.global_position.z)
	var walked := 0.0
	for i in range(maxi(_route_index, 1), _route.size() - 1):
		walked += at.distance_to(_route[i])
		at = _route[i]
		if walked > 80.0:
			break
		var turn := absf((_route[i] - _route[i - 1]).angle_to(_route[i + 1] - _route[i]))
		if turn > BEND:
			return sqrt(BEND_SPEED * BEND_SPEED + 2.0 * BRAKING * maxf(walked - 8.0, 0.0))
	return INF


func step_physics(delta: float) -> void:
	super(delta)
	if not racing or mode == Mode.GONE:
		return
	if vehicle.burn <= 0.0:
		vehicle.health = maxf(vehicle.health, TOUGH)
	if is_crawling() or progress() > _best + STUCK_GAIN:
		_best = progress()
		_still = 0.0
		return
	_still += delta
	var world := IslandWorld.current
	var away := is_instance_valid(world) and world.is_ready \
			and world.actor_position().distance_to(vehicle.global_position) > RESCUE_AWAY
	if _still > (STUCK_FOR if away else STUCK_FOR * 2.0):
		_rescue()


## Reposé RESCUE_AHEAD m plus loin sur son itinéraire.
func _rescue() -> void:
	_still = 0.0
	var at := vehicle.global_position
	var line := traffic.map.graph.route(Vector2(at.x, at.z), Vector2(gates[gate].x, gates[gate].z))
	if line.size() < 2:
		return
	var left := RESCUE_AHEAD
	var spot := line[line.size() - 1]
	var ahead := (spot - line[line.size() - 2]).normalized()
	for i in range(1, line.size()):
		var seg := line[i - 1].distance_to(line[i])
		if seg >= left and seg > 0.01:
			spot = line[i - 1].lerp(line[i], left / seg)
			ahead = (line[i] - line[i - 1]).normalized()
			break
		left -= seg
	var p := Vector3(spot.x, traffic.map.ground_at(spot.x, spot.y) + 0.6, spot.y)
	vehicle.global_transform = Transform3D(Basis.looking_at(Vector3(ahead.x, 0.0, ahead.y), Vector3.UP), p)
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.forget_impacts()
	vehicle.reset_physics_interpolation()


func can_be_carjacked() -> bool:
	return false
