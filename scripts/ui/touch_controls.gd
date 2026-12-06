class_name TouchControls
extends Control
## Commandes tactiles multi-touch, dessinées en code (aucune texture).
##
## - Moitié gauche : joystick flottant (il apparaît sous le doigt et le suit
##   si on dépasse le bord).
## - Moitié droite : glisser pour tourner la caméra.
## - Boutons d'action en bas à droite (ils déclenchent les actions d'entrée).
##
## Les zones des Controls du groupe `touch_blocker` (menu de debug...) sont
## ignorées pour ne pas déclencher deux choses avec le même doigt.

const BLOCKER_GROUP := &"touch_blocker"
const JOYSTICK_ZONE := 0.45
const STICK_RADIUS_RATIO := 0.11
const STICK_DEADZONE := 0.12
const BUTTON_RADIUS_RATIO := 0.075
const MARGIN_RATIO := 0.05

const COLOR_STICK_BASE := Color(1, 1, 1, 0.10)
const COLOR_STICK_RING := Color(1, 1, 1, 0.35)
const COLOR_STICK_KNOB := Color(1, 1, 1, 0.45)
const COLOR_HINT := Color(1, 1, 1, 0.10)
const COLOR_BUTTON := Color(0.05, 0.05, 0.08, 0.35)
const COLOR_BUTTON_PRESSED := Color(1.0, 0.55, 0.2, 0.55)
const COLOR_BUTTON_RING := Color(1, 1, 1, 0.45)
const COLOR_TEXT := Color(1, 1, 1, 0.9)

## Boutons : `offset` est exprimé en rayons de bouton, depuis le coin bas-droit.
var buttons: Array[Dictionary] = [
	{"action": &"jump", "label": "Saut", "offset": Vector2(-1.4, -1.4), "scale": 1.2},
	{"action": &"sprint", "label": "Sprint", "offset": Vector2(-3.9, -1.1), "scale": 0.95},
	{"action": &"interact", "label": "Action", "offset": Vector2(-1.2, -4.0), "scale": 0.95},
	{"action": &"attack", "label": "Frapper", "offset": Vector2(-3.7, -3.5), "scale": 0.95},
]

var _stick_touch := -1
var _stick_origin := Vector2.ZERO
var _stick_finger := Vector2.ZERO
var _look_touch := -1
var _button_touches := {}
var _centers: Array[Vector2] = []
var _radii: Array[float] = []


## Convertit le décalage du doigt en vecteur de joystick (longueur 0 à 1),
## avec une zone morte et une remise à l'échelle pour garder de la précision.
static func compute_stick(offset: Vector2, radius: float, deadzone: float) -> Vector2:
	if radius <= 0.0:
		return Vector2.ZERO
	var v := offset / radius
	var length := v.length()
	if length <= deadzone:
		return Vector2.ZERO
	var scaled := (minf(length, 1.0) - deadzone) / (1.0 - deadzone)
	return v / length * scaled


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	EventBus.settings_changed.connect(_update_visibility)
	_update_visibility()
	_layout()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			_layout()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE:
			_release_all()


func _update_visibility() -> void:
	visible = InputRouter.uses_touch()
	if not visible:
		_release_all()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, event.position)
		else:
			_on_release(event.index)
	elif event is InputEventScreenDrag:
		_on_drag(event.index, event.position, event.relative)


func _on_press(index: int, pos: Vector2) -> void:
	if _is_over_blocker(pos):
		return
	var b := _button_at(pos)
	if b >= 0:
		_button_touches[index] = b
		Input.action_press(buttons[b]["action"])
	elif pos.x < size.x * JOYSTICK_ZONE and _stick_touch == -1:
		_stick_touch = index
		_stick_origin = pos
		_stick_finger = pos
		InputRouter.touch_move = Vector2.ZERO
	elif _look_touch == -1:
		_look_touch = index
	queue_redraw()


