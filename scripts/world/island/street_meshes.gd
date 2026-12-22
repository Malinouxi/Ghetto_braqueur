class_name StreetMeshes
extends RefCounted
## Mobilier ajouté par le jalon « Rues vivantes » (StreetDressing) : trottoirs,
## végétation de ville, bord de mer, ghetto et port ; et les modèles de
## quartier des lampadaires, bancs et poubelles. Appelé par PropMeshes (origine
## au sol, devant vers -Z). L'alpha des couleurs est une matière : voir
## `shaders/prop.gdshader` (PropMeshes.TAG_*).

## Boîte de collision (m), ou absente : on passe à travers.
const SOLID := {
	&"parcmetre": Vector3(0.24, 1.35, 0.24), &"journaux": Vector3(0.5, 1.15, 0.45), &"distributeur": Vector3(0.95, 1.85, 0.8),
	&"boite_lettres": Vector3(0.55, 1.25, 0.55), &"borne": Vector3(0.26, 0.85, 0.26), &"horloge": Vector3(0.3, 3.6, 0.3),
	&"panneau_rue": Vector3(0.12, 2.7, 0.12), &"bac_fleurs": Vector3(1.5, 0.75, 0.6), &"haie": Vector3(1.9, 1.05, 0.6),
	&"bougainvillier": Vector3(0.5, 2.2, 0.35), &"cactus": Vector3(0.6, 1.7, 0.6), &"arbre": Vector3(0.34, 3.0, 0.34),
	&"douche": Vector3(0.9, 2.2, 0.9), &"longue_vue": Vector3(0.35, 1.45, 0.35), &"cabine_bain": Vector3(1.5, 2.3, 1.5),
	&"transat": Vector3(0.7, 0.4, 1.8), &"glaciere": Vector3(0.6, 0.45, 0.4), &"velos": Vector3(2.0, 1.0, 1.2),
	&"poubelle_renversee": Vector3(1.0, 0.6, 0.65), &"brasero": Vector3(0.6, 0.95, 0.6), &"canape": Vector3(1.9, 0.85, 0.85),
	&"caddie": Vector3(0.6, 1.0, 0.95), &"fut": Vector3(0.62, 0.92, 0.62), &"bobine": Vector3(1.3, 0.8, 1.3),
}
const VARIANTS := {&"parcmetre": 1, &"journaux": 3, &"distributeur": 3, &"bac_fleurs": 3, &"arbre": 3, &"cabine_bain": 4,
		&"transat": 2, &"glaciere": 2, &"canape": 3, &"cactus": 2, &"bougainvillier": 2, &"velos": 2}

const PAINT := 1.0
const WOOD := Color(0.56, 0.37, 0.21, 0.9)
const PLANK := Color(0.68, 0.52, 0.33, 0.9)
const STEEL := Color(0.52, 0.55, 0.58, 0.8)
const IRON := Color(0.13, 0.14, 0.16, 0.8)
const STONE := Color(0.68, 0.65, 0.59, 0.7)
const CLAY := Color(0.7, 0.38, 0.24, 0.7)
const SOIL := Color(0.2, 0.13, 0.08, 0.7)
const LEAF := Color(0.2, 0.46, 0.16, 0.6)
const PINK := Color(1.0, 0.28, 0.58)
const TEAL := Color(0.12, 0.68, 0.66)
const CREAM := Color(0.96, 0.92, 0.82)
const RED := Color(0.86, 0.13, 0.11)
const YELLOW := Color(1.0, 0.78, 0.15)
const LAMP := Color(1.0, 0.86, 0.6)


static func has(kind: StringName) -> bool:
	return SOLID.has(kind)


static func _t(x: float, y: float, z: float, basis := Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, Vector3(x, y, z))


static func _leaf(c: Color) -> Color:
	return Color(c, 0.6)


## Une boule de feuillage à facettes : trois anneaux irréguliers.
static func _bush(kit: MeshKit, at: Vector3, size: Vector3, color: Color, turn := 0.0) -> void:
	const SIDES := 7
	var levels := [-0.5, -0.18, 0.2, 0.5]
	var widths := [0.55, 1.0, 0.86, 0.3]
	for l in 3:
		for i in SIDES:
			var p: Array[Vector3] = []
			for q: Vector2i in [Vector2i(l, i), Vector2i(l, i + 1), Vector2i(l + 1, i + 1), Vector2i(l + 1, i)]:
				var j := q.y % SIDES
				var a := TAU * j / SIDES + turn + 0.3 * q.x
				var r: float = 0.5 * float(widths[q.x]) * (0.88 + 0.24 * float((j * 5 + q.x * 3) % 4) / 3.0)
				p.append(at + Vector3(cos(a) * r * size.x, float(levels[q.x]) * size.y, sin(a) * r * size.z))
			var shade := color.lightened(0.09 * l) if (i + l) % 2 == 0 else color.darkened(0.12)
			StreetInfraBuilder._quad(kit, p[0], p[1], p[2], p[3], (p[0] + p[2]) * 0.5 - at, shade)
	for i in SIDES:
		var a := TAU * i / SIDES + turn + 0.9
		var b := TAU * (i + 1) / SIDES + turn + 0.9
		var r0: float = 0.15 * (0.88 + 0.24 * float((i * 5 + 9) % 4) / 3.0)
		var r1: float = 0.15 * (0.88 + 0.24 * float((((i + 1) % SIDES) * 5 + 9) % 4) / 3.0)
		StreetInfraBuilder._quad(kit, at + Vector3(0, 0.56 * size.y, 0), at + Vector3(cos(a) * r0 * size.x, 0.5 * size.y, sin(a) * r0 * size.z),
				at + Vector3(cos(b) * r1 * size.x, 0.5 * size.y, sin(b) * r1 * size.z), at + Vector3(cos(b) * r1 * size.x, 0.5 * size.y, sin(b) * r1 * size.z),
				Vector3.UP, color.lightened(0.25))


## Fleurs piquées sur un buisson (petits cubes de travers).
static func _blooms(kit: MeshKit, at: Vector3, size: Vector3, color: Color, count: int, big := 0.12) -> void:
	for k in count:
		var a := k * 2.4
		var y := 1.0 - 1.35 * (k + 0.5) / count
		var r := sqrt(maxf(1.0 - y * y * 0.8, 0.0)) * 0.5
		var p := at + Vector3(cos(a) * r * size.x, y * 0.5 * size.y, sin(a) * r * size.z)
		kit.add_box(Vector3(big, big * 0.7, big), Transform3D(Basis(Vector3(0.6, 1.0, 0.3).normalized(), a), p),
				_leaf(color if k % 3 != 0 else color.lightened(0.3)))


