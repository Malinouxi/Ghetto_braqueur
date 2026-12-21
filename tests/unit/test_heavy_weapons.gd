extends TestSuite
## Armes lourdes (v1.1) : roquettes, grenades, explosions signées par
## l'héroïne, traces noires au sol, vente chez Paco débloquée par les missions.

const CombatTests := preload("res://tests/unit/test_combat.gd")


func test_rocket_blows_up_the_target() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var scorch := ScorchMarks.new()
	add_node(scorch)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	GameState.arsenal.give(&"roquettes", 4)
	assert_eq(GameState.arsenal.current, &"roquettes", "en main")
	var forward := player.combat._view_forward()
	var target := CombatTests.FakeTarget.new()
	add_node(target)
	target.add_to_group(Combat.TARGET_GROUP)
	target.global_position = player.global_position + forward * 20.0
	await physics_frames(15)
	assert_eq(player.combat.target(), target, "visée")
	var crimes: Array[StringName] = []
	var on_crime := func(kind: StringName, _p: Vector3, _s: int, o: Node) -> void:
		if o == player:
			crimes.append(kind)
	EventBus.crime_committed.connect(on_crime)
	Input.action_press(&"attack")
	await physics_frames(2)
	Input.action_release(&"attack")
	assert_eq(GameState.arsenal.clip_ammo(), 0, "la roquette est partie")
	assert_true(_projectiles().size() == 1, "une roquette en vol")
	await physics_frames(50)
	EventBus.crime_committed.disconnect(on_crime)
	assert_true(_projectiles().is_empty(), "elle a explosé")
	assert_false(target.hits.is_empty(), "la cible est touchée par le souffle")
	assert_true(target.health <= 0.0, "de plein fouet : morte")
	assert_true(crimes.has(&"coups_de_feu"), "le tir, comme une arme à feu")
	assert_true(crimes.has(&"meurtre"), "le mort compte")
	assert_eq(scorch.count(), 1, "une trace noire au sol")
	assert_true(GameState.health > 99.0, "elle était loin : pas blessée")
	await physics_frames(int(60 * 2.0))
	assert_eq(GameState.arsenal.clip_ammo(), 1, "rechargé")
	GameState.new_game()


func test_rocket_at_her_feet_hurts_her() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	GameState.arsenal.give(&"roquettes", 4)
	var forward := player.combat._view_forward()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 4.0, 0.3)
	shape.shape = box
	wall.add_child(shape)
	add_node(wall)
	wall.global_position = player.global_position + forward * 2.0 + Vector3.UP * 2.0
	wall.look_at(wall.global_position + forward)
	await physics_frames(3)
	Input.action_press(&"attack")
	await physics_frames(2)
	Input.action_release(&"attack")
	await physics_frames(10)
	assert_true(GameState.health < 70.0, "un mur à 2 m : elle se souffle elle-même")
	GameState.new_game()


func test_grenade_lands_near_the_target_and_explodes() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	GameState.arsenal.give(&"grenade", 5)
	var forward := player.combat._view_forward()
	var target := CombatTests.FakeTarget.new()
	add_node(target)
	target.add_to_group(Combat.TARGET_GROUP)
	target.global_position = player.global_position + forward * 12.0
	await physics_frames(15)
	Input.action_press(&"attack")
	await physics_frames(2)
	Input.action_release(&"attack")
	var grenades := _projectiles()
	assert_eq(grenades.size(), 1, "une grenade lancée")
	assert_eq(GameState.arsenal.total_ammo(), 4, "une de moins")
	await physics_frames(int(60 * 1.6))
	if grenades.size() == 1 and is_instance_valid(grenades[0]):
		var g: Projectile = grenades[0]
		assert_true(g.global_position.distance_to(target.global_position) < 3.0, "retombée près de la cible")
		assert_true(target.hits.is_empty(), "pas encore explosé")
	await physics_frames(int(60 * 1.4))
	assert_true(_projectiles().is_empty(), "boum au bout de la mèche")
	assert_false(target.hits.is_empty(), "la cible est soufflée")
	GameState.new_game()


