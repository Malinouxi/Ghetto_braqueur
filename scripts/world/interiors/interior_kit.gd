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
const UNDER_STAIRS := 6

var main := MeshKit.new()
var lights := MeshKit.new()
var glass := MeshKit.new()
## [Shape3D, Transform3D] dans le repère de l'intérieur.
var shapes: Array = []
## Écriteaux : [texte, position, hauteur des lettres (m), couleur, normale].
var signs: Array = []
## Lampes pour la carte de lumière (InteriorLight) : [position, force, portée (m)].
var lamps: Array = []


## Boîte visible (et solide si `solid`).
func box(size: Vector3, center: Vector3, color: Color, solid := false, basis := Basis.IDENTITY) -> void:
	# Une grande plaque mince posée à plat : un sol (parquet, carrelage...).
	if color.a == 1.0 and size.y <= 0.12 and size.x * size.z > 1.8:
		color = tagged(color, TAG_FLOOR)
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
	box(Vector3(rect.size.x, thickness, rect.size.y), Vector3(c.x, y - thickness * 0.5, c.y), tagged(color, TAG_FLOOR), true)


## Plafond (dessous en `y`), sans collision s'il n'y a rien au-dessus.
func ceiling(rect: Rect2, y: float, color: Color, solid := true) -> void:
	var c := rect.get_center()
	box(Vector3(rect.size.x, SLAB, rect.size.y), Vector3(c.x, y + SLAB * 0.5, c.y), tagged(color, TAG_CEILING), solid)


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
	box(Vector3(to - from, y1 - y0, WALL), Vector3(mid.x, (y0 + y1) * 0.5, mid.y), tagged(color, TAG_WALL), true, basis)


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
	# Dessous plein (on ne passe pas sous la volée), en paliers qui restent
	# sous la rampe : un seul bloc faisait un mur au pied de l'escalier.
	for i in range(1, UNDER_STAIRS):
		var h := rise * float(i) / UNDER_STAIRS - 0.35
		if h < 0.1:
			continue
		var at := bottom + forward * (length * (i + 0.5) / UNDER_STAIRS)
		shape(Vector3(width, h, length / UNDER_STAIRS), Vector3(at.x, bottom.y + h * 0.5, at.z), basis)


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
	main.add_box(Vector3(size.x + 0.14, 0.05, size.y + 0.14), Transform3D(Basis.IDENTITY, Vector3(at.x, y - 0.015, at.y)), Color(0.5, 0.5, 0.5))
	lamps.append([Vector3(at.x, y, at.y), 0.85, 3.6])


## Lustre (hall d'honneur, musée).
func chandelier(at: Vector3, radius: float, brass: Color) -> void:
	main.add_cylinder(0.03, 0.03, 1.4, 4, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.7, 0)), brass)
	main.add_cylinder(radius, radius * 0.6, 0.18, 10, Transform3D(Basis.IDENTITY, at), brass)
	lamps.append([at, 1.1, 5.5])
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
	if lit and size.x * size.y > 1.2:
		# Le jour d'une fenêtre entre dans la pièce.
		lamps.append([center + n * 1.4, 0.45, 2.6])


## Tableau encadré (cadre doré, toile d'une couleur).
func painting(center: Vector3, size: Vector2, normal: Vector3, canvas: Color, frame: Color) -> void:
	panel(center, size + Vector2(0.24, 0.24), normal, frame)
	panel(center + normal.normalized() * 0.03, size, normal, canvas)


## Écriteau (Label3D construit avec l'intérieur), lisible du côté `normal`.
func sign(text: String, at: Vector3, height: float, color: Color, normal := Vector3.BACK) -> void:
	signs.append([text, at, height, color, normal.normalized()])


## Le maillage : murs et meubles à la lumière peinte du `plan`
## (InteriorLight), lampes et vitres aux matériaux partagés.
func commit(plan: InteriorPlan) -> ArrayMesh:
	# Ce qui est allumé rejoint la même surface (un appel de dessin de moins).
	for i in lights.colors.size():
		lights.colors[i] = tagged(lights.colors[i], TAG_LIT)
	main.append(lights)
	var mesh: ArrayMesh = main.commit(InteriorLight.material(plan, self))
	if not glass.is_empty():
		glass.commit(VehicleModel.glass_material(), mesh)
	return mesh