static func build(kind: StringName, variant: int, kit: MeshKit, glow: MeshKit) -> void:
	match kind:
		&"parcmetre":
			# Double tête sur un poteau, cadrans, fentes à pièces.
			kit.add_cylinder(0.1, 0.09, 0.06, 8, _t(0, 0.03, 0), IRON)
			kit.add_cylinder(0.035, 0.035, 1.0, 7, _t(0, 0.52, 0), STEEL)
			kit.add_box(Vector3(0.34, 0.05, 0.06), _t(0, 1.0, 0), STEEL)
			for x: float in [-0.12, 0.12]:
				kit.add_box(Vector3(0.15, 0.24, 0.12), _t(x, 1.13, 0), Color(0.36, 0.44, 0.5))
				kit.add_cylinder(0.075, 0.075, 0.12, 9, _t(x, 1.26, 0, Basis(Vector3.RIGHT, PI * 0.5)), Color(0.36, 0.44, 0.5))
				kit.add_box(Vector3(0.1, 0.06, 0.012), _t(x, 1.27, -0.065), Color(0.92, 0.9, 0.75))
				kit.add_box(Vector3(0.012, 0.05, 0.016), _t(x + 0.02, 1.27, -0.067), RED)
				kit.add_box(Vector3(0.04, 0.012, 0.014), _t(x, 1.17, -0.065), IRON)
				kit.add_cylinder(0.022, 0.022, 0.03, 6, _t(x, 1.09, -0.07, Basis(Vector3.RIGHT, PI * 0.5)), STEEL)
		&"journaux":
			# Distributeur de journaux : caisse à vitre, une, monnayeur, pied.
			var c: Color = [RED, Color(0.15, 0.36, 0.75), YELLOW][variant % 3]
			kit.add_box(Vector3(0.4, 0.05, 0.36), _t(0, 0.03, 0), IRON)
			kit.add_box(Vector3(0.1, 0.42, 0.1), _t(0, 0.24, 0), IRON)
			kit.add_box(Vector3(0.5, 0.62, 0.42), _t(0, 0.76, 0), c)
			kit.add_box(Vector3(0.52, 0.05, 0.44), _t(0, 1.09, 0), c.darkened(0.25))
			kit.add_box(Vector3(0.4, 0.34, 0.012), _t(0, 0.86, -0.214), Color(0.16, 0.2, 0.24))
			kit.add_box(Vector3(0.32, 0.27, 0.012), _t(0, 0.85, -0.222), CREAM)
			kit.add_box(Vector3(0.28, 0.05, 0.012), _t(0, 0.95, -0.228), IRON)
			kit.add_box(Vector3(0.13, 0.12, 0.012), _t(-0.075, 0.83, -0.228), Color(0.45, 0.45, 0.45))
			for k in 3:
				kit.add_box(Vector3(0.11, 0.014, 0.012), _t(0.08, 0.88 - k * 0.04, -0.228), Color(0.4, 0.4, 0.4))
			kit.add_box(Vector3(0.3, 0.035, 0.04), _t(0, 0.62, -0.225), STEEL)
			kit.add_box(Vector3(0.12, 0.17, 0.12), _t(0.15, 1.2, 0), STEEL)
			kit.add_box(Vector3(0.44, 0.1, 0.012), _t(0, 0.53, -0.216), CREAM)
		&"distributeur":
			# Machine à sodas : façade allumée la nuit, boutons, trappe.
			var c: Color = [RED, Color(0.1, 0.42, 0.8), Color(0.95, 0.45, 0.1)][variant % 3]
			kit.add_box(Vector3(0.95, 1.72, 0.72), _t(0, 0.94, 0.04), c)
			kit.add_box(Vector3(0.9, 0.08, 0.66), _t(0, 0.05, 0.04), IRON)
			kit.add_box(Vector3(0.98, 0.06, 0.76), _t(0, 1.82, 0.04), CREAM)
			glow.add_box(Vector3(0.62, 1.1, 0.03), _t(-0.12, 1.15, -0.325), CREAM)
			kit.add_box(Vector3(0.5, 0.26, 0.035), _t(-0.12, 1.48, -0.33), c.lightened(0.1))
			kit.add_box(Vector3(0.5, 0.05, 0.04), _t(-0.12, 1.4, -0.332, Basis(Vector3.BACK, 0.12)), CREAM)
			# Une canette géante sur la façade.
			kit.add_cylinder(0.14, 0.14, 0.42, 9, _t(-0.12, 1.02, -0.3), c)
			kit.add_cylinder(0.145, 0.145, 0.09, 9, _t(-0.12, 1.04, -0.3), CREAM)
			kit.add_cylinder(0.14, 0.11, 0.03, 9, _t(-0.12, 1.245, -0.3), STEEL)
			for k in 6:
				kit.add_box(Vector3(0.1, 0.07, 0.03), _t(0.34, 1.62 - k * 0.1, -0.33), [RED, YELLOW, TEAL, CREAM, PINK, Color(0.3, 0.7, 0.3)][k])
			kit.add_box(Vector3(0.1, 0.16, 0.04), _t(0.34, 0.9, -0.33), STEEL)
			kit.add_box(Vector3(0.6, 0.2, 0.03), _t(-0.1, 0.33, -0.33), IRON)
			kit.add_box(Vector3(0.6, 0.03, 0.08), _t(-0.1, 0.44, -0.35), STEEL)
		&"boite_lettres":
			# Boîte postale bombée, sur quatre pieds.
			var blue := Color(0.13, 0.27, 0.6)
			for x: float in [-0.2, 0.2]:
				for z: float in [-0.2, 0.2]:
					kit.add_box(Vector3(0.06, 0.2, 0.06), _t(x, 0.1, z), IRON)
			kit.add_box(Vector3(0.54, 0.72, 0.52), _t(0, 0.55, 0), blue)
			kit.add_cylinder(0.27, 0.27, 0.52, 12, _t(0, 0.91, 0, Basis(Vector3.RIGHT, PI * 0.5)), blue)
			kit.add_box(Vector3(0.4, 0.09, 0.03), _t(0, 0.98, -0.26), blue.darkened(0.35))
			kit.add_box(Vector3(0.34, 0.02, 0.06), _t(0, 0.94, -0.28), STEEL)
			kit.add_box(Vector3(0.3, 0.16, 0.012), _t(0, 0.72, -0.265), CREAM)
			kit.add_box(Vector3(0.24, 0.03, 0.014), _t(0, 0.75, -0.268), RED)
			kit.add_box(Vector3(0.24, 0.03, 0.014), _t(0, 0.69, -0.268), blue)
			kit.add_box(Vector3(0.44, 0.02, 0.012), _t(0, 0.4, -0.265), blue.darkened(0.3))
		&"borne":
			# Borne de fonte à bague et boule.
			kit.add_cylinder(0.13, 0.12, 0.1, 9, _t(0, 0.05, 0), IRON)
			kit.add_cylinder(0.09, 0.075, 0.6, 9, _t(0, 0.4, 0), IRON)
			kit.add_cylinder(0.095, 0.095, 0.05, 9, _t(0, 0.62, 0), YELLOW)
			kit.add_cylinder(0.06, 0.1, 0.07, 9, _t(0, 0.73, 0), IRON)
			kit.add_cylinder(0.1, 0.04, 0.09, 9, _t(0, 0.81, 0), IRON)
		&"horloge":
			# Horloge de rue à deux cadrans, fût cannelé.
			var green := Color(0.1, 0.3, 0.24)
			kit.add_cylinder(0.24, 0.2, 0.16, 8, _t(0, 0.08, 0), green)
			kit.add_cylinder(0.15, 0.13, 0.7, 8, _t(0, 0.5, 0), green)
			kit.add_cylinder(0.17, 0.17, 0.07, 8, _t(0, 0.88, 0), YELLOW)
			kit.add_cylinder(0.08, 0.065, 1.95, 8, _t(0, 1.88, 0), green)
			kit.add_cylinder(0.12, 0.12, 0.08, 8, _t(0, 2.85, 0), YELLOW)
			var flat := Basis(Vector3.RIGHT, PI * 0.5)
			kit.add_cylinder(0.42, 0.42, 0.24, 14, _t(0, 3.26, 0, flat), green)
			for s: float in [-1.0, 1.0]:
				glow.add_cylinder(0.36, 0.36, 0.02, 14, _t(0, 3.26, 0.125 * s, flat), CREAM)
				for k in 12:
					var a := TAU * k / 12.0
					kit.add_box(Vector3(0.02, 0.06, 0.012), _t(sin(a) * 0.3, 3.26 + cos(a) * 0.3, 0.14 * s, Basis(Vector3.FORWARD, a)), IRON)
				kit.add_box(Vector3(0.03, 0.2, 0.012), _t(0.06, 3.33, 0.145 * s, Basis(Vector3.FORWARD, 0.8)), IRON)
				kit.add_box(Vector3(0.022, 0.29, 0.012), _t(-0.05, 3.38, 0.145 * s, Basis(Vector3.FORWARD, -0.35)), IRON)
			kit.add_cylinder(0.1, 0.0, 0.26, 8, _t(0, 3.8, 0), YELLOW)
		&"panneau_rue":
			# Deux plaques de rue croisées et un stop.
			kit.add_cylinder(0.035, 0.035, 2.75, 6, _t(0, 1.37, 0), STEEL)
			var green := Color(0.06, 0.36, 0.22)
			kit.add_box(Vector3(0.95, 0.2, 0.03), _t(0, 2.66, 0), green)
			kit.add_box(Vector3(0.7, 0.06, 0.036), _t(0, 2.66, 0), CREAM)
			kit.add_box(Vector3(0.03, 0.2, 0.95), _t(0, 2.86, 0), green)
			kit.add_box(Vector3(0.036, 0.06, 0.7), _t(0, 2.86, 0), CREAM)
			var face := Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI / 8.0)
			kit.add_cylinder(0.31, 0.31, 0.02, 8, _t(0, 2.18, -0.045, face), CREAM)
			kit.add_cylinder(0.27, 0.27, 0.02, 8, _t(0, 2.18, -0.055, face), RED)
			# « ALTO » en pavés blancs.
			for k in 4:
				kit.add_box(Vector3(0.07, 0.12, 0.01), _t(0.15 - k * 0.1, 2.18, -0.068), CREAM)
				kit.add_box(Vector3(0.025, 0.06, 0.012), _t(0.15 - k * 0.1, 2.16 if k % 2 == 0 else 2.2, -0.07), RED)
		&"bac_fleurs":
			var c: Color = [PINK, YELLOW, Color(0.95, 0.3, 0.15)][variant % 3]
			kit.add_frustum(Vector2(1.35, 0.46), Vector2(1.5, 0.6), 0.0, 0.45, CLAY if variant == 1 else STONE)
			kit.add_box(Vector3(1.56, 0.07, 0.66), _t(0, 0.46, 0), (CLAY if variant == 1 else STONE).darkened(0.12))
			kit.add_box(Vector3(1.4, 0.03, 0.5), _t(0, 0.49, 0), SOIL)
			for k in 3:
				var at := Vector3(-0.48 + k * 0.48, 0.66, 0.0)
				var s := Vector3(0.56, 0.42 + 0.08 * (k % 2), 0.5)
				_bush(kit, at, s, LEAF.lightened(0.05 * k), k * 0.7)
				_blooms(kit, at, s * 0.94, c, 11, 0.1)
		&"haie":
			# Haie taillée : un bloc de feuilles aux bords bosselés.
			kit.add_box(Vector3(1.84, 0.9, 0.5), _t(0, 0.46, 0), LEAF.darkened(0.08))
			for k in 5:
				_bush(kit, Vector3(-0.76 + k * 0.38, 0.88, 0.0), Vector3(0.6, 0.34, 0.68), LEAF.lightened(0.05 * (k % 2)), k * 1.1)
				_bush(kit, Vector3(-0.72 + k * 0.36, 0.36 + 0.2 * (k % 2), -0.2), Vector3(0.55, 0.6, 0.3), LEAF.darkened(0.05 * (k % 3)), k * 0.7)
				_bush(kit, Vector3(-0.72 + k * 0.36, 0.5 - 0.2 * (k % 2), 0.2), Vector3(0.55, 0.6, 0.3), LEAF.darkened(0.05 * (k % 3)), k * 0.4)
		&"bougainvillier":
			# Grimpe au mur (+Z) sur un treillis, cascade de fleurs.
			var c: Color = [Color(0.9, 0.12, 0.55), Color(1.0, 0.45, 0.12)][variant % 2]
			kit.add_frustum(Vector2(0.34, 0.3), Vector2(0.46, 0.4), 0.0, 0.42, CLAY, 0.0, 0.0)
			for x: float in [-0.5, 0.0, 0.5]:
				kit.add_box(Vector3(0.03, 2.1, 0.02), _t(x, 1.3, 0.2), WOOD)
			for y: float in [0.8, 1.5, 2.2]:
				kit.add_box(Vector3(1.15, 0.03, 0.02), _t(0, y, 0.19), WOOD)
			StreetInfraBuilder._bar(kit, Vector3(0, 0.4, 0), Vector3(0.12, 1.2, 0.12), 0.06, WOOD.darkened(0.3))
			StreetInfraBuilder._bar(kit, Vector3(0.12, 1.2, 0.12), Vector3(-0.1, 2.0, 0.12), 0.05, WOOD.darkened(0.3))
			var tufts := [[Vector3(0.1, 1.15, 0.08), 0.6], [Vector3(-0.35, 1.7, 0.08), 0.75], [Vector3(0.38, 1.85, 0.08), 0.8],
					[Vector3(-0.05, 2.35, 0.06), 0.95], [Vector3(0.65, 2.4, 0.08), 0.6], [Vector3(-0.65, 2.3, 0.08), 0.62]]
			for k in tufts.size():
				var s := Vector3(1.0, 0.75, 0.5) * float(tufts[k][1])
				_bush(kit, tufts[k][0], s, LEAF if k % 3 == 0 else _leaf(c.darkened(0.12 * (k % 2))), k * 0.9)
				_blooms(kit, tufts[k][0], s * 0.95, c, 12, 0.11)
		&"cactus":
			# Pot de terre cuite ; candélabre ou boules à fleur rose.
			kit.add_frustum(Vector2(0.38, 0.38), Vector2(0.56, 0.56), 0.0, 0.42, CLAY)
			kit.add_box(Vector3(0.62, 0.08, 0.62), _t(0, 0.42, 0), CLAY.darkened(0.15))
			kit.add_box(Vector3(0.5, 0.02, 0.5), _t(0, 0.465, 0), SOIL)
			var green := Color(0.25, 0.5, 0.28, 0.6)
			if variant % 2 == 0:
				kit.add_cylinder(0.14, 0.13, 1.35, 8, _t(0, 1.12, 0), green)
				kit.add_cylinder(0.13, 0.03, 0.12, 8, _t(0, 1.85, 0), green.lightened(0.1))
				for s: float in [-1.0, 1.0]:
					var y := 1.0 if s < 0.0 else 1.25
					kit.add_cylinder(0.08, 0.08, 0.3, 7, _t(s * 0.22, y, 0, Basis(Vector3.BACK, PI * 0.5)), green.darkened(0.1))
					kit.add_cylinder(0.09, 0.08, 0.5, 7, _t(s * 0.36, y + 0.22, 0), green)
					kit.add_cylinder(0.08, 0.02, 0.08, 7, _t(s * 0.36, y + 0.51, 0), PINK)
			else:
				_bush(kit, Vector3(0, 0.75, 0), Vector3(0.62, 0.62, 0.62), green)
				_bush(kit, Vector3(0.14, 1.2, 0.02), Vector3(0.4, 0.42, 0.4), green.lightened(0.08), 0.5)
				_blooms(kit, Vector3(0.14, 1.2, 0.02), Vector3(0.36, 0.44, 0.36), PINK, 6, 0.09)
		&"arbre":
			# Arbre de trottoir dans sa grille : flamboyant, ficus ou jacaranda.
			var c: Color = [Color(0.95, 0.25, 0.08), Color(0.2, 0.5, 0.18), Color(0.55, 0.35, 0.85)][variant % 3]
			kit.add_box(Vector3(1.1, 0.03, 1.1), _t(0, 0.015, 0), IRON)
			kit.add_box(Vector3(0.7, 0.035, 0.7), _t(0, 0.02, 0), SOIL)
			var bark := Color(0.42, 0.32, 0.24, 0.9)
			kit.add_cylinder(0.17, 0.12, 1.3, 7, _t(0, 0.65, 0), bark)
			kit.add_cylinder(0.12, 0.09, 1.0, 7, _t(0.05, 1.78, 0.02, Basis(Vector3.BACK, -0.1)), bark)
			var crowns := [[Vector3(-0.6, 2.9, 0.2), 1.5], [Vector3(0.65, 3.05, -0.3), 1.6], [Vector3(0.05, 3.55, 0.35), 1.7], [Vector3(0.1, 2.85, -0.75), 1.25]]
			for k in crowns.size():
				var at: Vector3 = crowns[k][0]
				StreetInfraBuilder._bar(kit, Vector3(0.08, 2.0, 0.02), at, 0.08, bark)
				var s := Vector3(1.0, 0.72, 1.0) * float(crowns[k][1])
				_bush(kit, at, s, LEAF.lightened(0.05 * k), k * 1.3)
				if variant % 3 != 1:
					_blooms(kit, at, s * 0.94, c, 15, 0.2)
			# Tuteur de bois.
			kit.add_box(Vector3(0.05, 1.5, 0.05), _t(0.3, 0.75, 0.0), WOOD)
			kit.add_box(Vector3(0.3, 0.04, 0.02), _t(0.16, 1.35, 0.0), IRON)
		_:
			_build_more(kind, variant, kit, glow)


