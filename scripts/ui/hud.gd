extends CanvasLayer
## Interface en jeu : commandes tactiles, aide clavier sur PC, invite
## d'action (« Voler : … »), compteur de vitesse digital façon années 80,
## nom du quartier quand on y entre, messages brefs (« Plouf ! »),
## argent en haut à droite, vie (et énergie) sous le radar, écran rouge quand
## on est blessée, bandeau quand on meurt, menu d'achat des boutiques,
## arme en main sous l'argent (la toucher : arme suivante), cible marquée à
## l'écran, et sur l'île : radar en haut à gauche et carte plein écran (touche M).

const SPEEDO_COLOR := Color(1.0, 0.45, 0.15)
const PROMPT_COLOR := Color(1, 1, 1)
const ZONE_COLOR := Color(1.0, 0.45, 0.75)
const ZONE_OUTLINE := Color(0.12, 0.02, 0.18)
const ZONE_SHADOW := Color(0.15, 0.85, 0.95)
const BANNER_TIME := 3.0
const MONEY_COLOR := UiStyle.MONEY
const MONEY_OUTLINE := Color(0.02, 0.12, 0.03)
const HEALTH_COLOR := UiStyle.HEALTH
const HEALTH_LOW := Color(1.0, 0.1, 0.1)
const ENERGY_COLOR := UiStyle.ENERGY
const BAR_WIDTH := 220.0
const BAR_TOP := 244.0
const DEATH_TITLES: Array[String] = ["¡ AY, CARAMBA !", "¡ MADRE MÍA !", "C'EST LA FIN... OU PAS"]
const ARREST_TITLES: Array[String] = ["COFFRÉE !", "¡ ESPOSADA !", "AU VIOLON !"]
const DEATH_COLOR := Color(1.0, 0.15, 0.2)
const ARREST_COLOR := Color(0.35, 0.6, 1.0)
const WEAPON_COLOR := Color(1.0, 0.95, 0.85)
const AMMO_LOW := Color(1.0, 0.45, 0.35)
const TARGET_COLOR := Color(1.0, 0.2, 0.25)
const TARGET_LOCKED := Color(1.0, 0.85, 0.2)
const HELP_FOOT := "Clic : caméra · ZQSD : bouger · Espace : saut · Maj : sprint · E : action · Clic gauche : frapper/tirer · Clic droit : viser · R : arme · Tab : cible · F1 : debug"

var _vehicle: Vehicle
var _speedo: Label
## État de la voiture conduite (barre au-dessus du compteur).
var _car_health: ColorRect
var _car_health_fill: ColorRect
var _prompt: Label
var _zone_label: Label
var _toast: Label
var _zone_tween: Tween
var _toast_tween: Tween
var _radar: Radar
var _map_screen: MapScreen
## Menu pause (J9), bouton « II » en haut à droite.
var pause_menu: PauseMenu
## Bulles d'astuces (J9).
var tutorial: Tutorial
var _money: Label
var _money_delta: Label
## Jour et heure, au-dessus de l'argent.
var _clock: Label
var _clock_timer := 0.0
var _money_tween: Tween
var _shown_money := -1
var _health_back: ColorRect
var _health_fill: ColorRect
var _armor_fill: ColorRect
var _energy_fill: ColorRect
var _energy_label: Label
var _flash: ColorRect
var _flash_tween: Tween
var _death: Label
var _death_cause: Label
var _death_tween: Tween
var _weapon: Button
var _weapon_text := ""
## Jobs (taxi, livraisons) : au volant d'un taxi ou d'un fourgon.
var _job: Button
## Hydrauliques (Bitume 3/6) : la caisse saute.
var _hop: Button
var _swap: Button
## Autoradio (Cabines 2/6) : change de chanson.
var _radio: Button
## Bouton du nitro (Bitume 4/6) : charges qui restent.
var _nitro: Button
var _marker: Control
var _marker_at := Vector2.ZERO
var _marker_size := 0.0
var _marker_locked := false
var _player_id := 0
var shop_menu: ShopMenu

