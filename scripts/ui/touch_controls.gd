class_name TouchControls
extends Control
## Commandes tactiles multi-touch, dessinées en code (aucune texture).
##
## À pied :
## - moitié gauche : joystick flottant (il apparaît sous le doigt et le suit
##   si on dépasse le bord) ;
## - moitié droite : glisser pour tourner la caméra, toucher brièvement
##   quelqu'un pour le prendre pour cible ;
## - boutons d'action en bas à droite (« Viser » en plus avec une arme à feu).
## En voiture, la disposition dépend du schéma de conduite choisi
## (joystick, boutons gauche/droite, ou inclinaison du téléphone).
## En hélicoptère (J7) : joystick à gauche et boutons Monter / Descendre, ou
## deux joysticks (celui de droite remplace la caméra) selon Settings.fly_scheme.
##
## Les zones des Controls du groupe `touch_blocker` (menu de debug...) sont
## ignorées pour ne pas déclencher deux choses avec le même doigt.

const BLOCKER_GROUP := &"touch_blocker"
const JOYSTICK_ZONE := 0.45
const STICK_RADIUS_RATIO := 0.11
const STICK_DEADZONE := 0.12
## Un toucher plus court que ça (ms), qui a moins glissé que ça (px), est un « tap ».
const TAP_TIME_MS := 300
const TAP_SLOP := 24.0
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

## Boutons à pied. `offset` est en rayons de bouton, depuis le coin choisi
## (`left` = coin bas-gauche, sinon bas-droit). `icon` remplace le texte.
const FOOT_BUTTONS: Array[Dictionary] = [
	{"action": &"jump", "label": "Saut", "offset": Vector2(-1.4, -1.4), "scale": 1.2},
	{"action": &"sprint", "label": "Sprint", "offset": Vector2(-3.9, -1.1), "scale": 0.95},
	{"action": &"interact", "label": "Action", "offset": Vector2(-1.2, -4.0), "scale": 0.95},
	{"action": &"attack", "label": "Frapper", "offset": Vector2(-3.7, -3.5), "scale": 0.95},
]

## Avec une arme à feu en main.
const AIM_BUTTON: Dictionary = {"action": &"aim", "label": "Viser", "offset": Vector2(-6.1, -2.4), "scale": 0.95}

const PEDALS: Array[Dictionary] = [
	{"action": &"accelerate", "label": "Gaz", "offset": Vector2(-1.5, -1.5), "scale": 1.35},
	{"action": &"brake", "label": "Frein", "offset": Vector2(-4.4, -1.2), "scale": 1.1},
	{"action": &"handbrake", "label": "Frein à main", "offset": Vector2(-1.4, -4.4), "scale": 1.0},
	{"action": &"interact", "label": "Sortir", "offset": Vector2(-1.1, -7.0), "scale": 0.8},
]

## Au volant d'une dépanneuse (« Lâcher » quand une voiture est accrochée).
const TOW_BUTTON: Dictionary = {"action": &"tow", "label": "Remorquer", "offset": Vector2(-4.2, -4.1), "scale": 0.85}

## En vol à un joystick (Settings.FlyScheme.ONE_STICK).
const FLY_BUTTONS: Array[Dictionary] = [
	{"action": &"fly_up", "label": "Monter", "offset": Vector2(-1.5, -1.5), "scale": 1.35},
	{"action": &"fly_down", "label": "Descendre", "offset": Vector2(-4.4, -1.2), "scale": 1.1},
	{"action": &"interact", "label": "Sortir", "offset": Vector2(-1.1, -4.6), "scale": 0.8},
]
## En vol à deux joysticks : seulement « Sortir », tout en haut.
const FLY_EXIT_BUTTON: Dictionary = {"action": &"interact", "label": "Sortir", "offset": Vector2(-1.1, -7.0), "scale": 0.8}

