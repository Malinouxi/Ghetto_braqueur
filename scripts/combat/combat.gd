class_name Combat
extends Node
## Le combat de l'héroïne à pied (enfant du Player).
##
## - Visée automatique : la cible est choisie dans le regard de la caméra
##   (proche, bien en face, visible ; elle reste accrochée tant qu'elle est
##   valable). On peut en choisir une autre en touchant l'écran dessus
##   (« Tab » sur PC) : elle reste verrouillée quelques secondes.
## - « Tirer » / « Frapper » (garder appuyé : on continue) ; rechargement
##   automatique ; cliquetis quand c'est vide.
## - « Viser » (arme à feu) : on braque sans tirer. Un passant lève les mains
##   (et finit par lâcher son portefeuille), un conducteur pile et lève les
##   mains (on peut alors le sortir de sa voiture sans violence).
## - Chaque coup prévient le monde : stimulus pour les passants
##   (EventBus.stimulus_emitted) et crime pour la police (EventBus.crime_committed).
##
## Les cibles sont les nœuds du groupe TARGET_GROUP. Elles fournissent :
## is_target_valid(), can_take_hit(), aim_point(), hit_capsule() -> [a, b, rayon],
## take_hit(dégâts, d'où, direction, arme) -> tué ?, is_threat(),
## et facultativement aimed_at(d'où, par qui) et is_airborne() (en l'air,
## l'hélicoptère de la police : visé plus haut et plus loin, AIR_REACH), et
## aim_hull() (m : ce qui l'entoure de si près ne la cache pas, ni des balles ;
## le témoin au fond de sa cabine).

const TARGET_GROUP := &"cible"
## Corps à corps : elle se tourne vers une victime à moins de ça (m).
const MELEE_TURN_RANGE := 3.5
## Cône de la visée automatique autour du regard (cosinus du demi-angle, 63°).
const AUTO_CONE := 0.45
## Tout près, on vise aussi sur le côté (pas derrière).
const CLOSE_RANGE := 5.0
const RETARGET := 0.15
## Cible choisie à la main : verrouillée ce temps-là (s).
const LOCK_TIME := 4.0
## Après un tir, on garde la pose de visée un instant (s).
const AIM_HOLD := 0.9
## Hauteur d'où partent les balles (la poitrine), au-dessus des pieds (m).
const CHEST := 1.35
## Ce qui arrête une balle : décor, véhicules (les personnes sont testées à part).
## Balle qui compte double contre le mobilier (dégâts).
const HEAVY_BULLET := 45.0
const SHOT_MASK := 1 | Vehicle.LAYER_VEHICLES | Vehicle.LAYER_TRAFFIC
const SWING_TIME := 0.32
## Le coup porte à ce moment du geste (s après le début).
const SWING_HIT := 0.12
## Arrêt sur image d'un coup qui porte (ms réelles), et du coup qui tue.
const MELEE_STOP_MS := 45.0
const MELEE_KILL_STOP_MS := 80.0
## Une arme braquée fait lever les mains aux conducteurs jusque-là (m).
const THREAT_RANGE := 14.0
## Intervalle minimal entre deux bruits signalés aux passants (s).
const NOISE_EVERY := 0.4
## Intervalle minimal entre deux crimes du même genre (s).
const CRIME_EVERY := 3.0
const MENACE_EVERY := 6.0
## Vers le ciel (une cible en l'air), rien n'arrête la balle : la portée de
## l'arme × ça ; la coque de la cible ne cache pas la cible (AIR_HULL m).
const AIR_REACH := 1.8
const AIR_HULL := 3.0
## Visée auto : bonus du témoin qui appelle la police (note plus petite = mieux).
const CALLER_BONUS := 0.4
## Grenade lancée sans cible : à cette distance devant elle (m).
const GRENADE_DEFAULT := 14.0
## Elle vise ça plus court que la cible (m) : la grenade roule après.
const GRENADE_SHORT := 2.0
## Balle de golf explosive : vitesse vers le haut au départ (m/s).
const GOLF_LOFT := 3.0
## Lance-flammes : dégâts à chaque bouffée sur un véhicule dans le jet.
const FLAME_VEHICLE := 0.02
## Les flammes restent allumées ça après la dernière bouffée (s).
const FLAME_LINGER := 0.15

var player: Player
var arsenal: Arsenal
## Temps restant avant la fin du rechargement (0 : pas en train de recharger).
var reloading := 0.0