@onready var _help: Label = $Help


func _ready() -> void:
	_speedo = _make_label(44, SPEEDO_COLOR, true)
	_speedo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speedo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speedo.offset_left = -160
	_speedo.offset_right = 160
	_speedo.offset_top = -80
	_speedo.offset_bottom = -16
	_speedo.visible = false
	add_child(_speedo)
	_car_health = ColorRect.new()
	_car_health.color = Color(0.05, 0.03, 0.06, 0.75)
	_car_health.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_car_health.offset_left = -110
	_car_health.offset_right = 110
	_car_health.offset_top = -84
	_car_health.offset_bottom = -74
	_car_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_health.visible = false
	add_child(_car_health)
	_car_health_fill = ColorRect.new()
	_car_health_fill.position = Vector2(2, 2)
	_car_health_fill.size = Vector2(216, 6)
	_car_health_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_health.add_child(_car_health_fill)

	_prompt = _make_label(24, PROMPT_COLOR)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.offset_top = -140
	_prompt.offset_bottom = -100
	add_child(_prompt)

	_zone_label = _make_label(40, ZONE_COLOR, true)
	_zone_label.label_settings.outline_color = ZONE_OUTLINE
	_zone_label.label_settings.outline_size = 10
	_zone_label.label_settings.shadow_color = ZONE_SHADOW
	_zone_label.label_settings.shadow_size = 0
	_zone_label.label_settings.shadow_offset = Vector2(4, 4)
	_zone_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_label.offset_left = -400
	_zone_label.offset_right = 400
	# Sous les étoiles de recherche.
	_zone_label.offset_top = 96
	_zone_label.offset_bottom = 156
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

	_build_status()
	_build_weapon()
	add_child(WantedHud.new())
	add_child(HoldupHud.new())
	add_child(PuttHud.new())
	# Score de cascades (Bitume), au-dessus du compteur.
	add_child(StuntHud.new())
	# Bipeur (Les Affaires) : raids sur ses business.
	add_child(Pager.new())
	add_child(MissionHud.new())
	add_child(WorkshopMenu.new())
	# Cadran des cabines (Cabines 3/6).
	add_child(PhoneDial.new())
	# Bornes de l'Arcade Galaxia (Cabines 6/6).
	add_child(ArcadePanel.new())
	add_child(RoulettePanel.new())
	tutorial = Tutorial.new()
	tutorial.name = "Astuces"
	add_child(tutorial)
	pause_menu = PauseMenu.new()
	pause_menu.name = "Pause"
	add_child(pause_menu)

	EventBus.island_ready.connect(_on_island_ready)
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.toast_requested.connect(show_toast)
	EventBus.settings_changed.connect(_refresh)
	EventBus.interaction_hint_changed.connect(_on_hint)
	EventBus.vehicle_entered.connect(_on_vehicle_entered)
	EventBus.vehicle_exited.connect(_on_vehicle_exited)
	EventBus.shop_opened.connect(func(site: Node3D) -> void: shop_menu.open(site as ShopSite))
	EventBus.wardrobe_opened.connect(_open_wardrobe)
	EventBus.player_hurt.connect(_on_player_hurt)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_arrested.connect(_on_player_arrested)
	GameState.money_changed.connect(_on_money_changed)
	GameState.health_changed.connect(func(_v: float, _d: float) -> void: _update_health())
	GameState.energy_changed.connect(func(_e: float) -> void: _update_health())
	GameState.armor_changed.connect(func(_a: float) -> void: _update_health())
	_refresh()
	_on_money_changed(GameState.money)
	_update_health()


