class_name PropMeshes
extends RefCounted
## Maillages low-poly du mobilier urbain et de la plage (un par type, mis en
## cache). Origine au sol, devant (côté rue) vers -Z.

const METAL := Color(0.42, 0.44, 0.47)
const DARK := Color(0.12, 0.12, 0.14)
const WOOD := Color(0.55, 0.36, 0.2)
const GLASS := Color(0.42, 0.58, 0.68)
const LAMP := Color(1.0, 0.86, 0.6)
const PHONE_BLUE := Color(0.15, 0.3, 0.72)
const BUS_YELLOW := Color(1.0, 0.8, 0.12)
const SIGNAL_YELLOW := Color(0.92, 0.72, 0.1)
const POLE_WOOD := Color(0.33, 0.24, 0.16)
## Lampes des feux (voir shaders/traffic_light.gdshader : la couleur dit la lampe).
const LAMP_RED := Color(1.0, 0.1, 0.05)
const LAMP_AMBER := Color(1.0, 0.6, 0.05)
const LAMP_GREEN := Color(0.1, 1.0, 0.45)
## Poteau électrique (repère local) : points d'attache des câbles, le long de
## la ligne (X local). Trois fils électriques en haut, le téléphone en dessous.
const POLE_WIRES := [Vector3(0, 8.05, -0.75), Vector3(0, 8.05, 0.75), Vector3(0, 8.62, 0)]
const POLE_PHONE := Vector3(0, 6.3, -0.16)
## Feu tricolore : longueur de la potence au-dessus de la chaussée (-Z local).
const SIGNAL_ARM := 3.6
## Non typé exprès : un tableau constant typé de tableaux est mal relu par
## Godot 4.7 (valeurs nulles). On convertit à l'usage.
const TOWELS := [
	[Color(1.0, 0.35, 0.6), Color(0.98, 0.96, 0.92)],
	[Color(0.15, 0.55, 0.95), Color(1.0, 0.85, 0.2)],
	[Color(0.2, 0.75, 0.45), Color(1.0, 0.55, 0.15)],
	[Color(0.55, 0.3, 0.85), Color(0.2, 0.85, 0.8)],
]

static var _cache := {}


## Maillage d'un type d'objet (`variant` : coloris des serviettes et parasols).
static func mesh(kind: StringName, variant := 0) -> ArrayMesh:
	var key := "%s/%d" % [kind, variant]
	if not _cache.has(key):
		_cache[key] = _build(kind, variant)
	return _cache[key]


## Le même objet cassé (lampes éteintes, sans matériau à part) : feu plié.
static func dead_mesh(kind: StringName) -> ArrayMesh:
	var key := "%s/mort" % kind
	if not _cache.has(key):
		_cache[key] = _build(kind, 0, true)
	return _cache[key]


## Combien de coloris pour ce type.
static func variants(kind: StringName) -> int:
	if kind == &"serviette" or kind == &"parasol":
		return TOWELS.size()
	# Un poteau sur trois porte un transformateur.
	return 3 if kind == &"poteau" else 1


## Forme de collision (ou null : on passe à travers) et son centre local.
static func collision(kind: StringName) -> Array:
	match kind:
		&"lampadaire", &"feu":
			var c := CylinderShape3D.new()
			c.radius = 0.12
			c.height = 6.0
			return [c, Vector3(0, 3.0, 0)]
		&"poteau":
			var c := CylinderShape3D.new()
			c.radius = 0.14
			c.height = 8.6
			return [c, Vector3(0, 4.3, 0)]
		&"cabine":
			var b := BoxShape3D.new()
			b.size = Vector3(1.0, 2.4, 1.0)
			return [b, Vector3(0, 1.2, 0)]
		&"arret_bus":
			var b := BoxShape3D.new()
			b.size = Vector3(3.3, 2.5, 0.25)
			return [b, Vector3(0, 1.25, 0.55)]
		&"banc":
			var b := BoxShape3D.new()
			b.size = Vector3(1.8, 0.5, 0.5)
			return [b, Vector3(0, 0.25, 0)]
		&"carcasse":
			var b := BoxShape3D.new()
			b.size = Vector3(1.8, 1.2, 4.3)
			return [b, Vector3(0, 0.6, 0)]
	return []


