class_name PropMeshes
extends RefCounted
## Maillages low-poly du mobilier urbain et de la plage (un par type, mis en
## cache). Origine au sol, devant (côté rue) vers -Z.

## Matière d'un sommet, dans l'alpha de sa couleur (`shaders/prop.gdshader`) :
## 1 peinture ou plastique, puis bois, métal, pierre, feuillage, lisse (vitre, tissu).
const TAG_WOOD := 0.9
const TAG_METAL := 0.8
const TAG_STONE := 0.7
const TAG_LEAF := 0.6
const TAG_SMOOTH := 0.5
const SHADER := preload("res://shaders/prop.gdshader")

const METAL := Color(0.42, 0.44, 0.47, TAG_METAL)
const DARK := Color(0.12, 0.12, 0.14, TAG_METAL)
const WOOD := Color(0.55, 0.36, 0.2, TAG_WOOD)
const GLASS := Color(0.42, 0.58, 0.68, TAG_SMOOTH)
const LAMP := Color(1.0, 0.86, 0.6)
const PHONE_BLUE := Color(0.15, 0.3, 0.72)
const BUS_YELLOW := Color(1.0, 0.8, 0.12)
const SIGNAL_YELLOW := Color(0.92, 0.72, 0.1)
const POLE_WOOD := Color(0.33, 0.24, 0.16, TAG_WOOD)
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
static var _laundry: ShaderMaterial
static var _material: ShaderMaterial
const LAUNDRY_SHADER := preload("res://shaders/laundry.gdshader")
## Ruelles (jalon « Monde ») : benne à ordures (largeur, hauteur, profondeur),
## rampe de planches (largeur, hauteur de la lèvre, longueur), couleurs des bennes.
const BIN_SIZE := Vector3(1.9, 1.2, 1.1)
const RAMP_SIZE := Vector3(2.2, 1.1, 4.0)
const BIN_COLORS := [Color(0.16, 0.38, 0.22), Color(0.18, 0.3, 0.52), Color(0.55, 0.42, 0.12)]
## Chantiers (jalon « Monde ») : largeur d'une barrière, couleurs.
const BARRIER_WIDTH := 2.4
const WORKS_ORANGE := Color(0.98, 0.42, 0.06)
const WORKS_RED := Color(0.85, 0.1, 0.08)
const WORKS_WHITE := Color(0.95, 0.94, 0.9)


## Matériau commun du mobilier : matières et usure.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


## Modèle ou coloris du `i`-ème objet de l'île : au hasard, sauf les objets
## dont le modèle dépend du quartier (un seul par quartier : pas d'appel de
## dessin en plus).
static func variant_for(prop: IslandMap.Prop, i: int, zone: ZoneData) -> int:
	match prop.kind:
		&"lampadaire":
			return 2 if zone and zone.id == &"centre" else StreetMeshes.district_variant(zone.id if zone else &"")
		&"banc", &"poubelle":
			return 2 if zone and zone.id in [&"ghetto", &"port"] else StreetMeshes.district_variant(zone.id if zone else &"")
	return (i * 7919) % variants(prop.kind)


## Son modèle dépend-il du quartier ?
static func by_district(kind: StringName) -> bool:
	return kind == &"lampadaire" or kind == &"banc" or kind == &"poubelle"


## Maillage d'un type d'objet (`variant` : coloris des serviettes et parasols).
static func mesh(kind: StringName, variant := 0) -> ArrayMesh:
	var key := "%s/%d" % [kind, variant]
	if not _cache.has(key):
		_cache[key] = _build(kind, variant)
	return _cache[key]


## Le même objet cassé (lampes éteintes, sans matériau à part) : feu plié.
static func dead_mesh(kind: StringName, variant := 0) -> ArrayMesh:
	var key := "%s/%d/mort" % [kind, variant]
	if not _cache.has(key):
		_cache[key] = _build(kind, variant, true)
	return _cache[key]


## Combien de coloris pour ce type.
static func variants(kind: StringName) -> int:
	if kind == &"serviette" or kind == &"parasol":
		return TOWELS.size()
	if kind == &"terrasse" or kind == &"cales" or kind == &"linge" or kind == &"benne":
		return 3
	if kind == &"lampadaire" or kind == &"banc" or kind == &"poubelle":
		return 3
	if StreetMeshes.has(kind):
		return StreetMeshes.VARIANTS.get(kind, 1)
	# Un poteau sur trois porte un transformateur.
	return 3 if kind == &"poteau" else 1