## Passagère (Acte 4, 4/6) : elle tire, le reste de l'écran tourne la caméra.
const RIDE_BUTTONS: Array[Dictionary] = [
	{"action": &"attack", "label": "Tirer", "offset": Vector2(-1.7, -1.7), "scale": 1.45},
	{"action": &"interact", "label": "Sortir", "offset": Vector2(-1.1, -7.0), "scale": 0.8},
]

const STEER_BUTTONS: Array[Dictionary] = [
	{"action": &"steer_left", "icon": &"left", "offset": Vector2(1.6, -1.5), "scale": 1.3, "left": true},
	{"action": &"steer_right", "icon": &"right", "offset": Vector2(4.6, -1.5), "scale": 1.3, "left": true},
]

## Vrai en voiture.
var driving := false
## Vrai quand quelqu'un conduit pour elle.
var riding := false
## Vrai avec une arme à feu en main (bouton « Viser », « Tirer » au lieu de « Frapper »).
var armed := false
## Vrai au volant d'une dépanneuse, et quand elle remorque.
var tow_truck := false
var towing := false
## Vrai à la nage (J7) : « Plonger » au lieu de « Saut ».
var swimming := false
## Vrai aux commandes d'un hélicoptère (J7).
var flying := false

var _buttons: Array[Dictionary] = []
var _joystick_enabled := true
var _interact_label := "Action"
var _stick_touch := -1
var _stick_origin := Vector2.ZERO
var _stick_finger := Vector2.ZERO
## Joystick de droite (vol à deux joysticks) : il prend la place de la caméra.
var _right_stick_enabled := false
var _tilt_touch := -1
var _tilt_origin := Vector2.ZERO
var _tilt_finger := Vector2.ZERO
var _look_touch := -1
var _look_start_ms := 0
var _look_moved := 0.0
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


static func ride_layout() -> Dictionary:
	return {"buttons": RIDE_BUTTONS.duplicate(), "joystick": false}


## Boutons et joysticks pour un mode et un schéma de conduite (ou de vol) donnés.
static func layout_for(is_driving: bool, scheme: int, is_armed := false, can_tow := false,
		is_flying := false, fly_scheme := 0) -> Dictionary:
	if is_flying:
		var fly: Array[Dictionary] = []
		if fly_scheme == Settings.FlyScheme.TWO_STICKS:
			fly.append(FLY_EXIT_BUTTON)
			return {"buttons": fly, "joystick": true, "right_stick": true}
		fly.append_array(FLY_BUTTONS)
		return {"buttons": fly, "joystick": true}
	if not is_driving:
		var foot: Array[Dictionary] = []
		foot.append_array(FOOT_BUTTONS)
		if is_armed:
			foot.append(AIM_BUTTON)
		return {"buttons": foot, "joystick": true}
	var buttons: Array[Dictionary] = []
	buttons.append_array(PEDALS)
	if can_tow:
		buttons.append(TOW_BUTTON)
	match scheme:
		Settings.DriveScheme.BUTTONS:
			buttons.append_array(STEER_BUTTONS)
			return {"buttons": buttons, "joystick": false}
		Settings.DriveScheme.TILT:
			return {"buttons": buttons, "joystick": false}
	return {"buttons": buttons, "joystick": true}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	EventBus.settings_changed.connect(_refresh)
	EventBus.vehicle_entered.connect(_on_vehicle_entered)
	EventBus.vehicle_exited.connect(_on_vehicle_exited)
	EventBus.tow_changed.connect(_on_tow_changed)
	EventBus.seat_changed.connect(_on_seat_changed)
	EventBus.interaction_hint_changed.connect(_on_hint)
	EventBus.player_swimming.connect(_on_swimming)
	GameState.arsenal.changed.connect(_on_arsenal_changed)
	armed = GameState.arsenal.weapon().is_gun()
	_refresh()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			_layout()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE, NOTIFICATION_PAUSED:
			_release_all()


func _set_driving(value: bool) -> void:
	driving = value
	_refresh()


