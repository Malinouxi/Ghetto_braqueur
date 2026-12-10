class_name ServiceModel
extends RefCounted
## Le commissariat et l'hôpital, modélisés en code (boîtes low-poly) : un
## bâtiment au fond de l'emprise et une cour devant, sur le terrain, où l'on
## ressort (et où sont garées les voitures de patrouille).
##
## Repère local : centre de l'emprise, plancher du bâtiment en y = 0, x le long
## de la rue, la rue vers -Z.

const COMMISSARIAT := &"commissariat"
const HOPITAL := &"hopital"

## Emprise (largeur, hauteur du bâtiment, profondeur cour comprise).
const SIZES := {
	&"commissariat": Vector3(18.0, 7.6, 18.0),
	&"hopital": Vector3(24.0, 10.8, 19.0),
}
## Profondeur de la cour devant le bâtiment (m).
const COURTYARD := 8.0
## Épaisseur de la dalle du toit, posée sur le bâtiment.
const ROOF_SLAB := 0.3

const WHITE := Color(0.9, 0.89, 0.84)
const CONCRETE := Color(0.55, 0.54, 0.52)
const DARK := Color(0.1, 0.1, 0.13)
const GLASS := Color(0.16, 0.22, 0.3)
const POLICE_BLUE := Color(0.12, 0.25, 0.6)
const HOSPITAL_RED := Color(0.85, 0.1, 0.1)
const WINDOW_LIT := Color(1.0, 0.9, 0.62)
const STEEL_GREY := Color(0.6, 0.62, 0.64)


static func size_of(kind: StringName) -> Vector3:
	if LandmarkModel.has_kind(kind):
		return LandmarkModel.size_of(kind)
	return SIZES.get(kind, Vector3(16.0, 7.0, 16.0))


## Dessus du toit (dalle comprise), au-dessus du plancher : on y marche (J7 :
## l'hélistation de l'hôpital).
static func roof_height(kind: StringName) -> float:
	return size_of(kind).y + ROOF_SLAB


## Façade du bâtiment (z local, côté cour).
static func facade_z(kind: StringName) -> float:
	if LandmarkModel.has_kind(kind):
		return LandmarkModel.facade_z(kind)
	return -size_of(kind).z * 0.5 + COURTYARD


## Dans la cour, devant la porte : on ressort là.
static func exit_local(kind: StringName) -> Vector3:
	if LandmarkModel.has_kind(kind):
		return LandmarkModel.exit_local(kind)
	return Vector3(0.0, 0.0, facade_z(kind) - 2.6)


## Places des voitures de patrouille dans la cour du commissariat : de biais,
## de part et d'autre de la porte, le nez vers la rue.
static func parking_spots(kind: StringName) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if kind != COMMISSARIAT:
		return out
	var hx := size_of(kind).x * 0.5
	var z := facade_z(kind) - 3.4
	for side: float in [-1.0, 1.0]:
		out.append(Transform3D(Basis(Vector3.UP, side * 0.35), Vector3(side * (hx - 3.2), 0.0, z)))
	return out


## Enseignes : [texte, position locale, hauteur des lettres (m), couleur].
static func signs(kind: StringName) -> Array:
	var s := size_of(kind)
	# Devant les panneaux (face avant à facade_z - 0,14).
	var fz := facade_z(kind) - 0.2
	if kind == COMMISSARIAT:
		return [
			["POLICÍA", Vector3(0.0, s.y - 1.15, fz), 1.15, Color(0.85, 0.92, 1.0)],
			["COMISARÍA CENTRAL", Vector3(0.0, 3.45, fz - 0.6), 0.32, Color(1, 1, 1)],
		]
	return [
		["HOSPITAL", Vector3(-s.x * 0.18, s.y - 1.3, fz), 1.2, Color(1.0, 0.88, 0.88)],
		# Posée sur le bord avant de l'auvent.
		["URGENCIAS", Vector3(0.0, 3.68, fz - 3.9), 0.42, Color(1.0, 0.35, 0.3)],
	]


