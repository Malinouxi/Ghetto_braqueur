class_name BuildingDetails
extends RefCounted
## Détails des bâtiments : rebords et corniches des toits-terrasses, toits en
## pente, balcons, escaliers de secours, climatiseurs, réservoirs d'eau en bois,
## antennes et paraboles, cages d'escalier.
##
## Presque tout est fait de deux maillages unitaires (un cube, un cylindre)
## posés en instances (MultiMesh par morceau d'île, avec une couleur par
## instance) : construire des milliers de balcons ne coûte que des
## transformations, et l'affichage reste à quelques appels de dessin par
## morceau. Seuls les toits en pente (formes variables) sont des maillages
## fusionnés.
##
## Les balcons et les climatiseurs se calent sur les fenêtres dessinées par
## shaders/building.gdshader (grille en coordonnées du monde, voir
## `window_columns`).

const IRON := Color(0.16, 0.16, 0.18)
const WHITE_RAIL := Color(0.92, 0.92, 0.9)
const AC_GREY := Color(0.78, 0.78, 0.74)
const TANK_WOOD := Color(0.48, 0.32, 0.2)
const TANK_LID := Color(0.24, 0.2, 0.18)
const DOOR := Color(0.2, 0.17, 0.15)
const DISH := Color(0.86, 0.86, 0.84)
const ANTENNA := Color(0.5, 0.5, 0.52)

const FH := IslandMap.FLOOR_HEIGHT
const WS := IslandMap.WINDOW_SPACING
## Bas et haut d'une fenêtre dans son étage (fractions de FH, comme le shader).
const WINDOW_BOTTOM := 0.3
const WINDOW_TOP := 0.85


## Tout ce qu'un morceau d'île affiche en détails.
class Batch:
	extends RefCounted
	## Pièces visibles de près (balcons, climatiseurs, antennes...).
	var near: Array[Transform3D] = []
	var near_colors := PackedColorArray()
	## Pièces visibles de loin (rebords, corniches, cages d'escalier, réservoirs).
	var far: Array[Transform3D] = []
	var far_colors := PackedColorArray()
	## Relief des fenêtres (appuis, linteaux, encadrements) : vu de tout près.
	var relief: Array[Transform3D] = []
	var relief_colors := PackedColorArray()
	## Cylindres (réservoirs, paraboles).
	var cylinders: Array[Transform3D] = []
	var cylinder_colors := PackedColorArray()
	## Toits en pente.
	var roofs := MeshKit.new()

	func is_empty() -> bool:
		return near.is_empty() and far.is_empty() and relief.is_empty() and cylinders.is_empty() and roofs.is_empty()


## Une façade : normale sortante locale (±X ou ±Z), axe le long de la façade,
## demi-longueur et distance du centre au mur.
class Face:
	extends RefCounted
	var normal := Vector3.ZERO
	var along := Vector3.ZERO
	var half_length := 0.0
	var offset := 0.0

	func _init(n: Vector3, b: IslandMap.Building) -> void:
		normal = n
		if absf(n.z) > 0.5:
			along = Vector3.RIGHT
			half_length = b.size.x * 0.5
			offset = b.size.z * 0.5
		else:
			along = Vector3.BACK
			half_length = b.size.z * 0.5
			offset = b.size.x * 0.5

	## Point local sur le mur : `u` le long, `y` en hauteur, `out` vers l'extérieur.
	func point(u: float, y: float, out: float) -> Vector3:
		return along * u + Vector3.UP * y + normal * (offset + out)

	## Taille d'une boîte : `length` le long du mur, `height`, `depth` vers l'extérieur.
	func size(length: float, height: float, depth: float) -> Vector3:
		return along.abs() * length + Vector3.UP * height + normal.abs() * depth