var _target_id := 0
var _locked := 0.0
var _retarget := 0.0
var _cooldown := 0.0
var _aim_hold := 0.0
var _swing := 0.0
var _swing_pending := false
var _left_punch := false
var _empty_click := 0.0
var _noise_cd := 0.0
var _crime_cd := {}
var _threat_scan := 0.0
## Canon du minigun lancé (s de gâchette tenue, jusqu'à spin_up).
var spin := 0.0
var _flame_time := 0.0
var _flame: CPUParticles3D
var _flame_sound: AudioStreamPlayer3D
var _gun: MeshInstance3D
var _fx: CombatFx
var _ray := PhysicsRayQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()

static var _aim_offsets := {}


func setup(owner_player: Player) -> void:
	player = owner_player
	arsenal = GameState.arsenal
	_rng.randomize()
	_ray.collision_mask = SHOT_MASK
	_ray.exclude = [player.get_rid()]
	_fx = CombatFx.new()
	_fx.name = "Effets"
	add_child(_fx)
	_flame = _build_flame()
	_flame_sound = AudioStreamPlayer3D.new()
	_flame_sound.name = "Flammes"
	_flame_sound.stream = CombatSounds.get_sound(&"flammes")
	_flame_sound.unit_size = 10.0
	_flame_sound.max_distance = 80.0
	add_child(_flame_sound)
	_gun = MeshInstance3D.new()
	_gun.name = "Arme"
	_gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gun.visible = false
	player.visual.add_child(_gun)
	arsenal.changed.connect(_on_arsenal_changed)
	InputRouter.tapped.connect(_on_tap)
	_on_arsenal_changed()


func weapon() -> WeaponData:
	return arsenal.weapon()


## Elle conduit : pas d'arme (passagère, si).
func _at_the_wheel() -> bool:
	return player.vehicle != null and player.chauffeur == null


## Passagère de `v` (null : non) : la carrosserie ne gêne plus ses balles.
func ride(v: Vehicle) -> void:
	var skip: Array[RID] = [player.get_rid()]
	if v:
		skip.append(v.get_rid())
	_ray.exclude = skip


## La cible actuelle, ou null.
func target() -> Node3D:
	if _target_id == 0:
		return null
	var t := instance_from_id(_target_id) as Node3D
	if t == null or not t.is_inside_tree():
		_target_id = 0
		return null
	return t


## Cible à montrer à l'écran (seulement avec une arme à feu en main).
func shown_target() -> Node3D:
	if _at_the_wheel() or player.is_down() or not weapon().is_gun():
		return null
	return target()


func is_locked() -> bool:
	return _locked > 0.0 and target() != null


## Pose du haut du corps (CharacterVisual.Pose) : viser, frapper, ou rien.
func upper_pose() -> int:
	var w := weapon()
	if w.melee:
		return w.pose if _swing > 0.0 else CharacterVisual.Pose.NONE
	if reloading > 0.0:
		return CharacterVisual.Pose.RELOAD
	if _aim_hold <= 0.0:
		return CharacterVisual.Pose.NONE
	return w.pose


## Orientation imposée au personnage (vers la cible), ou NAN : libre.
func facing_yaw() -> float:
	var t := target()
	var dir := Vector3.ZERO
	if _swing > 0.0:
		if t == null:
			return NAN
		dir = t.global_position - player.global_position
	elif _aim_hold > 0.0 and reloading <= 0.0:
		dir = t.global_position - player.global_position if t else _view_forward()
	else:
		return NAN
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return NAN
	var pose := upper_pose()
	var offset := aim_offset(pose) if pose != CharacterVisual.Pose.SWING else 0.0
	return atan2(-dir.x, -dir.z) - offset