func _on_vehicle_entered(vehicle: Node3D) -> void:
	var hitch := (vehicle as Vehicle).tow if vehicle is Vehicle else null
	tow_truck = hitch != null
	towing = hitch != null and hitch.towed != null
	flying = vehicle is Aircraft
	_set_driving(true)


func _on_seat_changed(passenger: bool) -> void:
	riding = passenger
	_refresh()


func _on_vehicle_exited(_vehicle: Node3D) -> void:
	riding = false
	tow_truck = false
	towing = false
	flying = false
	_set_driving(false)


func _on_tow_changed(truck: Node3D, now_towing: bool) -> void:
	if (truck as Vehicle).is_player_driven():
		towing = now_towing
		queue_redraw()


func _on_hint(text: String) -> void:
	_interact_label = "Action"
	for verb: String in ["Voler", "Braquer", "Acheter", "Crier", "Monter"]:
		if text.begins_with(verb):
			_interact_label = verb
	if text.begins_with("Se hisser"):
		_interact_label = "Hisser"
	elif text.begins_with("Grimper"):
		_interact_label = "Grimper"
	elif text.begins_with("Descendre"):
		_interact_label = "Descendre"
	queue_redraw()


func _on_swimming(now: bool) -> void:
	swimming = now
	queue_redraw()


## L'arme change : boutons refaits sans lâcher le joystick (on change d'arme
## en courant).
func _on_arsenal_changed() -> void:
	var now := GameState.arsenal.weapon().is_gun()
	if now == armed:
		queue_redraw()
		return
	armed = now
	_release_buttons()
	_apply_layout()


func _refresh() -> void:
	_release_all()
	visible = InputRouter.uses_touch()
	_apply_layout()


func _apply_layout() -> void:
	var layout := ride_layout() if riding else layout_for(driving, Settings.drive_scheme, armed, tow_truck, flying, Settings.fly_scheme)
	_buttons.assign(layout["buttons"])
	_joystick_enabled = layout["joystick"]
	_right_stick_enabled = layout.get("right_stick", false)
	_layout()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, event.position)
		else:
			_on_release(event.index, event.position)
	elif event is InputEventScreenDrag:
		_on_drag(event.index, event.position, event.relative)


func _on_press(index: int, pos: Vector2) -> void:
	if _is_over_blocker(pos):
		return
	var b := _button_at(pos)
	if b >= 0:
		_button_touches[index] = b
		Input.action_press(_buttons[b]["action"])
	elif _joystick_enabled and pos.x < size.x * JOYSTICK_ZONE and _stick_touch == -1:
		_stick_touch = index
		_stick_origin = pos
		_stick_finger = pos
		InputRouter.touch_move = Vector2.ZERO
	elif _right_stick_enabled:
		if _tilt_touch == -1 and pos.x > size.x * (1.0 - JOYSTICK_ZONE):
			_tilt_touch = index
			_tilt_origin = pos
			_tilt_finger = pos
			InputRouter.touch_tilt = Vector2.ZERO
	elif _look_touch == -1:
		_look_touch = index
		_look_start_ms = Time.get_ticks_msec()
		_look_moved = 0.0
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
	elif index == _tilt_touch:
		var r := _stick_radius()
		var offset := pos - _tilt_origin
		if offset.length() > r:
			_tilt_origin = pos - offset.normalized() * r
		_tilt_finger = pos
		InputRouter.touch_tilt = compute_stick(pos - _tilt_origin, r, STICK_DEADZONE)
		queue_redraw()
	elif index == _look_touch:
		_look_moved += relative.length()
		InputRouter.add_look_delta(relative)