## Forme de collision (ou null : on passe à travers) et son centre local.
static func collision(kind: StringName) -> Array:
	if StreetMeshes.has(kind):
		var size: Vector3 = StreetMeshes.SOLID[kind]
		var box := BoxShape3D.new()
		box.size = size
		return [box, Vector3(0, size.y * 0.5, 0)]
	match kind:
		&"poubelle":
			var c := CylinderShape3D.new()
			c.radius = 0.28
			c.height = 1.0
			return [c, Vector3(0, 0.5, 0)]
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
		&"cales":
			var b := BoxShape3D.new()
			b.size = Vector3(1.8, 1.45, 4.3)
			return [b, Vector3(0, 0.72, 0)]
		&"etal":
			var b := BoxShape3D.new()
			b.size = Vector3(1.9, 1.0, 0.95)
			return [b, Vector3(0, 0.5, 0)]
		&"kiosque":
			var b := BoxShape3D.new()
			b.size = Vector3(1.4, 2.3, 1.2)
			return [b, Vector3(0, 1.15, 0)]
		&"dominos":
			var c := CylinderShape3D.new()
			c.radius = 0.42
			c.height = 0.75
			return [c, Vector3(0, 0.375, 0)]
		&"perron":
			var b := BoxShape3D.new()
			b.size = Vector3(2.2, 0.45, StreetLife.STOOP_DEPTH)
			return [b, Vector3(0, 0.225, 0)]
		&"benne":
			var b := BoxShape3D.new()
			b.size = Vector3(BIN_SIZE.x, BIN_SIZE.y + 0.15, BIN_SIZE.z)
			return [b, Vector3(0, (BIN_SIZE.y + 0.15) * 0.5, 0)]
		&"palettes":
			var b := BoxShape3D.new()
			b.size = Vector3(1.7, 1.3, 1.05)
			return [b, Vector3(0, 0.65, 0)]
		&"barriere":
			var b := BoxShape3D.new()
			b.size = Vector3(BARRIER_WIDTH, 1.05, 0.5)
			return [b, Vector3(0, 0.525, 0)]
		&"panneau_travaux":
			var b := BoxShape3D.new()
			b.size = Vector3(0.9, 1.9, 0.4)
			return [b, Vector3(0, 0.95, 0)]
		&"rampe":
			# Coin de planches : bas côté rue (-Z), haut au fond (+Z).
			var c := ConvexPolygonShape3D.new()
			var hw := RAMP_SIZE.x * 0.5
			var hl := RAMP_SIZE.z * 0.5
			c.points = PackedVector3Array([
				Vector3(-hw, 0.0, -hl), Vector3(hw, 0.0, -hl), Vector3(-hw, 0.0, hl), Vector3(hw, 0.0, hl),
				Vector3(-hw, RAMP_SIZE.y, hl), Vector3(hw, RAMP_SIZE.y, hl)])
			return [c, Vector3.ZERO]
	return []


static func _build(kind: StringName, variant: int, dead := false) -> ArrayMesh:
	var kit := MeshKit.new()
	var glow := MeshKit.new()
	# Lampes éteintes : avec le reste, assombries.
	var lamps := MeshKit.new() if not dead else kit
	var cloth := MeshKit.new()
	if StreetMeshes.has(kind):
		StreetMeshes.build(kind, variant, kit, glow)
	elif variant > 0 and kind == &"lampadaire":
		StreetMeshes.lamppost(kit, glow, variant)
	elif variant > 0 and kind == &"banc":
		StreetMeshes.bench(kit, variant)
	elif variant > 0 and kind == &"poubelle":
		StreetMeshes.bin(kit, variant)
	else:
		_build_kind(kind, variant, dead, kit, glow, lamps, cloth)
	var result := kit.commit(material())
	if not cloth.is_empty():
		result = cloth.commit(laundry_material(), result)
	if not glow.is_empty():
		result = glow.commit(MeshKit.vertex_color_material(0.4, true), result)
	if not dead and not lamps.is_empty():
		result = lamps.commit(TrafficSignals.lamp_material(), result)
	return result


static func _build_kind(kind: StringName, variant: int, dead: bool, kit: MeshKit, glow: MeshKit, lamps: MeshKit, cloth: MeshKit) -> void:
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
		&"etal", &"kiosque", &"terrasse", &"bistrot", &"cartons", &"linge", &"herbes", &"cales", &"caisses_poisson", &"filets", &"dominos", &"perron", &"boombox":
			_build_clutter(kind, variant, kit, cloth)
		&"benne", &"palettes", &"rampe":
			_build_alley(kind, variant, kit)
		&"cone", &"barriere", &"panneau_travaux":
			_build_works(kind, kit, glow)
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


## Linge qui sèche (refonte « Rétro ») : balancé au vent par son shader.
static func laundry_material() -> ShaderMaterial:
	if _laundry == null:
		_laundry = ShaderMaterial.new()
		_laundry.shader = LAUNDRY_SHADER
	return _laundry


