class_name StuntJumps
extends Node
## Sauts uniques (J6) : les tremplins de bois cachés au bord des routes
## (IslandMap.jumps, posés par Wilds). On arrive vite sur le tremplin, on vole
## assez longtemps et assez loin, on retombe sur ses roues : la première fois,
## prime, ralenti et compteur (« SAUT UNIQUE ! 3/10 »). GameState.flags["saut_<n>"]
## garde les sauts réussis.

## Vitesse minimale au bord du tremplin (m/s), dans le sens de la montée.
const MIN_SPEED := 10.0
## Un saut réussi : temps en l'air (s) et distance depuis la lèvre (m).
const MIN_AIRTIME := 0.8
const MIN_DISTANCE := 15.0
## Pas décollé au bout de ce temps : on oublie le saut (s).
const TAKEOFF_WINDOW := 1.2
const REWARD := 150
## Ralenti du premier passage : vitesse du temps, durée maximale (s, réelles).
const SLOW_MOTION := 0.4
const SLOW_MOTION_MAX := 2.5

var map: IslandMap
## Saut en cours (index dans map.jumps), ou -1.
var armed := -1
## Temps en l'air du saut en cours (s).
var airtime := 0.0

var _lip := Vector3.ZERO
var _since_armed := 0.0
var _took_off := false
## Instant (ms) où le ralenti a commencé, ou -1.
var _slow_since := -1


static func flag(index: int) -> String:
	return "saut_%d" % index


static func done(index: int) -> bool:
	return bool(GameState.flags.get(flag(index), false))


## Nombre de sauts uniques réussis.
func done_count() -> int:
	var n := 0
	for i in total():
		if done(i):
			n += 1
	return n


func total() -> int:
	return map.jumps.size() if map else 0


func _exit_tree() -> void:
	_end_slow_motion()


func _physics_process(delta: float) -> void:
	if _slow_since >= 0 and Time.get_ticks_msec() - _slow_since > SLOW_MOTION_MAX * 1000.0:
		_end_slow_motion()
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var vehicle: Vehicle = player.vehicle if player else null
	if vehicle == null or map == null:
		_disarm()
		return
	if armed < 0:
		armed = _ramp_under(vehicle)
		if armed >= 0:
			_lip = map.jumps[armed].position
			_since_armed = 0.0
			_took_off = false
			airtime = 0.0
		return
	track(vehicle, delta)


## Tremplin que la voiture est en train de monter assez vite, ou -1.
func _ramp_under(vehicle: Vehicle) -> int:
	var p := vehicle.global_position
	for i in map.jumps.size():
		var j := map.jumps[i]
		var to := p - j.position
		if absf(to.x) > j.length + 4.0 or absf(to.z) > j.length + 4.0:
			continue
		var along := to.dot(j.forward)
		var side := to.dot(j.right())
		if along < -j.length - 1.0 or along > 1.5 or absf(side) > j.width * 0.5 + 0.6:
			continue
		if vehicle.linear_velocity.dot(j.forward) >= MIN_SPEED:
			return i
	return -1


## Suit le saut en cours : décollage, temps en l'air, atterrissage.
func track(vehicle: Vehicle, delta: float) -> void:
	_since_armed += delta
	var flying := vehicle.grounded_wheels == 0
	if flying:
		if not _took_off:
			_took_off = true
			if not done(armed):
				_start_slow_motion()
		airtime += delta
		return
	if not _took_off:
		if _since_armed > TAKEOFF_WINDOW:
			_disarm()
		return
	# Une roue touche : on juge le saut quand toutes sont posées (ou presque).
	if vehicle.grounded_wheels < mini(2, vehicle.wheels.size()) and airtime < 6.0:
		airtime += delta
		return
	var p := vehicle.global_position
	var distance := Vector2(p.x - _lip.x, p.z - _lip.z).length()
	var upright := vehicle.global_transform.basis.y.dot(Vector3.UP) > 0.6
	land(armed, airtime, distance, upright)
	_disarm()


## Juge un saut (appelé à l'atterrissage ; public pour les tests).
func land(index: int, time_in_air: float, distance: float, upright: bool) -> bool:
	_end_slow_motion()
	var success := upright and time_in_air >= MIN_AIRTIME and distance >= MIN_DISTANCE
	if not success:
		if time_in_air >= MIN_AIRTIME * 0.5 and not done(index):
			EventBus.toast_requested.emit("Saut raté !" if upright else "Saut raté : sur le toit, ça ne compte pas.")
		return false
	if done(index):
		EventBus.toast_requested.emit("Joli saut (%.0f m). Déjà fait, pas de prime." % distance)
		return true
	GameState.flags[flag(index)] = true
	GameState.add_money(REWARD)
	EventBus.toast_requested.emit("SAUT UNIQUE ! %d/%d · %.0f m · +%d $" % [done_count(), total(), distance, REWARD])
	return true


func _disarm() -> void:
	armed = -1
	_took_off = false
	airtime = 0.0
	_end_slow_motion()


func _start_slow_motion() -> void:
	# Le ralenti du menu Debug a la priorité.
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = SLOW_MOTION
	_slow_since = Time.get_ticks_msec()


func _end_slow_motion() -> void:
	if _slow_since < 0:
		return
	_slow_since = -1
	Engine.time_scale = 1.0