## Argent, barres de vie et d'énergie, écran rouge, bandeau de mort, menu d'achat.
func _build_status() -> void:
	_money = _make_label(38, MONEY_COLOR, true)
	_money.label_settings.outline_color = MONEY_OUTLINE
	_money.label_settings.outline_size = 10
	_money.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money.offset_left = -320
	_money.offset_right = -16
	_money.offset_top = 60
	_money.offset_bottom = 108
	add_child(_money)
	_clock = _make_label(22, UiStyle.GOLD, true)
	_clock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# À gauche des boutons Pause et Debug (voir _refresh).
	_clock.offset_left = -560
	_clock.offset_right = -210
	_clock.offset_top = 18
	_clock.offset_bottom = 48
	add_child(_clock)
	_money_delta = _make_label(26, MONEY_COLOR, true)
	_money_delta.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_money_delta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money_delta.offset_left = -320
	_money_delta.offset_right = -16
	_money_delta.offset_top = 104
	_money_delta.offset_bottom = 140
	_money_delta.modulate.a = 0.0
	add_child(_money_delta)

	_health_back = ColorRect.new()
	_health_back.color = Color(0.05, 0.03, 0.06, 0.75)
	_health_back.position = Vector2(14, BAR_TOP)
	_health_back.size = Vector2(BAR_WIDTH, 14)
	_health_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_health_back)
	_health_fill = ColorRect.new()
	_health_fill.color = HEALTH_COLOR
	_health_fill.position = Vector2(2, 2)
	_health_fill.size = Vector2(BAR_WIDTH - 4, 10)
	_health_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_back.add_child(_health_fill)
	# Gilet pare-balles : un trait bleu au-dessus de la vie.
	_armor_fill = ColorRect.new()
	_armor_fill.color = Color(0.35, 0.65, 1.0)
	_armor_fill.position = Vector2(14, BAR_TOP - 8)
	_armor_fill.size = Vector2(BAR_WIDTH, 6)
	_armor_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_armor_fill.visible = false
	add_child(_armor_fill)
	_energy_fill = ColorRect.new()
	_energy_fill.color = ENERGY_COLOR
	_energy_fill.position = Vector2(14, BAR_TOP + 18)
	_energy_fill.size = Vector2(BAR_WIDTH, 6)
	_energy_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_energy_fill)
	_energy_label = _make_label(15, ENERGY_COLOR)
	_energy_label.position = Vector2(16, BAR_TOP + 26)
	_energy_label.text = "Plein d'énergie : sprint +20 %"
	add_child(_energy_label)

	_flash = ColorRect.new()
	_flash.color = Color(0.85, 0.0, 0.05)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	add_child(_flash)

	_death = _make_label(72, DEATH_COLOR, true)
	_death.label_settings.outline_color = Color(0.1, 0.0, 0.02)
	_death.label_settings.outline_size = 16
	_death.label_settings.shadow_color = Color(1.0, 0.8, 0.2)
	_death.label_settings.shadow_offset = Vector2(5, 5)
	_death.set_anchors_preset(Control.PRESET_CENTER)
	_death.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death.offset_left = -600
	_death.offset_right = 600
	_death.offset_top = -60
	_death.offset_bottom = 30
	_death.modulate.a = 0.0
	add_child(_death)
	_death_cause = _make_label(28, Color(1, 0.95, 0.85))
	_death_cause.set_anchors_preset(Control.PRESET_CENTER)
	_death_cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_cause.offset_left = -600
	_death_cause.offset_right = 600
	_death_cause.offset_top = 40
	_death_cause.offset_bottom = 80
	_death_cause.modulate.a = 0.0
	add_child(_death_cause)

	shop_menu = ShopMenu.new()
	shop_menu.name = "MenuBoutique"
	add_child(shop_menu)


