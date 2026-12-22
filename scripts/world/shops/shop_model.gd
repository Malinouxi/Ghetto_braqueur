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
## Station-service : la supérette (la caisse, le braquage) avec un auvent et
## des pompes devant, entre le magasin et la rue.
const STATION := &"station"
## Armurerie et boutique de vêtements (StoreFittings) : mêmes murs que la
## supérette, aménagées autrement.
const ARMORY := &"armurerie"
const CLOTHES := &"mode"
## Profondeur de l'aire des pompes devant le magasin de la station (m).
const FORECOURT := 11.0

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


## Un magasin où l'on entre (supérette ou station-service), pas un stand.
static func has_store(kind: StringName) -> bool:
	return kind != STAND


## Taille du magasin (ou du stand) ; l'aire des pompes n'est pas comptée.
static func size_of(kind: StringName) -> Vector3:
	return SUPERETTE_SIZE if has_store(kind) else STAND_SIZE


## Où se tient l'héroïne pour acheter (et où elle regarde : vers le vendeur).
static func buy_spot(kind: StringName) -> Vector3:
	if kind == ARMORY:
		return StoreFittings.ARMORY_BUY
	return Vector3(3.0, 0.0, -2.4) if has_store(kind) else Vector3(0.0, 0.0, -1.35)


static func vendor_spot(kind: StringName) -> Vector3:
	if kind == ARMORY:
		return StoreFittings.ARMORY_VENDOR
	return Vector3(5.1, 0.0, -2.4) if has_store(kind) else Vector3(0.0, 0.0, 0.62)


## Le vendeur regarde le client : -X dans la supérette, la rue au stand.
static func vendor_yaw(kind: StringName) -> float:
	if kind == ARMORY:
		return 0.0
	return PI * 0.5 if has_store(kind) else 0.0


## Devant la porte, dehors : c'est par là qu'on ressort.
static func door_outside(kind: StringName) -> Vector3:
	if has_store(kind):
		return Vector3((DOOR.x + DOOR.y) * 0.5, 0.0, -SUPERETTE_SIZE.z * 0.5 - 1.2)
	return Vector3(0.0, 0.0, -1.6)


