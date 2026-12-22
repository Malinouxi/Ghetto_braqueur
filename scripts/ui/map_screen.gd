class_name MapScreen
extends Control
## Carte plein écran (le jeu est en pause pendant qu'elle est ouverte).
##
## Glisser pour déplacer, pincer (ou molette) pour zoomer, toucher pour poser
## la destination du GPS ; toucher la destination l'efface.

const BAR_HEIGHT := 84.0
const MAX_ZOOM := 2.5
## Dans un intérieur : on zoome jusqu'au plan des pièces (pixels par mètre).
const INDOOR_ZOOM := 16.0
const TAP_MOVE := 14.0
const TAP_TIME := 0.45
const BACKGROUND := IslandMapImage.SEA_DEEP
const ROUTE_COLOR := Color(1.0, 0.25, 0.75)
const TEXT_COLOR := Color(1, 1, 1)
const OUTLINE := Color(0.05, 0.03, 0.08)
const HOME_COLOR := Color(0.3, 0.95, 0.5)

var world: IslandWorld

var _canvas: Control
var _info: Label
var _clear_button: Button
var legend: MapLegend
## Zoom (pixels par mètre) à partir duquel on lit le nom des bâtiments publics.
const NAMES_ZOOM := 0.75
var _zoom := 0.3
var _view_center := Vector2.ZERO
## Doigts posés : index → position.
var _touches := {}
var _press_pos := Vector2.ZERO
var _press_time := 0
var _moved := false
var _multi := false
var _mouse_down := false


func setup(island: IslandWorld) -> void:
	world = island
	# (« and_offsets » : sinon la taille actuelle, nulle, est conservée.)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_to_group(TouchControls.BLOCKER_GROUP)

	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_canvas_input)
	add_child(_canvas)

	var header := VBoxContainer.new()
	header.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	header.grow_horizontal = Control.GROW_DIRECTION_BOTH
	header.offset_top = 10
	header.add_theme_constant_override("separation", 0)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)
	var title := Label.new()
	title.text = "PUERTO GHETTO · 1980"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.label_settings = _label_settings(30, Color(1.0, 0.45, 0.75))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(title)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.label_settings = _label_settings(18, TEXT_COLOR)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_info)

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -12
	bar.add_theme_constant_override("separation", 14)
	add_child(bar)
	bar.add_child(_button("−", func() -> void: _zoom_at(size * 0.5, 1.0 / 1.6)))
	bar.add_child(_button("+", func() -> void: _zoom_at(size * 0.5, 1.6)))
	bar.add_child(_button("Moi", _center_on_player))
	_clear_button = _button("Effacer l'itinéraire", func() -> void: world.gps.clear())
	bar.add_child(_clear_button)
	bar.add_child(_button("Légende", toggle_legend))
	bar.add_child(_button("Retour", close))
	legend = MapLegend.new()
	legend.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	legend.size = MapLegend.panel_size()
	legend.offset_left = -MapLegend.panel_size().x - 12.0
	legend.offset_right = -12.0
	legend.offset_top = 70.0
	legend.offset_bottom = 70.0 + MapLegend.panel_size().y
	add_child(legend)
	EventBus.gps_changed.connect(_refresh_info)


## Ouvre ou ferme la légende (bouton « Légende »).
func toggle_legend() -> void:
	legend.toggle()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _canvas:
		_zoom = maxf(_zoom, _min_zoom())
		_clamp_view()


func open() -> void:
	if visible:
		return
	visible = true
	get_tree().paused = true
	_touches.clear()
	_fit()
	if Interiors.inside and Interiors.here != null:
		# Dans un intérieur : le plan de l'étage, en grand.
		var p := world.player.global_position
		_zoom = INDOOR_ZOOM * 0.6
		_view_center = Vector2(p.x, p.z)
		_clamp_view()
	_refresh_info()


func close() -> void:
	if not visible:
		return
	visible = false
	legend.visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"map") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


# --- Vue -----------------------------------------------------------------------

func _min_zoom() -> float:
	var area := Vector2(size.x, size.y - BAR_HEIGHT)
	var island := world.map_painter.size_m
	return minf(area.x / island.x, area.y / island.y) * 0.98


func _max_zoom() -> float:
	return INDOOR_ZOOM if Interiors.inside else MAX_ZOOM


func _fit() -> void:
	_zoom = _min_zoom()
	_view_center = world.map_painter.origin + world.map_painter.size_m * 0.5
	_clamp_view()


