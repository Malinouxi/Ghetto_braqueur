class_name PhoneDial
extends Control
## Cabines (3/6) : le cadran d'une cabine (jeu en pause), ouvert par
## « Composer un numéro » devant une cabine qui marche. Douze touches avec
## les lettres du clavier d'un téléphone, Effacer, Appeler, Raccrocher ; le
## numéro va à `Cheats.dial` (codes de triche 555-...), la réponse s'affiche.
## Au clavier (PC) : chiffres, Retour arrière, Entrée, Échap.

const MAX_DIGITS := 11

static var current: PhoneDial

var number := ""
var _display: Label
var _reply: Label
var _was_paused := false


func _ready() -> void:
	current = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(TouchControls.BLOCKER_GROUP)
	visible = false
	add_child(UiStyle.dim(0.45))
	var panel := UiStyle.panel()
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(UiStyle.neon_title("TELEFONO PÚBLICO", 34))
	_display = UiStyle.label("", 40, UiStyle.MONEY)
	_display.label_settings.font = UiStyle.retro_font()
	box.add_child(_display)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for key in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]:
		var letters: String = Cheats.KEYPAD[int(key)] if key.is_valid_int() else ""
		var b := UiStyle.button(key if letters.is_empty() else "%s  %s" % [key, letters], UiStyle.BUTTON_COLOR, 170.0)
		b.custom_minimum_size = Vector2(170, 50)
		b.pressed.connect(press.bind(key))
		grid.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var erase := UiStyle.button("Effacer", UiStyle.BUTTON_COLOR, 170.0)
	erase.pressed.connect(backspace)
	row.add_child(erase)
	var call := UiStyle.button("Appeler", UiStyle.GO_COLOR, 170.0)
	call.pressed.connect(call_number)
	row.add_child(call)
	var hang := UiStyle.button("Raccrocher", UiStyle.STOP_COLOR, 170.0)
	hang.pressed.connect(close)
	row.add_child(hang)
	_reply = UiStyle.label("", 20, UiStyle.GOLD)
	_reply.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reply.custom_minimum_size = Vector2(526, 56)
	box.add_child(_reply)


func _exit_tree() -> void:
	if current == self:
		current = null


func open() -> void:
	number = ""
	_reply.text = "Une tonalité. Quelque part, une pièce tombe."
	_refresh()
	if not visible:
		_was_paused = get_tree().paused
	visible = true
	get_tree().paused = true
	SoundKit.ui(&"decroche", -6.0)


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = _was_paused


func press(key: String) -> void:
	if number.length() < MAX_DIGITS:
		number += key
	_refresh()


func backspace() -> void:
	number = number.left(-1)
	_refresh()


## Compose le numéro ; renvoie la réponse (affichée aussi en bas du cadran).
func call_number() -> String:
	var said := Cheats.current.dial(number) if Cheats.current else Cheats.WRONG_NUMBER
	_reply.text = said
	number = ""
	_refresh()
	return said


## Numéro affiché : 555-1234.
static func pretty(digits: String) -> String:
	if digits.length() <= 3:
		return digits
	return "%s-%s" % [digits.left(3), digits.substr(3)]


func _refresh() -> void:
	_display.text = pretty(number) if not number.is_empty() else "_ _ _ - _ _ _ _"


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed():
		return
	var key := event as InputEventKey
	if key == null:
		return
	var text := char(key.unicode) if key.unicode > 0 else ""
	if text.is_valid_int():
		press(text)
	elif key.keycode == KEY_BACKSPACE:
		backspace()
	elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		call_number()
	elif key.keycode == KEY_ESCAPE:
		close()
	else:
		return
	get_viewport().set_input_as_handled()
