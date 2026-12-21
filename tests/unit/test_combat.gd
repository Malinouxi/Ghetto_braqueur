extends TestSuite
## Combat (J4) : catalogue d'armes, munitions et rechargement, arme dans la
## main (poses recopiées du shader), choix de la cible, balles qui touchent
## (ou pas), passants blessés, tués, braqués (racket), conducteurs qui lèvent
## les mains, marchand d'armes, batte à ramasser près de la planque.

const IslandTests := preload("res://tests/unit/test_island.gd")
const HudScript := preload("res://scripts/ui/hud.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


## Une cible factice (comme un passant, en plus simple).
class FakeTarget:
	extends Node3D
	var hits: Array[float] = []
	var aimed := 0
	var health := 100.0

	func is_target_valid() -> bool:
		return health > 0.0

	func can_take_hit() -> bool:
		return health > 0.0

	func aim_point() -> Vector3:
		return global_position + Vector3.UP * 1.25

	func hit_capsule() -> Array:
		return [global_position + Vector3.UP * 0.25, global_position + Vector3.UP * 1.6, 0.3]

	func take_hit(amount: float, _from: Vector3, _direction: Vector3, _weapon: WeaponData) -> bool:
		hits.append(amount)
		health -= amount
		return health <= 0.0

	func is_threat() -> bool:
		return false

	func aimed_at(_from: Vector3, _by: Node3D) -> void:
		aimed += 1


# --- Armes et munitions -------------------------------------------------------------

func test_every_weapon_file_is_valid() -> void:
	var all := WeaponCatalog.load_all()
	assert_eq(all.size(), WeaponCatalog.ORDER.size(), "toutes les armes du catalogue existent")
	for w in all:
		assert_eq(w.id, WeaponCatalog.ORDER[all.find(w)], "%s : bon identifiant" % w.id)
		assert_false(w.display_name.is_empty(), "%s : nom" % w.id)
		assert_false(w.short_name.is_empty(), "%s : nom court" % w.id)
		assert_true((w.damage > 0.0 or w.projectile != &"") and w.reach > 0.0 and w.interval > 0.0, "%s : ça fait mal" % w.id)
		assert_true(CharacterPoses.supports(w.pose), "%s : une pose où l'on voit l'arme" % w.id)
		if w.is_gun():
			assert_true(w.clip_size > 0 and w.ammo_pack > 0, "%s : chargeur et munitions" % w.id)
			assert_true(w.price > 0 and w.ammo_price > 0, "%s : vendu" % w.id)
			assert_true(WeaponModel.mesh(w.id) != null, "%s : un modèle 3D" % w.id)
			# Sauf le harpon : un élastique, ça ne fait pas de bruit.
			if not w.underwater:
				assert_true(w.noise_radius > 30.0, "%s : ça s'entend de loin" % w.id)
		else:
			assert_eq(w.clip_size, 0, "%s : pas de chargeur" % w.id)
	assert_true(WeaponModel.mesh(&"batte") != null, "la batte a un modèle")
	assert_true(WeaponModel.mesh(&"poings") == null, "les poings, non")
	assert_true(WeaponCatalog.find(&"bazooka") == null, "arme inconnue : null")
	var pistol := WeaponCatalog.find(&"pistolet")
	assert_almost(pistol.damage_at(2.0), pistol.damage, 0.001, "pleins dégâts de près")
	assert_almost(pistol.damage_at(pistol.reach), pistol.damage * 0.5, 0.001, "moitié au bout de la portée")


func test_arsenal_ammo_reload_and_cycling() -> void:
	var a := Arsenal.new()
	assert_eq(a.current, Arsenal.FISTS, "les poings au départ")
	assert_true(a.can_fire(), "on peut toujours frapper")
	a.give(&"pistolet", 36)
	assert_eq(a.current, &"pistolet", "l'arme neuve passe en main")
	assert_eq(a.clip_ammo(), 12, "chargeur plein")
	assert_eq(a.reserve_ammo(), 24, "le reste en réserve")
	for i in 12:
		a.consume()
	assert_false(a.can_fire(), "chargeur vide")
	assert_true(a.can_reload(), "on peut recharger")
	a.reload()
	assert_eq(a.clip_ammo(), 12, "rechargé")
	assert_eq(a.reserve_ammo(), 12, "la réserve baisse")
	a.give(&"batte", 0, false)
	assert_eq(a.current, &"pistolet", "sans `select`, on garde l'arme en main")
	assert_eq(a.owned, [&"poings", &"batte", &"pistolet"] as Array[StringName], "rangées dans l'ordre du catalogue")
	assert_eq(a.next(), &"poings", "arme suivante : on revient aux poings")
	assert_eq(a.next(), &"batte", "puis la batte")
	# Un pistolet vide est sauté.
	a.select(&"pistolet")
	a.clip[&"pistolet"] = 0
	a.reserve[&"pistolet"] = 0
	a.select(&"batte")
	assert_eq(a.next(), &"poings", "le pistolet vide est sauté")
	a.reset()
	assert_eq(a.owned, [&"poings"] as Array[StringName], "remise à zéro")


# --- L'arme dans la main ----------------------------------------------------------

func test_hand_follows_the_shader_poses() -> void:
	# Bras le long du corps : main à hauteur de hanche, à droite.
	var rest := CharacterPoses.right_hand(CharacterVisual.Pose.NONE, 0.0, 0.0, 0.0)
	assert_between(rest.origin.y, 0.75, 1.0, "main au repos à hauteur de hanche")
	assert_true(rest.origin.x > 0.15, "main droite à droite")
	var down := rest.basis * Vector3.FORWARD
	assert_true(down.y < -0.9, "canon vers le sol, bras ballant")
	# Viser à une main : bras tendu à hauteur d'épaule, canon devant.
	var aim := CharacterPoses.right_hand(CharacterVisual.Pose.AIM_ONE, 1.0, 0.0, 0.0)
	assert_between(aim.origin.y, 1.3, 1.55, "bras tendu à hauteur d'épaule")
	assert_true(aim.origin.z < -0.4, "main devant le corps")
	assert_true((aim.basis * Vector3.FORWARD).dot(Vector3.FORWARD) > 0.95, "canon droit devant")
	var two := CharacterPoses.right_hand(CharacterVisual.Pose.AIM_TWO, 1.0, 0.0, 0.0)
	assert_true((two.basis * Vector3.FORWARD).dot(Vector3.FORWARD) > 0.8, "à deux mains aussi")
	# En visant, la main reste à peu près à la même hauteur en marchant.
	var walking := CharacterPoses.right_hand(CharacterVisual.Pose.AIM_ONE, 1.0, 1.3, 1.0)
	assert_almost(walking.origin.y, aim.origin.y, 0.1, "la visée ne saute pas en marchant")
	# Le torse tourne vers la gauche en visant : on compense en tournant l'héroïne.
	assert_between(Combat.aim_offset(CharacterVisual.Pose.AIM_ONE), 0.05, 0.35, "décalage de visée à une main")
	assert_between(Combat.aim_offset(CharacterVisual.Pose.AIM_TWO), 0.2, 0.7, "décalage à deux mains")
	assert_true(CharacterPoses.supports(CharacterVisual.Pose.JUMP), "on voit l'arme en sautant")
	assert_false(CharacterPoses.supports(CharacterVisual.Pose.LIE), "pas couchée")
	assert_false(CharacterPoses.supports(CharacterVisual.Pose.DRIVE), "pas au volant")


func test_poses_match_the_shader() -> void:
	# CharacterPoses recopie des valeurs du shader : elles doivent rester identiques.
	var code := FileAccess.get_file_as_string("res://shaders/character.gdshader")
	for pose in [CharacterVisual.Pose.AIM_ONE, CharacterVisual.Pose.AIM_TWO, CharacterVisual.Pose.PUNCH, CharacterVisual.Pose.SWING]:
		var p := CharacterPoses._special(pose)
		var arm: Vector2 = p["arm"]
		var line := "p.arm_r = vec2(%s, %s);" % [_glsl(arm.x), _glsl(arm.y)]
		assert_true(code.contains(line), "pose %d : %s dans le shader" % [pose, line])
		var bend := "p.bends.y = %s;" % _glsl(p["bend"])
		assert_true(code.contains(bend), "pose %d : %s dans le shader" % [pose, bend])


static func _glsl(v: float) -> String:
	var s := String.num(v, 3)
	return s if s.contains(".") else s + ".0"


# --- Visée ------------------------------------------------------------------------

func test_target_score_prefers_close_and_centered() -> void:
	var eye := Vector3(0, 1.35, 0)
	var forward := Vector3.FORWARD
	var ahead := Combat.target_score(eye, forward, Vector3(0, 1.25, -10), 38.0)
	var far := Combat.target_score(eye, forward, Vector3(0, 1.25, -30), 38.0)
	var aside := Combat.target_score(eye, forward, Vector3(7, 1.25, -10), 38.0)
	assert_false(is_inf(ahead), "devant : visable")
	assert_true(ahead < far, "plus près, c'est mieux")
	assert_true(ahead < aside, "bien en face, c'est mieux")
	assert_true(is_inf(Combat.target_score(eye, forward, Vector3(0, 1.25, 10), 38.0)), "pas derrière")
	assert_true(is_inf(Combat.target_score(eye, forward, Vector3(0, 1.25, -50), 38.0)), "pas hors de portée")
	assert_false(is_inf(Combat.target_score(eye, forward, Vector3(3, 1.25, 0), 38.0)), "tout près sur le côté : oui")
	assert_true(is_inf(Combat.target_score(eye, forward, Vector3(20, 1.25, 0), 38.0)), "loin sur le côté : non")


func test_bullet_hits_a_capsule() -> void:
	var a := Vector3(0, 0.25, -10)
	var b := Vector3(0, 1.6, -10)
	var t := Combat.ray_hits_capsule(Vector3(0, 1.3, 0), Vector3(0, 1.3, -30), a, b, 0.3)
	assert_between(t, 0.3, 0.35, "touché à 10 m sur 30")
	assert_eq(Combat.ray_hits_capsule(Vector3(1, 1.3, 0), Vector3(1, 1.3, -30), a, b, 0.3), -1.0, "1 m à côté : raté")
	assert_eq(Combat.ray_hits_capsule(Vector3(0, 2.5, 0), Vector3(0, 2.5, -30), a, b, 0.3), -1.0, "au-dessus de la tête : raté")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 50:
		var d := Combat.spread(Vector3.FORWARD, 6.0, rng)
		assert_true(d.angle_to(Vector3.FORWARD) <= deg_to_rad(6.01), "dispersion dans le cône")
	assert_eq(Combat.spread(Vector3.FORWARD, 0.0, rng), Vector3.FORWARD, "sans dispersion : tout droit")


func test_heroine_shoots_her_target() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	GameState.arsenal.give(&"pistolet", 36)
	var forward := player.combat._view_forward()
	var target := FakeTarget.new()
	add_node(target)
	target.add_to_group(Combat.TARGET_GROUP)
	target.global_position = player.global_position + forward * 8.0
	await physics_frames(15)
	assert_eq(player.combat.target(), target, "la cible devant est choisie")
	assert_true(player.combat.shown_target() == target, "elle est marquée à l'écran")
	var noises: Array[StringName] = []
	var crimes: Array[StringName] = []
	var on_noise := func(kind: StringName, _p: Vector3, _r: float, _s: Node) -> void: noises.append(kind)
	var on_crime := func(kind: StringName, _p: Vector3, _s: int, _o: Node) -> void: crimes.append(kind)
	EventBus.stimulus_emitted.connect(on_noise)
	EventBus.crime_committed.connect(on_crime)
	Input.action_press(&"attack")
	await physics_frames(2)
	Input.action_release(&"attack")
	await physics_frames(2)
	EventBus.stimulus_emitted.disconnect(on_noise)
	EventBus.crime_committed.disconnect(on_crime)
	assert_eq(target.hits.size(), 1, "une balle, une touche")
	if not target.hits.is_empty():
		assert_almost(target.hits[0], 34.0, 0.01, "pleins dégâts à 8 m")
	assert_eq(GameState.arsenal.clip_ammo(), 11, "une balle de moins")
	assert_true(noises.has(&"coup_de_feu"), "les passants l'entendent")
	assert_true(crimes.has(&"coups_de_feu"), "c'est un crime")
	assert_eq(player.combat.upper_pose(), CharacterVisual.Pose.AIM_ONE, "elle vise")
	await physics_frames(10)
	var to := target.global_position - player.global_position
	var yaw := atan2(-to.x, -to.z) - Combat.aim_offset(CharacterVisual.Pose.AIM_ONE)
	assert_almost(wrapf(player.model.rotation.y - yaw, -PI, PI), 0.0, 0.15, "elle se tourne vers la cible")
	# Un mur entre les deux : plus de cible.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 4.0, 0.3)
	shape.shape = box
	wall.add_child(shape)
	add_node(wall)
	wall.global_position = player.global_position + forward * 4.0 + Vector3.UP * 2.0
	wall.look_at(wall.global_position + forward)
	await physics_frames(15)
	assert_true(player.combat.target() == null, "derrière un mur : pas de cible")
	Input.action_press(&"attack")
	await physics_frames(2)
	Input.action_release(&"attack")
	assert_eq(target.hits.size(), 1, "la balle s'arrête dans le mur")
	GameState.new_game()


func test_empty_clip_reloads_by_itself() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	GameState.arsenal.give(&"pistolet", 14)
	GameState.arsenal.clip[&"pistolet"] = 1
	GameState.arsenal.reserve[&"pistolet"] = 13
	Input.action_press(&"attack")
	await physics_frames(3)
	Input.action_release(&"attack")
	assert_eq(GameState.arsenal.clip_ammo(), 0, "dernière balle tirée")
	assert_true(player.combat.reloading > 0.0, "elle recharge toute seule")
	assert_eq(HudScript.weapon_text(GameState.arsenal, true), "PISTOLET  RECHARGE", "le HUD le dit")
	await physics_frames(int(60 * 1.4))
	assert_eq(GameState.arsenal.clip_ammo(), 12, "chargeur plein")
	assert_eq(GameState.arsenal.reserve_ammo(), 1, "réserve entamée")
	assert_eq(HudScript.weapon_text(GameState.arsenal, false), "PISTOLET  12 | 1", "chargeur | réserve")
	GameState.new_game()



func test_punch_hits_whoever_is_in_front() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	var target := FakeTarget.new()
	add_node(target)
	target.add_to_group(Combat.TARGET_GROUP)
	var forward := player.model.global_basis * Vector3.FORWARD
	forward.y = 0.0
	target.global_position = player.global_position + forward.normalized() * 1.0
	await physics_frames(12)
	Input.action_press(&"attack")
	await physics_frames(3)
	Input.action_release(&"attack")
	assert_eq(player.combat.upper_pose(), CharacterVisual.Pose.PUNCH, "coup de poing")
	await physics_frames(20)
	assert_eq(target.hits.size(), 1, "touché")
	if not target.hits.is_empty():
		assert_almost(target.hits[0], WeaponCatalog.find(&"poings").damage, 0.01, "dégâts du poing")
	# Trop loin : dans le vide.
	target.global_position = player.global_position + forward.normalized() * 4.0
	await physics_frames(30)
	Input.action_press(&"attack")
	await physics_frames(3)
	Input.action_release(&"attack")
	await physics_frames(20)
	assert_eq(target.hits.size(), 1, "trop loin : raté")
	GameState.new_game()


## Retour du joueur : « toujours de travers ». Posée à un endroit tourné
## (devant la planque, à la sortie de l'hôpital...), elle marchait avec le
## décalage de l'endroit : le corps était tourné, et le modèle recevait des
## angles du monde.
func test_heroine_faces_where_she_walks() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(3)
	player.respawn_at(Transform3D(Basis(Vector3.UP, 1.3), Vector3(0, 0.1, 0)))
	assert_true(player.global_basis.is_equal_approx(Basis.IDENTITY), "le corps reste sans rotation")
	assert_almost(player.camera_rig.yaw, 1.3, 0.001, "caméra derrière elle")
	assert_true(player.facing().dot(Basis(Vector3.UP, 1.3) * Vector3.FORWARD) > 0.999, "tournée comme l'endroit")
	for yaw: float in [0.4, -2.0, 2.9]:
		player.camera_rig.yaw = yaw
		for stick: Vector2 in [Vector2(0.0, -1.0), Vector2(1.0, 0.0), Vector2(-0.7, 0.7)]:
			InputRouter.touch_move = stick
			await physics_frames(45)
			var walk := Vector3(player.velocity.x, 0.0, player.velocity.z).normalized()
			var seen := -player.visual.global_basis.z
			seen.y = 0.0
			var angle := rad_to_deg(walk.angle_to(seen.normalized()))
			assert_true(angle < 8.0, "caméra %.1f, joystick %s : de travers de %.0f°" % [yaw, stick, angle])
	InputRouter.touch_move = Vector2.ZERO
	GameState.new_game()


func test_aiming_makes_drivers_raise_their_hands() -> void:
	GameState.new_game()
	var traffic := Traffic.new()
	traffic.map = _map()
	add_node(traffic)
	var peds := Pedestrians.new()
	peds.map = _map()
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	traffic.pedestrians = peds
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	traffic._player_pos = _map().landmark("Centre-ville")["position"]
	for attempt in 40:
		if traffic._spawn(null, 0.0):
			break
	var car: TrafficCar = traffic.cars()[0]
	car.step_rail(0.0)
	car.speed = 0.0
	car.vehicle.speed = 0.0
	var v := car.vehicle
	var lane_y: float = car.traffic.lane_pose(car.road, car.dir, car.lane, car.s)[0].y
	_ground(Vector3(v.global_position.x, lane_y, v.global_position.z))
	var at := v.global_transform * Vector3(-4.0, 0.0, 0.0)
	var player := _player(Vector3(at.x, lane_y + 0.1, at.z))
	await physics_frames(3)
	var to := v.global_position - player.global_position
	player.camera_rig.yaw = atan2(-to.x, -to.z)
	GameState.arsenal.give(&"pistolet", 36)
	Input.action_press(&"aim")
	await physics_frames(20)
	Input.action_release(&"aim")
	assert_true(car.threat_time > 0.0, "le conducteur est braqué")
	assert_eq(car.visual.get_target_pose(), CharacterVisual.Pose.HANDS_UP_SEATED, "il lève les mains")
	player.enter_vehicle(v)
	assert_eq(v.driver, player, "elle prend la voiture")
	assert_eq(peds.active_count(), 1, "le conducteur est descendu")
	if peds.active_count() == 1:
		assert_true(peds.active()[0].state != Pedestrian.State.FLYING, "sans être jeté dehors")
	player.exit_vehicle()
	GameState.new_game()


# --- Passants -----------------------------------------------------------------------

func test_pedestrian_wounded_then_killed() -> void:
	var peds := _peds()
	var ped := _ped(peds)
	assert_true(ped.is_in_group(Combat.TARGET_GROUP), "un passant est une cible")
	assert_true(ped.is_target_valid(), "on peut le viser")
	var pistol := WeaponCatalog.find(&"pistolet")
	ped.health = 50.0
	assert_false(ped.take_hit(20.0, ped.global_position + Vector3(5, 0, 0), Vector3.LEFT, pistol), "blessé, pas mort")
	assert_true(ped.alive, "toujours vivant")
	assert_eq(ped.state, Pedestrian.State.FLEE, "il s'enfuit")
	var deaths: Array[StringName] = []
	var on_noise := func(kind: StringName, _p: Vector3, _r: float, _s: Node) -> void: deaths.append(kind)
	EventBus.stimulus_emitted.connect(on_noise)
	assert_true(ped.take_hit(40.0, ped.global_position + Vector3(5, 0, 0), Vector3.LEFT, pistol), "la deuxième balle le tue")
	assert_false(ped.alive, "mort")
	assert_false(ped.is_target_valid(), "on ne vise plus un mort")
	for i in 60 * 4:
		ped.step(1.0 / 60.0)
		if ped.state == Pedestrian.State.DEAD:
			break
	EventBus.stimulus_emitted.disconnect(on_noise)
	assert_eq(ped.state, Pedestrian.State.DEAD, "il retombe, mort")
	assert_true(deaths.has(&"mort"), "les gens autour le voient (et il lâche son argent)")
	assert_false(ped.can_take_hit(), "on ne s'acharne pas sur un corps")
	peds._despawn(ped)
	assert_false(ped.is_in_group(Combat.TARGET_GROUP), "rangé : plus une cible")


## Bug du joueur : le témoin au téléphone est au fond de la cabine (une boîte
## pleine) : on doit pouvoir le viser et le toucher à travers, pas à travers un mur.
func test_witness_in_a_booth_can_be_shot() -> void:
	GameState.new_game()
	var peds := _peds()
	var ped := _ped(peds)
	var booth_at := ped.global_position
	_ground(booth_at)
	var player := _player(booth_at + Vector3(0, 0.1, 7.0))
	await physics_frames(5)
	player.model.rotation.y = 0.0
	# La cabine, avec sa vraie forme de collision, autour de lui.
	var collision: Array = PropMeshes.collision(&"cabine")
	var booth := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = collision[0]
	shape.position = collision[1]
	booth.add_child(shape)
	booth.position = booth_at
	add_node(booth)
	ped.global_position = booth_at
	ped.state = Pedestrian.State.CALL
	ped.timer = 100.0
	assert_true(ped.aim_hull() > 0.5, "au téléphone : il a une coque")
	GameState.arsenal.give(&"pistolet", 36)
	await physics_frames(20)
	assert_eq(player.combat.target(), ped, "le témoin dans sa cabine est visé")
	# Un passant plus près, juste à côté : le témoin reste la cible préférée.
	var other := _ped(peds)
	other.global_position = booth_at + Vector3(1.5, 0.0, 3.5)
	player.combat._set_target(null)
	player.combat._locked = 0.0
	await physics_frames(20)
	assert_eq(player.combat.target(), ped, "le témoin passe avant un passant plus proche")
	peds._despawn(other)
	var health := ped.health
	Input.action_press(&"attack")
	await physics_frames(2)
	Input.action_release(&"attack")
	await physics_frames(2)
	assert_true(ped.health < health or not ped.alive, "la balle le touche à travers la vitre")
	# Un mur devant la cabine le cache toujours.
	ped.health = 100.0
	ped.alive = true
	ped.state = Pedestrian.State.CALL
	var wall := StaticBody3D.new()
	var wshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 4.0, 0.3)
	wshape.shape = box
	wall.add_child(wshape)
	wall.position = booth_at + Vector3(0, 2.0, 3.0)
	add_node(wall)
	await physics_frames(20)
	assert_true(player.combat.target() == null, "derrière un mur : pas de cible")
	GameState.new_game()


