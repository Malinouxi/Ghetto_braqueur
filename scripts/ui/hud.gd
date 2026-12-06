extends CanvasLayer
## Interface en jeu : commandes tactiles, aide clavier sur PC, invite
## d'action (« Voler : … ») et compteur de vitesse digital façon années 80.

const SPEEDO_COLOR := Color(1.0, 0.45, 0.15)
const PROMPT_COLOR := Color(1, 1, 1)

var _vehicle: Vehicle
var _speedo: Label
var _prompt: Label

@onready var _help: Label = $Help


func _ready() -> void:
	_speedo = _make_label(44, SPEEDO_COLOR)
	_speedo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speedo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speedo.offset_left = -160
	_speedo.offset_right = 160
	_speedo.offset_top = -80
	_speedo.offset_bottom = -16
	_speedo.visible = false
	add_child(_speedo)

	_prompt = _make_label(24, PROMPT_COLOR)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.offset_top = -140
	_prompt.offset_bottom = -100
	add_child(_prompt)

	EventBus.settings_changed.connect(_refresh)
	EventBus.interaction_hint_changed.connect(_on_hint)
	EventBus.vehicle_entered.connect(_on_vehicle_entered)
	EventBus.vehicle_exited.connect(_on_vehicle_exited)
	_refresh()


func _process(_delta: float) -> void:
	if _vehicle:
		var reverse := _vehicle.speed < -0.5
		_speedo.text = "%03d km/h  %s" % [roundi(_vehicle.get_speed_kmh()), "R" if reverse else str(_vehicle.gear)]


func _refresh() -> void:
	_help.visible = not InputRouter.uses_touch()


func _on_hint(text: String) -> void:
	if text.is_empty():
		_prompt.text = ""
	elif InputRouter.uses_touch():
		_prompt.text = text
	else:
		_prompt.text = "E · " + text


func _on_vehicle_entered(vehicle: Node3D) -> void:
	_vehicle = vehicle as Vehicle
	_speedo.visible = true
	_prompt.text = ""
	if not InputRouter.uses_touch():
		_help.text = "Z/S : gaz/frein · Q/D : tourner · Espace : frein à main · E : sortir · F1 : debug"


func _on_vehicle_exited(_vehicle_node: Node3D) -> void:
	_vehicle = null
	_speedo.visible = false
	_help.text = "Clic : caméra · ZQSD : bouger · Espace : saut · Maj : sprint · E : voler un véhicule · F1 : debug"


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	var settings := LabelSettings.new()
	settings.font_size = font_size
	settings.font_color = color
	settings.outline_size = 6
	settings.outline_color = Color(0, 0, 0, 0.85)
	label.label_settings = settings
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
