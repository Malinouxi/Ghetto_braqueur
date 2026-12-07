class_name ShopModel
extends RefCounted
## Les boutiques, modélisées en code : la supérette (petit magasin de
## plain-pied : vitrine, rayons, frigos lumineux, caisse) et le stand de
## nourriture (comptoir, auvent rayé, enseigne). Aussi leur plan : où se tient
## le vendeur, où l'on achète, où s'installent les clients.
##
## Repère local : plancher en y = 0, x le long de la rue, la façade (-Z)
## donne sur la rue.

const SUPERETTE := &"superette"
const STAND := &"stand"

const SUPERETTE_SIZE := Vector3(12.0, 4.2, 10.0)
## Encombrement du stand (auvent compris), son centre est décalé vers l'arrière.
const STAND_SIZE := Vector3(3.2, 3.2, 2.8)
const STAND_CENTER_Z := 0.35
const WALL := 0.25
## Porte de la supérette : de x = 0,6 à x = 2,4, haute de 2,7 m.
const DOOR := Vector2(0.6, 2.4)
const SILL := 0.6
const GLASS_TOP := 2.7

const WHITE := Color(0.92, 0.92, 0.9)
const DARK := Color(0.1, 0.09, 0.12)
const STEEL := Color(0.62, 0.64, 0.66)
const CONCRETE := Color(0.55, 0.54, 0.52)
const PRODUCTS: Array[Color] = [
	Color(0.95, 0.2, 0.25), Color(1.0, 0.8, 0.15), Color(0.2, 0.5, 0.95), Color(0.25, 0.8, 0.35),
	Color(1.0, 0.5, 0.1), Color(0.85, 0.3, 0.8), Color(0.95, 0.95, 0.9), Color(0.4, 0.25, 0.15),
]


static func size_of(kind: StringName) -> Vector3:
	return SUPERETTE_SIZE if kind == SUPERETTE else STAND_SIZE


## Où se tient l'héroïne pour acheter (et où elle regarde : vers le vendeur).
static func buy_spot(kind: StringName) -> Vector3:
	return Vector3(3.0, 0.0, -2.4) if kind == SUPERETTE else Vector3(0.0, 0.0, -1.35)


static func vendor_spot(kind: StringName) -> Vector3:
	return Vector3(5.1, 0.0, -2.4) if kind == SUPERETTE else Vector3(0.0, 0.0, 0.62)


## Le vendeur regarde le client : -X dans la supérette, la rue au stand.
static func vendor_yaw(kind: StringName) -> float:
	return PI * 0.5 if kind == SUPERETTE else 0.0


## Devant la porte, dehors : c'est par là qu'on ressort.
static func door_outside(kind: StringName) -> Vector3:
	if kind == SUPERETTE:
		return Vector3((DOOR.x + DOOR.y) * 0.5, 0.0, -SUPERETTE_SIZE.z * 0.5 - 1.2)
	return Vector3(0.0, 0.0, -1.6)