func _on_drag(index: int, pos: Vector2, relative: Vector2) -> void:
	if index == _stick_touch:
		var r := _stick_radius()
		var offset := pos - _stick_origin
		if offset.length() > r:
			# Le joystick suit le doigt : pas besoin de revenir au centre.
			_stick_origin = pos - offset.normalized() * r
		_stick_finger = pos
		InputRouter.touch_move = compute_stick(pos - _stick_origin, r, STICK_DEADZONE)
		queue_redraw()
	elif index == _look_touch:
		InputRouter.add_look_delta(relative)


func _on_release(index: int) -> void:
	if index == _stick_touch:
		_stick_touch = -1
		InputRouter.touch_move = Vector2.ZERO
	elif index == _look_touch:
		_look_touch = -1
	elif _button_touches.has(index):
		var b: int = _button_touches[index]
		_button_touches.erase(index)
		if b not in _button_touches.values():
			Input.action_release(buttons[b]["action"])
	queue_redraw()


func _release_all() -> void:
	for b: int in _button_touches.values():
		Input.action_release(buttons[b]["action"])
	_button_touches.clear()
	_stick_touch = -1
	_look_touch = -1
	InputRouter.touch_move = Vector2.ZERO
	queue_redraw()


func _button_at(pos: Vector2) -> int:
	for i in _centers.size():
		# Zone de toucher un peu plus large que le dessin : plus tolérant.
		if pos.distance_to(_centers[i]) <= _radii[i] * 1.15:
			return i
	return -1


func _is_over_blocker(pos: Vector2) -> bool:
	for node in get_tree().get_nodes_in_group(BLOCKER_GROUP):
		var ctrl := node as Control
		if ctrl and ctrl.is_visible_in_tree() and ctrl.get_global_rect().has_point(pos):
			return true
	return false


func _stick_radius() -> float:
	return size.y * STICK_RADIUS_RATIO


## Zone sûre de l'écran (hors poinçon de caméra), en coordonnées de la vue.
func _safe_rect() -> Rect2:
	var full := Rect2(Vector2.ZERO, size)
	if not OS.has_feature("mobile"):
		return full
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x <= 0.0 or win.y <= 0.0 or safe.size.x <= 0.0:
		return full
	var s := size / win
	return Rect2(safe.position * s, safe.size * s).intersection(full)


func _layout() -> void:
	_centers.clear()
	_radii.clear()
	var safe := _safe_rect()
	var base := size.y * BUTTON_RADIUS_RATIO
	var corner := safe.end - Vector2.ONE * size.y * MARGIN_RATIO
	for b in buttons:
		var r: float = base * b["scale"]
		_centers.append(corner + b["offset"] * base)
		_radii.append(r)
	queue_redraw()


func _default_stick_center() -> Vector2:
	var safe := _safe_rect()
	var r := _stick_radius()
	return Vector2(safe.position.x + r * 1.8, safe.end.y - r * 1.6)


func _draw() -> void:
	var r := _stick_radius()
	if _stick_touch >= 0:
		draw_circle(_stick_origin, r, COLOR_STICK_BASE)
		draw_arc(_stick_origin, r, 0.0, TAU, 48, COLOR_STICK_RING, 3.0, true)
		var knob := _stick_origin + (_stick_finger - _stick_origin).limit_length(r)
		draw_circle(knob, r * 0.42, COLOR_STICK_KNOB)
	else:
		var hint := _default_stick_center()
		draw_arc(hint, r, 0.0, TAU, 48, COLOR_HINT, 2.0, true)
		draw_circle(hint, r * 0.42, COLOR_HINT)

	var pressed: Array = _button_touches.values()
	var font := get_theme_default_font()
	for i in _centers.size():
		var c := _centers[i]
		var radius := _radii[i]
		draw_circle(c, radius, COLOR_BUTTON_PRESSED if i in pressed else COLOR_BUTTON)
		draw_arc(c, radius, 0.0, TAU, 40, COLOR_BUTTON_RING, 2.5, true)
		var label: String = buttons[i]["label"]
		var font_size := int(radius * 0.4)
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(font, c + Vector2(-text_size.x * 0.5, font_size * 0.35), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_TEXT)