func _center_on_player() -> void:
	var p := world.actor().global_position
	_zoom = maxf(_zoom, 0.8)
	_view_center = Vector2(p.x, p.z)
	_clamp_view()


func _screen_center() -> Vector2:
	return Vector2(size.x * 0.5, (size.y - BAR_HEIGHT) * 0.5)


func to_screen(w: Vector2) -> Vector2:
	return (w - _view_center) * _zoom + _screen_center()


func to_world(s: Vector2) -> Vector2:
	return (s - _screen_center()) / _zoom + _view_center


func _zoom_at(screen_point: Vector2, factor: float) -> void:
	var anchor := to_world(screen_point)
	_zoom = clampf(_zoom * factor, _min_zoom(), _max_zoom())
	# Le point sous le doigt reste sous le doigt.
	_view_center += anchor - to_world(screen_point)
	_clamp_view()


func _pan(screen_delta: Vector2) -> void:
	_view_center -= screen_delta / _zoom
	_clamp_view()


func _clamp_view() -> void:
	var lo := world.map_painter.origin
	var hi := lo + world.map_painter.size_m
	_view_center = _view_center.clamp(lo, hi)
	_canvas.queue_redraw()


# --- Entrées ---------------------------------------------------------------------

func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		_on_mouse_button(event)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if _mouse_down:
			_pan(event.relative)
			if event.position.distance_to(_press_pos) > TAP_MOVE:
				_moved = true


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_begin_press(event.position)
		else:
			_multi = true
	else:
		_touches.erase(event.index)
		if _touches.is_empty():
			_end_press(event.position)


