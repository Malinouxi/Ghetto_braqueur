class_name GangCrew
extends Node3D
## Une bande de Requins du Bitume postée à un endroit (créée par une étape de
## mission) : place ses membres sur les trottoirs autour d'un point, les fait
## vivre, décide quand ils attaquent et tire pour eux.
##
## Ils attaquent tous dès que l'héroïne s'approche à `aggro_range` en vue, ou
## qu'on touche l'un d'eux, ou qu'elle tire près d'eux. Une fois la mission
## finie, `release()` : la bande disparaît quand elle s'est éloignée.

const SIGHT := 45.0
const AGGRO_RANGE := 22.0
const SIGHT_EVERY := 0.2
const SHOT_DAMAGE := 7.0
## Un coup de batte d'une bande au corps à corps.
const MELEE_DAMAGE := 6.0
## Pas plus de tireurs à la fois (les autres se placent) : sinon une bande
## entière la descend en trois secondes.
const MAX_SHOOTERS := 3
## Le dernier de la bande tombe : ralenti (vitesse du temps, secondes réelles).
const LAST_SLOW := 0.3
const LAST_SLOW_TIME := 1.0
const SHOOTER_MEMORY := 1.6
## Chance de toucher : de près, de loin (comme la police, un peu moins).
const ACCURACY := Vector2(0.55, 0.12)
## Une fois libérée, elle disparaît à cette distance (m).
const RELEASE_RANGE := 110.0
const BLUE := Color(0.08, 0.52, 0.72)
const STREET_GAP := 2.6

var map: IslandMap
var pedestrians: Pedestrians
var members: Array[Gangster] = []
var hostile := false
var aggro_range := AGGRO_RANGE
## Jusqu'où ils voient (m) ; moins dans le noir (StepFiesta).
var sight := SIGHT
var released := false
## Cause de la mort affichée quand leurs balles l'achèvent.
var kill_text := "Abattue par les Requins du Bitume"
## &"requins" (blousons bleus) ou &"barracudas" (acte 2 : chemises à fleurs).
var style := &"requins"
## Postés sur un terre-plein (le quai du port) plutôt que sur des trottoirs.
var open_ground := false
## Rafales (Les Affaires 3/6 : la dernière vague d'une guerre de territoire).
var rapid := false
## Au corps à corps (Cabines 1/6, le défi à la batte) : des battes, pas de
## pistolets (`set_melee`).
var melee := false
## Sols pleins (intérieurs, miradors de la base) : le sol sous un membre est
## cherché par un rayon, pas sur le terrain de l'île. Sous l'île
## (Interiors.SURFACE_FROM), toujours.
var solid_floors := false

var _player: Player
var _heroine := Vector3.ZERO
var _heroine_vel := Vector3.ZERO
var _last_heroine := Vector3.INF
var _fx: CombatFx
var _ray := PhysicsRayQueryParameters3D.new()
var _shot_ray := PhysicsRayQueryParameters3D.new()
var _walk_ray := PhysicsRayQueryParameters3D.new()
var _floor_ray := PhysicsRayQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()
var _sight_timer := 0.0
## Dernier tir de chaque Requin (temps de la bande, s).
var _last_shot := {}
var _time := 0.0


func _init() -> void:
	_rng.randomize()
	_ray.collision_mask = 1
	_shot_ray.collision_mask = Combat.SHOT_MASK
	_walk_ray.collision_mask = 1 | Vehicle.LAYER_VEHICLES | Vehicle.LAYER_TRAFFIC
	_floor_ray.collision_mask = 1
	_fx = CombatFx.new()
	_fx.name = "Tirs"
	add_child(_fx)


func _ready() -> void:
	EventBus.stimulus_emitted.connect(_on_stimulus)


## Une bande dans le monde de l'île (carte, passants pour le sang).
static func create(world: IslandWorld) -> GangCrew:
	var crew := GangCrew.new()
	crew.name = "Requins"
	if world:
		crew.map = world.map
		crew.pedestrians = world.pedestrians
	return crew