static func _build_more(kind: StringName, variant: int, kit: MeshKit, glow: MeshKit) -> void:
	match kind:
		&"douche":
			# Douche de plage : caillebotis, mât carrelé, deux pommes.
			kit.add_box(Vector3(1.3, 0.06, 1.3), _t(0, 0.03, 0), STONE)
			for k in 6:
				kit.add_box(Vector3(1.1, 0.04, 0.12), _t(0, 0.08, -0.45 + k * 0.18), PLANK)
			kit.add_box(Vector3(0.26, 2.0, 0.26), _t(0, 1.0, 0), TEAL)
			for k in 4:
				kit.add_box(Vector3(0.275, 0.1, 0.275), _t(0, 0.35 + k * 0.45, 0), CREAM)
			for s: float in [-1.0, 1.0]:
				kit.add_cylinder(0.025, 0.025, 0.5, 6, _t(0, 2.08, s * 0.3, Basis(Vector3.RIGHT, PI * 0.5)), STEEL)
				kit.add_cylinder(0.11, 0.04, 0.09, 8, _t(0, 2.03, s * 0.55), STEEL)
				kit.add_cylinder(0.05, 0.05, 0.05, 6, _t(0, 1.15, s * 0.15, Basis(Vector3.RIGHT, PI * 0.5)), STEEL)
		&"longue_vue":
			kit.add_cylinder(0.2, 0.17, 0.08, 9, _t(0, 0.04, 0), IRON)
			kit.add_cylinder(0.08, 0.06, 1.05, 8, _t(0, 0.6, 0), TEAL)
			var tilt := Basis(Vector3.RIGHT, 0.12)
			kit.add_box(Vector3(0.12, 0.14, 0.14), _t(0, 1.17, 0), IRON)
			for x: float in [-0.08, 0.08]:
				kit.add_cylinder(0.085, 0.085, 0.36, 9, _t(x, 1.34, 0, tilt * Basis(Vector3.RIGHT, PI * 0.5)), STEEL)
				kit.add_cylinder(0.065, 0.065, 0.02, 9, _t(x, 1.36, -0.19, tilt * Basis(Vector3.RIGHT, PI * 0.5)), Color(0.15, 0.3, 0.4))
			kit.add_box(Vector3(0.1, 0.1, 0.05), _t(0, 1.05, 0.1), YELLOW)
		&"cabine_bain":
			# Cabine de plage à rayures, toit pointu, porte et hublot.
			var c: Color = [PINK, TEAL, YELLOW, Color(0.25, 0.5, 0.95)][variant % 4]
			kit.add_box(Vector3(1.6, 0.12, 1.6), _t(0, 0.08, 0), WOOD)
			for k in 7:
				kit.add_box(Vector3(1.42 / 7.0, 1.85, 1.42), _t(-0.71 + 1.42 * (k + 0.5) / 7.0, 1.06, 0), c if k % 2 == 0 else CREAM)
			var ridge := 2.6
			for s: float in [-1.0, 1.0]:
				StreetInfraBuilder._quad(kit, Vector3(0, ridge, -0.85), Vector3(0, ridge, 0.85), Vector3(s * 0.88, 1.9, 0.85), Vector3(s * 0.88, 1.9, -0.85),
						Vector3(s, 1, 0), c.darkened(0.25))
				StreetInfraBuilder._quad(kit, Vector3(0, ridge - 0.05, -0.85), Vector3(0, ridge - 0.05, 0.85), Vector3(s * 0.88, 1.86, 0.85), Vector3(s * 0.88, 1.86, -0.85),
						Vector3(-s, -1, 0), WOOD.darkened(0.3))
				var z := 0.71 * s
				kit.add_triangle(Vector3(0.71 * s, 1.95, z), Vector3(-0.71 * s, 1.95, z), Vector3(0, ridge - 0.1, z), CREAM)
			kit.add_box(Vector3(0.72, 1.6, 0.04), _t(0, 0.95, -0.73), PLANK)
			kit.add_box(Vector3(0.6, 0.06, 0.05), _t(0, 0.6, -0.74), WOOD)
			kit.add_box(Vector3(0.6, 0.06, 0.05), _t(0, 1.3, -0.74), WOOD)
			kit.add_cylinder(0.13, 0.13, 0.03, 9, _t(0, 1.5, -0.755, Basis(Vector3.RIGHT, PI * 0.5)), Color(0.2, 0.35, 0.42))
			kit.add_box(Vector3(0.05, 0.05, 0.06), _t(0.27, 0.95, -0.77), STEEL)
		&"transat":
			# Chaise longue à rayures, dossier relevé, tête vers +Z.
			var c := PINK if variant % 2 == 0 else TEAL
			for s: float in [-0.3, 0.3]:
				kit.add_box(Vector3(0.05, 0.05, 1.3), _t(s, 0.3, -0.25), PLANK)
				StreetInfraBuilder._bar(kit, Vector3(s, 0.3, 0.38), Vector3(s, 0.85, 0.88), 0.05, PLANK)
				for z: float in [-0.8, 0.3]:
					kit.add_box(Vector3(0.05, 0.3, 0.05), _t(s, 0.15, z), PLANK)
			for k in 6:
				kit.add_box(Vector3(0.58, 0.04, 0.2), _t(0, 0.33, -0.8 + k * 0.21), c if k % 2 == 0 else CREAM)
			for k in 3:
				kit.add_box(Vector3(0.58, 0.04, 0.24), _t(0, 0.44 + k * 0.17, 0.46 + k * 0.155, Basis(Vector3.RIGHT, -0.83)), CREAM if k % 2 == 0 else c)
			kit.add_box(Vector3(0.36, 0.09, 0.16), _t(0, 0.83, 0.79, Basis(Vector3.RIGHT, -0.83)), CREAM)
		&"glaciere":
			var c := RED if variant % 2 == 0 else Color(0.15, 0.4, 0.8)
			kit.add_box(Vector3(0.6, 0.3, 0.38), _t(0, 0.17, 0), c)
			kit.add_box(Vector3(0.64, 0.08, 0.42), _t(0, 0.36, 0), CREAM)
			kit.add_box(Vector3(0.62, 0.04, 0.4), _t(0, 0.27, 0), CREAM)
			kit.add_box(Vector3(0.44, 0.03, 0.04), _t(0, 0.45, 0), CREAM)
			for x: float in [-0.21, 0.21]:
				kit.add_box(Vector3(0.03, 0.08, 0.04), _t(x, 0.41, 0), CREAM)
			for k in 3:
				kit.add_cylinder(0.035, 0.035, 0.13, 7, _t(0.42 + 0.08 * (k % 2), 0.065, -0.12 + k * 0.11), [RED, TEAL, YELLOW][k])
		&"velos":
			# Râtelier en arceaux et deux vélos (un seul s'il en manque un).
			for x: float in [-0.75, -0.25, 0.25, 0.75]:
				for z: float in [-0.28, 0.28]:
					kit.add_cylinder(0.02, 0.02, 0.7, 5, _t(x, 0.35, z), STEEL)
				kit.add_box(Vector3(0.04, 0.04, 0.6), _t(x, 0.7, 0), STEEL)
			kit.add_box(Vector3(1.6, 0.04, 0.04), _t(0, 0.04, 0.28), STEEL)
			kit.add_box(Vector3(1.6, 0.04, 0.04), _t(0, 0.04, -0.28), STEEL)
			_bike(kit, -0.5, PINK if variant % 2 == 0 else YELLOW)
			if variant % 2 == 0:
				_bike(kit, 0.5, TEAL)
		&"poubelle_renversee":
			# Poubelle en tôle couchée, contenu par terre, couvercle à côté.
			var side := Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, 0.2)
			kit.add_cylinder(0.26, 0.31, 0.85, 10, _t(-0.05, 0.3, 0, side), STEEL, false)
			kit.add_cylinder(0.24, 0.24, 0.02, 10, _t(0.36, 0.3, 0, side), IRON)
			for x: float in [-0.3, 0.15]:
				kit.add_cylinder(0.32, 0.32, 0.04, 10, _t(x, 0.31, 0, side), STEEL.darkened(0.2), false)
			kit.add_cylinder(0.31, 0.27, 0.05, 10, _t(-0.45, 0.04, 0.6), STEEL)
			kit.add_box(Vector3(0.1, 0.04, 0.03), _t(-0.45, 0.09, 0.6), IRON)
			_bush(kit, Vector3(-0.72, 0.2, 0.0), Vector3(0.6, 0.4, 0.55), Color(0.09, 0.09, 0.1, 0.5))
			for k in 7:
				var a := k * 1.7
				kit.add_box(Vector3(0.14, 0.05, 0.1), _t(-0.95 + cos(a) * 0.35, 0.025, sin(a) * 0.45, Basis(Vector3.UP, a)),
						[CREAM, RED, YELLOW, STEEL, Color(0.45, 0.3, 0.15), TEAL, CREAM][k])
		&"brasero":
			# Fût percé, braises et flammes (elles éclairent la nuit).
			var rust := Color(0.4, 0.22, 0.12, 0.8)
			kit.add_cylinder(0.29, 0.29, 0.86, 10, _t(0, 0.43, 0), rust, false)
			for y: float in [0.05, 0.42, 0.84]:
				kit.add_cylinder(0.305, 0.305, 0.04, 10, _t(0, y, 0), rust.darkened(0.3), false)
			for k in 8:
				var a := TAU * k / 8.0
				glow.add_box(Vector3(0.05, 0.09, 0.03), _t(cos(a) * 0.29, 0.26, sin(a) * 0.29, Basis(Vector3.UP, -a + PI * 0.5)), Color(1.0, 0.4, 0.05))
			kit.add_cylinder(0.27, 0.27, 0.02, 10, _t(0, 0.76, 0), Color(0.12, 0.08, 0.06))
			for k in 4:
				kit.add_box(Vector3(0.08, 0.08, 0.6), _t(0, 0.86, 0, Basis(Vector3.UP, k * 0.8) * Basis(Vector3.RIGHT, 0.5)), WOOD.darkened(0.5))
			for k in 5:
				var a := TAU * k / 5.0
				var h := 0.45 + 0.18 * (k % 3)
				glow.add_cylinder(0.1, 0.0, h, 4, _t(cos(a) * 0.12, 0.78 + h * 0.5, sin(a) * 0.12, Basis(Vector3.UP, a)), Color(1.0, 0.5 + 0.1 * (k % 3), 0.08))
			glow.add_cylinder(0.1, 0.0, 0.85, 4, _t(0, 1.2, 0), Color(1.0, 0.85, 0.35))
		&"canape":
			# Canapé abandonné, ressorts à l'air.
			var c: Color = [Color(0.6, 0.32, 0.16, 0.5), Color(0.36, 0.42, 0.22, 0.5), Color(0.62, 0.22, 0.32, 0.5)][variant % 3]
			kit.add_box(Vector3(1.8, 0.26, 0.8), _t(0, 0.24, 0), c.darkened(0.2))
			for k in 2:
				kit.add_box(Vector3(0.72, 0.16, 0.62), _t(-0.38 + k * 0.76, 0.45, -0.07, Basis(Vector3.BACK, 0.05 * (1 - 2 * k))), c)
			kit.add_box(Vector3(1.8, 0.5, 0.2), _t(0, 0.62, 0.34, Basis(Vector3.RIGHT, -0.12)), c)
			for s: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.2, 0.42, 0.8), _t(s * 0.86, 0.45, 0), c.lightened(0.06))
				for z: float in [-0.32, 0.32]:
					kit.add_box(Vector3(0.07, 0.12, 0.07), _t(s * 0.8, 0.06, z), WOOD)
			kit.add_box(Vector3(0.34, 0.02, 0.26), _t(0.4, 0.535, -0.1, Basis(Vector3.UP, 0.4)), Color(0.85, 0.78, 0.6))
			for k in 2:
				kit.add_cylinder(0.05, 0.03, 0.14, 6, _t(0.33 + k * 0.12, 0.6, -0.12, Basis(Vector3.BACK, 0.3)), STEEL)
			kit.add_box(Vector3(0.4, 0.3, 0.022), _t(-0.4, 0.68, 0.225, Basis(Vector3.RIGHT, -0.12)), c.darkened(0.3))
		&"caddie":
			# Chariot de supermarché : panier grillagé en barreaux.
			var far := 0.42
			for s: float in [-1.0, 1.0]:
				for k in 4:
					StreetInfraBuilder._bar(kit, Vector3(s * 0.24, 0.5 + k * 0.13, -far), Vector3(s * 0.28, 0.45 + k * 0.16, far), 0.018, STEEL)
				for k in 6:
					var z := lerpf(-far, far, k / 5.0)
					kit.add_box(Vector3(0.015, 0.46, 0.015), _t(s * lerpf(0.24, 0.28, k / 5.0), 0.7, z), STEEL)
				kit.add_box(Vector3(0.03, 0.03, 0.85), _t(s * 0.2, 0.16, 0), STEEL)
				StreetInfraBuilder._bar(kit, Vector3(s * 0.2, 0.16, far), Vector3(s * 0.26, 1.0, far + 0.08), 0.03, STEEL)
				for z: float in [-0.36, 0.36]:
					kit.add_cylinder(0.06, 0.06, 0.04, 7, _t(s * 0.2, 0.07, z, Basis(Vector3.BACK, PI * 0.5)), IRON)
			for k in 5:
				kit.add_box(Vector3(0.015, 0.44, 0.015), _t(-0.2 + k * 0.1, 0.7, -far), STEEL)
				kit.add_box(Vector3(0.015, 0.015, 0.84), _t(-0.2 + k * 0.1, 0.48, 0), STEEL)
			kit.add_cylinder(0.025, 0.025, 0.56, 7, _t(0, 1.0, far + 0.08, Basis(Vector3.BACK, PI * 0.5)), RED)
			kit.add_box(Vector3(0.36, 0.3, 0.3), _t(0.02, 0.65, -0.12, Basis(Vector3.UP, 0.3)), Color(0.62, 0.48, 0.3))
			_bush(kit, Vector3(0, 0.7, 0.22), Vector3(0.42, 0.4, 0.36), Color(0.1, 0.1, 0.12, 0.5))
		&"fut":
			# Fût de carburant : rouge, bande jaune, flamme de danger. Il explose.
			kit.add_cylinder(0.3, 0.3, 0.88, 12, _t(0, 0.44, 0), RED, true, RED.darkened(0.25))
			for y: float in [0.03, 0.3, 0.6, 0.87]:
				kit.add_cylinder(0.315, 0.315, 0.04, 12, _t(0, y, 0), RED.darkened(0.3), false)
			kit.add_cylinder(0.306, 0.306, 0.2, 12, _t(0, 0.45, 0), YELLOW, false)
			for k in 3:
				var a := TAU * k / 3.0
				var b := Basis(Vector3.UP, a)
				kit.add_triangle(b * Vector3(0.09, 0.37, -0.32), b * Vector3(-0.09, 0.37, -0.32), b * Vector3(0, 0.54, -0.32), IRON)
				kit.add_triangle(b * Vector3(-0.09, 0.37, -0.32), b * Vector3(0.09, 0.37, -0.32), b * Vector3(0, 0.54, -0.32), IRON)
			kit.add_cylinder(0.05, 0.05, 0.03, 7, _t(0.15, 0.895, 0), STEEL)
		&"bobine":
			# Touret de câble couché, câble noir enroulé.
			for y: float in [0.06, 0.74]:
				kit.add_cylinder(0.65, 0.65, 0.08, 12, _t(0, y, 0), PLANK)
				for k in 3:
					kit.add_box(Vector3(1.2, 0.02, 0.1), _t(0, y + (0.045 if y > 0.5 else -0.03), 0, Basis(Vector3.UP, k * PI / 3.0)), WOOD.darkened(0.15))
			for k in 4:
				kit.add_cylinder(0.42 + 0.03 * (k % 2), 0.42 + 0.03 * (k % 2), 0.15, 12, _t(0, 0.17 + k * 0.155, 0), Color(0.09, 0.09, 0.1, 0.5), false)
			kit.add_cylinder(0.09, 0.09, 0.03, 8, _t(0, 0.79, 0), IRON)