## Arme en main (bouton : on passe à la suivante) et marqueur de cible.
func _build_weapon() -> void:
	_weapon = Button.new()
	_weapon.name = "Arme"
	_weapon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_weapon.offset_left = -330
	_weapon.offset_right = -16
	_weapon.offset_top = 146
	_weapon.offset_bottom = 202
	_weapon.focus_mode = Control.FOCUS_NONE
	_weapon.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon.add_theme_font_size_override("font_size", 26)
	_weapon.add_theme_color_override("font_color", WEAPON_COLOR)
	_weapon.add_theme_color_override("font_hover_color", WEAPON_COLOR)
	_weapon.add_theme_color_override("font_pressed_color", Color(1.0, 0.6, 0.25))
	_weapon.add_theme_constant_override("outline_size", 6)
	_weapon.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.03, 0.08, 0.5 if state != "pressed" else 0.75)
		sb.border_color = Color(1.0, 0.35, 0.75, 0.6)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(8)
		_weapon.add_theme_stylebox_override(state, sb)
	_weapon.pressed.connect(_on_weapon_pressed)
	# Le doigt qui touche ce bouton ne tourne pas la caméra.
	_weapon.add_to_group(TouchControls.BLOCKER_GROUP)
	add_child(_weapon)
	# Même place que l'arme (cachée au volant).
	_job = _weapon.duplicate(0) as Button
	_job.name = "Job"
	_job.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_job.add_theme_font_size_override("font_size", 24)
	_job.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	_job.add_theme_color_override("font_hover_color", Color(1.0, 0.85, 0.2))
	_job.visible = false
	_job.pressed.connect(_on_job_pressed)
	_job.add_to_group(TouchControls.BLOCKER_GROUP)
	add_child(_job)
	_hop = _weapon.duplicate(0) as Button
	_hop.name = "Hop"
	_hop.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hop.text = "¡ HOP !"
	# À gauche du bouton rond « Sortir ».
	_hop.offset_top = 212
	_hop.offset_bottom = 268
	_hop.offset_left = -360
	_hop.offset_right = -190
	_hop.add_theme_font_size_override("font_size", 26)
	_hop.add_theme_color_override("font_color", Color(1.0, 0.45, 0.85))
	_hop.add_theme_color_override("font_hover_color", Color(1.0, 0.45, 0.85))
	_hop.visible = false
	_hop.pressed.connect(_on_hop_pressed)
	_hop.add_to_group(TouchControls.BLOCKER_GROUP)
	add_child(_hop)
	_nitro = _hop.duplicate(0) as Button
	_nitro.name = "Nitro"
	_nitro.offset_top = 276
	_nitro.offset_bottom = 332
	_nitro.add_theme_font_size_override("font_size", 24)
	_nitro.add_theme_color_override("font_color", Color(0.45, 0.8, 1.0))
	_nitro.add_theme_color_override("font_hover_color", Color(0.45, 0.8, 1.0))
	_nitro.visible = false
	_nitro.pressed.connect(_on_nitro_pressed)
	_nitro.add_to_group(TouchControls.BLOCKER_GROUP)
	add_child(_nitro)
	# Cabines (2/6) : le morceau de l'autoradio (chansons des cassettes).
	_radio = _hop.duplicate(0) as Button
	_radio.name = "Radio"
	_radio.offset_top = 340
	_radio.offset_bottom = 392
	_radio.offset_left = -470
	_radio.offset_right = -190
	_radio.add_theme_font_size_override("font_size", 20)
	_radio.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_radio.add_theme_color_override("font_hover_color", Color(1.0, 0.85, 0.3))
	_radio.visible = false
	_radio.pressed.connect(_on_radio_pressed)
	_radio.add_to_group(TouchControls.BLOCKER_GROUP)
	add_child(_radio)
	# L'équipe (Acte 4, 4/6) : Concha prend le volant, ou le rend.
	_swap = _hop.duplicate(0) as Button
	_swap.name = "Volant"
	_swap.offset_top = 400
	_swap.offset_bottom = 456
	_swap.offset_left = -470
	_swap.offset_right = -190
	_swap.add_theme_font_size_override("font_size", 20)
	_swap.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	_swap.add_theme_color_override("font_hover_color", Color(1.0, 0.8, 0.3))
	_swap.visible = false
	_swap.pressed.connect(_on_swap_pressed)
	_swap.add_to_group(TouchControls.BLOCKER_GROUP)
	add_child(_swap)
	_marker = Control.new()
	_marker.name = "Cible"
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marker.draw.connect(_draw_marker)
	add_child(_marker)


