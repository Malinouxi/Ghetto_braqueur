extends CanvasLayer
## Outils de debug, disponibles partout (autoload) :
## - statistiques de performance en haut, à droite du radar ;
## - bouton « Debug » en haut à droite qui ouvre un menu de réglages et de triche.
##
## Indispensable pour mesurer et régler le jeu directement sur le téléphone.

const STATS_INTERVAL := 0.25
## Objectif du plan « Évolution du monde » : moins de 350 appels de dessin.
const DRAW_GOAL := 350
const ISLAND := "res://scenes/world/island.tscn"
const TEST_TRACK := "res://scenes/test/test_level.tscn"

var _stats: Label
var _menu_button: Button
var _menu: PanelContainer
var _items: Array[Dictionary] = []
var _timer := 0.0
var _spawn_index := 0
var _teleport_index := 0
var _interior_index := 0
var _shop_index := 0


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)

	_stats = Label.new()
	# À droite du radar (en haut à gauche sur l'île).
	_stats.position = Vector2(250, 8)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ls := LabelSettings.new()
	ls.font_size = 15
	ls.outline_size = 5
	ls.outline_color = Color(0, 0, 0, 0.85)
	_stats.label_settings = ls
	root.add_child(_stats)

	_menu_button = Button.new()
	_menu_button.text = "Debug"
	_menu_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# À gauche du bouton Pause (« II », HUD).
	_menu_button.offset_left = -196
	_menu_button.offset_top = 8
	_menu_button.offset_right = -88
	_menu_button.offset_bottom = 56
	_menu_button.focus_mode = Control.FOCUS_NONE
	_menu_button.add_to_group(TouchControls.BLOCKER_GROUP)
	_menu_button.pressed.connect(toggle_menu)
	root.add_child(_menu_button)

	_menu = PanelContainer.new()
	_menu.set_anchors_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.visible = false
	_menu.add_to_group(TouchControls.BLOCKER_GROUP)
	root.add_child(_menu)
	_build_menu()
	_refresh_stats_visibility()
	EventBus.settings_changed.connect(_refresh_stats_visibility)
	_handle_screenshot_arg()


## « -- --screenshot=chemin.png » : capture l'écran puis quitte
## (après 2 s, ou la durée donnée par « --screenshot-delay=3.5 », comptée à
## partir de la fin du chargement de l'île).
## Sert aux vérifications automatiques du rendu.
func _handle_screenshot_arg() -> void:
	var delay := 2.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot-delay="):
			delay = arg.trim_prefix("--screenshot-delay=").to_float()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			var path := arg.trim_prefix("--screenshot=")
			await get_tree().process_frame
			var world := get_tree().current_scene as IslandWorld
			if world and not world.is_ready:
				await EventBus.island_ready
			await get_tree().create_timer(delay).timeout
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			image.save_png(path)
			print("Capture enregistrée : ", path, " (", RenderingServer.get_current_rendering_method(), ")")
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug"):
		toggle_menu()


func toggle_menu() -> void:
	_menu.visible = not _menu.visible
	if _menu.visible:
		_refresh_items()
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if not _stats.visible:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = STATS_INTERVAL
	_stats.text = _stats_text()


func _stats_text() -> String:
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	var frame_ms := 1000.0 / maxf(fps, 1.0)
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	# Rendu rétro : la 3D est dessinée dans une autre image (RetroRenderer).
	var render_cpu_ms := RenderingServer.get_frame_setup_time_cpu()
	var gpu_ms := 0.0
	for vp: RID in RetroRenderer.render_viewports():
		render_cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0
	var ram := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var win := DisplayServer.window_get_size()
	var lines := PackedStringArray([
		"%d FPS (%.1f ms)" % [int(fps), frame_ms],
		"CPU : jeu %.1f · physique %.1f · rendu %.1f ms" % [process_ms, physics_ms, render_cpu_ms],
		"GPU : %.1f ms" % gpu_ms,
		"Draw calls %d%s · objets %d · %.0fk triangles" % [draws, "" if draws <= DRAW_GOAL else " (> %d)" % DRAW_GOAL, objects, prims],
		"RAM %.0f Mo · VRAM %.0f Mo" % [ram, vram],
		"%s · %dx%d · %s" % [RenderingServer.get_current_rendering_method(), win.x, win.y, RetroRenderer.describe()],
	])
	var island := _island()
	if island and island.pedestrians:
		lines.append("Passants %d · %.2f ms" % [island.pedestrians.active_count(), island.pedestrians.cost_ms])
	if island and island.traffic:
		lines.append("Trafic %d · %.2f ms" % [island.traffic.car_count(), island.traffic.cost_ms])
	if island and island.police and island.police.units:
		lines.append(island.police.units.debug_text())
	if Interiors.inside and Interiors.here and is_instance_valid(Interiors.here):
		lines.append(interior_text(Interiors.here, island.player.global_position if island and island.player else Vector3.ZERO,
				island.police.units if island and island.police else null))
	return "\n".join(lines)


