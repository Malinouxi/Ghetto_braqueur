class_name Airdrop
extends Node3D
## Une caisse larguée d'un avion (Acte 4, 2/6) : chute libre freinée par
## l'air, jusqu'au premier obstacle (toit, sol, pont, mer). `predict()` fait
## le même calcul d'avance : c'est le viseur au sol de StepDrop.

const GRAVITY := 9.8
## Frein de l'air : à plat, et vers le bas (par seconde).
const DRAG := 0.35
const FALL_DRAG := 0.12
const STEP := 0.05
const MAX_TIME := 14.0
## Pas du viseur (il lance un rayon par pas).
const AIM_STEP := 0.15

var velocity := Vector3.ZERO
var ignore: Array[RID] = []
var map: IslandMap
## Tombée : où.
var landed := false
var in_water := false
var _left := 0.0


static func create(at: Vector3, v: Vector3, island: IslandMap, own: Array[RID]) -> Airdrop:
	var c := Airdrop.new()
	c.name = "Colis"
	c.position = at
	c.velocity = v
	c.map = island
	c.ignore = own
	return c


func _ready() -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = StepCollect.crate_mesh()
	visual.scale = Vector3.ONE * 1.6
	visual.visibility_range_end = 500.0
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


func _physics_process(delta: float) -> void:
	if landed:
		if in_water:
			global_position.y = Sea.height_at(global_position.x, global_position.z) - 0.2
		return
	_left += delta
	while _left >= STEP and not landed:
		_left -= STEP
		var from := global_position
		velocity = slowed(velocity, STEP)
		var to := from + velocity * STEP
		var hit := impact(get_world_3d().direct_space_state, from, to, map, ignore)
		if hit != Vector3.INF:
			land(hit)
		else:
			global_position = to
			rotate_x(STEP * 1.6)


func land(at: Vector3) -> void:
	landed = true
	global_position = at
	rotation = Vector3(0.0, rotation.y, 0.0)
	in_water = Sea.active() and at.y <= Sea.height_at(at.x, at.z) + 0.3 and Sea.depth_at(at.x, at.z) > 0.3
	if in_water:
		Sea.splash(at, 1.0)


static func slowed(v: Vector3, dt: float) -> Vector3:
	return Vector3(v.x * (1.0 - DRAG * dt), (v.y - GRAVITY * dt) * (1.0 - FALL_DRAG * dt), v.z * (1.0 - DRAG * dt))


## Premier obstacle entre `from` et `to` : un corps, la mer ou le sol du
## plan ; INF : rien.
static func impact(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, island: IslandMap, own: Array[RID]) -> Vector3:
	var best := Vector3.INF
	if space:
		var ray := PhysicsRayQueryParameters3D.create(from, to)
		ray.exclude = own
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			best = hit["position"]
	if best == Vector3.INF:
		var floor_y := island.ground_at(to.x, to.z) if island else 0.0
		if Sea.active():
			floor_y = maxf(floor_y, Sea.height_at(to.x, to.z))
		elif island and floor_y < 0.0:
			floor_y = 0.0
		if to.y <= floor_y:
			best = Vector3(to.x, floor_y, to.z)
	return best


## Où tomberait une caisse lâchée maintenant ; INF : trop haut.
static func predict(space: PhysicsDirectSpaceState3D, at: Vector3, v: Vector3, island: IslandMap, own: Array[RID]) -> Vector3:
	var p := at
	var t := 0.0
	while t < MAX_TIME:
		v = slowed(v, AIM_STEP)
		var next := p + v * AIM_STEP
		var hit := impact(space, p, next, island, own)
		if hit != Vector3.INF:
			return hit
		p = next
		t += AIM_STEP
	return Vector3.INF