## Maillage (trois surfaces : murs, lumières, vitres) et formes de collision.
## Renvoie {"mesh": ArrayMesh, "shapes": [[Shape3D, Transform3D], ...]}.
static func build(kind: StringName, foundation: float) -> Dictionary:
	var parts := {"main": MeshKit.new(), "lights": MeshKit.new(), "glass": MeshKit.new(), "shapes": []}
	if kind == COMMISSARIAT:
		_build_commissariat(parts, foundation)
	else:
		_build_hospital(parts, foundation)
	var mesh: ArrayMesh = (parts["main"] as MeshKit).commit(MeshKit.vertex_color_material(0.8))
	(parts["lights"] as MeshKit).commit(MeshKit.vertex_color_material(0.4, true), mesh)
	(parts["glass"] as MeshKit).commit(VehicleModel.glass_material(), mesh)
	return {"mesh": mesh, "shapes": parts["shapes"]}


# --- Commissariat ---------------------------------------------------------------------

static func _build_commissariat(parts: Dictionary, foundation: float) -> void:
	var kind := COMMISSARIAT
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var hx := s.x * 0.5
	_block(parts, s.x, s.y, depth, cz, foundation, WHITE)
	# Bandeaux bleus (étage et corniche) sur trois faces.
	for y: float in [3.2, s.y - 0.25]:
		_band(kit, s.x, depth, cz, y, 0.35 if y < 4.0 else 0.5, POLICE_BLUE)
	# Fenêtres en bandeau, deux niveaux.
	_window_rows(parts, s.x, depth, fz, cz, [1.2, 4.4], 1.4, 2.6)
	# Entrée : porche en retrait, marches, marquise et lanternes bleues.
	_box(kit, Vector3(4.2, 3.0, 0.4), Vector3(0, 1.5, fz - 0.05), DARK)
	(parts["glass"] as MeshKit).add_box(Vector3(3.0, 2.4, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, 1.2, fz - 0.27)), GLASS)
	_box(kit, Vector3(5.6, 0.25, 2.2), Vector3(0, 3.1, fz - 1.1), POLICE_BLUE)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.18, 3.0, 0.18), Vector3(side * 2.6, 1.5, fz - 2.05), WHITE)
		_box(lights, Vector3(0.36, 0.5, 0.36), Vector3(side * 2.6, 2.6, fz - 0.45), Color(0.3, 0.55, 1.0))
	_steps(parts, 5.0, fz, foundation)
	# Grand panneau sous l'enseigne.
	_box(kit, Vector3(9.5, 1.7, 0.18), Vector3(0, s.y - 1.15, fz - 0.05), POLICE_BLUE.darkened(0.3))
	# Mât et drapeau dans la cour.
	var pole := Vector3(-hx + 1.2, 0.0, fz - 6.6)
	kit.add_cylinder(0.07, 0.05, 9.0, 6, Transform3D(Basis.IDENTITY, pole + Vector3(0, 3.5, 0)), Color(0.8, 0.8, 0.82))
	for i in 3:
		var c: Color = [Color(0.1, 0.5, 0.25), Color(0.97, 0.97, 0.95), Color(0.85, 0.15, 0.15)][i]
		_box(kit, Vector3(0.04, 0.33, 1.6), pole + Vector3(0.0, 7.6 - i * 0.33, 0.85), c)
	# Bordures basses de la cour (sur les côtés).
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.3, 1.5, COURTYARD - 1.0), Vector3(side * (hx - 0.2), -0.5, fz - COURTYARD * 0.5 - 0.5), CONCRETE)
	# Modèles (5/6) : toit équipé (climatiseurs, local technique, mât radio à
	# feu rouge), descentes d'eau, caméras, bornes devant les marches, écusson.
	_roof_gear(parts, s.x, s.y, depth, cz, Rect2(-hx + 1.5, cz - depth * 0.5 + 1.5, s.x - 3.0, depth - 3.0), 31)
	var mast := Vector3(-hx + 2.0, s.y + ROOF_SLAB, back - 2.0)
	kit.add_cylinder(0.08, 0.04, 6.0, 6, Transform3D(Basis.IDENTITY, mast + Vector3(0, 3.0, 0)), Color(0.7, 0.7, 0.72))
	for y: float in [1.5, 3.0, 4.5]:
		_box(kit, Vector3(1.1 - y * 0.12, 0.04, 0.04), mast + Vector3(0, y, 0), Color(0.7, 0.7, 0.72))
	_box(lights, Vector3(0.18, 0.18, 0.18), mast + Vector3(0, 6.05, 0), Color(1.0, 0.15, 0.1))
	_downpipes(kit, s.x, s.y, fz, back, WHITE.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		_camera(kit, Vector3(side * (hx - 0.4), s.y - 1.0, fz - 0.05), side)
		for k in 3:
			var at := Vector3(side * (2.9 + k * 0.9), 0.0, fz - 2.6)
			kit.add_cylinder(0.12, 0.12, 0.8, 8, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.4, 0)), Color(0.18, 0.2, 0.24))
			_box(kit, Vector3(0.26, 0.06, 0.26), at + Vector3(0, 0.82, 0), POLICE_BLUE)
	# Écusson (étoile dorée sur disque bleu) au-dessus de la marquise.
	var badge := Vector3(0, 4.15, fz - 0.12)
	kit.add_cylinder(0.55, 0.55, 0.08, 12, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), badge), POLICE_BLUE)
	for i in 5:
		var a := TAU * i / 5.0
		_box(kit, Vector3(0.14, 0.5, 0.05), badge + Vector3(sin(a) * 0.18, cos(a) * 0.18, -0.05), Color(0.95, 0.78, 0.25))