## Ajoute tous les détails de `b`. `ground` : altitude du sol devant la
## façade sur rue ; `wealth` : richesse du quartier (rambardes blanches chez
## les riches, fer ailleurs) ; `shopfronts` : vitrines de la façade (début et
## fin le long du mur), où l'on ne met pas de porte.
static func add(batch: Batch, b: IslandMap.Building, ground: float, wealth: float,
		shopfronts := PackedVector2Array()) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = b.detail_seed
	var xf := Transform3D(Basis(Vector3.UP, b.yaw), b.position)
	var top := b.size.y
	var front := Face.new(Vector3(0, 0, b.front if b.front != 0.0 else 1.0), b)
	var back := Face.new(-front.normal, b)
	# Étages entièrement hors de terre côté rue.
	var rise := ground - b.position.y
	var rows := window_rows(b, rise)
	if rise < 1.5:
		_add_door(batch, xf, b, front, rise, shopfronts, rng)
	_add_relief(batch, xf, b, front, rows, rise, wealth, rng)
	match b.roof:
		IslandMap.ROOF_PARAPET:
			_add_parapet(batch, xf, b)
		IslandMap.ROOF_PITCHED:
			_add_pitched_roof(batch.roofs, xf, b, rng)
	if b.details & IslandMap.DETAIL_BALCONIES:
		_add_balconies(batch, xf, b, front, rows, wealth, rng)
	if b.details & IslandMap.DETAIL_FIRE_ESCAPE:
		_add_fire_escape(batch, xf, b, front, rows, rng)
	if b.details & IslandMap.DETAIL_WALL_AC:
		var faces: Array[Face] = [back]
		if not (b.details & (IslandMap.DETAIL_BALCONIES | IslandMap.DETAIL_FIRE_ESCAPE)):
			faces.append(front)
		for face in faces:
			for m in rows:
				for u in window_columns(b, face):
					if rng.randf() < 0.22:
						var y := m * FH + WINDOW_BOTTOM * FH - 0.3
						_box(batch.near, batch.near_colors, xf, face.point(u, y, 0.27),
								face.size(0.75, 0.48, 0.55), AC_GREY)
	if b.roof != IslandMap.ROOF_PITCHED:
		_add_roof_clutter(batch, xf, b, top, rng)


## Étages (m ≥ 1) dont les fenêtres sont entières et au-dessus du sol `rise`
## (hauteur du sol au-dessus de la base du bâtiment).
static func window_rows(b: IslandMap.Building, rise := 0.0) -> PackedInt32Array:
	var rows := PackedInt32Array()
	var m := 1
	while m * FH + WINDOW_TOP * FH < b.size.y - 1.0:
		if m * FH + WINDOW_BOTTOM * FH > rise + 2.0:
			rows.append(m)
		m += 1
	return rows


## Milieux des colonnes de fenêtres entières d'une façade (m, le long de
## `face.along` depuis le milieu du mur). Le shader dessine ses fenêtres sur
## une grille du monde : abscisse = position · (−n.z, n.x), une fenêtre tous
## les WS mètres.
static func window_columns(b: IslandMap.Building, face: Face) -> PackedFloat32Array:
	var basis := Basis(Vector3.UP, b.yaw)
	var n := basis * face.normal
	var a := basis * face.along
	var tangent := Vector2(-n.z, n.x)
	var sgn := signf(a.x * tangent.x + a.z * tangent.y)
	var c := b.position + n * face.offset
	var a0 := c.x * tangent.x + c.z * tangent.y
	var cols := PackedFloat32Array()
	var first := ceili((a0 - face.half_length) / WS)
	var last := floori((a0 + face.half_length) / WS) - 1
	for k in range(first, last + 1):
		cols.append(((k + 0.5) * WS - a0) * sgn)
	return cols


# --- Relief des façades ----------------------------------------------------------

## Largeur d'une fenêtre dessinée par le shader (marges de part et d'autre).
static func window_width(b: IslandMap.Building) -> float:
	return WS * (1.0 - 2.0 * lerpf(0.4, 0.12, b.window_size))