func test_throw_velocity_reaches_the_spot() -> void:
	for spot: Vector3 in [Vector3(10, 0, 0), Vector3(0, 0, -20), Vector3(3, 2, 4), Vector3(18, -1, 6)]:
		var from := Vector3(0, 1.4, 0)
		var v := Combat.throw_velocity(from, spot, Projectile.GRAVITY)
		var flat := Vector2(spot.x, spot.z).length()
		var time := clampf(flat / 14.0, 0.55, 1.5)
		var p := from + v * time + Vector3.DOWN * 0.5 * Projectile.GRAVITY * time * time
		assert_true(p.distance_to(spot) < 0.05, "retombe en %s" % spot)


func test_explosion_falloff_follows_its_radius() -> void:
	assert_almost(Explosion.falloff(0.0, 8.0), 1.0)
	assert_almost(Explosion.falloff(4.0, 8.0), 0.5)
	assert_almost(Explosion.falloff(9.0, 8.0), 0.0)
	assert_almost(Explosion.falloff(3.5), 0.5, 0.001, "rayon par défaut")
	assert_true(Explosion.blast_weapon().knockback > 5.0, "le souffle projette loin")


func test_scorch_marks_fade_away() -> void:
	_ground(Vector3.ZERO)
	var scorch := ScorchMarks.new()
	add_node(scorch)
	await physics_frames(2)
	scorch.add(Vector3(0, 0.5, 0), 3.0)
	scorch.add(Vector3(0, 50, 0), 3.0)
	assert_eq(scorch.count(), 1, "seulement sur le sol (rien sous la seconde)")
	scorch._tick = 0.6
	scorch._age[0] = ScorchMarks.LIFE - 0.5
	scorch._process(0.0)
	assert_eq(scorch.count(), 0, "effacée au bout de sa vie")
	for i in ScorchMarks.MAX_MARKS + 3:
		scorch.add(Vector3(i, 0.5, 0), 1.0)
	assert_eq(scorch.count(), ScorchMarks.MAX_MARKS, "jamais plus que le tampon")


func test_paco_sells_heavy_weapons_after_missions() -> void:
	GameState.new_game()
	var paco := ShopData.find(&"paco")
	var shown := ShopMenu.shown_items(paco)
	for i in shown:
		assert_eq(paco.items[i].unlock, "", "au début : rien de lourd")
	var heavy := 0
	var ids: Array[StringName] = []
	for m in MissionCatalog.load_all():
		ids.append(m.id)
	for item in paco.items:
		if item.unlock != "":
			heavy += 1
			assert_true(WeaponCatalog.find(item.weapon) != null, "%s existe" % item.weapon)
			var w := WeaponCatalog.find(item.weapon)
			# Les armes lourdes sont très chères ; les récompenses des donneurs
			# du coin (rouleau, fusil de chasse : Cabines 4/6) un peu moins.
			if w.projectile != &"" or w.flame or w.spin_up > 0.0:
				assert_true(w.price >= 1000, "%s : très cher" % item.weapon)
			# Le pistolet plaqué or : la vengeance de Don Fortuna (Cabines 2/6).
			assert_true(ids.has(StringName(item.unlock.trim_prefix("mission_"))) or item.unlock == Collection.FORTUNA_FLAG,
					"%s : une vraie mission" % item.unlock)
	assert_true(heavy >= 2, "des armes lourdes en réserve")
	GameState.flags["mission_morue_4"] = true
	assert_eq(ShopMenu.shown_items(paco).size(), shown.size() + 1, "les grenades arrivent")
	var site := ShopSite.new()
	site.data = paco
	var sites: Array[ShopSite] = [site]
	var lines := Shops.unlock_messages("mission_morue_4", sites)
	assert_eq(lines.size(), 1, "on l'annonce")
	if lines.size() == 1:
		assert_true(lines[0].contains("Grenades"), lines[0])
	site.free()
	var grenade := WeaponCatalog.find(&"grenade")
	assert_true(ShopMenu.item_text(0, paco.items[3]).contains(grenade.ammo_word), "en grenades, pas en balles")
	GameState.new_game()