## Décor des rues (`StreetClutter`) : -Z vers la rue, +Z contre le mur.
static func _build_clutter(kind: StringName, variant: int, kit: MeshKit, cloth: MeshKit) -> void:
	match kind:
		&"etal":
			# Tréteaux, plateau incliné vers la rue, trois cagettes de fruits,
			# ardoise des prix, cagettes vides dessous.
			for x: float in [-0.85, 0.85]:
				for z: float in [-0.38, 0.38]:
					kit.add_box(Vector3(0.06, 0.8, 0.06), _at(x, 0.4, z), WOOD.darkened(0.3))
			kit.add_box(Vector3(1.85, 0.05, 0.95), _at(0, 0.82, 0, Basis(Vector3.RIGHT, -0.18)), WOOD)
			var fruits: Array[Color] = [Color(1.0, 0.55, 0.08), Color(0.85, 0.08, 0.1), Color(1.0, 0.88, 0.2)]
			for i in 3:
				var x := -0.6 + 0.6 * i
				var crate := _at(x, 0.93, 0.0, Basis(Vector3.RIGHT, -0.18))
				kit.add_box(Vector3(0.55, 0.16, 0.8), crate, Color(0.78, 0.62, 0.38))
				for fx in 4:
					for fz in 5:
						var f := crate * Vector3(-0.19 + fx * 0.125, 0.1, -0.3 + fz * 0.15)
						kit.add_box(Vector3(0.1, 0.09, 0.1), _at(f.x, f.y, f.z, Basis(Vector3.UP, 0.4 * (fx + fz))),
								fruits[i].darkened(0.12 * ((fx + fz) % 2)))
			kit.add_box(Vector3(0.36, 0.26, 0.03), _at(0.55, 1.22, -0.5, Basis(Vector3.RIGHT, 0.25)), Color(0.08, 0.1, 0.08))
			kit.add_box(Vector3(0.28, 0.02, 0.035), _at(0.55, 1.26, -0.5, Basis(Vector3.RIGHT, 0.25)), Color(0.9, 0.9, 0.85))
			kit.add_box(Vector3(0.55, 0.3, 0.4), _at(-0.4, 0.15, 0.1), Color(0.72, 0.56, 0.34))
			kit.add_box(Vector3(0.55, 0.3, 0.4), _at(0.35, 0.15, 0.15, Basis(Vector3.UP, 0.3)), Color(0.66, 0.5, 0.3))
		&"kiosque":
			# Kiosque vert : caisse, toit débordant, présentoir de revues sur le
			# devant, journaux pincés sur les côtés, bandeau rouge.
			var green := Color(0.12, 0.38, 0.24)
			kit.add_box(Vector3(1.3, 1.9, 1.1), _at(0, 0.95, 0.05), green)
			kit.add_box(Vector3(1.55, 0.1, 1.4), _at(0, 2.0, 0.0), green.darkened(0.35))
			kit.add_box(Vector3(1.4, 0.28, 0.06), _at(0, 1.78, -0.53), Color(0.85, 0.12, 0.12))
			kit.add_box(Vector3(1.0, 0.04, 0.05), _at(0, 1.78, -0.565), Color(0.95, 0.92, 0.8))
			kit.add_box(Vector3(1.1, 0.6, 0.05), _at(0, 1.25, -0.53), Color(0.06, 0.06, 0.07))
			kit.add_box(Vector3(1.3, 0.06, 0.4), _at(0, 0.85, -0.68), green.darkened(0.2))
			var covers: Array[Color] = [Color(1.0, 0.3, 0.6), Color(0.2, 0.7, 1.0), Color(1.0, 0.85, 0.2),
					Color(0.95, 0.95, 0.9), Color(0.4, 0.9, 0.4)]
			for i in 6:
				kit.add_box(Vector3(0.18, 0.24, 0.015), _at(-0.5 + i * 0.2, 1.0, -0.8, Basis(Vector3.RIGHT, 0.35)),
						covers[i % covers.size()])
			for side: float in [-1.0, 1.0]:
				for k in 3:
					kit.add_box(Vector3(0.015, 0.32, 0.24), _at(side * 0.66, 1.45 - k * 0.38, -0.2 + 0.1 * k),
							Color(0.92, 0.9, 0.82) if k != 1 else covers[(k + 2) % covers.size()])
		&"terrasse", &"bistrot":
			# Table ronde, chaises en plastique, cendrier ; sous parasol délavé
			# (terrasse) ou à l'abri de l'auvent (bistrot).
			var metal := METAL.lightened(0.2)
			kit.add_cylinder(0.25, 0.25, 0.03, 8, _at(0, 0.015, 0), metal.darkened(0.3))
			kit.add_cylinder(0.035, 0.035, 0.72, 5, _at(0, 0.37, 0), metal)
			kit.add_cylinder(0.38, 0.38, 0.03, 10, _at(0, 0.74, 0), Color(0.93, 0.93, 0.9))
			kit.add_cylinder(0.05, 0.06, 0.03, 6, _at(0.1, 0.77, 0.08), Color(0.3, 0.3, 0.32))
			kit.add_box(Vector3(0.07, 0.12, 0.07), _at(-0.12, 0.81, -0.05), Color(0.85, 0.5, 0.15))
			var chair := Color(0.92, 0.9, 0.84) if kind == &"terrasse" else Color(0.25, 0.25, 0.28)
			for a: float in ([0.0, PI] if kind == &"bistrot" else [0.3, PI - 0.2, PI * 1.5]):
				var d := Vector3(sin(a), 0, cos(a))
				var b := Basis(Vector3.UP, a)
				var c := d * 0.62
				kit.add_box(Vector3(0.42, 0.05, 0.42), _at(c.x, 0.45, c.z, b), chair)
				kit.add_box(Vector3(0.42, 0.42, 0.05), _at(c.x + d.x * 0.2, 0.68, c.z + d.z * 0.2, b * Basis(Vector3.RIGHT, -0.12)), chair)
				for lx: float in [-0.17, 0.17]:
					for lz: float in [-0.17, 0.17]:
						var leg := c + b * Vector3(lx, 0, lz)
						kit.add_box(Vector3(0.04, 0.44, 0.04), _at(leg.x, 0.22, leg.z), chair.darkened(0.15))
			if kind == &"terrasse":
				# Toile passée au soleil (les couleurs des serviettes, en pâle).
				var colors := PackedColorArray(TOWELS[variant % TOWELS.size()])
				kit.add_cylinder(0.025, 0.025, 2.2, 5, _at(0, 1.1, 0), Color(0.85, 0.85, 0.82))
				var top := Vector3(0, 2.3, 0)
				for k in 8:
					var a0 := TAU * k / 8.0
					var a1 := TAU * (k + 1) / 8.0
					var p0 := Vector3(cos(a0) * 1.1, 1.95, sin(a0) * 1.1)
					var p1 := Vector3(cos(a1) * 1.1, 1.95, sin(a1) * 1.1)
					var c := colors[k % 2].lerp(Color(0.92, 0.88, 0.8), 0.45)
					kit.add_triangle(top, p1, p0, c)
					kit.add_triangle(top, p0, p1, c.darkened(0.25))
					var lo := Vector3((p0.x + p1.x) * 0.5, 1.84, (p0.z + p1.z) * 0.5)
					kit.add_triangle(p0, p1, lo, c)
					kit.add_triangle(p0, lo, p1, c.darkened(0.25))
		&"cartons":
			# Cartons empilés, un aplati, un sac poubelle crevé.
			var card := Color(0.62, 0.48, 0.3)
			kit.add_box(Vector3(0.6, 0.45, 0.5), _at(-0.2, 0.225, 0.05, Basis(Vector3.UP, 0.15)), card)
			kit.add_box(Vector3(0.45, 0.35, 0.4), _at(-0.15, 0.62, 0.08, Basis(Vector3.UP, -0.25)), card.darkened(0.12))
			kit.add_box(Vector3(0.62, 0.04, 0.02), _at(-0.2, 0.45, -0.2, Basis(Vector3.UP, 0.15)), Color(0.78, 0.7, 0.5))
			kit.add_box(Vector3(0.9, 0.03, 0.7), _at(0.45, 0.015, -0.05, Basis(Vector3.UP, 0.6)), card.lightened(0.08))
			kit.add_frustum(Vector2(0.42, 0.38), Vector2(0.22, 0.2), 0.0, 0.5, Color(0.07, 0.07, 0.08), 0.45, 0.2)
			kit.add_box(Vector3(0.07, 0.09, 0.07), _at(0.45, 0.53, 0.2), Color(0.07, 0.07, 0.08))
			kit.add_box(Vector3(0.12, 0.02, 0.08), _at(0.7, 0.01, -0.25, Basis(Vector3.UP, 1.1)), Color(0.85, 0.82, 0.7))
		&"herbes":
			# Touffe de brins (deux faces chacun), vert sale et paille.
			var greens: Array[Color] = [Color(0.32, 0.45, 0.14), Color(0.45, 0.48, 0.18), Color(0.62, 0.56, 0.28)]
			for k in 7:
				var a := TAU * k / 7.0 + 0.4 * (k % 2)
				var r := 0.05 + 0.04 * (k % 3)
				var h := 0.22 + 0.07 * ((k * 5) % 4)
				var base := Vector3(cos(a) * r, 0.0, sin(a) * r)
				var side := Vector3(-sin(a), 0, cos(a)) * 0.035
				var tip := base * 2.2 + Vector3(0, h, 0)
				var c := greens[k % greens.size()]
				kit.add_triangle(base - side, tip, base + side, c)
				kit.add_triangle(base - side, base + side, tip, c.darkened(0.2))
		&"cales":
			# Voiture sur parpaings, sans roues (volées), capot levé, portière
			# d'une autre couleur.
			var paints: Array[Color] = [Color(0.45, 0.5, 0.55), Color(0.55, 0.32, 0.22), Color(0.3, 0.42, 0.3)]
			var paint := paints[variant % paints.size()]
			var block := Color(0.55, 0.54, 0.5)
			for x: float in [-0.7, 0.7]:
				for z: float in [-1.35, 1.35]:
					kit.add_box(Vector3(0.4, 0.42, 0.2), _at(x, 0.21, z), block)
					kit.add_box(Vector3(0.4, 0.2, 0.2), _at(x, 0.52, z, Basis(Vector3.UP, PI * 0.5)), block.darkened(0.1))
					kit.add_cylinder(0.1, 0.1, 0.12, 6, _at(x * 1.25, 0.72, z, Basis(Vector3.BACK, PI * 0.5)), METAL.darkened(0.3))
			kit.add_box(Vector3(1.8, 0.55, 4.3), _at(0, 0.9, 0), paint)
			kit.add_box(Vector3(1.6, 0.5, 2.0), _at(0, 1.42, 0.3), paint.darkened(0.08))
			kit.add_box(Vector3(1.62, 0.36, 1.9), _at(0, 1.4, 0.3), Color(0.14, 0.16, 0.18))
			kit.add_box(Vector3(1.6, 0.06, 1.95), _at(0, 1.69, 0.3), paint.darkened(0.15))
			kit.add_box(Vector3(1.7, 0.06, 1.2), _at(0, 1.55, -1.6, Basis(Vector3.RIGHT, -0.9)), paint.darkened(0.05))
			kit.add_box(Vector3(1.2, 0.3, 0.8), _at(0, 1.22, -1.5), Color(0.15, 0.14, 0.13))
			kit.add_box(Vector3(0.02, 0.5, 1.0), _at(0.905, 0.95, 0.0), paints[(variant + 1) % paints.size()])
			for z: float in [-1.35, 1.35]:
				for x: float in [-0.9, 0.9]:
					kit.add_box(Vector3(0.04, 0.32, 0.75), _at(x, 0.72, z), Color(0.06, 0.06, 0.06))
			kit.add_box(Vector3(1.9, 0.14, 0.1), _at(0, 0.7, 2.17), METAL)
			kit.add_box(Vector3(0.55, 0.12, 0.02), _at(0, 0.9, 2.16), Color(0.95, 0.85, 0.2))
		&"dominos":
			# Table de dominos en contreplaqué sur un touret de câble, quatre
			# tabourets (caisses retournées), dominos en jeu, bouteilles de rhum
			# et de bière, un seau à glaçons.
			var reel := Color(0.5, 0.36, 0.22)
			kit.add_cylinder(0.32, 0.32, 0.06, 10, _at(0, 0.03, 0), reel.darkened(0.2))
			kit.add_cylinder(0.14, 0.14, 0.6, 8, _at(0, 0.36, 0), reel)
			kit.add_box(Vector3(0.86, 0.04, 0.86), _at(0, 0.7, 0), Color(0.72, 0.58, 0.4))
			kit.add_box(Vector3(0.9, 0.02, 0.9), _at(0, 0.68, 0), Color(0.4, 0.3, 0.2))
			for k in 4:
				var a := PI * 0.5 * k
				var dir := Vector3(sin(a), 0, cos(a))
				var stool := dir * 0.78
				kit.add_box(Vector3(0.4, 0.42, 0.32), _at(stool.x, 0.21, stool.z, Basis(Vector3.UP, a + 0.2 * (k % 2))),
						[Color(0.85, 0.2, 0.15), Color(0.2, 0.45, 0.8), Color(0.95, 0.75, 0.15), Color(0.3, 0.6, 0.3)][k])
				# Dominos posés devant chaque joueur, debout (sa main).
				for d in 3:
					var side := Vector3(dir.z, 0, -dir.x) * (-0.1 + d * 0.1)
					var hand := dir * 0.33 + side
					kit.add_box(Vector3(0.05, 0.1, 0.025), _at(hand.x, 0.77, hand.z, Basis(Vector3.UP, a)), Color(0.95, 0.94, 0.88))
			# La chaîne au milieu, couchée.
			for d in 7:
				var turn := 0.0 if d < 4 else PI * 0.5
				var c := Vector3(-0.21 + 0.1 * mini(d, 3), 0.725, 0.0 if d < 4 else -0.08 * (d - 3))
				kit.add_box(Vector3(0.1, 0.012, 0.05), _at(c.x, c.y, c.z, Basis(Vector3.UP, turn)), Color(0.95, 0.94, 0.88))
				kit.add_box(Vector3(0.012, 0.014, 0.012), _at(c.x, c.y + 0.002, c.z), Color(0.1, 0.1, 0.1))
			kit.add_cylinder(0.035, 0.035, 0.24, 6, _at(0.3, 0.84, 0.28), Color(0.45, 0.22, 0.08))
			kit.add_cylinder(0.03, 0.03, 0.18, 6, _at(-0.3, 0.81, 0.3), Color(0.25, 0.45, 0.15))
			kit.add_cylinder(0.11, 0.09, 0.2, 8, _at(1.0, 0.1, 0.55), METAL.lightened(0.15))
			kit.add_box(Vector3(0.14, 0.03, 0.14), _at(1.0, 0.2, 0.55), Color(0.85, 0.92, 0.98))
		&"perron":
			# Perron de béton contre la façade (+Z) : deux marches, une rampe
			# rouillée, un pot de géranium, des mégots.
			var concrete := Color(0.62, 0.6, 0.56)
			kit.add_box(Vector3(2.2, 0.45, StreetLife.STOOP_DEPTH), _at(0, 0.225, 0), concrete)
			kit.add_box(Vector3(2.0, 0.22, 0.32), _at(0, 0.11, -StreetLife.STOOP_DEPTH * 0.5 - 0.16), concrete.darkened(0.08))
			kit.add_box(Vector3(2.22, 0.03, StreetLife.STOOP_DEPTH + 0.02), _at(0, 0.45, 0), concrete.lightened(0.08))
			for x: float in [-1.05, 1.05]:
				kit.add_box(Vector3(0.04, 0.85, 0.04), _at(x, 0.87, -0.15), METAL.darkened(0.3))
			kit.add_box(Vector3(0.04, 0.04, 0.55), _at(1.05, 1.28, 0.05), Color(0.42, 0.24, 0.13))
			kit.add_box(Vector3(0.04, 0.04, 0.55), _at(-1.05, 1.28, 0.05), Color(0.42, 0.24, 0.13))
			kit.add_cylinder(0.12, 0.09, 0.2, 8, _at(-0.85, 0.55, 0.1), Color(0.7, 0.35, 0.2))
			kit.add_box(Vector3(0.2, 0.14, 0.2), _at(-0.85, 0.7, 0.1), Color(0.2, 0.5, 0.2))
			kit.add_box(Vector3(0.08, 0.06, 0.08), _at(-0.85, 0.79, 0.1), Color(0.95, 0.15, 0.2))
			for k in 3:
				kit.add_box(Vector3(0.03, 0.012, 0.012), _at(0.3 + 0.12 * k, 0.465, -0.15 + 0.07 * k, Basis(Vector3.UP, k)),
						Color(0.95, 0.9, 0.75))
		&"boombox":
			# Radiocassette géant (deux haut-parleurs, poignée chromée) posé
			# sur une caisse de lait, -Z vers les danseurs ; un carton plat au
			# sol pour danser dessus.
			kit.add_box(Vector3(0.45, 0.32, 0.35), _at(0, 0.16, 0), Color(0.15, 0.3, 0.7))
			kit.add_box(Vector3(0.7, 0.32, 0.18), _at(0, 0.48, 0), Color(0.08, 0.08, 0.09))
			for x: float in [-0.21, 0.21]:
				kit.add_cylinder(0.11, 0.11, 0.02, 10, _at(x, 0.48, -0.09, Basis(Vector3.RIGHT, PI * 0.5)), METAL.lightened(0.25))
				kit.add_cylinder(0.07, 0.07, 0.03, 8, _at(x, 0.48, -0.1, Basis(Vector3.RIGHT, PI * 0.5)), Color(0.04, 0.04, 0.05))
			kit.add_box(Vector3(0.18, 0.1, 0.02), _at(0, 0.5, -0.095), Color(0.55, 0.6, 0.62))
			kit.add_box(Vector3(0.6, 0.03, 0.02), _at(0, 0.36, -0.095), Color(1.0, 0.3, 0.7))
			kit.add_box(Vector3(0.6, 0.03, 0.03), _at(0, 0.71, 0), METAL.lightened(0.3))
			for x: float in [-0.29, 0.29]:
				kit.add_box(Vector3(0.03, 0.09, 0.03), _at(x, 0.67, 0), METAL.lightened(0.3))
			kit.add_box(Vector3(1.6, 0.01, 1.1), _at(0, 0.005, -1.0, Basis(Vector3.UP, 0.1)), Color(0.66, 0.5, 0.32))
		&"caisses_poisson":
			# Caisses en plastique empilées, glace pilée et poissons argentés.
			var blues: Array[Color] = [Color(0.15, 0.4, 0.8), Color(0.9, 0.92, 0.95), Color(0.2, 0.55, 0.85)]
			var spots := [Vector3(-0.35, 0.0, 0.0), Vector3(0.35, 0.0, 0.05), Vector3(-0.32, 0.3, 0.02)]
			for i in spots.size():
				var p: Vector3 = spots[i]
				kit.add_box(Vector3(0.62, 0.28, 0.42), _at(p.x, p.y + 0.14, p.z, Basis(Vector3.UP, 0.08 * i)), blues[i])
				kit.add_box(Vector3(0.56, 0.02, 0.36), _at(p.x, p.y + 0.27, p.z), Color(0.88, 0.94, 0.98))
				for f in 3:
					kit.add_box(Vector3(0.36, 0.05, 0.08), _at(p.x - 0.02 + 0.03 * f, p.y + 0.3, p.z - 0.11 + f * 0.11,
							Basis(Vector3.UP, 0.3 * (f - 1))), Color(0.7, 0.74, 0.78).darkened(0.1 * f))
			kit.add_box(Vector3(0.3, 0.06, 0.08), _at(0.5, 0.03, -0.4, Basis(Vector3.UP, 0.9)), Color(0.7, 0.74, 0.78))
		&"filets":
			# Tas de filet vert, flotteurs orange, glène de cordage.
			var net := Color(0.16, 0.32, 0.22)
			kit.add_frustum(Vector2(1.1, 0.8), Vector2(0.6, 0.4), 0.0, 0.35, net, 0.0, 0.0)
			kit.add_frustum(Vector2(0.6, 0.45), Vector2(0.3, 0.2), 0.35, 0.55, net.darkened(0.15), 0.1, 0.05)
			for i in 5:
				var a := TAU * i / 5.0
				kit.add_cylinder(0.08, 0.08, 0.12, 6, _at(cos(a) * 0.45, 0.32 + 0.05 * (i % 2), sin(a) * 0.3,
						Basis(Vector3.BACK, PI * 0.5)), Color(1.0, 0.45, 0.08))
			kit.add_cylinder(0.32, 0.32, 0.12, 10, _at(0.75, 0.06, 0.45), Color(0.75, 0.68, 0.5), true, Color(0.5, 0.45, 0.32))
		&"linge":
			# Fil tendu entre deux potences, devant le mur (+Z) ; draps,
			# chemises, slips et chaussettes pendus. Alpha de la couleur =
			# combien le sommet pend sous le fil (le shader le balance).
			var line_z := -0.55
			for x: float in [-StreetClutter.LINE_LENGTH * 0.5, StreetClutter.LINE_LENGTH * 0.5]:
				kit.add_box(Vector3(0.05, 0.05, 0.6), _at(x, 0.0, -0.3), METAL.darkened(0.2))
			kit.add_box(Vector3(StreetClutter.LINE_LENGTH, 0.015, 0.015), _at(0, 0.0, line_z), Color(0.85, 0.85, 0.8))
			var sets := [
				[Color(0.95, 0.95, 0.92), Color(1.0, 0.45, 0.65), Color(0.3, 0.6, 1.0), Color(1.0, 0.85, 0.3)],
				[Color(0.9, 0.25, 0.25), Color(0.95, 0.95, 0.92), Color(0.35, 0.8, 0.5), Color(0.2, 0.25, 0.5)],
				[Color(0.6, 0.35, 0.85), Color(1.0, 0.6, 0.2), Color(0.95, 0.95, 0.92), Color(0.25, 0.75, 0.8)],
			]
			var palette: Array = sets[variant % sets.size()]
			# [largeur, longueur] : drap, chemise, serviette, chaussettes...
			var pieces := [[1.3, 1.5], [0.7, 0.85], [0.8, 1.1], [0.25, 0.4], [0.55, 0.4], [1.0, 1.2]]
			var x := -StreetClutter.LINE_LENGTH * 0.5 + 0.2
			var i := variant
			while true:
				var piece: Array = pieces[i % pieces.size()]
				var w: float = piece[0]
				if x + w > StreetClutter.LINE_LENGTH * 0.5 - 0.15:
					break
				var color: Color = palette[i % palette.size()]
				_hang(cloth, x, x + w, -float(piece[1]), line_z, color)
				kit.add_box(Vector3(0.03, 0.06, 0.03), _at(x + 0.04, 0.0, line_z), Color(0.9, 0.75, 0.4))
				kit.add_box(Vector3(0.03, 0.06, 0.03), _at(x + w - 0.04, 0.0, line_z), Color(0.9, 0.75, 0.4))
				x += w + 0.08
				i += 1


