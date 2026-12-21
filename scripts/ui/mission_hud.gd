class_name MissionHud
extends Control
## L'interface des missions : consigne en haut, répliques en bas (toucher
## pour passer), panneau de proposition (Accepter / Plus tard), bandeaux
## « MISSION RÉUSSIE » et « MISSION RATÉE » avec Réessayer / Abandonner.
## Les panneaux mettent le jeu en pause. Les répliques laissent passer les
## touchers (les commandes tactiles sont dessous) : elles défilent seules.

const PANEL_COLOR := Color(0.08, 0.04, 0.12, 0.94)
const GOLD := Color(1.0, 0.82, 0.2)
const FAIL_RED := Color(1.0, 0.25, 0.3)

var _objective: Label
var _dialogue: PanelContainer
var _speaker: Label
var _line: Label
var _banner: Label
var _banner_line: Label
var _banner_tween: Tween
var _offer: Control
var _offer_title: Label
var _offer_giver: Label
var _offer_pitch: Label
var _offer_reward: Label
var _offered: MissionData
var _fail: Control
var _fail_reason: Label
var _was_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_objective = _label(26, Color(1.0, 0.95, 0.75))
	_objective.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_objective.offset_left = -520
	_objective.offset_right = 520
	_objective.offset_top = 158
	_objective.offset_bottom = 200
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_objective)

	_dialogue = PanelContainer.new()
	_dialogue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialogue.offset_left = -400
	_dialogue.offset_right = 400
	_dialogue.offset_top = -300
	_dialogue.offset_bottom = -190
	_dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue.add_theme_stylebox_override("panel", _style(Color(0.03, 0.02, 0.05, 0.72), Color(0, 0, 0, 0), 10))
	_dialogue.visible = false
	add_child(_dialogue)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue.add_child(lines)
	_speaker = _label(20, GOLD)
	_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lines.add_child(_speaker)
	_line = _label(23, Color(1, 1, 1))
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(760, 0)
	lines.add_child(_line)

	_banner = _label(64, GOLD)
	_banner.label_settings.outline_size = 16
	_banner.label_settings.outline_color = Color(0.15, 0.02, 0.1)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.offset_left = -600
	_banner.offset_right = 600
	_banner.offset_top = -150
	_banner.offset_bottom = -70
	_banner.modulate.a = 0.0
	add_child(_banner)
	_banner_line = _label(30, Color(1, 0.95, 0.85))
	_banner_line.set_anchors_preset(Control.PRESET_CENTER)
	_banner_line.offset_left = -600
	_banner_line.offset_right = 600
	_banner_line.offset_top = -66
	_banner_line.offset_bottom = -20
	_banner_line.modulate.a = 0.0
	add_child(_banner_line)

	_build_offer()
	_build_fail()

	EventBus.mission_offered.connect(_on_offered)
	EventBus.mission_started.connect(_on_started)
	EventBus.mission_objective.connect(_on_objective)
	EventBus.dialogue_line.connect(_on_dialogue_line)
	EventBus.mission_passed.connect(_on_passed)
	EventBus.mission_failed.connect(_on_failed)
	EventBus.mission_ended.connect(_on_ended)


func _build_offer() -> void:
	_offer = _modal()
	var box := _modal_box(_offer, Color(1.0, 0.8, 0.25))
	_offer_giver = _label(22, Color(0.85, 0.85, 0.9))
	box.add_child(_offer_giver)
	_offer_title = _label(44, Color.WHITE)
	_offer_title.label_settings.outline_size = 12
	box.add_child(_offer_title)
	_offer_pitch = _label(23, Color(1.0, 0.92, 0.8))
	_offer_pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_offer_pitch.custom_minimum_size = Vector2(620, 0)
	box.add_child(_offer_pitch)
	_offer_reward = _label(26, Color(0.4, 1.0, 0.5))
	box.add_child(_offer_reward)
	var accept := _button("Accepter", Color(0.15, 0.55, 0.3))
	accept.pressed.connect(_on_accept)
	box.add_child(accept)
	var later := _button("Plus tard", Color(0.3, 0.3, 0.36))
	later.pressed.connect(_on_decline)
	box.add_child(later)