static func _build(kind: StringName, variant: int, dead := false) -> ArrayMesh:
	var kit := MeshKit.new()
	var glow := MeshKit.new()
	# Lampes éteintes : avec le reste, assombries.
	var lamps := MeshKit.new() if not dead else kit
	match kind:
		&"feu":
			# Mât au bord du trottoir, potence au-dessus de la voie (-Z), feux
			# tournés vers les voitures qui arrivent (-X).
			kit.add_cylinder(0.17, 0.17, 0.3, 8, _at(0, 0.15, 0), DARK)
			kit.add_cylinder(0.1, 0.08, 5.9, 8, _at(0, 2.95, 0), METAL.darkened(0.2))
			kit.add_box(Vector3(0.09, 0.09, SIGNAL_ARM), _at(0, 5.7, -SIGNAL_ARM * 0.5), METAL.darkened(0.2))
			# Hauban entre le mât et la potence.
			var brace := Vector3(0, 0.9, -1.4)
			kit.add_box(Vector3(0.04, 0.04, brace.length()), _at(0, 5.25, -0.7, Basis(Vector3.RIGHT, atan2(brace.y, -brace.z))), METAL.darkened(0.2))
			kit.add_box(Vector3(0.05, 0.3, 0.05), _at(0, 5.55, -SIGNAL_ARM + 0.2), DARK)
			_signal_head(kit, lamps, Vector3(0, 4.95, -SIGNAL_ARM + 0.2), 1.0, dead)
			_signal_head(kit, lamps, Vector3(-0.22, 3.1, 0), 0.8, dead)
			# Petit panneau du nom de rue sur la potence.
			kit.add_box(Vector3(0.03, 0.26, 1.1), _at(0, 5.95, -1.6), Color(0.1, 0.35, 0.2))
			kit.add_box(Vector3(0.035, 0.2, 1.04), _at(0, 5.95, -1.6), Color(0.85, 0.9, 0.85))
		&"poteau":
			# Poteau en bois goudronné, traverse et isolateurs, fil du téléphone.
			kit.add_cylinder(0.15, 0.11, 8.7, 7, _at(0, 4.35, 0), POLE_WOOD)
			kit.add_box(Vector3(0.12, 0.12, 1.9), _at(0, 7.9, 0), POLE_WOOD.darkened(0.15))
			for k: float in [-0.5, 0.5]:
				kit.add_box(Vector3(0.05, 0.05, 0.75), _at(0, 7.6, k * 0.62, Basis(Vector3.RIGHT, k * 1.4)), METAL.darkened(0.3))
			var insulator := Color(0.55, 0.72, 0.62)
			for wire: Vector3 in POLE_WIRES:
				kit.add_cylinder(0.05, 0.035, 0.18, 6, _at(wire.x, wire.y - 0.06, wire.z), insulator)
			kit.add_box(Vector3(0.06, 0.08, 0.3), _at(0, POLE_PHONE.y, -0.1), DARK)
			# Plaque numérotée et marches de grimpeur.
			kit.add_box(Vector3(0.16, 0.22, 0.02), _at(0, 2.6, -0.13), Color(0.85, 0.75, 0.2))
			for k in 6:
				var y := 3.4 + k * 0.55
				var side := 1.0 if k % 2 == 0 else -1.0
				kit.add_box(Vector3(0.36, 0.03, 0.03), _at(0.2 * side, y, 0), METAL.darkened(0.3))
			if variant == 2:
				# Transformateur côté terrain (+Z), avec ses deux fils.
				var grey := Color(0.5, 0.53, 0.52)
				kit.add_box(Vector3(0.12, 0.6, 0.3), _at(0, 6.9, 0.18), DARK)
				kit.add_cylinder(0.3, 0.3, 0.95, 10, _at(0, 6.95, 0.5), grey, true, grey.darkened(0.2))
				kit.add_cylinder(0.32, 0.32, 0.06, 10, _at(0, 7.45, 0.5), grey.darkened(0.2))
				for x: float in [-0.12, 0.12]:
					kit.add_cylinder(0.04, 0.03, 0.2, 6, _at(x, 7.58, 0.5), insulator)
		&"lampadaire":
			# Modèles (6/6) : socle à collerette et trappe, fût effilé à bague,
			# crosse en trois coudes, tête « cobra » à vasque allumée.
			kit.add_cylinder(0.22, 0.22, 0.08, 8, _at(0, 0.04, 0), DARK)
			kit.add_cylinder(0.17, 0.15, 0.7, 8, _at(0, 0.43, 0), DARK)
			kit.add_box(Vector3(0.12, 0.3, 0.02), _at(0, 0.45, -0.155), METAL.darkened(0.35))
			kit.add_cylinder(0.11, 0.075, 5.3, 8, _at(0, 3.45, 0), METAL)
			kit.add_cylinder(0.12, 0.12, 0.1, 8, _at(0, 4.6, 0), METAL.darkened(0.25))
			var bends := [Vector3(0, 6.0, 0), Vector3(0, 6.25, -0.35), Vector3(0, 6.3, -0.9), Vector3(0, 6.2, -1.55)]
			for k in 3:
				var a: Vector3 = bends[k]
				var b: Vector3 = bends[k + 1]
				var d := b - a
				kit.add_box(Vector3(0.08, 0.08, d.length() + 0.06), _at((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5,
						Basis(Vector3.RIGHT, atan2(d.y, -d.z))), METAL)
			kit.add_box(Vector3(0.04, 0.04, 0.6), _at(0, 5.8, -0.25, Basis(Vector3.RIGHT, 0.75)), METAL)
			kit.add_frustum(Vector2(0.4, 0.7), Vector2(0.26, 0.5), 5.98, 6.2, METAL.lightened(0.1), 0.0, -1.8)
			kit.add_box(Vector3(0.42, 0.04, 0.72), _at(0, 5.97, -1.8), DARK)
			glow.add_box(Vector3(0.32, 0.06, 0.58), _at(0, 5.93, -1.8), LAMP)
		&"banc":
			# Lattes de bois sur pieds en fonte, dossier à trois lattes, accoudoirs.
			for k in 3:
				kit.add_box(Vector3(1.8, 0.05, 0.13), _at(0, 0.42, -0.15 + k * 0.15), WOOD)
			for k in 3:
				kit.add_box(Vector3(1.8, 0.1, 0.04), _at(0, 0.58 + k * 0.13, 0.24 + k * 0.025, Basis(Vector3.RIGHT, -0.2)),
						WOOD if k != 1 else WOOD.darkened(0.12))
			for x: float in [-0.75, 0.0, 0.75]:
				var w := 0.06 if x != 0.0 else 0.04
				kit.add_box(Vector3(w, 0.06, 0.46), _at(x, 0.37, 0.0), DARK)
				kit.add_box(Vector3(w, 0.37, 0.05), _at(x, 0.19, -0.18, Basis(Vector3.RIGHT, 0.12)), DARK)
				kit.add_box(Vector3(w, 0.37, 0.05), _at(x, 0.19, 0.18, Basis(Vector3.RIGHT, -0.12)), DARK)
				kit.add_box(Vector3(w, 0.5, 0.05), _at(x, 0.65, 0.27, Basis(Vector3.RIGHT, -0.2)), DARK)
				if x != 0.0:
					kit.add_box(Vector3(0.07, 0.05, 0.4), _at(x, 0.66, -0.02), DARK)
					kit.add_box(Vector3(0.05, 0.22, 0.05), _at(x, 0.54, -0.18), DARK)
		&"cabine":
			kit.add_box(Vector3(1.0, 0.06, 1.0), _at(0, 0.03, 0), METAL)
			kit.add_box(Vector3(1.0, 0.25, 1.0), _at(0, 0.16, 0), PHONE_BLUE.darkened(0.3))
			for x: float in [-0.47, 0.47]:
				for z: float in [-0.47, 0.47]:
					kit.add_box(Vector3(0.07, 2.3, 0.07), _at(x, 1.15, z), PHONE_BLUE)
			kit.add_box(Vector3(1.04, 0.3, 1.04), _at(0, 2.3, 0), PHONE_BLUE)
			kit.add_box(Vector3(1.1, 0.05, 1.1), _at(0, 2.47, 0), METAL)
			kit.add_box(Vector3(0.8, 0.06, 0.8), _at(0, 2.52, 0), METAL.darkened(0.2))
			# Vitres à petits bois sur les côtés, appareil au fond (côté +Z).
			for x: float in [-0.47, 0.47]:
				kit.add_box(Vector3(0.02, 1.6, 0.88), _at(x, 1.2, 0), GLASS)
				for y: float in [0.75, 1.25, 1.75]:
					kit.add_box(Vector3(0.035, 0.04, 0.88), _at(x, y, 0), PHONE_BLUE)
			kit.add_box(Vector3(0.88, 2.0, 0.03), _at(0, 1.15, 0.47), DARK)
			kit.add_box(Vector3(0.3, 0.46, 0.14), _at(0, 1.4, 0.4), METAL)
			kit.add_box(Vector3(0.2, 0.12, 0.02), _at(0, 1.52, 0.33), Color(0.75, 0.85, 0.6))
			for r in 3:
				for c in 3:
					kit.add_box(Vector3(0.04, 0.03, 0.02), _at(-0.06 + c * 0.06, 1.38 - r * 0.05, 0.33), DARK)
			kit.add_box(Vector3(0.07, 0.24, 0.07), _at(-0.2, 1.45, 0.36), DARK)
			kit.add_box(Vector3(0.015, 0.5, 0.015), _at(-0.2, 1.1, 0.38), DARK)
			# Annuaire sur sa tablette, petite affiche.
			kit.add_box(Vector3(0.5, 0.04, 0.25), _at(0, 1.0, 0.34), METAL)
			kit.add_box(Vector3(0.3, 0.06, 0.2), _at(0.05, 1.05, 0.34), Color(0.95, 0.85, 0.2))
			kit.add_box(Vector3(0.3, 0.4, 0.01), _at(0.28, 1.6, 0.455), Color(0.95, 0.4, 0.5))
			glow.add_box(Vector3(1.06, 0.14, 1.06), _at(0, 2.3, 0), Color(0.85, 0.92, 1.0))
			glow.add_box(Vector3(0.5, 0.03, 0.5), _at(0, 2.14, 0), Color(0.95, 0.97, 1.0))
		&"arret_bus":
			kit.add_box(Vector3(3.4, 0.08, 1.4), _at(0, 2.45, 0.1), METAL)
			kit.add_box(Vector3(3.45, 0.18, 0.05), _at(0, 2.42, -0.6), BUS_YELLOW)
			kit.add_box(Vector3(3.2, 1.7, 0.04), _at(0, 1.35, 0.6), GLASS)
			kit.add_box(Vector3(3.2, 0.05, 0.06), _at(0, 0.5, 0.6), METAL)
			for x: float in [-1.6, 1.6]:
				kit.add_box(Vector3(0.08, 2.45, 0.08), _at(x, 1.22, 0.6), METAL)
				kit.add_box(Vector3(0.08, 2.45, 0.08), _at(x, 1.22, -0.45), METAL)
				kit.add_box(Vector3(0.03, 1.7, 1.0), _at(x, 1.35, 0.1), GLASS)
				kit.add_box(Vector3(0.2, 0.04, 0.2), _at(x, 0.02, 0.6), DARK)
				kit.add_box(Vector3(0.2, 0.04, 0.2), _at(x, 0.02, -0.45), DARK)
			# Banc à lattes et accoudoir central.
			for k in 2:
				kit.add_box(Vector3(2.4, 0.05, 0.18), _at(0, 0.45, 0.24 + k * 0.19), WOOD)
			for x: float in [-1.0, 0.0, 1.0]:
				kit.add_box(Vector3(0.06, 0.45, 0.35), _at(x, 0.22, 0.32), DARK)
			kit.add_box(Vector3(0.05, 0.18, 0.3), _at(0, 0.56, 0.32), DARK)
			# Panneau publicitaire éclairé au bout, plan des lignes de l'autre.
			kit.add_box(Vector3(0.1, 1.75, 1.08), _at(1.68, 1.35, 0.1), METAL.darkened(0.2))
			glow.add_box(Vector3(0.02, 1.5, 0.9), _at(1.74, 1.35, 0.1), Color(1.0, 0.55, 0.7))
			kit.add_box(Vector3(0.02, 0.6, 0.45), _at(-1.63, 1.5, 0.1), Color(0.95, 0.95, 0.9))
			for k in 4:
				kit.add_box(Vector3(0.025, 0.03, 0.35), _at(-1.635, 1.7 - k * 0.12, 0.1), [Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.9), Color(0.2, 0.7, 0.3), Color(0.9, 0.6, 0.1)][k])
			# Poteau de l'arrêt et son panneau « BUS ».
			kit.add_cylinder(0.05, 0.05, 2.8, 6, _at(2.0, 1.4, -0.3), METAL)
			kit.add_box(Vector3(0.5, 0.5, 0.06), _at(2.0, 2.6, -0.3), BUS_YELLOW)
			kit.add_box(Vector3(0.36, 0.14, 0.065), _at(2.0, 2.62, -0.3), DARK)
			kit.add_box(Vector3(0.3, 0.4, 0.04), _at(2.0, 1.9, -0.26), Color(0.95, 0.95, 0.9))
			glow.add_box(Vector3(3.0, 0.04, 0.2), _at(0, 2.4, 0.1), LAMP)
		&"poubelle":
			# Corbeille municipale : pied, cuve à bandes, couvercle à ouverture.
			var green := Color(0.2, 0.45, 0.3)
			kit.add_cylinder(0.08, 0.08, 0.15, 6, _at(0, 0.07, 0), DARK)
			kit.add_cylinder(0.24, 0.27, 0.75, 10, _at(0, 0.52, 0), green, false)
			for y: float in [0.3, 0.75]:
				kit.add_cylinder(0.265 - y * 0.03, 0.265 - y * 0.03, 0.05, 10, _at(0, y, 0), green.darkened(0.35), false)
			kit.add_cylinder(0.29, 0.27, 0.1, 10, _at(0, 0.94, 0), DARK)
			kit.add_box(Vector3(0.3, 0.08, 0.03), _at(0, 0.94, -0.28), Color(0.03, 0.03, 0.03))
			kit.add_cylinder(0.1, 0.12, 0.08, 8, _at(0, 1.03, 0), DARK)
			kit.add_box(Vector3(0.16, 0.12, 0.012), _at(0, 0.6, -0.258), Color(0.92, 0.92, 0.88))
		&"bouche_incendie":
			# Socle, fût, chapeau à écrou, deux sorties à bouchon et chaîne.
			var red := Color(0.85, 0.12, 0.1)
			kit.add_cylinder(0.18, 0.18, 0.06, 8, _at(0, 0.03, 0), red.darkened(0.3))
			kit.add_cylinder(0.12, 0.12, 0.5, 8, _at(0, 0.31, 0), red, false)
			kit.add_cylinder(0.14, 0.14, 0.05, 8, _at(0, 0.56, 0), red.darkened(0.2), false)
			kit.add_cylinder(0.14, 0.08, 0.12, 8, _at(0, 0.64, 0), red)
			kit.add_cylinder(0.035, 0.035, 0.07, 5, _at(0, 0.73, 0), METAL)
			for side: float in [-1.0, 1.0]:
				kit.add_cylinder(0.055, 0.055, 0.12, 6, _at(side * 0.17, 0.38, 0, Basis(Vector3.BACK, PI * 0.5)), red)
				kit.add_cylinder(0.065, 0.065, 0.04, 6, _at(side * 0.24, 0.38, 0, Basis(Vector3.BACK, PI * 0.5)), METAL.darkened(0.2), false)
				kit.add_box(Vector3(0.012, 0.12, 0.012), _at(side * 0.21, 0.31, -0.04), METAL)
			kit.add_cylinder(0.07, 0.07, 0.1, 6, _at(0, 0.38, -0.15, Basis(Vector3.RIGHT, PI * 0.5)), red)
		&"serviette":
			var colors := PackedColorArray(TOWELS[variant % TOWELS.size()])
			for k in 6:
				kit.add_box(Vector3(0.9, 0.02, 0.32), _at(0, 0.01, -0.8 + k * 0.32), colors[k % 2])
			# Franges aux deux bouts, une tong, un livre de poche.
			for z: float in [-0.99, 0.99]:
				kit.add_box(Vector3(0.86, 0.012, 0.06), _at(0, 0.006, z), colors[1].lerp(Color.WHITE, 0.4))
			kit.add_box(Vector3(0.1, 0.025, 0.26), _at(0.55, 0.013, 0.6, Basis(Vector3.UP, 0.4)), colors[0].darkened(0.3))
			kit.add_box(Vector3(0.16, 0.03, 0.22), _at(0.2, 0.035, -0.55, Basis(Vector3.UP, -0.3)), Color(0.95, 0.9, 0.6))
		&"parasol":
			var colors := PackedColorArray(TOWELS[variant % TOWELS.size()])
			kit.add_cylinder(0.03, 0.03, 2.3, 5, _at(0, 1.15, 0), Color(0.9, 0.9, 0.88))
			kit.add_cylinder(0.05, 0.05, 0.1, 6, _at(0, 1.6, 0), Color(0.75, 0.75, 0.73))
			var top := Vector3(0, 2.35, 0)
			for k in 8:
				var a0 := TAU * k / 8.0
				var a1 := TAU * (k + 1) / 8.0
				var p0 := Vector3(cos(a0) * 1.2, 1.95, sin(a0) * 1.2)
				var p1 := Vector3(cos(a1) * 1.2, 1.95, sin(a1) * 1.2)
				var c := colors[k % 2]
				# Les deux faces : on le voit aussi par en dessous.
				kit.add_triangle(top, p1, p0, c)
				kit.add_triangle(top, p0, p1, c.darkened(0.25))
				# Lambrequin festonné et baleine sous la toile.
				var m := (p0 + p1) * 0.5
				var lo := Vector3(m.x * 1.0, 1.83, m.z * 1.0)
				kit.add_triangle(p0, p1, lo, c)
				kit.add_triangle(p0, lo, p1, c.darkened(0.25))
				var rib := Vector3(cos(a0) * 0.6, 1.62, sin(a0) * 0.6)
				var d := p0 - Vector3(0, 1.6, 0)
				kit.add_box(Vector3(0.015, 0.015, Vector3(d.x, 0.0, d.z).length() * 0.5), Transform3D(
						Basis(Vector3.UP, atan2(d.x, d.z)) * Basis(Vector3.RIGHT, -atan2(0.35, 1.2)), rib + Vector3(0, 0.08, 0)), Color(0.85, 0.85, 0.83))
			kit.add_cylinder(0.05, 0.02, 0.12, 6, _at(0, 2.41, 0), Color(0.9, 0.9, 0.88))
		&"sacs":
			# Sacs poubelle noirs et verts, un carton éventré.
			var bags := [[Vector3(-0.35, 0.28, 0.05), 0.55, Color(0.08, 0.08, 0.09)],
					[Vector3(0.25, 0.25, -0.1), 0.5, Color(0.1, 0.16, 0.1)],
					[Vector3(-0.05, 0.22, 0.38), 0.45, Color(0.07, 0.07, 0.08)],
					[Vector3(-0.1, 0.62, 0.1), 0.4, Color(0.11, 0.11, 0.12)]]
			for bag: Array in bags:
				var c: Vector3 = bag[0]
				var r: float = bag[1]
				kit.add_frustum(Vector2(r, r * 0.9), Vector2(r * 0.55, r * 0.5), c.y - r * 0.5, c.y + r * 0.45, bag[2], c.x, c.z)
				kit.add_box(Vector3(0.08, 0.1, 0.08), _at(c.x, c.y + r * 0.5, c.z), bag[2])
			kit.add_box(Vector3(0.55, 0.38, 0.42), _at(0.55, 0.19, 0.35, Basis(Vector3.UP, 0.4)), Color(0.62, 0.48, 0.3))
		&"pneus":
			for k in 3:
				var off := Vector3(0.04 * (k % 2), 0.12 + k * 0.23, -0.03 * k)
				kit.add_cylinder(0.33, 0.33, 0.22, 10, _at(off.x, off.y, off.z), Color(0.07, 0.07, 0.07), true, Color(0.2, 0.2, 0.2))
		&"carcasse":
			# Épave brûlée posée sur ses jantes : caisse rouillée, habitacle noirci,
			# montants sans vitres, capot entrouvert, pare-chocs pendant.
			var rust := Color(0.42, 0.24, 0.13)
			var char_c := Color(0.11, 0.1, 0.09)
			kit.add_box(Vector3(1.8, 0.55, 4.3), _at(0, 0.5, 0), rust)
			kit.add_box(Vector3(1.7, 0.08, 1.3), _at(0, 0.86, -1.5, Basis(Vector3.RIGHT, 0.12)), rust.darkened(0.3))
			kit.add_box(Vector3(1.6, 0.1, 2.0), _at(0, 0.8, 0.3), char_c)
			kit.add_box(Vector3(1.5, 0.06, 1.3), _at(0, 1.25, 0.35), rust.darkened(0.45))
			for x: float in [-0.75, 0.75]:
				for z: float in [-0.55, 0.2, 1.1]:
					var lean := 0.25 if z < 0.0 else (-0.25 if z > 1.0 else 0.0)
					kit.add_box(Vector3(0.06, 0.48, 0.07), _at(x, 1.02, z, Basis(Vector3.RIGHT, lean)), rust.darkened(0.4))
			kit.add_box(Vector3(1.75, 0.15, 0.8), _at(0, 0.85, 1.7), rust.darkened(0.15))
			# Sièges calcinés (ressorts) et volant.
			for x: float in [-0.4, 0.4]:
				kit.add_box(Vector3(0.5, 0.06, 0.5), _at(x, 0.9, 0.1), Color(0.2, 0.18, 0.16))
				kit.add_box(Vector3(0.5, 0.5, 0.06), _at(x, 1.1, 0.4, Basis(Vector3.RIGHT, -0.2)), Color(0.2, 0.18, 0.16))
			kit.add_cylinder(0.18, 0.18, 0.03, 8, _at(-0.4, 1.1, -0.35, Basis(Vector3.RIGHT, 1.1)), DARK)
			# Pare-chocs : l'avant tombe d'un côté.
			kit.add_box(Vector3(1.9, 0.12, 0.1), _at(0.05, 0.3, -2.17, Basis(Vector3.BACK, 0.12)), METAL.darkened(0.2))
			kit.add_box(Vector3(1.9, 0.12, 0.1), _at(0, 0.38, 2.17), METAL.darkened(0.3))
			for x: float in [-0.92, 0.92]:
				for z: float in [-1.35, 1.35]:
					kit.add_cylinder(0.24, 0.24, 0.14, 8, _at(x, 0.24, z, Basis(Vector3.BACK, PI * 0.5)), METAL.darkened(0.4))
					kit.add_cylinder(0.1, 0.1, 0.15, 6, _at(x, 0.24, z, Basis(Vector3.BACK, PI * 0.5)), rust.darkened(0.2))
			# Taches de rouille et de suie, traces de portières.
			kit.add_box(Vector3(1.82, 0.2, 0.9), _at(0, 0.45, 0.6), rust.lightened(0.15))
			for z: float in [-0.6, 0.45]:
				kit.add_box(Vector3(1.81, 0.45, 0.02), _at(0, 0.5, z), char_c)
			kit.add_box(Vector3(1.0, 0.02, 1.2), _at(0.1, 0.785, -1.4), char_c)
	var result := kit.commit(MeshKit.vertex_color_material(0.75))
	if not glow.is_empty():
		result = glow.commit(MeshKit.vertex_color_material(0.4, true), result)
	if not dead and not lamps.is_empty():
		result = lamps.commit(TrafficSignals.lamp_material(), result)
	return result