func _on_drag(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		return
	if _touches.size() >= 2:
		var ids := _touches.keys()
		var other: Vector2 = _touches[ids[0] if ids[0] != event.index else ids[1]]
		var before: Vector2 = _touches[event.index]
		var old_dist := before.distance_to(other)
		var new_dist := event.position.distance_to(other)
		var mid := (event.position + other) * 0.5
		if old_dist > 1.0:
			_zoom_at(mid, new_dist / old_dist)
		_pan(event.relative * 0.5)
	else:
		_pan(event.relative)
	_touches[event.index] = event.position
	if event.position.distance_to(_press_pos) > TAP_MOVE:
		_moved = true


func _on_mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				_zoom_at(event.position, 1.15)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_zoom_at(event.position, 1.0 / 1.15)
		MOUSE_BUTTON_LEFT:
			_mouse_down = event.pressed
			if event.pressed:
				_begin_press(event.position)
			else:
				_end_press(event.position)


func _begin_press(at: Vector2) -> void:
	_press_pos = at
	_press_time = Time.get_ticks_msec()
	_moved = false
	_multi = false


func _end_press(at: Vector2) -> void:
	var quick := Time.get_ticks_msec() - _press_time < TAP_TIME * 1000.0
	if quick and not _moved and not _multi:
		_tap(at)


func _tap(at: Vector2) -> void:
	var gps := world.gps
	if gps.has_target() and to_screen(gps.target).distance_to(at) < 28.0:
		gps.clear()
		return
	var w := to_world(at)
	if not world.map.is_land(w.x, w.y):
		EventBus.toast_requested.emit("Pas de route sur l'eau. Pas encore.")
		return
	gps.set_target(w)
	_canvas.queue_redraw()


func _refresh_info() -> void:
	if not is_instance_valid(_info):
		return
	var gps := world.gps
	_clear_button.disabled = not gps.has_target()
	if gps.has_target():
		_info.text = "Destination : %.1f km par la route" % (gps.remaining() / 1000.0)
	else:
		_info.text = "Touchez la carte pour choisir une destination."
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


# --- Dessin --------------------------------------------------------------------------

func _draw_map() -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	var painter := world.map_painter
	var rect := Rect2(to_screen(painter.origin), painter.size_m * _zoom)
	_canvas.draw_texture_rect(world.map_texture, rect, false)
	_draw_turfs()
	_draw_search_zone()
	var font := ThemeDB.fallback_font
	var gps := world.gps
	if gps.route.size() >= 2:
		var pts := PackedVector2Array()
		for p in gps.route:
			pts.append(to_screen(p))
		_canvas.draw_polyline(pts, OUTLINE, 9.0, true)
		_canvas.draw_polyline(pts, ROUTE_COLOR, 5.0, true)
	for l in world.map.landmarks:
		var lp: Vector3 = l["position"]
		var at := to_screen(Vector2(lp.x, lp.z))
		var home: bool = l["name"] == IslandWorld.SPAWN
		var svc := _service_named(l["name"])
		if svc:
			Radar.draw_service(_canvas, at, svc.kind, 1.1)
		else:
			_canvas.draw_circle(at, 7.0, OUTLINE)
			_canvas.draw_circle(at, 5.0, HOME_COLOR if home else Color(1.0, 0.85, 0.3))
		# Les noms des bâtiments publics n'apparaissent qu'en zoomant.
		if svc and LandmarkModel.has_kind(svc.kind) and _zoom < NAMES_ZOOM:
			continue
		var text: String = l["name"]
		var pos := at + Vector2(15.0 if svc else 10.0, 6.0)
		_canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, OUTLINE)
		_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, TEXT_COLOR)
	# Départs des courses en mer et dans les airs : un damier.
	for race in Race.all:
		var label := race.map_label()
		var start := race.start_point()
		if label.is_empty() or start == Vector3.INF:
			continue
		var at := to_screen(Vector2(start.x, start.z))
		_canvas.draw_rect(Rect2(at - Vector2(8, 8), Vector2(16, 16)), OUTLINE)
		for k in 4:
			_canvas.draw_rect(Rect2(at - Vector2(6, 6) + Vector2(k % 2, k / 2) * 6.0, Vector2(6, 6)),
					Color.WHITE if (k % 2 + k / 2) % 2 == 0 else Color(0.1, 0.1, 0.1))
		# Sous le damier, centré : un lieu voisin (l'aérodrome) a son nom à droite.
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var pos := at + Vector2(-width * 0.5, 28.0)
		_canvas.draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, OUTLINE)
		_canvas.draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, TEXT_COLOR)
	for shop in world.map.shops:
		Radar.draw_shop(_canvas, to_screen(Vector2(shop.position.x, shop.position.z)), shop, 1.1)
	for spot in world.map.helipads + world.map.aircraft_spots:
		Radar.draw_aircraft_icon(_canvas, to_screen(Vector2(spot["position"].x, spot["position"].z)), 1.0)
	_draw_businesses(font)
	_draw_garage(font)
	# Donneurs déjà vus : vifs s'ils ont une mission, pâles sinon.
	if world.missions:
		for g: MissionGiver in world.missions.givers.values():
			if g.discovered:
				var gp := to_screen(Vector2(g.global_position.x, g.global_position.z))
				Radar.draw_giver(_canvas, gp, g.color, 1.2, 1.0 if g.available else 0.45)
				if _zoom >= NAMES_ZOOM:
					_canvas.draw_string_outline(font, gp + Vector2(16, 6), g.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, OUTLINE)
					_canvas.draw_string(font, gp + Vector2(16, 6), g.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, g.color)
	if gps.has_target():
		var t := to_screen(gps.target)
		var diamond := PackedVector2Array([t + Vector2(0, -14), t + Vector2(11, 0), t + Vector2(0, 14), t + Vector2(-11, 0)])
		_canvas.draw_colored_polygon(diamond, OUTLINE)
		_canvas.draw_colored_polygon(PackedVector2Array([t + Vector2(0, -10), t + Vector2(7, 0), t + Vector2(0, 10), t + Vector2(-7, 0)]), ROUTE_COLOR)
	if Interiors.inside and Interiors.here != null:
		_draw_floor_plan(Interiors.here, font)
	_draw_player()