static func _bike(kit: MeshKit, x: float, c: Color) -> void:
	var lean := 0.09
	var side := Basis(Vector3.BACK, PI * 0.5 + lean)
	for z: float in [-0.5, 0.5]:
		kit.add_cylinder(0.33, 0.33, 0.035, 12, _t(x, 0.34, z, side), IRON, false)
		kit.add_cylinder(0.29, 0.29, 0.03, 12, _t(x, 0.34, z, side), STEEL, false)
		for k in 3:
			kit.add_box(Vector3(0.012, 0.58, 0.012), _t(x, 0.34, z, Basis(Vector3.RIGHT, k * PI / 3.0)), STEEL)
		kit.add_cylinder(0.04, 0.04, 0.06, 6, _t(x, 0.34, z, side), STEEL)
	var seat := Vector3(x, 0.82, 0.2)
	var pedal := Vector3(x, 0.32, 0.05)
	var head := Vector3(x, 0.84, -0.33)
	for bar: Array in [[Vector3(x, 0.34, 0.5), pedal], [Vector3(x, 0.34, 0.5), Vector3(x, 0.7, 0.18)], [pedal, seat], [pedal, Vector3(x, 0.68, -0.36)],
			[Vector3(x, 0.72, 0.17), Vector3(x, 0.76, -0.34)], [Vector3(x, 0.34, -0.5), head]]:
		StreetInfraBuilder._bar(kit, bar[0], bar[1], 0.035, c)
	kit.add_box(Vector3(0.12, 0.05, 0.24), _t(x, 0.86, 0.22), IRON)
	kit.add_box(Vector3(0.46, 0.03, 0.03), _t(x, 0.9, -0.36), STEEL)
	kit.add_box(Vector3(0.2, 0.03, 0.03), _t(x, 0.32, 0.05), IRON)
	kit.add_box(Vector3(0.26, 0.18, 0.18), _t(x, 0.8, -0.52), WOOD)


