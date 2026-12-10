class_name SeaJumps
extends Node
## Tremplins flottants (J7) : six plans inclinés en contreplaqué sur des bidons,
## posés en mer là où c'est assez profond (IslandLayout.SEA_JUMPS). Pour un
## bateau, le dessus d'un tremplin est de l'eau plus haute (`surface_at` : les
## points de coque s'y appuient, `Boat._ride_ramp` la fait monter à la vitesse
## où elle avance) ; à la lèvre, il décolle. Comme les sauts uniques : on
## arrive assez vite, on vole assez longtemps et assez loin, on retombe à
## plat : la première fois, prime, ralenti et compteur (« SAUT EN MER ! 2/6 »).
## GameState.flags["saut_mer_<n>"] garde les sauts réussis. Pas de collision :
## à la nage, on passe dessous.

## Longueur, largeur du plan incliné (m) ; bas sous l'eau, lèvre au-dessus
## (m, depuis le niveau moyen de la mer : les tremplins sont ancrés, près des
## côtes où la houle est faible).
const LENGTH := 12.0
const WIDTH := 5.0
const BASE := -0.6
const LIP := 2.4
const SLOPE := (LIP - BASE) / LENGTH
## La coque monte plus vite que la pente (arcade : de plus grands sauts).
const KICK := 1.4
## Vitesse minimale sur le tremplin (m/s), dans le sens de la montée.
const MIN_SPEED := 11.0
## Un saut réussi : temps en l'air (s) et distance depuis la lèvre (m).
const MIN_AIRTIME := 0.8
const MIN_DISTANCE := 15.0
## Pas décollé au bout de ce temps : on oublie le saut (s).
const TAKEOFF_WINDOW := 1.5
const REWARD := 200
## Ralenti du premier passage : vitesse du temps, durée maximale (s, réelles).
const SLOW_MOTION := 0.4
const SLOW_MOTION_MAX := 2.5
## Tremplins dessinés jusqu'à cette distance (m).
const DRAW_RANGE := 500.0


class Ramp:
	extends RefCounted
	## Milieu du plan incliné, au niveau moyen de la mer.
	var position := Vector3.ZERO
	## Sens de la montée (à plat).
	var forward := Vector3.FORWARD

	func right() -> Vector3:
		return Vector3(-forward.z, 0.0, forward.x)

	## Milieu de la lèvre.
	func lip() -> Vector3:
		return position + forward * LENGTH * 0.5 + Vector3.UP * LIP


## Tremplins en service (lus par les bateaux) ; vide sans île.
static var ramps: Array[Ramp] = []

## Saut en cours (index dans `ramps`), ou -1.
var armed := -1
## Temps en l'air du saut en cours (s).
var airtime := 0.0
var _lip := Vector3.ZERO
var _since_armed := 0.0
var _took_off := false
## Instant (ms) où le ralenti a commencé, ou -1.
var _slow_since := -1


static func from_layout() -> Array[Ramp]:
	var out: Array[Ramp] = []
	for spot: Array in IslandLayout.SEA_JUMPS:
		var r := Ramp.new()
		r.position = Vector3(spot[0], 0.0, spot[1])
		var heading := deg_to_rad(spot[2])
		r.forward = Vector3(sin(heading), 0.0, -cos(heading))
		out.append(r)
	return out


static func flag(index: int) -> String:
	return "saut_mer_%d" % index


static func done(index: int) -> bool:
	return bool(GameState.flags.get(flag(index), false))


static func done_count() -> int:
	var n := 0
	for i in ramps.size():
		if done(i):
			n += 1
	return n


## Le tremplin sous (x, z), ou null.
static func ramp_under(x: float, z: float) -> Ramp:
	for r in ramps:
		var dx := x - r.position.x
		var dz := z - r.position.z
		if dx * dx + dz * dz > LENGTH * LENGTH:
			continue
		var along := dx * r.forward.x + dz * r.forward.z
		var side := dz * r.forward.x - dx * r.forward.z
		if absf(along) <= LENGTH * 0.5 and absf(side) <= WIDTH * 0.5:
			return r
	return null


## Hauteur du dessus du tremplin sous (x, z), ou -INF.
static func surface_at(x: float, z: float) -> float:
	if ramps.is_empty():
		return -INF
	var r := ramp_under(x, z)
	if r == null:
		return -INF
	var along := (x - r.position.x) * r.forward.x + (z - r.position.z) * r.forward.z
	return lerpf(BASE, LIP, along / LENGTH + 0.5)


func _enter_tree() -> void:
	ramps = from_layout()


