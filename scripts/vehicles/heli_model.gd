class_name HeliModel
extends RefCounted
## Maillages de l'hélicoptère (J7, voir Helicopter) : une cabine « œuf » des
## années 80 à couples (bulle vitrée devant, ventre de la couleur des bandes),
## carénage du moteur, poutre de queue, dérive et stabilisateur, patins. Le
## rotor principal et le rotor de queue sont à part (ils tournent), avec un
## disque translucide qui apparaît quand le rotor est lancé (matériau des
## vitres : rien de nouveau à compiler).
##
## Repère : origine sous les patins, nez vers −Z ; le plancher de la cabine à
## `data.ground_clearance`, le moyeu du rotor à `data.rotor_height`.

const TRIM := Color(0.22, 0.22, 0.24)
const SKID := Color(0.55, 0.56, 0.58)
const GLASS := Color(0.14, 0.2, 0.26)
const BLADE := Color(0.12, 0.12, 0.13)
const TIP := Color(0.95, 0.8, 0.1)
const LAMP := Color(1.0, 0.95, 0.8)
const RED_LIGHT := Color(1.0, 0.1, 0.06)
const GREEN_LIGHT := Color(0.1, 0.9, 0.25)
## Couples de la cabine, du nez à l'arrière : [z, demi-largeur en bas,
## demi-largeur en haut, bas, haut] (au-dessus du plancher pour bas et haut).
const STATIONS := [
	[-1.85, 0.25, 0.2, 0.45, 0.95],
	[-1.45, 0.65, 0.55, 0.15, 1.5],
	[-0.7, 0.9, 0.75, 0.0, 1.75],
	[0.6, 0.92, 0.72, 0.0, 1.75],
	[1.3, 0.7, 0.5, 0.15, 1.65],
	[1.6, 0.35, 0.3, 0.5, 1.45],
]
## Vitré au-dessus de ça (au-dessus du plancher) sur les deux premiers couples.
const GLASS_FROM := 0.8
## Ventre de la couleur des bandes jusque-là (au-dessus du plancher).
const BELLY_TO := 0.38
## Bout de la poutre de queue (z) et position du rotor de queue.
const TAIL_END := 5.7
const TAIL_ROTOR := Vector3(0.16, 2.25, 5.5)
const TAIL_ROTOR_RADIUS := 0.62
## Position du moyeu le long de la cabine (z).
const HUB_Z := 0.15
## Nombre de pales du rotor principal.
const BLADES := 4
## Opacité du disque du rotor lancé.
const DISC_OPACITY := 0.16

static var _meshes := {}
static var _disc_material: ShaderMaterial


## Siège du pilote (dessus du coussin), repère de l'hélicoptère.
static func seat(data: VehicleData) -> Vector3:
	return Vector3(-0.4, data.ground_clearance + 0.45, -0.5)


## Moyeu du rotor principal, repère de l'hélicoptère.
static func hub(data: VehicleData) -> Vector3:
	return Vector3(0.0, data.rotor_height, HUB_Z)


