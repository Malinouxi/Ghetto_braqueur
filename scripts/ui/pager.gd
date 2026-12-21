class_name Pager
extends Control
## Le bipeur de Marisol (Les Affaires 2/6) : quand `EventBus.pager_message`
## arrive, un petit écran vert à cristaux liquides descend en haut de l'écran
## (« BIP BIP · 555-0199 » puis le message), deux salves de bips, et il
## remonte au bout de `SHOW_TIME` secondes. Réutilisé pour les cabines.

const SHOW_TIME := 7.0
const LCD := Color(0.58, 0.68, 0.45)
const INK := Color(0.08, 0.12, 0.06)
const CASE := Color(0.12, 0.12, 0.14)
const WIDTH := 600.0
const TOP := 212.0

var _panel: PanelContainer
var _number: Label
var _text: Label
var _tween: Tween
## Dernier message affiché (tests).
var last_text := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_left = -WIDTH * 0.5
	_panel.offset_right = WIDTH * 0.5
	_panel.offset_top = TOP
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = LCD
	style.border_color = CASE
	style.set_border_width_all(8)
	style.border_width_left = 16
	style.set_corner_radius_all(10)
	style.content_margin_left = 18
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	_panel.add_child(box)
	_number = _label(20)
	box.add_child(_number)
	_text = _label(26)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(WIDTH - 50.0, 0)
	box.add_child(_text)
	_panel.modulate.a = 0.0
	_panel.visible = false
	EventBus.pager_message.connect(_on_message)


func _label(font_size: int) -> Label:
	var label := Label.new()
	var settings := LabelSettings.new()
	settings.font = UiStyle.retro_font()
	settings.font_size = font_size
	settings.font_color = INK
	label.label_settings = settings
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _on_message(number: String, text: String) -> void:
	last_text = text
	_number.text = "BIP BIP · %s" % number
	_text.text = text.to_upper()
	SoundKit.ui(&"bipeur", -4.0)
	if _tween:
		_tween.kill()
	_panel.visible = true
	_panel.modulate.a = 1.0
	_panel.position.y = TOP - 40.0
	_tween = create_tween()
	_tween.tween_property(_panel, "position:y", TOP, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Le texte clignote deux fois, comme un vrai écran qui reçoit.
	for k in 2:
		_tween.tween_property(_text, "modulate:a", 0.15, 0.12)
		_tween.tween_property(_text, "modulate:a", 1.0, 0.12)
	_tween.tween_interval(SHOW_TIME)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.4)
	_tween.tween_callback(func() -> void: _panel.visible = false)