## Ligne « Intérieur » : où elle est, gardes debout, policiers entrés.
static func interior_text(it: Interior, at: Vector3, units: PoliceUnits) -> String:
	var local := it.to_local_point(at)
	var level := it.plan.floor_index(local.y)
	var guards := 0
	if it.guards:
		for g in it.guards.members:
			if is_instance_valid(g) and g.alive:
				guards += 1
	var cops := 0
	if units:
		for cop in units.cops:
			if is_instance_valid(cop) and cop.alive and PoliceUnits.is_indoors(cop):
				cops += 1
	return "Intérieur %s · %s · %s · %d gardes · %d policiers" % [it.plan.title, it.plan.floor_name(level),
			it.plan.room_at(local), guards, cops]


func _build_menu() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_menu.add_child(box)

	var title := Label.new()
	title.text = "Menu de debug"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)

	_add_item(grid, func() -> String: return "Stats : %s" % _on_off(Settings.show_stats),
		func() -> void: Settings.show_stats = not Settings.show_stats)
	_add_item(grid, func() -> String: return "Résolution 3D : %d %%" % roundi(Settings.render_scale * 100.0),
		func() -> void: Settings.render_scale = Settings.next_in(Settings.RENDER_SCALES, Settings.render_scale))
	_add_item(grid, func() -> String: return "FPS max : %d" % Settings.max_fps,
		func() -> void: Settings.max_fps = Settings.next_in(Settings.FPS_CAPS, Settings.max_fps))
	_add_item(grid, func() -> String: return "Ombres : %s" % _on_off(Settings.shadows),
		func() -> void: Settings.shadows = not Settings.shadows)
	_add_item(grid, func() -> String: return "Anti-aliasing : %s" % Settings.MSAA_LABELS[Settings.msaa],
		func() -> void: Settings.msaa = (Settings.msaa + 1) % Settings.MSAA_LABELS.size())
	_add_item(grid, func() -> String: return "Sensibilité caméra : %.1f" % Settings.camera_sensitivity,
		func() -> void: Settings.camera_sensitivity = Settings.next_in([0.5, 0.75, 1.0, 1.5, 2.0], Settings.camera_sensitivity))
	_add_item(grid, func() -> String: return "Tactile forcé : %s" % _on_off(Settings.force_touch_controls),
		func() -> void: Settings.force_touch_controls = not Settings.force_touch_controls)
	_add_item(grid, func() -> String: return "Conduite : %s" % Settings.DRIVE_SCHEMES[Settings.drive_scheme],
		func() -> void:
			Settings.drive_scheme = (Settings.drive_scheme + 1) % Settings.DRIVE_SCHEMES.size()
			InputRouter.calibrate_tilt())
	_add_item(grid, func() -> String: return "Aide à la conduite : %s" % _on_off(Settings.drive_assist),
		func() -> void: Settings.drive_assist = not Settings.drive_assist)
	_add_item(grid, func() -> String: return "Inclinaison inversée : %s" % _on_off(Settings.tilt_invert),
		func() -> void: Settings.tilt_invert = not Settings.tilt_invert)
	_add_item(grid, func() -> String: return "Vol : %s" % Settings.FLY_SCHEMES[Settings.fly_scheme],
		func() -> void: Settings.fly_scheme = (Settings.fly_scheme + 1) % Settings.FLY_SCHEMES.size())
	_add_item(grid, func() -> String: return "Son des véhicules : %s" % Settings.volume_label(Settings.vehicle_volume),
		func() -> void: Settings.vehicle_volume = Settings.next_in(Settings.VOLUME_STEPS, Settings.vehicle_volume))
	_add_item(grid, func() -> String: return "Véhicule : %s" % _next_vehicle_name(),
		func() -> void:
			EventBus.vehicle_spawn_requested.emit(_spawn_index)
			_spawn_index = (_spawn_index + 1) % VehicleCatalog.debug_paths().size())
	_add_item(grid, func() -> String: return "Téléporter : %s" % _next_landmark_name(),
		_teleport_next)
	_add_item(grid, func() -> String: return "Intérieur : %s" % _next_interior_name(),
		_enter_next_interior)
	_add_item(grid, func() -> String: return "Heure : %s (+2 h)" % _hour_label(),
		func() -> void:
			var world := _island()
			if world:
				world.day_night.set_hour(world.day_night.hour + 2.0))
	_add_item(grid, func() -> String: return "Temps : %s" % _time_scale_label(),
		func() -> void:
			var world := _island()
			if world:
				var scales := DayNight.TIME_SCALES
				world.day_night.time_scale = scales[(scales.find(world.day_night.time_scale) + 1) % scales.size()])
	_add_item(grid, func() -> String: return "Météo : %s" % _weather_label(),
		func() -> void:
			var world := _island()
			if world:
				world.weather.next_mode())
	_add_item(grid, func() -> String: return "Aller au circuit d'essai" if _island() else "Aller sur l'île",
		func() -> void:
			_menu.visible = false
			get_tree().paused = false
			var path := TEST_TRACK if _island() else ISLAND
			get_tree().change_scene_to_file.call_deferred(path))
	_add_item(grid, func() -> String: return "Ralenti : %s" % _on_off(SlowMotion.has(SlowMotion.DEBUG)),
		func() -> void:
			if SlowMotion.has(SlowMotion.DEBUG):
				SlowMotion.release(SlowMotion.DEBUG)
			else:
				SlowMotion.request(SlowMotion.DEBUG, 0.3, INF, SlowMotion.DEBUG_PRIORITY))
	_add_item(grid, func() -> String: return "Réapparaître",
		func() -> void: EventBus.respawn_requested.emit())
	_add_item(grid, func() -> String: return "Argent : %d $ (+100 $)" % GameState.money,
		func() -> void: GameState.add_money(100))
	_add_item(grid, func() -> String: return "Vie : %d (soigner)" % roundi(GameState.health),
		func() -> void: GameState.heal(GameState.MAX_HEALTH))
	_add_item(grid, func() -> String: return "Armes : tout donner",
		_give_all_weapons)
	_add_item(grid, func() -> String: return "Étoiles : %d (+1)" % GameState.wanted.stars,
		func() -> void:
			var world := _island()
			GameState.wanted.add_star(world.actor_position() if world else Vector3.ZERO))
	_add_item(grid, func() -> String: return "Étoiles : effacer",
		func() -> void: GameState.wanted.clear(&"debug"))
	_add_item(grid, func() -> String: return "Police : une patrouille",
		_spawn_patrol)
	_add_item(grid, func() -> String: return "Boutique : %s" % _next_shop_name(),
		_go_to_next_shop)
	_add_item(grid, func() -> String: return "Nouvelle partie (efface la sauvegarde)",
		func() -> void:
			var world := _island()
			if world:
				_menu.visible = false
				get_tree().paused = false
				world.new_game())
	_add_item(grid, func() -> String: return "Fermer",
		func() -> void: _menu.visible = false)