## Apparence d'un Requin : blouson bleu requin, l'air méchant.
static func look(rng: RandomNumberGenerator) -> CharacterLook:
	var l := CharacterLook.random(&"ghetto", rng)
	var S := CharacterLook.Slot
	l.body = &"costaud" if rng.randf() < 0.3 else &"homme"
	l.top = &"veste"
	l.bottom = &"pantalon"
	l.hat = &"casquette" if rng.randf() < 0.3 else &""
	l.colors[S.TOP] = BLUE
	l.colors[S.BOTTOM] = CharacterLook.DENIM[rng.randi() % CharacterLook.DENIM.size()]
	l.colors[S.HAT] = BLUE.darkened(0.3)
	return l


## Le Grand Kévin : 1,55 m, mulet blond, blouson, chaîne et lunettes.
static func boss_look() -> CharacterLook:
	var l := CharacterLook.new()
	var S := CharacterLook.Slot
	l.top = &"veste"
	l.hair = &"mulet"
	l.chain = true
	l.glasses = true
	l.height = 0.86
	l.colors[S.SKIN] = Color(0.9, 0.72, 0.56)
	l.colors[S.HAIR] = CharacterLook.BLOND
	l.colors[S.TOP] = BLUE.lightened(0.15)
	l.colors[S.BOTTOM] = Color(0.95, 0.95, 0.93)
	l.colors[S.SHOES] = Color(0.95, 0.95, 0.95)
	return l


func set_style(new_style: StringName) -> void:
	style = new_style
	if style == &"barracudas":
		name = "Barracudas"
		kill_text = RivalBoat.KILL_TEXT
	elif style == &"securite":
		name = "Securite"
		kill_text = "Abattue par la sécurité privée. Facture envoyée à la famille."


func _member_look() -> CharacterLook:
	if style == &"securite":
		return SiteGuards.guard_look(_rng, &"securite")
	return RivalBoat.look(_rng) if style == &"barracudas" else look(_rng)


## Place `count` Requins (et le chef si `with_boss`) sur les trottoirs autour
## de `center` (ou sur le terre-plein : `open_ground`), à au moins `clear` m
## du centre (une voiture qu'ils gardent).
func spawn(center: Vector3, count: int, with_boss := false, clear := 0.0) -> void:
	var total := count + (1 if with_boss else 0)
	var spots := open_spots(center, total, clear) if open_ground else free_spots(center, total, clear)
	for i in spots.size():
		var g := Gangster.new()
		add_child(g)
		var at: Vector3 = spots[i]
		var heading := atan2(-(center.x - at.x), -(center.z - at.z)) + _rng.randf_range(-1.0, 1.0)
		var is_boss := with_boss and i == 0
		g.setup(self, boss_look() if is_boss else _member_look(), at, heading, is_boss)
		if is_boss:
			g.name = "GrandKevin"
		members.append(g)