func test_bat_knocks_pedestrians_down() -> void:
	var peds := _peds()
	var ped := _ped(peds)
	ped.health = 1000.0
	var bat := WeaponCatalog.find(&"batte")
	ped.take_hit(bat.damage, ped.global_position + Vector3(1, 0, 0), Vector3.LEFT, bat)
	assert_eq(ped.state, Pedestrian.State.FLYING, "la batte le met à terre")
	for i in 60 * 3:
		ped.step(1.0 / 60.0)
		if ped.state == Pedestrian.State.DOWN:
			break
	assert_eq(ped.state, Pedestrian.State.DOWN, "à terre")
	assert_false(ped.is_target_valid(), "la visée auto l'oublie")
	assert_true(ped.can_take_hit(), "mais on peut encore le frapper")


func test_pedestrian_raises_hands_and_pays() -> void:
	var peds := _peds()
	var pickups := Pickups.new()
	add_node(pickups)
	var ped: Pedestrian = null
	# Un passant sur cinq s'enfuit au lieu de lever les mains : on en essaie plusieurs.
	for attempt in 20:
		var candidate := _ped(peds)
		candidate.aimed_at(candidate.global_position + Vector3(0, 0, -5), null)
		if candidate.is_surrendering():
			ped = candidate
			break
		assert_eq(candidate.state, Pedestrian.State.FLEE, "pas de mains en l'air : il s'enfuit")
	assert_true(ped != null, "quelqu'un lève les mains")
	if ped == null:
		return
	assert_eq(ped.visual.get_target_pose(), CharacterVisual.Pose.HANDS_UP, "mains en l'air")
	var crimes: Array[StringName] = []
	var on_crime := func(kind: StringName, _p: Vector3, _s: int, _o: Node) -> void: crimes.append(kind)
	EventBus.crime_committed.connect(on_crime)
	for i in int(60 * (Pedestrian.RACKET_TIME + 0.3)):
		ped.aimed_at(ped.global_position + Vector3(0, 0, -5), null)
		ped.alarm(ped.global_position)
		ped.step(1.0 / 60.0)
	EventBus.crime_committed.disconnect(on_crime)
	assert_true(ped.is_surrendering(), "braqué, il ne bouge pas (même avec du bruit)")
	assert_true(ped.was_racketed(), "il donne son portefeuille")
	assert_true(crimes.has(&"racket"), "c'est un crime")
	assert_eq(pickups.count(), 1, "les billets tombent par terre")
	for i in int(60 * (Pedestrian.SURRENDER_HOLD + 0.2)):
		ped.step(1.0 / 60.0)
	assert_eq(ped.state, Pedestrian.State.FLEE, "on baisse l'arme : il s'enfuit")