## Places des clients : {"kind", "at" (local), "yaw" (local), "pose", "indoor"}.
static func customer_points(kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind == ARMORY or kind == CLOTHES:
		for s: Array in StoreFittings.customers(kind):
			out.append({"kind": &"rayon", "at": s[0], "yaw": s[1], "pose": CharacterVisual.Pose.NONE, "indoor": true})
	elif has_store(kind):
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
## Renvoie {"mesh": ArrayMesh, "shapes": [[Shape3D, Transform3D], ...],
## "panes": [AABB, ...]} (les vitrines, qui éclatent sous les balles).
static func build(data: ShopData, foundation: float, step: float, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var parts := {"main": MeshKit.new(), "lights": MeshKit.new(), "glass": MeshKit.new(), "shapes": [], "panes": []}
	var kind := StringName(data.kind)
	if has_store(kind):
		_build_store(parts, data, foundation, step)
		if kind == ARMORY:
			StoreFittings.armory(parts, data, step)
		elif kind == CLOTHES:
			StoreFittings.clothes(parts, data, step, rng)
		else:
			_furnish_superette(parts, data, rng)
			_superette_outside(parts, data, step)
		if kind == STATION:
			_build_forecourt(parts, data, foundation, step)
			_forecourt_details(parts, data, foundation, step)
	else:
		_build_stand(parts, data)
		_stand_details(parts, data)
	var mesh: ArrayMesh = (parts["main"] as MeshKit).commit(MeshKit.vertex_color_material(0.75))
	(parts["lights"] as MeshKit).commit(MeshKit.vertex_color_material(0.4, true), mesh)
	(parts["glass"] as MeshKit).commit(VehicleModel.glass_material(), mesh)
	return {"mesh": mesh, "shapes": parts["shapes"], "panes": parts["panes"]}


# --- Supérette ----------------------------------------------------------------------

## Les murs d'un magasin : dalle, carrelage, façade vitrée, toit, néons.
static func _build_store(parts: Dictionary, data: ShopData, foundation: float, step: float) -> void:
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
	var tiles := StoreFittings.tiles(StringName(data.kind))
	for i in 12:
		for j in 10:
			var x0 := -hx + WALL + (s.x - 2.0 * WALL) * i / 12.0
			var x1 := -hx + WALL + (s.x - 2.0 * WALL) * (i + 1) / 12.0
			var z0 := -hz + WALL + (s.z - 2.0 * WALL) * j / 10.0
			var z1 := -hz + WALL + (s.z - 2.0 * WALL) * (j + 1) / 10.0
			var c := tiles[(i + j) % 2]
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
		(parts["panes"] as Array).append(AABB(Vector3(span.x, SILL, front_z - 0.02), Vector3(span.y - span.x, GLASS_TOP - SILL, 0.04)))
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



## La supérette : caisse, gondoles, étagère, frigos.
static func _furnish_superette(parts: Dictionary, data: ShopData, rng: RandomNumberGenerator) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var hx := SUPERETTE_SIZE.x * 0.5
	var hz := SUPERETTE_SIZE.z * 0.5
	var trim := data.color.darkened(0.35)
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


# --- Station-service --------------------------------------------------------------

## Enseignes en plus de celle du magasin : [texte, position locale, hauteur
## des lettres, couleur].
static func extra_signs(kind: StringName, data: ShopData) -> Array:
	if kind == ARMORY or kind == CLOTHES:
		return StoreFittings.signs(kind, data)
	if kind != STATION:
		return []
	var hz := SUPERETTE_SIZE.z * 0.5
	var edge := -hz - FORECOURT
	return [
		# Sur le bandeau de l'auvent (face avant en -hz - 9,9) et le totem
		# (face avant en edge + 0,4).
		[data.sign_text, Vector3(0.0, 4.85, -hz - 9.93), 0.45, Color(1, 1, 1)],
		[data.sign_text, Vector3(5.6, 6.35, edge + 0.37), 0.32, data.sign_color],
		["SÚPER  $0,89", Vector3(5.6, 5.8, edge + 0.37), 0.3, Color(1.0, 0.95, 0.6)],
		["DIÉSEL $0,79", Vector3(5.6, 5.35, edge + 0.37), 0.3, Color(1.0, 0.95, 0.6)],
	]


## Aire des pompes : dalle en pente douce jusqu'à la rue, deux îlots de
## pompes, auvent lumineux sur quatre piliers, totem des prix au coin.
static func _build_forecourt(parts: Dictionary, data: ShopData, foundation: float, step: float) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var hx := SUPERETTE_SIZE.x * 0.5
	var hz := SUPERETTE_SIZE.z * 0.5
	var edge := -hz - FORECOURT
	var low := -maxf(foundation - 0.3, 0.0)
	var top := -step + 0.03
	var bottom := low - 0.6
	# Dalle : du seuil (y = top) au bord du trottoir (y = low).
	var p: Array[Vector3] = []
	for i in 8:
		var x := hx if (i & 1) else -hx
		var z := -hz if (i & 4) else edge
		var y := (top if (i & 4) else low + 0.03) if (i & 2) else bottom
		p.append(Vector3(x, y, z))
	kit.add_hexahedron(p, Color(0.56, 0.56, 0.55))
	var drop := top - low
	var length := FORECOURT
	var slab := BoxShape3D.new()
	slab.size = Vector3(SUPERETTE_SIZE.x, 0.2, sqrt(length * length + drop * drop))
	(parts["shapes"] as Array).append([slab, Transform3D(Basis(Vector3.RIGHT, -atan2(drop, length)),
			Vector3(0.0, (top + low) * 0.5 - 0.1, (edge - hz) * 0.5))])
	# Deux îlots de pompes, parallèles à la rue.
	var pink := data.sign_color
	for z: float in [-hz - 3.6, -hz - 7.4]:
		var base := lerpf(top, low, (z + hz) / (edge + hz))
		_box(kit, Vector3(5.2, 0.22 + 0.3, 1.0), Vector3(0, base + 0.11 - 0.15, z), CONCRETE.lightened(0.15))
		for x: float in [-1.4, 1.4]:
			_solid(parts, Vector3(0.75, 1.65, 0.5), Vector3(x, base + 0.22 + 0.82, z), WHITE)
			_box(kit, Vector3(0.78, 0.35, 0.53), Vector3(x, base + 0.22 + 1.45, z), pink.darkened(0.15))
			for side: float in [-1.0, 1.0]:
				_box(lights, Vector3(0.45, 0.22, 0.02), Vector3(x, base + 1.35, z + side * 0.26), Color(0.4, 1.0, 0.5))
				_box(kit, Vector3(0.08, 0.6, 0.08), Vector3(x + 0.3, base + 0.9, z + side * 0.3), DARK)
	# Auvent : piliers, toit, bandeau rose lumineux, néons dessous.
	var roof_y := top + 4.6
	for x: float in [-4.2, 4.2]:
		for z: float in [-hz - 3.6, -hz - 7.4]:
			_solid(parts, Vector3(0.4, roof_y - bottom, 0.4), Vector3(x, (roof_y + bottom) * 0.5, z), WHITE)
	_box(kit, Vector3(12.0, 0.5, 8.6), Vector3(0, roof_y + 0.25, -hz - 5.5), WHITE)
	_box(kit, Vector3(12.2, 0.6, 8.8), Vector3(0, roof_y + 0.6, -hz - 5.5), pink)
	_box(lights, Vector3(12.25, 0.12, 8.85), Vector3(0, roof_y + 0.33, -hz - 5.5), pink.lightened(0.3))
	for x: float in [-3.0, 0.0, 3.0]:
		_box(lights, Vector3(0.35, 0.04, 6.0), Vector3(x, roof_y - 0.02, -hz - 5.5), Color(0.95, 1.0, 0.95))
	# Totem des prix au coin de la rue.
	var pole := Vector3(5.6, 0.0, edge + 0.5)
	_solid(parts, Vector3(0.3, 5.0 - bottom, 0.3), Vector3(pole.x, (5.0 + bottom) * 0.5, pole.z + 0.3), STEEL)
	_box(kit, Vector3(2.6, 1.9, 0.2), Vector3(pole.x, 5.85, pole.z), DARK)
	_box(kit, Vector3(2.7, 0.12, 0.25), Vector3(pole.x, 6.85, pole.z), pink)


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


# --- Détails (Modèles 5/6) ------------------------------------------------------

## Dehors : affiches dans la vitrine, coffre à glace « HIELO », distributeur de
## journaux, poubelle, appliques, climatiseurs et gaines sur le toit, compteur
## et descente d'eau sur le côté.
static func _superette_outside(parts: Dictionary, data: ShopData, step: float) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var s := SUPERETTE_SIZE
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var ground := -step
	var front := -hz - 0.01
	# Affiches collées derrière la vitrine (promos aux couleurs criardes).
	var posters := [[-4.2, Color(1.0, 0.85, 0.1)], [-2.0, Color(1.0, 0.3, 0.4)], [3.6, Color(0.3, 0.8, 1.0)]]
	for poster: Array in posters:
		var x: float = poster[0]
		var c: Color = poster[1]
		_box(kit, Vector3(0.8, 1.0, 0.01), Vector3(x, 1.75, front + WALL * 0.5 + 0.04), c)
		_box(kit, Vector3(0.6, 0.18, 0.012), Vector3(x, 1.95, front + WALL * 0.5 + 0.035), Color(0.95, 0.95, 0.95))
		_box(kit, Vector3(0.5, 0.3, 0.012), Vector3(x, 1.55, front + WALL * 0.5 + 0.035), c.darkened(0.5))
	# Coffre à glace contre la façade (à gauche, loin de la porte), solide.
	var ice := Vector3(-3.6, ground + 0.55, -hz - 0.45)
	_solid(parts, Vector3(1.8, 1.1, 0.8), ice, Color(0.92, 0.94, 0.97))
	_box(kit, Vector3(1.6, 0.3, 0.02), ice + Vector3(0, 0.15, -0.41), Color(0.2, 0.45, 0.85))
	_box(kit, Vector3(1.84, 0.06, 0.84), ice + Vector3(0, 0.55, 0), Color(0.75, 0.78, 0.82))
	for x: float in [-0.45, 0.45]:
		_box(kit, Vector3(0.2, 0.05, 0.05), ice + Vector3(x, 0.4, -0.43), STEEL)
	# Distributeur de journaux et poubelle de part et d'autre de la porte.
	var news := Vector3(-0.6, ground, -hz - 0.4)
	_box(kit, Vector3(0.5, 0.6, 0.4), news + Vector3(0, 0.75, 0), Color(0.15, 0.4, 0.75))
	_box(kit, Vector3(0.42, 0.28, 0.02), news + Vector3(0, 0.82, -0.21), Color(0.85, 0.88, 0.9))
	_box(kit, Vector3(0.06, 0.45, 0.06), news + Vector3(0, 0.22, 0), DARK)
	var bin := Vector3(2.9, ground, -hz - 0.4)
	kit.add_cylinder(0.25, 0.22, 0.85, 8, Transform3D(Basis.IDENTITY, bin + Vector3(0, 0.425, 0)), Color(0.2, 0.42, 0.25))
	kit.add_cylinder(0.27, 0.27, 0.06, 8, Transform3D(Basis.IDENTITY, bin + Vector3(0, 0.88, 0)), Color(0.15, 0.3, 0.18))
	# Appliques de part et d'autre de l'enseigne.
	for x: float in [-4.1, 4.1]:
		_box(kit, Vector3(0.05, 0.05, 0.45), Vector3(x, 4.15, -hz - 0.25), DARK)
		_box(kit, Vector3(0.22, 0.12, 0.2), Vector3(x, 4.1, -hz - 0.48), DARK)
		_box(lights, Vector3(0.18, 0.02, 0.16), Vector3(x, 4.035, -hz - 0.48), Color(1.0, 0.9, 0.65))
	# Toit : deux climatiseurs et leur gaine, une cheminée de ventilation.
	var top := s.y + 0.3
	for x: float in [-2.5, 1.5]:
		_box(kit, Vector3(1.3, 0.9, 1.1), Vector3(x, top + 0.45, 2.0), Color(0.78, 0.78, 0.75))
		kit.add_cylinder(0.4, 0.4, 0.05, 10, Transform3D(Basis.IDENTITY, Vector3(x, top + 0.92, 2.0)), Color(0.25, 0.25, 0.27))
	_box(kit, Vector3(4.6, 0.3, 0.3), Vector3(-0.5, top + 0.15, 3.0), Color(0.68, 0.68, 0.7))
	kit.add_cylinder(0.15, 0.15, 0.8, 8, Transform3D(Basis.IDENTITY, Vector3(4.0, top + 0.4, -1.5)), STEEL)
	kit.add_cylinder(0.25, 0.25, 0.08, 8, Transform3D(Basis.IDENTITY, Vector3(4.0, top + 0.84, -1.5)), STEEL)
	# Côté : compteur électrique et descente d'eau.
	_box(kit, Vector3(0.12, 0.7, 0.5), Vector3(hx + 0.06, 1.4, 1.5), Color(0.6, 0.62, 0.6))
	_box(kit, Vector3(0.14, s.y + 0.6, 0.14), Vector3(hx + 0.08, (s.y + 0.6) * 0.5 + ground * 0.5, hz - 0.3), data.color.darkened(0.45))


## Aire des pompes : pistolets et tuyaux, poubelles et seaux à raclette sur les
## îlots, borne de gonflage, pile de pneus et présentoir d'huile, butées.
static func _forecourt_details(parts: Dictionary, data: ShopData, foundation: float, step: float) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	var hx := SUPERETTE_SIZE.x * 0.5
	var hz := SUPERETTE_SIZE.z * 0.5
	var edge := -hz - FORECOURT
	var low := -maxf(foundation - 0.3, 0.0)
	var top := -step + 0.03
	var level := func(z: float) -> float:
		return lerpf(top, low, (z + hz) / (edge + hz))
	for z: float in [-hz - 3.6, -hz - 7.4]:
		var base: float = level.call(z) + 0.22
		for x: float in [-1.4, 1.4]:
			for side: float in [-1.0, 1.0]:
				# Pistolet accroché, tuyau qui pend en boucle.
				var hook := Vector3(x - 0.2, base + 1.1, z + side * 0.28)
				_box(kit, Vector3(0.08, 0.2, 0.06), hook, DARK)
				kit.add_box(Vector3(0.04, 0.04, 0.5), Transform3D(Basis(Vector3.RIGHT, side * 0.9), hook + Vector3(0, -0.35, side * 0.12)), DARK)
				_box(kit, Vector3(0.18, 0.15, 0.08), Vector3(x - 0.05, base + 1.6, z + side * 0.27), Color(0.95, 0.95, 0.9))
		# Poubelle et seau à raclette aux bouts de l'îlot.
		kit.add_cylinder(0.2, 0.2, 0.7, 8, Transform3D(Basis.IDENTITY, Vector3(-2.3, base + 0.35, z)), Color(0.75, 0.75, 0.77))
		kit.add_cylinder(0.16, 0.13, 0.35, 8, Transform3D(Basis.IDENTITY, Vector3(2.3, base + 0.18, z)), Color(0.2, 0.45, 0.85))
		_box(kit, Vector3(0.03, 0.6, 0.03), Vector3(2.3, base + 0.55, z), Color(0.1, 0.1, 0.1))
		_box(kit, Vector3(0.25, 0.04, 0.04), Vector3(2.3, base + 0.86, z), Color(0.1, 0.1, 0.1))
	# Borne de gonflage contre l'auvent (côté -X), avec son tuyau enroulé.
	var air := Vector3(-hx + 0.7, 0.0, -hz - 2.0)
	air.y = level.call(air.z)
	_solid(parts, Vector3(0.45, 1.3, 0.35), air + Vector3(0, 0.65, 0), Color(0.85, 0.15, 0.15))
	_box(kit, Vector3(0.3, 0.2, 0.02), air + Vector3(0.0, 1.0, -0.18), Color(0.95, 0.95, 0.9))
	kit.add_cylinder(0.18, 0.18, 0.06, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), air + Vector3(0, 0.6, -0.2)), DARK)
	# Pile de pneus et présentoir d'huile contre la façade du magasin (côté +X).
	var tires := Vector3(hx - 1.0, top, -hz - 0.6)
	for k in 4:
		kit.add_cylinder(0.33, 0.33, 0.2, 10, Transform3D(Basis.IDENTITY, tires + Vector3(0, 0.1 + k * 0.21, 0)), Color(0.08, 0.08, 0.09))
		kit.add_cylinder(0.17, 0.17, 0.205, 8, Transform3D(Basis.IDENTITY, tires + Vector3(0, 0.1 + k * 0.21, 0)), Color(0.3, 0.3, 0.32))
	var rack := Vector3(hx - 2.3, top, -hz - 0.35)
	_box(kit, Vector3(0.9, 1.2, 0.35), rack + Vector3(0, 0.6, 0), STEEL)
	for row in 3:
		for i in 5:
			var c := data.sign_color if (i + row) % 2 == 0 else Color(0.95, 0.75, 0.1)
			_box(kit, Vector3(0.12, 0.22, 0.12), rack + Vector3(-0.32 + i * 0.16, 0.25 + row * 0.36, -0.12), c)
	# Butées de parking peintes en jaune devant le magasin.
	for x: float in [-4.6, -3.0]:
		_box(kit, Vector3(1.2, 0.12, 0.2), Vector3(x, top + 0.06, -hz - 1.5), Color(0.95, 0.8, 0.15))
	# Spots sous le bord de l'auvent.
	for x: float in [-5.5, 5.5]:
		for z: float in [-hz - 1.5, -hz - 9.5]:
			_box(lights, Vector3(0.3, 0.03, 0.3), Vector3(x, top + 4.57, z), Color(0.95, 1.0, 0.95))


