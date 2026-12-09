class_name BoatModel
extends RefCounted
## Maillages des bateaux pilotables (J7, voir Boat) : une coque à couples, de
## l'étrave pointue et relevée (−Z) à la poupe large, œuvres vives sombres
## sous la flottaison, liston de couleur, pont ; puis ce qui fait le genre
## (jet-ski, hors-bord « cigarette », bateau de pêche, vedette). Comme les
## voitures : trois surfaces (couleurs, feux, vitres).
##
## Repère : origine à la flottaison, au milieu ; la quille à
## `data.ground_clearance` (négatif), le pont à `deck(data)`.

const WHITE := Color(0.94, 0.94, 0.92)
const ANTIFOULING := Color(0.45, 0.1, 0.08)
const NAVY := Color(0.08, 0.12, 0.3)
const TEAK := Color(0.55, 0.36, 0.2)
const DARK := Color(0.08, 0.08, 0.1)
const STEEL := Color(0.6, 0.62, 0.64)
const CUSHION := Color(0.9, 0.86, 0.76)
const ORANGE := Color(1.0, 0.45, 0.05)
const RUST := Color(0.5, 0.25, 0.12)
const LAMP := Color(1.0, 0.95, 0.75)
const PORT_LIGHT := Color(0.95, 0.1, 0.08)
const STARBOARD_LIGHT := Color(0.1, 0.85, 0.2)
## Hauteur de la flottaison dessinée (un peu au-dessus de 0 : la houle).
const WATERLINE := 0.06
## Vedette de la police (J7) : arceau au-dessus du cockpit (z, hauteur au-dessus
## du pont), gyrophare dessus.
const ARCH_Z := 1.6
const ARCH_HEIGHT := 1.3


## Hauteur du pont au-dessus de la flottaison.
static func deck(data: VehicleData) -> float:
	return data.ground_clearance + data.body_size.y


## Gyrophare de la vedette de la police : sur son arceau.
static func light_bar_position(data: VehicleData) -> Vector3:
	return Vector3(0.0, deck(data) + ARCH_HEIGHT + 0.12, ARCH_Z)


## Le tireur de la vedette de la police, debout dans le cockpit (ses pieds).
static func gunner_spot(data: VehicleData) -> Vector3:
	return Vector3(0.45, deck(data) - 0.4, 1.2)


## Selle du jet-ski ou siège du pilote (dessus du coussin).
static func seat(data: VehicleData) -> Vector3:
	var d := deck(data)
	match data.body_style:
		&"jetski":
			return Vector3(0.0, d + 0.2, 0.25)
		&"cigarette":
			return Vector3(-0.5, d - 0.1, 0.45)
		&"fishing":
			return Vector3(-0.45, d + 0.5, data.cabin_offset_z + 0.4)
		&"cruiser":
			return Vector3(-0.5, d + data.cabin_size.y + 0.35, data.cabin_offset_z + 1.1)
	return Vector3(0.0, d + 0.4, 0.0)


static func build_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var glass := MeshKit.new()
	match data.body_style:
		&"jetski":
			_jetski(kit, lights, data, paint)
		&"cigarette":
			_cigarette(kit, lights, glass, data, paint)
		&"fishing":
			_fishing(kit, lights, glass, data, paint)
		_:
			_cruiser(kit, lights, glass, data, paint)
	var mesh := kit.commit(MeshKit.vertex_color_material(0.5))
	mesh = lights.commit(MeshKit.vertex_color_material(0.4, true), mesh)
	if glass.is_empty():
		return mesh
	return glass.commit(VehicleModel.glass_material(), mesh)


# --- Coque ------------------------------------------------------------------------