func _ready() -> void:
	var mesh := ramp_mesh()
	for i in ramps.size():
		var r := ramps[i]
		var m := MeshInstance3D.new()
		m.name = "Tremplin%d" % i
		m.mesh = mesh
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = DRAW_RANGE
		m.transform = Transform3D(Basis.looking_at(r.forward, Vector3.UP), r.position)
		add_child(m)


func _exit_tree() -> void:
	ramps.clear()
	_end_slow_motion()


func _physics_process(delta: float) -> void:
	if _slow_since >= 0 and Time.get_ticks_msec() - _slow_since > SLOW_MOTION_MAX * 1000.0:
		_end_slow_motion()
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var boat: Boat = player.vehicle as Boat if player else null
	if boat == null:
		_disarm()
		return
	if armed < 0:
		armed = _ramp_index(boat)
		if armed >= 0:
			_lip = ramps[armed].lip()
			_since_armed = 0.0
			_took_off = false
			airtime = 0.0
		return
	track(boat, delta)


## Tremplin que le bateau monte assez vite, ou -1.
func _ramp_index(boat: Boat) -> int:
	var p := boat.global_position
	var r := ramp_under(p.x, p.z)
	if r == null or boat.linear_velocity.dot(r.forward) < MIN_SPEED:
		return -1
	return ramps.find(r)


## Suit le saut en cours : décollage, temps en l'air, retombée.
func track(boat: Boat, delta: float) -> void:
	_since_armed += delta
	if boat.in_air():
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
	var p := boat.global_position
	var distance := Vector2(p.x - _lip.x, p.z - _lip.z).length()
	var upright := boat.global_basis.y.dot(Vector3.UP) > 0.5
	land(armed, airtime, distance, upright)
	_disarm()


## Juge un saut (à la retombée ; public pour les tests).
func land(index: int, time_in_air: float, distance: float, upright: bool) -> bool:
	_end_slow_motion()
	var success := upright and time_in_air >= MIN_AIRTIME and distance >= MIN_DISTANCE
	if not success:
		if time_in_air >= MIN_AIRTIME * 0.5 and not done(index):
			EventBus.toast_requested.emit("Saut raté !" if upright else "Saut raté : la coque en l'air, ça ne compte pas.")
		return false
	if done(index):
		return true
	GameState.flags[flag(index)] = true
	GameState.add_money(REWARD)
	EventBus.toast_requested.emit("SAUT EN MER ! %d/%d · %.0f m · +%d $" % [done_count(), ramps.size(), distance, REWARD])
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


## Tremplin : plan incliné rayé jaune et noir (montée vers −Z), joues
## blanches, bidons bleus dessous, fanions à la lèvre. Origine au milieu, au
## niveau de la mer.
static func ramp_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var half_l := LENGTH * 0.5
	var half_w := WIDTH * 0.5
	var stripes := 8
	for i in stripes:
		var z0 := half_l - LENGTH * i / stripes
		var z1 := half_l - LENGTH * (i + 1) / stripes
		var y0 := lerpf(BASE, LIP, float(i) / stripes)
		var y1 := lerpf(BASE, LIP, float(i + 1) / stripes)
		var color := Color(1.0, 0.78, 0.1) if i % 2 == 0 else Color(0.12, 0.12, 0.12)
		kit.add_quad(Vector3(-half_w, y0, z0), Vector3(half_w, y0, z0), Vector3(half_w, y1, z1), Vector3(-half_w, y1, z1), color)
	var side := Color(0.93, 0.93, 0.9)
	for s in [-1.0, 1.0]:
		var x: float = s * half_w
		kit.add_quad(Vector3(x, BASE, half_l), Vector3(x, BASE - 0.4, half_l), Vector3(x, -0.4, -half_l), Vector3(x, LIP, -half_l), side)
	kit.add_quad(Vector3(-half_w, LIP, -half_l), Vector3(half_w, LIP, -half_l), Vector3(half_w, -0.4, -half_l), Vector3(-half_w, -0.4, -half_l), side)
	for k in 3:
		var z := half_l - LENGTH * (k + 0.5) / 3.0
		for s in [-1.0, 1.0]:
			kit.add_cylinder(0.45, 0.45, 1.1, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * (half_w - 0.6), -0.1, z)), Color(0.15, 0.35, 0.75))
	for s in [-1.0, 1.0]:
		kit.add_cylinder(0.04, 0.04, 1.6, 5, Transform3D(Basis(), Vector3(s * half_w, LIP + 0.8, -half_l)), Color(0.2, 0.2, 0.2))
		kit.add_box(Vector3(0.7, 0.45, 0.03), Transform3D(Basis(), Vector3(s * half_w - s * 0.38, LIP + 1.35, -half_l)), Color(0.95, 0.2, 0.15))
	return kit.commit(MeshKit.vertex_color_material(0.7, false, true))
