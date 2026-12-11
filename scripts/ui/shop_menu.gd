class_name ShopMenu
extends Control
## Menu d'achat d'une boutique, façon années 80 : enseigne en néon, articles en
## gros boutons tactiles (prix, effet), petite phrase après chaque achat.
## Chez le marchand d'armes, une arme déjà achetée devient « Munitions ».
## Le jeu est en pause tant qu'il est ouvert. Clavier : 1 à 9 pour acheter,
## Échap ou E pour partir.

const PANEL_COLOR := Color(0.07, 0.05, 0.1, 0.94)
const MONEY_COLOR := Color(0.45, 1.0, 0.45)
const QUIP_COLOR := Color(1.0, 0.9, 0.55)
const POOR_COLOR := Color(1.0, 0.45, 0.45)
## Au-delà de ce nombre d'articles, deux colonnes.
const GRID_FROM := 5

var site: ShopSite
## Vrai si l'héroïne a acheté de quoi manger (elle mange en sortant).
var ate := false

var _title: Label
var _subtitle: Label
var _money: Label
var _quip: Label
var _list: GridContainer
var _buttons: Array[Button] = []
## Index (dans les articles de la boutique) de chaque bouton affiché.
var _shown: Array[int] = []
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
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(14)
	style.set_border_width_all(3)
	style.border_color = Color(1.0, 0.35, 0.75)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(640, 0)
	panel.add_child(box)

	_title = _label(46, Color.WHITE)
	_title.label_settings.outline_size = 12
	box.add_child(_title)
	_subtitle = _label(19, Color(0.85, 0.85, 0.9))
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subtitle)
	_money = _label(30, MONEY_COLOR)
	box.add_child(_money)
	_list = GridContainer.new()
	_list.add_theme_constant_override("h_separation", 8)
	_list.add_theme_constant_override("v_separation", 8)
	box.add_child(_list)
	_quip = _label(21, QUIP_COLOR)
	_quip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quip.custom_minimum_size = Vector2(600, 30)
	box.add_child(_quip)
	var leave := _button("Partir", Color(0.3, 0.3, 0.36))
	leave.pressed.connect(close)
	box.add_child(leave)

	GameState.money_changed.connect(_on_money_changed)


func _on_money_changed(_amount: int) -> void:
	_refresh()


func open(shop_site: ShopSite) -> void:
	site = shop_site
	ate = false
	var data := site.data
	_title.text = data.sign_text
	_title.label_settings.font_color = data.sign_color
	_title.label_settings.outline_color = data.sign_color.darkened(0.7)
	_subtitle.text = data.greeting
	_quip.text = ""
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	_shown = shown_items(data)
	# Beaucoup d'articles (Paco et ses armes lourdes) : deux colonnes.
	var wide := _shown.size() > GRID_FROM
	_list.columns = 2 if wide else 1
	for n in _shown.size():
		var item := data.items[_shown[n]]
		var button := _button(_item_text(n, item), data.color.darkened(0.35))
		if wide:
			button.custom_minimum_size = Vector2(470, 56)
			button.add_theme_font_size_override("font_size", 17)
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_buy.bind(_shown[n]))
		_list.add_child(button)
		_buttons.append(button)
	_refresh()
	_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = _was_paused
	EventBus.shop_closed.emit(ate)
	site = null


func is_open() -> bool:
	return visible


func _buy(index: int) -> void:
	if site == null:
		return
	var item := site.data.items[index]
	var owned := item.weapon != &"" and GameState.arsenal.has(item.weapon)
	if GameState.buy(item):
		ate = ate or item.heal > 0.0 or item.energy_s > 0.0
		if owned:
			_quip.text = "Munitions rangées. « Vise bien, chica. »"
			_quip.label_settings.font_color = QUIP_COLOR
			_play_kaching()
			_refresh()
			return
		_quip.text = item.quip
		_quip.label_settings.font_color = QUIP_COLOR
		_play_kaching()
	elif item.weapon != &"":
		_quip.text = "« Pas d'argent, pas de flingue. Paco ne fait pas crédit. »"
		_quip.label_settings.font_color = POOR_COLOR
	else:
		_quip.text = "« Pas d'argent, pas de %s. On n'est pas à Cuba ici. »" % item.display_name.to_lower()
		_quip.label_settings.font_color = POOR_COLOR
	_refresh()


func _play_kaching() -> void:
	var sound := get_node_or_null(^"Kaching") as AudioStreamPlayer
	if sound == null:
		sound = AudioStreamPlayer.new()
		sound.name = "Kaching"
		sound.stream = Pickups.cash_sound()
		sound.volume_db = -10.0
		add_child(sound)
	sound.play()


func _refresh() -> void:
	if site == null:
		return
	_money.text = "Tu as %d $ · vie %d / %d" % [GameState.money, roundi(GameState.health), roundi(GameState.MAX_HEALTH)]
	for i in _buttons.size():
		var item := site.data.items[_shown[i]]
		_buttons[i].text = _item_text(i, item)
		_buttons[i].modulate = Color.WHITE if GameState.can_afford(GameState.item_price(item)) else Color(1, 1, 1, 0.45)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		close()
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var n := key.keycode - KEY_1
		if n >= 0 and n < _buttons.size():
			get_viewport().set_input_as_handled()
			_buy(_shown[n])


## Articles en vente (index), dans l'ordre : ceux qui ne sont pas encore
## débloqués n'apparaissent pas.
static func shown_items(data: ShopData) -> Array[int]:
	var out: Array[int] = []
	for i in data.items.size():
		if data.items[i].is_unlocked():
			out.append(i)
	return out


## Texte du bouton d'un article (prix et effets).
static func item_text(i: int, item: ShopItem) -> String:
	var price := GameState.item_price(item)
	var weapon := WeaponCatalog.find(item.weapon) if item.weapon != &"" else null
	if weapon:
		if GameState.arsenal.has(item.weapon):
			return "%d.  Munitions : %s   —   %d $      (+%d %s)" % [i + 1, item.display_name, price, weapon.ammo_pack, weapon.ammo_word]
		return "%d.  %s   —   %d $      (%d %s)" % [i + 1, item.display_name, price, weapon.ammo_pack, weapon.ammo_word]
	var effects: PackedStringArray = []
	if item.heal > 0.0:
		effects.append("+%d vie" % roundi(item.heal))
	if item.energy_s > 0.0:
		effects.append("énergie %d s" % roundi(item.energy_s))
	return "%d.  %s   —   %d $      (%s)" % [i + 1, item.display_name, price, ", ".join(effects)]


func _item_text(i: int, item: ShopItem) -> String:
	return item_text(i, item)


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


func _button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(600, 62)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.15) if state == "hover" else (color.darkened(0.3) if state == "pressed" else color)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(10)
		button.add_theme_stylebox_override(state, sb)
	return button
