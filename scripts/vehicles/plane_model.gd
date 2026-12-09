class_name PlaneModel
extends RefCounted
## Maillages de l'avion léger (J7, voir Airplane) : l'avionnette de
## l'aérodrome des années 80, aile haute à mâts, train fixe, verrière, bande de
## couleur (`accent_color`) sur la peinture (`body_color`). L'hélice est à part
## (elle tourne), avec un disque translucide quand le moteur tourne vite
## (matériau du disque du rotor : rien de nouveau à compiler).
##
## Repère : origine au sol sous les roues, nez vers −Z.

const DARK := Color(0.12, 0.12, 0.13)
const STEEL := Color(0.55, 0.57, 0.6)
const RUBBER := Color(0.07, 0.07, 0.07)
const GLASS := Color(0.14, 0.2, 0.26)
const LAMP := Color(1.0, 0.95, 0.8)
const RED_LIGHT := Color(1.0, 0.1, 0.06)
const GREEN_LIGHT := Color(0.1, 0.9, 0.25)
## Roues : [x, z] (bas de la roue au sol, y = 0) ; la roulette avant en dernier.
const WHEELS := [[-1.0, -0.4], [1.0, -0.4], [0.0, -2.6]]
const WHEEL_RADIUS := 0.3
## Centre de gravité, entre la roulette et le train principal (repère de l'avion).
const MASS_CENTER := Vector3(0.0, 1.4, -0.9)
## Aile : hauteur, milieu (z) et profondeur.
const WING_Y := 2.45
const WING_Z := -1.0
const WING_CHORD := 1.5
## Moyeu de l'hélice, rayon de ses pales.
const PROP_HUB := Vector3(0.0, 1.45, -3.35)
const PROP_RADIUS := 0.95
## Bout de la queue (z).
const TAIL_END := 4.9

static var _meshes := {}


## Siège du pilote (dessus du coussin), repère de l'avion.
static func seat(_data: VehicleData) -> Vector3:
	return Vector3(-0.28, 1.12, -0.85)


## La carrosserie (trois surfaces : couleurs, feux, vitres), partagée.
static func build_mesh(data: VehicleData, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var lights := MeshKit.new()
	var glass := MeshKit.new()
	var stripe := data.accent_color
	var half_span := data.wingspan * 0.5
	# Fuselage (bas, nez, arrière), bande ; la cabine entre les deux est vitrée
	# (on voit la pilote), verrière au-dessus.
	kit.add_box(Vector3(1.2, 0.6, 4.2), _at(0.0, 1.1, -0.6), paint)
	kit.add_box(Vector3(1.2, 0.7, 1.2), _at(0.0, 1.75, -2.1), paint)
	kit.add_box(Vector3(1.2, 0.7, 1.8), _at(0.0, 1.75, 0.6), paint)
	kit.add_box(Vector3(1.22, 0.25, 4.22), _at(0.0, 1.25, -0.6), stripe)
	glass.add_box(Vector3(1.2, 0.7, 1.2), _at(0.0, 1.75, -0.9), GLASS)
	glass.add_box(Vector3(1.0, 0.65, 1.6), _at(0.0, 2.05, -1.0), GLASS)
	# Queue effilée, dérive et empennage.
	kit.add_frustum(Vector2(1.0, 1.0), Vector2(0.3, 0.4), 0.0, 3.4, paint, 0.0, 0.0,
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 1.6, 1.5)))
	kit.add_box(Vector3(0.1, 1.3, 1.1), _at(0.0, 2.3, 4.4), stripe)
	kit.add_box(Vector3(3.4, 0.08, 0.9), _at(0.0, 1.75, 4.5), paint)
	# Aile haute, bouts de la couleur de la bande, mâts.
	kit.add_box(Vector3(data.wingspan, 0.15, WING_CHORD), _at(0.0, WING_Y, WING_Z), paint)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(1.2, 0.16, WING_CHORD + 0.02), _at(side * (half_span - 0.6), WING_Y, WING_Z), stripe)
		HeliModel.beam(kit, Vector3(side * 0.55, 1.0, -0.9), Vector3(side * half_span * 0.51, WING_Y - 0.07, -0.9), 0.06, STEEL)
	# Capot du moteur, cône de l'hélice.
	kit.add_box(Vector3(0.9, 0.8, 0.6), _at(0.0, 1.45, -3.0), DARK)
	# Train fixe : roues et jambes.
	for spec: Array in WHEELS:
		var wheel := Vector3(spec[0], WHEEL_RADIUS, spec[1])
		kit.add_cylinder(WHEEL_RADIUS, WHEEL_RADIUS, 0.15, 8, Transform3D(Basis(Vector3.BACK, PI * 0.5), wheel), RUBBER)
		HeliModel.beam(kit, wheel + Vector3(0.0, 0.1, 0.0), Vector3(wheel.x * 0.4, 1.0, wheel.z), 0.07, STEEL)
	# Feux : phare d'atterrissage (aile gauche), feux de position, queue.
	lights.add_box(Vector3(0.3, 0.1, 0.06), _at(-1.6, WING_Y - 0.06, WING_Z - WING_CHORD * 0.5 - 0.01), LAMP)
	lights.add_box(Vector3(0.1, 0.1, 0.2), _at(-half_span - 0.04, WING_Y, WING_Z), RED_LIGHT)
	lights.add_box(Vector3(0.1, 0.1, 0.2), _at(half_span + 0.04, WING_Y, WING_Z), GREEN_LIGHT)
	lights.add_box(Vector3(0.12, 0.12, 0.12), _at(0.0, 2.98, 4.92), LAMP)
	var mesh := kit.commit(MeshKit.vertex_color_material(0.45))
	mesh = lights.commit(MeshKit.vertex_color_material(0.4, true), mesh)
	return glass.commit(VehicleModel.glass_material(), mesh)


## L'hélice : cône et deux pales (dans le plan X-Y, elle tourne autour de Z).
static func prop_mesh() -> ArrayMesh:
	if not _meshes.has("helice"):
		var kit := MeshKit.new()
		kit.add_box(Vector3(PROP_RADIUS * 2.0, 0.14, 0.05), Transform3D.IDENTITY, DARK)
		kit.add_cylinder(0.16, 0.04, 0.3, 8, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), Color(0.8, 0.8, 0.82))
		_meshes["helice"] = kit.commit(MeshKit.vertex_color_material(0.5, false, true))
	return _meshes["helice"]


## Disque de l'hélice qui tourne vite : translucide.
static func prop_disc_mesh() -> ArrayMesh:
	if not _meshes.has("disque"):
		var kit := MeshKit.new()
		kit.add_cylinder(PROP_RADIUS, PROP_RADIUS, 0.02, 16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), Color(0.5, 0.5, 0.52))
		_meshes["disque"] = kit.commit(HeliModel.disc_material())
	return _meshes["disque"]


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