# --- Marchand d'armes et batte ---------------------------------------------------------

func test_buying_weapons_then_ammo() -> void:
	GameState.new_game()
	var paco := ShopData.find(&"paco")
	assert_true(paco != null, "Paco existe")
	var item: ShopItem = null
	for it in paco.items:
		if it.weapon == &"pistolet":
			item = it
	assert_true(item != null, "Paco vend un pistolet")
	if item == null:
		return
	var pistol := WeaponCatalog.find(&"pistolet")
	assert_eq(GameState.item_price(item), pistol.price, "prix de l'arme")
	assert_false(GameState.buy(item), "pas assez d'argent au départ")
	GameState.money = 200
	assert_true(GameState.buy(item), "achat")
	assert_eq(GameState.money, 200 - pistol.price, "payé")
	assert_eq(GameState.arsenal.current, &"pistolet", "en main")
	assert_eq(GameState.arsenal.total_ammo(), pistol.ammo_pack, "avec ses munitions")
	assert_eq(GameState.item_price(item), pistol.ammo_price, "ensuite : le prix des munitions")
	assert_true(ShopMenu.item_text(0, item).contains("Munitions"), "le bouton le dit")
	GameState.arsenal.select(Arsenal.FISTS)
	assert_true(GameState.buy(item), "on rachète des munitions")
	assert_eq(GameState.arsenal.total_ammo(&"pistolet"), pistol.ammo_pack * 2, "munitions en plus")
	assert_eq(GameState.arsenal.current, Arsenal.FISTS, "sans changer d'arme en main")
	GameState.new_game()
	assert_false(GameState.arsenal.has(&"pistolet"), "nouvelle partie : plus d'arme")


