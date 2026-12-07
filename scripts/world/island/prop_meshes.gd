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


## Combien de coloris pour ce type.
static func variants(kind: StringName) -> int:
	return TOWELS.size() if kind == &"serviette" or kind == &"parasol" else 1


## Forme de collision (ou null : on passe à travers) et son centre local.
static func collision(kind: StringName) -> Array:
	match kind:
		&"lampadaire":
			var c := CylinderShape3D.new()
			c.radius = 0.12
			c.height = 6.0
			return [c, Vector3(0, 3.0, 0)]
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


static func _build(kind: StringName, variant: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var glow := MeshKit.new()
	match kind:
		&"lampadaire":
			kit.add_cylinder(0.11, 0.08, 6.0, 6, _at(0, 3.0, 0), METAL)
			kit.add_cylinder(0.16, 0.16, 0.4, 6, _at(0, 0.2, 0), DARK)
			kit.add_box(Vector3(0.08, 0.08, 1.7), _at(0, 5.95, -0.8), METAL)
			kit.add_box(Vector3(0.36, 0.14, 0.62), _at(0, 5.9, -1.75), METAL)
			glow.add_box(Vector3(0.28, 0.04, 0.5), _at(0, 5.82, -1.75), LAMP)
		&"banc":
			for k in 3:
				kit.add_box(Vector3(1.8, 0.05, 0.13), _at(0, 0.42, -0.15 + k * 0.15), WOOD)
			kit.add_box(Vector3(1.8, 0.12, 0.05), _at(0, 0.62, 0.24, Basis(Vector3.RIGHT, -0.2)), WOOD)
			kit.add_box(Vector3(1.8, 0.12, 0.05), _at(0, 0.8, 0.27, Basis(Vector3.RIGHT, -0.2)), WOOD)
			for x: float in [-0.75, 0.75]:
				kit.add_box(Vector3(0.06, 0.42, 0.45), _at(x, 0.21, 0.0), DARK)
				kit.add_box(Vector3(0.06, 0.45, 0.06), _at(x, 0.65, 0.25), DARK)
		&"cabine":
			kit.add_box(Vector3(1.0, 0.06, 1.0), _at(0, 0.03, 0), METAL)
			for x: float in [-0.47, 0.47]:
				for z: float in [-0.47, 0.47]:
					kit.add_box(Vector3(0.06, 2.3, 0.06), _at(x, 1.15, z), PHONE_BLUE)
			kit.add_box(Vector3(1.04, 0.3, 1.04), _at(0, 2.3, 0), PHONE_BLUE)
			kit.add_box(Vector3(0.9, 0.05, 0.9), _at(0, 2.47, 0), METAL)
			# Vitres sur les côtés, panneau et appareil au fond (côté +Z).
			for x: float in [-0.47, 0.47]:
				kit.add_box(Vector3(0.02, 1.6, 0.88), _at(x, 1.2, 0), GLASS)
			kit.add_box(Vector3(0.88, 2.0, 0.03), _at(0, 1.15, 0.47), DARK)
			kit.add_box(Vector3(0.22, 0.34, 0.12), _at(0, 1.4, 0.4), METAL)
			kit.add_box(Vector3(0.06, 0.2, 0.06), _at(-0.14, 1.45, 0.36), DARK)
			glow.add_box(Vector3(1.06, 0.14, 1.06), _at(0, 2.3, 0), Color(0.85, 0.92, 1.0))
		&"arret_bus":
			kit.add_box(Vector3(3.4, 0.08, 1.4), _at(0, 2.45, 0.1), METAL)
			kit.add_box(Vector3(3.2, 1.7, 0.04), _at(0, 1.35, 0.6), GLASS)
			for x: float in [-1.6, 1.6]:
				kit.add_box(Vector3(0.08, 2.45, 0.08), _at(x, 1.22, 0.6), METAL)
				kit.add_box(Vector3(0.08, 2.45, 0.08), _at(x, 1.22, -0.45), METAL)
				kit.add_box(Vector3(0.03, 1.7, 1.0), _at(x, 1.35, 0.1), GLASS)
			kit.add_box(Vector3(2.4, 0.06, 0.4), _at(0, 0.45, 0.32), WOOD)
			for x: float in [-1.0, 1.0]:
				kit.add_box(Vector3(0.06, 0.45, 0.35), _at(x, 0.22, 0.32), DARK)
			kit.add_cylinder(0.05, 0.05, 2.8, 6, _at(2.0, 1.4, -0.3), METAL)
			kit.add_box(Vector3(0.5, 0.5, 0.06), _at(2.0, 2.6, -0.3), BUS_YELLOW)
			glow.add_box(Vector3(3.0, 0.04, 0.2), _at(0, 2.4, 0.1), LAMP)
		&"poubelle":
			kit.add_cylinder(0.24, 0.27, 0.85, 8, _at(0, 0.43, 0), Color(0.2, 0.45, 0.3))
			kit.add_cylinder(0.29, 0.29, 0.06, 8, _at(0, 0.88, 0), DARK)
		&"bouche_incendie":
			var red := Color(0.85, 0.12, 0.1)
			kit.add_cylinder(0.12, 0.12, 0.55, 8, _at(0, 0.28, 0), red)
			kit.add_cylinder(0.15, 0.1, 0.1, 8, _at(0, 0.6, 0), red)
			kit.add_box(Vector3(0.4, 0.09, 0.09), _at(0, 0.38, 0), red)
		&"serviette":
			var colors := PackedColorArray(TOWELS[variant % TOWELS.size()])
			for k in 6:
				kit.add_box(Vector3(0.9, 0.02, 0.32), _at(0, 0.01, -0.8 + k * 0.32), colors[k % 2])
		&"parasol":
			var colors := PackedColorArray(TOWELS[variant % TOWELS.size()])
			kit.add_cylinder(0.03, 0.03, 2.3, 5, _at(0, 1.15, 0), Color(0.9, 0.9, 0.88))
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
			# Épave brûlée posée sur ses jantes : caisse rouillée, habitacle noirci.
			var rust := Color(0.42, 0.24, 0.13)
			var char_c := Color(0.11, 0.1, 0.09)
			kit.add_box(Vector3(1.8, 0.55, 4.3), _at(0, 0.5, 0), rust)
			kit.add_box(Vector3(1.7, 0.12, 1.3), _at(0, 0.83, -1.45), rust.darkened(0.3))
			kit.add_frustum(Vector2(1.62, 1.9), Vector2(1.3, 1.4), 0.77, 1.22, char_c, 0.0, 0.3)
			kit.add_box(Vector3(1.75, 0.15, 0.8), _at(0, 0.85, 1.7), rust.darkened(0.15))
			for x: float in [-0.92, 0.92]:
				for z: float in [-1.35, 1.35]:
					kit.add_cylinder(0.24, 0.24, 0.14, 8, _at(x, 0.24, z, Basis(Vector3.BACK, PI * 0.5)), METAL.darkened(0.4))
			# Taches de rouille et de suie.
			kit.add_box(Vector3(1.82, 0.2, 0.9), _at(0, 0.45, 0.6), rust.lightened(0.15))
			kit.add_box(Vector3(1.0, 0.02, 1.2), _at(0.1, 0.785, -1.4), char_c)
	var result := kit.commit(MeshKit.vertex_color_material(0.75))
	if not glow.is_empty():
		result = glow.commit(MeshKit.vertex_color_material(0.4, true), result)
	return result


static func _at(x: float, y: float, z: float, basis := Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, Vector3(x, y, z))