## Coque à couples. `stations` : de l'étrave à la poupe (z croissant), chacun
## [z, demi-largeur au fond, demi-largeur au pont, hauteur du fond, hauteur
## du pont]. Œuvres vives `bottom` sous la flottaison, `topsides` au-dessus,
## pont `deck_color` posé dessus, liston `stripe` sous le pont.
static func _hull(kit: MeshKit, stations: Array, topsides: Color, bottom: Color, deck_color: Color, stripe: Color) -> void:
	for i in range(1, stations.size()):
		var a: Array = stations[i - 1]
		var b: Array = stations[i]
		var water := WATERLINE
		# Sous la flottaison (si le fond y descend), puis au-dessus.
		var a_mid := _half_at(a, water)
		var b_mid := _half_at(b, water)
		if float(a[3]) < water or float(b[3]) < water:
			kit.add_hexahedron(_slab(a[0], b[0], a[1], b[1], a_mid, b_mid, minf(a[3], water), minf(b[3], water),
					minf(water, a[4]), minf(water, b[4])), bottom)
		var a_low := maxf(float(a[3]), water)
		var b_low := maxf(float(b[3]), water)
		kit.add_hexahedron(_slab(a[0], b[0], _half_at(a, a_low), _half_at(b, b_low), a[2], b[2], a_low, b_low, a[4], b[4]), topsides)
		# Pont (un peu au-dessus de la coque) et liston des deux côtés.
		kit.add_quad(Vector3(-float(a[2]) * 0.97, float(a[4]) + 0.01, a[0]), Vector3(float(a[2]) * 0.97, float(a[4]) + 0.01, a[0]),
				Vector3(float(b[2]) * 0.97, float(b[4]) + 0.01, b[0]), Vector3(-float(b[2]) * 0.97, float(b[4]) + 0.01, b[0]), deck_color)
		for side: float in [-1.0, 1.0]:
			var pa := Vector3(side * (float(a[2]) + 0.02), float(a[4]) - 0.12, a[0])
			var pb := Vector3(side * (float(b[2]) + 0.02), float(b[4]) - 0.12, b[0])
			_beam(kit, pa, pb, 0.1, stripe)


## Demi-largeur d'un couple à la hauteur `y` (entre le fond et le pont).
static func _half_at(station: Array, y: float) -> float:
	var t := clampf((y - float(station[3])) / maxf(float(station[4]) - float(station[3]), 0.01), 0.0, 1.0)
	return lerpf(station[1], station[2], t)


## Tranche entre deux couples (z0 < z1) : demi-largeurs en bas (b) et en haut
## (t), bas à y0 / y1, haut à h0 / h1.
static func _slab(z0: float, z1: float, b0: float, b1: float, t0: float, t1: float,
		y0: float, y1: float, h0: float, h1: float) -> Array[Vector3]:
	return [Vector3(-b0, y0, z0), Vector3(b0, y0, z0), Vector3(-t0, h0, z0), Vector3(t0, h0, z0),
			Vector3(-b1, y1, z1), Vector3(b1, y1, z1), Vector3(-t1, h1, z1), Vector3(t1, h1, z1)]


static func _beam(kit: MeshKit, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	var z := d / length
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	kit.add_box(Vector3(thick, thick, length), Transform3D(Basis(x, y, z), (a + b) * 0.5), color)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## Feux de navigation : rouge à bâbord (gauche), vert à tribord, blanc en haut.
static func _nav_lights(lights: MeshKit, half_beam: float, y: float, z: float, mast_top: Vector3) -> void:
	lights.add_box(Vector3(0.06, 0.08, 0.14), _at(-half_beam, y, z), PORT_LIGHT)
	lights.add_box(Vector3(0.06, 0.08, 0.14), _at(half_beam, y, z), STARBOARD_LIGHT)
	lights.add_box(Vector3(0.1, 0.1, 0.1), Transform3D(Basis.IDENTITY, mast_top), LAMP)


# --- Genres -----------------------------------------------------------------------

## Jet-ski : coque courte et large, capot bombé, guidon, selle longue,
## repose-pieds de part et d'autre.
static func _jetski(kit: MeshKit, lights: MeshKit, data: VehicleData, paint: Color) -> void:
	var gc := data.ground_clearance
	var hb := data.body_size.x * 0.5
	var l := data.body_size.z * 0.5
	var d := deck(data)
	_hull(kit, [[-l, 0.05, 0.12, gc + 0.38, d - 0.05], [-l * 0.55, hb * 0.55, hb * 0.85, gc + 0.04, d],
			[l * 0.2, hb * 0.75, hb, gc, d - 0.1], [l, hb * 0.72, hb * 0.95, gc + 0.02, d - 0.14]],
			WHITE, DARK, DARK.lightened(0.15), paint)
	# Capot bombé devant le guidon.
	kit.add_hexahedron(_slab(-l * 0.85, -l * 0.15, 0.12, hb * 0.6, 0.05, hb * 0.42, d, d, d + 0.12, d + 0.28), paint)
	# Selle et dosseret.
	kit.add_box(Vector3(0.44, 0.16, 1.15), _at(0, d + 0.12, l * 0.3), DARK)
	kit.add_box(Vector3(0.48, 0.12, 0.3), _at(0, d + 0.06, l * 0.78), paint)
	# Colonne, guidon et poignées.
	_beam(kit, Vector3(0, d + 0.25, -l * 0.3), Vector3(0, d + 0.48, -l * 0.18), 0.08, DARK)
	kit.add_box(Vector3(0.7, 0.04, 0.04), _at(0, d + 0.5, -l * 0.17), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.12, 0.06, 0.06), _at(side * 0.33, d + 0.5, -l * 0.17), Color(0.2, 0.2, 0.22))
	# Tuyère à la poupe et liserés sur le capot.
	kit.add_box(Vector3(0.26, 0.2, 0.25), _at(0, gc + 0.22, l + 0.05), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.05, 0.03, l * 0.6), _at(side * hb * 0.3, d + 0.2, -l * 0.5), WHITE)
	lights.add_box(Vector3(0.22, 0.06, 0.04), _at(0, d + 0.18, -l * 0.86), LAMP)