## Appelé à chaque image de physique quand l'héroïne est à pied et debout.
func step(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_aim_hold = maxf(_aim_hold - delta, 0.0)
	_empty_click = maxf(_empty_click - delta, 0.0)
	_noise_cd = maxf(_noise_cd - delta, 0.0)
	_locked = maxf(_locked - delta, 0.0)
	for kind: StringName in _crime_cd.keys():
		_crime_cd[kind] = maxf(float(_crime_cd[kind]) - delta, 0.0)
	var w := weapon()
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			reloading = 0.0
			arsenal.reload()
	_update_target(delta, w)
	if _swing > 0.0:
		_swing -= delta
		if _swing_pending and _swing <= SWING_TIME - SWING_HIT:
			_swing_pending = false
			_melee_hit(w)
	var attack := Input.is_action_pressed(&"attack")
	_update_flame(delta)
	if w.melee:
		if attack and _cooldown <= 0.0:
			_start_swing(w)
		return
	# Minigun : le canon tourne avant de tirer.
	if w.spin_up > 0.0:
		if attack and reloading <= 0.0 and arsenal.total_ammo() > 0:
			if spin <= 0.0:
				_fx.play(&"moulinet", _muzzle_world(), -4.0)
			spin = minf(spin + delta, w.spin_up)
			_aim_hold = maxf(_aim_hold, 0.3)
		else:
			spin = maxf(spin - delta * 2.0, 0.0)
	if attack and _cooldown <= 0.0 and reloading <= 0.0 and spin >= w.spin_up:
		_fire(w, Input.is_action_just_pressed(&"attack"))
	if Input.is_action_pressed(&"aim"):
		_aim_hold = maxf(_aim_hold, 0.25)
		if reloading <= 0.0:
			_threaten(delta)


## Ce que l'arme lui laisse de sa vitesse à pied (le minigun pèse quand elle tire).
func speed_factor() -> float:
	var w := weapon()
	return w.fire_slow if _aim_hold > 0.0 or spin > 0.0 else 1.0


## En voiture, à terre : rien en cours.
func idle() -> void:
	spin = 0.0
	_flame_time = 0.0
	if _flame:
		_flame.emitting = false
		_flame_sound.stop()
	_aim_hold = 0.0
	_swing = 0.0
	_swing_pending = false
	reloading = 0.0
	_target_id = 0
	_locked = 0.0


## Arme suivante (on saute les armes à feu vides).
func cycle_weapon() -> void:
	reloading = 0.0
	_swing = 0.0
	_swing_pending = false
	_aim_hold = 0.0
	arsenal.next()


## Cible suivante (de gauche à droite dans le regard), verrouillée un moment.
func next_target() -> void:
	var w := weapon()
	var eye := _chest()
	var forward := _view_forward()
	var right := forward.cross(Vector3.UP)
	var options: Array = []
	for node in get_tree().get_nodes_in_group(TARGET_GROUP):
		var t := node as Node3D
		if t == null or not _can_aim_at(t):
			continue
		var p: Vector3 = t.call(&"aim_point")
		var to := p - eye
		to.y = 0.0
		if to.length() > _range(w) or to.normalized().dot(forward) < 0.0 or not _line_of_sight(p):
			continue
		options.append([atan2(to.dot(right), to.dot(forward)), t])
	if options.is_empty():
		return
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var current := target()
	var pick: Node3D = options[0][1]
	for i in options.size():
		if options[i][1] == current:
			pick = options[(i + 1) % options.size()][1]
			break
	_set_target(pick)
	_locked = LOCK_TIME


## Toucher l'écran sur quelqu'un : il devient la cible.
func _on_tap(pos: Vector2) -> void:
	if player == null or _at_the_wheel() or player.is_down() or not weapon().is_gun():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var radius := get_viewport().get_visible_rect().size.y * 0.1
	var best: Node3D = null
	var best_d := radius
	for node in get_tree().get_nodes_in_group(TARGET_GROUP):
		var t := node as Node3D
		if t == null or not _can_aim_at(t):
			continue
		var p: Vector3 = t.call(&"aim_point")
		if camera.is_position_behind(p) or p.distance_to(_chest()) > _reach_for(t, weapon()) * 1.2:
			continue
		var d := camera.unproject_position(p).distance_to(pos)
		if d < best_d and _line_of_sight(p, _hull(t)):
			best_d = d
			best = t
	if best:
		_set_target(best)
		_locked = LOCK_TIME


func _unhandled_input(event: InputEvent) -> void:
	if player == null or _at_the_wheel() or player.is_down():
		return
	if event.is_action_pressed(&"next_weapon"):
		cycle_weapon()
	elif event.is_action_pressed(&"next_target"):
		next_target()


func _process(_delta: float) -> void:
	if player == null:
		return
	var v := player.visual
	var shown := _gun.mesh != null and (player.leaning if player.vehicle else v.get_parent() == player.model) \
			and v.hand_known()
	_gun.visible = shown
	if shown:
		_gun.transform = v.hand()


func _on_arsenal_changed() -> void:
	_gun.mesh = WeaponModel.mesh(arsenal.current, arsenal.mods_of())


# --- Cible -------------------------------------------------------------------------

func _update_target(delta: float, w: WeaponData) -> void:
	var t := target()
	if t and not _can_aim_at(t):
		_set_target(null)
		_locked = 0.0
	_retarget -= delta
	if _retarget > 0.0:
		return
	_retarget = RETARGET
	t = target()
	if t and _locked > 0.0:
		var p: Vector3 = t.call(&"aim_point")
		if p.distance_to(_chest()) > _reach_for(t, w) * 1.2 or not _line_of_sight(p, _hull(t)):
			_set_target(null)
			_locked = 0.0
		return
	_set_target(_best_target(w, t))


## La meilleure cible pour cette arme (null : personne).
func _best_target(w: WeaponData, current: Node3D) -> Node3D:
	var eye := _chest()
	var forward := _model_forward() if w.melee else _view_forward()
	var range_m := _range(w)
	var options: Array = []
	for node in get_tree().get_nodes_in_group(TARGET_GROUP):
		var t := node as Node3D
		if t == null or not _can_aim_at(t):
			continue
		var p: Vector3 = t.call(&"aim_point")
		var air := not w.melee and is_airborne(t)
		var score := target_score(eye, forward, p, range_m * (AIR_REACH if air else 1.0), air)
		# Passagère : ce qui la menace se vise tout autour de la voiture.
		if is_inf(score) and not w.melee and player.is_passenger() and bool(t.call(&"is_threat")):
			var d := eye.distance_to(p)
			score = 0.4 + d / range_m if d < range_m else INF
		if is_inf(score):
			continue
		if t == current:
			score -= 0.3
		if t.call(&"is_threat"):
			score -= 0.5
		# Un témoin qui court appeler la police (ou qui appelle) passe avant les
		# autres passants : c'est lui qu'elle veut faire taire.
		elif t.has_method(&"is_calling") and bool(t.call(&"is_calling")):
			score -= CALLER_BONUS
		options.append([score, t, p])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# Les murs : on ne teste que les meilleures.
	for i in mini(options.size(), 4):
		if _line_of_sight(options[i][2], _hull(options[i][1])):
			return options[i][1]
	return null


## Note d'une cible possible (plus petit = mieux, INF = hors de question) :
## proche et bien en face du regard `forward` (horizontal, normé) ; `steep` :
## une cible en l'air, aussi haut qu'elle soit.
static func target_score(eye: Vector3, forward: Vector3, point: Vector3, range_m: float, steep := false) -> float:
	var to := point - eye
	var d := to.length()
	if d > range_m or d < 0.05:
		return INF
	var flat := Vector3(to.x, 0.0, to.z)
	var dot := forward.dot(flat.normalized()) if flat.length_squared() > 0.0001 else 1.0
	if dot < AUTO_CONE and not (d < CLOSE_RANGE and dot > -0.3):
		return INF
	if not steep and absf(to.y) > maxf(4.0, flat.length() * 0.8):
		return INF
	return d / range_m + (1.0 - dot) * 1.2


## Rien (décor, véhicule) entre la poitrine de l'héroïne et `point` (à
## `hull` m près : la coque de la cible elle-même).
func _line_of_sight(point: Vector3, hull := 0.0) -> bool:
	_ray.from = _chest()
	_ray.to = point
	var hit := player.get_world_3d().direct_space_state.intersect_ray(_ray)
	return hit.is_empty() or (hull > 0.0 and (hit["position"] as Vector3).distance_to(point) < hull)


func _can_aim_at(t: Node3D) -> bool:
	# Ses équipiers (Les Affaires 4/6) : jamais visés d'office.
	if t is Follower:
		return false
	return t.is_visible_in_tree() and bool(t.call(&"is_target_valid"))


## Une cible en l'air (is_airborne) ?
static func is_airborne(t: Node3D) -> bool:
	return t.has_method(&"is_airborne") and bool(t.call(&"is_airborne"))


## Portée de l'arme `w` sur la cible `t` (plus loin vers le ciel).
func _reach_for(t: Node3D, w: WeaponData) -> float:
	return _range(w) * (AIR_REACH if not w.melee and is_airborne(t) else 1.0)


func _hull(t: Node3D) -> float:
	if is_airborne(t):
		return AIR_HULL
	return float(t.call(&"aim_hull")) if t.has_method(&"aim_hull") else 0.0


func _set_target(t: Node3D) -> void:
	_target_id = t.get_instance_id() if t else 0


func _range(w: WeaponData) -> float:
	return MELEE_TURN_RANGE if w.melee else w.reach


# --- Armes à feu --------------------------------------------------------------------

## `pressed` : la gâchette vient d'être pressée (pas maintenue).
func _fire(w: WeaponData, pressed: bool) -> void:
	if arsenal.clip_ammo() <= 0:
		if arsenal.reserve_ammo() > 0:
			_start_reload(w)
		elif _empty_click <= 0.0:
			_empty_click = 0.5
			_fx.play(&"vide", _muzzle_world())
			if pressed:
				EventBus.toast_requested.emit("Clic. Plus de munitions : va voir un armurier.")
		return
	arsenal.consume()
	_cooldown = w.interval
	_aim_hold = AIM_HOLD
	if w.projectile != &"":
		_launch(w)
		return
	if w.flame:
		_flame_puff(w)
		return
	var eye := _chest()
	var t := target()
	var aim: Vector3 = t.call(&"aim_point") if t else eye + _view_forward() * w.reach
	var dir := (aim - eye).normalized()
	var muzzle := _muzzle_world()
	for i in w.pellets:
		_shoot(eye, spread(dir, w.spread_deg, _rng), w, muzzle)
	player.visual.recoil(1.0 if w.pellets > 1 else (0.35 if w.interval < 0.15 else 0.6))
	_fx.muzzle_flash(muzzle, dir, 0.45 if w.silenced else (1.4 if w.pellets > 1 else 1.0))
	_fx.play(w.sound, muzzle)
	_report(&"coup_de_feu", w.noise_radius)
	# Au silencieux, il faut l'avoir vue tirer (Police.HEARD).
	_crime(&"tir_silencieux" if w.silenced else &"coups_de_feu", player.global_position, 2, CRIME_EVERY)
	if arsenal.clip_ammo() == 0 and arsenal.reserve_ammo() > 0:
		_start_reload(w)


# --- Lance-flammes ---------------------------------------------------------------

## Une bouffée de feu : tout ce qui est dans le cône, à portée et sans mur
## devant, brûle ; les véhicules s'abîment (et finissent par sauter).
func _flame_puff(w: WeaponData) -> void:
	_flame_time = FLAME_LINGER
	var eye := _chest()
	var t := target()
	var aim: Vector3 = t.call(&"aim_point") if t else eye + _view_forward() * w.reach
	var dir := (aim - eye).normalized()
	_flame.global_position = _muzzle_world()
	_flame.direction = dir
	var cone := cos(deg_to_rad(w.spread_deg))
	for node in get_tree().get_nodes_in_group(TARGET_GROUP):
		var n := node as Node3D
		if n == null or not n.is_visible_in_tree() or not bool(n.call(&"can_take_hit")):
			continue
		var p: Vector3 = n.call(&"aim_point")
		if not in_flame(eye, dir, p, w.reach, cone) or not _line_of_sight(p):
			continue
		var killed: bool = n.call(&"take_hit", w.damage, player.global_position, dir, w)
		if killed:
			_crime(&"meurtre", n.global_position, 3, 0.0)
		elif n.is_inside_tree():
			Burning.ignite(n, player)
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or v == player.vehicle:
			continue
		var p := v.global_position + Vector3.UP * 0.8
		if in_flame(eye, dir, p, w.reach + 1.5, cone * 0.98):
			v.damage(FLAME_VEHICLE)
			if v.driver is TrafficCar:
				(v.driver as TrafficCar).panic(player.global_position)
	_report(&"coup_de_feu", w.noise_radius)
	_crime(&"coups_de_feu", player.global_position, 2, CRIME_EVERY)
	if arsenal.clip_ammo() == 0 and arsenal.reserve_ammo() > 0:
		_start_reload(w)


## `point` est dans le jet (cône de cosinus `cone` autour de `dir`, jusqu'à `reach`) ?
static func in_flame(eye: Vector3, dir: Vector3, point: Vector3, reach: float, cone: float) -> bool:
	var to := point - eye
	var d := to.length()
	if d > reach:
		return false
	return d < 1.0 or dir.dot(to / d) >= cone


## Les flammes et leur grondement, tant qu'elle arrose.
func _update_flame(delta: float) -> void:
	_flame_time = maxf(_flame_time - delta, 0.0)
	var on := _flame_time > 0.0
	_flame.emitting = on
	if on:
		_flame.global_position = _muzzle_world()
		_flame_sound.global_position = _flame.global_position
		if not _flame_sound.playing:
			_flame_sound.play()
	elif _flame_sound.playing:
		_flame_sound.stop()


func _build_flame() -> CPUParticles3D:
	var f := VehicleModel.build_wheel_particles()
	f.name = "Jet"
	f.top_level = true
	f.amount = 70
	ParticleBuffer.blank(f)
	f.lifetime = 0.55
	f.local_coords = false
	f.spread = 7.0
	f.initial_velocity_min = 13.0
	f.initial_velocity_max = 17.0
	f.gravity = Vector3(0, 3.0, 0)
	f.damping_min = 6.0
	f.damping_max = 10.0
	f.scale_amount_min = 0.35
	f.scale_amount_max = 0.8
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	f.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1.0, 0.95, 0.6), Color(1.0, 0.7, 0.2), Color(0.95, 0.3, 0.03), Color(0.2, 0.1, 0.05, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.55, 1.0])
	f.color_ramp = ramp
	f.visibility_aabb = AABB(Vector3(-15, -5, -15), Vector3(30, 10, 30))
	add_child(f)
	f.emitting = false
	return f


