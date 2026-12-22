class_name ViaductBuilder
extends RefCounted
## Voie rapide surélevée (jalon « Monde ») : sous la chaussée (construite avec
## les autres routes), le tablier, ses parapets, ses piles, et des murs de
## soutènement là où la rampe est encore basse ; des lampadaires sur le
## parapet, allumés la nuit. Un seul maillage (vu de loin en entier, il
## coûtait deux appels de dessin par morceau, ombres comprises), un corps par
## morceau d'île.

## Épaisseur du tablier sous la chaussée (m).
const DECK_THICKNESS := 0.9
## Parapet : épaisseur, hauteur au-dessus de la chaussée.
const PARAPET_WIDTH := 0.35
const PARAPET_HEIGHT := 0.95
## En deçà de cette hauteur, la rampe repose sur un remblai entre deux murs ;
## au-delà, sur des piles.
const WALL_BELOW := 3.0
## Écart entre deux piles, et entre deux lampadaires (m).
const PILLAR_STEP := 28.0
const PILLAR_SIDE := 1.5
const LAMP_STEP := 36.0
const LAMP_HEIGHT := 6.5
const VISIBILITY := 1400.0
## Clé du maillage unique dans les dictionnaires de kits.
const MESH := Vector2i.ZERO

const CONCRETE := Color(0.74, 0.72, 0.67)
const WALL := Color(0.62, 0.6, 0.55)
const STRIPE := Color(0.85, 0.62, 0.15)
const POLE := Color(0.35, 0.36, 0.38)
const LAMP := Color(1.0, 0.86, 0.55)


## Hauteur de la chaussée au-dessus de son profil au sol à l'abscisse `s`.
static func lift_at(road: IslandMap.Road, s: float) -> float:
	if road.lift.is_empty():
		return 0.0
	var d := road.distances
	var n := d.size()
	s = clampf(s, 0.0, d[n - 1])
	var i := clampi(d.bsearch(s), 1, n - 1)
	var t := (s - d[i - 1]) / maxf(d[i] - d[i - 1], 0.0001)
	return lerpf(road.lift[i - 1], road.lift[i], t)


## Bord extérieur du tablier (m de l'axe) : la chaussée et ses bas-côtés.
static func edge(road: IslandMap.Road) -> float:
	return road.half_width + IslandMap.SHOULDER


## Pieds des piles d'une route surélevée : [centre (x, sol, z), haut, cap],
## deux par travée, jamais sur une route qui passe dessous.
static func pillars(map: IslandMap, road: IslandMap.Road) -> Array:
	var out := []
	var s := road.trim_start + PILLAR_STEP * 0.5
	while s < road.length() - road.trim_end:
		if lift_at(road, s) > WALL_BELOW:
			var at: Array = IslandBuilder.road_point(road, s)
			var p: Vector3 = at[0]
			var dir: Vector3 = at[1]
			var right := Vector3(-dir.z, 0.0, dir.x)
			for side: float in [-1.0, 1.0]:
				var q := p + right * side * road.half_width * 0.55
				if map.road_clearance_at(q.x, q.z).x < 1.0:
					continue
				var top := p.y + IslandMap.ROAD_LIFT - DECK_THICKNESS
				out.append([Vector3(q.x, map.height_at(q.x, q.z) - 0.4, q.z), top, atan2(dir.x, dir.z)])
		s += PILLAR_STEP
	return out


