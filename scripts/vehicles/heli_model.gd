class_name HeliModel
extends RefCounted
## Cotes et pièces mobiles des hélicoptères (voir Helicopter). Chaque appareil
## a sa cellule, faite dans Blender (`models/sources/aircraft.py`, `shape` du
## .tres) ; SPECS en donne ce dont le jeu a besoin : siège, moyeux, rotor de
## queue, collisions. **Changer une cote ici = la changer dans le script
## Blender** (test_models.gd compare). Les rotors sont faits ici (ils
## tournent), avec un disque translucide quand ils sont lancés (matériau des
## vitres : rien de nouveau à compiler).
##
## Repère : origine sous les patins, nez vers −Z ; le plancher de la cabine à
## `data.ground_clearance`, le moyeu du rotor à `data.rotor_height`.

const TRIM := Color(0.3, 0.31, 0.33)
const BLADE := Color(0.12, 0.12, 0.13)
const TIP := Color(0.95, 0.8, 0.1)
const TIP_BAND := Color(0.85, 0.12, 0.08)
## Opacité du disque du rotor lancé.
const DISC_OPACITY := 0.16

## Par silhouette :
## - `seat` : dessus du coussin (hauteur au-dessus du plancher) ;
## - `hubs` : moyeux [hauteur au-dessus de rotor_height, z] (deux pour un birotor) ;
## - `blades`, `chord` : pales du rotor principal et leur largeur ;
## - `tail` : rotor de queue (rayon 0 : pas de rotor de queue), `tail_radius`,
##   `tail_blades` ;
## - `length` : longueur (inertie) ; `boxes` : collisions [nom, taille, centre] ;
## - `lamp` : phare d'atterrissage.
const SPECS := {
	&"bulle": {"seat": Vector3(-0.36, 0.45, -0.38), "hubs": [[0.0, 0.15]], "blades": 2, "chord": 0.28,
		"tail": Vector3(0.2, 1.95, 5.15), "tail_radius": 0.55, "tail_blades": 2, "length": 6.0, "lamp": Vector3(0.0, 0.4, -1.4),
		"boxes": [["Cabine", Vector3(1.6, 1.65, 2.7), Vector3(0.0, 1.3, -0.3)], ["Queue", Vector3(0.35, 0.5, 4.2), Vector3(0.0, 1.65, 3.2)],
			["Patins", Vector3(2.05, 0.12, 2.8), Vector3(0.0, 0.06, 0.0)]]},
	&"utilitaire": {"seat": Vector3(-0.45, 0.48, -1.2), "hubs": [[0.0, 0.1]], "blades": 4, "chord": 0.3,
		"tail": Vector3(0.22, 2.72, 6.1), "tail_radius": 0.7, "tail_blades": 2, "length": 7.5, "lamp": Vector3(0.0, 0.6, -2.5),
		"boxes": [["Cabine", Vector3(2.0, 1.95, 4.2), Vector3(0.0, 1.45, -0.4)], ["Capot", Vector3(1.1, 0.5, 2.6), Vector3(0.0, 2.55, 0.35)],
			["Queue", Vector3(0.4, 0.5, 4.4), Vector3(0.0, 2.1, 3.9)], ["Patins", Vector3(2.35, 0.12, 3.4), Vector3(0.0, 0.06, -0.2)]]},
	&"ranger": {"seat": Vector3(-0.4, 0.45, -0.75), "hubs": [[0.0, 0.1]], "blades": 2, "chord": 0.36,
		"tail": Vector3(0.2, 1.98, 5.85), "tail_radius": 0.62, "tail_blades": 2, "length": 7.2, "lamp": Vector3(0.0, 0.2, -1.6),
		"boxes": [["Cabine", Vector3(1.8, 1.8, 3.6), Vector3(0.0, 1.35, -0.5)], ["Queue", Vector3(0.35, 0.5, 4.4), Vector3(0.0, 1.75, 3.7)],
			["Patins", Vector3(2.15, 0.12, 2.9), Vector3(0.0, 0.06, -0.1)]]},
	&"fenestron": {"seat": Vector3(-0.44, 0.48, -1.1), "hubs": [[0.0, 0.1]], "blades": 4, "chord": 0.3,
		"tail": Vector3(0.0, 1.62, 5.55), "tail_radius": 0.52, "tail_blades": 9, "length": 7.8, "lamp": Vector3(0.0, 0.66, -2.6),
		"boxes": [["Cabine", Vector3(1.95, 1.85, 4.3), Vector3(0.0, 1.4, -0.6)], ["Queue", Vector3(0.4, 0.6, 3.6), Vector3(0.0, 1.65, 3.4)],
			["Derive", Vector3(0.3, 2.0, 1.5), Vector3(0.0, 1.85, 5.6)], ["Train", Vector3(2.1, 0.12, 3.0), Vector3(0.0, 0.06, -0.5)]]},
	&"huey": {"seat": Vector3(-0.6, 0.55, -2.05), "hubs": [[0.0, 0.1]], "blades": 2, "chord": 0.5,
		"tail": Vector3(0.28, 3.25, 7.75), "tail_radius": 0.85, "tail_blades": 2, "length": 10.0, "lamp": Vector3(0.0, 0.7, -3.5),
		"boxes": [["Cabine", Vector3(2.4, 1.95, 5.2), Vector3(0.0, 1.55, -0.9)], ["Capot", Vector3(1.3, 0.6, 3.2), Vector3(0.0, 2.75, 0.6)],
			["Queue", Vector3(0.5, 0.6, 5.0), Vector3(0.0, 2.05, 5.0)], ["Patins", Vector3(2.75, 0.12, 4.2), Vector3(0.0, 0.06, -0.35)]]},
	&"tandem": {"seat": Vector3(-0.6, 0.95, -3.85), "hubs": [[0.0, -3.4], [1.04, 3.7]], "blades": 3, "chord": 0.46,
		"tail": Vector3.ZERO, "tail_radius": 0.0, "tail_blades": 0, "length": 11.0, "lamp": Vector3(0.0, 0.9, -5.2),
		"boxes": [["Cabine", Vector3(2.5, 2.4, 9.4), Vector3(0.0, 1.8, -0.2)], ["Pylone", Vector3(1.6, 1.5, 3.4), Vector3(0.0, 3.6, 3.6)],
			["Train", Vector3(2.9, 0.12, 6.2), Vector3(0.0, 0.06, 0.0)]]},
}