## Hors-bord « cigarette » : longue étrave pointue, pont avant fermé à bandes
## de course, cockpit à l'arrière (pare-brise bas, baquets, banquette), deux
## embases sous la poupe.
static func _cigarette(kit: MeshKit, lights: MeshKit, glass: MeshKit, data: VehicleData, paint: Color) -> void:
	var gc := data.ground_clearance
	var hb := data.body_size.x * 0.5
	var l := data.body_size.z * 0.5
	var d := deck(data)
	_hull(kit, [[-l, 0.04, 0.1, d - 0.35, d + 0.08], [-l * 0.55, hb * 0.4, hb * 0.86, gc + 0.12, d + 0.03],
			[0.0, hb * 0.68, hb, gc, d], [l, hb * 0.68, hb * 0.96, gc, d - 0.05]],
			paint, DARK, paint, data.accent_color if data.is_police() else WHITE)
	if data.is_police():
		# Vedette de la police : arceau (le gyrophare est posé dessus).
		var top := d + ARCH_HEIGHT
		for side: float in [-1.0, 1.0]:
			_beam(kit, Vector3(side * hb * 0.8, d - 0.05, ARCH_Z + 0.3), Vector3(side * hb * 0.8, top, ARCH_Z), 0.07, STEEL)
		kit.add_box(Vector3(hb * 1.6 + 0.14, 0.1, 0.3), _at(0, top, ARCH_Z), data.accent_color)
	# Bandes de course sur le pont avant.
	for k in 2:
		var x := (k - 0.5) * 0.5
		kit.add_quad(Vector3(x - 0.12, d + 0.025, -l * 0.9), Vector3(x + 0.12, d + 0.025, -l * 0.9),
				Vector3(x + 0.12, d + 0.025, -0.4), Vector3(x - 0.12, d + 0.025, -0.4), WHITE if k == 0 else NAVY)
	# Cockpit : plancher creusé, baquets, banquette, tableau de bord.
	var c0 := -0.3
	var c1 := l * 0.62
	kit.add_box(Vector3(hb * 1.7, 0.05, c1 - c0), _at(0, d - 0.42, (c0 + c1) * 0.5), DARK.lightened(0.2))
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.08, 0.4, c1 - c0), _at(side * hb * 0.86, d - 0.2, (c0 + c1) * 0.5), CUSHION)
		kit.add_box(Vector3(0.55, 0.3, 0.55), _at(side * 0.5, d - 0.25, 0.45), CUSHION)
		kit.add_box(Vector3(0.55, 0.5, 0.12), _at(side * 0.5, d + 0.0, 0.75), CUSHION)
	kit.add_box(Vector3(hb * 1.5, 0.35, 0.6), _at(0, d - 0.22, c1 - 0.4), CUSHION)
	kit.add_box(Vector3(hb * 1.6, 0.25, 0.3), _at(0, d - 0.05, c0 + 0.05), DARK)
	# Pare-brise bas, incliné.
	glass.add_box(Vector3(hb * 1.7, 0.4, 0.04), Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0, d + 0.17, c0 - 0.1)), Color(0.5, 0.6, 0.7))
	# Capot moteur à l'arrière, ouïes, embases.
	kit.add_box(Vector3(hb * 1.5, 0.12, l - c1 - 0.15), _at(0, d + 0.03, (c1 + l) * 0.5), paint.darkened(0.15))
	for k in 3:
		kit.add_box(Vector3(hb * 1.1, 0.02, 0.06), _at(0, d + 0.1, c1 + 0.3 + k * 0.25), DARK)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.22, 0.6, 0.35), _at(side * 0.5, gc + 0.05, l + 0.15), DARK)
	_nav_lights(lights, hb * 0.86, d + 0.05, -l * 0.45, Vector3(0, d + 0.6, c0 - 0.2))