## Roquette (vers la cible, ou droit devant), grenade ou Molotov (en cloche,
## vers la cible ou à `GRENADE_DEFAULT` m devant).
func _launch(w: WeaponData) -> void:
	var muzzle := _muzzle_world()
	var t := target()
	var velocity: Vector3
	if w.projectile == &"grenade" or w.projectile == &"molotov":
		var spot: Vector3 = t.global_position if t else player.global_position + _view_forward() * GRENADE_DEFAULT
		# La grenade roule encore un peu : on vise un peu court (le Molotov
		# se brise où il tombe).
		if w.projectile == &"grenade":
			var back := _flat(player.global_position - spot)
			spot += back * minf(GRENADE_SHORT, spot.distance_to(player.global_position) * 0.2)
		velocity = throw_velocity(muzzle, spot, Projectile.GRAVITY)
	elif w.projectile == &"golf":
		# Frappée au fer : presque à plat, elle rebondit jusqu'à la cible.
		var spot: Vector3 = t.global_position if t else player.global_position + _view_forward() * w.reach
		var flat := _flat(spot - player.global_position)
		velocity = flat * w.projectile_speed + Vector3.UP * GOLF_LOFT
	else:
		var aim: Vector3 = t.call(&"aim_point") if t else _chest() + _view_forward() * w.reach
		velocity = (aim - muzzle).normalized() * w.projectile_speed
	var parent := player.get_parent()
	Projectile.launch(parent, w, muzzle, velocity, player, [player.get_rid()])
	if w.pose == CharacterVisual.Pose.SWING:
		player.visual.strike(0.4, false, 0.3)
	else:
		player.visual.recoil(1.0)
	if w.projectile == &"roquette":
		_fx.muzzle_flash(muzzle, velocity, 1.8)
	_fx.play(w.sound, muzzle)
	_report(&"coup_de_feu", w.noise_radius)
	_crime(&"coups_de_feu", player.global_position, 2, CRIME_EVERY)
	if arsenal.clip_ammo() == 0 and arsenal.reserve_ammo() > 0:
		_start_reload(w)


