class_name InteriorKit
extends RefCounted
## Outils pour construire un intérieur (jalon « Intérieurs ») : planchers,
## murs percés de portes, escaliers, garde-corps, plafonniers, meubles.
## Tout part dans trois MeshKit (couleurs, lumières, verre) et une liste de
## formes de collision, comme les bâtiments de LandmarkModel.
##
## Repère de l'intérieur : plancher du rez-de-chaussée en y = 0, la porte
## d'entrée au milieu du mur z = 0, on entre vers +Z ; x comme le bâtiment
## (le long de la rue).
##
## Grille du plan : hauteur sous plafond 3,5 m (CEILING), murs de 0,3 m,
## portes de 2,2 m de haut, couloirs de 3 m.

const CEILING := 3.5
const WALL := 0.3
const DOOR_HEIGHT := 2.2
const DOOR_WIDTH := 1.4
const DOUBLE_DOOR := 2.4
const SLAB := 0.3
const STEP := 0.18
const RAIL_HEIGHT := 1.0

var main := MeshKit.new()
var lights := MeshKit.new()
var glass := MeshKit.new()
## [Shape3D, Transform3D] dans le repère de l'intérieur.
var shapes: Array = []
## Écriteaux : [texte, position, hauteur des lettres (m), couleur, normale].
var signs: Array = []


## Boîte visible (et solide si `solid`).
func box(size: Vector3, center: Vector3, color: Color, solid := false, basis := Basis.IDENTITY) -> void:
	main.add_box(size, Transform3D(basis, center), color)
	if solid:
		shape(size, center, basis)


func shape(size: Vector3, center: Vector3, basis := Basis.IDENTITY) -> void:
	var b := BoxShape3D.new()
	b.size = size
	shapes.append([b, Transform3D(basis, center)])


## Plancher (dessus en `y`) sur le rectangle `rect` (x, z).
func slab(rect: Rect2, y: float, color: Color, thickness := SLAB) -> void:
	var c := rect.get_center()
	box(Vector3(rect.size.x, thickness, rect.size.y), Vector3(c.x, y - thickness * 0.5, c.y), color, true)


## Plafond (dessous en `y`), sans collision s'il n'y a rien au-dessus.
func ceiling(rect: Rect2, y: float, color: Color, solid := true) -> void:
	var c := rect.get_center()
	box(Vector3(rect.size.x, SLAB, rect.size.y), Vector3(c.x, y + SLAB * 0.5, c.y), color, solid)


## Mur de `a` à `b` (x, z), du sol `y0` sur `height` m. `openings` : portes et
## baies, [milieu (m depuis `a`), largeur, haut de l'ouverture, bas (0 : au
## sol)] ; au-dessus, un linteau jusqu'en haut du mur.
func wall(a: Vector2, b: Vector2, y0: float, height: float, color: Color, openings: Array = []) -> void:
	var along := b - a
	var length := along.length()
	if length < 0.05:
		return
	var dir := along / length
	var basis := Basis(Vector3(dir.x, 0.0, dir.y), Vector3.UP, Vector3(dir.x, 0.0, dir.y).cross(Vector3.UP))
	var sorted := openings.duplicate()
	sorted.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var cursor := 0.0
	for o: Array in sorted:
		var from := clampf(float(o[0]) - float(o[1]) * 0.5, 0.0, length)
		var to := clampf(float(o[0]) + float(o[1]) * 0.5, 0.0, length)
		_wall_piece(a, dir, basis, cursor, from, y0, y0 + height, color)
		var top := minf(float(o[2]), height)
		_wall_piece(a, dir, basis, from, to, y0 + top, y0 + height, color)
		var sill := float(o[3]) if o.size() > 3 else 0.0
		if sill > 0.0:
			_wall_piece(a, dir, basis, from, to, y0, y0 + sill, color)
		cursor = to
	_wall_piece(a, dir, basis, cursor, length, y0, y0 + height, color)


func _wall_piece(a: Vector2, dir: Vector2, basis: Basis, from: float, to: float, y0: float, y1: float, color: Color) -> void:
	if to - from < 0.02 or y1 - y0 < 0.02:
		return
	var mid := a + dir * ((from + to) * 0.5)
	box(Vector3(to - from, y1 - y0, WALL), Vector3(mid.x, (y0 + y1) * 0.5, mid.y), color, true, basis)


## Une ouverture de porte (pour `wall`) : simple, au milieu `at`.
static func door(at: float, width := DOOR_WIDTH) -> Array:
	return [at, width, DOOR_HEIGHT]


## Une fenêtre (pour `wall`) : de `sill` à `top` m.
static func window(at: float, width: float, sill := 1.0, top := 2.4) -> Array:
	return [at, width, top, sill]