func _player() -> Player:
	var p := instance_from_id(_player_id) as Player if _player_id != 0 else null
	if p == null:
		p = get_tree().get_first_node_in_group(&"player") as Player
		_player_id = p.get_instance_id() if p else 0
	return p


func _on_job_pressed() -> void:
	if Missions.current and not Missions.current.action_text().is_empty():
		Missions.current.act()
	elif Jobs.current and not Jobs.current.button_text(_vehicle).is_empty():
		Jobs.current.press(_vehicle)
	else:
		var race := Race.button_for(_vehicle)
		if race:
			race.press(_vehicle)
	_update_job()


## Bouton du job (taxi, livraisons) ou, à défaut, d'une course (rallye, tour
## de l'île, anneaux).
func _update_job() -> void:
	# Le bouton d'une étape de mission (« LARGUER ») passe d'abord.
	var text := Missions.current.action_text() if Missions.current else ""
	if text.is_empty():
		text = Jobs.current.button_text(_vehicle) if Jobs.current else ""
	if text.is_empty():
		var race := Race.button_for(_vehicle)
		if race:
			text = race.button_text(_vehicle)
	var p := _player() if _vehicle else null
	var rider := p != null and p.is_passenger()
	if _vehicle == null or rider:
		# À pied (ou passagère), l'arme est à cette place.
		text = ""
	_job.text = text
	_job.visible = not text.is_empty()
	_swap.visible = p != null and (not p.chauffeur.locked if rider \
			else Squad.current != null and Squad.current.driver_aboard(_vehicle) != null)
	if _swap.visible:
		_swap.text = "JE REPRENDS LE VOLANT" if rider else "CONCHA, AU VOLANT !"
	_hop.visible = _vehicle != null and not rider and _vehicle.tuning != null and _vehicle.tuning.hydraulics
	_radio.visible = MusicDirector.radio_in(_vehicle) and not Collection.songs_unlocked().is_empty()
	if _radio.visible:
		_radio.text = Collection.radio_text()


func _on_nitro_pressed() -> void:
	var n := Nitro.of(_vehicle)
	if n:
		n.fire()


func _on_radio_pressed() -> void:
	var next := Collection.next_station()
	_radio.text = Collection.radio_text()
	show_toast("Radio : %s" % ("la musique de l'île" if next == &"" else Collection.song_title(next)))


func _on_swap_pressed() -> void:
	var p := _player()
	if p:
		p.swap_seats()
	_update_job()


func _on_hop_pressed() -> void:
	if _vehicle:
		_vehicle.hop()


func _on_weapon_pressed() -> void:
	var p := _player()
	if p and p.combat and (p.vehicle == null or p.is_passenger()) and not p.is_down():
		p.combat.cycle_weapon()


## Texte du panneau d'arme : nom court, puis chargeur | réserve (ou RECHARGE).
static func weapon_text(arsenal: Arsenal, reloading: bool) -> String:
	var w := arsenal.weapon()
	if w.melee:
		return w.short_name
	if reloading:
		return "%s  RECHARGE" % w.short_name
	if w.clip_size == 1:
		# Un coup à la fois (grenades, roquettes) : le total suffit.
		return "%s  %d" % [w.short_name, arsenal.total_ammo()]
	return "%s  %d | %d" % [w.short_name, arsenal.clip_ammo(), arsenal.reserve_ammo()]


