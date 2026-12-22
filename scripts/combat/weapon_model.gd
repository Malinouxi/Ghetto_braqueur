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
## Le pistolet plaqué or de Don Fortuna (Cabines 2/6) : crosse de nacre.
const GOLD := Color(1.0, 0.76, 0.22)
const PEARL := Color(0.93, 0.9, 0.84)
## Rouleau à pâtisserie de Mamie Paulette, bouteille et chiffon du Molotov.
const DOUGH_WOOD := Color(0.88, 0.72, 0.5)
const BOTTLE := Color(0.25, 0.45, 0.2)
const RAG := Color(0.85, 0.75, 0.6)
## La batte penche vers l'avant (elle ne traîne pas par terre en marchant).
const BAT_TILT := 0.5
## Longueur ajoutée par un canon long, un silencieux (WeaponMods).
const BARREL_LENGTH := 0.12
const SILENCER_LENGTH := 0.15

static var _meshes := {}


## Maillage de l'arme `id` avec ses pièces (WeaponMods), ou null (poings).
static func mesh(id: StringName, mods: Array = []) -> ArrayMesh:
	var key := "%s%s" % [id, mods]
	if _meshes.has(key):
		return _meshes[key]
	var kit := kit_of(id)
	var m: ArrayMesh = null
	if kit:
		_add_mods(kit, id, mods)
		# L'or brille au soleil : moins rugueux.
		m = kit.commit(MeshKit.vertex_color_material(0.2 if id == &"pistolet_or" else 0.45))
	_meshes[key] = m
	return m


## Les pièces montées, visibles : tube noir au bout du canon, chargeur qui
## dépasse, lunette sur le dessus, canon rallongé, poignée de caoutchouc.
static func _add_mods(kit: MeshKit, id: StringName, mods: Array) -> void:
	if mods.is_empty():
		return
	var along := Basis(Vector3.RIGHT, -PI * 0.5)
	var tip := muzzle(id)
	if mods.has(WeaponMods.BARREL):
		var width := 0.03 if id == &"fusil_chasse" else 0.017
		kit.add_cylinder(width, width, BARREL_LENGTH, 7, Transform3D(along, tip + Vector3(0, 0, -BARREL_LENGTH * 0.5 + 0.01)), STEEL)
		tip.z -= BARREL_LENGTH
	if mods.has(WeaponMods.SILENCER):
		kit.add_cylinder(0.024, 0.024, SILENCER_LENGTH, 8, Transform3D(along, tip + Vector3(0, 0, -SILENCER_LENGTH * 0.5 + 0.01)), Color(0.07, 0.07, 0.08))
	if mods.has(WeaponMods.SIGHT):
		var y := 0.115 if id != &"minigun" else 0.22
		kit.add_cylinder(0.017, 0.017, 0.13, 8, Transform3D(along, Vector3(0, y, -0.06)), Color(0.08, 0.08, 0.1))
		kit.add_cylinder(0.013, 0.013, 0.135, 8, Transform3D(along, Vector3(0, y, -0.06)), Color(0.9, 0.15, 0.15))
		kit.add_box(Vector3(0.014, 0.035, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, y - 0.025, -0.06)), STEEL)
	if mods.has(WeaponMods.MAGAZINE):
		match id:
			&"pompe":
				kit.add_cylinder(0.014, 0.014, 0.4, 6, Transform3D(along, Vector3(0, 0.032, -0.5)), CHROME)
			&"minigun":
				kit.add_box(Vector3(0.18, 0.16, 0.2), Transform3D(Basis.IDENTITY, Vector3(0.12, -0.03, 0.12)), Color(0.25, 0.28, 0.2))
			_:
				kit.add_box(Vector3(0.026, 0.13, 0.036), Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0, -0.13, 0.02)), CHROME)
	if mods.has(WeaponMods.GRIP):
		kit.add_box(Vector3(0.042, 0.075, 0.056), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, -0.03, 0.01)), Color(0.75, 0.12, 0.16))