## Chantiers : cône orange à bande blanche, barrière rayée rouge et blanc à
## lampe orange (allumée la nuit), panneau triangulaire « travaux » tourné
## vers les voitures qui arrivent (-Z).
static func _build_works(kind: StringName, kit: MeshKit, glow: MeshKit) -> void:
	match kind:
		&"cone":
			kit.add_box(Vector3(0.42, 0.04, 0.42), _at(0, 0.02, 0), Color(0.15, 0.15, 0.16))
			kit.add_cylinder(0.17, 0.11, 0.3, 8, _at(0, 0.19, 0), WORKS_ORANGE)
			kit.add_cylinder(0.11, 0.075, 0.12, 8, _at(0, 0.4, 0), WORKS_WHITE)
			kit.add_cylinder(0.075, 0.025, 0.26, 8, _at(0, 0.59, 0), WORKS_ORANGE)
		&"barriere":
			var w := BARRIER_WIDTH
			for x: float in [-w * 0.5 + 0.12, w * 0.5 - 0.12]:
				# Pieds en A, lestés.
				for z: float in [-0.18, 0.18]:
					kit.add_box(Vector3(0.06, 1.0, 0.06), _at(x, 0.5, z, Basis(Vector3.RIGHT, -z * 1.1)), WORKS_WHITE.darkened(0.25))
				kit.add_box(Vector3(0.25, 0.12, 0.55), _at(x, 0.06, 0), Color(0.12, 0.12, 0.13))
			for y: float in [0.5, 0.88]:
				var stripes := 8
				for k in stripes:
					var x := -w * 0.5 + w * (k + 0.5) / stripes
					kit.add_box(Vector3(w / stripes, 0.24, 0.05), _at(x, y, 0), WORKS_RED if k % 2 == 0 else WORKS_WHITE)
			kit.add_box(Vector3(0.08, 0.14, 0.08), _at(-w * 0.5 + 0.2, 1.07, 0), Color(0.15, 0.15, 0.16))
			glow.add_box(Vector3(0.18, 0.18, 0.12), _at(-w * 0.5 + 0.2, 1.22, 0), LAMP_AMBER)
		&"panneau_travaux":
			for x: float in [-0.25, 0.25]:
				kit.add_box(Vector3(0.05, 1.9, 0.05), _at(x, 0.95, 0.06, Basis(Vector3.RIGHT, 0.06)), METAL)
			kit.add_box(Vector3(0.7, 0.1, 0.5), _at(0, 0.05, 0.1), Color(0.12, 0.12, 0.13))
			# Triangle rouge, fond blanc, ouvrier à la pelle (noir) ; dos gris.
			var c := Vector3(0, 1.45, -0.02)
			_triangle(kit, c, 0.9, WORKS_RED, -0.0)
			_triangle(kit, c + Vector3(0, -0.06, 0), 0.62, WORKS_WHITE, -0.01)
			_triangle(kit, c, 0.9, METAL, 0.01, true)
			kit.add_box(Vector3(0.08, 0.16, 0.01), _at(-0.04, 1.36, -0.045, Basis(Vector3.FORWARD, 0.3)), DARK)
			kit.add_box(Vector3(0.07, 0.07, 0.01), _at(-0.08, 1.47, -0.045), DARK)
			kit.add_box(Vector3(0.18, 0.025, 0.01), _at(0.06, 1.33, -0.045, Basis(Vector3.FORWARD, -0.6)), DARK)
			kit.add_box(Vector3(0.2, 0.05, 0.01), _at(0.08, 1.27, -0.045), DARK)
			# Plaque jaune rayée dessous.
			kit.add_box(Vector3(0.75, 0.22, 0.03), _at(0, 0.95, -0.02), BUS_YELLOW)
			for k in 4:
				kit.add_box(Vector3(0.06, 0.2, 0.01), _at(-0.27 + k * 0.18, 0.95, -0.04, Basis(Vector3.FORWARD, 0.6)), DARK)