static func build(builder: IslandBuilder) -> void:
	var map := builder.map
	var kits := {}
	var lit := {}
	var faces := {}
	var boxes := []
	for road in map.roads:
		if road.lift.is_empty():
			continue
		_build_deck(builder, road, kits, lit, faces)
		for pillar: Array in pillars(map, road):
			var foot: Vector3 = pillar[0]
			var top: float = pillar[1]
			var basis := Basis(Vector3.UP, pillar[2])
			var height := top - foot.y
			if height < 0.5:
				continue
			var kit := _kit(kits, MESH)
			var size := Vector3(PILLAR_SIDE, height, PILLAR_SIDE)
			var xf := Transform3D(basis, foot + Vector3.UP * height * 0.5)
			kit.add_box(size, xf, CONCRETE)
			# Chapiteau évasé sous le tablier.
			kit.add_box(Vector3(PILLAR_SIDE * 2.2, 0.5, PILLAR_SIDE * 1.3),
					Transform3D(basis, Vector3(foot.x, top - 0.25, foot.z)), CONCRETE)
			boxes.append([size, xf])
	var node := Node3D.new()
	node.name = "VoieRapide"
	builder.root.add_child(node)
	for chunk: Vector2i in kits:
		var instance := MeshInstance3D.new()
		instance.name = "Viaduc_%d_%d" % [chunk.x, chunk.y]
		var mesh := (kits[chunk] as MeshKit).commit(MeshKit.vertex_color_material(0.85))
		var glow: MeshKit = lit.get(chunk)
		if glow and not glow.is_empty():
			glow.commit(MeshKit.vertex_color_material(0.4, true), mesh)
			instance.add_to_group(IslandBuilder.STREET_LIGHTS)
		instance.mesh = mesh
		instance.visibility_range_end = VISIBILITY
		node.add_child(instance)
	# Collisions : parapets et murs en triangles, piles en boîtes, par morceau.
	var bodies := {}
	for chunk: Vector2i in faces:
		var body := builder.chunk_body(bodies, "Viaduc", chunk, Surfaces.Type.CONCRETE)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces[chunk])
		var holder := CollisionShape3D.new()
		holder.shape = shape
		body.add_child(holder)
	for entry: Array in boxes:
		var xf: Transform3D = entry[1]
		var body := builder.chunk_body(bodies, "Viaduc", builder._chunk_of(xf.origin), Surfaces.Type.CONCRETE)
		var shape := BoxShape3D.new()
		shape.size = entry[0]
		var holder := CollisionShape3D.new()
		holder.shape = shape
		holder.transform = xf
		body.add_child(holder)


static func _kit(kits: Dictionary, chunk: Vector2i) -> MeshKit:
	if not kits.has(chunk):
		kits[chunk] = MeshKit.new()
	return kits[chunk]


static func _faces(faces: Dictionary, chunk: Vector2i) -> PackedVector3Array:
	if not faces.has(chunk):
		faces[chunk] = PackedVector3Array()
	return faces[chunk]