# --- Hôpital --------------------------------------------------------------------------

static func _build_hospital(parts: Dictionary, foundation: float) -> void:
	var kind := HOPITAL
	var s := size_of(kind)
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var fz := facade_z(kind)
	var back := s.z * 0.5
	var depth := back - fz
	var cz := (fz + back) * 0.5
	var hx := s.x * 0.5
	_block(parts, s.x, s.y, depth, cz, foundation, Color(0.95, 0.95, 0.93))
	for y: float in [3.4, 6.9, s.y - 0.25]:
		_band(kit, s.x, depth, cz, y, 0.3, Color(0.55, 0.78, 0.82))
	_window_rows(parts, s.x, depth, fz, cz, [1.3, 4.6, 8.1], 1.5, 2.2)
	# Croix rouge lumineuse en façade.
	var cross_at := Vector3(hx * 0.62, s.y - 2.4, fz - 0.14)
	_box(kit, Vector3(3.4, 3.4, 0.14), cross_at + Vector3(0, 0, 0.04), Color(0.97, 0.97, 0.97))
	_box(lights, Vector3(2.6, 0.8, 0.1), cross_at, HOSPITAL_RED)
	_box(lights, Vector3(0.8, 2.6, 0.1), cross_at, HOSPITAL_RED)
	# Entrée des urgences : auvent large, portes vitrées.
	_box(kit, Vector3(6.0, 3.0, 0.4), Vector3(0, 1.5, fz - 0.05), DARK)
	(parts["glass"] as MeshKit).add_box(Vector3(4.6, 2.5, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, 1.25, fz - 0.27)), GLASS)
	_box(kit, Vector3(9.0, 0.3, 4.2), Vector3(0, 3.25, fz - 2.1), Color(0.97, 0.97, 0.97))
	_box(lights, Vector3(9.0, 0.08, 0.12), Vector3(0, 3.1, fz - 4.2), HOSPITAL_RED)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.25, 3.2, 0.25), Vector3(side * 4.2, 1.5, fz - 4.0), Color(0.85, 0.85, 0.85))
	_steps(parts, 7.0, fz, foundation)
	_box(kit, Vector3(8.5, 1.8, 0.18), Vector3(-s.x * 0.18, s.y - 1.3, fz - 0.05), HOSPITAL_RED.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.3, 1.5, COURTYARD - 1.0), Vector3(side * (hx - 0.2), -0.5, fz - COURTYARD * 0.5 - 0.5), CONCRETE)
	# Modèles (5/6) : toit équipé hors de l'hélistation (côté +X), descentes
	# d'eau, gaines sur le côté, bornes et bancs devant les urgences, panneau
	# d'ambulances, croix verte de la pharmacie.
	var pad_edge := Helipads.HOSPITAL_PAD.x + Helipads.PAD_RADIUS + 1.0
	_roof_gear(parts, s.x, s.y, depth, cz, Rect2(pad_edge, cz - depth * 0.5 + 1.5, hx - 1.5 - pad_edge, depth - 3.0), 37)
	_downpipes(kit, s.x, s.y, fz, back, Color(0.75, 0.75, 0.75))
	for k in 3:
		_box(kit, Vector3(0.5, s.y - 1.0, 0.5), Vector3(hx + 0.25, (s.y - 1.0) * 0.5, cz + (k - 1) * 1.2), Color(0.8, 0.8, 0.8))
	for side: float in [-1.0, 1.0]:
		var bench := Vector3(side * 6.2, 0.0, fz - 1.4)
		_box(kit, Vector3(1.8, 0.08, 0.5), bench + Vector3(0, 0.45, 0), Color(0.5, 0.33, 0.2))
		_box(kit, Vector3(1.8, 0.45, 0.06), bench + Vector3(0, 0.75, 0.25), Color(0.5, 0.33, 0.2))
		for e: float in [-0.75, 0.75]:
			_box(kit, Vector3(0.06, 0.45, 0.45), bench + Vector3(e, 0.22, 0), DARK)
		_camera(kit, Vector3(side * (hx - 0.4), s.y - 1.2, fz - 0.05), side)
	var amb := Vector3(-4.6, 0.0, fz - 4.4)
	_box(kit, Vector3(0.08, 2.2, 0.08), amb + Vector3(0, 1.1, 0), STEEL_GREY)
	_box(kit, Vector3(0.9, 0.6, 0.05), amb + Vector3(0, 2.0, -0.05), Color(0.97, 0.97, 0.97))
	_box(lights, Vector3(0.7, 0.12, 0.04), amb + Vector3(0, 2.0, -0.09), HOSPITAL_RED)
	var pharma := Vector3(-hx + 1.4, 3.8, fz - 0.55)
	_box(kit, Vector3(0.06, 0.06, 0.5), pharma + Vector3(0, 0, 0.25), STEEL_GREY)
	_box(lights, Vector3(0.12, 0.8, 0.26), pharma, Color(0.2, 0.9, 0.35))
	_box(lights, Vector3(0.12, 0.26, 0.8), pharma, Color(0.2, 0.9, 0.35))