## Escalier droit de `bottom` (pied, milieu de la première marche) à `top`
## (milieu du palier d'arrivée), large de `width` : marches pleines jusqu'au
## sol de départ, et une rampe pour la collision (on y monte en courant).
func stairs(bottom: Vector3, top: Vector3, width: float, color: Color, nosing := Color(0, 0, 0, 0)) -> void:
	var run := Vector2(top.x - bottom.x, top.z - bottom.z)
	var length := run.length()
	var rise := top.y - bottom.y
	if length < 0.1 or rise <= 0.0:
		return
	var dir := run / length
	var forward := Vector3(dir.x, 0.0, dir.y)
	var basis := Basis(forward.cross(Vector3.UP), Vector3.UP, -forward)
	var count := maxi(ceili(rise / STEP), 1)
	var tread := length / count
	for i in count:
		var h := rise * float(i + 1) / count
		var at := bottom + forward * (tread * (i + 0.5))
		main.add_box(Vector3(width, h, tread), Transform3D(basis, Vector3(at.x, bottom.y + h * 0.5, at.z)), color)
		if nosing.a > 0.0:
			main.add_box(Vector3(width, 0.03, 0.06), Transform3D(basis, Vector3(at.x, bottom.y + h + 0.01, at.z) - forward * (tread * 0.5 - 0.03)), nosing)
	# Rampe : un pavé incliné dont le dessus passe par le nez des marches.
	var slope := atan2(rise, length)
	var ramp_len := sqrt(length * length + rise * rise)
	var tilt := basis * Basis(Vector3.RIGHT, slope)
	var mid := (bottom + top) * 0.5
	var down := tilt.y * 0.15
	shape(Vector3(width, 0.3, ramp_len), mid - down, tilt)
	# Dessous plein : on ne passe pas sous la volée.
	shape(Vector3(width, maxf(rise * 0.5, 0.1), length * 0.98), Vector3(mid.x, bottom.y + rise * 0.25, mid.z), basis)


## Garde-corps de `a` à `b` (au niveau du plancher de `a`).
func railing(a: Vector3, b: Vector3, color: Color, posts := Color(0, 0, 0, 0)) -> void:
	var along := b - a
	var length := Vector2(along.x, along.z).length()
	if length < 0.1:
		return
	var dir := Vector3(along.x, 0.0, along.z) / length
	var basis := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	var mid := (a + b) * 0.5
	box(Vector3(length, 0.08, 0.12), mid + Vector3(0, RAIL_HEIGHT, 0), color, false, basis)
	shape(Vector3(length, RAIL_HEIGHT, 0.12), mid + Vector3(0, RAIL_HEIGHT * 0.5, 0), basis)
	var post_color := posts if posts.a > 0.0 else color
	var n := maxi(int(length / 0.5), 1)
	for i in n + 1:
		var p := a + dir * (length * float(i) / n)
		main.add_box(Vector3(0.05, RAIL_HEIGHT, 0.05), Transform3D(Basis.IDENTITY, p + Vector3(0, RAIL_HEIGHT * 0.5, 0)), post_color)


## Plafonnier allumé (dessous en `y`).
func lamp(at: Vector2, y: float, size := Vector2(1.2, 0.5), color := Color(1.0, 0.93, 0.75)) -> void:
	lights.add_box(Vector3(size.x, 0.06, size.y), Transform3D(Basis.IDENTITY, Vector3(at.x, y - 0.03, at.y)), color * 1.6)


## Lustre (hall d'honneur, musée).
func chandelier(at: Vector3, radius: float, brass: Color) -> void:
	main.add_cylinder(0.03, 0.03, 1.4, 4, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.7, 0)), brass)
	main.add_cylinder(radius, radius * 0.6, 0.18, 10, Transform3D(Basis.IDENTITY, at), brass)
	for i in 8:
		var a := TAU * i / 8.0
		var p := at + Vector3(cos(a) * radius, 0.22, sin(a) * radius)
		lights.add_box(Vector3(0.12, 0.2, 0.12), Transform3D(Basis.IDENTITY, p), Color(1.0, 0.85, 0.55) * 2.0)


## Panneau ou tableau plaqué au mur : `normal` vers la pièce.
func panel(center: Vector3, size: Vector2, normal: Vector3, color: Color, lit := false) -> void:
	var n := normal.normalized()
	var basis := Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n)
	var kit := lights if lit else main
	kit.add_box(Vector3(size.x, size.y, 0.05), Transform3D(basis, center + n * 0.03), color)


## Tableau encadré (cadre doré, toile d'une couleur).
func painting(center: Vector3, size: Vector2, normal: Vector3, canvas: Color, frame: Color) -> void:
	panel(center, size + Vector2(0.24, 0.24), normal, frame)
	panel(center + normal.normalized() * 0.03, size, normal, canvas)


## Écriteau (Label3D construit avec l'intérieur), lisible du côté `normal`.
func sign(text: String, at: Vector3, height: float, color: Color, normal := Vector3.BACK) -> void:
	signs.append([text, at, height, color, normal.normalized()])


## Le maillage (trois matériaux partagés, préparés au chargement).
func commit() -> ArrayMesh:
	var mesh: ArrayMesh = main.commit(MeshKit.vertex_color_material(0.8))
	if not lights.is_empty():
		lights.commit(MeshKit.vertex_color_material(0.4, true), mesh)
	if not glass.is_empty():
		glass.commit(VehicleModel.glass_material(), mesh)
	return mesh