func _next_shop_name() -> String:
	var world := _island()
	if world == null or world.map.shops.is_empty():
		return "(sur l'île)"
	var shop := world.map.shops[_shop_index % world.map.shops.size()]
	return "%s · %s" % [ShopData.find(shop.id).display_name, shop.landmark]


## Au comptoir de la boutique suivante (pour tester un achat, un braquage).
func _go_to_next_shop() -> void:
	var world := _island()
	if world == null or world.map.shops.is_empty():
		return
	world.go_to_shop(_shop_index % world.map.shops.size())
	_shop_index = (_shop_index + 1) % world.map.shops.size()
	_menu.visible = false


## Une voiture de police en patrouille, sur une route proche (hors de vue).
func _spawn_patrol() -> void:
	var world := _island()
	if world == null or world.police == null or world.police.units == null:
		return
	if world.police.units.spawn_car(false, 30.0, 90.0):
		EventBus.toast_requested.emit("Une patrouille dans le coin. Souris, tu es filmée... ah non, pas encore.")


## Toutes les armes, avec de quoi tirer (pour tester).
func _give_all_weapons() -> void:
	for data in WeaponCatalog.load_all():
		GameState.arsenal.give(data.id, data.ammo_pack * 3, false)
	EventBus.toast_requested.emit("Arsenal complet. « Pour l'autodéfense, bien sûr. »")


