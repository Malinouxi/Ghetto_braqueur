class_name ShopMenu
extends Control
## Menu d'achat d'une boutique, façon années 80 : enseigne en néon, articles en
## gros boutons tactiles (prix, effet), petite phrase après chaque achat.
## Chez l'armurier, une arme déjà achetée devient « Munitions », et des onglets
## donnent accès aux modifications (WeaponMods) et aux gilets. Dans une boutique
## de vêtements (ou devant son armoire, `open_wardrobe`), on essaie : la caméra
## passe devant elle, le menu se range à droite.
## Le jeu est en pause tant qu'il est ouvert. Clavier : 1 à 9 pour acheter,
## Échap ou E pour partir.

const PANEL_COLOR := Color(0.07, 0.05, 0.1, 0.94)
const MONEY_COLOR := Color(0.45, 1.0, 0.45)
const QUIP_COLOR := Color(1.0, 0.9, 0.55)
const POOR_COLOR := Color(1.0, 0.45, 0.45)
## Au-delà de ce nombre d'articles, deux colonnes.
const GRID_FROM := 5
enum Page { ITEMS, MODS, ARMOR }
const PAGE_NAMES := ["Armes", "Modifier mes armes", "Gilets"]

var site: ShopSite
## Vrai si l'héroïne a acheté de quoi manger (elle mange en sortant).
var ate := false

var _title: Label
var _subtitle: Label
var _money: Label
var _quip: Label
var _list: GridContainer
var _tabs: HBoxContainer
var _panel: PanelContainer
var _dim: ColorRect
var _buttons: Array[Button] = []
## Ce que propose chaque bouton : {"text", "price", "ok" (achetable), "act"}.
var _entries: Array[Dictionary] = []
var _was_paused := false
var _page := Page.ITEMS
## Arme en cours de modification (onglet « Modifier »).
var _modded: StringName = &""
## Articles de tenues seulement (boutique de vêtements, armoire).
var _outfits: Array[StringName] = []
var _color := Color(0.35, 0.32, 0.3)
var _camera: Camera3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(TouchControls.BLOCKER_GROUP)
	visible = false

	var dim := ColorRect.new()
	_dim = dim
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var panel := PanelContainer.new()
	_panel = panel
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
	_tabs = HBoxContainer.new()
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("separation", 8)
	box.add_child(_tabs)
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
	var data := site.data
	_outfits.clear()
	if site.shop and site.shop.kind == ShopModel.CLOTHES:
		for item in data.items:
			if item.outfit != &"":
				_outfits.append(item.outfit)
		for id in Outfits.owned():
			if not _outfits.has(id):
				_outfits.append(id)
	_show(data.sign_text, data.sign_color, data.greeting, data.color)


## Son armoire (à la planque) : ses tenues, rien à vendre.
func open_wardrobe() -> void:
	site = null
	_outfits = Outfits.owned()
	_show("SON ARMOIRE", Color(1.0, 0.45, 0.75), "Tout ce que tu as payé. Et un ou deux trucs que tu n'as pas payés.", Color(0.5, 0.3, 0.42))


func _show(title: String, color: Color, greeting: String, buttons: Color) -> void:
	ate = false
	_title.text = title
	_title.label_settings.font_color = color
	_title.label_settings.outline_color = color.darkened(0.7)
	_subtitle.text = greeting
	_quip.text = ""
	_color = buttons
	_page = Page.ITEMS
	_modded = &""
	visible = true
	_refresh()
	_was_paused = get_tree().paused
	get_tree().paused = true
	var fitting := not _outfits.is_empty()
	_dim.color.a = 0.12 if fitting else 0.45
	_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT if fitting else Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if fitting else Control.GROW_DIRECTION_BOTH
	_panel.offset_right = -24.0 if fitting else 0.0
	_panel.offset_left = _panel.offset_right
	if fitting:
		_look_at_her()