static var _meshes := {}
static var _disc_material: ShaderMaterial


static func spec(data: VehicleData) -> Dictionary:
	return SPECS.get(data.shape, SPECS[&"ranger"])


## Siège du pilote (dessus du coussin), repère de l'hélicoptère.
static func seat(data: VehicleData) -> Vector3:
	return (spec(data)["seat"] as Vector3) + Vector3.UP * data.ground_clearance


## Tous les moyeux (deux pour un birotor), repère de l'hélicoptère.
static func hubs(data: VehicleData) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for h: Array in spec(data)["hubs"]:
		out.append(Vector3(0.0, data.rotor_height + float(h[0]), float(h[1])))
	return out


## Moyeu du rotor principal (le premier), repère de l'hélicoptère.
static func hub(data: VehicleData) -> Vector3:
	return hubs(data)[0]


## Milieu des rotors (z) : le centre de l'aire où il se pose.
static func rotor_middle(data: VehicleData) -> float:
	var sum := 0.0
	var all := hubs(data)
	for h in all:
		sum += h.z
	return sum / all.size()


## Rotor de queue (Vector3.ZERO s'il n'y en a pas).
static func tail_rotor(data: VehicleData) -> Vector3:
	return spec(data)["tail"]


static func has_tail_rotor(data: VehicleData) -> bool:
	return float(spec(data)["tail_radius"]) > 0.0


