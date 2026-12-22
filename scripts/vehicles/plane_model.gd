class_name PlaneModel
extends RefCounted
## Cotes et pièces mobiles des avions (voir Airplane). Chaque appareil a sa
## cellule, faite dans Blender (`models/sources/aircraft.py`, `shape` du
## .tres) ; SPECS en donne ce dont le jeu a besoin : siège, roues, centre de
## gravité, hélices, collisions, phare. **Changer une cote ici = la changer
## dans le script Blender** (test_models.gd compare). Les hélices sont faites
## ici (elles tournent), avec un disque translucide quand elles vont vite
## (matériau du disque du rotor : rien de nouveau à compiler).
##
## Repère : origine au sol sous les roues (ou les flotteurs), nez vers −Z.

const DARK := Color(0.12, 0.12, 0.13)
const WOOD := Color(0.42, 0.25, 0.12)
const TIP := Color(0.95, 0.8, 0.1)
const SPINNER := Color(0.8, 0.8, 0.82)

## Par silhouette :
## - `seat` : dessus du coussin ;
## - `wheels` : [x, z, hauteur du bas de la roue, part du poids, elle braque ?]
##   (roulette de queue : elle braque à l'envers) ; un avion à roulette de
##   queue est assis sur sa queue tant qu'il ne vole pas ;
## - `com` : centre de gravité ; `length` : longueur (inertie) ; `brake` :
##   freins (part de la charge : moins quand le nez piquerait) ;
## - `props` : moyeux des hélices, `prop_radius`, `prop_blades` ; `pusher` :
##   l'hélice pousse, derrière ;
## - `wings` : ailes [hauteur, milieu z, corde] (collision sur l'envergure) ;
## - `boxes` : fuselage, queue [nom, taille, centre] ; `lamp` : phare.
const SPECS := {
	&"aile_haute": {"seat": Vector3(-0.28, 1.12, -0.85), "com": Vector3(0.0, 1.4, -0.9), "length": 7.0, "brake": 0.55,
		"wheels": [[-1.0, -0.4, 0.0, 0.385, false], [1.0, -0.4, 0.0, 0.385, false], [0.0, -2.6, 0.0, 0.23, true]],
		"props": [Vector3(0.0, 1.45, -3.35)], "prop_radius": 0.95, "prop_blades": 2, "wings": [[2.45, -1.0, 1.5]], "lamp": Vector3(-1.6, 2.35, -1.8),
		"boxes": [["Fuselage", Vector3(1.2, 1.3, 4.2), Vector3(0.0, 1.45, -0.6)], ["Queue", Vector3(0.8, 0.8, 3.4), Vector3(0.0, 1.65, 3.1)]]},
	&"brousse": {"seat": Vector3(-0.3, 1.12, -0.85), "com": Vector3(0.0, 1.4, -0.9), "length": 7.5, "brake": 0.55,
		"wheels": [[-1.08, -0.4, 0.0, 0.385, false], [1.08, -0.4, 0.0, 0.385, false], [0.0, -2.5, 0.0, 0.23, true]],
		"props": [Vector3(0.0, 1.55, -3.4)], "prop_radius": 1.1, "prop_blades": 3, "wings": [[2.58, -1.0, 1.75]], "lamp": Vector3(-1.8, 2.45, -2.0),
		"boxes": [["Fuselage", Vector3(1.4, 1.5, 4.4), Vector3(0.0, 1.6, -0.7)], ["Queue", Vector3(0.8, 0.8, 3.4), Vector3(0.0, 1.8, 3.1)]]},
	&"voltige": {"seat": Vector3(0.0, 1.2, -0.35), "com": Vector3(0.0, 1.25, -0.95), "length": 7.0, "brake": 0.5,
		"wheels": [[-1.3, -0.55, 0.0, 0.4, false], [1.3, -0.55, 0.0, 0.4, false], [0.0, -2.5, 0.0, 0.2, true]],
		"props": [Vector3(0.0, 1.36, -3.42)], "prop_radius": 0.95, "prop_blades": 4, "wings": [[1.08, -0.6, 1.4]], "lamp": Vector3(-1.9, 1.0, -1.5),
		"boxes": [["Fuselage", Vector3(1.0, 1.1, 4.6), Vector3(0.0, 1.4, -0.9)], ["Queue", Vector3(0.6, 0.7, 3.2), Vector3(0.0, 1.55, 3.0)]]},
	&"biplan": {"seat": Vector3(0.0, 1.72, 0.7), "com": Vector3(0.0, 1.4, -0.75), "length": 6.5, "brake": 0.25,
		"wheels": [[-0.95, -1.35, 0.0, 0.44, false], [0.95, -1.35, 0.0, 0.44, false], [0.0, 4.05, 0.76, 0.12, true]],
		"props": [Vector3(0.0, 1.75, -2.98)], "prop_radius": 1.15, "prop_blades": 2, "wings": [[3.1, -1.0, 1.3], [1.3, -0.4, 1.3]], "lamp": Vector3(-1.6, 1.1, -1.3),
		"boxes": [["Fuselage", Vector3(1.0, 1.2, 4.4), Vector3(0.0, 1.75, -0.6)], ["Queue", Vector3(0.6, 0.7, 3.0), Vector3(0.0, 1.8, 2.9)]]},
	&"bimoteur": {"seat": Vector3(-0.42, 2.02, -2.75), "com": Vector3(0.0, 1.7, -0.75), "length": 12.5, "brake": 0.25,
		"wheels": [[-2.7, -1.5, 0.0, 0.45, false], [2.7, -1.5, 0.0, 0.45, false], [0.0, 6.1, 1.1, 0.1, true]],
		"props": [Vector3(-2.7, 1.85, -3.42), Vector3(2.7, 1.85, -3.42)], "prop_radius": 1.3, "prop_blades": 3, "wings": [[1.6, -0.7, 2.4]], "lamp": Vector3(-5.0, 1.5, -2.0),
		"boxes": [["Fuselage", Vector3(2.0, 2.2, 8.4), Vector3(0.0, 2.0, -0.8)], ["Queue", Vector3(1.0, 1.0, 3.6), Vector3(0.0, 2.3, 5.2)]]},
	&"jet": {"seat": Vector3(-0.33, 1.28, -3.35), "com": Vector3(0.0, 1.35, 0.15), "length": 12.0, "brake": 0.5,
		"wheels": [[-1.2, 0.9, 0.0, 0.42, false], [1.2, 0.9, 0.0, 0.42, false], [0.0, -3.7, 0.0, 0.16, true]],
		"props": [], "prop_radius": 0.0, "prop_blades": 0, "wings": [[1.1, 0.9, 1.6]], "lamp": Vector3(-1.1, 1.0, -0.6),
		"boxes": [["Fuselage", Vector3(1.6, 1.5, 7.6), Vector3(0.0, 1.6, -1.2)], ["Queue", Vector3(2.9, 0.9, 3.4), Vector3(0.0, 2.0, 3.6)]]},
	&"hydravion": {"seat": Vector3(-0.3, 2.15, -0.85), "com": Vector3(0.0, 1.7, -0.75), "length": 7.0, "brake": 0.5,
		"wheels": [[-1.3, 0.6, 0.0, 0.28, false], [1.3, 0.6, 0.0, 0.28, false], [-1.3, -2.4, 0.0, 0.22, true], [1.3, -2.4, 0.0, 0.22, true]],
		"props": [Vector3(0.0, 2.45, -3.32)], "prop_radius": 1.1, "prop_blades": 3, "wings": [[3.55, -1.0, 1.65]], "lamp": Vector3(-1.8, 3.45, -1.9),
		"boxes": [["Fuselage", Vector3(1.3, 1.6, 4.2), Vector3(0.0, 2.6, -0.8)], ["Queue", Vector3(0.7, 0.8, 3.4), Vector3(0.0, 2.75, 3.0)],
			["FlotteurG", Vector3(0.7, 0.55, 5.6), Vector3(-1.3, 0.6, -0.6)], ["FlotteurD", Vector3(0.7, 0.55, 5.6), Vector3(1.3, 0.6, -0.6)]]},
	&"ulm": {"seat": Vector3(0.0, 0.88, -0.3), "com": Vector3(0.0, 0.95, -0.12), "length": 4.0, "brake": 0.4,
		"wheels": [[-0.85, 0.5, 0.0, 0.36, false], [0.85, 0.5, 0.0, 0.36, false], [0.0, -1.55, 0.0, 0.28, true]],
		"props": [Vector3(0.0, 1.45, 1.3)], "prop_radius": 0.8, "prop_blades": 3, "pusher": true, "wings": [[3.05, 0.0, 1.8]], "lamp": Vector3(0.0, 0.8, -2.0),
		"boxes": [["Nacelle", Vector3(0.8, 1.1, 2.9), Vector3(0.0, 0.95, -0.4)]]},
}