## Bateau de pêche : coque bleue haute de l'avant, timonerie blanche à
## l'avant, portique et enrouleur de filet à l'arrière, bouées orange.
static func _fishing(kit: MeshKit, lights: MeshKit, glass: MeshKit, data: VehicleData, paint: Color) -> void:
	var gc := data.ground_clearance
	var hb := data.body_size.x * 0.5
	var l := data.body_size.z * 0.5
	var d := deck(data)
	_hull(kit, [[-l, 0.08, hb * 0.3, 0.1, d + 0.65], [-l * 0.55, hb * 0.55, hb * 0.9, gc + 0.15, d + 0.25],
			[l * 0.2, hb * 0.7, hb, gc, d], [l, hb * 0.6, hb * 0.92, gc + 0.25, d + 0.05]],
			paint, ANTIFOULING, TEAK, WHITE)
	# Pavois (garde-corps pleins) le long du pont.
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(side * hb * 0.92, d + 0.45, -l * 0.55), Vector3(side * hb * 0.93, d + 0.4, l * 0.95), 0.08, WHITE)
		for k in 5:
			var z := lerpf(-l * 0.5, l * 0.9, k / 4.0)
			kit.add_box(Vector3(0.05, 0.45, 0.05), _at(side * hb * 0.92, d + 0.22, z), WHITE)
	# Timonerie : murs blancs, bandeau vitré, toit débordant, mât et feu.
	var cab := data.cabin_size
	var cz := data.cabin_offset_z
	kit.add_box(Vector3(cab.x, cab.y * 0.55, cab.z), _at(0, d + cab.y * 0.275, cz), WHITE)
	kit.add_box(Vector3(cab.x, cab.y * 0.12, cab.z), _at(0, d + cab.y * 0.94, cz), WHITE)
	glass.add_box(Vector3(cab.x + 0.02, cab.y * 0.33, cab.z + 0.02), _at(0, d + cab.y * 0.715, cz), Color(0.4, 0.5, 0.6))
	kit.add_box(Vector3(cab.x + 0.3, 0.08, cab.z + 0.4), _at(0, d + cab.y + 0.04, cz), paint.lightened(0.2))
	var mast := Vector3(0, d + cab.y, cz + 0.3)
	kit.add_cylinder(0.05, 0.04, 2.2, 5, Transform3D(Basis.IDENTITY, mast + Vector3.UP * 1.1), STEEL)
	kit.add_box(Vector3(0.9, 0.05, 0.05), Transform3D(Basis.IDENTITY, mast + Vector3.UP * 1.6), STEEL)
	# Portique arrière et enrouleur de filet.
	var gantry := l * 0.8
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(side * hb * 0.8, d, gantry), Vector3(side * hb * 0.55, d + 2.6, gantry + 0.3), 0.14, RUST)
	_beam(kit, Vector3(-hb * 0.6, d + 2.55, gantry + 0.3), Vector3(hb * 0.6, d + 2.55, gantry + 0.3), 0.14, RUST)
	kit.add_cylinder(0.5, 0.5, hb * 1.1, 8, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, d + 0.55, l * 0.45)), Color(0.2, 0.35, 0.25))
	for k in 4:
		var bz := lerpf(-0.6, l * 0.6, k / 3.0)
		kit.add_box(Vector3(0.28, 0.28, 0.28), _at((1.0 if k % 2 == 0 else -1.0) * (hb * 0.93), d + 0.2, bz), ORANGE)
	_nav_lights(lights, cab.x * 0.5 + 0.03, d + cab.y * 0.8, cz - cab.z * 0.3, mast + Vector3.UP * 2.25)
	lights.add_box(Vector3(0.3, 0.12, 0.06), _at(0, d + cab.y * 0.95, cz - cab.z * 0.5 - 0.03), LAMP)