## Rotor principal : moyeu, attaches et pales galbées (plan horizontal, autour
## de Y ; elles tournent dans le sens direct, bord d'attaque épais).
static func rotor_mesh(data: VehicleData) -> ArrayMesh:
	var s := spec(data)
	var blades: int = s["blades"]
	var chord: float = s["chord"]
	var r := data.rotor_radius
	var key := "rotor/%d/%.2f/%.2f" % [blades, chord, r]
	if not _meshes.has(key):
		var kit := MeshKit.new()
		kit.add_cylinder(0.24, 0.17, 0.14, 10, Transform3D.IDENTITY, TRIM)
		kit.add_cylinder(0.12, 0.06, 0.16, 8, _at(0.0, 0.14, 0.0), TRIM.lightened(0.2))
		for i in blades:
			var b := Basis(Vector3.UP, TAU * i / blades)
			# Attache et bras, biellette de pas.
			kit.add_box(Vector3(0.12, 0.09, 0.62), Transform3D(b, b * Vector3(0.0, 0.02, 0.4)), TRIM)
			kit.add_box(Vector3(chord * 0.7, 0.07, 0.2), Transform3D(b, b * Vector3(0.0, 0.02, 0.68)), TRIM.darkened(0.3))
			_blade(kit, b, chord, 0.72, r * 0.9, BLADE)
			_blade(kit, b, chord, r * 0.9, r * 0.95, TIP_BAND)
			_blade(kit, b, chord, r * 0.95, r, TIP)
		if blades == 2:
			# Barre stabilisatrice à masselottes, en travers des pales.
			for side: float in [-1.0, 1.0]:
				kit.add_box(Vector3(1.05, 0.03, 0.03), _at(side * 0.55, 0.12, 0.0), TRIM.lightened(0.2))
				kit.add_box(Vector3(0.2, 0.08, 0.08), _at(side * 1.1, 0.12, 0.0), TRIM.darkened(0.3))
		_meshes[key] = kit.commit(MeshKit.vertex_color_material(0.5, false, true))
	return _meshes[key]


## Un morceau de pale entre deux rayons : épaisse au bord d'attaque, fine
## derrière, un peu vrillée et qui ploie vers le bas en s'éloignant du moyeu.
static func _blade(kit: MeshKit, b: Basis, chord: float, from: float, to: float, color: Color) -> void:
	var p: Array[Vector3] = []
	for i in 8:
		var z := to if i & 4 else from
		var x := chord * (0.34 if i & 1 else -0.66)
		var thick := 0.028 if i & 1 else 0.008
		var droop := -0.004 * z * z
		var twist := x * lerpf(0.16, 0.05, z / maxf(to, 0.1))
		p.append(b * Vector3(x, droop + twist + (thick if i & 2 else -thick), z))
	kit.add_hexahedron(p, color)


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


## Rotor de queue : pales dans le plan Y-Z (il tourne autour de X).
static func tail_rotor_mesh(data: VehicleData) -> ArrayMesh:
	var s := spec(data)
	var r: float = s["tail_radius"]
	var blades: int = s["tail_blades"]
	var key := "queue/%d/%.2f" % [blades, r]
	if not _meshes.has(key):
		var kit := MeshKit.new()
		kit.add_box(Vector3(0.1, 0.14, 0.14), Transform3D.IDENTITY, TRIM)
		var chord := 0.15 if blades <= 3 else 0.09
		for i in blades:
			var b := Basis(Vector3.RIGHT, TAU * i / blades)
			var pitch := Basis(Vector3.UP, 0.3)
			kit.add_box(Vector3(0.025, r * 0.86, chord), Transform3D(b * pitch, b * Vector3(0.0, r * 0.43, 0.0)), BLADE)
			kit.add_box(Vector3(0.027, r * 0.14, chord), Transform3D(b * pitch, b * Vector3(0.0, r * 0.93, 0.0)), TIP)
		_meshes[key] = kit.commit(MeshKit.vertex_color_material(0.5, false, true))
	return _meshes[key]


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