## Façades en relief : soubassement, bandeaux entre les étages, chaînes d'angle
## (de loin) ; appuis sous les fenêtres de la rue et, chez les plus aisés,
## linteaux et encadrements (de près). Calés sur la grille du shader.
static func _add_relief(batch: Batch, xf: Transform3D, b: IslandMap.Building, front: Face,
		rows: PackedInt32Array, rise: float, wealth: float, rng: RandomNumberGenerator) -> void:
	var w := b.size.x
	var d := b.size.z
	var light := b.color.lerp(Color.WHITE, 0.22)
	var dark := b.color.darkened(0.28)
	# Soubassement : du pied du bâtiment à 0,5 m au-dessus du sol de la rue.
	var plinth := maxf(rise, 0.0) + 0.5
	_box(batch.far, batch.far_colors, xf, Vector3(0, plinth * 0.5, 0), Vector3(w + 0.1, plinth, d + 0.1), dark)
	# Bandeaux : un tous les deux étages (tous chez les riches), sous le toit exclu.
	var step := 1 if wealth > 0.6 else 2
	var m := 1
	while m * FH < b.size.y - 1.2:
		if m % step == 0 or m == 1:
			_box(batch.far, batch.far_colors, xf, Vector3(0, m * FH + 0.05, 0), Vector3(w + 0.12, 0.16, d + 0.12), light)
		m += 1
	# Chaînes d'angle (pilastres aux quatre coins).
	if b.size.y > 6.0 and rng.randf() < 0.35 + wealth * 0.5:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_box(batch.far, batch.far_colors, xf, Vector3(sx * (w * 0.5 - 0.22), b.size.y * 0.5, sz * (d * 0.5 - 0.22)),
						Vector3(0.56, b.size.y - 0.4, 0.56), light)
	# Appuis (et linteaux, encadrements) des fenêtres de la façade sur rue.
	var ww := window_width(b)
	var framed := wealth > 0.55
	var sill_color := light if wealth > 0.3 else b.color.lerp(Color(0.7, 0.68, 0.62), 0.5)
	var cols := window_columns(b, front)
	for row in rows:
		var y0 := row * FH + WINDOW_BOTTOM * FH
		var y1 := row * FH + WINDOW_TOP * FH
		for u in cols:
			_box(batch.relief, batch.relief_colors, xf, front.point(u, y0 - 0.05, 0.07), front.size(ww + 0.22, 0.1, 0.16), sill_color)
			if framed:
				_box(batch.relief, batch.relief_colors, xf, front.point(u, y1 + 0.08, 0.05), front.size(ww + 0.3, 0.16, 0.1), sill_color)
				for side: float in [-1.0, 1.0]:
					_box(batch.relief, batch.relief_colors, xf, front.point(u + side * (ww * 0.5 + 0.06), (y0 + y1) * 0.5, 0.03),
							front.size(0.12, y1 - y0, 0.06), sill_color)


# --- Toits ----------------------------------------------------------------------

static func _add_parapet(batch: Batch, xf: Transform3D, b: IslandMap.Building) -> void:
	var w := b.size.x
	var d := b.size.z
	var top := b.size.y
	var wall := b.color.darkened(0.08)
	var t := 0.25
	var h := 0.9
	_box(batch.far, batch.far_colors, xf, Vector3(0, top + h * 0.5, d * 0.5 - t * 0.5), Vector3(w, h, t), wall)
	_box(batch.far, batch.far_colors, xf, Vector3(0, top + h * 0.5, -d * 0.5 + t * 0.5), Vector3(w, h, t), wall)
	_box(batch.far, batch.far_colors, xf, Vector3(w * 0.5 - t * 0.5, top + h * 0.5, 0), Vector3(t, h, d - 2.0 * t), wall)
	_box(batch.far, batch.far_colors, xf, Vector3(-w * 0.5 + t * 0.5, top + h * 0.5, 0), Vector3(t, h, d - 2.0 * t), wall)
	# Corniche juste sous le toit (aucune face confondue avec celles du bâtiment).
	_box(batch.far, batch.far_colors, xf, Vector3(0, top - 0.3, 0), Vector3(w + 0.36, 0.28, d + 0.36),
			b.color.lerp(Color.WHITE, 0.25))


