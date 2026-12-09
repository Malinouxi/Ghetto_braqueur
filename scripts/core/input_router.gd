extends Node
## Unifie les entrées : clavier/souris, manette et commandes tactiles.
##
## Les actions sont déclarées ici en code (plutôt que dans project.godot)
## pour rester lisibles et faciles à modifier. Les commandes tactiles écrivent
## dans `touch_move` et appellent `add_look_delta()` ; le reste du jeu ne lit
## que `get_move_vector()`, `get_look_stick()` et `consume_look_delta()`.
## Un toucher bref de l'écran (sans glisser) est signalé par `tapped` (choix
## de la cible).
## Les boutons de la souris (PC) ne sont pas dans la table des actions : un
## clic n'agit que si l'interface ne l'a pas pris (voir `mouse_button()`).

## Toucher bref de l'écran, en coordonnées de la vue.
signal tapped(position: Vector2)

const STICK_DEADZONE := 0.2
## Boutons de la souris → actions. Molette et bouton du milieu : un coup.
const MOUSE_ACTIONS := {
	MOUSE_BUTTON_LEFT: &"attack",
	MOUSE_BUTTON_RIGHT: &"aim",
	MOUSE_BUTTON_WHEEL_DOWN: &"next_weapon",
	MOUSE_BUTTON_MIDDLE: &"next_target",
}
## Inclinaison (en degrés) qui donne le braquage maximal.
const TILT_FULL_DEG := 28.0

## Vecteur de déplacement venant du joystick tactile (x : droite, y : arrière).
var touch_move := Vector2.ZERO
## Joystick tactile de droite (vol à deux joysticks : pencher), comme touch_move.
var touch_tilt := Vector2.ZERO

var _look_accum := Vector2.ZERO
var _tilt_neutral := 0.0


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_actions()