## Des places sur les trottoirs (ni sur la chaussée, ni dans les murs) autour
## de `center`, espacées de STREET_GAP.
func free_spots(center: Vector3, count: int, clear := 0.0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if map == null:
		for i in count:
			out.append(center + Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * (clear + 3.0))
		return out
	var radius := maxf(clear, 2.0)
	while out.size() < count and radius < 40.0:
		var n := int(TAU * radius / STREET_GAP)
		for k in n:
			var a := TAU * (k + 0.5 * (int(radius) % 2)) / n
			var p := center + Vector3(cos(a), 0.0, sin(a)) * radius
			var clearance := map.road_clearance_at(p.x, p.z).x
			if clearance < 0.4 or clearance > IslandGenerator.SIDEWALK - 0.3:
				continue
			var ok := true
			for q in out:
				if Vector2(q.x - p.x, q.z - p.z).length() < STREET_GAP:
					ok = false
					break
			if ok:
				p.y = map.ground_at(p.x, p.z)
				out.append(p)
				if out.size() >= count:
					break
		radius += 1.5
	return out


## Des places à terre autour de `center`, hors des conteneurs et des
## bâtiments, espacées de STREET_GAP (un quai, un terre-plein).
func open_spots(center: Vector3, count: int, clear := 0.0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var radius := maxf(clear, 3.0)
	while out.size() < count and radius < 40.0:
		var n := int(TAU * radius / STREET_GAP)
		for k in n:
			var a := TAU * (k + 0.5 * (int(radius) % 2)) / n
			var p := center + Vector3(cos(a), 0.0, sin(a)) * radius
			if map and not _open_at(p):
				continue
			var ok := true
			for q in out:
				if Vector2(q.x - p.x, q.z - p.z).length() < STREET_GAP:
					ok = false
					break
			if ok:
				p.y = map.ground_at(p.x, p.z) if map else center.y
				out.append(p)
				if out.size() >= count:
					break
		radius += 2.5
	return out


## À terre (à 1,5 m du bord), hors des boîtes et des bâtiments.
func _open_at(p: Vector3) -> bool:
	if map.coast_distance_at(p.x, p.z) < 1.5:
		return false
	for b in map.boxes:
		if absf(b.position.x - p.x) > 20.0 or absf(b.position.z - p.z) > 20.0:
			continue
		var rel := Vector2(p.x - b.position.x, p.z - b.position.z).rotated(b.yaw)
		if absf(rel.x) < b.size.x * 0.5 + 1.0 and absf(rel.y) < b.size.z * 0.5 + 1.0:
			return false
	for b in map.buildings:
		if absf(b.position.x - p.x) > 40.0 or absf(b.position.z - p.z) > 40.0:
			continue
		var rel := Vector2(p.x - b.position.x, p.z - b.position.z).rotated(b.yaw)
		if absf(rel.x) < b.size.x * 0.5 + 0.8 and absf(rel.y) < b.size.z * 0.5 + 0.8:
			return false
	return true


func alive_count() -> int:
	var n := 0
	for g in members:
		if is_instance_valid(g) and g.alive:
			n += 1
	return n


func boss() -> Gangster:
	for g in members:
		if is_instance_valid(g) and g.boss:
			return g
	return null


## Le Requin vivant le plus proche de `p` (ou null).
func nearest_alive(p: Vector3) -> Gangster:
	var best: Gangster = null
	var best_d := INF
	for g in members:
		if is_instance_valid(g) and g.alive:
			var d := g.global_position.distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = g
	return best


## La mission est finie : ils restent, et s'en vont quand elle s'éloigne.
func release() -> void:
	released = true


func provoke() -> void:
	if hostile:
		return
	hostile = true
	for g in members:
		g.attack()


# --- Simulation ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_time += delta
	_update_heroine(delta)
	if released and _heroine.distance_to(global_position_of_crew()) > RELEASE_RANGE:
		queue_free()
		return
	_sight_timer -= delta
	if _sight_timer <= 0.0:
		_sight_timer = SIGHT_EVERY
		_update_sight()
	var may_shoot := _player != null and not _player.is_down() and not _player.is_dead()
	for g in members:
		if is_instance_valid(g):
			g.step(delta, _heroine, may_shoot)
	_check_vehicle_hits()


## Centre de la bande (moyenne des postes).
func global_position_of_crew() -> Vector3:
	if members.is_empty():
		return global_position
	var sum := Vector3.ZERO
	for g in members:
		sum += g.post
	return sum / members.size()


func _update_heroine(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null:
		return
	var p := _player.vehicle.global_position if _player.vehicle else _player.global_position
	if _last_heroine != Vector3.INF and delta > 0.0:
		var v := (p - _last_heroine) / delta
		if v.length() > 60.0:
			v = Vector3.ZERO
		_heroine_vel = _heroine_vel.lerp(v, 1.0 - exp(-8.0 * delta))
	_last_heroine = p
	_heroine = p


func _heroine_chest() -> Vector3:
	var in_car := _player != null and _player.vehicle != null
	return _heroine + Vector3.UP * (1.1 if in_car else 1.25)


func _update_sight() -> void:
	var target := _heroine_chest()
	for g in members:
		g.sees = false
		if not g.is_target_valid():
			continue
		var eye := g.global_position + Vector3.UP * 1.6
		var d := eye.distance_to(target)
		if d < sight and _sees(eye, target):
			g.sees = true
			if d < aggro_range and not released:
				provoke()


func _sees(eye: Vector3, target: Vector3) -> bool:
	if not is_inside_tree():
		return false
	_ray.from = eye
	_ray.to = target
	return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


func set_melee(on: bool) -> void:
	melee = on
	if on:
		kill_text = "Assommée à coups de batte par les Requins"
	for g in members:
		g.gun.mesh = WeaponModel.mesh(Gangster.BAT if on else Gangster.GUN)


## Un coup de batte (bande au corps à corps) : elle le prend si elle est
## encore à portée, à pied. Pas plus de MAX_SHOOTERS à frapper à la fois
## (`may_fire`).
func strike(g: Gangster) -> void:
	_last_shot[g] = _time
	if _player == null or _player.vehicle != null:
		return
	if Vector2(_heroine.x - g.global_position.x, _heroine.z - g.global_position.z).length() > Gangster.MELEE_REACH + 0.4:
		return
	_player.hurt(MELEE_DAMAGE, kill_text)
	if _fx:
		_fx.play(&"batte", _heroine + Vector3.UP * 1.2, -2.0)


## Ce Requin peut-il tirer maintenant ? (Le chef, toujours.)
func may_fire(g: Gangster) -> bool:
	if g.boss or _last_shot.has(g) and _time - float(_last_shot[g]) < SHOOTER_MEMORY:
		return true
	var shooting := 0
	for other: Gangster in _last_shot:
		if other != g and is_instance_valid(other) and other.alive and not other.boss 				and _time - float(_last_shot[other]) < SHOOTER_MEMORY:
			shooting += 1
	return shooting < MAX_SHOOTERS


## Une balle de Requin vers l'héroïne.
func fire(g: Gangster, target: Vector3) -> void:
	_last_shot[g] = _time
	var muzzle := g.muzzle()
	# Un de ses équipiers plus près (Les Affaires 4/6) : c'est lui qui prend.
	var squad := Squad.current
	var decoy := squad.decoy_for(muzzle, muzzle.distance_to(_heroine), _rng) if squad and squad != self else null
	if decoy:
		_fire_at_mate(g, muzzle, decoy)
		return
	var chest := _heroine_chest() if target.distance_to(_heroine) < 0.5 else target + Vector3.UP * 1.25
	var d := muzzle.distance_to(chest)
	var chance := lerpf(ACCURACY.x, ACCURACY.y, clampf(d / Gangster.SHOOT_RANGE, 0.0, 1.0))
	chance *= 1.0 - clampf(_heroine_vel.length() / 16.0, 0.0, 0.5)
	if _player and _player.vehicle:
		chance *= 0.45
	if g.boss:
		chance *= 1.2
	var weapon := WeaponCatalog.find(Gangster.GUN)
	var hit := _rng.randf() < chance and _clear_shot(muzzle, chest)
	var dir := (chest - muzzle).normalized()
	var stop := chest
	if hit and _player:
		_player.hurt(SHOT_DAMAGE, kill_text)
		_fx.impact(chest, -dir, true)
	elif is_inside_tree():
		dir = Combat.spread(dir, 4.0, _rng)
		_shot_ray.from = muzzle
		_shot_ray.to = muzzle + dir * (d + 25.0)
		_shot_ray.exclude = []
		var wall := get_world_3d().direct_space_state.intersect_ray(_shot_ray)
		stop = wall["position"] if not wall.is_empty() else _shot_ray.to
		if not wall.is_empty():
			_fx.impact(stop, wall["normal"], false)
	_fx.muzzle_flash(muzzle, dir, 0.8)
	_fx.tracer(muzzle, stop)
	_fx.play(weapon.sound if weapon else &"pistolet", muzzle, -2.0)
	EventBus.stimulus_emitted.emit(&"coup_de_feu", muzzle, 40.0, g)


func _fire_at_mate(g: Gangster, muzzle: Vector3, mate: Follower) -> void:
	var chest := mate.aim_point()
	var d := muzzle.distance_to(chest)
	var chance := lerpf(ACCURACY.x, ACCURACY.y, clampf(d / Gangster.SHOOT_RANGE, 0.0, 1.0))
	var dir := (chest - muzzle).normalized()
	var stop := chest
	if _rng.randf() < chance:
		mate.take_hit(Squad.DECOY_DAMAGE, muzzle, dir, null)
		_fx.impact(chest, -dir, true)
	else:
		stop = muzzle + Combat.spread(dir, 4.0, _rng) * (d + 15.0)
	var weapon := WeaponCatalog.find(Gangster.GUN)
	_fx.muzzle_flash(muzzle, dir, 0.8)
	_fx.tracer(muzzle, stop)
	_fx.play(weapon.sound if weapon else &"pistolet", muzzle, -2.0)
	EventBus.stimulus_emitted.emit(&"coup_de_feu", muzzle, 40.0, g)


func _clear_shot(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return true
	_shot_ray.from = from
	_shot_ray.to = to
	var exclude: Array[RID] = []
	if _player:
		exclude.append(_player.get_rid())
		if _player.vehicle:
			exclude.append(_player.vehicle.get_rid())
	_shot_ray.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(_shot_ray).is_empty()


## Un Requin touché : toute la bande attaque. Le dernier qui tombe : ralenti.
func on_member_hit(_g: Gangster, killed: bool) -> void:
	provoke()
	if killed and alive_count() == 0:
		SlowMotion.request(&"dernier", LAST_SLOW, LAST_SLOW_TIME, 10, true)


## Elle tire près d'eux : ils comprennent.
func _on_stimulus(kind: StringName, at: Vector3, _radius: float, source: Node) -> void:
	if kind == &"coup_de_feu" and source is Player and not released \
			and at.distance_to(global_position_of_crew()) < 35.0:
		provoke()


## Les véhicules qui roulent renversent les Requins.
func _check_vehicle_hits() -> void:
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or v.sleeping or v.freeze:
			continue
		var vel := v.linear_velocity
		if vel.length_squared() < 9.0:
			continue
		var half := v.data.body_size * 0.5
		for g in members:
			if not g.is_hittable() or g.global_position.distance_squared_to(v.global_position) > 36.0:
				continue
			var local := v.global_transform.affine_inverse() * (g.global_position + Vector3.UP * 0.9)
			if absf(local.x) < half.x + 0.3 and absf(local.z) < half.z + 0.3 and local.y > -0.7 and local.y < 2.5:
				g.hit_by_vehicle(vel, v.global_position)
				v.apply_central_impulse(-vel.normalized() * minf(vel.length(), 20.0) * 60.0)
				EventBus.stimulus_emitted.emit(&"accident", g.global_position, 30.0, v)


# --- Outils pour les Requins -----------------------------------------------------------

func surface_height(p: Vector3) -> float:
	if solid_floors or p.y < Interiors.SURFACE_FROM:
		var y := floor_below(self, _floor_ray, p)
		if not is_nan(y):
			return y
		if p.y < Interiors.SURFACE_FROM:
			# Plancher pas encore dans le monde physique (tout juste construit).
			return p.y
	return map.ground_at(p.x, p.z) if map else p.y


## Le plancher (ou le terrain) juste sous `p` : un rayon de 1,2 m au-dessus à
## 3 m en dessous ; NAN si rien.
static func floor_below(node: Node3D, ray: PhysicsRayQueryParameters3D, p: Vector3) -> float:
	if not node.is_inside_tree():
		return NAN
	ray.from = p + Vector3.UP * 1.2
	ray.to = p + Vector3.DOWN * 3.0
	var hit := node.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else NAN


func blocked(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return false
	_walk_ray.from = from
	_walk_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_walk_ray)
	return not hit.is_empty() and (hit["normal"] as Vector3).y <= 0.6


func wall(from: Vector3, to: Vector3) -> Dictionary:
	if not is_inside_tree():
		return {}
	_ray.from = from
	_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or (hit["normal"] as Vector3).y > 0.6:
		return {}
	return hit


func blood(at: Vector3, size: float) -> void:
	if pedestrians:
		pedestrians.spawn_blood(at, size)