# --- Pièces communes ------------------------------------------------------------------

## Le bâtiment plein sur son soubassement, toit et acrotère.
static func _block(parts: Dictionary, width: float, height: float, depth: float, cz: float, foundation: float, color: Color) -> void:
	var kit: MeshKit = parts["main"]
	var f := maxf(foundation, 0.3)
	_box(kit, Vector3(width + 0.2, f, depth + 0.2), Vector3(0, -f * 0.5, cz), CONCRETE)
	_box(kit, Vector3(width, height, depth), Vector3(0, height * 0.5, cz), color)
	_box(kit, Vector3(width + 0.3, ROOF_SLAB, depth + 0.3), Vector3(0, height + ROOF_SLAB * 0.5, cz), Color(0.5, 0.5, 0.52))
	_box(kit, Vector3(width + 0.3, 0.45, 0.2), Vector3(0, height + 0.5, cz - depth * 0.5 - 0.05), color.darkened(0.1))
	(parts["shapes"] as Array).append([_box_shape(Vector3(width, height + f, depth)), Transform3D(Basis.IDENTITY, Vector3(0, (height - f) * 0.5, cz))])
	# La dalle du toit : on s'y pose (et on y marche) à sa hauteur.
	(parts["shapes"] as Array).append([_box_shape(Vector3(width + 0.3, ROOF_SLAB, depth + 0.3)), Transform3D(Basis.IDENTITY, Vector3(0, height + ROOF_SLAB * 0.5, cz))])


