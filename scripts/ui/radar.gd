class_name Radar
extends Control
## Radar rond en haut à gauche : la carte tourne avec la caméra, l'héroïne est
## au centre (flèche), l'itinéraire GPS est en rose, la planque et la
## destination restent accrochées au bord quand elles sont loin.
## Le zoom s'élargit avec la vitesse. Toucher le radar ouvre la carte.
## Recherchée par la police : zone de recherche en rouge et bleu, témoins qui
## courent appeler en points jaunes. Voitures de police (carrés) et policiers
## à pied (points) en bleu, qui clignotent en rouge pendant une poursuite.

const SIZE := 220.0
const MARGIN := 14.0
const RADIUS_FOOT := 110.0
const RADIUS_FAST := 280.0
const INNER := 0.9
const ROUTE_COLOR := Color(1.0, 0.25, 0.75)
const ARROW_COLOR := Color(1, 1, 1)
const OUTLINE := Color(0.05, 0.03, 0.08)
const HOME_COLOR := Color(0.3, 0.95, 0.5)
const NORTH_COLOR := Color(1.0, 0.85, 0.3)
const CALLER_COLOR := Color(1.0, 0.84, 0.15)
## Cabine qui sonne (Cabines 1/6).
const PHONE_COLOR := Color(0.96, 0.96, 0.92)
const POLICE_BLUE := Color(0.3, 0.55, 1.0)
const POLICE_RED := Color(1.0, 0.2, 0.2)
## Plan d'un intérieur (jalon « Intérieurs ») : rayon montré (m) et couleurs.
const RADIUS_INDOORS := 24.0
const PLAN_BACK := Color(0.06, 0.05, 0.1, 0.92)
const PLAN_ROOM := Color(0.25, 0.22, 0.35)
const PLAN_HERE := Color(0.45, 0.38, 0.6)
const PLAN_WALL := Color(0.85, 0.8, 0.95)
## Donneurs de missions : montrés à moins de cette distance (m), avec un fondu.
const GIVER_RANGE := 250.0
const GIVER_FADE := 50.0

signal opened

## Services montrés sur le radar (les autres seulement sur la carte).
const RADAR_SERVICES: Array[StringName] = [&"commissariat", &"hopital", &"garage"]
## Couleur de l'icône des bâtiments publics et industriels.
const SERVICE_COLORS := {
	&"mairie": Color(0.95, 0.78, 0.3), &"eglise": Color(0.7, 0.5, 0.9), &"caserne": Color(0.9, 0.2, 0.15),
	&"poste": Color(1.0, 0.85, 0.15), &"ecole": Color(0.3, 0.75, 0.4), &"garage": Color(1.0, 0.55, 0.1),
	&"casse": Color(0.62, 0.42, 0.26), &"dechetterie": Color(0.35, 0.7, 0.35), &"entrepot": Color(0.6, 0.62, 0.66),
	&"hangar": Color(0.5, 0.7, 0.95),
	&"arcade": Color(0.3, 1.0, 0.85), &"videoclub": Color(0.95, 0.8, 0.3), &"disco": Color(1.0, 0.4, 0.85),
	&"foodtruck": Color(0.9, 0.3, 0.2), &"musee": Color(0.85, 0.6, 0.3),
	&"base_militaire": Color(0.5, 0.6, 0.3),
}

var world: IslandWorld
var radius_m := RADIUS_FOOT

var _map_rect: ColorRect
var _overlay: Control
var _material: ShaderMaterial
var _right := Vector2.RIGHT
var _down := Vector2.DOWN
var _center := Vector2.ZERO


func setup(island: IslandWorld) -> void:
	world = island
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	position = Vector2(MARGIN, MARGIN)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(TouchControls.BLOCKER_GROUP)

	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/radar.gdshader")
	_material.set_shader_parameter(&"map_texture", world.map_texture)
	_material.set_shader_parameter(&"map_origin", world.map_painter.origin)
	_material.set_shader_parameter(&"map_size", world.map_painter.size_m)
	_material.set_shader_parameter(&"inner", INNER)
	_map_rect = ColorRect.new()
	_map_rect.material = _material
	_map_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map_rect)

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