# --- Modèles de quartier -------------------------------------------------------------

## Lampadaire : 1 = bord de mer et quartiers chics (crosse et globe Art déco),
## 2 = centre-ville (mât carré à double rampe). Même hauteur, même portée.
static func lamppost(kit: MeshKit, glow: MeshKit, variant: int) -> void:
	if variant == 1:
		var c := Color(0.1, 0.42, 0.42)
		kit.add_cylinder(0.26, 0.2, 0.14, 9, _t(0, 0.07, 0), CREAM)
		kit.add_cylinder(0.17, 0.12, 0.85, 9, _t(0, 0.56, 0), c)
		kit.add_cylinder(0.16, 0.16, 0.06, 9, _t(0, 1.0, 0), YELLOW)
		kit.add_cylinder(0.085, 0.065, 4.8, 9, _t(0, 3.4, 0), c)
		for y: float in [2.6, 4.4]:
			kit.add_cylinder(0.1, 0.1, 0.05, 9, _t(0, y, 0), YELLOW)
		var last := Vector3(0, 5.75, 0)
		for k in 6:
			var a := PI * (k + 1) / 6.0
			var p := Vector3(0, 5.75 + sin(a) * 0.5, -0.65 + cos(a) * 0.65)
			StreetInfraBuilder._bar(kit, last, p, 0.07, c)
			last = p
		# Volute sous la crosse.
		StreetInfraBuilder._bar(kit, Vector3(0, 5.2, 0), Vector3(0, 5.75, -0.55), 0.04, YELLOW)
		StreetInfraBuilder._bar(kit, Vector3(0, 5.75, -0.55), Vector3(0, 6.2, -0.45), 0.04, YELLOW)
		kit.add_cylinder(0.24, 0.07, 0.18, 9, _t(0, 5.72, -1.3), c)
		glow.add_cylinder(0.12, 0.23, 0.17, 9, _t(0, 5.36, -1.3), LAMP)
		glow.add_cylinder(0.23, 0.2, 0.19, 9, _t(0, 5.54, -1.3), LAMP)
		return
	var grey := Color(0.3, 0.33, 0.37, 0.8)
	kit.add_box(Vector3(0.42, 0.1, 0.42), _t(0, 0.05, 0), STONE)
	kit.add_box(Vector3(0.22, 0.9, 0.22), _t(0, 0.5, 0), grey.darkened(0.2))
	kit.add_box(Vector3(0.14, 5.2, 0.14), _t(0, 3.4, 0), grey)
	kit.add_box(Vector3(0.235, 0.09, 0.235), _t(0, 0.98, 0), PINK)
	for z: float in [-1.0, 1.0]:
		var reach := 1.75 if z < 0.0 else 0.75
		kit.add_box(Vector3(0.08, 0.08, reach), _t(0, 5.98, z * reach * 0.5), grey)
		kit.add_box(Vector3(0.3, 0.1, 0.85 if z < 0.0 else 0.5), _t(0, 6.02, z * (reach - 0.1)), grey.darkened(0.25))
		glow.add_box(Vector3(0.22, 0.04, 0.75 if z < 0.0 else 0.4), _t(0, 5.95, z * (reach - 0.1)), Color(0.95, 0.97, 1.0))
	# Fanion de la ville.
	kit.add_box(Vector3(0.03, 0.03, 0.6), _t(0, 4.6, 0.32), IRON)
	kit.add_box(Vector3(0.02, 1.1, 0.5), _t(0, 4.02, 0.34), TEAL)
	kit.add_box(Vector3(0.025, 0.2, 0.5), _t(0, 3.8, 0.34), PINK)
	kit.add_box(Vector3(0.025, 0.1, 0.5), _t(0, 4.3, 0.34), YELLOW)