## Tablier, parapets et murs, travée par travée (un point de la route sur deux).
static func _build_deck(builder: IslandBuilder, road: IslandMap.Road, kits: Dictionary, lit: Dictionary, faces: Dictionary) -> void:
	var map := builder.map
	var e := edge(road)
	var s0 := road.trim_start
	var s1 := road.length() - road.trim_end
	var stations := PackedFloat32Array([s0])
	for d in road.distances:
		if d > s0 + 0.5 and d < s1 - 0.5:
			stations.append(d)
	stations.append(s1)
	var prev := {}
	var next_lamp := s0 + LAMP_STEP * 0.5
	var lamp_side := 1.0
	for idx in stations.size():
		var s := stations[idx]
		var at: Array = IslandBuilder.road_point(road, s)
		var p: Vector3 = at[0]
		var dir: Vector3 = at[1]
		var right := Vector3(-dir.z, 0.0, dir.x)
		var y := p.y + IslandMap.ROAD_LIFT
		var lift := lift_at(road, s)
		var cur := {"lift": lift, "y": y}
		for side: float in [-1.0, 1.0]:
			var out := right * side
			var c := Vector3(p.x, y, p.z)
			cur[side] = {
				"in_low": c + out * (e - PARAPET_WIDTH),
				"in_top": c + out * (e - PARAPET_WIDTH) + Vector3.UP * PARAPET_HEIGHT,
				"out_top": c + out * e + Vector3.UP * PARAPET_HEIGHT,
				"out_low": c + out * e + Vector3.DOWN * DECK_THICKNESS,
				"ground": map.height_at(c.x + out.x * e, c.z + out.z * e) - 0.5,
			}
		if not prev.is_empty() and maxf(prev["lift"], lift) > IslandMap.Road.RAISED_FROM:
			var mid: Vector3 = (Vector3(p.x, y, p.z) + (prev[1.0]["in_low"] + prev[-1.0]["in_low"]) * 0.5) * 0.5
			var chunk := builder._chunk_of(mid)
			var kit := _kit(kits, MESH)
			var tri := _faces(faces, chunk)
			for side: float in [-1.0, 1.0]:
				var a: Dictionary = prev[side]
				var b: Dictionary = cur[side]
				# Écrites pour le côté -1 (à gauche du sens de la route) : on inverse
				# l'ordre de l'autre côté pour que les faces regardent dehors.
				var quads := [
					[a["in_low"], a["in_top"], b["in_top"], b["in_low"], CONCRETE],
					[a["in_top"], a["out_top"], b["out_top"], b["in_top"], CONCRETE],
					[a["out_top"], a["out_low"], b["out_low"], b["out_top"], CONCRETE],
				]
				var low := maxf(prev["lift"], lift) < WALL_BELOW
				if low:
					# Remblai : mur jusqu'au sol, sous le bord du tablier.
					quads.append([a["out_low"], Vector3(a["out_low"].x, a["ground"], a["out_low"].z),
							Vector3(b["out_low"].x, b["ground"], b["out_low"].z), b["out_low"], WALL])
				for q: Array in quads:
					var v: Array = [q[0], q[1], q[2], q[3]] if side < 0.0 else [q[0], q[3], q[2], q[1]]
					kit.add_quad(v[0], v[1], v[2], v[3], q[4])
					tri.append_array([v[0], v[1], v[2], v[0], v[2], v[3]])
				# Bande orange sur le parapet, côté chaussée.
				var stripe := Vector3.UP * 0.55
				var inset: Vector3 = ((a["in_low"] as Vector3) - (a["out_top"] as Vector3)).normalized() * 0.01
				inset.y = 0.0
				var sa: Vector3 = a["in_low"] + stripe + inset
				var sb: Vector3 = b["in_low"] + stripe + inset
				var band: Array[Vector3] = [sa, sa + Vector3.UP * 0.12, sb + Vector3.UP * 0.12, sb]
				if side < 0.0:
					kit.add_quad(band[0], band[1], band[2], band[3], STRIPE)
				else:
					kit.add_quad(band[0], band[3], band[2], band[1], STRIPE)
			# Dessous du tablier (tourné vers le bas).
			var dl: Vector3 = prev[-1.0]["out_low"]
			var dr: Vector3 = prev[1.0]["out_low"]
			var el: Vector3 = cur[-1.0]["out_low"]
			var er: Vector3 = cur[1.0]["out_low"]
			kit.add_quad(dl, dr, er, el, WALL)
			if s >= next_lamp and lift > WALL_BELOW:
				_add_lamp(kit, _kit(lit, MESH), cur[lamp_side], right * lamp_side)
				lamp_side = -lamp_side
				next_lamp = s + LAMP_STEP
		prev = cur


## Lampadaire sur le parapet, la crosse au-dessus de la chaussée.
static func _add_lamp(kit: MeshKit, glow: MeshKit, side: Dictionary, out: Vector3) -> void:
	var foot: Vector3 = (side["in_top"] + side["out_top"]) * 0.5
	kit.add_cylinder(0.1, 0.08, LAMP_HEIGHT, 6, Transform3D(Basis.IDENTITY, foot + Vector3.UP * LAMP_HEIGHT * 0.5), POLE)
	var arm_end := foot - out * 2.2 + Vector3.UP * LAMP_HEIGHT
	var yaw := atan2(out.x, out.z)
	kit.add_box(Vector3(0.12, 0.12, 2.3), Transform3D(Basis(Vector3.UP, yaw), (foot + Vector3.UP * LAMP_HEIGHT + arm_end) * 0.5), POLE)
	glow.add_box(Vector3(0.45, 0.16, 0.8), Transform3D(Basis(Vector3.UP, yaw), arm_end + Vector3.DOWN * 0.1), LAMP)