## Places des clients : {"kind", "at" (local), "yaw" (local), "pose", "indoor"}.
static func customer_points(kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind == SUPERETTE:
		# Devant les rayons (regard ±X) et devant les frigos (regard +Z).
		var spots := [
			[Vector3(-4.55, 0, -0.2), PI * 0.5], [Vector3(-4.55, 0, 2.1), -PI * 0.5],
			[Vector3(-1.95, 0, -0.6), PI * 0.5], [Vector3(-1.95, 0, 1.9), -PI * 0.5],
			[Vector3(0.6, 0, 0.8), PI * 0.5],
			[Vector3(-3.6, 0, 3.45), PI], [Vector3(1.2, 0, 3.45), PI],
		]
		for s: Array in spots:
			out.append({"kind": &"rayon", "at": s[0], "yaw": s[1], "pose": CharacterVisual.Pose.NONE, "indoor": true})
	else:
		for x: float in [-0.95, 0.95]:
			out.append({"kind": &"stand", "at": Vector3(x, 0, -1.1), "yaw": PI, "pose": CharacterVisual.Pose.EAT, "indoor": false})
	return out


## Construit le maillage et les formes de collision d'une boutique.
## `foundation` : profondeur du soubassement sous le plancher (terrain en pente).
## `step` : hauteur du plancher au-dessus du trottoir, devant la porte (rampe).
## Renvoie {"mesh": ArrayMesh, "shapes": [[Shape3D, Transform3D], ...]}.
static func build(data: ShopData, foundation: float, step: float, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var parts := {"main": MeshKit.new(), "lights": MeshKit.new(), "glass": MeshKit.new(), "shapes": []}
	if data.kind == SUPERETTE:
		_build_superette(parts, data, foundation, step, rng)
	else:
		_build_stand(parts, data)
	var mesh: ArrayMesh = (parts["main"] as MeshKit).commit(MeshKit.vertex_color_material(0.75))
	(parts["lights"] as MeshKit).commit(MeshKit.vertex_color_material(0.4, true), mesh)
	(parts["glass"] as MeshKit).commit(VehicleModel.glass_material(), mesh)
	return {"mesh": mesh, "shapes": parts["shapes"]}


# --- Supérette ----------------------------------------------------------------------

static func _build_superette(parts: Dictionary, data: ShopData, foundation: float, step: float, rng: RandomNumberGenerator) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var glass: MeshKit = parts["glass"]
	var s := SUPERETTE_SIZE
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var h := s.y
	var wall_color := data.color
	var trim := data.color.darkened(0.35)
	var f := maxf(foundation, 0.3)

	# Dalle et soubassement.
	_solid(parts, Vector3(s.x, f, s.z), Vector3(0, -f * 0.5, 0), CONCRETE)
	# Carrelage en damier, façon années 80.
	for i in 12:
		for j in 10:
			var x0 := -hx + WALL + (s.x - 2.0 * WALL) * i / 12.0
			var x1 := -hx + WALL + (s.x - 2.0 * WALL) * (i + 1) / 12.0
			var z0 := -hz + WALL + (s.z - 2.0 * WALL) * j / 10.0
			var z1 := -hz + WALL + (s.z - 2.0 * WALL) * (j + 1) / 10.0
			var c := WHITE if (i + j) % 2 == 0 else Color(0.16, 0.15, 0.2)
			kit.add_quad(Vector3(x0, 0.006, z0), Vector3(x1, 0.006, z0), Vector3(x1, 0.006, z1), Vector3(x0, 0.006, z1), c)

	# Murs : fond, côtés.
	_solid(parts, Vector3(s.x, h, WALL), Vector3(0, h * 0.5, hz - WALL * 0.5), wall_color)
	for side: float in [-1.0, 1.0]:
		_solid(parts, Vector3(WALL, h, s.z), Vector3(side * (hx - WALL * 0.5), h * 0.5, 0), wall_color)
	# Façade : allège, montants de porte, bandeau ; la vitrine est en verre.
	var front_z := -hz + WALL * 0.5
	var left := Vector2(-hx + WALL, DOOR.x - 0.3)
	var right := Vector2(DOOR.y + 0.3, hx - WALL)
	for span: Vector2 in [left, right]:
		_box(kit, Vector3(span.y - span.x, SILL, WALL), Vector3((span.x + span.y) * 0.5, SILL * 0.5, front_z), trim)
		_box(glass, Vector3(span.y - span.x, GLASS_TOP - SILL, 0.04), Vector3((span.x + span.y) * 0.5, (SILL + GLASS_TOP) * 0.5, front_z), Color(0.55, 0.75, 0.8))
		# Meneau au milieu de la vitrine.
		_box(kit, Vector3(0.1, GLASS_TOP - SILL, WALL * 0.8), Vector3((span.x + span.y) * 0.5, (SILL + GLASS_TOP) * 0.5, front_z), trim)
	for x: float in [DOOR.x - 0.15, DOOR.y + 0.15]:
		_box(kit, Vector3(0.3, GLASS_TOP, WALL), Vector3(x, GLASS_TOP * 0.5, front_z), trim)
	_box(kit, Vector3(s.x, h - GLASS_TOP, WALL), Vector3(0, (GLASS_TOP + h) * 0.5, front_z), wall_color)
	# Collisions de façade (la vitrine est un mur).
	_shape(parts, Vector3(DOOR.x + hx, h, WALL), Vector3((-hx + DOOR.x) * 0.5, h * 0.5, front_z))
	_shape(parts, Vector3(hx - DOOR.y, h, WALL), Vector3((DOOR.y + hx) * 0.5, h * 0.5, front_z))
	_shape(parts, Vector3(DOOR.y - DOOR.x, h - GLASS_TOP, WALL), Vector3((DOOR.x + DOOR.y) * 0.5, (GLASS_TOP + h) * 0.5, front_z))
	# Bande de couleur et enseigne.
	_box(kit, Vector3(s.x + 0.04, 0.2, 0.06), Vector3(0, GLASS_TOP + 0.12, -hz - 0.02), data.sign_color.darkened(0.2))
	_box(kit, Vector3(7.2, 1.0, 0.12), Vector3(0, 3.55, -hz - 0.07), DARK)
	# Petite marquise au-dessus de la porte.
	_box(kit, Vector3(DOOR.y - DOOR.x + 1.0, 0.12, 1.3), Vector3((DOOR.x + DOOR.y) * 0.5, GLASS_TOP + 0.3, -hz - 0.65), data.sign_color.darkened(0.1))

	# Toit et acrotère.
	_solid(parts, Vector3(s.x + 0.3, 0.3, s.z + 0.3), Vector3(0, h + 0.15, 0), Color(0.5, 0.5, 0.52))
	for side: float in [-1.0, 1.0]:
		_box(kit, Vector3(s.x + 0.3, 0.4, 0.2), Vector3(0, h + 0.5, side * (hz + 0.05)), trim)
		_box(kit, Vector3(0.2, 0.4, s.z + 0.3), Vector3(side * (hx + 0.05), h + 0.5, 0), trim)
	# Néons du plafond.
	for x: float in [-3.2, 0.0, 3.2]:
		_box(lights, Vector3(0.4, 0.06, 3.6), Vector3(x, h - 0.04, 0.3), Color(0.9, 1.0, 0.95))

	# Rampe devant la porte si le plancher est plus haut que le trottoir.
	if step > 0.04:
		var length := 1.3
		var angle := atan2(step, length)
		var ramp_len := sqrt(step * step + length * length)
		var basis := Basis(Vector3.RIGHT, -angle)
		var center := Vector3((DOOR.x + DOOR.y) * 0.5, -step * 0.5 - 0.06, -hz - length * 0.5)
		var xf := Transform3D(basis, center)
		kit.add_box(Vector3(DOOR.y - DOOR.x + 0.6, 0.12, ramp_len), xf, CONCRETE)
		(parts["shapes"] as Array).append([_box_shape(Vector3(DOOR.y - DOOR.x + 0.6, 0.12, ramp_len)), xf])

	# Caisse : comptoir, plateau, tiroir-caisse, présentoir à cigarettes.
	_solid(parts, Vector3(1.0, 1.05, 2.8), Vector3(4.1, 0.525, -2.4), trim)
	_box(kit, Vector3(1.15, 0.05, 2.95), Vector3(4.1, 1.075, -2.4), Color(0.85, 0.82, 0.75))
	_box(kit, Vector3(0.45, 0.3, 0.45), Vector3(4.25, 1.25, -1.9), Color(0.25, 0.25, 0.28))
	_box(lights, Vector3(0.3, 0.1, 0.02), Vector3(4.25, 1.38, -1.67), Color(0.3, 1.0, 0.4))
	_box(kit, Vector3(0.35, 1.3, 2.6), Vector3(5.57, 1.75, -2.4), Color(0.35, 0.22, 0.12))
	_products(kit, rng, Vector3(5.39, 1.15, -3.6), Vector3(0, 0, 1), 2.4, 3, 0.4, Vector3(-1, 0, 0), 0.16)

	# Gondoles (deux rangées de rayons au milieu) et étagère murale.
	for x: float in [-3.3, -0.6]:
		_solid(parts, Vector3(0.9, 1.5, 4.6), Vector3(x, 0.75, 0.6), WHITE)
		_box(kit, Vector3(0.95, 0.12, 4.65), Vector3(x, 0.06, 0.6), data.color.darkened(0.2))
		for side: float in [-1.0, 1.0]:
			_products(kit, rng, Vector3(x + side * 0.47, 0.2, -1.6), Vector3(0, 0, 1), 4.4, 3, 0.45, Vector3(side, 0, 0), 0.2)
	_solid(parts, Vector3(0.45, 1.9, 7.4), Vector3(-hx + WALL + 0.225, 0.95, -0.1), WHITE)
	_products(kit, rng, Vector3(-hx + WALL + 0.47, 0.2, -3.7), Vector3(0, 0, 1), 7.2, 4, 0.45, Vector3(1, 0, 0), 0.2)

	# Frigos lumineux au fond, avec leurs bouteilles.
	var fridge_x := Vector2(-5.2, 2.6)
	var fridge_len := fridge_x.y - fridge_x.x
	_solid(parts, Vector3(fridge_len, 2.1, 0.65), Vector3((fridge_x.x + fridge_x.y) * 0.5, 1.05, hz - WALL - 0.325), WHITE)
	var face_z := hz - WALL - 0.65 - 0.005
	_box(lights, Vector3(fridge_len - 0.2, 1.7, 0.02), Vector3((fridge_x.x + fridge_x.y) * 0.5, 1.1, face_z), Color(0.7, 0.9, 1.0))
	var doors := 6
	for i in doors + 1:
		var x := fridge_x.x + 0.1 + (fridge_len - 0.2) * i / doors
		_box(kit, Vector3(0.06, 1.75, 0.05), Vector3(x, 1.1, face_z - 0.02), STEEL)
	for level in 3:
		var y := 0.45 + level * 0.55
		var x := fridge_x.x + 0.25
		while x < fridge_x.y - 0.2:
			var c := PRODUCTS[rng.randi() % PRODUCTS.size()]
			kit.add_cylinder(0.05, 0.05, 0.3, 6, Transform3D(Basis.IDENTITY, Vector3(x, y + 0.15, face_z - 0.1)), c)
			x += rng.randf_range(0.13, 0.2)


# --- Stand de nourriture ----------------------------------------------------------

static func _build_stand(parts: Dictionary, data: ShopData) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var body := data.color
	# Comptoir : caisse colorée, rayures blanches, plateau en inox.
	_solid(parts, Vector3(2.6, 1.05, 0.8), Vector3(0, 0.525, -0.2), body)
	for y: float in [0.3, 0.75]:
		_box(kit, Vector3(2.62, 0.08, 0.82), Vector3(0, y, -0.2), WHITE)
	_box(kit, Vector3(2.8, 0.06, 1.0), Vector3(0, 1.08, -0.2), STEEL)
	# Sur le comptoir : bouteilles de sauce, distributeur de serviettes, bocal.
	for i in 3:
		var c: Color = [Color(0.85, 0.1, 0.1), Color(1.0, 0.85, 0.1), Color(0.2, 0.6, 0.2)][i]
		kit.add_cylinder(0.04, 0.035, 0.22, 6, Transform3D(Basis.IDENTITY, Vector3(-1.1 + i * 0.12, 1.22, -0.45)), c)
	_box(kit, Vector3(0.2, 0.15, 0.1), Vector3(0.9, 1.18, -0.45), STEEL)
	kit.add_cylinder(0.12, 0.12, 0.25, 8, Transform3D(Basis.IDENTITY, Vector3(0.5, 1.24, -0.3)), Color(0.75, 0.85, 0.8))
	# Arrière : plaque de cuisson (braises qui rougeoient), bouteille de gaz.
	_solid(parts, Vector3(2.4, 0.9, 0.45), Vector3(0, 0.45, 1.25), Color(0.3, 0.3, 0.32))
	_box(lights, Vector3(1.4, 0.03, 0.3), Vector3(-0.3, 0.915, 1.25), Color(1.0, 0.35, 0.1))
	kit.add_cylinder(0.16, 0.16, 0.6, 8, Transform3D(Basis.IDENTITY, Vector3(1.0, 1.2, 1.3)), Color(0.85, 0.35, 0.15))
	# Montants.
	for x: float in [-1.42, 1.42]:
		for z: float in [-0.6, 1.5]:
			kit.add_cylinder(0.045, 0.045, 2.5, 6, Transform3D(Basis.IDENTITY, Vector3(x, 1.25, z)), STEEL)
	# Auvent rayé, en pente vers la rue, et son lambrequin.
	var stripes := 7
	var front := Vector2(-0.95, 2.45)
	var back := Vector2(1.7, 2.68)
	for i in stripes:
		var x0 := -1.6 + 3.2 * i / stripes
		var x1 := -1.6 + 3.2 * (i + 1) / stripes
		var c := body if i % 2 == 0 else WHITE
		var p: Array[Vector3] = [
			Vector3(x0, front.y, front.x), Vector3(x1, front.y, front.x), Vector3(x0, front.y + 0.06, front.x), Vector3(x1, front.y + 0.06, front.x),
			Vector3(x0, back.y, back.x), Vector3(x1, back.y, back.x), Vector3(x0, back.y + 0.06, back.x), Vector3(x1, back.y + 0.06, back.x),
		]
		kit.add_hexahedron(p, c)
		kit.add_box(Vector3(x1 - x0, 0.28, 0.03), Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, front.y - 0.12, front.x - 0.01)), c)
	# Panneau de l'enseigne et ses ampoules.
	_box(kit, Vector3(2.7, 0.55, 0.08), Vector3(0, 3.0, -0.85), DARK)
	for x: float in [-1.1, 1.1]:
		_box(kit, Vector3(0.05, 0.4, 0.05), Vector3(x, 2.62, -0.85), STEEL)
	for i in 9:
		var bulb := Vector3(-1.28 + 2.56 * i / 8.0, 3.31, -0.88)
		_box(lights, Vector3(0.07, 0.07, 0.07), Vector3(bulb.x, bulb.y, bulb.z), Color(1.0, 0.85, 0.5))


