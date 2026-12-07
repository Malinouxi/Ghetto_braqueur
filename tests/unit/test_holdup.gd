extends TestSuite
## Braquage express (J4) : jauge d'intimidation, sac, alarme, caissier qui
## appelle la police, caisse vide, vendeur tué puis remplacé, Paco qui ne se
## laisse pas faire ; la visée, le cri et le coup de semonce avec le vrai combat.

const IslandTests := preload("res://tests/unit/test_island.gd")
const DT := 1.0 / 60.0

var _toasts: Array[String] = []
var _stimuli: Array[StringName] = []


static func _map() -> IslandMap:
	return IslandTests._map()


# --- La jauge (Holdup seul) ------------------------------------------------------------

func test_aiming_alone_fills_the_bag_in_about_ten_seconds() -> void:
	var h := Holdup.new()
	h.start(200)
	assert_true(h.is_active(), "ça commence")
	assert_almost(h.intimidation, Holdup.START, 0.001, "il a peur")
	var t := 0.0
	while h.is_active() and t < 30.0:
		h.aimed()
		h.step(DT, 2.0)
		t += DT
	assert_eq(h.state, Holdup.State.DONE, "le sac est plein")
	assert_between(t, 8.0, 12.0, "en le visant seulement : une dizaine de secondes (%.1f s)" % t)
	assert_eq(h.loot(), 200, "tout le butin")
	assert_almost(h.intimidation, Holdup.AIM_LEVEL, 0.01, "viser ne suffit pas à le terrifier")


func test_shouting_and_warning_shots_fill_it_faster() -> void:
	var h := Holdup.new()
	h.start(200)
	var t := 0.0
	var shouts := 0
	while h.is_active() and t < 30.0:
		h.aimed()
		if h.shout():
			shouts += 1
		h.step(DT, 2.0)
		t += DT
	assert_eq(h.state, Holdup.State.DONE, "le sac est plein")
	assert_true(t < 7.5, "en criant sans arrêt : bien plus vite (%.1f s)" % t)
	assert_true(shouts <= ceili(t / Holdup.SHOUT_COOLDOWN) + 1, "pas plus d'un cri par seconde (%d cris)" % shouts)
	var shot := Holdup.new()
	shot.start(100)
	var before := shot.intimidation
	shot.warning_shot()
	assert_almost(shot.intimidation, minf(before + Holdup.SHOT_GAIN, 1.0), 0.001, "un coup de feu en l'air l'impressionne")
	var idle := Holdup.new()
	assert_false(idle.shout(), "pas de braquage : crier ne sert à rien")


func test_releasing_the_pressure_rings_the_alarm() -> void:
	var h := Holdup.new()
	h.start(200)
	for i in 120:
		h.aimed()
		h.step(DT, 2.0)
	var loot := h.loot()
	assert_true(loot > 0, "le sac commence à se remplir")
	var t := 0.0
	var nervous := false
	while h.is_active() and t < 10.0:
		h.step(DT, 2.0)
		nervous = nervous or h.is_nervous()
		t += DT
	assert_eq(h.state, Holdup.State.ALARM, "on ne le vise plus : alarme")
	assert_true(nervous, "il a lorgné le bouton avant")
	assert_between(t, 1.0, 3.0, "en à peine plus d'une seconde (%.1f s)" % t)
	assert_true(h.loot() >= loot, "ce qui est dans le sac y reste")
	var far := Holdup.new()
	far.start(200)
	far.aimed()
	assert_eq(far.step(DT, Holdup.LEAVE_RANGE + 1.0), Holdup.State.ALARM, "elle s'éloigne du comptoir : alarme")


func test_hud_says_what_to_do() -> void:
	var h := Holdup.new()
	h.start(220)
	h.aimed()
	assert_eq(HoldupHud.status_text(h), "Crie ou tire en l'air : plus vite !", "en le visant")
	assert_eq(HoldupHud.bag_text(h), "Sac : 0 $ / 220 $", "le sac")
	h.intimidation = 0.2
	assert_eq(HoldupHud.status_text(h), "Il lorgne le bouton d'alarme !", "pas assez de pression")
	h.intimidation = 0.5
	h.step(0.5, 2.0)
	assert_eq(HoldupHud.status_text(h), "Vise-le, sinon il sonne l'alarme !", "on ne le vise plus")


# --- La boutique -----------------------------------------------------------------------