## Vitesse de lancer pour retomber en `spot` : un vol plus long quand c'est
## loin (cloche), borné.
static func throw_velocity(from: Vector3, spot: Vector3, gravity: float) -> Vector3:
	var flat := Vector3(spot.x - from.x, 0.0, spot.z - from.z)
	var time := clampf(flat.length() / 14.0, 0.55, 1.5)
	var v := flat / time
	v.y = (spot.y - from.y) / time + 0.5 * gravity * time
	return v


func _start_reload(w: WeaponData) -> void:
	if reloading > 0.0 or not arsenal.can_reload():
		return
	reloading = w.reload_time
	_fx.play(&"recharge", player.global_position + Vector3.UP, -6.0)


## Une balle (ou un plomb) : décor d'abord, puis la personne la plus proche
## sur la ligne avant le mur.
func _shoot(eye: Vector3, dir: Vector3, w: WeaponData, muzzle: Vector3) -> void:
	# Vers le ciel, la balle porte plus loin (rien devant).
	var end := eye + dir * w.reach * (AIR_REACH if dir.y > 0.35 else 1.0)
	_ray.from = eye
	_ray.to = end
	var hit := player.get_world_3d().direct_space_state.intersect_ray(_ray)
	var stop: Vector3 = hit["position"] if not hit.is_empty() else end
	var blocked := eye.distance_to(stop)
	var victim: Node3D = null
	var best := INF
	for node in get_tree().get_nodes_in_group(TARGET_GROUP):
		var t := node as Node3D
		if t == null or not t.is_visible_in_tree() or not bool(t.call(&"can_take_hit")):
			continue
		# Une cible à coque (le témoin dans sa cabine) : ce qui la touche presque
		# n'arrête pas la balle.
		var hull := _hull(t) if not hit.is_empty() else 0.0
		var reach_to := end if hull > 0.0 else stop
		# Tri grossier avant le calcul exact.
		var c := Geometry3D.get_closest_point_to_segment(t.global_position + Vector3.UP, eye, reach_to)
		if c.distance_squared_to(t.global_position + Vector3.UP) > 4.0:
			continue
		var capsule: Array = t.call(&"hit_capsule")
		var along := ray_hits_capsule(eye, reach_to, capsule[0], capsule[1], capsule[2])
		if along < 0.0:
			continue
		var d := along * eye.distance_to(reach_to)
		if d > blocked + hull or d >= best:
			continue
		best = d
		victim = t
	if victim:
		var at := eye + (end - eye).normalized() * best
		var killed: bool = victim.call(&"take_hit", w.damage_at(eye.distance_to(at)), player.global_position, dir, w)
		_fx.impact(at, -dir, true)
		_on_hit(victim, killed, w)
		stop = at
	elif not hit.is_empty():
		_fx.impact(stop, hit["normal"], false)
		EventBus.bullet_hit.emit(stop, dir, hit["collider"])
		var v := hit["collider"] as Vehicle
		if v:
			# Sur la tôle, ça fait des étincelles (J9).
			Sparks.burst(stop, hit["normal"], 8)
		if v and v.driver is TrafficCar:
			(v.driver as TrafficCar).panic(player.global_position)
	if victim == null and Breakables.current:
		Breakables.current.bullet_line(eye, stop, player, 2 if w.damage >= HEAVY_BULLET else 1)
	_fx.tracer(muzzle, stop)