# --- Étiquettes de matière (shaders/interior.gdshader) --------------------------------

const TAG_WALL := 0.9
const TAG_FLOOR := 0.8
const TAG_CEILING := 0.7
const TAG_LIT := 0.6


static func tagged(color: Color, tag: float) -> Color:
	return Color(color.r, color.g, color.b, tag)


# --- Meubles (refaits après la 1.9) : `at` au sol, `yaw` 0 : face vers −Z --------------

const STEEL := Color(0.55, 0.57, 0.6)
const INK := Color(0.07, 0.07, 0.09)
const LEAF := Color(0.12, 0.42, 0.16)
const BEIGE := Color(0.72, 0.66, 0.52)


## Boîte d'un meuble : `offset` et `size` dans le repère du meuble.
func part(at: Vector3, yaw: float, size: Vector3, offset: Vector3, color: Color) -> void:
	var basis := Basis(Vector3.UP, yaw)
	main.add_box(size, Transform3D(basis, at + basis * offset), color)


func solid(at: Vector3, yaw: float, size: Vector3) -> void:
	shape(size, at + Vector3.UP * size.y * 0.5, Basis(Vector3.UP, yaw))


## Chaise à quatre pieds, assise et dossier (le dossier derrière : +Z).
func chair(at: Vector3, yaw: float, color: Color, legs := STEEL) -> void:
	for x: float in [-0.19, 0.19]:
		part(at, yaw, Vector3(0.04, 0.45, 0.04), Vector3(x, 0.225, -0.18), legs)
		part(at, yaw, Vector3(0.04, 0.92, 0.04), Vector3(x, 0.46, 0.19), legs)
	part(at, yaw, Vector3(0.44, 0.06, 0.42), Vector3(0.0, 0.46, 0.0), color)
	part(at, yaw, Vector3(0.44, 0.3, 0.05), Vector3(0.0, 0.78, 0.19), color)


## Fauteuil de bureau pivotant.
func office_chair(at: Vector3, yaw: float, color: Color) -> void:
	part(at, yaw, Vector3(0.56, 0.05, 0.1), Vector3(0, 0.06, 0), INK)
	part(at, yaw, Vector3(0.1, 0.05, 0.56), Vector3(0, 0.06, 0), INK)
	part(at, yaw, Vector3(0.07, 0.36, 0.07), Vector3(0, 0.25, 0), STEEL)
	part(at, yaw, Vector3(0.54, 0.12, 0.5), Vector3(0, 0.48, 0), color)
	part(at, yaw, Vector3(0.5, 0.62, 0.1), Vector3(0, 0.9, 0.25), color)
	for x: float in [-0.3, 0.3]:
		part(at, yaw, Vector3(0.05, 0.05, 0.34), Vector3(x, 0.7, 0.02), INK)


## Table à quatre pieds.
func table(at: Vector3, yaw: float, size: Vector3, top: Color, legs: Color) -> void:
	part(at, yaw, Vector3(size.x, 0.06, size.z), Vector3(0, size.y - 0.03, 0), top)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			part(at, yaw, Vector3(0.07, size.y - 0.06, 0.07), Vector3(x * (size.x * 0.5 - 0.08), (size.y - 0.06) * 0.5, z * (size.z * 0.5 - 0.08)), legs)
	solid(at, yaw, size)