func _process(delta: float) -> void:
	if world == null or not world.is_ready:
		return
	var actor := world.actor()
	var p := actor.global_position
	_center = Vector2(p.x, p.z)
	var angle := world.player.camera_rig.yaw
	_right = Vector2(cos(angle), -sin(angle))
	_down = Vector2(sin(angle), cos(angle))
	var target_radius := RADIUS_FOOT
	var indoors := Interiors.inside and Interiors.here != null
	_map_rect.visible = not indoors
	if indoors:
		target_radius = RADIUS_INDOORS
	elif world.player.vehicle:
		target_radius = lerpf(RADIUS_FOOT * 1.2, RADIUS_FAST, clampf(world.player.vehicle.get_speed_kmh() / 140.0, 0.0, 1.0))
	radius_m = lerpf(radius_m, target_radius, 1.0 - exp(-1.5 * delta))
	_material.set_shader_parameter(&"center", _center)
	_material.set_shader_parameter(&"angle", angle)
	_material.set_shader_parameter(&"radius_m", radius_m)
	var wanted := GameState.wanted
	_material.set_shader_parameter(&"zone_radius", wanted.zone_radius if wanted.is_wanted() else 0.0)
	_material.set_shader_parameter(&"zone_center", Vector2(wanted.zone_center.x, wanted.zone_center.z))
	# Gyrophare : rouge, puis bleu.
	_material.set_shader_parameter(&"zone_blink", float(int(Time.get_ticks_msec() / 400) % 2))
	_overlay.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		opened.emit()


## Position monde (x, z) → point du radar (pixels, origine au centre).
func to_radar(world_xz: Vector2) -> Vector2:
	var d := world_xz - _center
	return Vector2(d.dot(_right), d.dot(_down)) * (_inner_radius() / radius_m)


func _inner_radius() -> float:
	return SIZE * 0.5 * INNER


