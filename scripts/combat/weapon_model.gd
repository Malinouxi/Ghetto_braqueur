class_name WeaponModel
extends RefCounted
## Maillages des armes tenues en main (procéduraux, mis en cache).
##
## Repère de l'arme : la main tient la crosse à l'origine, le canon part vers
## -Z, le dessus de l'arme est +Y (voir CharacterPoses.MOUNT).

const STEEL := Color(0.16, 0.16, 0.18)
const CHROME := Color(0.72, 0.72, 0.76)
const WOOD := Color(0.55, 0.33, 0.16)
const BAT_WOOD := Color(0.86, 0.68, 0.42)
const GRIP := Color(0.08, 0.06, 0.05)
## La batte penche vers l'avant (elle ne traîne pas par terre en marchant).
const BAT_TILT := 0.5

static var _meshes := {}


## Maillage de l'arme `id`, ou null (poings).
static func mesh(id: StringName) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var kit := MeshKit.new()
	match id:
		&"batte":
			var tilt := Basis(Vector3.RIGHT, BAT_TILT) * Basis(Vector3.RIGHT, -PI * 0.5)
			# Manche fin (vers la main) puis tonneau, et le pommeau sous le poing.
			kit.add_cylinder(0.016, 0.022, 0.42, 6, Transform3D(tilt, tilt * Vector3(0, 0.13, 0)), GRIP)
			kit.add_cylinder(0.022, 0.036, 0.46, 7, Transform3D(tilt, tilt * Vector3(0, 0.57, 0)), BAT_WOOD)
			kit.add_cylinder(0.026, 0.026, 0.03, 6, Transform3D(tilt, tilt * Vector3(0, -0.09, 0)), GRIP)
		&"pistolet":
			kit.add_box(Vector3(0.034, 0.11, 0.05), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, -0.02, 0.01)), GRIP)
			kit.add_box(Vector3(0.036, 0.045, 0.2), Transform3D(Basis.IDENTITY, Vector3(0, 0.045, -0.06)), CHROME)
			kit.add_box(Vector3(0.02, 0.02, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.008, -0.02)), STEEL)
		&"pm":
			kit.add_box(Vector3(0.05, 0.075, 0.26), Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -0.05)), STEEL)
			kit.add_box(Vector3(0.032, 0.17, 0.04), Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, -0.05, 0.0)), GRIP)
			kit.add_cylinder(0.012, 0.012, 0.08, 6, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.055, -0.22)), STEEL)
		&"pompe":
			kit.add_box(Vector3(0.05, 0.075, 0.26), Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -0.08)), STEEL)
			kit.add_cylinder(0.017, 0.017, 0.5, 6, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.065, -0.45)), STEEL)
			kit.add_box(Vector3(0.046, 0.04, 0.17), Transform3D(Basis.IDENTITY, Vector3(0, 0.025, -0.38)), WOOD)
			kit.add_box(Vector3(0.042, 0.1, 0.26), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.0, 0.17)), WOOD)
			kit.add_box(Vector3(0.03, 0.1, 0.04), Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, -0.02, 0.0)), GRIP)
		&"grenade":
			# L'ananas dans le poing.
			var g := Projectile.GRENADE_COLOR
			kit.add_cylinder(0.045, 0.045, 0.1, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.03, -0.02)), g)
			kit.add_cylinder(0.028, 0.045, 0.03, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.095, -0.02)), g)
			kit.add_box(Vector3(0.02, 0.035, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.125, -0.02)), CHROME)
		&"roquettes":
			# Tube sur l'épaule (il dépasse derrière), poignée, viseur, roquette au bout.
			var along := Basis(Vector3.RIGHT, -PI * 0.5)
			kit.add_cylinder(0.06, 0.06, 1.1, 8, Transform3D(along, Vector3(0, 0.12, -0.12)), Projectile.ROCKET_COLOR)
			kit.add_cylinder(0.075, 0.075, 0.12, 8, Transform3D(along, Vector3(0, 0.12, 0.38)), STEEL)
			kit.add_box(Vector3(0.03, 0.12, 0.05), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.02, 0.0)), GRIP)
			kit.add_box(Vector3(0.03, 0.1, 0.05), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.03, -0.3)), GRIP)
			kit.add_box(Vector3(0.04, 0.05, 0.08), Transform3D(Basis.IDENTITY, Vector3(-0.07, 0.2, -0.15)), STEEL)
			kit.add_cylinder(0.0, 0.05, 0.16, 7, Transform3D(along, Vector3(0, 0.12, -0.75)), Color(0.55, 0.12, 0.1))
		_:
			_meshes[id] = null
			return null
	var m := kit.commit(MeshKit.vertex_color_material(0.45))
	_meshes[id] = m
	return m


## Bout du canon dans le repère de l'arme (d'où partent le flash et la balle).
static func muzzle(id: StringName) -> Vector3:
	match id:
		&"pistolet":
			return Vector3(0, 0.045, -0.17)
		&"pm":
			return Vector3(0, 0.055, -0.27)
		&"pompe":
			return Vector3(0, 0.065, -0.71)
		&"grenade":
			return Vector3(0, 0.05, -0.05)
		&"roquettes":
			return Vector3(0, 0.12, -0.8)
	return Vector3(0, 0, -0.1)
