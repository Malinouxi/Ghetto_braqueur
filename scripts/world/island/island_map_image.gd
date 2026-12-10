class_name IslandMapImage
extends RefCounted
## Dessine la carte de l'île (radar et carte plein écran) à partir des données
## générées : couleur des quartiers avec relief ombré, mer plus sombre au
## large, sable, bâtiments, puis routes cerclées de sombre.
##
## Tout est calculé sur des Image (pas de rendu GPU) : on peut donc le faire
## dans un autre fil pendant l'écran de chargement, via `paint()`.

## Mètres par pixel de l'image finale.
const METERS_PER_PIXEL := 2.0
const SEA_SHALLOW := Color(0.36, 0.72, 0.78)
const SEA_DEEP := Color(0.1, 0.22, 0.42)
const SAND := Color(0.93, 0.85, 0.62)
const ASPHALT := Color(0.9, 0.9, 0.86)
const AVENUE := Color(1.0, 0.92, 0.62)
const DIRT := Color(0.78, 0.62, 0.42)
const OUTLINE := Color(0.15, 0.13, 0.17)
## Direction de la lumière du relief ombré (venant du nord-ouest, comme sur
## les cartes papier).
const LIGHT := Vector3(-0.6, 0.7, -0.4)

var map: IslandMap
var image: Image
## Origine (m) et taille (m) couvertes par l'image.
var origin := Vector2.ZERO
var size_m := Vector2.ZERO


func _init(island: IslandMap) -> void:
	map = island
	origin = map.origin
	size_m = map.size_meters()


func paint() -> void:
	var base := _paint_ground()
	var px := Vector2i(roundi(size_m.x / METERS_PER_PIXEL), roundi(size_m.y / METERS_PER_PIXEL))
	base.resize(px.x, px.y, Image.INTERPOLATE_BILINEAR)
	image = base
	_paint_buildings()
	_paint_roads()


## Position monde (x, z) → pixel de l'image.
func to_pixel(world: Vector2) -> Vector2:
	return (world - origin) / METERS_PER_PIXEL


## Une couleur par sommet de la grille, avec relief ombré.
func _paint_ground() -> Image:
	var w := map.width
	var d := map.depth
	var img := Image.create_empty(w, d, false, Image.FORMAT_RGB8)
	var light := LIGHT.normalized()
	for j in d:
		for i in w:
			var k := j * w + i
			var c := map.coast[k]
			var col: Color
			if c <= 0.0:
				col = SEA_SHALLOW.lerp(SEA_DEEP, clampf(-c / 160.0, 0.0, 1.0))
			else:
				var zone := map.zones[map.zone_ids[k] - 1]
				col = zone.map_color
				if map.surfaces[k] == Surfaces.Type.SAND:
					col = SAND
				var dx := map.heights[mini(k + 1, w * d - 1)] - map.heights[maxi(k - 1, 0)]
				var dz := map.heights[mini(k + w, w * d - 1)] - map.heights[maxi(k - w, 0)]
				var n := Vector3(-dx, 2.0 * map.cell, -dz).normalized()
				var shade := clampf(n.dot(light) / light.y, 0.55, 1.25)
				col = Color(col.r * shade, col.g * shade, col.b * shade)
			img.set_pixel(i, j, col)
	return img


func _paint_buildings() -> void:
	# Parkings : de l'asphalte, sous les bâtiments.
	for lot in map.lots:
		_paint_rect(Vector2(lot.position.x, lot.position.z), lot.yaw, lot.size, Color(0.42, 0.42, 0.44))
	for b in map.buildings:
		var zone := map.zones[b.zone_index - 1]
		_paint_rect(Vector2(b.position.x, b.position.z), b.yaw, Vector2(b.size.x, b.size.z), zone.map_color.darkened(0.35))
	# Bâtiments publics : la cour plus claire, le bâtiment comme les autres.
	for svc in map.services:
		var zone := map.zones[svc.zone_index - 1]
		var size := ServiceModel.size_of(svc.kind)
		var at := Vector2(svc.position.x, svc.position.z)
		_paint_rect(at, svc.yaw, Vector2(size.x, size.z), zone.map_color.darkened(0.15))
		var fz := ServiceModel.facade_z(svc.kind)
		if fz > -size.z * 0.5 + 0.5:
			var depth := size.z * 0.5 - fz
			var mid := Basis(Vector3.UP, svc.yaw) * Vector3(0, 0, (fz + size.z * 0.5) * 0.5)
			_paint_rect(at + Vector2(mid.x, mid.z), svc.yaw, Vector2(size.x, depth), zone.map_color.darkened(0.35))


## Rectangle (x, z) tourné de `yaw`, de taille `size` (m), sur la carte.
func _paint_rect(at: Vector2, yaw: float, size: Vector2, col: Color) -> void:
	var axis_x := Vector2(cos(yaw), -sin(yaw))
	var axis_z := Vector2(sin(yaw), cos(yaw))
	var half := size * 0.5 / METERS_PER_PIXEL
	var center := to_pixel(at)
	var reach := ceili(half.length())
	for py in range(floori(center.y) - reach, floori(center.y) + reach + 1):
		for px in range(floori(center.x) - reach, floori(center.x) + reach + 1):
			if px < 0 or py < 0 or px >= image.get_width() or py >= image.get_height():
				continue
			var rel := Vector2(px + 0.5, py + 0.5) - center
			if absf(rel.dot(axis_x)) <= half.x and absf(rel.dot(axis_z)) <= half.y:
				image.set_pixel(px, py, col)


## Deux passes : d'abord le contour sombre de toutes les routes, puis le
## remplissage, pour que les carrefours se fondent proprement.
func _paint_roads() -> void:
	for pass_index in 2:
		for road in map.roads:
			var width_px := maxf(road.half_width * 2.0 / METERS_PER_PIXEL, 2.0)
			var col := _road_color(road)
			if pass_index == 0:
				width_px += 2.0
				col = OUTLINE
			var r := Vector2(width_px, width_px)
			var pts := road.points
			for i in range(1, pts.size()):
				var a := to_pixel(Vector2(pts[i - 1].x, pts[i - 1].z))
				var b := to_pixel(Vector2(pts[i].x, pts[i].z))
				var steps := maxi(ceili(a.distance_to(b)), 1)
				for s in steps + 1:
					var p := a.lerp(b, float(s) / steps) - r * 0.5
					image.fill_rect(Rect2i(Vector2i(p.round()), Vector2i(r.round())), col)


static func _road_color(road: IslandMap.Road) -> Color:
	if road.surface == Surfaces.Type.DIRT:
		return DIRT
	if road.type == &"avenue":
		return AVENUE
	return ASPHALT