func test_holdup_at_the_super_24() -> void:
	GameState.new_game()
	var site := _site(&"super24")
	var heroine := site.counter.global_position
	var money := GameState.money
	site.clerk.aimed_at(heroine, null)
	assert_eq(ShopSite.robbing, site, "braquage en cours")
	assert_eq(site.vendor.get_target_pose(), CharacterVisual.Pose.HANDS_UP, "il lève les mains")
	assert_false(site.clerk.can_take_hit(), "tant qu'il obéit, les balles passent au-dessus de lui")
	var cash := site.holdup.cash
	assert_between(cash, 100, 320, "une caisse de supérette (%d $)" % cash)
	for i in 60 * 15:
		if not site.holdup.is_active():
			break
		site.clerk.aimed_at(heroine, null)
		site.update(DT, 3.0, heroine)
	assert_eq(GameState.money, money + cash, "le butin est à elle")
	assert_true(ShopSite.robbing == null, "c'est fini")
	_listen()
	site.clerk.aimed_at(heroine, null)
	_stop_listening()
	assert_false(_toasts.has(ShopSite.EMPTY_LINE), "en la visant encore, il ne couvre pas le message du sac plein")
	assert_true(site.is_empty(), "la caisse est vide")
	assert_eq(GameState.wanted.stars, 0, "pas encore d'étoile : il n'a pas appelé")
	var away := heroine + Vector3(30.0, 0.0, 0.0)
	for i in int(ShopSite.CALL_DELAY / DT) + 5:
		site.update(DT, 30.0, away)
	assert_eq(GameState.wanted.stars, 1, "il a appelé la police : une étoile")
	_listen()
	site.clerk.aimed_at(heroine, null)
	_stop_listening()
	assert_true(ShopSite.robbing == null, "caisse vide : pas de second braquage tout de suite")
	assert_true(_toasts.has(ShopSite.EMPTY_LINE), "il le dit")
	GameState.new_game()


func test_the_richer_the_district_the_fuller_the_till() -> void:
	var site := _site(&"super24")
	site.wealth = 0.0
	var poor := 0
	var rich := 0
	for i in 20:
		poor += site.robbery_cash()
	site.wealth = 1.0
	for i in 20:
		rich += site.robbery_cash()
	assert_true(rich > poor * 1.4, "plus d'argent chez les riches (%d contre %d)" % [rich, poor])


func test_alarm_gives_two_stars_and_she_keeps_the_bag() -> void:
	GameState.new_game()
	var site := _site(&"super24")
	var heroine := site.counter.global_position
	var money := GameState.money
	site.clerk.aimed_at(heroine, null)
	for i in 90:
		site.clerk.aimed_at(heroine, null)
		site.update(DT, 3.0, heroine)
	var loot := site.holdup.loot()
	# Elle baisse son arme.
	for i in 60 * 5:
		if not site.holdup.is_active():
			break
		site.update(DT, 3.0, heroine)
	assert_true(site.is_alarm_ringing(), "l'alarme sonne")
	assert_eq(GameState.wanted.stars, 2, "deux étoiles tout de suite")
	assert_true(loot > 0 and GameState.money >= money + loot, "elle garde ce qu'il y avait dans le sac (%d $)" % (GameState.money - money))
	assert_true(ShopSite.robbing == null, "c'est fini")
	assert_true(site.is_empty(), "la caisse est vide")
	assert_false(site.is_open(), "on n'achète rien pendant que l'alarme sonne")
	assert_eq(site.hint_text(), "Super 24 : fermé (l'alarme sonne)", "l'invite le dit")
	var away := heroine + Vector3(30.0, 0.0, 0.0)
	for i in int(ShopSite.ALARM_TIME / DT) + 5:
		site.update(DT, 30.0, away)
	assert_false(site.is_alarm_ringing(), "l'alarme finit par se taire")
	assert_true(site.is_open(), "la boutique rouvre")
	GameState.new_game()


func test_paco_does_not_get_robbed() -> void:
	GameState.new_game()
	var site := _site(&"paco")
	assert_false(site.data.can_be_robbed(), "on ne braque pas Paco")
	_listen()
	site.clerk.aimed_at(site.counter.global_position, null)
	_stop_listening()
	assert_true(ShopSite.robbing == null, "pas de braquage")
	assert_true(_toasts.has(site.data.refuse_line), "il le fait savoir")
	for id: StringName in [&"super24", &"tacos_loco", &"frita", &"coco_loco", &"paradiso"]:
		assert_true(ShopData.find(id).can_be_robbed(), "%s se braque" % id)
	GameState.new_game()