func _register_actions() -> void:
	_axis_action(&"move_left", [KEY_A, KEY_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_axis_action(&"move_right", [KEY_D, KEY_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_axis_action(&"move_forward", [KEY_W, KEY_UP], JOY_AXIS_LEFT_Y, -1.0)
	_axis_action(&"move_back", [KEY_S, KEY_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_axis_action(&"look_left", [], JOY_AXIS_RIGHT_X, -1.0)
	_axis_action(&"look_right", [], JOY_AXIS_RIGHT_X, 1.0)
	_axis_action(&"look_up", [], JOY_AXIS_RIGHT_Y, -1.0)
	_axis_action(&"look_down", [], JOY_AXIS_RIGHT_Y, 1.0)
	_button_action(&"jump", [KEY_SPACE], [JOY_BUTTON_A])
	_button_action(&"sprint", [KEY_SHIFT], [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_B])
	_button_action(&"interact", [KEY_E, KEY_F], [JOY_BUTTON_Y])
	# Souris : voir MOUSE_ACTIONS.
	_button_action(&"attack", [], [JOY_BUTTON_RIGHT_SHOULDER])
	_button_action(&"aim", [], [JOY_BUTTON_LEFT_SHOULDER])
	_button_action(&"next_weapon", [KEY_R], [JOY_BUTTON_DPAD_RIGHT])
	_button_action(&"next_target", [KEY_TAB], [JOY_BUTTON_DPAD_UP])
	# Conduite (mêmes touches qu'à pied : les deux modes ne sont jamais actifs ensemble).
	_trigger_action(&"accelerate", [KEY_W, KEY_UP], JOY_AXIS_TRIGGER_RIGHT)
	_trigger_action(&"brake", [KEY_S, KEY_DOWN], JOY_AXIS_TRIGGER_LEFT)
	_axis_action(&"steer_left", [KEY_A, KEY_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_axis_action(&"steer_right", [KEY_D, KEY_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_button_action(&"handbrake", [KEY_SPACE], [JOY_BUTTON_RIGHT_SHOULDER])
	# Dépanneuse : accrocher ou lâcher la voiture de derrière.
	_button_action(&"tow", [KEY_T], [JOY_BUTTON_X])
	# Vol (J7) : monter et descendre (gâchettes de la manette aussi).
	_button_action(&"fly_up", [KEY_SPACE, KEY_PAGEUP], [JOY_BUTTON_A])
	_joy_axis_event(&"fly_up", JOY_AXIS_TRIGGER_RIGHT)
	_button_action(&"fly_down", [KEY_C, KEY_PAGEDOWN], [JOY_BUTTON_B])
	_joy_axis_event(&"fly_down", JOY_AXIS_TRIGGER_LEFT)
	_button_action(&"toggle_debug", [KEY_F1], [JOY_BUTTON_BACK])
	_button_action(&"pause", [KEY_ESCAPE], [JOY_BUTTON_START])
	_button_action(&"map", [KEY_M], [JOY_BUTTON_DPAD_DOWN])


func _axis_action(action: StringName, keys: Array, axis: JoyAxis, direction: float) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, STICK_DEADZONE)
	for key: Key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)
	var joy := InputEventJoypadMotion.new()
	joy.axis = axis
	joy.axis_value = direction
	InputMap.action_add_event(action, joy)


func _trigger_action(action: StringName, keys: Array, axis: JoyAxis) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.1)
	for key: Key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)
	var joy := InputEventJoypadMotion.new()
	joy.axis = axis
	joy.axis_value = 1.0
	InputMap.action_add_event(action, joy)


## Ajoute une gâchette (axe de 0 à 1) à une action existante.
func _joy_axis_event(action: StringName, axis: JoyAxis) -> void:
	var joy := InputEventJoypadMotion.new()
	joy.axis = axis
	joy.axis_value = 1.0
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis == axis:
			return
	InputMap.action_add_event(action, joy)


func _button_action(action: StringName, keys: Array, joy_buttons: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key: Key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)
	for button: JoyButton in joy_buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = button
		InputMap.action_add_event(action, jb)


## Déplacement demandé, longueur ≤ 1 (x : droite, y : arrière).
func get_move_vector() -> Vector2:
	var v := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if touch_move.length_squared() > v.length_squared():
		v = touch_move
	return v.limit_length(1.0)


## Accélérateur (0 à 1).
func get_throttle() -> float:
	return Input.get_action_strength(&"accelerate")


## Frein / marche arrière (0 à 1).
func get_brake() -> float:
	return Input.get_action_strength(&"brake")


func is_handbrake() -> bool:
	return Input.is_action_pressed(&"handbrake")


## Direction (-1 gauche, 1 droite) : clavier, manette, boutons tactiles,
## joystick tactile ou inclinaison du téléphone selon le réglage.
func get_steer() -> float:
	var steer := Input.get_axis(&"steer_left", &"steer_right")
	var touch := 0.0
	match Settings.drive_scheme:
		Settings.DriveScheme.JOYSTICK:
			touch = touch_move.x
		Settings.DriveScheme.TILT:
			touch = get_tilt_steer()
	if absf(touch) > absf(steer):
		steer = touch
	return clampf(steer, -1.0, 1.0)


## Prend la position actuelle du téléphone comme « volant droit ».
func calibrate_tilt() -> void:
	_tilt_neutral = _tilt_angle()


## Direction donnée par l'inclinaison du téléphone (-1 à 1).
func get_tilt_steer() -> float:
	var delta := wrapf(_tilt_angle() - _tilt_neutral, -PI, PI)
	var value := clampf(delta / deg_to_rad(TILT_FULL_DEG), -1.0, 1.0)
	return -value if Settings.tilt_invert else value


## Rotation du téléphone autour de l'axe perpendiculaire à l'écran (comme un volant).
func _tilt_angle() -> float:
	var g := Input.get_gravity()
	if g.length_squared() < 0.01:
		return 0.0
	return atan2(g.x, g.y)


## Montée demandée en vol (−1 : descendre, 1 : monter), boutons Monter et
## Descendre (Espace et C au clavier, gâchettes de la manette).
func get_fly_climb() -> float:
	return clampf(Input.get_action_strength(&"fly_up") - Input.get_action_strength(&"fly_down"), -1.0, 1.0)


## Joystick de droite en vol à deux joysticks : tactile ou stick droit.
func get_tilt_stick() -> Vector2:
	var v := get_look_stick()
	if touch_tilt.length_squared() > v.length_squared():
		v = touch_tilt
	return v.limit_length(1.0)


## Stick droit de la manette (rotation continue de la caméra).
func get_look_stick() -> Vector2:
	return Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")


## Ajoute un glissement de caméra en pixels (doigt ou souris).
func add_look_delta(pixels: Vector2) -> void:
	_look_accum += pixels


## Renvoie le glissement accumulé depuis le dernier appel, puis le remet à zéro.
func consume_look_delta() -> Vector2:
	var d := _look_accum
	_look_accum = Vector2.ZERO
	return d


## Signale un toucher bref (les commandes tactiles l'appellent).
func tap(position: Vector2) -> void:
	tapped.emit(position)


## Vrai si on doit afficher les commandes tactiles.
func uses_touch() -> bool:
	return DisplayServer.is_touchscreen_available() or Settings.force_touch_controls


func _unhandled_input(event: InputEvent) -> void:
	# Souris sur PC : le premier clic capture le curseur (caméra), les suivants
	# frappent ou tirent. Jamais un clic simulé par un toucher.
	if uses_touch():
		return
	var mb := event as InputEventMouseButton
	if mb and mb.device != InputEvent.DEVICE_ID_EMULATION:
		if mb.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			mouse_button(mb)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		add_look_delta(event.relative)
	elif event.is_action_pressed(&"pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Un bouton de la souris que le jeu reçoit (pas pris par l'interface).
func mouse_button(mb: InputEventMouseButton) -> void:
	var action: StringName = MOUSE_ACTIONS.get(mb.button_index, &"")
	if action == &"":
		return
	if action == &"next_weapon" or action == &"next_target":
		if mb.pressed:
			var tap := InputEventAction.new()
			tap.action = action
			tap.pressed = true
			Input.parse_input_event(tap)
	elif mb.pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		touch_move = Vector2.ZERO
		touch_tilt = Vector2.ZERO
		_look_accum = Vector2.ZERO