## Position (0 à 1) le long du segment `from`-`to` où il touche la capsule
## `a`-`b` de rayon `radius`, ou -1.
static func ray_hits_capsule(from: Vector3, to: Vector3, a: Vector3, b: Vector3, radius: float) -> float:
	var points := Geometry3D.get_closest_points_between_segments(from, to, a, b)
	var p: Vector3 = points[0]
	var q: Vector3 = points[1]
	if p.distance_to(q) > radius:
		return -1.0
	var length := from.distance_to(to)
	return from.distance_to(p) / length if length > 0.0001 else 0.0


## Direction `dir` déviée au hasard dans un cône de `degrees` (demi-angle).
static func spread(dir: Vector3, degrees: float, rng: RandomNumberGenerator) -> Vector3:
	if degrees <= 0.0:
		return dir
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var r := tan(deg_to_rad(degrees)) * sqrt(rng.randf())
	var a := rng.randf() * TAU
	return (dir + side * cos(a) * r + up * sin(a) * r).normalized()


func _muzzle_world() -> Vector3:
	if _gun.visible:
		return _gun.global_transform * WeaponModel.muzzle(arsenal.current, arsenal.mods_of())
	return _chest() + _model_forward() * 0.5


# --- Corps à corps ----------------------------------------------------------------