## Toit à deux pans, faîtage dans le sens de la plus grande longueur. Les pans
## débordent des murs ; les pignons reprennent la couleur des murs.
static func _add_pitched_roof(kit: MeshKit, xf: Transform3D, b: IslandMap.Building, rng: RandomNumberGenerator) -> void:
	var along_x := b.size.x >= b.size.z
	var length := b.size.x if along_x else b.size.z
	var width := b.size.z if along_x else b.size.x
	var top := b.size.y
	var half := width * 0.5
	var rise := clampf(width * rng.randf_range(0.22, 0.34), 1.2, 4.0)
	var ridge := top + rise
	var over := 0.45
	var end_over := 0.3
	var thick := 0.18
	# Dessous du pan : passe un peu sous le haut du mur (pas de jour), monte au faîtage.
	var slope := (ridge - (top - 0.05)) / half
	var eave := top - 0.05 - slope * over
	var frame := xf * Transform3D(Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	var color := b.roof_color.darkened(rng.randf_range(0.0, 0.12))
	var x0 := -length * 0.5 - end_over
	var x1 := length * 0.5 + end_over
	for side in 2:
		var p: Array[Vector3] = []
		for i in 8:
			var x := x1 if i & 1 else x0
			var at_ridge := ((i & 4) != 0) == (side == 0)
			var z := 0.0 if at_ridge else (-(half + over) if side == 0 else half + over)
			var y := ridge if at_ridge else eave
			if i & 2:
				y += thick
			p.append(frame * Vector3(x, y, z))
		kit.add_hexahedron(p, color)
	# Faîtière.
	kit.add_box(Vector3(x1 - x0, 0.16, 0.4), frame * Transform3D(Basis.IDENTITY, Vector3(0, ridge + thick + 0.02, 0)),
			color.darkened(0.25))
	# Pignons.
	var wall := b.color
	var l := length * 0.5
	kit.add_triangle(frame * Vector3(l, top, -half), frame * Vector3(l, top, half), frame * Vector3(l, ridge, 0), wall)
	kit.add_triangle(frame * Vector3(-l, top, half), frame * Vector3(-l, top, -half), frame * Vector3(-l, ridge, 0), wall)


## Climatiseurs, réservoir d'eau, antennes, paraboles et cage d'escalier,
## posés sans se chevaucher sur le toit plat.
static func _add_roof_clutter(batch: Batch, xf: Transform3D, b: IslandMap.Building, top: float,
		rng: RandomNumberGenerator) -> void:
	var inset := 1.3 if b.roof == IslandMap.ROOF_PARAPET else 0.8
	var area := Vector2(b.size.x * 0.5 - inset, b.size.z * 0.5 - inset)
	if area.x < 1.0 or area.y < 1.0:
		return
	var taken: Array[Vector3] = []
	if b.details & IslandMap.DETAIL_STAIRWELL:
		var at := _free_spot(rng, area, 1.8, taken)
		if at != Vector3.INF:
			_box(batch.far, batch.far_colors, xf, Vector3(at.x, top + 1.4, at.z), Vector3(2.6, 2.8, 3.0),
					b.color.darkened(0.05))
			_box(batch.near, batch.near_colors, xf, Vector3(at.x, top + 1.0, at.z + 1.52), Vector3(0.9, 2.0, 0.06), DOOR)
	if b.details & IslandMap.DETAIL_WATER_TANK:
		var at := _free_spot(rng, area, 1.5, taken)
		if at != Vector3.INF:
			for corner in [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(-0.8, 0.8), Vector2(0.8, 0.8)]:
				_box(batch.far, batch.far_colors, xf, Vector3(at.x + corner.x, top + 0.8, at.z + corner.y),
						Vector3(0.14, 1.6, 0.14), IRON)
			var radius := rng.randf_range(1.05, 1.3)
			_cylinder(batch, xf, Vector3(at.x, top + 1.6, at.z), radius, 2.1, TANK_WOOD)
			_cylinder(batch, xf, Vector3(at.x, top + 3.7, at.z), radius + 0.12, 0.28, TANK_LID)
	if b.details & IslandMap.DETAIL_ROOF_AC:
		var count := clampi(int(b.size.x * b.size.z / 160.0) + 1, 1, 4)
		for i in count:
			var at := _free_spot(rng, area, 0.9, taken)
			if at == Vector3.INF:
				break
			var yaw := Basis(Vector3.UP, PI * 0.5 * rng.randi_range(0, 1))
			_box(batch.near, batch.near_colors, xf, Vector3(at.x, top + 0.4, at.z), Vector3(1.3, 0.8, 0.9), AC_GREY, yaw)
	if b.details & IslandMap.DETAIL_ANTENNA:
		var at := _free_spot(rng, area, 0.6, taken)
		if at != Vector3.INF:
			var h := rng.randf_range(2.5, 4.0)
			_box(batch.near, batch.near_colors, xf, Vector3(at.x, top + h * 0.5, at.z), Vector3(0.07, h, 0.07), ANTENNA)
			var turn := Basis(Vector3.UP, rng.randf() * PI)
			for k in 3:
				var y := top + h - 0.25 - k * 0.45
				_box(batch.near, batch.near_colors, xf, Vector3(at.x, y, at.z), Vector3(1.5 - k * 0.3, 0.05, 0.05),
						ANTENNA, turn)
	if b.details & IslandMap.DETAIL_DISH:
		var at := _free_spot(rng, area, 0.7, taken)
		if at != Vector3.INF:
			_box(batch.near, batch.near_colors, xf, Vector3(at.x, top + 0.45, at.z), Vector3(0.1, 0.9, 0.1), ANTENNA)
			var aim := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, deg_to_rad(55.0))
			var mount := xf * Transform3D(aim * Basis.from_scale(Vector3(1.1, 0.12, 1.1)), Vector3(at.x, top + 1.0, at.z))
			batch.cylinders.append(mount)
			batch.cylinder_colors.append(DISH)


