class_name SettingsPanel
extends Control
## Réglages du joueur (J9), ouverts depuis l'écran titre ou la pause : un
## bouton par réglage (« Nom : valeur », toucher = valeur suivante), enregistrés
## aussitôt. Graphismes, commandes, son, contenu.

signal closed

var _items: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(TouchControls.BLOCKER_GROUP)
	visible = false
	add_child(UiStyle.dim(0.35))
	var panel := UiStyle.panel()
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UiStyle.neon_title("RÉGLAGES", 40))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	_add(grid, func() -> String: return "Qualité : %s" % Settings.QUALITY_LABELS[Settings.quality],
		Settings.next_quality)
	_add(grid, func() -> String: return "Rétro : %s" % Settings.RETRO_LABELS[Settings.retro],
		func() -> void: Settings.retro = (Settings.retro + 1) % Settings.RETRO_LABELS.size())
	_add(grid, _resolution_label,
		func() -> void: Settings.render_scale = Settings.next_in(Settings.RENDER_SCALES, Settings.render_scale))
	_add(grid, func() -> String: return "Ombres : %s" % _on_off(Settings.shadows),
		func() -> void: Settings.shadows = not Settings.shadows)
	_add(grid, func() -> String: return "Anti-aliasing : %s" % Settings.MSAA_LABELS[Settings.msaa],
		func() -> void: Settings.msaa = (Settings.msaa + 1) % Settings.MSAA_LABELS.size())
	_add(grid, func() -> String: return "Lueurs et couleurs : %s" % _on_off(Settings.glow),
		func() -> void: Settings.glow = not Settings.glow)
	_add(grid, func() -> String: return "Images/s max : %d" % Settings.max_fps,
		func() -> void: Settings.max_fps = Settings.next_in(Settings.FPS_CAPS, Settings.max_fps))
	_add(grid, func() -> String: return "Caméra : %.1f" % Settings.camera_sensitivity,
		func() -> void: Settings.camera_sensitivity = Settings.next_in([0.5, 0.75, 1.0, 1.5, 2.0], Settings.camera_sensitivity))
	_add(grid, func() -> String: return "Conduite : %s" % Settings.DRIVE_SCHEMES[Settings.drive_scheme],
		func() -> void: Settings.drive_scheme = (Settings.drive_scheme + 1) % Settings.DRIVE_SCHEMES.size())
	_add(grid, func() -> String: return "Aide à la conduite : %s" % _on_off(Settings.drive_assist),
		func() -> void: Settings.drive_assist = not Settings.drive_assist)
	_add(grid, func() -> String: return "Inclinaison inversée : %s" % _on_off(Settings.tilt_invert),
		func() -> void: Settings.tilt_invert = not Settings.tilt_invert)
	_add(grid, func() -> String: return "Vol : %s" % Settings.FLY_SCHEMES[Settings.fly_scheme],
		func() -> void: Settings.fly_scheme = (Settings.fly_scheme + 1) % Settings.FLY_SCHEMES.size())
	_add(grid, func() -> String: return "Volume : %s" % Settings.volume_label(Settings.master_volume),
		func() -> void: Settings.master_volume = Settings.next_in(Settings.VOLUME_STEPS, Settings.master_volume))
	_add(grid, func() -> String: return "Musique : %s" % Settings.volume_label(Settings.music_volume),
		func() -> void: Settings.music_volume = Settings.next_in(Settings.VOLUME_STEPS, Settings.music_volume))
	_add(grid, func() -> String: return "Ambiance : %s" % Settings.volume_label(Settings.ambience_volume),
		func() -> void: Settings.ambience_volume = Settings.next_in(Settings.VOLUME_STEPS, Settings.ambience_volume))
	_add(grid, func() -> String: return "Véhicules : %s" % Settings.volume_label(Settings.vehicle_volume),
		func() -> void: Settings.vehicle_volume = Settings.next_in(Settings.VOLUME_STEPS, Settings.vehicle_volume))
	_add(grid, func() -> String: return "Sang : %s" % _on_off(Settings.blood),
		func() -> void: Settings.blood = not Settings.blood)
	_add(grid, func() -> String: return "Astuces : %s" % _on_off(Settings.tips),
		func() -> void: Settings.tips = not Settings.tips)
	_add(grid, func() -> String: return "Statistiques : %s" % _on_off(Settings.show_stats),
		func() -> void: Settings.show_stats = not Settings.show_stats)
	_add(grid, func() -> String: return "Outils de test : %s" % _on_off(Settings.debug_tools),
		func() -> void: Settings.debug_tools = not Settings.debug_tools)
	var back := UiStyle.button("Retour", UiStyle.GO_COLOR)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	box.add_child(back)


## Libellé de la résolution : en rétro, c'est le nombre de lignes qui compte.
static func _resolution_label() -> String:
	if Settings.retro != Settings.Retro.OFF:
		return "Résolution 3D : %d lignes" % RetroRenderer.HEIGHTS[Settings.retro]
	return "Résolution 3D : %d %%" % roundi(Settings.render_scale * 100.0)


func open() -> void:
	refresh()
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	for item in _items:
		(item["button"] as Button).text = (item["label"] as Callable).call()


## Bouton du réglage n° `index` (tests).
func button(index: int) -> Button:
	return _items[index]["button"]


func _add(parent: Control, label_fn: Callable, action: Callable) -> void:
	var b := UiStyle.button(label_fn.call(), UiStyle.BUTTON_COLOR, 300.0)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(_on_pressed.bind(action))
	parent.add_child(b)
	_items.append({"button": b, "label": label_fn})


func _on_pressed(action: Callable) -> void:
	action.call()
	Settings.apply()
	Settings.save_settings()
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


static func _on_off(value: bool) -> String:
	return "oui" if value else "non"