## Les triangles de l'arme `id` (sans matériau), ou null (poings).
static func kit_of(id: StringName) -> MeshKit:
	var kit := MeshKit.new()
	match id:
		&"batte":
			var tilt := Basis(Vector3.RIGHT, BAT_TILT) * Basis(Vector3.RIGHT, -PI * 0.5)
			# Manche fin (vers la main) puis tonneau, et le pommeau sous le poing.
			kit.add_cylinder(0.016, 0.022, 0.42, 6, Transform3D(tilt, tilt * Vector3(0, 0.13, 0)), GRIP)
			kit.add_cylinder(0.022, 0.036, 0.46, 7, Transform3D(tilt, tilt * Vector3(0, 0.57, 0)), BAT_WOOD)
			kit.add_cylinder(0.026, 0.026, 0.03, 6, Transform3D(tilt, tilt * Vector3(0, -0.09, 0)), GRIP)
		&"rouleau":
			# Rouleau à pâtisserie : poignée dans le poing, rouleau, poignée au bout.
			var tilt := Basis(Vector3.RIGHT, BAT_TILT) * Basis(Vector3.RIGHT, -PI * 0.5)
			kit.add_cylinder(0.018, 0.018, 0.1, 6, Transform3D(tilt, tilt * Vector3(0, 0.0, 0)), DOUGH_WOOD.darkened(0.25))
			kit.add_cylinder(0.034, 0.034, 0.3, 8, Transform3D(tilt, tilt * Vector3(0, 0.2, 0)), DOUGH_WOOD)
			kit.add_cylinder(0.018, 0.018, 0.1, 6, Transform3D(tilt, tilt * Vector3(0, 0.4, 0)), DOUGH_WOOD.darkened(0.25))
			# Un reste de farine.
			kit.add_cylinder(0.035, 0.035, 0.06, 8, Transform3D(tilt, tilt * Vector3(0, 0.28, 0)), Color(0.95, 0.93, 0.88))
		&"fer_7":
			# Fer 7 : grip de cuir, long manche d'acier, tête de fer biseautée.
			var tilt := Basis(Vector3.RIGHT, BAT_TILT) * Basis(Vector3.RIGHT, -PI * 0.5)
			kit.add_cylinder(0.02, 0.016, 0.26, 6, Transform3D(tilt, tilt * Vector3(0, 0.06, 0)), GRIP)
			kit.add_cylinder(0.008, 0.008, 0.7, 5, Transform3D(tilt, tilt * Vector3(0, 0.54, 0)), CHROME)
			kit.add_box(Vector3(0.09, 0.03, 0.05), Transform3D(tilt, tilt * Vector3(0.035, 0.9, 0.01)), CHROME.darkened(0.1))
		&"hachoir":
			# Hachoir de boucher : manche de bois riveté, grande lame carrée.
			var tilt := Basis(Vector3.RIGHT, BAT_TILT) * Basis(Vector3.RIGHT, -PI * 0.5)
			kit.add_box(Vector3(0.03, 0.14, 0.03), Transform3D(tilt, tilt * Vector3(0, 0.04, 0)), WOOD)
			kit.add_box(Vector3(0.01, 0.17, 0.11), Transform3D(tilt, tilt * Vector3(0, 0.2, 0.04)), CHROME)
			kit.add_box(Vector3(0.012, 0.17, 0.012), Transform3D(tilt, tilt * Vector3(0, 0.2, 0.1)), STEEL)
		&"harpon":
			# Fusil-harpon : tube noir, élastiques rouges, flèche qui dépasse.
			var along := Basis(Vector3.RIGHT, -PI * 0.5)
			kit.add_cylinder(0.02, 0.02, 0.62, 6, Transform3D(along, Vector3(0, 0.045, -0.2)), Color(0.08, 0.08, 0.09))
			kit.add_cylinder(0.006, 0.006, 0.8, 4, Transform3D(along, Vector3(0, 0.072, -0.32)), STEEL)
			kit.add_cylinder(0.0, 0.014, 0.05, 4, Transform3D(along, Vector3(0, 0.072, -0.74)), STEEL)
			for side: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.008, 0.008, 0.3), Transform3D(Basis.IDENTITY, Vector3(side * 0.02, 0.06, -0.36)), Color(0.85, 0.15, 0.1))
			kit.add_box(Vector3(0.03, 0.11, 0.04), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, -0.02, 0.0)), Color(0.95, 0.75, 0.1))
		&"balles_golf":
			# Une balle blanche tenue avec le fer : on la frappe.
			var tilt := Basis(Vector3.RIGHT, BAT_TILT) * Basis(Vector3.RIGHT, -PI * 0.5)
			kit.add_cylinder(0.02, 0.016, 0.26, 6, Transform3D(tilt, tilt * Vector3(0, 0.06, 0)), GRIP)
			kit.add_cylinder(0.008, 0.008, 0.7, 5, Transform3D(tilt, tilt * Vector3(0, 0.54, 0)), GOLD)
			kit.add_box(Vector3(0.09, 0.03, 0.05), Transform3D(tilt, tilt * Vector3(0.035, 0.9, 0.01)), GOLD)
			kit.add_cylinder(0.045, 0.045, 0.05, 8, Transform3D(Basis.IDENTITY, Vector3(0.06, -0.02, 0)), Color(0.97, 0.97, 0.94))
		&"pistolet":
			kit.add_box(Vector3(0.034, 0.11, 0.05), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, -0.02, 0.01)), GRIP)
			kit.add_box(Vector3(0.036, 0.045, 0.2), Transform3D(Basis.IDENTITY, Vector3(0, 0.045, -0.06)), CHROME)
			kit.add_box(Vector3(0.02, 0.02, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.008, -0.02)), STEEL)
		&"pistolet_or":
			kit.add_box(Vector3(0.034, 0.11, 0.05), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, -0.02, 0.01)), PEARL)
			kit.add_box(Vector3(0.036, 0.045, 0.2), Transform3D(Basis.IDENTITY, Vector3(0, 0.045, -0.06)), GOLD)
			kit.add_box(Vector3(0.02, 0.02, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.008, -0.02)), GOLD)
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
		&"fusil_chasse":
			# Juxtaposé : deux canons côte à côte, crosse de noyer, bascule gravée.
			var along := Basis(Vector3.RIGHT, -PI * 0.5)
			for side: float in [-1.0, 1.0]:
				kit.add_cylinder(0.014, 0.014, 0.62, 6, Transform3D(along, Vector3(side * 0.015, 0.065, -0.4)), STEEL)
			kit.add_box(Vector3(0.05, 0.06, 0.12), Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -0.04)), CHROME)
			kit.add_box(Vector3(0.042, 0.035, 0.24), Transform3D(Basis.IDENTITY, Vector3(0, 0.035, -0.26)), WOOD)
			kit.add_box(Vector3(0.042, 0.11, 0.3), Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0, -0.005, 0.18)), WOOD.darkened(0.15))
			kit.add_box(Vector3(0.03, 0.08, 0.035), Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, -0.015, 0.02)), GRIP)
		&"precision":
			# Fusil à lunette d'El Mudo : long canon, crosse de noyer, lunette.
			var along := Basis(Vector3.RIGHT, -PI * 0.5)
			kit.add_cylinder(0.012, 0.015, 0.8, 6, Transform3D(along, Vector3(0, 0.065, -0.58)), STEEL)
			kit.add_box(Vector3(0.045, 0.06, 0.3), Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -0.08)), WOOD.darkened(0.1))
			kit.add_box(Vector3(0.035, 0.035, 0.26), Transform3D(Basis.IDENTITY, Vector3(0, 0.035, -0.34)), WOOD.darkened(0.1))
			kit.add_box(Vector3(0.042, 0.11, 0.3), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.0, 0.19)), WOOD.darkened(0.1))
			kit.add_cylinder(0.02, 0.02, 0.26, 7, Transform3D(along, Vector3(0, 0.125, -0.1)), GRIP)
			kit.add_cylinder(0.028, 0.02, 0.06, 7, Transform3D(along, Vector3(0, 0.125, -0.25)), GRIP)
			kit.add_box(Vector3(0.02, 0.03, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.095, -0.08)), STEEL)
		&"molotov":
			# Bouteille de rhum, chiffon allumé dans le goulot.
			kit.add_cylinder(0.035, 0.035, 0.15, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -0.02)), BOTTLE)
			kit.add_cylinder(0.014, 0.035, 0.05, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.15, -0.02)), BOTTLE)
			kit.add_cylinder(0.014, 0.014, 0.05, 6, Transform3D(Basis.IDENTITY, Vector3(0, 0.2, -0.02)), BOTTLE)
			kit.add_box(Vector3(0.03, 0.06, 0.02), Transform3D(Basis(Vector3.BACK, 0.3), Vector3(0.005, 0.24, -0.02)), RAG)
			kit.add_box(Vector3(0.05, 0.05, 0.002), Transform3D(Basis.IDENTITY, Vector3(0, 0.06, -0.056)), Color(0.95, 0.85, 0.55))
		&"grenade":
			# L'ananas dans le poing.
			var g := Projectile.GRENADE_COLOR
			kit.add_cylinder(0.045, 0.045, 0.1, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.03, -0.02)), g)
			kit.add_cylinder(0.028, 0.045, 0.03, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.095, -0.02)), g)
			kit.add_box(Vector3(0.02, 0.035, 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.125, -0.02)), CHROME)
		&"lance_flammes":
			# Réservoir à l'arrière, corps, longue buse ; la veilleuse bleue au bout.
			var along := Basis(Vector3.RIGHT, -PI * 0.5)
			kit.add_cylinder(0.07, 0.07, 0.3, 8, Transform3D(along, Vector3(0, 0.0, 0.2)), Color(0.65, 0.12, 0.08))
			kit.add_box(Vector3(0.06, 0.08, 0.3), Transform3D(Basis.IDENTITY, Vector3(0, 0.06, -0.08)), STEEL)
			kit.add_cylinder(0.022, 0.03, 0.42, 7, Transform3D(along, Vector3(0, 0.07, -0.42)), CHROME)
			kit.add_box(Vector3(0.03, 0.12, 0.04), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.02, 0.0)), GRIP)
			kit.add_box(Vector3(0.03, 0.1, 0.04), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.0, -0.25)), GRIP)
			kit.add_box(Vector3(0.025, 0.025, 0.025), Transform3D(Basis.IDENTITY, Vector3(0, 0.035, -0.64)), Color(0.3, 0.5, 1.0))
		&"minigun":
			# Six canons en barillet, le moteur, la poignée de transport.
			var along := Basis(Vector3.RIGHT, -PI * 0.5)
			for k in 6:
				var a := TAU * k / 6.0
				kit.add_cylinder(0.014, 0.014, 0.62, 5, Transform3D(along, Vector3(cos(a) * 0.04, 0.07 + sin(a) * 0.04, -0.42)), STEEL)
			kit.add_cylinder(0.06, 0.06, 0.06, 8, Transform3D(along, Vector3(0, 0.07, -0.6)), STEEL)
			kit.add_cylinder(0.065, 0.065, 0.2, 8, Transform3D(along, Vector3(0, 0.07, -0.05)), GRIP)
			kit.add_box(Vector3(0.1, 0.12, 0.22), Transform3D(Basis.IDENTITY, Vector3(0, 0.04, 0.14)), Color(0.3, 0.32, 0.26))
			kit.add_box(Vector3(0.03, 0.12, 0.04), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.04, 0.0)), GRIP)
			kit.add_box(Vector3(0.02, 0.02, 0.2), Transform3D(Basis.IDENTITY, Vector3(0, 0.17, -0.05)), STEEL)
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
			return null
	return kit


