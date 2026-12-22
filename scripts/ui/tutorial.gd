class_name Tutorial
extends Control
## Bulles d'astuces (J9) : la première fois qu'on fait quelque chose (bouger,
## voler une voiture, conduire, être recherchée, se battre, se faire mal...),
## une bulle explique en deux phrases, à gauche sous le radar. Une à la fois
## (les autres attendent), SHOW_TIME s ou jusqu'à ce qu'on la touche. Chaque
## astuce une seule fois par partie (`GameState.flags["astuce_<id>"]`, effacé
## par une nouvelle partie). Réglage « Astuces » (`Settings.tips`).

const SHOW_TIME := 8.0
const FADE := 0.4
## Les astuces : id → [titre, texte tactile, texte clavier].
const TIPS := {
	&"bouger": ["Bienvenue à Puerto Ghetto",
		"Joystick à gauche pour marcher, glisse à droite de l'écran pour tourner la caméra. « Sprint » pour courir.",
		"ZQSD pour marcher, la souris pour la caméra, Maj pour courir."],
	&"mission": ["Du travail",
		"Un « ! » sur le radar : quelqu'un a une mission pour toi. Approche et « Parler ».",
		"Un « ! » sur le radar : quelqu'un a une mission pour toi. Approche et E pour parler."],
	&"voler": ["Une voiture qui te plaît ?",
		"« Action » près d'une voiture pour la prendre. Le propriétaire n'aime pas : les témoins appellent la police.",
		"E près d'une voiture pour la prendre. Le propriétaire n'aime pas : les témoins appellent la police."],
	&"conduire": ["Au volant",
		"Gaz et frein à droite, direction au joystick, et le volant se dose. Frein à main en virage, puis gaz : elle dérape tant que tu braques.",
		"Z et S pour accélérer et freiner, Q et D pour tourner. Espace en virage, puis gaz : elle dérape tant que tu braques."],
	&"etoiles": ["La police te cherche",
		"Chaque étoile, plus de policiers. Sors du cercle rouge du radar et ne te fais pas voir : les étoiles s'en vont.",
		"Chaque étoile, plus de policiers. Sors du cercle rouge du radar et ne te fais pas voir : les étoiles s'en vont."],
	&"arme": ["Armée",
		"« Tirer » vise tout seul la cible la plus proche devant toi. Touche une autre cible pour changer, et l'arme (sous l'argent) pour en changer.",
		"Clic gauche pour tirer (visée automatique), Tab pour changer de cible, la molette pour changer d'arme."],
	&"blessee": ["Aïe",
		"La vie remonte en mangeant (stands, supérettes) ou en dormant à la planque.",
		"La vie remonte en mangeant (stands, supérettes) ou en dormant à la planque."],
	&"carte": ["La carte",
		"Touche le radar pour la carte de l'île ; touche un endroit pour y mettre le GPS.",
		"M pour la carte de l'île ; clique un endroit pour y mettre le GPS."],
	&"nuit": ["La nuit tombe",
		"À la planque (laverie de Chucho), « Dormir » fait passer la nuit, soigne et sauvegarde.",
		"À la planque (laverie de Chucho), « Dormir » fait passer la nuit, soigne et sauvegarde."],
	&"argent": ["Des sous",
		"Les boutiques vendent à manger et des armes ; l'atelier de Tío Fredo répare et repeint. Le menu « II » met en pause.",
		"Les boutiques vendent à manger et des armes ; l'atelier de Tío Fredo répare et repeint. Échap met en pause."],
	&"garage": ["Le garage de la planque",
		"Arrête une voiture sur l'anneau orange et « Action » : elle est rangée sur une place marquée, sauvegardée, réparée le lendemain. Pour la reprendre, monte et roule.",
		"Arrête une voiture sur l'anneau orange et E : elle est rangée sur une place marquée, sauvegardée, réparée le lendemain. Pour la reprendre, monte et roule."],
	&"rate": ["Ce n'est pas fini",
		"Hôpital ou commissariat : on y laisse un peu d'argent, et les armes au commissariat. Une mission ratée se retente.",
		"Hôpital ou commissariat : on y laisse un peu d'argent, et les armes au commissariat. Une mission ratée se retente."],
}