## Caméra d'essayage : face à elle, en pied, décalée pour laisser le menu.
func _look_at_her() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not player.is_inside_tree():
		return
	var forward := player.facing()
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.001 else Vector3.FORWARD
	var eye := player.global_position + Vector3.UP * 1.35
	_camera = Camera3D.new()
	_camera.fov = 62.0
	_camera.near = 0.05
	get_tree().root.add_child(_camera)
	_camera.global_position = eye + forward * 2.5
	# Regard un peu à gauche d'elle vu de la caméra : elle est à gauche de l'écran.
	var side := forward.cross(Vector3.UP)
	_camera.look_at(player.global_position + Vector3.UP * 0.9 - side * 0.7)
	_camera.make_current()


func close() -> void:
	if not visible:
		return
	visible = false
	if _camera:
		_camera.queue_free()
		_camera = null
		var player := get_tree().get_first_node_in_group(&"player") as Player
		if player and player.camera_rig:
			player.camera_rig.camera.make_current()
	get_tree().paused = _was_paused
	EventBus.shop_closed.emit(ate)
	site = null
	_outfits.clear()


func is_open() -> bool:
	return visible


## Achète l'article `index` de la boutique.
func _buy(index: int) -> void:
	if site == null:
		return
	var item := site.data.items[index]
	var owned := item.weapon != &"" and GameState.arsenal.has(item.weapon)
	if GameState.buy(item):
		ate = ate or item.heal > 0.0 or item.energy_s > 0.0
		_answer("Munitions rangées. « Vise bien, chica. »" if owned else item.quip, true)
	elif item.armor > 0.0 and GameState.armor >= item.armor:
		_answer("« Tu en as déjà un sur le dos, et en meilleur état que toi. »", false)
	elif item.weapon != &"" or item.armor > 0.0:
		_answer("« Pas d'argent, pas de flingue. On ne fait pas crédit. »", false)
	else:
		_answer("« Pas d'argent, pas de %s. On n'est pas à Cuba ici. »" % item.display_name.to_lower(), false)


func _buy_mod(part: StringName) -> void:
	if GameState.arsenal.has_mod(_modded, part):
		_answer("« Il y en a déjà un dessus. Deux, ça fait vulgaire. »", false)
		return
	var said := WeaponMods.buy(_modded, part)
	_answer(said if not said.is_empty() else "« Pas d'argent, pas de bricolage. »", not said.is_empty())


func _try_on(id: StringName) -> void:
	var fresh := not Outfits.has(id)
	var said := Outfits.buy_and_wear(id)
	if said.is_empty():
		_answer("« Pas d'argent ? Ce qui te va le mieux, chérie, c'est la porte. »", false)
	else:
		_answer(said, true, fresh)


## La réponse du vendeur ; `good` : l'affaire est faite.
func _answer(text: String, good: bool, paid := true) -> void:
	_quip.text = text
	_quip.label_settings.font_color = QUIP_COLOR if good else POOR_COLOR
	if good and paid:
		_play_kaching()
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
	if not visible:
		return
	var money := "Tu as %d $ · vie %d / %d" % [GameState.money, roundi(GameState.health), roundi(GameState.MAX_HEALTH)]
	if GameState.armor > 0.0:
		money += " · gilet %d" % ceili(GameState.armor)
	if not _outfits.is_empty():
		money = "Tu as %d $" % GameState.money
		if GameState.wanted.is_wanted():
			money += " · recherchée : %s" % ("ils te voient !" if GameState.wanted.seen else "change-toi, vite")
	_money.text = money
	_build_tabs()
	_entries = _outfit_entries() if not _outfits.is_empty() else (_mod_entries() if _page == Page.MODS else _item_entries())
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	var wide := _entries.size() > GRID_FROM and _outfits.is_empty()
	_list.columns = 2 if wide else 1
	for n in _entries.size():
		var e := _entries[n]
		var button := _button(e["text"], _color.darkened(0.35 if _outfits.is_empty() else 0.6))
		button.custom_minimum_size = Vector2(470, 52) if wide else Vector2(520 if not _outfits.is_empty() else 600, 50 if _entries.size() > GRID_FROM else 62)
		if wide or not _outfits.is_empty():
			button.add_theme_font_size_override("font_size", 17 if wide else 19)
		if wide:
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.modulate = Color.WHITE if e["ok"] else Color(1, 1, 1, 0.45)
		button.pressed.connect(e["act"])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_child(button)
		_buttons.append(button)


