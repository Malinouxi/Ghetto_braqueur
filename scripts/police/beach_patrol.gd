class_name BeachPatrol
extends PoliceCar
## Policier à quad sur la plage (J6) : seul sur sa selle, il fait des allers-
## retours au bord de l'eau, sur la boucle de Seaside (IslandMap.beach["patrol"] :
## l'aller au ras de l'eau, le retour un peu plus haut), en physique (pas de
## rails sur le sable). Le reste comme une voiture de police (PoliceUnits) :
## poursuite, arrêt pour descendre, barrage ; la poursuite finie, il retourne
## sur sa boucle.

## Vitesse de patrouille (m/s) : au pas, il regarde les maillots.
const CRUISE := 6.5
## Il vise le point de la boucle à cette distance devant lui (m).
const LOOK_AHEAD := 7.0
## Un passant ou un obstacle à moins de ça devant : il s'arrête (m).
const STOP_GAP := 5.0

var loop := PackedVector2Array()
var _index := 0


func setup(new_traffic: Traffic, new_vehicle: Vehicle, new_look: CharacterLook) -> void:
	super.setup(new_traffic, new_vehicle, new_look)
	name = "PolicierQuad"
	# Seul sur le quad : pas d'équipier.
	crew = 1
	if passenger:
		passenger.queue_free()
		passenger = null


## Sur sa boucle, au point le plus proche de `p`.
func join_loop(p: Vector3) -> void:
	_index = nearest_index(loop, p)


static func nearest_index(points: PackedVector2Array, p: Vector3) -> int:
	var best := 0
	var best_d := INF
	for i in points.size():
		var d := points[i].distance_squared_to(Vector2(p.x, p.z))
		if d < best_d:
			best_d = d
			best = i
	return best


## Fin de la poursuite : sirène coupée, retour sur la boucle (jamais sur une
## voie de la circulation).
func end_pursuit() -> void:
	if mode == Mode.GONE:
		return
	task = Task.PATROL
	vehicle.set_siren(false)
	join_loop(vehicle.global_position)
	_shock = 0.0
	_stuck = 0.0


func step_physics(delta: float) -> void:
	if task != Task.PATROL:
		super.step_physics(delta)
		return
	dismounted_time = maxf(dismounted_time - delta, 0.0)
	if loop.size() < 2:
		_stop()
		return
	_patrol(delta)


## Patrouille : vise le point de la boucle devant lui, ralentit dans les
## demi-tours, s'arrête devant un passant, recule s'il est coincé.
func _patrol(delta: float) -> void:
	var xf := vehicle.global_transform
	if xf.basis.y.y < 0.4:
		_stuck += delta * 2.0
	var pos := Vector2(xf.origin.x, xf.origin.z)
	var n := loop.size()
	for k in n:
		if pos.distance_to(loop[_index]) >= LOOK_AHEAD:
			break
		_index = (_index + 1) % n
	var target := loop[_index]
	var local := xf.affine_inverse() * Vector3(target.x, xf.origin.y, target.y)
	var angle := atan2(local.x, -local.z)
	var max_steer := deg_to_rad(vehicle.data.max_steer_deg)
	var target_speed := CRUISE * clampf(1.0 - absf(angle) / 1.6, 0.3, 1.0)
	if obstacle_gap < STOP_GAP:
		target_speed = 0.0
	if _reverse > 0.0:
		_reverse -= delta
		vehicle.input_throttle = 0.0
		vehicle.input_brake = 0.8
		vehicle.input_handbrake = false
		vehicle.input_steer = clampf(-angle / max_steer, -1.0, 1.0)
	elif target_speed == 0.0:
		_stop()
	else:
		vehicle.input_handbrake = false
		vehicle.input_steer = clampf(angle / max_steer * 1.3, -1.0, 1.0)
		var error := target_speed - vehicle.speed
		vehicle.input_throttle = clampf(error * 0.4, 0.0, 1.0)
		vehicle.input_brake = clampf(-error * 0.3, 0.0, 1.0) if vehicle.speed > 0.5 else 0.0
		if absf(angle) > 2.2 and absf(vehicle.speed) < 1.0:
			_reverse = 1.2
	if target_speed > 0.0 and absf(vehicle.speed) < 0.4 and _reverse <= 0.0:
		_stuck += delta
	elif xf.basis.y.y > 0.4:
		_stuck = maxf(_stuck - delta * 0.5, 0.0)
	if _stuck > 7.0:
		# Coincé ou renversé : il descend et continue à pied.
		_leave_car(xf.origin + xf.basis.z * 3.0, false)