## Banc : 1 = béton et lattes de couleur (mer, quartiers chics), 2 = ghetto
## (une latte en moins, tagué, une canette).
static func bench(kit: MeshKit, variant: int) -> void:
	if variant == 1:
		for s: float in [-1.0, 1.0]:
			kit.add_frustum(Vector2(0.2, 0.5), Vector2(0.14, 0.44), 0.0, 0.42, STONE, s * 0.72, 0.0)
			kit.add_box(Vector3(0.14, 0.5, 0.12), _t(s * 0.72, 0.62, 0.23, Basis(Vector3.RIGHT, -0.2)), STONE)
		for k in 4:
			kit.add_box(Vector3(1.8, 0.055, 0.1), _t(0, 0.45, -0.19 + k * 0.125), TEAL if k % 2 == 0 else CREAM)
		for k in 3:
			kit.add_box(Vector3(1.8, 0.11, 0.045), _t(0, 0.6 + k * 0.14, 0.2 + k * 0.03, Basis(Vector3.RIGHT, -0.2)), PINK if k == 1 else CREAM)
		return
	for k in 3:
		if k == 1:
			# Latte cassée : il n'en reste qu'un bout.
			kit.add_box(Vector3(0.7, 0.05, 0.13), _t(-0.55, 0.42, 0.0, Basis(Vector3.BACK, -0.06)), WOOD.darkened(0.25))
			continue
		kit.add_box(Vector3(1.8, 0.05, 0.13), _t(0, 0.42, -0.15 + k * 0.15), WOOD.darkened(0.3))
	for k in 2:
		kit.add_box(Vector3(1.8, 0.1, 0.04), _t(0, 0.6 + k * 0.17, 0.24 + k * 0.03, Basis(Vector3.RIGHT, -0.2)), WOOD.darkened(0.2))
	for x: float in [-0.75, 0.75]:
		kit.add_box(Vector3(0.06, 0.4, 0.46), _t(x, 0.2, 0.0), IRON)
		kit.add_box(Vector3(0.06, 0.5, 0.05), _t(x, 0.65, 0.27, Basis(Vector3.RIGHT, -0.2)), IRON)
	# Tag sur le dossier, canette sur l'assise.
	for k in 5:
		kit.add_box(Vector3(0.04, 0.13, 0.012), _t(0.1 + k * 0.1, 0.69, 0.225, Basis(Vector3.BACK, 0.5 if k % 2 == 0 else -0.5) * Basis(Vector3.RIGHT, -0.2)), PINK)
	kit.add_cylinder(0.033, 0.033, 0.12, 7, _t(-0.6, 0.5, -0.15), RED)


