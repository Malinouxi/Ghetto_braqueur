extends TestSuite
## Jalon « Vie » (1/6) : Marisol plus organique (attentes, salut, inclinaison,
## foule, inertie plus douce).


class FakeWalker:
	extends Node3D
	var greeted_from := Vector3.INF
	var calm := true

	func can_greet() -> bool:
		return calm

	func greet(from: Vector3) -> void:
		greeted_from = from


func _walker(at: Vector3) -> FakeWalker:
	var w := FakeWalker.new()
	add_node(w)
	w.global_position = at
	return w


## Immobile cinq secondes : elle s'occupe, une attente à la fois, avec des
## pauses ; elle repart, tout s'arrête.
func test_idle_actions_after_a_while() -> void:
	var idle := PlayerIdle.new(7)
	var seen := {}
	assert_eq(idle.update(1.0, Vector3.ZERO, 0.0, 0.0, false, []), CharacterVisual.Pose.NONE)
	var t := 1.0
	var first := -1.0
	while t < 60.0:
		var p := idle.update(0.1, Vector3.ZERO, 0.0, 0.0, false, [])
		t += 0.1
		if p != CharacterVisual.Pose.NONE:
			if first < 0.0:
				first = t
			seen[p] = true
	assert_between(first, PlayerIdle.IDLE_DELAY, PlayerIdle.IDLE_DELAY + 0.3, "au bout de cinq secondes")
	assert_true(seen.size() >= 3, "plusieurs attentes : %s" % [seen.keys()])
	for p: CharacterVisual.Pose in seen:
		assert_true(p in PlayerIdle.ACTIONS)
	assert_eq(idle.update(0.1, Vector3.ZERO, 2.0, 0.0, false, []), CharacterVisual.Pose.NONE, "elle marche")
	assert_almost(idle.still, 0.0)
	idle.update(10.0, Vector3.ZERO, 0.0, 0.0, true, [])
	assert_almost(idle.still, 0.0, 0.001, "occupée (elle vise) : pas d'attente")


func test_pick_action() -> void:
	var idle := PlayerIdle.new(3)
	for i in 50:
		var a := idle.pick_action(CharacterVisual.Pose.IDLE_LOOK, false)
		assert_true(a != CharacterVisual.Pose.IDLE_LOOK, "pas deux fois la même")
		assert_true(a != CharacterVisual.Pose.IDLE_FAN, "s'éventer seulement au chaud")


## Un passant tranquille tout près : elle le salue, se tourne vers lui, il
## répond ; pas deux fois de suite.
func test_greets_a_passerby() -> void:
	var idle := PlayerIdle.new(5)
	var far := _walker(Vector3(30, 0, 0))
	var near := _walker(Vector3(0, 0, -4))
	var walkers := [far, near]
	idle.update(PlayerIdle.IDLE_DELAY + 0.1, Vector3.ZERO, 0.0, 0.0, false, walkers)
	var p := idle.update(0.1, Vector3.ZERO, 0.0, 0.0, false, walkers)
	assert_eq(p, CharacterVisual.Pose.WAVE)
	assert_eq(idle.greeted, near.get_instance_id())
	assert_eq(near.greeted_from, Vector3.ZERO, "il répond")
	assert_eq(far.greeted_from, Vector3.INF)
	assert_almost(idle.face_yaw, 0.0, 0.01, "tournée vers lui (devant = -Z)")
	# Fin du salut, pause, puis une attente ordinaire (le salut attend).
	var waves := 0
	for i in 200:
		if idle.update(0.1, Vector3.ZERO, 0.0, 0.0, false, walkers) == CharacterVisual.Pose.WAVE:
			waves += 1
	assert_true(waves < int(PlayerIdle.GREET_TIME * 10) + 2, "un seul salut")
	near.calm = false
	assert_true(PlayerIdle._greet_candidate(Vector3.ZERO, walkers) == null, "un passant qui fuit ne répond pas")