## Un coup de l'arme de corps à corps en main, sans attendre le bouton (le
## putt de la partie de golf avec le Don).
func swing() -> void:
	if weapon().melee:
		_start_swing(weapon())


func _start_swing(w: WeaponData) -> void:
	_cooldown = w.interval
	_swing = SWING_TIME
	_swing_pending = true
	# Aux poings, une droite, une gauche.
	_left_punch = w.pose == CharacterVisual.Pose.PUNCH and not _left_punch
	player.visual.strike(SWING_TIME, _left_punch)


func _melee_hit(w: WeaponData) -> void:
	var origin := player.global_position
	var forward := _model_forward()
	var best: Node3D = null
	var best_d := w.reach + 0.35
	for node in get_tree().get_nodes_in_group(TARGET_GROUP):
		var t := node as Node3D
		if t == null or not t.is_visible_in_tree() or not bool(t.call(&"can_take_hit")):
			continue
		var to := t.global_position - origin
		if absf(to.y) > 1.5:
			continue
		to.y = 0.0
		var d := to.length()
		if d < best_d and (d < 0.6 or forward.dot(to / d) > 0.35):
			best_d = d
			best = t
	var hand := origin + Vector3.UP * 1.3 + forward * 0.6
	if best == null:
		# Personne : le mobilier prend (les poings font moitié moins).
		var power := 1 if w.id == Arsenal.FISTS else 2
		if Breakables.current and Breakables.current.strike(origin, forward, w.reach + 0.2, player, power):
			_fx.play(w.sound, hand)
			SlowMotion.hit_stop(MELEE_STOP_MS)
			return
		_fx.play(&"coup_dans_le_vide", hand, -4.0)
		return
	var at: Vector3 = best.call(&"aim_point")
	var killed: bool = best.call(&"take_hit", w.damage, origin, forward, w)
	# Le coup « pèse » (Bitume 2/6) : arrêt sur image, plus long s'il tombe.
	SlowMotion.hit_stop(MELEE_KILL_STOP_MS if killed else MELEE_STOP_MS)
	if killed or w.id != Arsenal.FISTS:
		_fx.impact(at, -forward, true)
	_fx.play(w.sound, at)
	_report(&"agression", w.noise_radius)
	_on_hit(best, killed, w)