## Bandeau de couleur à la hauteur `y` sur la façade et les côtés.
static func _band(kit: MeshKit, width: float, depth: float, cz: float, y: float, h: float, color: Color) -> void:
	var fz := cz - depth * 0.5
	_box(kit, Vector3(width + 0.1, h, 0.08), Vector3(0, y, fz - 0.03), color)
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(0.08, h, depth + 0.1), Vector3(side * (width * 0.5 + 0.03), y, cz), color)


## Rangées de fenêtres (vitres sombres, quelques-unes éclairées la nuit).
static func _window_rows(parts: Dictionary, width: float, depth: float, fz: float, cz: float, rows: Array, h: float, spacing: float) -> void:
	var glass: MeshKit = parts["glass"]
	var lights: MeshKit = parts["lights"]
	var n := floori((width - 2.0) / spacing)
	var x0 := -(n - 1) * spacing * 0.5
	var k := 0
	for y: float in rows:
		for i in n:
			var x := x0 + i * spacing
			# Pas de fenêtre au rez-de-chaussée devant l'entrée.
			if y < 2.0 and absf(x) < 3.6:
				continue
			k += 1
			var lit := (k * 7) % 5 < 2
			var at := Vector3(x, y + h * 0.5, fz - 0.03)
			# Appui, linteau et meneau (Modèles 5/6).
			var main: MeshKit = parts["main"]
			main.add_box(Vector3(spacing * 0.6 + 0.2, 0.1, 0.18), Transform3D(Basis.IDENTITY, Vector3(x, y - 0.05, fz - 0.09)), STEEL_GREY)
			main.add_box(Vector3(spacing * 0.6 + 0.1, 0.08, 0.08), Transform3D(Basis.IDENTITY, Vector3(x, y + h + 0.04, fz - 0.05)), STEEL_GREY)
			main.add_box(Vector3(0.06, h, 0.07), Transform3D(Basis.IDENTITY, at + Vector3(0, 0, -0.03)), STEEL_GREY)
			if lit:
				lights.add_box(Vector3(spacing * 0.6, h, 0.04), Transform3D(Basis.IDENTITY, at), WINDOW_LIT)
			else:
				glass.add_box(Vector3(spacing * 0.6, h, 0.04), Transform3D(Basis.IDENTITY, at), GLASS)
		var m := floori((depth - 2.0) / spacing)
		for j in m:
			var z := cz - (m - 1) * spacing * 0.5 + j * spacing
			for side: float in [-1.0, 1.0]:
				glass.add_box(Vector3(0.04, h, spacing * 0.6), Transform3D(Basis.IDENTITY, Vector3(side * (width * 0.5 + 0.03), y + h * 0.5, z)), GLASS)


## Marches devant la porte, du plancher jusqu'au terrain de la cour (une
## rampe invisible pour les collisions).
static func _steps(parts: Dictionary, width: float, fz: float, foundation: float) -> void:
	var drop := maxf(foundation - 0.3, 0.0) + 0.08
	var count := clampi(ceili(drop / 0.17), 1, 6)
	var bottom := -drop - 0.4
	for i in count:
		var top := -drop * float(i) / count
		var along := 0.36 * (i + 1)
		_box(parts["main"], Vector3(width, top - bottom, along), Vector3(0, (top + bottom) * 0.5, fz - along * 0.5), CONCRETE)
	var depth := 0.36 * count
	var ramp := Vector3(width, 0.1, sqrt(drop * drop + depth * depth))
	(parts["shapes"] as Array).append([_box_shape(ramp), Transform3D(Basis(Vector3.RIGHT, -atan2(drop, depth)), Vector3(0, -drop * 0.5 - 0.05, fz - depth * 0.5))])


