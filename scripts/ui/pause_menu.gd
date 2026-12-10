class_name PauseMenu
extends Control
## Menu pause (J9) : bouton « II » en haut à droite (Échap, Start ou le bouton
## Retour d'Android). Le jeu s'arrête ; Reprendre, Carte, Réglages, Écran titre,
## Quitter. Ne s'ouvre pas par-dessus un autre menu qui a déjà mis la pause
## (boutique, atelier, carte, mission ratée).

signal map_requested
signal title_requested

var button: Button
var settings: SettingsPanel
var _panel: Control
var _info: Label
var _map_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Le bouton Retour d'Android ouvre la pause au lieu de quitter le jeu.
	get_tree().quit_on_go_back = false

	button = UiStyle.button("II", UiStyle.BUTTON_COLOR, 64.0)
	button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -76
	button.offset_right = -12
	button.offset_top = 8
	button.offset_bottom = 56
	button.custom_minimum_size = Vector2(64, 48)
	button.add_theme_font_size_override("font_size", 24)
	button.add_to_group(TouchControls.BLOCKER_GROUP)
	button.pressed.connect(open)
	add_child(button)

	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_to_group(TouchControls.BLOCKER_GROUP)
	_panel.visible = false
	add_child(_panel)
	_panel.add_child(UiStyle.dim(0.5))
	var panel := UiStyle.panel()
	_panel.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UiStyle.neon_title("PAUSE", 48))
	_info = UiStyle.label("", 20, Color(1.0, 0.85, 0.55))
	box.add_child(_info)
	var resume := UiStyle.button("Reprendre", UiStyle.GO_COLOR)
	resume.pressed.connect(close)
	box.add_child(resume)
	_map_button = UiStyle.button("Carte")
	_map_button.pressed.connect(_on_map)
	box.add_child(_map_button)
	var tune := UiStyle.button("Réglages")
	tune.pressed.connect(_on_settings)
	box.add_child(tune)
	var title := UiStyle.button("Écran titre")
	title.pressed.connect(_on_title)
	box.add_child(title)
	var quit := UiStyle.button("Quitter le jeu", UiStyle.STOP_COLOR)
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)

	settings = SettingsPanel.new()
	settings.name = "Reglages"
	add_child(settings)
	settings.closed.connect(func() -> void: _panel.visible = true)


func is_open() -> bool:
	return _panel.visible or settings.visible


## Ouvre la pause (sauf si un autre menu a déjà arrêté le jeu).
func open() -> void:
	if is_open() or get_tree().paused:
		return
	_map_button.visible = map_requested.get_connections().size() > 0
	_info.text = _info_text()
	_panel.visible = true
	get_tree().paused = true
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not is_open():
		return
	_panel.visible = false
	settings.visible = false
	get_tree().paused = false


func _info_text() -> String:
	var parts := PackedStringArray(["Jour %d" % GameState.day, "%d $" % GameState.money])
	var world := IslandWorld.current
	if is_instance_valid(world) and world.is_ready:
		parts.insert(1, DayNight.format_hour(world.day_night.hour))
		if world.missions and world.missions.is_running():
			parts.append("mission : %s" % world.missions.run.data.title)
	return " · ".join(parts)


func _on_map() -> void:
	close()
	map_requested.emit()


func _on_settings() -> void:
	_panel.visible = false
	settings.open()


func _on_title() -> void:
	close()
	title_requested.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_toggle()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and not settings.visible:
		if is_open() or not get_tree().paused:
			get_viewport().set_input_as_handled()
			_toggle()


func _toggle() -> void:
	if settings.visible:
		settings.close()
	elif is_open():
		close()
	else:
		open()