## La carrosserie (trois surfaces : couleurs, feux, vitres), partagée.
static func build_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var glass := MeshKit.new()
	var floor_y := data.ground_clearance
	var accent := data.accent_color
	for i in range(1, STATIONS.size()):
		var a: Array = STATIONS[i - 1]
		var b: Array = STATIONS[i]
		_band(kit, a, b, floor_y, -1.0, BELLY_TO, accent)
		if i <= 2:
			_band(kit, a, b, floor_y, BELLY_TO, GLASS_FROM, paint)
			_band(glass, a, b, floor_y, GLASS_FROM, 9.0, GLASS)
		else:
			_band(kit, a, b, floor_y, BELLY_TO, 9.0, paint)
	# Bande sous les vitres, tout autour de l'avant, et vitres de côté.
	for side: float in [-1.0, 1.0]:
		glass.add_box(Vector3(0.04, 0.6, 1.2), _at(side * 0.88, floor_y + 1.12, -0.05), GLASS)
		kit.add_box(Vector3(0.04, 0.08, 1.9), _at(side * 0.9, floor_y + 0.72, 0.0), accent)
	# Carénage du moteur, échappement, mât du rotor.
	kit.add_box(Vector3(0.95, 0.36, 1.8), _at(0.0, floor_y + 1.9, 0.35), paint)
	kit.add_box(Vector3(0.7, 0.2, 1.2), _at(0.0, floor_y + 2.12, 0.4), paint.darkened(0.15))
	kit.add_cylinder(0.09, 0.09, 0.4, 6, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, floor_y + 1.95, 1.35)), TRIM)
	kit.add_cylinder(0.09, 0.07, data.rotor_height - floor_y - 2.05, 6,
			_at(0.0, (data.rotor_height + floor_y + 2.05) * 0.5, HUB_Z), TRIM)
	# Poutre de queue effilée, dérive, stabilisateur.
	var boom: Array[Vector3] = []
	for i in 8:
		var back := i & 4 != 0
		var half_w := 0.08 if back else 0.2
		var half_h := 0.09 if back else 0.22
		var cy := floor_y + (1.38 if back else 1.05)
		boom.append(Vector3(half_w if i & 1 else -half_w, cy + (half_h if i & 2 else -half_h), TAIL_END if back else 1.4))
	kit.add_hexahedron(boom, paint)
	var fin: Array[Vector3] = []
	for i in 8:
		var top := i & 2 != 0
		var x := 0.04 if i & 1 else -0.04
		var z := (TAIL_END - 0.05 if top else TAIL_END - 0.55) + (0.35 if i & 4 else 0.0)
		fin.append(Vector3(x, floor_y + (2.15 if top else 1.25), z))
	kit.add_hexahedron(fin, accent)
	kit.add_box(Vector3(1.4, 0.05, 0.32), _at(0.0, floor_y + 1.32, TAIL_END - 0.8), accent)
	# Patins : deux tubes relevés devant, deux arceaux jusqu'au ventre.
	for side: float in [-1.0, 1.0]:
		var x := side * 0.95
		kit.add_box(Vector3(0.09, 0.09, 2.85), _at(x, 0.05, -0.08), SKID)
		beam(kit, Vector3(x, 0.05, -1.5), Vector3(x, 0.24, -1.78), 0.09, SKID)
		for z: float in [-0.85, 0.75]:
			beam(kit, Vector3(x, 0.05, z), Vector3(side * 0.62, floor_y + 0.05, z), 0.08, SKID)
	# Feux : phare d'atterrissage, feux de position, anticollision rouges.
	lights.add_box(Vector3(0.24, 0.14, 0.06), _at(0.0, floor_y + 0.22, -1.62), LAMP)
	lights.add_box(Vector3(0.08, 0.08, 0.12), _at(-0.72, floor_y + 0.32, -1.0), RED_LIGHT)
	lights.add_box(Vector3(0.08, 0.08, 0.12), _at(0.72, floor_y + 0.32, -1.0), GREEN_LIGHT)
	lights.add_box(Vector3(0.12, 0.1, 0.12), _at(0.0, floor_y + 2.2, TAIL_END + 0.25), RED_LIGHT)
	lights.add_box(Vector3(0.16, 0.08, 0.16), _at(0.0, floor_y - 0.02, 0.3), RED_LIGHT)
	var mesh := kit.commit(MeshKit.vertex_color_material(0.45))
	mesh = lights.commit(MeshKit.vertex_color_material(0.4, true), mesh)
	return glass.commit(VehicleModel.glass_material(), mesh)