## Bureau à caissons, avec ce qui traîne dessus : écran vert, téléphone,
## papiers, lampe. L'occupant s'assoit côté +Z.
func desk(at: Vector3, yaw: float, width: float, wood: Color, crt := true, seat := Color(0.2, 0.22, 0.28)) -> void:
	part(at, yaw, Vector3(width, 0.06, 0.8), Vector3(0, 0.75, 0), wood)
	part(at, yaw, Vector3(width - 0.1, 0.6, 0.04), Vector3(0, 0.42, -0.34), wood.darkened(0.2))
	for x: float in [-1.0, 1.0]:
		part(at, yaw, Vector3(0.4, 0.72, 0.68), Vector3(x * (width * 0.5 - 0.22), 0.36, 0.02), wood.darkened(0.12))
		for k in 3:
			part(at, yaw, Vector3(0.12, 0.03, 0.03), Vector3(x * (width * 0.5 - 0.22), 0.2 + k * 0.22, 0.375), STEEL)
	if crt:
		computer(at + Basis(Vector3.UP, yaw) * Vector3(-width * 0.22, 0.78, -0.05), yaw)
	telephone(at + Basis(Vector3.UP, yaw) * Vector3(width * 0.34, 0.78, -0.1), yaw, Color(0.7, 0.12, 0.1))
	part(at, yaw, Vector3(0.24, 0.05, 0.32), Vector3(width * 0.1, 0.8, 0.1), Color(0.9, 0.88, 0.8))
	part(at, yaw + 0.3, Vector3(0.22, 0.02, 0.3), Vector3(width * 0.12, 0.835, 0.12), Color(0.95, 0.93, 0.85))
	part(at, yaw, Vector3(0.07, 0.1, 0.07), Vector3(width * 0.22, 0.83, 0.2), Color(0.85, 0.85, 0.9))
	solid(at, yaw, Vector3(width, 0.78, 0.8))
	if seat.a > 0.0:
		office_chair(at + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.85), yaw, seat)


## Écran cathodique vert et son clavier (`at` : dessus de la table).
func computer(at: Vector3, yaw: float) -> void:
	part(at, yaw, Vector3(0.44, 0.08, 0.4), Vector3(0, 0.04, -0.06), BEIGE)
	part(at, yaw, Vector3(0.4, 0.34, 0.36), Vector3(0, 0.26, -0.08), BEIGE)
	var basis := Basis(Vector3.UP, yaw)
	lights.add_box(Vector3(0.3, 0.23, 0.02), Transform3D(basis, at + basis * Vector3(0, 0.27, 0.105)), Color(0.05, 0.5, 0.18))
	part(at, yaw, Vector3(0.42, 0.03, 0.15), Vector3(0, 0.015, 0.26), BEIGE.darkened(0.2))


func telephone(at: Vector3, yaw: float, color: Color) -> void:
	part(at, yaw, Vector3(0.2, 0.07, 0.18), Vector3(0, 0.035, 0), color)
	part(at, yaw, Vector3(0.26, 0.05, 0.06), Vector3(0, 0.1, -0.02), color.darkened(0.2))


## Plante en pot : des feuilles en éventail.
func plant(at: Vector3, height := 1.7, pot := Color(0.55, 0.28, 0.18)) -> void:
	main.add_cylinder(0.24, 0.3, 0.45, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.225, 0)), pot)
	main.add_cylinder(0.27, 0.27, 0.03, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.45, 0)), Color(0.14, 0.09, 0.06))
	var stem := at + Vector3.UP * 0.45
	for i in 11:
		var a := i * 2.4
		var lean := 0.25 + 0.07 * (i % 6)
		var length := (height - 0.45) * (0.65 + 0.06 * (i % 6))
		var basis := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, lean)
		main.add_box(Vector3(0.16, length, 0.025), Transform3D(basis, stem + basis.y * length * 0.5), LEAF.lightened(0.05 * (i % 4)))
	shape(Vector3(0.5, height * 0.7, 0.5), at + Vector3.UP * height * 0.35)


## Canapé (dossier derrière : +Z).
func sofa(at: Vector3, yaw: float, width: float, color: Color) -> void:
	part(at, yaw, Vector3(width, 0.3, 0.85), Vector3(0, 0.2, 0), color.darkened(0.2))
	var seats := maxi(int(width / 0.8), 1)
	for i in seats:
		var w := (width - 0.4) / seats
		part(at, yaw, Vector3(w - 0.03, 0.14, 0.66), Vector3(-width * 0.5 + 0.2 + w * (i + 0.5), 0.42, -0.08), color)
	part(at, yaw, Vector3(width, 0.5, 0.2), Vector3(0, 0.62, 0.34), color)
	for x: float in [-1.0, 1.0]:
		part(at, yaw, Vector3(0.18, 0.55, 0.85), Vector3(x * (width * 0.5 - 0.09), 0.32, 0), color.darkened(0.08))
	solid(at, yaw, Vector3(width, 0.6, 0.85))