## Tête de feu tricolore jaune, lampes vers -X (rouge en haut), centrée sur `at`.
static func _signal_head(kit: MeshKit, lamps: MeshKit, at: Vector3, scale: float, dead := false) -> void:
	var h := 0.95 * scale
	var step := 0.3 * scale
	kit.add_box(Vector3(0.28, h, 0.36) * Vector3(1, 1, scale), _at(at.x, at.y, at.z), SIGNAL_YELLOW)
	kit.add_box(Vector3(0.03, h + 0.22, 0.6 * scale), _at(at.x + 0.12, at.y, at.z), DARK)
	var lamp_colors := [LAMP_RED, LAMP_AMBER, LAMP_GREEN]
	for k in 3:
		var y := at.y + step * (1 - k)
		var side := Basis(Vector3.BACK, PI * 0.5)
		var lamp: Color = lamp_colors[k]
		lamps.add_cylinder(0.11 * scale, 0.11 * scale, 0.04, 8, _at(at.x - 0.15, y, at.z, side), lamp.darkened(0.85) if dead else lamp)
		# Visière au-dessus de chaque lampe.
		kit.add_box(Vector3(0.2, 0.025, 0.28 * scale), _at(at.x - 0.24, y + 0.12 * scale, at.z), DARK)


static func _at(x: float, y: float, z: float, basis := Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, Vector3(x, y, z))