static var _meshes := {}


static func spec(data: VehicleData) -> Dictionary:
	return SPECS.get(data.shape, SPECS[&"aile_haute"])


## Siège du pilote (dessus du coussin), repère de l'avion.
static func seat(data: VehicleData) -> Vector3:
	return spec(data)["seat"]


## D'où vient le bruit : le milieu des hélices, ou les réacteurs à l'arrière.
static func engine_position(data: VehicleData) -> Vector3:
	var props: Array = spec(data)["props"]
	if props.is_empty():
		return Vector3(0.0, 2.0, 3.0)
	var sum := Vector3.ZERO
	for p: Vector3 in props:
		sum += p
	return sum / props.size()


## Assiette (rad, nez levé) d'un avion posé : sur sa queue si la roulette est
## derrière et plus haute que les roues.
static func ground_pitch(data: VehicleData) -> float:
	var wheels: Array = spec(data)["wheels"]
	var main: Array = wheels[0]
	var last: Array = wheels[wheels.size() - 1]
	return atan2(float(last[2]) - float(main[2]), absf(float(last[1]) - float(main[1])))


## Posé en `at`, au cap `yaw` : ses roues au sol, sur sa queue s'il le faut.
static func parked_transform(data: VehicleData, at: Vector3, yaw: float) -> Transform3D:
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, ground_pitch(data))
	var main: Array = spec(data)["wheels"][0]
	var foot := basis * Vector3(0.0, float(main[2]), float(main[1]))
	return Transform3D(basis, at + Vector3.UP * (0.05 - foot.y))