func _on_release(index: int, pos: Vector2) -> void:
	if index == _stick_touch:
		_stick_touch = -1
		InputRouter.touch_move = Vector2.ZERO
	elif index == _tilt_touch:
		_tilt_touch = -1
		InputRouter.touch_tilt = Vector2.ZERO
	elif index == _look_touch:
		_look_touch = -1
		if _look_moved < TAP_SLOP and Time.get_ticks_msec() - _look_start_ms < TAP_TIME_MS:
			InputRouter.tap(pos)
	elif _button_touches.has(index):
		var b: int = _button_touches[index]
		_button_touches.erase(index)
		if b not in _button_touches.values() and b < _buttons.size():
			Input.action_release(_buttons[b]["action"])
	queue_redraw()


func _release_all() -> void:
	_release_buttons()
	_stick_touch = -1
	_look_touch = -1
	_tilt_touch = -1
	InputRouter.touch_move = Vector2.ZERO
	InputRouter.touch_tilt = Vector2.ZERO
	queue_redraw()


func _release_buttons() -> void:
	for b: int in _button_touches.values():
		if b < _buttons.size():
			Input.action_release(_buttons[b]["action"])
	_button_touches.clear()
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
	var margin := size.y * MARGIN_RATIO
	var right_corner := safe.end - Vector2.ONE * margin
	var left_corner := Vector2(safe.position.x + margin, safe.end.y - margin)
	for b in _buttons:
		var corner := left_corner if b.get("left", false) else right_corner
		_centers.append(corner + b["offset"] * base)
		_radii.append(base * float(b["scale"]))
	queue_redraw()


func _default_stick_center() -> Vector2:
	var safe := _safe_rect()
	var r := _stick_radius()
	return Vector2(safe.position.x + r * 1.8, safe.end.y - r * 1.6)


func _draw() -> void:
	if _joystick_enabled:
		_draw_stick()
	if _right_stick_enabled:
		_draw_tilt_stick()
	var pressed: Array = _button_touches.values()
	var font := get_theme_default_font()
	for i in _centers.size():
		var c := _centers[i]
		var radius := _radii[i]
		var b: Dictionary = _buttons[i]
		draw_circle(c, radius, COLOR_BUTTON_PRESSED if i in pressed else COLOR_BUTTON)
		draw_arc(c, radius, 0.0, TAU, 40, COLOR_BUTTON_RING, 2.5, true)
		if b.has("icon"):
			_draw_arrow(c, radius * 0.45, -1.0 if b["icon"] == &"left" else 1.0)
			continue
		var label: String = b["label"]
		if b["action"] == &"interact" and not driving:
			label = _interact_label
		elif b["action"] == &"attack" and armed:
			label = "Tirer"
		elif b["action"] == &"jump" and swimming:
			label = "Plonger"
		elif b["action"] == &"tow" and towing:
			label = "Lâcher"
		var font_size := int(radius * (0.4 if label.length() <= 6 else 0.28))
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(font, c + Vector2(-text_size.x * 0.5, font_size * 0.35), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_TEXT)


func _draw_stick() -> void:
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


func _draw_tilt_stick() -> void:
	var r := _stick_radius()
	if _tilt_touch >= 0:
		draw_circle(_tilt_origin, r, COLOR_STICK_BASE)
		draw_arc(_tilt_origin, r, 0.0, TAU, 48, COLOR_STICK_RING, 3.0, true)
		draw_circle(_tilt_origin + (_tilt_finger - _tilt_origin).limit_length(r), r * 0.42, COLOR_STICK_KNOB)
	else:
		var safe := _safe_rect()
		var hint := Vector2(safe.end.x - r * 1.8, safe.end.y - r * 1.6)
		draw_arc(hint, r, 0.0, TAU, 48, COLOR_HINT, 2.0, true)
		draw_circle(hint, r * 0.42, COLOR_HINT)


func _draw_arrow(center: Vector2, half: float, direction: float) -> void:
	var tip := center + Vector2(direction * half, 0.0)
	var back := center - Vector2(direction * half * 0.7, 0.0)
	draw_colored_polygon(PackedVector2Array([
		tip, back + Vector2(0.0, -half), back + Vector2(0.0, half),
	]), COLOR_TEXT)