func test_killed_clerk_drops_the_till_and_is_replaced() -> void:
	GameState.new_game()
	var site := _site(&"super24")
	var heroine := site.counter.global_position
	_listen()
	var killed := site.clerk.take_hit(500.0, heroine, Vector3.FORWARD, null)
	_stop_listening()
	assert_true(killed, "tué")
	assert_true(_stimuli.has(&"mort"), "les passants le voient (et il lâche son argent)")
	assert_false(site.is_open(), "la boutique ferme")
	assert_true(site.hint_text().contains("ne répond plus"), "l'invite le dit")
	assert_false(site.clerk.is_target_valid(), "on ne vise plus un mort")
	site.clerk.aimed_at(heroine, null)
	assert_true(ShopSite.robbing == null, "pas de braquage d'un mort")
	var near := heroine + Vector3(5.0, 0.0, 0.0)
	for i in int(ShopSite.CLERK_RESPAWN / 0.5) + 4:
		site.update(0.5, 5.0, near)
	assert_false(site.clerk.alive, "pas de remplaçant sous ses yeux")
	var far := heroine + Vector3(ShopSite.RESPAWN_AWAY + 20.0, 0.0, 0.0)
	site.update(0.5, 80.0, far)
	assert_true(site.clerk.alive, "un remplaçant quand elle est partie")
	assert_true(site.is_open(), "la boutique rouvre")
	GameState.new_game()


# --- Avec le vrai combat ------------------------------------------------------------------

func test_heroine_robs_the_till_with_her_gun() -> void:
	GameState.new_game()
	var site := _site(&"super24")
	var spot := site.counter.global_position
	_ground(spot)
	var player := _player(spot + Vector3.UP * 0.1)
	await physics_frames(5)
	GameState.arsenal.give(&"pistolet", 36)
	var to := site.clerk.global_position - player.global_position
	player.camera_rig.yaw = atan2(-to.x, -to.z)
	await physics_frames(15)
	assert_eq(player.combat.target(), site.clerk, "le caissier est la cible")
	Input.action_press(&"aim")
	await physics_frames(10)
	assert_eq(ShopSite.robbing, site, "braqué : le braquage commence")
	assert_eq(player._hint, Player.SHOUT_HINT, "le bouton Action devient « Crier »")
	var before := site.holdup.intimidation
	Input.action_press(&"interact")
	await physics_frames(2)
	Input.action_release(&"interact")
	await physics_frames(2)
	assert_almost(site.holdup.intimidation, minf(before + Holdup.SHOUT_GAIN, 1.0), 0.001, "elle crie : il a plus peur")
	site.holdup.intimidation = 0.4
	Input.action_press(&"attack")
	await physics_frames(2)
	Input.action_release(&"attack")
	await physics_frames(3)
	Input.action_release(&"aim")
	assert_eq(GameState.arsenal.clip_ammo(), 11, "elle a tiré")
	assert_true(site.clerk.alive and site.clerk.health == ShopClerk.HEALTH, "la balle passe au-dessus de sa tête")
	assert_almost(site.holdup.intimidation, 0.4 + Holdup.SHOT_GAIN, 0.001, "le coup de semonce l'impressionne")
	await physics_frames(2)
	GameState.new_game()


# --- Outils ---------------------------------------------------------------------------

## Les boutiques de l'île (sans les mettre à jour toutes seules) ; la
## première de l'enseigne `id`.
func _site(id: StringName) -> ShopSite:
	var shops := Shops.new()
	shops.map = _map()
	shops.process_mode = Node.PROCESS_MODE_DISABLED
	add_node(shops)
	for site in shops.sites:
		if site.shop.id == id:
			return site
	return null


func _player(at: Vector3) -> Player:
	var player := (load("res://scenes/actors/player.tscn") as PackedScene).instantiate() as Player
	player.position = at
	add_node(player)
	return player


func _ground(center: Vector3) -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	ground.add_child(shape)
	add_node(ground)
	ground.global_position = center - Vector3(0, 0.5, 0)


func _listen() -> void:
	_toasts.clear()
	_stimuli.clear()
	EventBus.toast_requested.connect(_on_toast)
	EventBus.stimulus_emitted.connect(_on_stimulus)


func _stop_listening() -> void:
	EventBus.toast_requested.disconnect(_on_toast)
	EventBus.stimulus_emitted.disconnect(_on_stimulus)


func _on_toast(text: String) -> void:
	_toasts.append(text)


func _on_stimulus(kind: StringName, _at: Vector3, _radius: float, _source: Node) -> void:
	_stimuli.append(kind)
