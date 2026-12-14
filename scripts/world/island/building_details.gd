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
const GLASS_RAIL := Color(0.55, 0.76, 0.8)
const HVAC := Color(0.7, 0.72, 0.7)
const PAD := Color(0.24, 0.25, 0.27)
const PAD_MARK := Color(0.95, 0.95, 0.92)
const PAD_RING := Color(1.0, 0.78, 0.1)
const MAST_RED := Color(0.85, 0.12, 0.1)
const PIPE := Color(0.56, 0.5, 0.42)
const SHUTTER := Color(0.62, 0.64, 0.66)
const BUMPER := Color(0.95, 0.75, 0.1)
const SILO := Color(0.82, 0.82, 0.78)
const BRICK := Color(0.56, 0.27, 0.2)
const ANTENNA := Color(0.5, 0.5, 0.52)

const FH := IslandMap.FLOOR_HEIGHT
const WS := IslandMap.WINDOW_SPACING
## Bas et haut d'une fenêtre dans son étage (fractions de FH, comme le shader).
const WINDOW_BOTTOM := 0.3
const WINDOW_TOP := 0.85
## Marquise des entrées (largeur, hauteur au-dessus du seuil, avancée).
const MARQUEE_WIDTH := 3.4
const MARQUEE_HEIGHT := 2.85
const MARQUEE_DEPTH := 2.2
## Côtés des dômes, écart entre deux sheds (m).
const DOME_SEGMENTS := 8
const SAWTOOTH_PITCH := 5.0
## Hauteur au plus d'une flèche (sans son mât de 8 m au plus).
const SPIRE_MAX := 24.0
## Quai de chargement : hauteur et avancée de la dalle (m).
const DOCK_HEIGHT := 1.1
const DOCK_DEPTH := 1.6
const DARK := Color(0.12, 0.12, 0.14)
const LAMP_BOX := Color(1.0, 0.85, 0.55)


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
	# Repère calé sur la grille des étages : au pied de l'immeuble, même pour
	# un gradin posé sur un toit (`lift` : hauteur de sa base au-dessus).
	var lift := b.lift()
	var xf := Transform3D(Basis(Vector3.UP, b.yaw), b.position - Vector3.UP * lift)
	var top := lift + b.size.y
	var front := Face.new(Vector3(0, 0, b.front if b.front != 0.0 else 1.0), b)
	var back := Face.new(-front.normal, b)
	# Étages entièrement hors de terre côté rue.
	var rise := maxf(ground - b.position.y, lift - 2.0 + 0.1) if lift > 0.0 else ground - b.position.y
	var rows := window_rows(b, rise, top)
	var door_u := INF
	if lift <= 0.0 and rise < 1.5:
		door_u = _add_door(batch, xf, b, front, rise, shopfronts, rng)
	_add_relief(batch, xf, b, front, rows, rise, wealth, rng)
	match b.roof:
		IslandMap.ROOF_PARAPET:
			_add_parapet(batch, xf, b, top)
		IslandMap.ROOF_PITCHED:
			_add_pitched_roof(batch.roofs, xf, b, rng, top)
		IslandMap.ROOF_PYRAMID, IslandMap.ROOF_SPIRE:
			_add_pyramid(batch, xf, b, top, b.roof == IslandMap.ROOF_SPIRE, rng)
		IslandMap.ROOF_DOME:
			_add_dome(batch, xf, b, top)
		IslandMap.ROOF_SAWTOOTH:
			_add_sawtooth(batch.roofs, xf, b, top)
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
	if b.details & IslandMap.DETAIL_MARQUEE and door_u != INF:
		_add_marquee(batch, xf, b, front, rise, door_u, wealth)
	if b.roof == IslandMap.ROOF_FLAT or b.roof == IslandMap.ROOF_PARAPET:
		_add_roof_clutter(batch, xf, b, top, rng)
	_add_industry(batch, xf, b, front, back, top, lift)