func _draw_overlay() -> void:
	var c := Vector2(SIZE, SIZE) * 0.5
	var r := _inner_radius()
	if Interiors.inside and Interiors.here != null:
		_draw_floor_plan(c, r, Interiors.here)
		_draw_player_arrow(c)
		return
	_draw_route(c, r)
	# Nord, sur l'anneau.
	var north := Vector2(-_right.y, -_down.y).normalized()
	var font := ThemeDB.fallback_font
	var np := c + north * (SIZE * 0.5 - 11.0)
	_overlay.draw_circle(np, 10.0, OUTLINE)
	_overlay.draw_string(font, np + Vector2(-5.5, 6.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, NORTH_COLOR)
	# Planque.
	var home := world.map.landmark(IslandWorld.SPAWN)
	if not home.is_empty():
		var hp: Vector3 = home["position"]
		_draw_icon(c, r, to_radar(Vector2(hp.x, hp.z)), HOME_COLOR, true)
	# Boutiques proches (pas accrochées au bord : on ne les voit que de près).
	for shop in world.map.shops:
		var sp := to_radar(Vector2(shop.position.x, shop.position.z))
		if sp.length() < r - 8.0:
			draw_shop(_overlay, c + sp, shop, 0.85)
	for svc in world.map.services:
		if not RADAR_SERVICES.has(svc.kind):
			continue
		var vp := to_radar(Vector2(svc.position.x, svc.position.z))
		if vp.length() < r - 8.0:
			draw_service(_overlay, c + vp, svc.kind, 0.85)
	for spot in world.map.aircraft_spots:
		var ap := to_radar(Vector2(spot["position"].x, spot["position"].z))
		if ap.length() < r - 8.0:
			draw_aircraft_icon(_overlay, c + ap, 0.85)
	_draw_police(c, r)
	# Témoins qui courent appeler la police (clignotent).
	if world.police and int(Time.get_ticks_msec() / 250) % 2 == 0:
		for caller: Array in world.police.callers():
			var at: Vector3 = caller[0]
			var cp := to_radar(Vector2(at.x, at.z))
			if cp.length() < r - 6.0:
				draw_caller(_overlay, c + cp, 1.0)
	_draw_givers(c, r)
	# Une cabine qui sonne (Cabines 1/6) : un combiné qui clignote.
	var calls := PayphoneCalls.current
	if calls and calls.ringing >= 0 and int(Time.get_ticks_msec() / 220) % 3 != 0:
		var at := calls.ringing_position()
		var bp := to_radar(Vector2(at.x, at.z))
		if bp.length() > r - 8.0:
			bp = bp.normalized() * (r - 8.0)
		draw_phone(_overlay, c + bp, 0.9)
	# Destination GPS.
	if world.gps.has_target():
		_draw_icon(c, r, to_radar(world.gps.target), ROUTE_COLOR, false)
	_draw_player_arrow(c)


## Dans un intérieur : le plan de l'étage où elle est (pièces, celle où elle
## est en clair), son nom et l'étage.
func _draw_floor_plan(c: Vector2, r: float, it: Interior) -> void:
	_overlay.draw_circle(c, r, PLAN_BACK)
	var p := world.player.global_position
	var local := it.to_local_point(p)
	var level := it.plan.floor_index(local.y)
	var current := it.plan.room_at(local)
	var font := ThemeDB.fallback_font
	var disc := PackedVector2Array()
	for i in 32:
		disc.append(c + Vector2.from_angle(TAU * i / 32.0) * r)
	for room: Array in it.room_polygons(level):
		var pts := PackedVector2Array()
		for w: Vector2 in (room[1] as PackedVector2Array):
			pts.append(c + to_radar(w))
		# Rogné au disque du radar.
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(pts, disc):
			_overlay.draw_colored_polygon(piece, PLAN_HERE if room[0] == current else PLAN_ROOM)
			var closed := piece.duplicate()
			closed.append(piece[0])
			_overlay.draw_polyline(closed, PLAN_WALL, 2.0)
	# Portes de sortie de cet étage.
	for d: Dictionary in it.doors:
		var e: Vector3 = d["inside"]
		if it.plan.floor_index(it.to_local_point(e).y) == level:
			_draw_icon(c, r, to_radar(Vector2(e.x, e.z)), HOME_COLOR, false)
	var floors := it.plan.floors().size()
	var text := it.plan.title
	if floors > 1:
		text += " · " + it.plan.floor_name(level)
	_overlay.draw_string(font, Vector2(0.0, SIZE - 30.0), text, HORIZONTAL_ALIGNMENT_CENTER, SIZE, 14, NORTH_COLOR)
	if not current.is_empty():
		_overlay.draw_string(font, Vector2(0.0, SIZE - 14.0), current, HORIZONTAL_ALIGNMENT_CENTER, SIZE, 13, ARROW_COLOR)


func _draw_route(c: Vector2, r: float) -> void:
	var route := world.gps.route
	if route.size() < 2:
		return
	var run := PackedVector2Array()
	var prev := to_radar(route[0])
	for i in range(1, route.size()):
		var cur := to_radar(route[i])
		var a_in := prev.length() <= r
		var b_in := cur.length() <= r
		if a_in and b_in:
			if run.is_empty():
				run.append(c + prev)
			run.append(c + cur)
		else:
			var hits := _circle_hits(prev, cur, r)
			if a_in:
				if run.is_empty():
					run.append(c + prev)
				run.append(c + (hits[0] if hits.size() > 0 else prev))
				_flush(run)
				run.clear()
			elif b_in:
				run.append(c + (hits[0] if hits.size() > 0 else cur))
				run.append(c + cur)
			elif hits.size() == 2:
				_overlay.draw_line(c + hits[0], c + hits[1], ROUTE_COLOR, 5.0, true)
		prev = cur
	_flush(run)


## Trace un morceau d'itinéraire (le tableau est copié : à vider par l'appelant).
func _flush(run: PackedVector2Array) -> void:
	if run.size() >= 2:
		_overlay.draw_polyline(run, ROUTE_COLOR, 5.0, true)


## Points où le segment [a, b] traverse le cercle de rayon r (centre 0).
static func _circle_hits(a: Vector2, b: Vector2, r: float) -> PackedVector2Array:
	var hits := PackedVector2Array()
	var d := b - a
	var qa := d.dot(d)
	if qa < 1e-6:
		return hits
	var qb := 2.0 * a.dot(d)
	var qc := a.dot(a) - r * r
	var disc := qb * qb - 4.0 * qa * qc
	if disc < 0.0:
		return hits
	var s := sqrt(disc)
	for t: float in [(-qb - s) / (2.0 * qa), (-qb + s) / (2.0 * qa)]:
		if t >= 0.0 and t <= 1.0:
			hits.append(a + d * t)
	return hits


## Icône d'une boutique de l'île : pistolet pour le marchand d'armes, sinon
## sac de courses ou hamburger.
static func draw_shop(ci: CanvasItem, at: Vector2, shop: IslandMap.Shop, scale := 1.0) -> void:
	if ShopData.find(shop.id).items.any(func(item: ShopItem) -> bool: return item.weapon != &""):
		draw_gun_icon(ci, at, scale)
	else:
		if shop.kind == ShopModel.CLOTHES:
			draw_shirt_icon(ci, at, scale)
		elif shop.kind == ShopModel.STATION:
			draw_station_icon(ci, at, scale)
		else:
			draw_shop_icon(ci, at, shop.kind == ShopModel.SUPERETTE, scale)


## Témoin qui appelle la police : point jaune cerclé de noir.
## Policiers proches : voitures en carrés, agents à pied en points.
func _draw_police(c: Vector2, r: float) -> void:
	if world.police == null or world.police.units == null:
		return
	var chase := GameState.wanted.is_wanted()
	var flash := int(Time.get_ticks_msec() / 300) % 2 == 0
	var color := POLICE_RED if chase and flash else POLICE_BLUE
	for blip: Array in world.police.units.blips():
		var at: Vector3 = blip[0]
		var p := to_radar(Vector2(at.x, at.z))
		if p.length() > r - 5.0:
			continue
		if blip[1]:
			_overlay.draw_rect(Rect2(c + p - Vector2(5.5, 5.5), Vector2(11, 11)), OUTLINE)
			_overlay.draw_rect(Rect2(c + p - Vector2(4, 4), Vector2(8, 8)), color)
		else:
			_overlay.draw_circle(c + p, 4.5, OUTLINE)
			_overlay.draw_circle(c + p, 3.0, color)


## Commissariat (insigne bleu) ou hôpital (croix rouge).
static func draw_service(ci: CanvasItem, at: Vector2, kind: StringName, scale := 1.0) -> void:
	var r := 9.5 * scale
	ci.draw_circle(at, r + 2.0, OUTLINE)
	if LandmarkModel.has_kind(kind):
		# Bâtiment public ou industriel : un rond de sa couleur, un carré blanc.
		ci.draw_circle(at, r, SERVICE_COLORS.get(kind, Color(0.7, 0.7, 0.7)))
		ci.draw_rect(Rect2(at - Vector2(3.0, 3.0) * scale, Vector2(6.0, 6.0) * scale), Color(1, 1, 1))
	elif kind == ServiceModel.HOPITAL:
		ci.draw_circle(at, r, Color(0.97, 0.97, 0.97))
		ci.draw_rect(Rect2(at - Vector2(5.5, 1.8) * scale, Vector2(11.0, 3.6) * scale), Color(0.9, 0.1, 0.1))
		ci.draw_rect(Rect2(at - Vector2(1.8, 5.5) * scale, Vector2(3.6, 11.0) * scale), Color(0.9, 0.1, 0.1))
	else:
		ci.draw_circle(at, r, Color(0.15, 0.3, 0.75))
		ci.draw_colored_polygon(WantedHud.star_points(at, 6.5 * scale), Color(1.0, 0.85, 0.3))


## Un business (Les Affaires 1/6) : un dollar sur un rond rose s'il est à
## elle, gris et barré s'il est à vendre.
static func draw_dollar(ci: CanvasItem, at: Vector2, mine: bool, scale := 1.0) -> void:
	var r := 8.0 * scale
	ci.draw_circle(at, r + 2.0, OUTLINE)
	ci.draw_circle(at, r, Businesses.PINK if mine else Color(0.45, 0.45, 0.48))
	var font := ThemeDB.fallback_font
	var size := int(15 * scale)
	var w := font.get_string_size("$", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(font, at + Vector2(-w * 0.5, size * 0.36), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1))
	if not mine:
		ci.draw_line(at + Vector2(-r, r) * 0.75, at + Vector2(r, -r) * 0.75, Color(0.9, 0.15, 0.15), 2.5 * scale)


## Une cabine qui sonne : un combiné noir sur un rond blanc.
static func draw_phone(ci: CanvasItem, at: Vector2, scale := 1.0) -> void:
	var r := 9.0 * scale
	ci.draw_circle(at, r + 2.0, OUTLINE)
	ci.draw_circle(at, r, PHONE_COLOR)
	ci.draw_line(at + Vector2(-4.5, 2.5) * scale, at + Vector2(4.5, 2.5) * scale, OUTLINE, 2.4 * scale)
	ci.draw_circle(at + Vector2(-4.5, 1.2) * scale, 2.4 * scale, OUTLINE)
	ci.draw_circle(at + Vector2(4.5, 1.2) * scale, 2.4 * scale, OUTLINE)
	ci.draw_arc(at + Vector2(0.0, 2.0) * scale, 5.0 * scale, PI * 1.05, PI * 1.95, 8, OUTLINE, 2.0 * scale)


static func draw_caller(ci: CanvasItem, at: Vector2, scale := 1.0) -> void:
	ci.draw_circle(at, 6.5 * scale, OUTLINE)
	ci.draw_circle(at, 4.5 * scale, CALLER_COLOR)


## Icône du marchand d'armes : un pistolet sur fond rouge.
static func draw_gun_icon(ci: CanvasItem, at: Vector2, scale := 1.0) -> void:
	var r := 9.0 * scale
	ci.draw_circle(at, r + 2.0, OUTLINE)
	ci.draw_circle(at, r, Color(1.0, 0.25, 0.2))
	ci.draw_rect(Rect2(at + Vector2(-5.5, -3.5) * scale, Vector2(11.0, 3.5) * scale), OUTLINE)
	ci.draw_colored_polygon(PackedVector2Array([
		at + Vector2(-5.5, -0.5) * scale, at + Vector2(-1.5, -0.5) * scale,
		at + Vector2(-2.5, 5.0) * scale, at + Vector2(-6.0, 5.0) * scale,
	]), OUTLINE)


## Icône de station-service : une pompe sur fond rose.
static func draw_station_icon(ci: CanvasItem, at: Vector2, scale := 1.0) -> void:
	var r := 9.0 * scale
	ci.draw_circle(at, r + 2.0, OUTLINE)
	ci.draw_circle(at, r, Color(1.0, 0.4, 0.65))
	ci.draw_rect(Rect2(at + Vector2(-4.5, -5.0) * scale, Vector2(6.0, 10.0) * scale), OUTLINE)
	ci.draw_rect(Rect2(at + Vector2(-3.3, -3.8) * scale, Vector2(3.6, 2.6) * scale), Color(1.0, 0.85, 0.9))
	ci.draw_line(at + Vector2(1.5, -3.0) * scale, at + Vector2(4.5, -1.0) * scale, OUTLINE, 1.6 * scale)
	ci.draw_line(at + Vector2(4.5, -1.0) * scale, at + Vector2(4.5, 3.5) * scale, OUTLINE, 1.6 * scale)


## Boutique de vêtements : un tee-shirt blanc sur fond violet.
static func draw_shirt_icon(ci: CanvasItem, at: Vector2, scale := 1.0) -> void:
	var r := 9.0 * scale
	ci.draw_circle(at, r + 2.0, OUTLINE)
	ci.draw_circle(at, r, Color(0.72, 0.4, 1.0))
	ci.draw_rect(Rect2(at + Vector2(-3.0, -4.5) * scale, Vector2(6.0, 9.5) * scale), Color.WHITE)
	for side: float in [-1.0, 1.0]:
		ci.draw_line(at + Vector2(side * 2.0, -3.6) * scale, at + Vector2(side * 6.0, -0.8) * scale, Color.WHITE, 2.8 * scale)


## Icône de boutique : sac de courses (supérette) ou hamburger (stand).
## Un appareil qui attend : un petit avion vu de dessus.
static func draw_aircraft_icon(ci: CanvasItem, at: Vector2, scale := 1.0) -> void:
	ci.draw_circle(at, 10.0 * scale, OUTLINE)
	ci.draw_circle(at, 8.5 * scale, Color(0.35, 0.75, 1.0))
	for bar: Rect2 in [Rect2(-1.2, -6.0, 2.4, 12.0), Rect2(-6.0, -2.4, 12.0, 2.6), Rect2(-3.0, 3.6, 6.0, 1.8)]:
		ci.draw_rect(Rect2(at + bar.position * scale, bar.size * scale), Color.WHITE)


static func draw_shop_icon(ci: CanvasItem, at: Vector2, superette: bool, scale := 1.0) -> void:
	var r := 9.0 * scale
	ci.draw_circle(at, r + 2.0, OUTLINE)
	if superette:
		ci.draw_circle(at, r, Color(0.25, 0.95, 0.75))
		var body := Rect2(at + Vector2(-4.5, -2.0) * scale, Vector2(9.0, 7.0) * scale)
		ci.draw_rect(body, OUTLINE)
		ci.draw_arc(at + Vector2(0, -2.0) * scale, 2.8 * scale, PI, TAU, 8, OUTLINE, 1.6 * scale)
	else:
		ci.draw_circle(at, r, Color(1.0, 0.55, 0.15))
		var w := 10.0 * scale
		ci.draw_rect(Rect2(at + Vector2(-w * 0.5, -4.5 * scale), Vector2(w, 3.0 * scale)), Color(1.0, 0.85, 0.45))
		ci.draw_rect(Rect2(at + Vector2(-w * 0.5, -1.2 * scale), Vector2(w, 2.4 * scale)), Color(0.35, 0.15, 0.08))
		ci.draw_rect(Rect2(at + Vector2(-w * 0.5, 1.6 * scale), Vector2(w, 2.6 * scale)), Color(1.0, 0.85, 0.45))


## Donneurs qui ont une mission, à moins de GIVER_RANGE : collés au bord
## quand ils sont hors du radar ; ils apparaissent en fondu.
func _draw_givers(c: Vector2, r: float) -> void:
	if world.missions == null:
		return
	var me := world.actor_position()
	for g: MissionGiver in world.missions.givers.values():
		if not g.available:
			continue
		var distance := g.global_position.distance_to(me)
		if distance > GIVER_RANGE:
			continue
		var p := to_radar(Vector2(g.global_position.x, g.global_position.z))
		if p.length() > r - 8.0:
			p = p.normalized() * (r - 8.0)
		var alpha := clampf((GIVER_RANGE - distance) / GIVER_FADE, 0.0, 1.0)
		draw_giver(_overlay, c + p, g.color, 0.9, alpha)


## Icône d'un donneur de missions : losange à sa couleur, point d'exclamation.
static func draw_giver(ci: CanvasItem, at: Vector2, color: Color, scale := 1.0, alpha := 1.0) -> void:
	var s := 11.0 * scale
	var outline := PackedVector2Array([at + Vector2(0, -s - 3), at + Vector2(s * 0.85 + 3, 0), at + Vector2(0, s + 3), at + Vector2(-s * 0.85 - 3, 0)])
	var fill := PackedVector2Array([at + Vector2(0, -s), at + Vector2(s * 0.85, 0), at + Vector2(0, s), at + Vector2(-s * 0.85, 0)])
	var o := OUTLINE
	o.a *= alpha
	var c := color
	c.a *= alpha
	ci.draw_colored_polygon(outline, o)
	ci.draw_colored_polygon(fill, c)
	ci.draw_rect(Rect2(at + Vector2(-1.4, -6.0) * scale, Vector2(2.8, 7.0) * scale), o)
	ci.draw_rect(Rect2(at + Vector2(-1.4, 2.6) * scale, Vector2(2.8, 2.6) * scale), o)


## Icône ronde ; collée au bord si elle est hors du radar.
func _draw_icon(c: Vector2, r: float, p: Vector2, color: Color, house: bool) -> void:
	if p.length() > r - 6.0:
		p = p.normalized() * (r - 6.0)
	var at := c + p
	_overlay.draw_circle(at, 8.0, OUTLINE)
	_overlay.draw_circle(at, 6.0, color)
	if house:
		_overlay.draw_colored_polygon(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(0, -4), at + Vector2(4, 0)]), OUTLINE)
		_overlay.draw_rect(Rect2(at + Vector2(-2.5, 0), Vector2(5, 3.5)), OUTLINE)


func _draw_player_arrow(c: Vector2) -> void:
	var actor := world.actor()
	var f3 := -actor.global_basis.z
	var f := Vector2(f3.x, f3.z)
	if f.length_squared() < 1e-4:
		f = Vector2(0, -1)
	var dir := Vector2(f.dot(_right), f.dot(_down)).normalized()
	var side := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([c + dir * 11.0, c - dir * 7.0 + side * 8.0, c - dir * 3.0, c - dir * 7.0 - side * 8.0])
	var outline := PackedVector2Array([c + dir * 14.0, c - dir * 9.5 + side * 10.5, c - dir * 3.0, c - dir * 9.5 - side * 10.5])
	_overlay.draw_colored_polygon(outline, OUTLINE)
	_overlay.draw_colored_polygon(pts, ARROW_COLOR)