## Triangle pointe en haut, centré sur `c`, de côté `side`, face vers -Z
## (vers +Z avec `back`), décalé de `dz`.
static func _triangle(kit: MeshKit, c: Vector3, side: float, color: Color, dz: float, back := false) -> void:
	var h := side * 0.866
	var top := c + Vector3(0, h * 0.6, dz)
	var left := c + Vector3(-side * 0.5, -h * 0.4, dz)
	var right := c + Vector3(side * 0.5, -h * 0.4, dz)
	if back:
		kit.add_triangle(top, right, left, color)
	else:
		kit.add_triangle(top, left, right, color)


## Un linge pendu au fil, de `x0` à `x1`, jusqu'à `bottom` (négatif), en
## deux bandes pour qu'il ondule (alpha = 0 au fil, 1 en bas).
## Ruelles : benne à ordures (couvercles de travers, sacs qui débordent),
## palettes et caisses empilées, rampe de planches sur des caisses.
static func _build_alley(kind: StringName, variant: int, kit: MeshKit) -> void:
	match kind:
		&"benne":
			var c: Color = BIN_COLORS[variant % BIN_COLORS.size()]
			var s := BIN_SIZE
			kit.add_frustum(Vector2(s.x - 0.1, s.z - 0.2), Vector2(s.x, s.z), 0.18, s.y, c)
			kit.add_box(Vector3(s.x + 0.06, 0.08, s.z + 0.06), _at(0, s.y - 0.02, 0), c.darkened(0.3))
			# Deux couvercles : un fermé, un relevé contre le mur (+Z).
			kit.add_box(Vector3(s.x * 0.5, 0.05, s.z), _at(-s.x * 0.25, s.y + 0.04, 0, Basis(Vector3.RIGHT, -0.08)), Color(0.1, 0.1, 0.1))
			kit.add_box(Vector3(s.x * 0.5, s.z, 0.05), _at(s.x * 0.25, s.y + s.z * 0.45, s.z * 0.55, Basis(Vector3.RIGHT, 0.2)), Color(0.1, 0.1, 0.1))
			kit.add_frustum(Vector2(0.45, 0.4), Vector2(0.25, 0.22), s.y - 0.2, s.y + 0.32, Color(0.07, 0.07, 0.08), s.x * 0.25, -0.1)
			for x: float in [-s.x * 0.4, s.x * 0.4]:
				for z: float in [-s.z * 0.35, s.z * 0.35]:
					kit.add_cylinder(0.09, 0.09, 0.08, 6, _at(x, 0.09, z, Basis(Vector3.FORWARD, PI * 0.5)), DARK)
			kit.add_box(Vector3(0.1, 0.12, 0.25), _at(-s.x * 0.5 - 0.04, s.y * 0.6, 0), METAL)
			kit.add_box(Vector3(0.1, 0.12, 0.25), _at(s.x * 0.5 + 0.04, s.y * 0.6, 0), METAL)
		&"palettes":
			# Palette au sol, deux caisses dessus, une à côté, une palette debout.
			kit.add_box(Vector3(1.2, 0.14, 1.0), _at(-0.2, 0.07, 0), WOOD.darkened(0.1))
			kit.add_box(Vector3(0.8, 0.7, 0.8), _at(-0.4, 0.49, 0.02, Basis(Vector3.UP, 0.1)), Color(0.66, 0.5, 0.3))
			kit.add_box(Vector3(0.6, 0.45, 0.6), _at(-0.35, 1.07, 0.0, Basis(Vector3.UP, -0.3)), Color(0.6, 0.44, 0.26))
			kit.add_box(Vector3(0.6, 0.55, 0.6), _at(0.5, 0.42, -0.1, Basis(Vector3.UP, 0.5)), Color(0.7, 0.55, 0.33))
			kit.add_box(Vector3(1.1, 0.95, 0.12), _at(0.35, 0.47, 0.45, Basis(Vector3.RIGHT, -0.18)), WOOD)
			for k in 3:
				kit.add_box(Vector3(0.82, 0.04, 0.82), _at(-0.4, 0.2 + k * 0.28, 0.02, Basis(Vector3.UP, 0.1)), Color(0.45, 0.32, 0.18))
		&"rampe":
			# Planches de la rue (-Z) jusqu'à la lèvre (+Z), sur des caisses.
			var s := RAMP_SIZE
			var planks := 6
			var slope := atan2(s.y, s.z)
			var length := Vector2(s.z, s.y).length()
			for k in planks:
				var x := -s.x * 0.5 + s.x * (k + 0.5) / planks
				var c := WOOD.darkened(0.08 * (k % 3))
				kit.add_box(Vector3(s.x / planks - 0.03, 0.06, length), _at(x, s.y * 0.5, 0, Basis(Vector3.RIGHT, -slope)), c)
			kit.add_box(Vector3(s.x, s.y - 0.06, 0.9), _at(0, (s.y - 0.06) * 0.5, s.z * 0.5 - 0.45), Color(0.62, 0.47, 0.28))
			kit.add_box(Vector3(s.x * 0.9, s.y * 0.5, 0.8), _at(0, s.y * 0.25, s.z * 0.5 - 1.3), Color(0.55, 0.4, 0.24))
			# Pneu calé et bidon.
			kit.add_cylinder(0.33, 0.33, 0.22, 8, _at(s.x * 0.5 + 0.3, 0.11, s.z * 0.3), Color(0.07, 0.07, 0.07))
			kit.add_cylinder(0.28, 0.28, 0.85, 8, _at(-s.x * 0.5 - 0.35, 0.425, s.z * 0.35), Color(0.6, 0.18, 0.1))


static func _hang(cloth: MeshKit, x0: float, x1: float, bottom: float, z: float, color: Color) -> void:
	var rows := [0.0, bottom * 0.5, bottom]
	for r in 2:
		var y0: float = rows[r]
		var y1: float = rows[r + 1]
		var a0 := Color(color, y0 / bottom)
		var a1 := Color(color, y1 / bottom)
		var base := cloth.vertices.size()
		cloth.add_quad(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), color)
		# add_quad donne la même couleur aux quatre coins : on remet l'alpha
		# de chaque sommet selon sa hauteur.
		for k in range(base, cloth.vertices.size()):
			cloth.colors[k] = a0 if is_equal_approx(cloth.vertices[k].y, y0) else a1

static func _at(x: float, y: float, z: float, basis := Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, Vector3(x, y, z))