func _build_fail() -> void:
	_fail = _modal()
	var box := _modal_box(_fail, FAIL_RED)
	var title := _label(52, FAIL_RED)
	title.text = "MISSION RATÉE"
	title.label_settings.outline_size = 14
	box.add_child(title)
	_fail_reason = _label(24, Color(1.0, 0.92, 0.85))
	_fail_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fail_reason.custom_minimum_size = Vector2(620, 0)
	box.add_child(_fail_reason)
	var retry := _button("Réessayer", Color(0.15, 0.55, 0.3))
	retry.pressed.connect(_on_retry)
	box.add_child(retry)
	var quit := _button("Abandonner", Color(0.45, 0.15, 0.18))
	quit.pressed.connect(_on_abandon)
	box.add_child(quit)


func is_open() -> bool:
	return _offer.visible or _fail.visible


func _open(panel: Control) -> void:
	if not is_open():
		_was_paused = get_tree().paused
	panel.visible = true
	get_tree().paused = true


func _close(panel: Control) -> void:
	panel.visible = false
	if not is_open():
		get_tree().paused = _was_paused


func _missions() -> Missions:
	return Missions.current


func _on_offered(data: Resource, giver: Node3D) -> void:
	_offered = data as MissionData
	var g := giver as MissionGiver
	_offer_giver.text = "%s · %s" % [g.display_name if g else "", "Histoire, acte %d" % _offered.act if _offered.act > 0 else "Mission annexe"]
	if _offered.job == PayphoneCalls.JOB:
		_offer_giver.text = "Une voix au téléphone · Défi de la cabine"
	_offer_title.text = _offered.title
	_offer_pitch.text = "« %s »" % _offered.pitch
	_offer_reward.text = "Récompense : %d $" % (_offered.promised if _offered.promised > 0 else _offered.reward)
	_open(_offer)


func _on_accept() -> void:
	_close(_offer)
	var m := _missions()
	if m and _offered:
		m.accept(_offered)


func _on_decline() -> void:
	_close(_offer)
	var m := _missions()
	if m:
		m.decline(_offered)


func _on_failed(reason: String) -> void:
	_fail_reason.text = reason
	_open(_fail)


func _on_retry() -> void:
	_close(_fail)
	var m := _missions()
	if m:
		m.retry()


func _on_abandon() -> void:
	_close(_fail)
	var m := _missions()
	if m:
		m.abandon()


func _on_started(data: Resource) -> void:
	if not (data as MissionData).start_banner:
		return
	_show_banner((data as MissionData).title.to_upper(), "", Color(1.0, 0.55, 0.85), 2.2)


func _on_objective(text: String) -> void:
	_objective.text = text


func _on_dialogue_line(who: String, color: Color, text: String) -> void:
	_dialogue.visible = not text.is_empty()
	_speaker.visible = not who.is_empty()
	_speaker.text = who
	_speaker.label_settings.font_color = color
	_line.text = text


func _on_passed(data: Resource, reward: int) -> void:
	var mission := data as MissionData
	var title := mission.title.to_upper() if mission and mission.job != &"" else "MISSION RÉUSSIE"
	_show_banner(title, "+%d $ · partie sauvegardée" % reward if reward > 0 else "Partie sauvegardée", GOLD, 3.5)


func _on_ended() -> void:
	_objective.text = ""
	_dialogue.visible = false
	# Mission arrêtée autrement que par ses boutons : plus rien à réessayer, la
	# partie reprend (sans ça, le jeu restait en pause derrière le panneau).
	if _fail.visible:
		_close(_fail)


func _show_banner(title: String, line: String, color: Color, hold: float) -> void:
	_banner.text = title
	_banner.label_settings.font_color = color
	_banner_line.text = line
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 1.0
	_banner_line.modulate.a = 1.0
	_banner_tween = create_tween().set_parallel()
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6).set_delay(hold)
	_banner_tween.tween_property(_banner_line, "modulate:a", 0.0, 0.6).set_delay(hold)


func _modal() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_to_group(TouchControls.BLOCKER_GROUP)
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	return root


func _modal_box(root: Control, border: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", _style(PANEL_COLOR, border, 14))
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(660, 0)
	panel.add_child(box)
	return box


static func _style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.set_border_width_all(3 if border.a > 0.0 else 0)
	style.border_color = border
	style.set_content_margin_all(18)
	return style


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	var settings := LabelSettings.new()
	settings.font_size = size
	settings.font_color = color
	settings.outline_size = 6
	settings.outline_color = Color(0, 0, 0, 0.9)
	label.label_settings = settings
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(620, 62)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 24)
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.15) if state == "hover" else (color.darkened(0.3) if state == "pressed" else color)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(10)
		button.add_theme_stylebox_override(state, sb)
	return button