# --- Outils -------------------------------------------------------------------------

## Boîte visible et solide.
static func _solid(parts: Dictionary, size: Vector3, center: Vector3, color: Color) -> void:
	_box(parts["main"], size, center, color)
	_shape(parts, size, center)


static func _box(kit: MeshKit, size: Vector3, center: Vector3, color: Color) -> void:
	kit.add_box(size, Transform3D(Basis.IDENTITY, center), color)


static func _shape(parts: Dictionary, size: Vector3, center: Vector3) -> void:
	(parts["shapes"] as Array).append([_box_shape(size), Transform3D(Basis.IDENTITY, center)])


static func _box_shape(size: Vector3) -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = size
	return box


## Rangées de produits sur une étagère : `start` est le coin bas de la
## première rangée, `along` la direction de la rangée, `out` la face visible.
static func _products(kit: MeshKit, rng: RandomNumberGenerator, start: Vector3, along: Vector3, length: float,
		levels: int, spacing: float, out: Vector3, depth: float) -> void:
	for level in levels:
		var t := 0.05
		while t < length - 0.15:
			var w := rng.randf_range(0.12, 0.32)
			var hh := rng.randf_range(0.14, spacing - 0.08)
			var c := PRODUCTS[rng.randi() % PRODUCTS.size()]
			var center := start + along * (t + w * 0.5) + Vector3.UP * (level * spacing + hh * 0.5) + out * (depth * 0.5 - 0.02)
			var size := Vector3(absf(along.x) * w + absf(out.x) * depth, hh, absf(along.z) * w + absf(out.z) * depth)
			kit.add_box(size, Transform3D(Basis.IDENTITY, center), c)
			t += w + rng.randf_range(0.02, 0.08)