## Stand : tabourets, ardoise du menu, guirlande d'ampoules, glacière,
## pile de gobelets, et la poubelle débordante.
static func _stand_details(parts: Dictionary, data: ShopData) -> void:
	var kit: MeshKit = parts["main"]
	var lights: MeshKit = parts["lights"]
	# Ardoise du menu sur un chevalet, à côté du comptoir.
	var board := Vector3(1.85, 0.0, -0.9)
	for z: float in [-0.12, 0.12]:
		kit.add_box(Vector3(0.05, 1.15, 0.05), Transform3D(Basis(Vector3.RIGHT, z * 1.6), board + Vector3(0, 0.55, z)), Color(0.45, 0.3, 0.18))
	kit.add_box(Vector3(0.6, 0.75, 0.03), Transform3D(Basis(Vector3.RIGHT, -0.19), board + Vector3(0, 0.75, -0.11)), Color(0.12, 0.14, 0.12))
	for k in 4:
		kit.add_box(Vector3(0.4 - (k % 2) * 0.12, 0.04, 0.01), Transform3D(Basis(Vector3.RIGHT, -0.19), board + Vector3(-0.04, 0.95 - k * 0.13, -0.135 + k * 0.025)),
				Color(0.95, 0.95, 0.85) if k > 0 else data.color.lightened(0.3))
	# Glacière à côté de la plaque.
	_box(kit, Vector3(0.6, 0.45, 0.4), Vector3(-1.05, 0.22, 0.65), Color(0.2, 0.5, 0.85))
	_box(kit, Vector3(0.62, 0.08, 0.42), Vector3(-1.05, 0.48, 0.65), WHITE)
	# Pile de gobelets et pot de pailles sur le comptoir.
	kit.add_cylinder(0.05, 0.04, 0.3, 6, Transform3D(Basis.IDENTITY, Vector3(-0.35, 1.26, -0.5)), WHITE)
	kit.add_cylinder(0.05, 0.05, 0.12, 6, Transform3D(Basis.IDENTITY, Vector3(-0.15, 1.17, -0.5)), Color(0.7, 0.7, 0.72))
	for i in 3:
		_box(kit, Vector3(0.01, 0.2, 0.01), Vector3(-0.17 + i * 0.02, 1.32, -0.5), [Color(1, 0.3, 0.4), Color(0.3, 0.8, 1.0), Color(1, 0.9, 0.2)][i])
	# Guirlande d'ampoules en festons sous l'auvent, de montant à montant.
	for i in 13:
		var t := i / 12.0
		var x := lerpf(-1.42, 1.42, t)
		var sag := 0.18 * sin(t * PI * 2.0) * sin(t * PI * 2.0)
		var c: Color = [Color(1, 0.4, 0.3), Color(1, 0.9, 0.4), Color(0.4, 0.9, 1), Color(0.5, 1, 0.5)][i % 4]
		_box(lights, Vector3(0.06, 0.08, 0.06), Vector3(x, 2.35 - sag, -0.62), c)
		if i < 12:
			_box(kit, Vector3(2.84 / 12.0, 0.012, 0.012), Vector3(x + 1.42 / 12.0, 2.4 - sag, -0.62), DARK)
	# Poubelle à côté, couvercle de travers.
	var bin := Vector3(-1.9, 0.0, -0.5)
	kit.add_cylinder(0.22, 0.2, 0.75, 8, Transform3D(Basis.IDENTITY, bin + Vector3(0, 0.375, 0)), Color(0.35, 0.36, 0.38))
	kit.add_cylinder(0.24, 0.24, 0.05, 8, Transform3D(Basis(Vector3.FORWARD, 0.25), bin + Vector3(0.05, 0.8, 0)), Color(0.3, 0.31, 0.33))
	_box(kit, Vector3(0.14, 0.08, 0.1), bin + Vector3(-0.05, 0.86, 0.02), WHITE)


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