func test_flamethrower_sets_people_on_fire() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	GameState.arsenal.give(&"lance_flammes", 160)
	var forward := player.combat._view_forward()
	var target := CombatTests.FakeTarget.new()
	target.health = 1000.0
	add_node(target)
	target.add_to_group(Combat.TARGET_GROUP)
	target.global_position = player.global_position + forward * 5.0
	var behind := CombatTests.FakeTarget.new()
	add_node(behind)
	behind.add_to_group(Combat.TARGET_GROUP)
	behind.global_position = player.global_position - forward * 4.0
	await physics_frames(15)
	Input.action_press(&"attack")
	await physics_frames(30)
	assert_true(player.combat._flame.emitting, "les flammes sortent")
	assert_true(player.combat.speed_factor() < 1.0, "elle avance moins vite en arrosant")
	Input.action_release(&"attack")
	assert_true(target.hits.size() >= 3, "plusieurs bouffées sur la cible (%d)" % target.hits.size())
	assert_true(behind.hits.is_empty(), "derrière elle : rien")
	var fire: Burning = null
	for c in target.get_children():
		if c is Burning:
			fire = c
	assert_true(fire != null, "la cible prend feu")
	assert_true(GameState.arsenal.clip_ammo() < 80, "le réservoir baisse")
	await physics_frames(20)
	assert_false(player.combat._flame.emitting, "gâchette lâchée : plus de flammes")
	var before := target.hits.size()
	await physics_frames(int(60 * 1.2))
	assert_true(target.hits.size() > before, "elle continue de brûler")
	GameState.new_game()


func test_burning_kills_and_counts_as_murder() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var target := CombatTests.FakeTarget.new()
	target.health = 20.0
	add_node(target)
	var by := Node3D.new()
	add_node(by)
	var crimes: Array[StringName] = []
	var on_crime := func(kind: StringName, _p: Vector3, _s: int, o: Node) -> void:
		if o == by:
			crimes.append(kind)
	EventBus.crime_committed.connect(on_crime)
	var fire := Burning.ignite(target, by)
	assert_true(fire != null, "en feu")
	assert_eq(Burning.ignite(target, by), fire, "raviver, pas un second feu")
	await physics_frames(int(60 * 2.0))
	EventBus.crime_committed.disconnect(on_crime)
	assert_true(target.health <= 0.0, "les flammes l'ont tué")
	assert_true(crimes.has(&"meurtre"), "un meurtre")
	assert_true(tree.get_node_count_in_group(Burning.GROUP) <= Burning.MAX_BURNING)


func test_flame_cone() -> void:
	var cone := cos(deg_to_rad(14.0))
	assert_true(Combat.in_flame(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -6), 9.0, cone), "droit devant")
	assert_false(Combat.in_flame(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -10), 9.0, cone), "trop loin")
	assert_false(Combat.in_flame(Vector3.ZERO, Vector3.FORWARD, Vector3(4, 0, -4), 9.0, cone), "trop sur le côté")
	assert_true(Combat.in_flame(Vector3.ZERO, Vector3.FORWARD, Vector3(0.6, 0, 0.3), 9.0, cone), "collé à elle")


func test_minigun_spins_up_then_shreds() -> void:
	GameState.new_game()
	_ground(Vector3.ZERO)
	var player := _player(Vector3(0, 0.1, 0))
	await physics_frames(5)
	GameState.arsenal.give(&"minigun", 400)
	# Dispersion tirée au hasard : graine fixe, sinon un tirage sur vingt
	# mettait trop de balles à côté.
	player.combat._rng.seed = 1986
	var forward := player.combat._view_forward()
	var target := CombatTests.FakeTarget.new()
	target.health = 10000.0
	add_node(target)
	target.add_to_group(Combat.TARGET_GROUP)
	target.global_position = player.global_position + forward * 10.0
	await physics_frames(15)
	Input.action_press(&"attack")
	await physics_frames(18)
	assert_eq(GameState.arsenal.clip_ammo(), 200, "le canon tourne, pas encore de balle")
	assert_true(player.combat.speed_factor() < 0.6, "elle est ralentie")
	await physics_frames(60)
	Input.action_release(&"attack")
	var fired := 200 - GameState.arsenal.clip_ammo()
	assert_true(fired >= 12 and fired <= 20, "une rafale nourrie (%d balles en une seconde)" % fired)
	assert_true(target.hits.size() >= fired * 0.4, "une bonne part touche à 10 m (%d sur %d)" % [target.hits.size(), fired])
	await physics_frames(60)
	assert_almost(player.combat.speed_factor(), 1.0, 0.001, "plus tard : vitesse normale")
	GameState.new_game()


func _projectiles() -> Array[Node]:
	var out: Array[Node] = []
	for n in (Engine.get_main_loop() as SceneTree).root.find_children("*", "Node3D", true, false):
		if n is Projectile and not (n as Projectile).exploded:
			out.append(n)
	return out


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