func _on_hit(victim: Node3D, killed: bool, w: WeaponData) -> void:
	if killed:
		_crime(&"meurtre", victim.global_position, 3, 0.0)
	elif w.melee:
		_crime(&"agression", victim.global_position, 1, CRIME_EVERY)


# --- Menaces ------------------------------------------------------------------------

## Arme braquée : la cible lève les mains, les conducteurs en face aussi.
func _threaten(delta: float) -> void:
	var t := target()
	if t and t.has_method(&"aimed_at"):
		t.call(&"aimed_at", player.global_position, player)
		_crime(&"menace", t.global_position, 1, MENACE_EVERY)
	_threat_scan -= delta
	if _threat_scan > 0.0:
		return
	_threat_scan = 0.2
	var forward := _view_forward() if t == null else _flat(t.global_position - player.global_position)
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or not (v.driver is TrafficCar):
			continue
		var to := v.global_position - player.global_position
		to.y = 0.0
		var d := to.length()
		if d > THREAT_RANGE or (d > 2.5 and forward.dot(to / d) < 0.85):
			continue
		(v.driver as TrafficCar).threaten()
		_crime(&"menace", v.global_position, 1, MENACE_EVERY)


# --- Outils ---------------------------------------------------------------------------

func _chest() -> Vector3:
	return player.global_position + Vector3.UP * CHEST


## Regard de la caméra, à l'horizontale.
func _view_forward() -> Vector3:
	return player.camera_rig.get_yaw_basis() * Vector3.FORWARD


func _model_forward() -> Vector3:
	return _flat(player.model.global_basis * Vector3.FORWARD)


static func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.FORWARD


func _report(kind: StringName, radius: float) -> void:
	if _noise_cd > 0.0:
		return
	_noise_cd = NOISE_EVERY
	EventBus.stimulus_emitted.emit(kind, player.global_position, radius, player)


func _crime(kind: StringName, at: Vector3, severity: int, every: float) -> void:
	if float(_crime_cd.get(kind, 0.0)) > 0.0:
		return
	_crime_cd[kind] = every
	EventBus.crime_committed.emit(kind, at, severity, player)


## Décalage de visée d'une pose : le torse tourne, le canon ne part pas tout
## droit devant le personnage. On tourne le personnage d'autant.
static func aim_offset(pose: int) -> float:
	if pose == CharacterVisual.Pose.NONE:
		return 0.0
	if not _aim_offsets.has(pose):
		var hand := CharacterPoses.right_hand(pose, 1.0, 0.0, 0.0)
		var barrel := hand.basis * Vector3.FORWARD
		_aim_offsets[pose] = atan2(-barrel.x, -barrel.z)
	return _aim_offsets[pose]