func _update_combat() -> void:
	var p := _player()
	var combat := p.combat if p else null
	_weapon.visible = combat != null and (p.vehicle == null or p.is_passenger())
	if combat:
		var text := weapon_text(GameState.arsenal, combat.reloading > 0.0)
		if text != _weapon_text:
			_weapon_text = text
			_weapon.text = text
			var w := GameState.arsenal.weapon()
			var low := w.is_gun() and GameState.arsenal.clip_ammo() <= maxi(w.clip_size / 5, 1)
			_weapon.add_theme_color_override("font_color", AMMO_LOW if low else WEAPON_COLOR)
	var t := combat.shown_target() if combat else null
	var camera := get_viewport().get_camera_3d()
	var shown := false
	if t and camera:
		var point: Vector3 = t.call(&"aim_point")
		if not camera.is_position_behind(point):
			shown = true
			_marker_at = camera.unproject_position(point)
			var distance := camera.global_position.distance_to(point)
			_marker_size = clampf(900.0 / maxf(distance, 1.0), 18.0, 70.0)
			_marker_locked = combat.is_locked()
	if shown or _marker_size > 0.0:
		if not shown:
			_marker_size = 0.0
		_marker.queue_redraw()


## Crochets aux quatre coins de la cible (jaunes si on l'a choisie à la main).
func _draw_marker() -> void:
	if _marker_size <= 0.0:
		return
	var color := TARGET_LOCKED if _marker_locked else TARGET_COLOR
	var h := _marker_size
	var arm := h * 0.45
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var c := _marker_at + corner * h
		_marker.draw_line(c, c - Vector2(corner.x * arm, 0.0), Color(0, 0, 0, 0.7), 6.0)
		_marker.draw_line(c, c - Vector2(0.0, corner.y * arm), Color(0, 0, 0, 0.7), 6.0)
		_marker.draw_line(c, c - Vector2(corner.x * arm, 0.0), color, 3.0)
		_marker.draw_line(c, c - Vector2(0.0, corner.y * arm), color, 3.0)


func _on_money_changed(amount: int) -> void:
	if _shown_money >= 0 and amount != _shown_money:
		var delta := amount - _shown_money
		_money_delta.text = "%+d $" % delta
		_money_delta.label_settings.font_color = MONEY_COLOR if delta > 0 else HEALTH_COLOR
		_money_tween = _fade(_money_delta, _money_tween, 1.2)
	_shown_money = amount
	_money.text = "$%07d" % amount


func _update_health() -> void:
	var ratio := clampf(GameState.health / GameState.MAX_HEALTH, 0.0, 1.0)
	_health_fill.size.x = (BAR_WIDTH - 4.0) * ratio
	_health_fill.color = HEALTH_LOW if ratio < 0.25 else HEALTH_COLOR
	_armor_fill.visible = GameState.armor > 0.0
	_armor_fill.size.x = BAR_WIDTH * GameState.armor / GameState.MAX_ARMOR
	var energized := GameState.energy > 0.0
	_energy_fill.visible = energized
	_energy_label.visible = energized
	if energized:
		_energy_fill.size.x = BAR_WIDTH * clampf(GameState.energy / 90.0, 0.05, 1.0)


func _on_player_hurt(amount: float, _cause: String) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.modulate.a = clampf(0.15 + amount / 120.0, 0.15, 0.55)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, 0.6)


func _on_player_died(cause: String) -> void:
	_banner(DEATH_TITLES[randi() % DEATH_TITLES.size()], cause, DEATH_COLOR)


func _on_player_arrested() -> void:
	_banner(ARREST_TITLES[randi() % ARREST_TITLES.size()], "Les menottes, la banquette arrière, le commissariat.", ARREST_COLOR)


## Gros titre au milieu de l'écran (mort, arrestation) et une ligne dessous.
func _banner(title: String, line: String, color: Color) -> void:
	_death.text = title
	_death.label_settings.font_color = color
	_death_cause.text = line
	_death_tween = _fade(_death, _death_tween, 2.6)
	_fade(_death_cause, null, 2.6)