## Toit équipé dans le rectangle `area` (x, z locaux) : climatiseurs à grille
## et ventilateur, local technique (solide : on marche sur le toit), gaines.
static func _roof_gear(parts: Dictionary, width: float, height: float, depth: float, cz: float, area: Rect2, salt: int) -> void:
	var kit: MeshKit = parts["main"]
	var top := height + ROOF_SLAB
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	# Local technique contre un coin de la zone.
	var room := Vector3(2.6, 2.3, 2.2)
	var at := Vector3(area.end.x - room.x * 0.5, top + room.y * 0.5, area.end.y - room.z * 0.5)
	_box(kit, room, at, Color(0.82, 0.81, 0.77))
	_box(kit, Vector3(room.x + 0.2, 0.12, room.z + 0.2), at + Vector3(0, room.y * 0.5 + 0.06, 0), Color(0.45, 0.45, 0.47))
	_box(kit, Vector3(0.9, 1.9, 0.05), Vector3(at.x - 0.4, top + 0.95, at.z - room.z * 0.5 - 0.02), DARK)
	(parts["shapes"] as Array).append([_box_shape(room), Transform3D(Basis.IDENTITY, at)])
	# Climatiseurs en rang le long du bord opposé.
	var x := area.position.x + 0.8
	while x < area.end.x - room.x - 1.0:
		var ac := Vector3(x + 0.6, top + 0.45, area.position.y + 0.8 + rng.randf() * 0.6)
		_box(kit, Vector3(1.2, 0.9, 1.0), ac, Color(0.78, 0.78, 0.75))
		kit.add_cylinder(0.38, 0.38, 0.05, 10, Transform3D(Basis.IDENTITY, ac + Vector3(0, 0.47, 0)), Color(0.25, 0.25, 0.27))
		_box(kit, Vector3(0.05, 0.02, 0.7), ac + Vector3(0, 0.5, 0), Color(0.6, 0.6, 0.62))
		(parts["shapes"] as Array).append([_box_shape(Vector3(1.2, 0.9, 1.0)), Transform3D(Basis.IDENTITY, ac)])
		# Gaine qui court vers le local.
		_box(kit, Vector3(0.3, 0.3, absf(at.z - ac.z) - 0.6), Vector3(ac.x, top + 0.15, (ac.z + at.z) * 0.5 - 0.3), Color(0.68, 0.68, 0.7))
		x += 2.2


## Descentes d'eau aux quatre coins (avec leurs colliers).
static func _downpipes(kit: MeshKit, width: float, height: float, fz: float, back: float, color: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		for z: float in [fz, back]:
			var p := Vector3(sx * (width * 0.5 + 0.1), 0.0, z + 0.25 if z == fz else z - 0.25)
			_box(kit, Vector3(0.14, height, 0.14), p + Vector3(0, height * 0.5, 0), color)
			var y := 1.5
			while y < height:
				_box(kit, Vector3(0.2, 0.05, 0.2), p + Vector3(0, y, 0), color.darkened(0.2))
				y += 2.5


## Caméra de surveillance sur console, tournée vers la cour.
static func _camera(kit: MeshKit, at: Vector3, side: float) -> void:
	_box(kit, Vector3(0.08, 0.08, 0.35), at + Vector3(0, 0, -0.17), DARK)
	kit.add_box(Vector3(0.18, 0.16, 0.38), Transform3D(Basis(Vector3.UP, side * 0.5) * Basis(Vector3.RIGHT, -0.35),
			at + Vector3(-side * 0.08, -0.08, -0.42)), Color(0.85, 0.85, 0.83))


static func _box(kit: MeshKit, size: Vector3, center: Vector3, color: Color) -> void:
	kit.add_box(size, Transform3D(Basis.IDENTITY, center), color)


static func _box_shape(size: Vector3) -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = size
	return box