func test_paco_is_near_the_hideout() -> void:
	var map := _map()
	var home: Vector3 = map.landmark(IslandWorld.SPAWN)["position"]
	var found := false
	for shop in map.shops:
		if shop.id == &"paco":
			found = true
			assert_true(Vector2(shop.position.x, shop.position.z).distance_to(Vector2(home.x, home.z)) < 160.0,
					"Paco est à deux pas de la planque")
	assert_true(found, "Paco a trouvé sa place")


func test_bat_waits_near_the_hideout() -> void:
	var world := IslandWorld.new()
	world.map = _map()
	var spot := world.bat_spot()
	world.free()
	var home: Vector3 = _map().landmark(IslandWorld.SPAWN)["position"]
	assert_true(spot.distance_to(home) < 15.0, "la batte est devant la planque")
	assert_between(_map().road_clearance_at(spot.x, spot.z).x, 0.5, 1.7, "sur le trottoir")


func test_heroine_picks_up_the_bat() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var pickups := Pickups.new()
	add_node(pickups)
	pickups.place_weapon(&"batte", Vector3(0, 0, -3))
	var bat: Node3D = pickups.weapons()[0]["node"]
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	assert_true(bat.visible, "la batte attend")
	assert_false(GameState.arsenal.has(&"batte"), "pas encore à elle")
	player.global_position = Vector3(0, 0.1, -3)
	await physics_frames(5)
	assert_true(GameState.arsenal.has(&"batte"), "ramassée")
	assert_eq(GameState.arsenal.current, &"batte", "en main")
	assert_false(bat.visible, "plus par terre")
	player.global_position = Vector3(0, 0.1, 5)
	await physics_frames(2)
	GameState.arsenal.reset()
	await physics_frames(2)
	assert_true(bat.visible, "perdue (arrêtée...) : elle revient à sa place")
	GameState.new_game()


# --- Outils -------------------------------------------------------------------------

func _peds() -> Pedestrians:
	var peds := Pedestrians.new()
	peds.map = _map()
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(peds)
	return peds


## Un passant planté là, qui attend (pas sur un trottoir).
func _ped(peds: Pedestrians) -> Pedestrian:
	var rng := RandomNumberGenerator.new()
	var at: Vector3 = _map().landmark("Centre-ville")["position"]
	var ped := peds._take(_map().zones[0], &"trottoir")
	ped.reset(CharacterLook.random(&"moyen", rng), at, 0.0)
	ped.state = Pedestrian.State.IDLE
	ped.timer = 100.0
	return ped


func _player(at: Vector3) -> Player:
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = at
	add_node(player)
	return player


func _ground(center: Vector3) -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	ground.add_child(shape)
	add_node(ground)
	ground.global_position = center - Vector3(0, 0.5, 0)