func _is_armory() -> bool:
	return site != null and site.shop != null and site.shop.kind == ShopModel.ARMORY


func _build_tabs() -> void:
	_tabs.visible = _is_armory()
	if not _tabs.visible:
		return
	if _tabs.get_child_count() == 0:
		for p in PAGE_NAMES.size():
			var tab := _button(PAGE_NAMES[p], Color(0.4, 0.16, 0.3))
			tab.custom_minimum_size = Vector2(230, 50)
			tab.pressed.connect(_open_page.bind(p))
			_tabs.add_child(tab)
	for p in _tabs.get_child_count():
		(_tabs.get_child(p) as Button).modulate = Color.WHITE if p == _page else Color(1, 1, 1, 0.5)


func _open_page(page: int) -> void:
	_page = page as Page
	_quip.text = ""
	_refresh()


## Les articles de la boutique (chez l'armurier : armes ou gilets).
func _item_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if site == null:
		return out
	for i in shown_items(site.data):
		var item := site.data.items[i]
		if _is_armory() and (item.armor > 0.0) != (_page == Page.ARMOR):
			continue
		var ok := GameState.can_afford(GameState.item_price(item)) and not (item.armor > 0.0 and GameState.armor >= item.armor)
		out.append({"text": item_text(out.size(), item), "ok": ok, "act": _buy.bind(i)})
	return out


## Les armes modifiables qu'elle possède.
static func moddable() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in GameState.arsenal.owned:
		if not WeaponMods.parts_for(id).is_empty():
			out.append(id)
	return out


## Modifier : l'arme (on en change en touchant la ligne), puis ses pièces.
func _mod_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var guns := moddable()
	if guns.is_empty():
		_quip.text = "« Apporte-moi d'abord une arme à feu. Les poings, je ne fais pas. »"
		_quip.label_settings.font_color = POOR_COLOR
		return out
	if not guns.has(_modded):
		_modded = GameState.arsenal.current if guns.has(GameState.arsenal.current) else guns[0]
	var data := WeaponCatalog.find(_modded)
	out.append({"text": "1.  Arme : %s%s" % [data.display_name, "      ( ▶ suivante )" if guns.size() > 1 else ""],
			"ok": true, "act": _next_gun})
	for part: StringName in WeaponMods.parts_for(_modded):
		var spec: Array = WeaponMods.PARTS[part]
		var price := WeaponMods.price(_modded, part)
		var mounted := GameState.arsenal.has_mod(_modded, part)
		out.append({"text": "%d.  %s   —   %s\n%s" % [out.size() + 1, spec[0], "monté" if mounted else "%d $" % price, spec[1]],
				"ok": not mounted and GameState.can_afford(price), "act": _buy_mod.bind(part)})
	return out


func _next_gun() -> void:
	var guns := moddable()
	if guns.is_empty():
		return
	_modded = guns[(guns.find(_modded) + 1) % guns.size()]
	_quip.text = ""
	_refresh()


func _outfit_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in _outfits:
		var price := Outfits.price(id)
		var state := "%d $" % price
		if id == Outfits.current():
			state = "portée"
		elif Outfits.has(id):
			state = "enfiler"
		if id != Outfits.current() and GameState.wanted.is_wanted() and Outfits.is_burned(id):
			state += " (grillée)"
		out.append({"text": "%d.  %s   —   %s" % [out.size() + 1, Outfits.display_name(id), state],
				"ok": id != Outfits.current() and GameState.can_afford(price), "act": _try_on.bind(id)})
	return out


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
			(_entries[n]["act"] as Callable).call()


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
	if item.armor > 0.0:
		effects.append("encaisse %d points" % roundi(item.armor))
	if item.heal > 0.0:
		effects.append("+%d vie" % roundi(item.heal))
	if item.energy_s > 0.0:
		effects.append("énergie %d s" % roundi(item.energy_s))
	return "%d.  %s   —   %d $      (%s)" % [i + 1, item.display_name, price, ", ".join(effects)]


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