func _add_item(parent: Control, label_fn: Callable, action: Callable) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(280, 52)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void:
		action.call()
		Settings.apply()
		Settings.save_settings()
		_refresh_stats_visibility()
		_refresh_items())
	parent.add_child(button)
	_items.append({"button": button, "label": label_fn})
	button.text = label_fn.call()


func _refresh_items() -> void:
	for item in _items:
		item["button"].text = item["label"].call()


func _refresh_stats_visibility() -> void:
	_stats.visible = Settings.show_stats
	_menu_button.visible = Settings.debug_tools or _menu.visible


## L'île si elle est chargée (sinon null : circuit d'essai).
func _island() -> IslandWorld:
	var world := IslandWorld.current
	if is_instance_valid(world) and world.is_inside_tree() and world.is_ready:
		return world
	return null


func _next_landmark_name() -> String:
	var world := _island()
	if world == null:
		return "(sur l'île)"
	return world.map.landmarks[_teleport_index % world.map.landmarks.size()]["name"]


func _teleport_next() -> void:
	var world := _island()
	if world == null:
		return
	var landmarks := world.map.landmarks
	world.teleport(landmarks[_teleport_index % landmarks.size()]["name"])
	_teleport_index = (_teleport_index + 1) % landmarks.size()


func _next_interior_name() -> String:
	var world := _island()
	if world == null or world.interiors == null or world.interiors.list.is_empty():
		return "(sur l'île)"
	return world.interiors.list[_interior_index % world.interiors.list.size()].plan.title


## Entre dans l'intérieur suivant (par sa porte principale), puis le suivant.
func _enter_next_interior() -> void:
	var world := _island()
	if world == null or world.interiors == null or world.interiors.list.is_empty() or world.interiors.busy:
		return
	if world.player.vehicle:
		EventBus.toast_requested.emit("Descends du véhicule d'abord.")
		return
	var list := world.interiors.list
	var it := list[_interior_index % list.size()]
	_interior_index = (_interior_index + 1) % list.size()
	if Interiors.inside:
		world.interiors.jump(it)
	else:
		world.interiors.enter(it)


func _hour_label() -> String:
	var world := _island()
	return DayNight.format_hour(world.day_night.hour) if world else "-"


func _weather_label() -> String:
	var world := _island()
	return Weather.describe(GameState.day, world.day_night.hour) if world else "-"


func _time_scale_label() -> String:
	var world := _island()
	if world == null:
		return "-"
	var t := world.day_night.time_scale
	return "figé" if t <= 0.0 else "×%d" % roundi(t)


func _next_vehicle_name() -> String:
	var data := load(VehicleCatalog.debug_paths()[_spawn_index]) as VehicleData
	return data.display_name if data else "?"


static func _on_off(value: bool) -> String:
	return "oui" if value else "non"


func _make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 20
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.08, 0.07, 0.1, 0.92)
	panel.set_corner_radius_all(12)
	panel.set_content_margin_all(16)
	theme.set_stylebox("panel", "PanelContainer", panel)
	return theme