## Vedette « Bling Bling » : coque blanche à liston de couleur, cabine vitrée,
## fly-bridge sur le toit (le poste de pilotage), plateforme de bain en teck.
static func _cruiser(kit: MeshKit, lights: MeshKit, glass: MeshKit, data: VehicleData, paint: Color) -> void:
	var gc := data.ground_clearance
	var hb := data.body_size.x * 0.5
	var l := data.body_size.z * 0.5
	var d := deck(data)
	_hull(kit, [[-l, 0.06, hb * 0.2, d - 0.6, d + 0.25], [-l * 0.5, hb * 0.5, hb * 0.88, gc + 0.1, d + 0.08],
			[l * 0.2, hb * 0.72, hb, gc, d], [l, hb * 0.7, hb * 0.97, gc + 0.05, d - 0.02]],
			WHITE, NAVY, TEAK, paint)
	var cab := data.cabin_size
	var cz := data.cabin_offset_z
	kit.add_box(Vector3(cab.x, cab.y, cab.z), _at(0, d + cab.y * 0.5, cz), WHITE)
	glass.add_box(Vector3(cab.x + 0.02, cab.y * 0.4, cab.z * 0.88), _at(0, d + cab.y * 0.65, cz), Color(0.3, 0.4, 0.5))
	# Pare-brise incliné à l'avant de la cabine.
	glass.add_box(Vector3(cab.x * 0.9, 0.5, 0.04), Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0, d + cab.y * 0.8, cz - cab.z * 0.5 - 0.1)), Color(0.3, 0.4, 0.5))
	# Fly-bridge : console, sièges, toit sur montants.
	var top := d + cab.y
	var helm := cz + 1.1
	kit.add_box(Vector3(cab.x - 0.2, 0.5, 0.35), _at(0, top + 0.25, helm - 0.8), WHITE)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.6, 0.35, 0.55), _at(side * 0.5, top + 0.17, helm), CUSHION)
		kit.add_box(Vector3(0.05, 1.0, 0.05), _at(side * (cab.x * 0.5 - 0.1), top + 0.95, helm + 0.6), STEEL)
		kit.add_box(Vector3(0.05, 1.0, 0.05), _at(side * (cab.x * 0.5 - 0.1), top + 0.95, helm - 0.9), STEEL)
		_beam(kit, Vector3(side * (cab.x * 0.5), top + 0.5, helm - 1.2), Vector3(side * (cab.x * 0.5), top + 0.5, helm + 0.9), 0.04, STEEL)
	kit.add_box(Vector3(cab.x - 0.1, 0.07, 1.8), _at(0, top + 1.48, helm - 0.15), paint.lightened(0.35))
	kit.add_box(Vector3(cab.x * 0.6, 0.05, 0.4), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, top + 0.6, helm - 1.0)), DARK)
	# Cockpit arrière : banquette en U et plateforme de bain.
	kit.add_box(Vector3(hb * 1.6, 0.4, 0.5), _at(0, d + 0.2, l - 0.6), CUSHION)
	kit.add_box(Vector3(hb * 1.7, 0.12, 0.8), _at(0, 0.3, l + 0.35), TEAK)
	_nav_lights(lights, hb * 0.9, d + 0.1, -l * 0.35, Vector3(0, top + 1.6, helm - 0.15))
	lights.add_box(Vector3(cab.x + 0.04, 0.06, cab.z * 0.6), _at(0, d + 0.05, cz), LAMP)
