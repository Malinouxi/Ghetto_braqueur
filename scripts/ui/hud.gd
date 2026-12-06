extends CanvasLayer
## Interface en jeu : commandes tactiles, aide clavier sur PC, invite
## d'action (« Voler : … »), compteur de vitesse digital façon années 80,
## nom du quartier quand on y entre, messages brefs (« Plouf ! »),
## et sur l'île : radar en haut à gauche et carte plein écran (touche M).

const SPEEDO_COLOR := Color(1.0, 0.45, 0.15)
const PROMPT_COLOR := Color(1, 1, 1)
const ZONE_COLOR := Color(1.0, 0.45, 0.75)
const ZONE_OUTLINE := Color(0.12, 0.02, 0.18)
const ZONE_SHADOW := Color(0.15, 0.85, 0.95)
const BANNER_TIME := 3.0

var _vehicle: Vehicle
var _speedo: Label
var _prompt: Label
var _zone_label: Label
var _toast: Label
var _zone_tween: Tween
var _toast_tween: Tween
var _radar: Radar
var _map_screen: MapScreen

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

	_zone_label = _make_label(40, ZONE_COLOR)
	_zone_label.label_settings.outline_color = ZONE_OUTLINE
	_zone_label.label_settings.outline_size = 10
	_zone_label.label_settings.shadow_color = ZONE_SHADOW
	_zone_label.label_settings.shadow_size = 0
	_zone_label.label_settings.shadow_offset = Vector2(4, 4)
	_zone_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_label.offset_left = -400
	_zone_label.offset_right = 400
	_zone_label.offset_top = 70
	_zone_label.offset_bottom = 130
	_zone_label.modulate.a = 0.0
	add_child(_zone_label)

	_toast = _make_label(30, Color(1, 0.95, 0.8))
	_toast.set_anchors_preset(Control.PRESET_CENTER)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.offset_left = -500
	_toast.offset_right = 500
	_toast.offset_top = -120
	_toast.offset_bottom = -70
	_toast.modulate.a = 0.0
	add_child(_toast)

	EventBus.island_ready.connect(_on_island_ready)
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.toast_requested.connect(show_toast)
	EventBus.settings_changed.connect(_refresh)
	EventBus.interaction_hint_changed.connect(_on_hint)
	EventBus.vehicle_entered.connect(_on_vehicle_entered)
	EventBus.vehicle_exited.connect(_on_vehicle_exited)
	_refresh()


func _process(_delta: float) -> void:
	if _vehicle:
		var reverse := _vehicle.speed < -0.5
		_speedo.text = "%03d km/h  %s" % [roundi(_vehicle.get_speed_kmh()), "R" if reverse else str(_vehicle.gear)]


func _on_island_ready(_map: RefCounted) -> void:
	var world := IslandWorld.current
	if world == null:
		return
	_radar = Radar.new()
	_radar.name = "Radar"
	add_child(_radar)
	_radar.setup(world)
	_map_screen = MapScreen.new()
	_map_screen.name = "Carte"
	add_child(_map_screen)
	_map_screen.setup(world)
	_radar.opened.connect(_map_screen.open)
	# Les messages restent lisibles par-dessus la carte.
	move_child(_toast, -1)
	if "--map" in OS.get_cmdline_user_args():
		_map_screen.open()


func _unhandled_input(event: InputEvent) -> void:
	if _map_screen and event.is_action_pressed(&"map") and not _map_screen.visible:
		get_viewport().set_input_as_handled()
		_map_screen.open()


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


func _on_zone_changed(zone: Resource) -> void:
	var z := zone as ZoneData
	if z == null:
		return
	_zone_label.text = z.display_name
	_zone_tween = _fade(_zone_label, _zone_tween, BANNER_TIME)


func show_toast(text: String) -> void:
	_toast.text = text
	_toast_tween = _fade(_toast, _toast_tween, 3.0)


## Apparition, attente, puis disparition en fondu.
func _fade(label: Label, previous: Tween, hold: float) -> Tween:
	if previous:
		previous.kill()
	var tween := create_tween()
	# Continue pendant la pause (messages affichés sur la carte).
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(label, "modulate:a", 1.0, 0.25)
	tween.tween_interval(hold)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	return tween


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