## Lit (la tête derrière : +Z).
func bed(at: Vector3, yaw: float, size: Vector2, cover: Color, frame: Color) -> void:
	part(at, yaw, Vector3(size.x, 0.12, size.y), Vector3(0, 0.3, 0), frame)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			part(at, yaw, Vector3(0.07, 0.3, 0.07), Vector3(x * (size.x * 0.5 - 0.05), 0.15, z * (size.y * 0.5 - 0.05)), frame)
	part(at, yaw, Vector3(size.x - 0.06, 0.2, size.y - 0.06), Vector3(0, 0.45, 0), Color(0.92, 0.92, 0.9))
	part(at, yaw, Vector3(size.x, 0.08, size.y * 0.66), Vector3(0, 0.55, -size.y * 0.16), cover)
	part(at, yaw, Vector3(size.x * 0.7, 0.12, 0.36), Vector3(0, 0.6, size.y * 0.5 - 0.28), Color(0.97, 0.97, 0.97))
	part(at, yaw, Vector3(size.x, 0.85, 0.06), Vector3(0, 0.45, size.y * 0.5), frame)
	solid(at, yaw, Vector3(size.x, 0.6, size.y))


## Rayonnage rempli (livres, dossiers, cartons) ; face vers −Z. `both` : des
## deux côtés.
func shelves(at: Vector3, yaw: float, size: Vector3, wood: Color, goods: Array, both := false) -> void:
	for x: float in [-1.0, 1.0]:
		part(at, yaw, Vector3(0.05, size.y, size.z), Vector3(x * (size.x * 0.5 - 0.025), size.y * 0.5, 0), wood)
	if not both:
		part(at, yaw, Vector3(size.x - 0.1, size.y - 0.04, 0.03), Vector3(0, size.y * 0.5, size.z * 0.5 - 0.03), wood.darkened(0.25))
	var rows := maxi(int(size.y / 0.48), 1)
	var gap := (size.y - 0.1) / rows
	for r in rows + 1:
		part(at, yaw, Vector3(size.x, 0.04, size.z), Vector3(0, 0.08 + r * gap - (0.02 if r == rows else 0.0), 0), wood)
	var n := 0
	for r in rows:
		var x := -size.x * 0.5 + 0.08
		while x < size.x * 0.5 - 0.3:
			n += 1
			var w := 0.18 + 0.13 * ((n * 7) % 5)
			w = minf(w, size.x * 0.5 - 0.08 - x)
			if (n * 5) % 7 != 0:
				var h := gap * (0.55 + 0.08 * ((n * 3) % 5))
				part(at, yaw, Vector3(w - 0.02, h, size.z * 0.8), Vector3(x + w * 0.5, 0.1 + r * gap + h * 0.5, 0.0 if both else -0.03), goods[(n * 3 + r) % goods.size()])
			x += w
	solid(at, yaw, size)


## Rangée de casiers métalliques ; portes vers −Z.
func lockers(at: Vector3, yaw: float, count: int, color: Color) -> void:
	var width := count * 0.5
	part(at, yaw, Vector3(width, 1.9, 0.45), Vector3(0, 0.95, 0), color)
	for i in count:
		var x := -width * 0.5 + 0.25 + i * 0.5
		part(at, yaw, Vector3(0.45, 1.78, 0.03), Vector3(x, 0.95, -0.23), color.lightened(0.08 if i % 3 else 0.0))
		for k in 3:
			part(at, yaw, Vector3(0.24, 0.02, 0.015), Vector3(x, 1.6 + k * 0.06, -0.25), color.darkened(0.5))
		part(at, yaw, Vector3(0.03, 0.12, 0.03), Vector3(x + 0.15, 1.0, -0.255), Color(0.8, 0.8, 0.82))
	solid(at, yaw, Vector3(width, 1.9, 0.45))