## Un endroit libre du toit (centre local, y = 0), ou Vector3.INF.
static func _free_spot(rng: RandomNumberGenerator, area: Vector2, radius: float, taken: Array[Vector3]) -> Vector3:
	if area.x < radius or area.y < radius:
		return Vector3.INF
	for attempt in 8:
		var p := Vector3(rng.randf_range(-area.x + radius, area.x - radius), 0.0,
				rng.randf_range(-area.y + radius, area.y - radius))
		var ok := true
		for q in taken:
			if Vector2(p.x - q.x, p.z - q.z).length() < radius + q.y + 0.4:
				ok = false
				break
		if ok:
			# (y sert à garder le rayon de ce qui est posé.)
			taken.append(Vector3(p.x, radius, p.z))
			return p
	return Vector3.INF


# --- Façades ----------------------------------------------------------------------

## Porte d'entrée au rez-de-chaussée (hors des vitrines), avec son linteau et
## sa marche.
static func _add_door(batch: Batch, xf: Transform3D, b: IslandMap.Building, face: Face, rise: float,
		shopfronts: PackedVector2Array, rng: RandomNumberGenerator) -> void:
	var half := face.half_length - 1.3
	if half < 0.5:
		return
	for attempt in 6:
		var u := rng.randf_range(-half, half)
		var free := true
		for span in shopfronts:
			if u > span.x - 1.0 and u < span.y + 1.0:
				free = false
				break
		if not free:
			continue
		_box(batch.near, batch.near_colors, xf, face.point(u, rise + 1.15, 0.04), face.size(1.3, 2.3, 0.1), DOOR)
		_box(batch.near, batch.near_colors, xf, face.point(u, rise + 2.4, 0.06), face.size(1.7, 0.18, 0.14),
				b.color.lerp(Color.WHITE, 0.4))
		_box(batch.near, batch.near_colors, xf, face.point(u, rise + 0.07, 0.3), face.size(1.8, 0.14, 0.6),
				Color(0.55, 0.54, 0.52))
		return


## Balcons sous les fenêtres de la façade sur rue : partout, une colonne sur
## deux, ou seulement au milieu.
static func _add_balconies(batch: Batch, xf: Transform3D, b: IslandMap.Building, face: Face,
		rows: PackedInt32Array, wealth: float, rng: RandomNumberGenerator) -> void:
	var cols := window_columns(b, face)
	if cols.is_empty():
		return
	var pattern := rng.randi_range(0, 2)
	var rail := WHITE_RAIL if wealth > 0.6 else IRON
	var slab := b.color.lerp(Color(0.9, 0.9, 0.88), 0.5)
	var width := WS * 0.8
	for i in cols.size():
		if pattern == 1 and i % 2 == 1:
			continue
		if pattern == 2 and absf(cols[i]) > WS * 1.1:
			continue
		for m in rows:
			var y := m * FH + WINDOW_BOTTOM * FH - 0.12
			_box(batch.near, batch.near_colors, xf, face.point(cols[i], y, 0.5), face.size(width, 0.14, 1.0), slab)
			_box(batch.near, batch.near_colors, xf, face.point(cols[i], y + 0.5, 0.98), face.size(width, 0.88, 0.05), rail)