## Penchée vers l'intérieur des virages, plus en courant ; droite à l'arrêt.
func test_leans_into_turns() -> void:
	var idle := PlayerIdle.new(1)
	for i in 60:
		idle.update(1.0 / 60.0, Vector3.ZERO, 5.0, 2.0, false, [])
	var running := idle.lean
	assert_true(running > 0.1, "vers sa gauche en tournant à gauche : %.3f" % running)
	assert_true(running <= PlayerIdle.MAX_LEAN + 0.001)
	var walking := PlayerIdle.new(1)
	for i in 60:
		walking.update(1.0 / 60.0, Vector3.ZERO, 1.5, 2.0, false, [])
	assert_true(walking.lean < running * 0.5, "moins en marchant")
	for i in 120:
		idle.update(1.0 / 60.0, Vector3.ZERO, 0.0, 0.0, false, [])
	assert_almost(idle.lean, 0.0, 0.01, "droite à l'arrêt")
	for i in 60:
		idle.update(1.0 / 60.0, Vector3.ZERO, 5.0, -2.0, false, [])
	assert_true(idle.lean < -0.1, "et vers la droite")


## Dans la foule (deux passants tout près en marchant) : épaules rentrées.
func test_tucks_in_a_crowd() -> void:
	var idle := PlayerIdle.new(2)
	var a := _walker(Vector3(0.8, 0, 0))
	var b := _walker(Vector3(-0.6, 0, 0.5))
	assert_eq(PlayerIdle.crowd_count(Vector3.ZERO, [a, b]), 2)
	for i in 60:
		idle.update(1.0 / 60.0, Vector3.ZERO, 1.3, 0.0, false, [a, b])
	assert_true(idle.tuck > 0.5, "épaules rentrées : %.2f" % idle.tuck)
	b.position = Vector3(10, 0, 0)
	for i in 60:
		idle.update(1.0 / 60.0, Vector3.ZERO, 1.3, 0.0, false, [a, b])
	assert_almost(idle.tuck, 0.0, 0.01, "seule à côté d'un passant : normal")


## Le shader a les nouvelles poses ; le corps n'est envoyé que s'il change.
func test_poses_and_body() -> void:
	var code := FileAccess.get_file_as_string("res://shaders/character.gdshader")
	for id in [CharacterVisual.Pose.IDLE_HIPS, CharacterVisual.Pose.IDLE_FAN, CharacterVisual.Pose.IDLE_LOOK,
			CharacterVisual.Pose.IDLE_ADJUST, CharacterVisual.Pose.WAVE]:
		assert_true(code.contains("id == %d)" % id), "pose %d dans le shader" % id)
	assert_true(code.contains("instance uniform vec4 body"))
	var v := CharacterVisual.new()
	v.setup(CharacterLook.new())
	add_node(v)
	v.set_body(0.1234, 0.5)
	assert_almost(v.body().x, 0.125, 0.0001, "arrondi")
	assert_eq(v.get_instance_shader_parameter(&"body"), Vector4(0.125, 0.5, 0, 0))


## Un vrai passant répond au salut puis reprend sa route.
func test_pedestrian_answers() -> void:
	var ped := Pedestrian.new()
	add_node(ped)
	ped.visual.setup(CharacterLook.new())
	ped.state = Pedestrian.State.WANDER
	ped.global_position = Vector3(0, 0, 0)
	assert_true(ped.can_greet())
	ped.greet(Vector3(0, 0, 5))
	assert_eq(ped.state, Pedestrian.State.IDLE)
	assert_eq(ped.visual.get_target_pose(), CharacterVisual.Pose.WAVE)
	assert_almost(absf(ped.rotation.y), PI, 0.01, "tourné vers elle (+Z)")
	ped.state = Pedestrian.State.FLEE
	assert_false(ped.can_greet(), "qui fuit ne salue pas")


## Inertie plus douce qu'avant (accélération et virages).
func test_softer_inertia() -> void:
	var player: Player = load("res://scenes/actors/player.tscn").instantiate()
	assert_true(player.ground_acceleration < 35.0 and player.ground_deceleration < 45.0)
	assert_true(player.turn_sharpness < 14.0)
	assert_true(player.idle is PlayerIdle)
	player.free()