## Rotor principal : moyeu et pales (dans le plan horizontal, autour de Y).
static func rotor_mesh(data: VehicleData) -> ArrayMesh:
	var key := "rotor/%.2f" % data.rotor_radius
	if not _meshes.has(key):
		var kit := MeshKit.new()
		var r := data.rotor_radius
		kit.add_cylinder(0.2, 0.16, 0.22, 8, Transform3D.IDENTITY, TRIM)
		for i in BLADES:
			var b := Basis(Vector3.UP, TAU * i / BLADES)
			kit.add_box(Vector3(0.26, 0.04, r - 0.35), Transform3D(b, b * Vector3(0.0, 0.0, (r + 0.15) * 0.5 - 0.15)), BLADE)
			kit.add_box(Vector3(0.27, 0.045, 0.3), Transform3D(b, b * Vector3(0.0, 0.0, r - 0.2)), TIP)
		_meshes[key] = kit.commit(MeshKit.vertex_color_material(0.5, false, true))
	return _meshes[key]


## Disque du rotor lancé : translucide, vu de dessus et de dessous.
static func disc_mesh(data: VehicleData) -> ArrayMesh:
	var key := "disque/%.2f" % data.rotor_radius
	if not _meshes.has(key):
		var kit := MeshKit.new()
		kit.add_cylinder(data.rotor_radius, data.rotor_radius, 0.02, 24, Transform3D.IDENTITY, Color(0.5, 0.5, 0.52))
		_meshes[key] = kit.commit(disc_material())
	return _meshes[key]


## Même shader que les vitres (déjà compilé), en plus transparent.
static func disc_material() -> ShaderMaterial:
	if _disc_material == null:
		_disc_material = ShaderMaterial.new()
		_disc_material.shader = VehicleModel.GLASS_SHADER
		_disc_material.set_shader_parameter(&"opacity", DISC_OPACITY)
	return _disc_material


## Rotor de queue : deux pales dans le plan Y-Z (il tourne autour de X).
static func tail_rotor_mesh() -> ArrayMesh:
	if not _meshes.has("queue"):
		var kit := MeshKit.new()
		kit.add_box(Vector3(0.04, TAIL_ROTOR_RADIUS * 2.0, 0.12), Transform3D.IDENTITY, BLADE)
		kit.add_box(Vector3(0.1, 0.12, 0.12), Transform3D.IDENTITY, TRIM)
		_meshes["queue"] = kit.commit(MeshKit.vertex_color_material(0.5, false, true))
	return _meshes["queue"]


## Un morceau de cabine entre deux couples, coupé entre les hauteurs `y0` et
## `y1` (au-dessus du plancher `floor_y`).
static func _band(kit: MeshKit, a: Array, b: Array, floor_y: float, y0: float, y1: float, color: Color) -> void:
	var sa := _cut(a, y0, y1)
	var sb := _cut(b, y0, y1)
	var p: Array[Vector3] = []
	for i in 8:
		var s: Array = sb if i & 4 else sa
		var top := i & 2 != 0
		var half: float = s[1] if top else s[0]
		var y: float = s[3] if top else s[2]
		p.append(Vector3(half if i & 1 else -half, floor_y + y, float(s[4])))
	kit.add_hexahedron(p, color)


## Section d'un couple entre deux hauteurs (bornées au couple : une section
## plate là où il n'y est pas, la cabine s'effile) : [demi-largeur en bas,
## en haut, bas, haut, z].
static func _cut(station: Array, y0: float, y1: float) -> Array:
	var lo := clampf(y0, float(station[3]), float(station[4]))
	var hi := clampf(y1, float(station[3]), float(station[4]))
	return [_half_width(station, lo), _half_width(station, hi), lo, hi, station[0]]


static func _half_width(station: Array, y: float) -> float:
	var t := inverse_lerp(float(station[3]), float(station[4]), y)
	return lerpf(float(station[1]), float(station[2]), clampf(t, 0.0, 1.0))


## Une poutre de section carrée de `a` à `b` (aussi pour PlaneModel).
static func beam(kit: MeshKit, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.001:
		return
	var y := dir / length
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	kit.add_box(Vector3(thick, length, thick), Transform3D(Basis(x, y, z), (a + b) * 0.5), color)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