## Classeur à tiroirs.
func cabinet(at: Vector3, yaw: float, color: Color) -> void:
	part(at, yaw, Vector3(0.5, 1.3, 0.6), Vector3(0, 0.65, 0), color)
	for k in 4:
		part(at, yaw, Vector3(0.44, 0.28, 0.02), Vector3(0, 0.18 + k * 0.315, -0.305), color.lightened(0.1))
		part(at, yaw, Vector3(0.14, 0.03, 0.03), Vector3(0, 0.24 + k * 0.315, -0.325), STEEL)
	solid(at, yaw, Vector3(0.5, 1.3, 0.6))


## Comptoir : façade à panneaux, plateau clair ; façade vers −Z.
func counter(at: Vector3, yaw: float, size: Vector3, front: Color, top: Color) -> void:
	part(at, yaw, Vector3(size.x, size.y - 0.06, size.z), Vector3(0, (size.y - 0.06) * 0.5, 0), front)
	part(at, yaw, Vector3(size.x + 0.12, 0.07, size.z + 0.14), Vector3(0, size.y - 0.03, 0), top)
	part(at, yaw, Vector3(size.x, 0.1, size.z + 0.03), Vector3(0, 0.05, 0), front.darkened(0.5))
	var n := maxi(int(size.x / 0.9), 1)
	for i in n:
		part(at, yaw, Vector3(size.x / n - 0.14, size.y - 0.38, 0.03), Vector3(-size.x * 0.5 + size.x / n * (i + 0.5), size.y * 0.5, -size.z * 0.5 - 0.01), front.lightened(0.09))
	solid(at, yaw, size)


## Colonne ronde à base et chapiteau.
func column(at: Vector3, radius: float, height: float, color: Color) -> void:
	main.add_cylinder(radius, radius * 0.88, height - 0.6, 10, Transform3D(Basis.IDENTITY, at + Vector3.UP * height * 0.5), color)
	for y: float in [0.15, height - 0.15]:
		box(Vector3(radius * 2.7, 0.3, radius * 2.7), at + Vector3.UP * y, color.darkened(0.08))
	shape(Vector3(radius * 2.0, height, radius * 2.0), at + Vector3.UP * height * 0.5)


## Banc (église, attente), dossier derrière (+Z).
func bench(at: Vector3, yaw: float, width: float, color: Color, back := true) -> void:
	part(at, yaw, Vector3(width, 0.07, 0.42), Vector3(0, 0.45, 0), color)
	for x: float in [-1.0, 1.0]:
		part(at, yaw, Vector3(0.08, 0.95 if back else 0.42, 0.46), Vector3(x * (width * 0.5 - 0.04), 0.47 if back else 0.21, 0.02), color.darkened(0.2))
	if back:
		part(at, yaw, Vector3(width, 0.4, 0.05), Vector3(0, 0.76, 0.22), color)
	solid(at, yaw, Vector3(width, 0.9 if back else 0.45, 0.46))


## Horloge ronde au mur (`normal` vers la pièce).
func clock(center: Vector3, normal: Vector3) -> void:
	var n := normal.normalized()
	var basis := Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n)
	var lying := basis * Basis(Vector3.RIGHT, PI * 0.5)
	main.add_cylinder(0.26, 0.26, 0.06, 14, Transform3D(lying, center + n * 0.03), INK)
	main.add_cylinder(0.22, 0.22, 0.02, 14, Transform3D(lying, center + n * 0.07), Color(0.95, 0.95, 0.9))
	main.add_box(Vector3(0.02, 0.17, 0.01), Transform3D(basis, center + n * 0.09 + Vector3.UP * 0.07), INK)
	main.add_box(Vector3(0.12, 0.02, 0.01), Transform3D(basis, center + n * 0.09 + basis.x * 0.05), INK)


## Affiche : fond, bande de titre, silhouette, lignes de texte.
func poster(center: Vector3, size: Vector2, normal: Vector3, back: Color, ink: Color) -> void:
	panel(center, size, normal, back)
	var n := normal.normalized()
	panel(center + n * 0.02 + Vector3.UP * size.y * 0.36, Vector2(size.x * 0.8, size.y * 0.13), normal, ink)
	panel(center + n * 0.02 + Vector3.UP * size.y * 0.02, Vector2(size.x * 0.42, size.y * 0.42), normal, ink.lightened(0.25))
	for k in 3:
		panel(center + n * 0.02 - Vector3.UP * size.y * (0.27 + k * 0.07), Vector2(size.x * (0.7 - k * 0.12), size.y * 0.025), normal, ink)


