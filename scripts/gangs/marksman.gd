class_name Marksman
extends Node3D
## El Mudo embusqué en hauteur (Acte 4, 4/6) : posté sur un toit ou une pile
## de conteneurs (`find_perch`), il abat un par un les membres hostiles des
## bandes qu'il voit (`snipe`). Ni cible ni menace : personne ne regarde
## jamais en l'air.

const RIFLE := &"precision"
const RANGE := 95.0
const AIM := 0.88
const DAMAGE := 85.0
const EVERY := Vector2(3.6, 5.2)
## Un perchoir est à cette distance du lieu (m, à plat), et au moins si haut.
const PERCH := Vector2(18.0, 60.0)
const PERCH_HEIGHT := 4.0
const EYE := 1.5

var visual: CharacterVisual
var gun: MeshInstance3D
var target: Gangster
var kills := 0
## Il ne tire que quand la bande est hostile (elle a ouvert le bal).
var free_fire := false
## Debout sur un bateau : il suit la houle avec lui.
var deck: Node3D
var _footing := Vector3.INF

var _cd := 2.0
var _look_cd := 0.0
var _fx: CombatFx
var _rng := RandomNumberGenerator.new()
var _ray := PhysicsRayQueryParameters3D.new()


static func post(parent: Node, at: Vector3, toward: Vector3) -> Marksman:
	var m := Marksman.new()
	m.name = "ElMudo"
	parent.add_child(m)
	var to := toward - at
	m.global_transform = Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), at)
	return m


func _ready() -> void:
	_rng.randomize()
	_ray.collision_mask = 1
	visual = CharacterVisual.new()
	add_child(visual)
	visual.setup(Specialists.look(Specialists.TIREUR))
	visual.set_pose(CharacterVisual.Pose.AIM_TWO, true)
	gun = MeshInstance3D.new()
	gun.mesh = WeaponModel.mesh(RIFLE)
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(gun)
	_fx = CombatFx.new()
	_fx.name = "Tirs"
	add_child(_fx)


func _physics_process(delta: float) -> void:
	if is_instance_valid(deck):
		if _footing == Vector3.INF:
			_footing = deck.to_local(global_position)
		global_position = deck.to_global(_footing)
	_cd -= delta
	_look_cd -= delta
	if _look_cd <= 0.0:
		_look_cd = 0.4
		target = _pick()
	if is_instance_valid(target) and target.is_target_valid():
		var to := target.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z) - Combat.aim_offset(CharacterVisual.Pose.AIM_TWO), 1.0 - exp(-8.0 * delta))
		if _cd <= 0.0:
			_cd = _rng.randf_range(EVERY.x, EVERY.y)
			visual.recoil(1.0)
			snipe(_fx, self, muzzle(), target, AIM, _rng)
			if is_instance_valid(target) and not target.alive:
				kills += 1
	visual.animate(delta, 0.0)
	gun.visible = visual.hand_known()
	if gun.visible:
		gun.transform = visual.hand()


func muzzle() -> Vector3:
	return gun.global_transform * WeaponModel.muzzle(RIFLE)


## Le membre d'une bande hostile le plus proche d'elle qu'il voit.
func _pick() -> Gangster:
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	var center := p.global_position if p else global_position
	var best: Gangster = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(Combat.TARGET_GROUP):
		var g := node as Gangster
		if g == null or g is Follower or not g.is_target_valid() or g.crew == null or g.crew.released:
			continue
		if not g.crew.hostile and not free_fire:
			continue
		if g.global_position.distance_to(global_position) > RANGE:
			continue
		var d := g.global_position.distance_to(center)
		if d < best_d and sees(g.aim_point()):
			best_d = d
			best = g
	return best


func sees(point: Vector3) -> bool:
	_ray.from = global_position + Vector3.UP * EYE
	_ray.to = point
	return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


## Une balle de fusil à lunette sur `target` (aussi El Mudo dans son équipe).
static func snipe(fx: CombatFx, source: Node3D, from: Vector3, prey: Node3D, aim: float, rng: RandomNumberGenerator) -> void:
	var to: Vector3 = prey.call(&"aim_point") if prey.has_method(&"aim_point") else prey.global_position + Vector3.UP * 1.2
	var dir := (to - from).normalized()
	if rng.randf() < aim:
		prey.call(&"take_hit", DAMAGE, from, dir, WeaponCatalog.find(&"pompe"))
		fx.impact(to, -dir, true)
	else:
		to = from + Combat.spread(dir, 2.0, rng) * (from.distance_to(to) + 6.0)
	fx.muzzle_flash(from, dir, 1.2)
	fx.tracer(from, to)
	fx.play(&"pompe", from, 2.0)
	EventBus.stimulus_emitted.emit(&"coup_de_feu", from, 40.0, source)


## Un endroit haut d'où l'on voit `center` : le toit d'un immeuble plat ou le
## dessus d'une pile de conteneurs. Vector3.INF s'il n'y a rien.
static func find_perch(map: IslandMap, center: Vector3, space: PhysicsDirectSpaceState3D = null) -> Vector3:
	var options: Array = []
	for b in map.buildings:
		if b.base >= 0 or b.upper.size != Vector2.ZERO or not b.roof in [IslandMap.ROOF_FLAT, IslandMap.ROOF_PARAPET]:
			continue
		if b.size.x < 5.0 or b.size.z < 5.0 or b.size.y > 26.0:
			continue
		var frame := Transform3D(Basis(Vector3.UP, b.yaw), b.position + Vector3.UP * b.size.y)
		var local := frame.affine_inverse() * center
		# Au bord du toit, du côté du lieu.
		options.append(frame * Vector3(clampf(local.x, -b.size.x * 0.5 + 0.9, b.size.x * 0.5 - 0.9), 0.0,
				clampf(local.z, -b.size.z * 0.5 + 0.9, b.size.z * 0.5 - 0.9)))
	for b in map.boxes:
		options.append(b.position + Vector3.UP * b.size.y)
	var best := Vector3.INF
	var best_score := INF
	for p: Vector3 in options:
		var d := Vector2(p.x - center.x, p.z - center.z).length()
		var high := p.y - center.y
		if d < PERCH.x or d > PERCH.y or high < PERCH_HEIGHT:
			continue
		var score := absf(d - 32.0) + absf(high - 9.0) * 1.5
		if score >= best_score:
			continue
		if space:
			var hidden := 0
			for a in 6:
				var spot := center + Vector3(cos(a * TAU / 6.0), 0.0, sin(a * TAU / 6.0)) * 6.0
				var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * EYE, spot + Vector3.UP * 1.2, 1)
				if not space.intersect_ray(ray).is_empty():
					hidden += 1
			if hidden > 2:
				continue
			# Le vrai dessus (rebord, dalle).
			var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 2.0, 1)
			var hit := space.intersect_ray(down)
			if not hit.is_empty():
				p = hit["position"]
		best_score = score
		best = p
	return best