## Étages (m ≥ 1) dont les fenêtres sont entières et au-dessus du sol `rise`
## (hauteur du sol au-dessus de la base du bâtiment).
static func window_rows(b: IslandMap.Building, rise := 0.0, top := -1.0) -> PackedInt32Array:
	if top < 0.0:
		top = b.lift() + b.size.y
	var rows := PackedInt32Array()
	var m := 1
	while m * FH + WINDOW_TOP * FH < top - 1.0:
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
	var lift := b.lift()
	var top := lift + b.size.y
	var light := b.color.lerp(Color.WHITE, 0.22)
	var dark := b.color.darkened(0.28)
	# Soubassement : du pied du bâtiment à 0,5 m au-dessus du sol de la rue.
	if lift <= 0.0:
		var plinth := maxf(rise, 0.0) + 0.5
		_box(batch.far, batch.far_colors, xf, Vector3(0, plinth * 0.5, 0), Vector3(w + 0.1, plinth, d + 0.1), dark)
	# Bandeaux : un tous les deux étages (tous chez les riches), sous le toit exclu.
	var step := 1 if wealth > 0.6 else 2
	var m := maxi(ceili((lift + 0.6) / FH), 1)
	while m * FH < top - 1.2:
		if m % step == 0 or m == 1:
			_box(batch.far, batch.far_colors, xf, Vector3(0, m * FH + 0.05, 0), Vector3(w + 0.12, 0.16, d + 0.12), light)
		m += 1
	# Chaînes d'angle (pilastres aux quatre coins).
	if b.size.y > 6.0 and rng.randf() < 0.35 + wealth * 0.5:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_box(batch.far, batch.far_colors, xf, Vector3(sx * (w * 0.5 - 0.22), lift + b.size.y * 0.5, sz * (d * 0.5 - 0.22)),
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

static func _add_parapet(batch: Batch, xf: Transform3D, b: IslandMap.Building, top: float) -> void:
	var w := b.size.x
	var d := b.size.z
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
static func _add_pitched_roof(kit: MeshKit, xf: Transform3D, b: IslandMap.Building, rng: RandomNumberGenerator,
		top: float) -> void:
	var along_x := b.size.x >= b.size.z
	var length := b.size.x if along_x else b.size.z
	var width := b.size.z if along_x else b.size.x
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


## Couronnement en pyramide (toit de cuivre, d'ardoise) ou en flèche (plus
## haute, pointue, avec un mât et sa lampe d'avion), posé sur une corniche.
static func _add_pyramid(batch: Batch, xf: Transform3D, b: IslandMap.Building, top: float, spire: bool,
		rng: RandomNumberGenerator) -> void:
	var w := b.size.x
	var d := b.size.z
	var small := minf(w, d)
	_box(batch.far, batch.far_colors, xf, Vector3(0, top + 0.2, 0), Vector3(w + 0.4, 0.4, d + 0.4),
			b.color.lerp(Color.WHITE, 0.3))
	var height := minf(small * (rng.randf_range(1.1, 1.6) if spire else rng.randf_range(0.3, 0.45)), SPIRE_MAX)
	var tip := Vector2(0.3, 0.3) if spire else Vector2(w, d) * 0.12
	var y0 := top + 0.4
	batch.roofs.add_frustum(Vector2(w - 0.3, d - 0.3), tip, y0, y0 + height, b.roof_color, 0.0, 0.0, xf)
	if spire:
		var mast := minf(small * 0.5, 8.0)
		_box(batch.far, batch.far_colors, xf, Vector3(0, y0 + height + mast * 0.5, 0), Vector3(0.18, mast, 0.18), ANTENNA)
		_box(batch.far, batch.far_colors, xf, Vector3(0, y0 + height + mast, 0), Vector3(0.4, 0.4, 0.4), Color(0.9, 0.15, 0.12))
	else:
		# Lanterne au sommet (petit pavillon).
		_box(batch.far, batch.far_colors, xf, Vector3(0, y0 + height + 0.6, 0), Vector3(tip.x * 0.8, 1.2, tip.y * 0.8),
				b.color.lerp(Color.WHITE, 0.3))


## Dôme : tambour octogonal puis trois anneaux qui se resserrent, lanterne.
static func _add_dome(batch: Batch, xf: Transform3D, b: IslandMap.Building, top: float) -> void:
	var r := minf(b.size.x, b.size.z) * 0.38
	var drum := r * 0.45
	var trim := b.color.lerp(Color.WHITE, 0.3)
	batch.roofs.add_cylinder(r, r, drum, DOME_SEGMENTS, xf * Transform3D(Basis.IDENTITY, Vector3(0, top + drum * 0.5, 0)), trim)
	var y := top + drum
	var rings := [1.0, 0.92, 0.7, 0.38, 0.0]
	var heights := [0.0, 0.38, 0.7, 0.92, 1.0]
	for k in rings.size() - 1:
		var y0: float = y + float(heights[k]) * r * 0.9
		var y1: float = y + float(heights[k + 1]) * r * 0.9
		var r0: float = r * float(rings[k])
		var r1: float = r * float(rings[k + 1])
		batch.roofs.add_cylinder(r0, r1, y1 - y0, DOME_SEGMENTS,
				xf * Transform3D(Basis.IDENTITY, Vector3(0, (y0 + y1) * 0.5, 0)), b.roof_color, false)
	_box(batch.far, batch.far_colors, xf, Vector3(0, y + r * 0.9 + 0.7, 0), Vector3(0.7, 1.4, 0.7), trim)


## Sheds en dents de scie (entrepôts, ateliers du port) : pans de tôle qui
## montent vers une verrière verticale, faîtages parallèles à la façade.
static func _add_sawtooth(kit: MeshKit, xf: Transform3D, b: IslandMap.Building, top: float) -> void:
	var w := b.size.x
	var d := b.size.z
	var teeth := maxi(roundi(d / SAWTOOTH_PITCH), 2)
	var pitch := d / teeth
	var h := clampf(pitch * 0.45, 1.2, 2.4)
	var glass := Color(0.32, 0.4, 0.46)
	for k in teeth:
		var z0 := -d * 0.5 + k * pitch
		var z1 := z0 + pitch
		var a := xf * Vector3(-w * 0.5, top, z0)
		var bb := xf * Vector3(w * 0.5, top, z0)
		var c := xf * Vector3(w * 0.5, top + h, z1)
		var e := xf * Vector3(-w * 0.5, top + h, z1)
		var f := xf * Vector3(w * 0.5, top, z1)
		var g := xf * Vector3(-w * 0.5, top, z1)
		_quad_out(kit, a, bb, c, e, xf * Vector3(0, top - 5.0, z1), b.roof_color.darkened(0.04 * (k % 2)))
		_quad_out(kit, g, f, c, e, xf * Vector3(0, top, z0), glass)
		_tri_out(kit, a, g, e, xf * Vector3(0, top, (z0 + z1) * 0.5), b.color)
		_tri_out(kit, bb, f, c, xf * Vector3(0, top, (z0 + z1) * 0.5), b.color)


## Triangle tourné vers l'extérieur (à l'opposé de `inside`).
static func _tri_out(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		kit.add_triangle(a, c, b, color)
	else:
		kit.add_triangle(a, b, c, color)


static func _quad_out(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, color: Color) -> void:
	_tri_out(kit, a, b, c, inside, color)
	_tri_out(kit, a, c, d, inside, color)


## Climatiseurs, réservoir d'eau, antennes, paraboles et cage d'escalier,
## posés sans se chevaucher sur le toit plat.
static func _add_roof_clutter(batch: Batch, xf: Transform3D, b: IslandMap.Building, top: float,
		rng: RandomNumberGenerator) -> void:
	var inset := 1.3 if b.roof == IslandMap.ROOF_PARAPET else 0.8
	var area := Vector2(b.size.x * 0.5 - inset, b.size.z * 0.5 - inset)
	if area.x < 1.0 or area.y < 1.0:
		return
	var taken: Array[Vector3] = []
	if b.upper.size != Vector2.ZERO:
		# Le gradin posé dessus : des disques qui couvrent son emprise.
		var r := minf(b.upper.size.x, b.upper.size.y) * 0.5
		var c := b.upper.get_center()
		var n := ceili(maxf(b.upper.size.x, b.upper.size.y) / (2.0 * r))
		var long_x := b.upper.size.x >= b.upper.size.y
		var span := maxf(b.upper.size.x, b.upper.size.y) - 2.0 * r
		for k in n + 1:
			var t := -span * 0.5 + span * k / maxf(n, 1)
			var at := c + (Vector2(t, 0.0) if long_x else Vector2(0.0, t))
			taken.append(Vector3(at.x, r * 1.42, at.y))
	if b.details & IslandMap.DETAIL_HELIPAD:
		var side := minf(b.size.x, b.size.z) - 2.0 * inset - 0.4
		_add_helipad(batch, xf, top, side)
		taken.append(Vector3(0.0, side * 0.5, 0.0))
	if b.details & IslandMap.DETAIL_HVAC:
		for k in 2:
			var at := _free_spot(rng, area, 2.0, taken)
			if at == Vector3.INF:
				break
			_add_hvac(batch, xf, Vector3(at.x, top, at.z), rng)
	if b.details & IslandMap.DETAIL_MAST:
		var at := _free_spot(rng, area, 1.2, taken)
		if at != Vector3.INF:
			_add_mast(batch, xf, Vector3(at.x, top, at.z), rng.randf_range(9.0, 15.0))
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


# --- Kit architectural (jalon « Monde », étape 2) ----------------------------------

## Hélisurface décorative : dalle sombre, « H » blanc, cercle jaune, balises.
static func _add_helipad(batch: Batch, xf: Transform3D, top: float, side: float) -> void:
	var y := top + 0.08
	_box(batch.far, batch.far_colors, xf, Vector3(0, y, 0), Vector3(side, 0.16, side), PAD)
	var h := side * 0.28
	_box(batch.far, batch.far_colors, xf, Vector3(-h * 0.4, y + 0.1, 0), Vector3(h * 0.18, 0.04, h), PAD_MARK)
	_box(batch.far, batch.far_colors, xf, Vector3(h * 0.4, y + 0.1, 0), Vector3(h * 0.18, 0.04, h), PAD_MARK)
	_box(batch.far, batch.far_colors, xf, Vector3(0, y + 0.1, 0), Vector3(h * 0.8, 0.04, h * 0.16), PAD_MARK)
	var r := side * 0.4
	for k in 12:
		var a := TAU * k / 12.0
		_box(batch.near, batch.near_colors, xf, Vector3(cos(a) * r, y + 0.1, sin(a) * r), Vector3(0.25, 0.04, TAU * r / 12.0 * 0.9),
				PAD_RING, Basis(Vector3.UP, -a))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(batch.near, batch.near_colors, xf, Vector3(sx * side * 0.47, y + 0.2, sz * side * 0.47), Vector3(0.25, 0.25, 0.25),
					Color(0.2, 0.9, 0.35))


## Groupe de climatisation : caisson à ailettes, deux ventilateurs dessus.
static func _add_hvac(batch: Batch, xf: Transform3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var turn := Basis(Vector3.UP, PI * 0.5 * rng.randi_range(0, 1))
	_box(batch.far, batch.far_colors, xf, at + Vector3(0, 0.85, 0), Vector3(3.2, 1.7, 1.9), HVAC, turn)
	for k in 4:
		_box(batch.near, batch.near_colors, xf, at + turn * Vector3(-1.2 + k * 0.8, 0.85, 0.97), Vector3(0.06, 1.4, 0.04),
				HVAC.darkened(0.3), turn)
	for side: float in [-0.75, 0.75]:
		var c := xf * Transform3D(turn, at + turn * Vector3(side, 1.78, 0))
		batch.cylinders.append(c * Transform3D(Basis.from_scale(Vector3(1.2, 0.16, 1.2)), Vector3.ZERO))
		batch.cylinder_colors.append(DARK)


## Mât radio en treillis : trois montants qui se resserrent, entretoises tous
## les deux mètres, feu rouge au sommet.
static func _add_mast(batch: Batch, xf: Transform3D, at: Vector3, height: float) -> void:
	var foot := 1.0
	var head := 0.25
	var legs: Array[Vector3] = []
	for k in 3:
		var a := TAU * k / 3.0
		legs.append(Vector3(cos(a), 0.0, sin(a)))
	for leg in legs:
		_beam(batch, xf, at + leg * foot, at + leg * head + Vector3.UP * height, leg.cross(Vector3.UP), 0.1, 0.1, ANTENNA)
	var y := 2.0
	while y < height - 0.5:
		var r := lerpf(foot, head, y / height) * 0.866
		for k in 3:
			var a := TAU * (k + 0.5) / 3.0
			var mid := Vector3(cos(a), 0.0, sin(a)) * r * 0.58
			_box(batch.near, batch.near_colors, xf, at + mid + Vector3.UP * y, Vector3(r * 2.0, 0.05, 0.05), ANTENNA,
					Basis(Vector3.UP, -a + PI * 0.5))
		y += 2.0
	_box(batch.far, batch.far_colors, xf, at + Vector3.UP * (height + 0.2), Vector3(0.35, 0.35, 0.35), MAST_RED)


## L'industrie : tuyauteries en façade, cheminée de briques, quai de
## chargement à volets roulants, silos.
static func _add_industry(batch: Batch, xf: Transform3D, b: IslandMap.Building, front: Face, back: Face,
		top: float, lift: float) -> void:
	if b.details & IslandMap.DETAIL_PIPES:
		var side := Face.new(Vector3.RIGHT, b)
		var span := side.half_length * 0.7
		var y := minf(top - 1.5, FH * 1.5)
		for k in 2:
			var out := 0.35 + k * 0.45
			var r := 0.22 - k * 0.06
			# Horizontale le long du mur, puis descente au sol à chaque bout.
			var h_mid := side.point(0.0, y - k * 0.7, out)
			batch.cylinders.append(xf * Transform3D(_axis_basis(side.along, r, span * 2.0), h_mid))
			batch.cylinder_colors.append(PIPE)
			for end: float in [-1.0, 1.0]:
				var foot := side.point(end * span, (y - k * 0.7) * 0.5, out)
				batch.cylinders.append(xf * Transform3D(_axis_basis(Vector3.UP, r, y - k * 0.7), foot))
				batch.cylinder_colors.append(PIPE)
	if b.details & IslandMap.DETAIL_CHIMNEY:
		for part in chimney_parts(b):
			var c: Vector3 = part[0]
			var radius: float = part[1]
			var height: float = part[2]
			_cylinder(batch, xf, Vector3(c.x, lift + c.y, c.z), radius, height, part[3])
	if b.details & IslandMap.DETAIL_DOCK:
		var dock := dock_box(b)
		_box(batch.far, batch.far_colors, xf, dock.position + dock.size * 0.5 + Vector3.UP * lift, dock.size, Color(0.6, 0.6, 0.58))
		var doors := maxi(int(back.half_length * 2.0 / 7.0) - 1, 1)
		doors = mini(doors, 3)
		for k in doors:
			var u := (k - (doors - 1) * 0.5) * 5.0
			_box(batch.far, batch.far_colors, xf, back.point(u, lift + DOCK_HEIGHT + 2.0, 0.04), back.size(3.6, 4.0, 0.08), SHUTTER)
			for m in 6:
				_box(batch.near, batch.near_colors, xf, back.point(u, lift + DOCK_HEIGHT + 0.4 + m * 0.65, 0.1),
						back.size(3.5, 0.06, 0.06), SHUTTER.darkened(0.25))
			for e: float in [-1.0, 1.0]:
				_box(batch.near, batch.near_colors, xf, back.point(u + e * 1.4, lift + DOCK_HEIGHT - 0.45, DOCK_DEPTH + 0.1),
						back.size(0.35, 0.5, 0.2), BUMPER)
			_box(batch.near, batch.near_colors, xf, back.point(u, lift + DOCK_HEIGHT + 4.4, 0.25), back.size(0.6, 0.2, 0.4), LAMP_BOX)
	if b.details & IslandMap.DETAIL_SILOS:
		for silo in silo_parts(b):
			var c: Vector3 = silo[0]
			var radius: float = silo[1]
			var height: float = silo[2]
			_cylinder(batch, xf, Vector3(c.x, lift + c.y, c.z), radius, height, SILO)
			# Chapeau conique (cylindre aplati, plus large) et cerclages.
			_cylinder(batch, xf, Vector3(c.x, lift + c.y + height, c.z), radius * 0.6, 0.8, SILO.darkened(0.15))
			for k in 3:
				_cylinder(batch, xf, Vector3(c.x, lift + c.y + height * (0.25 + k * 0.25), c.z), radius + 0.05, 0.15, SILO.darkened(0.3))


## Base d'un cylindre unitaire couché le long de `axis` (rayon, longueur).
static func _axis_basis(axis: Vector3, radius: float, length: float) -> Basis:
	var y := axis.normalized()
	var x := Vector3.UP.cross(y)
	if x.length_squared() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x * radius * 2.0, y * length, z * radius * 2.0)


## Cheminée d'usine (repère du bâtiment, pied de l'immeuble) : liste de
## [centre du pied, rayon, hauteur, couleur] ; fût de briques et bagues
## blanches. Sert aussi aux collisions (IslandBuilder).
static func chimney_parts(b: IslandMap.Building) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = b.detail_seed + 7
	var corner := Vector3((b.size.x * 0.5 - 2.0) * (1.0 if rng.randf() < 0.5 else -1.0), b.size.y,
			(b.size.z * 0.5 - 2.0) * -(b.front if b.front != 0.0 else 1.0))
	var height := rng.randf_range(12.0, 20.0)
	var parts := [[corner, 1.0, height, BRICK]]
	parts.append([corner + Vector3.UP * (height - 2.5), 1.08, 0.6, PAD_MARK])
	parts.append([corner + Vector3.UP * (height - 1.2), 1.08, 0.6, PAD_MARK])
	return parts


## Silos derrière le bâtiment, dans son emprise : [centre du pied, rayon,
## hauteur] (repère du bâtiment, pied de l'immeuble). Sert aussi aux collisions.
static func silo_parts(b: IslandMap.Building) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = b.detail_seed + 11
	var back := -(b.front if b.front != 0.0 else 1.0)
	var radius := clampf(b.size.z * 0.18, 2.0, 3.5)
	var count := clampi(int((b.size.x - 2.0) / (radius * 2.0 + 0.6)), 1, 4)
	var height := b.size.y + rng.randf_range(6.0, 12.0)
	var out := []
	for k in count:
		var x := (k - (count - 1) * 0.5) * (radius * 2.0 + 0.6)
		out.append([Vector3(x, 0.0, back * (b.size.z * 0.5 - radius - 0.4)), radius, height])
	return out


## Quai de chargement contre la façade arrière (repère du bâtiment, pied de
## l'immeuble) : coin bas et taille. Sert aussi aux collisions.
static func dock_box(b: IslandMap.Building) -> AABB:
	var back := -(b.front if b.front != 0.0 else 1.0)
	var length := minf(b.size.x - 2.0, 16.0)
	var z0 := b.size.z * 0.5 if back > 0.0 else -b.size.z * 0.5 - DOCK_DEPTH
	return AABB(Vector3(-length * 0.5, 0.0, z0), Vector3(length, DOCK_HEIGHT, DOCK_DEPTH))


# --- Façades ----------------------------------------------------------------------

## Porte d'entrée au rez-de-chaussée (hors des vitrines), avec son linteau et
## sa marche.
static func _add_door(batch: Batch, xf: Transform3D, b: IslandMap.Building, face: Face, rise: float,
		shopfronts: PackedVector2Array, rng: RandomNumberGenerator) -> float:
	var half := face.half_length - 1.3
	if half < 0.5:
		return INF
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
		return u
	return INF


## Marquise au-dessus de la porte (jalon « Monde ») : dalle plate qui avance
## sur le trottoir, bandeau de rive, deux poteaux fins ; chromée chez les
## riches, peinte ailleurs.
static func _add_marquee(batch: Batch, xf: Transform3D, b: IslandMap.Building, face: Face, rise: float,
		u: float, wealth: float) -> void:
	var width := minf(MARQUEE_WIDTH, face.half_length * 2.0 - 0.6)
	var y := rise + MARQUEE_HEIGHT
	var edge := WHITE_RAIL if wealth > 0.6 else b.color.darkened(0.45)
	_box(batch.near, batch.near_colors, xf, face.point(u, y, MARQUEE_DEPTH * 0.5), face.size(width, 0.16, MARQUEE_DEPTH),
			Color(0.93, 0.9, 0.82))
	_box(batch.near, batch.near_colors, xf, face.point(u, y + 0.12, MARQUEE_DEPTH - 0.04), face.size(width + 0.08, 0.32, 0.1), edge)
	for side: float in [-1.0, 1.0]:
		_box(batch.near, batch.near_colors, xf, face.point(u + side * (width * 0.5 - 0.15), y * 0.5 + rise * 0.5,
				MARQUEE_DEPTH - 0.2), face.size(0.08, y - rise, 0.08), IRON if wealth <= 0.6 else WHITE_RAIL)


## Balcons sous les fenêtres de la façade sur rue : partout, une colonne sur
## deux, ou seulement au milieu.
static func _add_balconies(batch: Batch, xf: Transform3D, b: IslandMap.Building, face: Face,
		rows: PackedInt32Array, wealth: float, rng: RandomNumberGenerator) -> void:
	var cols := window_columns(b, face)
	if cols.is_empty():
		return
	var pattern := rng.randi_range(0, 2)
	# Balcons vitrés chez les plus riches (garde-corps de verre teinté).
	var rail := GLASS_RAIL if wealth > 0.85 else (WHITE_RAIL if wealth > 0.6 else IRON)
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