## Tapis à bordure.
func rug(center: Vector3, size: Vector2, color: Color, border: Color) -> void:
	main.add_box(Vector3(size.x, 0.02, size.y), Transform3D(Basis.IDENTITY, center + Vector3.UP * 0.012), tagged(border, TAG_FLOOR))
	main.add_box(Vector3(size.x - 0.4, 0.02, size.y - 0.4), Transform3D(Basis.IDENTITY, center + Vector3.UP * 0.018), tagged(color, TAG_FLOOR))


## Distributeur de boissons (façade éclairée vers −Z).
func vending(at: Vector3, yaw: float, color: Color) -> void:
	part(at, yaw, Vector3(0.95, 1.85, 0.75), Vector3(0, 0.925, 0), color)
	var basis := Basis(Vector3.UP, yaw)
	lights.add_box(Vector3(0.6, 0.95, 0.03), Transform3D(basis, at + basis * Vector3(-0.1, 1.2, -0.385)), color.lightened(0.35) * 0.55)
	for k in 6:
		part(at, yaw, Vector3(0.1, 0.05, 0.03), Vector3(0.34, 1.5 - k * 0.1, -0.385), Color(0.9, 0.9, 0.9))
	part(at, yaw, Vector3(0.6, 0.16, 0.04), Vector3(-0.1, 0.4, -0.385), INK)
	solid(at, yaw, Vector3(0.95, 1.85, 0.75))


## Radiateur en fonte sous une fenêtre (contre un mur, face `normal`).
func radiator(center: Vector3, width: float, normal: Vector3) -> void:
	var n := normal.normalized()
	var basis := Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n)
	for i in int(width / 0.12):
		main.add_box(Vector3(0.08, 0.6, 0.14), Transform3D(basis, center + n * 0.12 + basis.x * (-width * 0.5 + 0.06 + i * 0.12)), Color(0.8, 0.78, 0.72))


## Corbeille, extincteur : les petites choses des couloirs.
func bin(at: Vector3, color := Color(0.25, 0.27, 0.3)) -> void:
	main.add_cylinder(0.15, 0.19, 0.42, 8, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.21), color)
	main.add_box(Vector3(0.16, 0.08, 0.14), Transform3D(Basis(Vector3.UP, 0.6), at + Vector3.UP * 0.43), Color(0.9, 0.9, 0.86))


func extinguisher(at: Vector3) -> void:
	main.add_cylinder(0.09, 0.09, 0.5, 8, Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.0), Color(0.75, 0.08, 0.06))
	main.add_box(Vector3(0.12, 0.08, 0.05), Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.3), INK)


## Barreaux de `a` à `b` (x, z), du sol `y` à `height` m ; `gate` : ouverture
## (milieu depuis `a`, largeur), [] : aucune.
func bars(a: Vector2, b: Vector2, y: float, height: float, gate: Array = []) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var basis := Basis(Vector3(dir.x, 0.0, dir.y), Vector3.UP, Vector3(dir.x, 0.0, dir.y).cross(Vector3.UP))
	var iron := Color(0.2, 0.21, 0.24)
	var spans := [[0.0, length]]
	if not gate.is_empty():
		var from := float(gate[0]) - float(gate[1]) * 0.5
		spans = [[0.0, from], [from + float(gate[1]), length]]
	for span: Array in spans:
		var from: float = span[0]
		var to: float = span[1]
		if to - from < 0.1:
			continue
		var n := maxi(int((to - from) / 0.16), 1)
		for i in n + 1:
			var p := a + dir * lerpf(from, to, float(i) / n)
			main.add_box(Vector3(0.035, height, 0.035), Transform3D(basis, Vector3(p.x, y + height * 0.5, p.y)), iron)
		var mid := a + dir * (from + to) * 0.5
		for h: float in [0.1, 1.1, height - 0.05]:
			main.add_box(Vector3(to - from, 0.07, 0.06), Transform3D(basis, Vector3(mid.x, y + h, mid.y)), iron)
		shape(Vector3(to - from, height, 0.1), Vector3(mid.x, y + height * 0.5, mid.y), basis)
	if not gate.is_empty():
		var g := a + dir * float(gate[0])
		main.add_box(Vector3(float(gate[1]), 0.07, 0.06), Transform3D(basis, Vector3(g.x, y + height - 0.05, g.y)), iron)


