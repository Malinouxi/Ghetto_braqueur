class_name Aircraft
extends Vehicle
## Ce qui vole (J7) : base commune de l'hélicoptère (Helicopter) et de l'avion
## (Airplane). Les commandes du pilote, la sonde du sol (posé ? à quelle
## hauteur ?), le crash (épave, pilote éjecté), le couple qui donne une
## accélération angulaire voulue, et les turbulences au-delà de l'île : de
## plus en plus fortes, elles secouent l'appareil et le ramènent vers l'île
## (poussé vers elle, ou l'avion qui y tourne : Airplane).
##
## Repère : origine au sol sous l'appareil (patins, roues), nez vers −Z.

## Posé : patins ou roues à moins de ça du sol (m).
const GROUND_PROBE := 0.35
## Sous lui, on regarde le sol jusque-là (m).
const PROBE_RANGE := 30.0
## Changement brusque de vitesse (m/s) qui fait un crash : épave, pilote éjecté.
const CRASH_IMPACT := 14.0
## Les chocs abîment plus ce qui vole qu'une voiture.
const AIR_IMPACT_DAMAGE := 0.04
## Turbulences : à partir de TURBULENCE_FROM m au-delà de la grille de l'île,
## pleines TURBULENCE_RAMP m plus loin ; secousses (m/s²) et poussée vers l'île.
const TURBULENCE_FROM := 60.0
const TURBULENCE_RAMP := 300.0
const TURBULENCE_SHAKE := 7.0
const TURBULENCE_PUSH := 6.0
const TURBULENCE_MESSAGE := "Turbulences ! Rien que de l'eau et des trous d'air par là : demi-tour."

## Patins ou roues au sol.
var landed := false
## Hauteur de l'appareil au-dessus de ce qu'il y a dessous (PROBE_RANGE au plus).
var ground_gap := PROBE_RANGE
## Commandes : direction voulue à plat dans le monde (longueur ≤ 1), montée
## (−1 à 1), lacet ou palonnier (−1 à 1, droite positive) ; `auto_yaw` : un
## joystick (il se tourne tout seul vers `input_move`).
var input_move := Vector3.ZERO
var input_climb := 0.0
var input_yaw := 0.0
var auto_yaw := true
## Force des turbulences (0 sur l'île, 1 en plein dedans) ; vers l'île (à
## plat, x/z, longueur 1) quand il y en a.
var turbulence := 0.0
var home := Vector2.ZERO

var _probe := PhysicsRayQueryParameters3D.new()
var _gust_phase := Vector3.ZERO
var _gust_time := 0.0
var _warned := false
## Les turbulences le poussent vers l'île (l'hélicoptère) ; l'avion, lui, y
## tourne de lui-même (Airplane._fly) : poussé, il perdrait sa vitesse.
var _push_home := true
## Part de la composante verticale d'un choc qui compte (les patins de
## l'hélicoptère encaissent ; l'avion, lui, a ses roues : un choc sur la
## carlingue, c'est la carlingue).
var _vertical_impact := 0.6


func _ready() -> void:
	super._ready()
	_probe.collision_mask = WHEEL_RAY_MASK
	_probe.exclude = [get_rid()]
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = get_instance_id()
	_gust_phase = Vector3(seed_rng.randf() * TAU, seed_rng.randf() * TAU, seed_rng.randf() * TAU)


func set_driver(new_driver: Node) -> void:
	super.set_driver(new_driver)
	input_move = Vector3.ZERO
	input_climb = 0.0
	input_yaw = 0.0
	if new_driver:
		sleeping = false


## Hauteur au-dessus de ce qu'il y a dessous (l'eau compte comme le sol) ;
## posé si l'appareil est droit et touche presque.
func _probe_ground(xform: Transform3D) -> void:
	var from := xform.origin + Vector3.UP * 0.3
	_probe.from = from
	_probe.to = from + Vector3.DOWN * (0.3 + PROBE_RANGE)
	var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
	ground_gap = PROBE_RANGE
	if not hit.is_empty():
		ground_gap = maxf(from.y - 0.3 - float((hit["position"] as Vector3).y), 0.0)
	if Sea.active():
		var water := Sea.height_at(xform.origin.x, xform.origin.z)
		if Sea.floor_at(xform.origin.x, xform.origin.z) < water:
			ground_gap = minf(ground_gap, maxf(xform.origin.y - water, 0.0))
	landed = not hit.is_empty() and ground_gap < GROUND_PROBE and xform.basis.y.y > 0.7


## Couple qui donne l'accélération angulaire `alpha` (monde), selon l'inertie.
func _torque_for(alpha: Vector3) -> Vector3:
	var b := global_basis.orthonormalized()
	var local := b.transposed() * alpha
	return b * (local * inertia)


## Un choc : dégâts ; un crash : épave, pilote éjecté.
func _check_air_impact(delta: float) -> void:
	var before := _last_velocity
	var change := linear_velocity - _last_velocity
	_last_velocity = linear_velocity
	_impact_cooldown -= delta
	change.y *= _vertical_impact
	var dv := change.length()
	if dv > IMPACT_FROM and _impact_cooldown <= 0.0:
		_impact_cooldown = 0.15
		damage((dv - IMPACT_FROM) * AIR_IMPACT_DAMAGE)
	if dv > CRASH_IMPACT:
		crash(before, dv)


## Épave, et le pilote passe par la verrière.
func crash(velocity: Vector3, impact: float) -> void:
	damage(health)
	if driver != null:
		throw_rider(velocity, impact)


## Au-delà de l'île, en l'air : secousses et poussée vers l'île (un message,
## une fois, à elle).
func _apply_turbulence(delta: float, xform: Transform3D) -> void:
	var out := Sea.beyond_island(xform.origin.x, xform.origin.z)
	var d := out.length()
	turbulence = smoothstep(TURBULENCE_FROM, TURBULENCE_FROM + TURBULENCE_RAMP, d)
	if turbulence <= 0.0 or landed:
		if turbulence <= 0.0:
			_warned = false
		return
	if not _warned and is_player_driven():
		_warned = true
		EventBus.toast_requested.emit(TURBULENCE_MESSAGE)
	_gust_time += delta
	var t := _gust_time
	var p := _gust_phase
	var gust := Vector3(sin(t * 1.3 + p.x) + 0.5 * sin(t * 3.7 + p.y),
			sin(t * 2.1 + p.y) + 0.6 * sin(t * 5.3 + p.z),
			sin(t * 1.7 + p.z) + 0.5 * sin(t * 4.1 + p.x))
	home = -out / maxf(d, 0.01)
	var push := Vector3(home.x, 0.0, home.y) * TURBULENCE_PUSH if _push_home else Vector3.ZERO
	apply_central_force((gust * TURBULENCE_SHAKE + push) * mass * turbulence)
	var shake := Vector3(sin(t * 2.9 + p.z), 0.0, sin(t * 3.3 + p.x)) * 1.2 * turbulence
	apply_torque(_torque_for(global_basis * shake))