## Bout du canon dans le repère de l'arme (d'où partent le flash et la balle).
static func muzzle(id: StringName, mods: Array = []) -> Vector3:
	var longer := (BARREL_LENGTH if mods.has(WeaponMods.BARREL) else 0.0) + (SILENCER_LENGTH if mods.has(WeaponMods.SILENCER) else 0.0)
	return _bare_muzzle(id) - Vector3(0, 0, longer)


static func _bare_muzzle(id: StringName) -> Vector3:
	match id:
		&"pistolet", &"pistolet_or":
			return Vector3(0, 0.045, -0.17)
		&"pm":
			return Vector3(0, 0.055, -0.27)
		&"pompe":
			return Vector3(0, 0.065, -0.71)
		&"fusil_chasse":
			return Vector3(0, 0.065, -0.71)
		&"grenade", &"molotov":
			return Vector3(0, 0.05, -0.05)
		&"precision":
			return Vector3(0, 0.065, -0.98)
		&"harpon":
			return Vector3(0, 0.072, -0.76)
		&"balles_golf":
			return Vector3(0.06, 0.0, -0.1)
		&"lance_flammes":
			return Vector3(0, 0.07, -0.66)
		&"minigun":
			return Vector3(0, 0.07, -0.74)
		&"roquettes":
			return Vector3(0, 0.12, -0.8)
	return Vector3(0, 0, -0.1)