## Fenêtre encadrée (lumière du jour ou store) plaquée au mur.
func daylight(center: Vector3, size: Vector2, normal: Vector3, frame: Color, sky := Color(0.75, 0.9, 1.0)) -> void:
	var n := normal.normalized()
	panel(center, size + Vector2(0.2, 0.2), n, frame)
	panel(center + n * 0.02, size, n, sky * 0.62, true)
	panel(center + n * 0.05, Vector2(0.06, size.y), n, frame)
	panel(center + n * 0.05, Vector2(size.x, 0.06), n, frame)


## Toile de maître (musée) : un motif peint en aplats, numéro `n`.
func canvas(center: Vector3, size: Vector2, normal: Vector3, n: int, frame: Color) -> void:
	var out := normal.normalized()
	var side := Vector3.UP.cross(out).normalized()
	var base: Color = [Color(0.95, 0.55, 0.35), Color(0.25, 0.45, 0.75), Color(0.85, 0.75, 0.5), Color(0.2, 0.3, 0.25),
			Color(0.95, 0.65, 0.75), Color(0.12, 0.1, 0.2)][n % 6]
	painting(center, size, out, base, frame)
	var at := center + out * 0.05
	match n % 6:
		0, 5:
			# Coucher de soleil (ou de lune) sur la mer.
			panel(at - Vector3.UP * size.y * 0.3, Vector2(size.x, size.y * 0.4), out, Color(0.15, 0.25, 0.45))
			panel(at + side * size.x * 0.15 + Vector3.UP * size.y * 0.08, Vector2(size.y * 0.34, size.y * 0.34), out, Color(1.0, 0.85, 0.4))
			for k in 3:
				panel(at + out * 0.01 + side * size.x * 0.15 - Vector3.UP * size.y * (0.18 + k * 0.1), Vector2(size.x * (0.26 - k * 0.06), 0.04), out, Color(1.0, 0.8, 0.5))
		1, 4:
			# Autoportrait au flamant.
			panel(at - side * size.x * 0.18 - Vector3.UP * size.y * 0.24, Vector2(size.x * 0.3, size.y * 0.5), out, Color(0.2, 0.15, 0.2))
			panel(at - side * size.x * 0.18 + Vector3.UP * size.y * 0.16, Vector2(size.x * 0.16, size.y * 0.32), out, Color(0.8, 0.6, 0.45))
			panel(at + side * size.x * 0.22 - Vector3.UP * size.y * 0.02, Vector2(size.x * 0.24, size.y * 0.24), out, Color(1.0, 0.45, 0.6))
			panel(at + side * size.x * 0.32 + Vector3.UP * size.y * 0.2, Vector2(0.06, size.y * 0.36), out, Color(1.0, 0.45, 0.6))
			panel(at + side * size.x * 0.22 - Vector3.UP * size.y * 0.3, Vector2(0.04, size.y * 0.36), out, Color(0.9, 0.35, 0.45))
		_:
			# Abstrait : l'artiste avait un loyer à payer.
			for k in 6:
				panel(at + out * 0.004 * k + side * size.x * (-0.36 + 0.145 * k) + Vector3.UP * size.y * (0.22 - 0.13 * ((k * 2 + n) % 4)),
						Vector2(size.x * (0.12 + 0.05 * (k % 3)), size.y * (0.18 + 0.1 * ((k + n) % 3))), out,
						[Color(0.85, 0.15, 0.15), Color(0.1, 0.1, 0.12), Color(0.95, 0.8, 0.2), Color(0.15, 0.4, 0.7)][(k + n) % 4])