func _process(delta: float) -> void:
	_update_combat()
	_clock_timer -= delta
	if _clock_timer <= 0.0:
		_clock_timer = 0.5
		var world := IslandWorld.current
		_clock.visible = is_instance_valid(world) and world.day_night != null
		if _clock.visible:
			_clock.text = clock_text(GameState.day, world.day_night.hour)
		_update_job()
	if _vehicle:
		var reverse := _vehicle.speed < -0.5
		if _vehicle is Aircraft:
			_speedo.text = air_speedo_text(_vehicle)
		else:
			_speedo.text = "%03d km/h  %s" % [roundi(_vehicle.get_speed_kmh()), "R" if reverse else str(_vehicle.gear)]
		_car_health_fill.size.x = 216.0 * _vehicle.health
		_car_health_fill.color = car_health_color(_vehicle.health)
	var nitro := Nitro.of(_vehicle)
	_nitro.visible = nitro != null
	if nitro:
		_nitro.text = nitro.button_text()


## Hélicoptère, avion (J7) : vitesse, altimètre (au-dessus du niveau de la
## mer), et l'alarme de décrochage d'un avion.
static func air_speedo_text(craft: Vehicle) -> String:
	var text := "%03d km/h  ALT %d m" % [roundi(craft.get_speed_kmh()), maxi(roundi(craft.global_position.y), 0)]
	if craft is Airplane and (craft as Airplane).stalled:
		text += "  DÉCROCHAGE"
	return text


## Vert en bon état, orange abîmée, rouge presque une épave.
static func car_health_color(health: float) -> Color:
	if health < Vehicle.WEAK_BELOW:
		return Color(1.0, 0.2, 0.15)
	if health < Vehicle.SMOKE_BELOW:
		return Color(1.0, 0.6, 0.1)
	return Color(0.35, 0.95, 0.4)


static func clock_text(day: int, hour: float) -> String:
	return "Jour %d · %s" % [day, DayNight.format_hour(hour)]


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
	pause_menu.map_requested.connect(_map_screen.open)
	pause_menu.title_requested.connect(world.show_title)
	move_child(pause_menu, -1)
	# Les messages restent lisibles par-dessus la carte.
	move_child(_toast, -1)
	move_child(shop_menu, -1)
	var args := OS.get_cmdline_user_args()
	if "--map" in args or "--map=legende" in args:
		_map_screen.open()
		if "--map=legende" in args:
			_map_screen.toggle_legend()


func _unhandled_input(event: InputEvent) -> void:
	if _map_screen and event.is_action_pressed(&"map") and not _map_screen.visible and not shop_menu.visible:
		get_viewport().set_input_as_handled()
		_map_screen.open()


func _refresh() -> void:
	_help.visible = not InputRouter.uses_touch()
	# Le bouton Debug (outils de test) prend de la place à gauche de la pause.
	_clock.offset_right = -210.0 if Settings.debug_tools else -90.0
	_clock.offset_left = _clock.offset_right - 350.0
	if _vehicle == null:
		_help.text = HELP_FOOT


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
	_car_health.visible = _vehicle != null
	_prompt.text = ""
	if not InputRouter.uses_touch():
		_help.text = "Z/S : gaz/frein · Q/D : tourner · Espace : frein à main · E : sortir · F1 : debug"
		if _vehicle and _vehicle.tow:
			_help.text += " · T : remorquer"


func _on_vehicle_exited(_vehicle_node: Node3D) -> void:
	_vehicle = null
	_speedo.visible = false
	_car_health.visible = false
	_help.text = HELP_FOOT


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


## `retro` : police penchée des titres et des chiffres (UiStyle.retro_font).
func _make_label(font_size: int, color: Color, retro := false) -> Label:
	var label := Label.new()
	var settings := LabelSettings.new()
	if retro:
		settings.font = UiStyle.retro_font()
	settings.font_size = font_size
	settings.font_color = color
	settings.outline_size = 6
	settings.outline_color = Color(0, 0, 0, 0.85)
	label.label_settings = settings
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Devant son armoire (planque) : ses tenues.
func _open_wardrobe() -> void:
	shop_menu.open_wardrobe()