var shown: Array[StringName] = []
var current: StringName = &""
var _queue: Array[StringName] = []
var _left := 0.0
var _panel: PanelContainer
var _title: Label
var _text: Label


static func flag(id: StringName) -> String:
	return "astuce_%s" % id


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.position = Vector2(16, 272)
	_panel.custom_minimum_size = Vector2(470, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.05, 0.1, 0.88)
	style.set_corner_radius_all(12)
	style.border_width_left = 5
	style.border_color = UiStyle.NEON_CYAN
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.gui_input.connect(_on_panel_input)
	_panel.visible = false
	_panel.add_to_group(TouchControls.BLOCKER_GROUP)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_title = UiStyle.label("", 22, UiStyle.NEON_CYAN, 4)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_title)
	_text = UiStyle.label("", 19, Color(1.0, 0.95, 0.85), 4)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(440, 0)
	box.add_child(_text)
	_connect()


func _connect() -> void:
	EventBus.island_ready.connect(_on_island_ready)
	EventBus.interaction_hint_changed.connect(_on_hint)
	EventBus.vehicle_entered.connect(_on_vehicle_entered)
	GameState.wanted.stars_changed.connect(_on_stars)
	GameState.arsenal.changed.connect(_on_arsenal)
	GameState.health_changed.connect(_on_health)
	GameState.money_changed.connect(_on_money)
	EventBus.player_died.connect(_on_died)
	EventBus.player_arrested.connect(_on_arrested)
	EventBus.mission_passed.connect(_on_mission_passed)
	EventBus.tip_requested.connect(offer)


func _on_island_ready(_map: RefCounted) -> void:
	offer(&"bouger")


func _on_vehicle_entered(_vehicle: Node3D) -> void:
	offer(&"conduire")


func _on_stars(stars: int, _previous: int) -> void:
	if stars > 0:
		offer(&"etoiles")


func _on_health(value: float, delta: float) -> void:
	if delta < 0.0 and value < GameState.MAX_HEALTH * 0.5:
		offer(&"blessee")


func _on_money(amount: int) -> void:
	if amount >= 300:
		offer(&"argent")


func _on_died(_cause: String) -> void:
	offer(&"rate")


func _on_arrested() -> void:
	offer(&"rate")


func _on_mission_passed(_data: Resource, _reward: int) -> void:
	offer(&"carte")


func _on_hint(text: String) -> void:
	if text.begins_with("Voler") or text.begins_with("Braquer"):
		offer(&"voler")
	elif text.begins_with("Parler à"):
		offer(&"mission")


func _on_arsenal() -> void:
	if GameState.arsenal.owned.size() > 1:
		offer(&"arme")


## Propose l'astuce `id` (rien si déjà vue, désactivée ou inconnue).
func offer(id: StringName) -> void:
	if not Settings.tips or not TIPS.has(id) or GameState.flags.get(flag(id), false):
		return
	if id == current or id in _queue:
		return
	_queue.append(id)
	if current == &"":
		_next()


func _next() -> void:
	current = &""
	_panel.visible = false
	while not _queue.is_empty():
		var id: StringName = _queue.pop_front()
		if GameState.flags.get(flag(id), false):
			continue
		var tip: Array = TIPS[id]
		_title.text = tip[0]
		_text.text = tip[1] if InputRouter.uses_touch() else tip[2]
		GameState.flags[flag(id)] = true
		shown.append(id)
		current = id
		_left = SHOW_TIME
		_panel.visible = true
		_panel.modulate.a = 0.0
		return


func _process(delta: float) -> void:
	# Le HUD caché (écran titre) : la bulle attend.
	if not is_visible_in_tree():
		return
	# La nuit tombe (une fois).
	if DayNight.night > 0.6 and Settings.tips and not GameState.flags.get(flag(&"nuit"), false) \
			and current != &"nuit" and not (&"nuit" in _queue):
		offer(&"nuit")
	if current == &"":
		return
	_left -= delta
	_panel.modulate.a = clampf(minf(SHOW_TIME - _left, _left) / FADE, 0.0, 1.0)
	if _left <= 0.0:
		_next()


## Ferme la bulle (on l'a touchée).
func dismiss() -> void:
	if current != &"":
		_left = minf(_left, FADE)


func _on_panel_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		dismiss()
		accept_event()