## Poubelle : 1 = tonneau de béton à dôme turquoise, 2 = tôle cabossée qui déborde.
static func bin(kit: MeshKit, variant: int) -> void:
	if variant == 1:
		kit.add_cylinder(0.27, 0.3, 0.72, 10, _t(0, 0.36, 0), STONE)
		for k in 10:
			var a := TAU * k / 10.0
			kit.add_box(Vector3(0.05, 0.62, 0.03), _t(cos(a) * 0.285, 0.36, sin(a) * 0.285, Basis(Vector3.UP, -a + PI * 0.5)), CREAM)
		kit.add_cylinder(0.33, 0.33, 0.06, 10, _t(0, 0.74, 0), TEAL)
		kit.add_cylinder(0.31, 0.2, 0.18, 10, _t(0, 0.86, 0), TEAL)
		kit.add_cylinder(0.2, 0.05, 0.08, 10, _t(0, 0.99, 0), TEAL)
		kit.add_box(Vector3(0.3, 0.12, 0.05), _t(0, 0.86, -0.27), IRON)
		return
	kit.add_cylinder(0.24, 0.29, 0.8, 10, _t(0, 0.4, 0, Basis(Vector3.BACK, 0.04)), STEEL, false)
	for y: float in [0.12, 0.42, 0.72]:
		kit.add_cylinder(0.275 + y * 0.04, 0.275 + y * 0.04, 0.035, 10, _t(-y * 0.03, y, 0), STEEL.darkened(0.2), false)
	_bush(kit, Vector3(-0.02, 0.9, 0), Vector3(0.6, 0.42, 0.58), Color(0.09, 0.09, 0.1, 0.5))
	_bush(kit, Vector3(0.38, 0.17, 0.12), Vector3(0.5, 0.36, 0.45), Color(0.12, 0.13, 0.12, 0.5), 0.7)
	kit.add_box(Vector3(0.18, 0.03, 0.12), _t(-0.32, 0.02, -0.2, Basis(Vector3.UP, 0.6)), CREAM)
	kit.add_cylinder(0.033, 0.033, 0.12, 7, _t(-0.3, 0.035, 0.12, Basis(Vector3.BACK, PI * 0.5)), RED)


## Quel modèle de lampadaire, de banc ou de poubelle dans ce quartier.
static func district_variant(zone_id: StringName) -> int:
	if zone_id in [&"plage", &"marina", &"riche", &"golf"]:
		return 1
	return 0