## Escalier de secours en fer sur deux colonnes de fenêtres, au bout de la
## façade : un palier à chaque étage, des volées entre les paliers.
static func _add_fire_escape(batch: Batch, xf: Transform3D, b: IslandMap.Building, face: Face,
		rows: PackedInt32Array, rng: RandomNumberGenerator) -> void:
	var cols := window_columns(b, face)
	if cols.size() < 3 or rows.size() < 2:
		return
	var at_end := rng.randf() < 0.5
	var u0 := cols[cols.size() - 2] if at_end else cols[0]
	var u1 := cols[cols.size() - 1] if at_end else cols[1]
	var mid := (u0 + u1) * 0.5
	var length := absf(u1 - u0) + WS * 0.8
	var depth := 1.3
	for i in rows.size():
		var y := rows[i] * FH + WINDOW_BOTTOM * FH - 0.1
		_box(batch.near, batch.near_colors, xf, face.point(mid, y, depth * 0.5), face.size(length, 0.08, depth), IRON)
		_box(batch.near, batch.near_colors, xf, face.point(mid, y + 0.95, depth), face.size(length, 0.05, 0.05), IRON)
		for end in [-1.0, 1.0]:
			_box(batch.near, batch.near_colors, xf, face.point(mid + end * length * 0.5, y + 0.5, depth * 0.5),
					face.size(0.05, 1.0, depth), IRON)
		if i + 1 < rows.size():
			# Volée en diagonale jusqu'au palier du dessus, côté extérieur.
			var y1 := rows[i + 1] * FH + WINDOW_BOTTOM * FH - 0.1
			var dir := 1.0 if i % 2 == 0 else -1.0
			var from := face.point(mid - dir * length * 0.35, y, depth * 0.72)
			var to := face.point(mid + dir * length * 0.35, y1, depth * 0.72)
			_beam(batch, xf, from, to, face.normal, 0.6, 0.07, IRON)


# --- Pièces -----------------------------------------------------------------------

## Boîte de taille `size` centrée en `center` (repère du bâtiment `xf`).
static func _box(list: Array[Transform3D], colors: PackedColorArray, xf: Transform3D, center: Vector3,
		size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	list.append(xf * Transform3D(turn * Basis.from_scale(size), center))
	colors.append(color)


## Planche de `from` à `to` (repère du bâtiment), large de `width` selon `side`.
static func _beam(batch: Batch, xf: Transform3D, from: Vector3, to: Vector3, side: Vector3, width: float,
		thickness: float, color: Color) -> void:
	var along := to - from
	var x := along
	var z := side.normalized() * width
	var y := z.normalized().cross(along.normalized()) * thickness
	batch.near.append(xf * Transform3D(Basis(x, y, z), (from + to) * 0.5))
	batch.near_colors.append(color)


## Cylindre vertical de rayon `radius`, haut de `height`, posé sur `base`.
static func _cylinder(batch: Batch, xf: Transform3D, base: Vector3, radius: float, height: float, color: Color) -> void:
	batch.cylinders.append(xf * Transform3D(Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0)),
			base + Vector3.UP * height * 0.5))
	batch.cylinder_colors.append(color)


## Maillages unitaires : cube de 1 m et cylindre de 1 m de diamètre et de haut,
## centrés, blancs (la couleur vient de l'instance).
static func unit_box() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.add_box(Vector3.ONE, Transform3D.IDENTITY, Color.WHITE)
	return kit.commit(MeshKit.vertex_color_material(0.85))


static func unit_cylinder() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.add_cylinder(0.5, 0.5, 1.0, 8, Transform3D.IDENTITY, Color.WHITE)
	return kit.commit(MeshKit.vertex_color_material(0.85))