## Couche « Affaires » (Les Affaires 1/6) : un dollar rose sur ce qui est à
## elle (et ce qui attend dans la caisse), barré sur ce qui est à vendre.
func _draw_businesses(font: Font) -> void:
	if world.businesses == null:
		return
	for b in world.businesses.list:
		var c: Vector3 = world.businesses.counters.get(b.id, Vector3.INF)
		if c == Vector3.INF:
			continue
		var at := to_screen(Vector2(c.x, c.z)) + Vector2(14, -14)
		var mine := Businesses.owns(b.id)
		Radar.draw_dollar(_canvas, at, mine, 1.1)
		var cash := Businesses.cash_in(b.id)
		if mine and cash > 0:
			var text := "%d $" % cash
			_canvas.draw_string_outline(font, at + Vector2(13, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, OUTLINE)
			_canvas.draw_string(font, at + Vector2(13, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Businesses.PINK)


## Le garage de la planque (Retours 2/5) : un carré orange à l'anneau, le
## nombre de voitures rangées à côté.
func _draw_garage(font: Font) -> void:
	var garage := world.garage
	if garage == null or garage.slots.is_empty():
		return
	var at := to_screen(Vector2(garage.bay.origin.x, garage.bay.origin.z)) + Vector2(-16, 16)
	MapLegend.draw_stored_car(_canvas, at, 1.1)
	var stored := Garage.records().size()
	if stored > 0:
		var text := "%d/%d" % [stored, mini(Garage.capacity(), garage.slots.size())]
		_canvas.draw_string_outline(font, at + Vector2(-14 - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, OUTLINE)
		_canvas.draw_string(font, at + Vector2(-14 - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Garage.BAY_COLOR)


## Couche « Territoires » (Les Affaires 3/6) : les secteurs aux couleurs de
## leur bande (bleu Requins, turquoise Barracudas, rose à elle), leur nom en
## zoomant.
func _draw_turfs() -> void:
	if world.turf == null:
		return
	var font := ThemeDB.fallback_font
	for n in Turf.count():
		var r := Turf.rect(n)
		var color: Color = Turf.COLORS[Turf.gang_of(n)]
		var screen := Rect2(to_screen(r.position), r.size * _zoom)
		_canvas.draw_rect(screen, Color(color, 0.16))
		_canvas.draw_rect(screen, Color(color, 0.7), false, 2.0)
		if _zoom < NAMES_ZOOM:
			continue
		var text := Turf.turf_name(n)
		var pos := screen.position + Vector2(6, 20)
		_canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, OUTLINE)
		_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color.lightened(0.35))


## Dans un intérieur : les pièces de l'étage où elle est, avec leurs noms.
func _draw_floor_plan(it: Interior, font: Font) -> void:
	var local := it.to_local_point(world.player.global_position)
	var level := it.plan.floor_index(local.y)
	var current := it.plan.room_at(local)
	var named := {}
	for room: Array in it.room_polygons(level):
		var pts := PackedVector2Array()
		for w: Vector2 in (room[1] as PackedVector2Array):
			pts.append(to_screen(w))
		_canvas.draw_colored_polygon(pts, Radar.PLAN_HERE if room[0] == current else Radar.PLAN_ROOM)
		var closed := pts.duplicate()
		closed.append(pts[0])
		_canvas.draw_polyline(closed, Radar.PLAN_WALL, 3.0)
		var text: String = room[0]
		if _zoom >= 4.0 and not named.has(text):
			named[text] = true
			var mid := (pts[0] + pts[2]) * 0.5
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			_canvas.draw_string_outline(font, mid - Vector2(width * 0.5, -6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, OUTLINE)
			_canvas.draw_string(font, mid - Vector2(width * 0.5, -6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TEXT_COLOR)


func _service_named(landmark_name: String) -> IslandMap.Service:
	for svc in world.map.services:
		if svc.name == landmark_name:
			return svc
	return null


## Zone de recherche de la police (rouge et bleu) et témoins qui appellent.
func _draw_search_zone() -> void:
	var wanted := GameState.wanted
	if wanted.is_wanted():
		var zc := to_screen(Vector2(wanted.zone_center.x, wanted.zone_center.z))
		var color := Color(1.0, 0.12, 0.18)
		var radius := wanted.zone_radius * _zoom
		_canvas.draw_circle(zc, radius, Color(color, 0.25))
		_canvas.draw_arc(zc, radius, 0.0, TAU, 64, color, 3.0, true)
	if world.police:
		for caller: Array in world.police.callers():
			var at: Vector3 = caller[0]
			Radar.draw_caller(_canvas, to_screen(Vector2(at.x, at.z)), 1.3)


func _draw_player() -> void:
	var actor := world.actor()
	var p := actor.global_position
	var c := to_screen(Vector2(p.x, p.z))
	var f3 := -actor.global_basis.z
	var dir := Vector2(f3.x, f3.z)
	dir = dir.normalized() if dir.length_squared() > 1e-4 else Vector2(0, -1)
	var side := Vector2(-dir.y, dir.x)
	_canvas.draw_colored_polygon(PackedVector2Array([c + dir * 17.0, c - dir * 11.0 + side * 12.5, c - dir * 4.0, c - dir * 11.0 - side * 12.5]), OUTLINE)
	_canvas.draw_colored_polygon(PackedVector2Array([c + dir * 13.0, c - dir * 8.0 + side * 9.5, c - dir * 4.0, c - dir * 8.0 - side * 9.5]), Color.WHITE)


# --- Utilitaires -------------------------------------------------------------------

func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(96, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(action)
	return b


static func _label_settings(font_size: int, color: Color) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font_size = font_size
	ls.font_color = color
	ls.outline_size = 6
	ls.outline_color = Color(0.05, 0.03, 0.08)
	return ls
