extends TestSuite


func test_stick_inside_deadzone_is_zero() -> void:
	assert_eq(TouchControls.compute_stick(Vector2(5, 0), 100.0, 0.12), Vector2.ZERO)


func test_stick_full_deflection_is_one() -> void:
	var v := TouchControls.compute_stick(Vector2(0, -100), 100.0, 0.12)
	assert_almost(v.length(), 1.0)
	assert_almost(v.y, -1.0)


func test_stick_beyond_radius_is_clamped() -> void:
	assert_almost(TouchControls.compute_stick(Vector2(300, 0), 100.0, 0.12).length(), 1.0)


func test_stick_is_rescaled_after_deadzone() -> void:
	# À mi-chemin entre la zone morte et le bord : 0,5.
	var v := TouchControls.compute_stick(Vector2(56, 0), 100.0, 0.12)
	assert_almost(v.x, 0.5, 0.001)


func test_stick_with_zero_radius_is_safe() -> void:
	assert_eq(TouchControls.compute_stick(Vector2(10, 10), 0.0, 0.12), Vector2.ZERO)


## Sur le téléphone, chaque toucher est aussi converti en clic gauche : ce clic
## ne doit pas tirer (seuls les boutons Tirer / Frapper tirent).
func test_touching_the_screen_does_not_fire() -> void:
	var emulating := Input.is_emulating_mouse_from_touch()
	Input.set_emulate_mouse_from_touch(true)
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = Vector2(300, 300)
	touch.pressed = true
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	var fired := Input.is_action_pressed(&"attack") or Input.is_action_pressed(&"aim")
	touch.pressed = false
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	Input.set_emulate_mouse_from_touch(emulating)
	assert_false(fired, "un toucher n'est ni un tir ni une visée")


## Un clic de souris pris par l'interface (menu de debug, boutique) ne tire
## pas : la souris n'est pas dans la table des actions, seuls les clics qui
## arrivent au jeu passent par InputRouter.mouse_button().
func test_clicking_a_menu_does_not_fire() -> void:
	for action: StringName in [&"attack", &"aim", &"next_weapon", &"next_target"]:
		for ev in InputMap.action_get_events(action):
			assert_false(ev is InputEventMouseButton, "%s : pas de bouton de souris dans la table" % action)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	InputRouter.mouse_button(click)
	assert_true(Input.is_action_pressed(&"attack"), "un clic dans le jeu tire")
	click.pressed = false
	InputRouter.mouse_button(click)
	assert_false(Input.is_action_pressed(&"attack"), "relâché")
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	InputRouter.mouse_button(click)
	assert_true(Input.is_action_pressed(&"aim"), "clic droit : viser")
	click.pressed = false
	InputRouter.mouse_button(click)
	assert_false(Input.is_action_pressed(&"aim"), "on baisse l'arme")


func test_tow_button_only_in_a_tow_truck() -> void:
	for scheme in [Settings.DriveScheme.BUTTONS, Settings.DriveScheme.TILT]:
		var plain: Array = TouchControls.layout_for(true, scheme)["buttons"]
		var tow: Array = TouchControls.layout_for(true, scheme, false, true)["buttons"]
		assert_false(plain.any(func(b: Dictionary) -> bool: return b["action"] == &"tow"), "pas de bouton dans une voiture")
		assert_true(tow.any(func(b: Dictionary) -> bool: return b["action"] == &"tow"), "« Remorquer » dans une dépanneuse")
	var foot: Array = TouchControls.layout_for(false, Settings.DriveScheme.BUTTONS, false, true)["buttons"]
	assert_false(foot.any(func(b: Dictionary) -> bool: return b["action"] == &"tow"), "pas à pied")
	assert_true(InputMap.has_action(&"tow"), "action déclarée (touche T)")