## L'hélice : cône et pales vrillées (dans le plan X-Y, elle tourne autour de Z).
static func prop_mesh(data: VehicleData) -> ArrayMesh:
	var s := spec(data)
	var r: float = s["prop_radius"]
	var blades: int = s["prop_blades"]
	var wood := data.shape == &"biplan"
	var key := "helice/%d/%.2f/%s" % [blades, r, wood]
	if not _meshes.has(key):
		var kit := MeshKit.new()
		for i in blades:
			var b := Basis(Vector3.BACK, TAU * i / blades)
			for part: Array in [[0.08, 0.5, 0.7, 0.1, 0.16], [0.5, 0.86, 0.35, 0.16, 0.12], [0.86, 1.0, 0.2, 0.12, 0.06]]:
				var mid := (float(part[0]) + float(part[1])) * 0.5 * r
				var color := (WOOD if wood else DARK) if float(part[1]) < 0.9 else TIP
				kit.add_box(Vector3((float(part[1]) - float(part[0])) * r, (float(part[3]) + float(part[4])) * 0.5, 0.03),
						Transform3D(b * Basis(Vector3.RIGHT, float(part[2])), b * Vector3(mid, 0.0, 0.0)), color)
		# Cône : arrondi en deux tronçons, la pointe vers l'avant.
		var forward := Basis(Vector3.RIGHT, -PI * 0.5)
		if not s.get("pusher", false):
			kit.add_cylinder(0.19, 0.15, 0.16, 12, Transform3D(forward, Vector3(0.0, 0.0, -0.02)), SPINNER)
			kit.add_cylinder(0.15, 0.03, 0.18, 12, Transform3D(forward, Vector3(0.0, 0.0, -0.19)), SPINNER)
		else:
			kit.add_cylinder(0.1, 0.1, 0.12, 10, Transform3D(forward, Vector3.ZERO), SPINNER)
		_meshes[key] = kit.commit(MeshKit.vertex_color_material(0.5, false, true))
	return _meshes[key]


## Disque de l'hélice qui tourne vite : translucide.
static func prop_disc_mesh(data: VehicleData) -> ArrayMesh:
	var r: float = spec(data)["prop_radius"]
	var key := "disque/%.2f" % r
	if not _meshes.has(key):
		var kit := MeshKit.new()
		kit.add_cylinder(r, r, 0.02, 20, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), Color(0.5, 0.5, 0.52))
		_meshes[key] = kit.commit(HeliModel.disc_material())
	return _meshes[key]
