class_name WorkshopMenu
extends Control
## Le menu de l'atelier de Tío Fredo (jeu en pause) : réparer, repeindre,
## revendre la voiture, partir. Fredo commente chaque choix.

const PANEL_COLOR := Color(0.06, 0.07, 0.1, 0.95)
const QUIP_COLOR := Color(1.0, 0.8, 0.25)

var workshop: Workshop
var vehicle: Vehicle
var _title: Label
var _state: Label
var _repair: Button
var _repaint: Button
var _sell: Button
var _quip: Label
var _was_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(TouchControls.BLOCKER_GROUP)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", MissionHud._style(PANEL_COLOR, Workshop.BAY_COLOR, 14))
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(640, 0)
	panel.add_child(box)
	_title = _label(40, Color.WHITE)
	_title.text = "TALLER TÍO FREDO"
	box.add_child(_title)
	_state = _label(22, Color(0.85, 0.9, 1.0))
	box.add_child(_state)
	_repair = _button(Color(0.15, 0.45, 0.25))
	_repair.pressed.connect(_on_repair)
	box.add_child(_repair)
	_repaint = _button(Color(0.2, 0.35, 0.65))
	_repaint.pressed.connect(_on_repaint)
	box.add_child(_repaint)
	_sell = _button(Color(0.55, 0.35, 0.1))
	_sell.pressed.connect(_on_sell)
	box.add_child(_sell)
	_quip = _label(21, QUIP_COLOR)
	_quip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quip.custom_minimum_size = Vector2(600, 30)
	box.add_child(_quip)
	var leave := _button(Color(0.3, 0.3, 0.36))
	leave.text = "Partir"
	leave.pressed.connect(close)
	box.add_child(leave)
	EventBus.workshop_opened.connect(_on_opened)


func _on_opened(shop: Node3D, v: Node3D) -> void:
	open(shop as Workshop, v as Vehicle)


func open(shop: Workshop, v: Vehicle) -> void:
	workshop = shop
	vehicle = v
	_quip.text = "« Qu'est-ce que je fais pour toi, petite ? »"
	_refresh()
	if not visible:
		_was_paused = get_tree().paused
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = _was_paused


func is_open() -> bool:
	return visible


func _refresh() -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	_state.text = "%s · état %d %%" % [vehicle.data.display_name, roundi(vehicle.health * 100.0)]
	var repair := Workshop.repair_price(vehicle)
	_repair.text = "Réparer — %d $" % repair if repair > 0 else "Réparer — elle est comme neuve"
	_repair.disabled = repair <= 0 or not GameState.can_afford(repair)
	var paint := Workshop.repaint_price(vehicle)
	_repaint.text = "Repeindre — %s%s" % ["%d $" % paint if paint > 0 else "offert", " (les flics perdent ta trace)" if GameState.wanted.stars > 0 else ""]
	_repaint.disabled = not GameState.can_afford(paint)
	_sell.text = "Revendre à Fredo — +%d $" % Workshop.sale_price(vehicle)


func _on_repair() -> void:
	if workshop.repair(vehicle):
		_quip.text = "« Un coup de clé, un coup de marteau, et le chewing-gum tient le reste. »"
	_refresh()


func _on_repaint() -> void:
	var refusal := Workshop.repaint_refusal(vehicle)
	if not refusal.is_empty():
		_quip.text = "« %s »" % refusal
		return
	var said := workshop.repaint(vehicle)
	if not said.is_empty():
		_quip.text = "« %s »" % said
	_refresh()


func _on_sell() -> void:
	var refusal := Workshop.sale_refusal(vehicle)
	if not refusal.is_empty():
		_quip.text = "« %s »" % refusal
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var name := vehicle.data.display_name
	var price := workshop.sell(vehicle, player)
	close()
	if price > 0:
		EventBus.toast_requested.emit("Fredo rachète la %s : +%d $. « Elle n'a jamais existé. »" % [name, price])


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	var settings := LabelSettings.new()
	settings.font_size = size
	settings.font_color = color
	settings.outline_size = 6
	settings.outline_color = Color(0, 0, 0, 0.9)
	label.label_settings = settings
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _button(color: Color) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(600, 60)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.15) if state == "hover" else (color.darkened(0.3) if state == "pressed" else color)
		if state == "disabled":
			sb.bg_color = color.darkened(0.55)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(10)
		button.add_theme_stylebox_override(state, sb)
	return button
