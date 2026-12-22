class_name WildCoastBuilder
extends PartsBuilder
## Maillages et collisions de la côte sauvage (voir WildCoast), par partie
## (voir PartsBuilder) :
## - « big » : le rocher de la grotte, l'arche, les aiguilles, les épaves ;
## - « small » : miradors (garde-corps, longue-vue, bancs), campements, dedans
##   de la grotte ;
## - « glow » : les lanternes de la grotte et des campements (la nuit).

const ROCK := Color(0.36, 0.28, 0.23)
const ROCK_LIGHT := Color(0.5, 0.4, 0.31)
const ROCK_DARK := Color(0.2, 0.16, 0.15)
const TURF := Color(0.2, 0.3, 0.1)
const WOOD := Color(0.5, 0.36, 0.22)
const PLANK := Color(0.62, 0.5, 0.34)
const DARK := Color(0.1, 0.09, 0.1)
const STEEL := Color(0.45, 0.6, 0.62)
const RUST := Color(0.48, 0.27, 0.16)
const LAMP := Color(1.0, 0.75, 0.35)
const WHITE := Color(0.95, 0.93, 0.86)
const PINK := Color(1.0, 0.3, 0.6)
## Points d'une coupe de voûte (dedans et dehors).
const RING := 11

## Répliques des panneaux des miradors.
const SIGNS := {
	&"cerro": "vue imprenable (les villas, elles, sont prenables)",
	&"loco": "attention : le vide n'est pas remboursé",
	&"puente": "pêche au gros interdite, cadavres compris",
	&"brava": "ici, on saute ou on philosophe",
	&"este": "au fond : la mer. derrière : la police",
}

var _rng := RandomNumberGenerator.new()


static func build(builder: IslandBuilder) -> void:
	if builder.map.wild_coast.is_empty():
		return
	WildCoastBuilder.new()._run(builder)


func _run(builder: IslandBuilder) -> void:
	_start(builder, "CoteSauvage")
	ranges["big"] = 1500.0
	ranges["glow"] = 400.0
	_rng.seed = IslandGenerator.local_seed(WildCoast.SALT, 900)
	_build_cave(map.wild_coast["cave"])
	_build_arch()
	for stack: Array in WildCoast.STACKS:
		_build_stack(stack[0], stack[1], stack[2])
	for spot: Dictionary in map.wild_coast["lookouts"]:
		_build_lookout(spot)
	for camp: Dictionary in map.wild_coast["camps"]:
		match camp["kind"]:
			&"hippies":
				_build_hippies(camp)
			&"epave":
				_build_wreck(camp)
			&"pecheurs":
				_build_fishermen(camp)
	_finish()


# --- Rochers ----------------------------------------------------------------------

func _collide_faces(faces: PackedVector3Array, at: Vector3) -> void:
	var local := PackedVector3Array()
	for p in faces:
		local.append(p - at)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(local)
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(_rock_body(at).get_rid(), shape.get_rid(), Transform3D(Basis.IDENTITY, at))


func _rock_body(at: Vector3) -> StaticBody3D:
	var name := "%s_collisions_%d" % [prefix, Surfaces.Type.GRAVEL]
	if not _bodies.has(name):
		_bodies[name] = {}
	return b.chunk_body(_bodies[name], name, b._chunk_of(at), Surfaces.Type.GRAVEL)


func _rock_tint(p: Vector3, inside := false) -> Color:
	# Bandes de basalte, plus sombres à l'intérieur et au ras de l'eau.
	var band := fposmod(p.y * 0.23 + sin(p.x * 0.11 + p.z * 0.07), 1.0)
	var c := ROCK.lerp(ROCK_LIGHT, 0.75 if band > 0.55 else 0.15)
	if inside:
		c = c.lerp(ROCK_DARK, 0.55)
	return c.lerp(ROCK_DARK, 0.6 * (1.0 - smoothstep(0.4, 1.6, absf(p.y)))) if p.y < 1.6 else c


## Tunnel de rocher : coupes successives de la face intérieure et de la face
## extérieure (mêmes nombres de points), fermé aux deux bouts entre les deux.
func _tunnel(kit: MeshKit, inner: Array[PackedVector3Array], outer: Array[PackedVector3Array], turf_above: float) -> void:
	var faces := PackedVector3Array()
	var n := inner[0].size()
	for s in range(1, inner.size()):
		for i in range(1, n):
			for shell in 2:
				var ring: Array[PackedVector3Array] = inner if shell == 0 else outer
				var a := ring[s - 1][i - 1]
				var c := ring[s][i]
				var m := ring[s - 1][i]
				var d := ring[s][i - 1]
				# L'autre face, au même endroit, donne le côté du rocher plein.
				var other: Array[PackedVector3Array] = outer if shell == 0 else inner
				var want := (a + c) - (other[s - 1][i - 1] + other[s][i])
				var normal := (c - a).cross(m - d).normalized()
				var color := _rock_tint((a + c) * 0.5, shell == 0)
				if shell == 1 and absf(normal.y) > 0.72 and minf(a.y, c.y) > turf_above:
					color = TURF.lerp(ROCK_LIGHT, 0.12 * ((s + i) % 3))
				StreetInfraBuilder._quad(kit, a, d, c, m, want, color)
				faces.append_array([a, d, c, a, c, m])
	for cap in 2:
		var s := 0 if cap == 0 else inner.size() - 1
		var next := 1 if cap == 0 else inner.size() - 2
		var want := outer[s][n / 2] - outer[next][n / 2]
		for i in range(1, n):
			var a := inner[s][i - 1]
			var c := outer[s][i]
			StreetInfraBuilder._quad(kit, a, outer[s][i - 1], c, inner[s][i], want, _rock_tint((a + c) * 0.5))
			faces.append_array([a, outer[s][i - 1], c, a, c, inner[s][i]])
	_collide_faces(faces, inner[inner.size() / 2][0])


func _jitter(amount: float) -> Vector3:
	return Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * amount


## Coupe intérieure d'une voûte : (x, y) de gauche à droite.
static func _vault(half: float, height: float, foot: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-half, foot)])
	for i in RING - 2:
		var a := PI * float(i) / (RING - 3)
		out.append(Vector2(-half * cos(a), 0.6 + (height - 0.6) * sin(a)))
	out.append(Vector2(half, foot))
	return out


## La grotte : l'entaille du cap (IslandLayout.COAST) couverte d'un rocher dont
## le dessus prolonge le terrain des deux côtés ; au fond, sa plage.
func _build_cave(cave: Dictionary) -> void:
	var x0 := WildCoast.CAVE_X
	var kit := _kit(Vector3(x0, 0, -1090), "big")
	var inner: Array[PackedVector3Array] = []
	var outer: Array[PackedVector3Array] = []
	var z := WildCoast.CAVE_MOUTH
	var count := 11
	for s in count:
		var t := float(s) / (count - 1)
		z = lerpf(WildCoast.CAVE_MOUTH, WildCoast.CAVE_BACK, t)
		# L'entrée est plus haute que le fond.
		var vault := _vault(WildCoast.CAVE_HALF, WildCoast.CAVE_HEIGHT * lerpf(1.12, 0.62, smoothstep(0.55, 1.0, t)), -6.0)
		var ring := PackedVector3Array()
		for i in vault.size():
			var p := Vector3(x0 + vault[i].x, vault[i].y, z)
			var edge := i == 0 or i == vault.size() - 1
			ring.append(p + (Vector3.ZERO if edge else _jitter(0.55) * Vector3(1, 1, 0.6)))
		inner.append(ring)
		# Dessus : du terrain de gauche au terrain de droite, bosselé.
		var left := map.height_at(x0 - WildCoast.CAVE_ROOF_HALF, z)
		var right := map.height_at(x0 + WildCoast.CAVE_ROOF_HALF, z)
		var roof := PackedVector3Array()
		for i in RING:
			var u := float(i) / (RING - 1)
			var x := x0 + lerpf(-WildCoast.CAVE_ROOF_HALF, WildCoast.CAVE_ROOF_HALF, u)
			var bump := sin(PI * u)
			var y := lerpf(left, right, u) - 0.6 + bump * (2.0 + _rng.randf() * 1.6)
			var over := absf(x - x0) < WildCoast.CAVE_HALF + 3.0
			if over:
				y = maxf(y, WildCoast.CAVE_HEIGHT * 1.12 + 3.0)
			roof.append(Vector3(x, y, z - (1.5 * bump if s == 0 else 0.0)))
		outer.append(roof)
	_tunnel(kit, inner, outer, 9.0)
	# Fond fermé.
	var last := inner[inner.size() - 1]
	var center := Vector3(x0, 2.5, WildCoast.CAVE_BACK + 1.5)
	var faces := PackedVector3Array()
	for i in range(1, last.size()):
		StreetInfraBuilder._quad(kit, last[i - 1], last[i], center, center, Vector3(0, 0, -1), _rock_tint(last[i], true))
		faces.append_array([last[i - 1], last[i], center])
	_collide_faces(faces, center)
	# Stalactites.
	for k in 16:
		var zs := _rng.randf_range(WildCoast.CAVE_MOUTH + 8.0, WildCoast.CAVE_BACK - 4.0)
		var dx := _rng.randf_range(-8.0, 8.0)
		var t := inverse_lerp(WildCoast.CAVE_MOUTH, WildCoast.CAVE_BACK, zs)
		var top := WildCoast.CAVE_HEIGHT * lerpf(1.12, 0.62, smoothstep(0.55, 1.0, t)) * sqrt(maxf(1.0 - pow(dx / WildCoast.CAVE_HALF, 2.0), 0.0))
		var length := _rng.randf_range(0.8, 2.2)
		kit.add_cylinder(0.03, _rng.randf_range(0.2, 0.45), length, 5, Transform3D(Basis.IDENTITY, Vector3(x0 + dx, top + 0.3 - length * 0.5, zs)), ROCK_DARK)
	_build_cave_camp(cave["stash"])


## Le repaire au fond de la grotte : caisses, barque retournée, lanternes, et la
## malle du capitaine.
func _build_cave_camp(stash: Vector3) -> void:
	var kit := _kit(stash, "small")
	var glow := _kit(stash, "glow")
	var chest := Transform3D(Basis(Vector3.UP, 0.4), stash)
	_box(kit, chest, Vector3(1.1, 0.55, 0.7), Vector3(0, 0.27, 0), WOOD)
	_box(kit, chest, Vector3(1.14, 0.1, 0.74), Vector3(0, 0.57, 0), Color(0.75, 0.6, 0.2))
	_box(kit, chest, Vector3(1.1, 0.08, 0.7), Vector3(0, 0.95, 0.42), WOOD.darkened(0.15))
	_collide_box(Vector3(1.1, 0.6, 0.7), chest.translated_local(Vector3(0, 0.3, 0)), Surfaces.Type.WOOD)
	for spec: Array in [[Vector2(192.5, -1057), 1.2, 0.2], [Vector2(192.8, -1059), 0.9, 0.7], [Vector2(194.4, -1056.5), 1.0, -0.3], [Vector2(209, -1064), 1.1, 0.5]]:
		var p := _on_ground(spec[0], 0.0)
		var size: float = spec[1]
		var xf := Transform3D(Basis(Vector3.UP, spec[2]), p + Vector3.UP * size * 0.5)
		kit.add_box(Vector3.ONE * size, xf, PLANK)
		kit.add_box(Vector3(size * 1.03, size * 0.12, size * 1.03), xf, WOOD)
		_collide_box(Vector3.ONE * size, xf, Surfaces.Type.WOOD)
	for spot: Vector2 in [Vector2(205.6, -1058), Vector2(191.5, -1063), Vector2(209.5, -1069)]:
		var p := _on_ground(spot, 0.0)
		kit.add_box(Vector3(0.08, 1.5, 0.08), Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.75), WOOD)
		kit.add_box(Vector3(0.3, 0.06, 0.3), Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.82), DARK)
		glow.add_box(Vector3(0.22, 0.3, 0.22), Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.64), LAMP)
	# Le capitaine, resté garder sa malle.
	var bones := _on_ground(Vector2(201.0, -1057.0), 0.0)
	kit.add_box(Vector3(0.34, 0.5, 0.24), Transform3D(Basis(Vector3.UP, 0.3), bones + Vector3(0, 0.3, 0)), WHITE.darkened(0.15))
	kit.add_box(Vector3(0.22, 0.24, 0.24), Transform3D(Basis(Vector3.UP, 0.5), bones + Vector3(0, 0.7, 0)), WHITE)
	kit.add_box(Vector3(0.5, 0.05, 0.4), Transform3D(Basis(Vector3.UP, 0.5), bones + Vector3(0, 0.84, 0)), DARK)
	kit.add_box(Vector3(0.24, 0.16, 0.24), Transform3D(Basis(Vector3.UP, 0.5), bones + Vector3(0, 0.93, 0)), DARK)
	for s: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.1, 0.1, 0.75), Transform3D(Basis(Vector3.UP, 0.3 + s * 0.25), bones + Vector3(s * 0.13, 0.08, -0.4)), WHITE.darkened(0.1))
	_label("CAPITÁN PATA DE PALO · 1889", 0.12, Transform3D(Basis(Vector3.UP, PI), bones + Vector3(0, 1.35, 0.7)), WHITE, DARK, 14.0)


func _build_arch() -> void:
	var c := WildCoast.ARCH_AT
	var kit := _kit(Vector3(c.x, 0, c.y), "big")
	var inner: Array[PackedVector3Array] = []
	var outer: Array[PackedVector3Array] = []
	for s in 4:
		var x := c.x + lerpf(-WildCoast.ARCH_DEPTH, WildCoast.ARCH_DEPTH, s / 3.0) * 0.5
		var pinch := 0.0 if s == 1 or s == 2 else 1.0
		var ring := PackedVector3Array()
		for q in _vault(WildCoast.ARCH_HALF + pinch, WildCoast.ARCH_HEIGHT + pinch, -14.0):
			ring.append(Vector3(x, q.y, c.y + q.x) + _jitter(0.5))
		inner.append(ring)
		var hull := PackedVector3Array()
		var i := 0
		for q in _vault(WildCoast.ARCH_HALF + 7.5 - pinch * 1.8, WildCoast.ARCH_HEIGHT + 5.5 - pinch, -14.0):
			hull.append(Vector3(x, q.y, c.y + q.x * (1.12 if q.x < 0.0 else 1.0)) + _jitter(0.9))
			i += 1
		outer.append(hull)
	_tunnel(kit, inner, outer, 9.0)


## Aiguille : des anneaux à sept pans de plus en plus étroits, coiffés d'herbe.
func _build_stack(at: Vector2, radius: float, height: float) -> void:
	var bottom := minf(map.height_at(at.x, at.y), -2.0) - 1.0
	var kit := _kit(Vector3(at.x, 0, at.y), "big")
	const SIDES := 7
	var levels := [bottom, 0.3, height * 0.35, height * 0.72, height]
	var widths := [1.3, 1.0, 0.82, 0.66, 0.4]
	var rings: Array[PackedVector3Array] = []
	var lean := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * radius * 0.25
	var pts := PackedVector3Array()
	for l in levels.size():
		var ring := PackedVector3Array()
		for i in SIDES:
			var a := TAU * i / SIDES + l * 0.25
			var r: float = radius * float(widths[l]) * _rng.randf_range(0.84, 1.16)
			var p := Vector3(at.x, levels[l], at.y) + Vector3(cos(a), 0, sin(a)) * r + lean * clampf(float(levels[l]) / height, 0.0, 1.0)
			ring.append(p)
			pts.append(p)
		rings.append(ring)
	var axis := Vector3(at.x, 0, at.y)
	for l in range(1, rings.size()):
		for i in SIDES:
			var i2 := (i + 1) % SIDES
			var a := rings[l - 1][i]
			var c := rings[l][i2]
			var want := (a + c) * 0.5 - axis
			want.y = 0.0
			StreetInfraBuilder._quad(kit, a, rings[l][i], c, rings[l - 1][i2], want, _rock_tint((a + c) * 0.5))
	var top := rings[rings.size() - 1]
	var peak := axis + lean + Vector3.UP * (height + radius * 0.12)
	for i in SIDES:
		StreetInfraBuilder._quad(kit, top[i], top[(i + 1) % SIDES], peak, peak, Vector3.UP, TURF)
	pts.append(peak)
	var origin := Vector3(at.x, 0, at.y)
	var local := PackedVector3Array()
	for p in pts:
		local.append(p - origin)
	var shape := ConvexPolygonShape3D.new()
	shape.points = local
	_shapes.append(shape)
	PhysicsServer3D.body_add_shape(_rock_body(origin).get_rid(), shape.get_rid(), Transform3D(Basis.IDENTITY, origin))


# --- Miradors ---------------------------------------------------------------------

## Garde-corps en demi-cercle vers la vue (−Z local), deux bancs, une
## longue-vue à pièces et un panneau.
func _build_lookout(spot: Dictionary) -> void:
	var at: Vector3 = spot["position"]
	var basis := Basis(Vector3.UP, spot["yaw"])
	var kit := _kit(at, "small")
	var ground := _kit(at, "ground")
	_patch(ground, Vector2(at.x, at.z), Vector2.ONE * 7.0, 0.0, [0.0, 0.9, 1.0], [Color(0.62, 0.52, 0.38), Color(0.5, 0.42, 0.3)], 18, 0.07)
	var prev := Vector3.INF
	for i in 9:
		var a := lerpf(-1.25, 1.25, i / 8.0)
		var q := at + basis * Vector3(sin(a), 0, -cos(a)) * 6.6
		q.y = map.height_at(q.x, q.z)
		kit.add_box(Vector3(0.16, 1.5, 0.16), Transform3D(basis, q + Vector3.UP * 0.35), WOOD)
		if prev != Vector3.INF:
			for h: float in [0.55, 1.0]:
				StreetInfraBuilder._bar(kit, prev + Vector3.UP * h, q + Vector3.UP * h, 0.11, PLANK)
			var mid := (prev + q) * 0.5
			var d := q - prev
			_collide_box(Vector3(0.16, 1.1, d.length()), Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), mid + Vector3.UP * 0.55), Surfaces.Type.WOOD)
		prev = q
	for s: float in [-1.0, 1.0]:
		var p := at + basis * Vector3(s * 2.6, 0, -2.6)
		p.y = map.height_at(p.x, p.z)
		var xf := Transform3D(basis * Basis(Vector3.UP, -s * 0.35), p)
		_box(kit, xf, Vector3(1.8, 0.08, 0.5), Vector3(0, 0.45, 0), PLANK)
		_box(kit, xf, Vector3(1.8, 0.4, 0.07), Vector3(0, 0.78, 0.26), PLANK)
		for leg: float in [-0.7, 0.7]:
			_box(kit, xf, Vector3(0.1, 0.45, 0.45), Vector3(leg, 0.22, 0), DARK)
		_collide_box(Vector3(1.8, 0.5, 0.5), xf.translated_local(Vector3(0, 0.25, 0)), Surfaces.Type.WOOD)
	var scope := at + basis * Vector3(0, 0, -5.4)
	scope.y = map.height_at(scope.x, scope.z)
	kit.add_cylinder(0.09, 0.07, 1.25, 6, Transform3D(Basis.IDENTITY, scope + Vector3.UP * 0.62), STEEL)
	_box(kit, Transform3D(basis, scope), Vector3(0.34, 0.26, 0.42), Vector3(0, 1.36, 0), STEEL)
	_box(kit, Transform3D(basis, scope), Vector3(0.12, 0.12, 0.3), Vector3(0, 1.4, -0.3), DARK)
	var sign := at + basis * Vector3(4.6, 0, 3.0)
	sign.y = map.height_at(sign.x, sign.z)
	var board := Transform3D(basis, sign)
	for s: float in [-1.1, 1.1]:
		_box(kit, board, Vector3(0.12, 2.2, 0.12), Vector3(s, 0.9, 0), WOOD)
	_box(kit, board, Vector3(2.7, 0.9, 0.08), Vector3(0, 1.6, 0), Color(0.16, 0.3, 0.32))
	_collide_box(Vector3(2.7, 2.2, 0.2), board.translated_local(Vector3(0, 1.0, 0)), Surfaces.Type.WOOD)
	var face := board.translated_local(Vector3(0, 1.72, 0.06))
	_label(String(spot["name"]).to_upper(), 0.24, face, WHITE, DARK, 60.0)
	_label(SIGNS.get(spot["id"], ""), 0.09, face.translated_local(Vector3(0, -0.3, 0)), PINK, DARK, 25.0)


# --- Criques ------------------------------------------------------------------------

## Tente fleurie, feu de camp, planches de surf plantées dans le sable.
func _build_hippies(camp: Dictionary) -> void:
	var at: Vector3 = camp["position"]
	var xf := Transform3D(Basis(Vector3.UP, camp["yaw"]), at)
	var kit := _kit(at, "small")
	var tent := xf.translated_local(Vector3(-3.0, 0, 0.2))
	# Les pieds suivent la pente du sable, le faîte reste au-dessus du plus haut.
	var feet: Array[Vector3] = [_tent_foot(tent, -1.5, -1.6), _tent_foot(tent, 1.5, -1.6), _tent_foot(tent, 1.5, 1.6), _tent_foot(tent, -1.5, 1.6)]
	var ridge0 := tent * Vector3(0, 0, -1.6)
	ridge0.y = maxf(feet[0].y, feet[1].y) + 1.9
	var ridge1 := tent * Vector3(0, 0, 1.6)
	ridge1.y = maxf(feet[2].y, feet[3].y) + 1.9
	for s: float in [-1.0, 1.0]:
		var foot0 := feet[0] if s < 0.0 else feet[1]
		var foot1 := feet[3] if s < 0.0 else feet[2]
		var out := tent.basis.x * s + Vector3.UP
		StreetInfraBuilder._quad(kit, ridge0, ridge1, foot1, foot0, out, Color(0.95, 0.5, 0.15) if s < 0.0 else Color(0.35, 0.65, 0.85))
		StreetInfraBuilder._quad(kit, ridge0, ridge1, foot1, foot0, -out, Color(0.4, 0.25, 0.2))
	StreetInfraBuilder._quad(kit, ridge1, ridge1, feet[2], feet[3], tent.basis.z, Color(0.85, 0.75, 0.3))
	_collide_box(Vector3(2.0, 2.0, 3.2), Transform3D(tent.basis, (ridge0 + ridge1) * 0.5 - Vector3.UP * 1.1), Surfaces.Type.WOOD)
	_campfire(xf * Vector3(1.6, 0, -1.0))
	var colors: Array[Color] = [Color(1.0, 0.85, 0.2), Color(0.95, 0.3, 0.5), Color(0.3, 0.85, 0.8)]
	for k in 3:
		var p := xf * Vector3(3.6 + k * 0.7, 0, 1.6 + k * 0.4)
		p.y = map.height_at(p.x, p.z)
		kit.add_box(Vector3(0.5, 2.1, 0.07), Transform3D(xf.basis * Basis(Vector3.RIGHT, 0.12 + k * 0.05), p + Vector3.UP * 0.95), colors[k])


func _tent_foot(tent: Transform3D, x: float, z: float) -> Vector3:
	var q := tent * Vector3(x, 0, z)
	q.y = map.height_at(q.x, q.z) - 0.1
	return q


func _campfire(p: Vector3) -> void:
	p.y = map.height_at(p.x, p.z)
	var kit := _kit(p, "small")
	for i in 7:
		var a := TAU * i / 7.0
		kit.add_box(Vector3(0.24, 0.2, 0.2), Transform3D(Basis(Vector3.UP, a), p + Vector3(cos(a), 0.05, sin(a)) * 0.55), ROCK_LIGHT)
	for i in 3:
		kit.add_box(Vector3(0.1, 0.1, 0.8), Transform3D(Basis(Vector3.UP, i * 1.05) * Basis(Vector3.RIGHT, 0.35), p + Vector3.UP * 0.16), ROCK_DARK)
	_kit(p, "glow").add_box(Vector3(0.36, 0.1, 0.36), Transform3D(Basis(Vector3.UP, 0.4), p + Vector3.UP * 0.07), Color(1.0, 0.35, 0.08))
	for i in 2:
		var a := 0.8 + i * 2.2
		var log := p + Vector3(cos(a), 0, sin(a)) * 1.7
		log.y = map.height_at(log.x, log.z) + 0.16
		kit.add_cylinder(0.2, 0.2, 1.5, 6, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, PI * 0.5), log), WOOD)


## Un chalutier échoué, couché sur le flanc, éventré.
func _build_wreck(camp: Dictionary) -> void:
	var at: Vector3 = camp["position"]
	var basis := Basis(Vector3.UP, float(camp["yaw"]) + 0.5) * Basis(Vector3.BACK, 0.42)
	var xf := Transform3D(basis, at + Vector3(0, 0.5, 0))
	var kit := _kit(at, "big")
	# Coque : quatre tronçons entre des couples de plus en plus étroits.
	var ribs := [[-5.2, 0.15, 2.6], [-3.2, 1.35, 2.0], [0.4, 1.7, 1.75], [3.4, 1.5, 1.85], [4.6, 1.2, 2.0]]
	for r in range(1, ribs.size()):
		var a: Array = ribs[r - 1]
		var c: Array = ribs[r]
		for s: float in [-1.0, 1.0]:
			var keel_a := xf * Vector3(0, -0.7, a[0])
			var keel_c := xf * Vector3(0, -0.7, c[0])
			var side_a := xf * Vector3(s * float(a[1]), a[2], a[0])
			var side_c := xf * Vector3(s * float(c[1]), c[2], c[0])
			var out := xf.basis.x * s
			# Un trou dans la coque, côté ciel.
			if not (s > 0.0 and r == 2):
				StreetInfraBuilder._quad(kit, keel_a, side_a, side_c, keel_c, out, RUST if r % 2 == 0 else Color(0.2, 0.35, 0.42))
			StreetInfraBuilder._quad(kit, keel_a, side_a, side_c, keel_c, -out, WOOD.darkened(0.35))
	_box(kit, xf, Vector3(3.0, 0.1, 3.4), Vector3(0, 1.2, 2.4), PLANK.darkened(0.2))
	_box(kit, xf, Vector3(1.9, 1.7, 1.8), Vector3(0, 2.1, 2.8), WHITE.darkened(0.2))
	_box(kit, xf, Vector3(1.94, 0.5, 1.3), Vector3(0, 2.45, 2.8), DARK)
	_box(kit, xf, Vector3(0.14, 4.0, 0.14), Vector3(0, 3.0, -0.6), WOOD)
	_box(kit, xf, Vector3(0.1, 0.1, 2.6), Vector3(0, 3.6, -1.7), WOOD)
	_collide_box(Vector3(2.6, 2.6, 9.6), xf.translated_local(Vector3(0, 0.7, -0.2)), Surfaces.Type.WOOD)
	var plate := xf.translated_local(Vector3(-1.62, 1.2, 1.6))
	plate.basis = xf.basis * Basis(Vector3.UP, -PI * 0.5)
	_label("LA SUEGRA II", 0.34, plate.translated_local(Vector3(0, 0, 0.16)), WHITE, DARK, 40.0)


## Cabanon de pêcheurs : une bâche sur quatre piquets, filets, barque retournée.
func _build_fishermen(camp: Dictionary) -> void:
	var at: Vector3 = camp["position"]
	var xf := Transform3D(Basis(Vector3.UP, camp["yaw"]), at)
	var kit := _kit(at, "small")
	var tops: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1.9, -1.5), Vector2(1.9, -1.5), Vector2(1.9, 1.5), Vector2(-1.9, 1.5)]:
		var p := xf * Vector3(c.x, 0, c.y)
		p.y = map.height_at(p.x, p.z)
		var top := Vector3(p.x, at.y + 2.5 + (0.3 if c.y > 0.0 else 0.0), p.z)
		StreetInfraBuilder._bar(kit, p - Vector3.UP * 0.3, top, 0.12, WOOD)
		tops.append(top)
	StreetInfraBuilder._quad(kit, tops[0], tops[1], tops[2], tops[3], Vector3.UP, Color(0.2, 0.5, 0.6))
	StreetInfraBuilder._quad(kit, tops[0], tops[1], tops[2], tops[3], Vector3.DOWN, Color(0.12, 0.3, 0.36))
	_box(kit, xf, Vector3(1.6, 0.08, 0.8), Vector3(0, 0.85, 0.5), PLANK)
	_box(kit, xf, Vector3(0.12, 1.1, 0.12), Vector3(0, 0.35, 0.5), WOOD)
	for k in 3:
		_box(kit, xf, Vector3(0.55, 0.3, 0.4), Vector3(-1.2 + k * 0.2, 0.15 + k * 0.3, -0.6), [Color(0.8, 0.3, 0.2), Color(0.2, 0.5, 0.75), PLANK][k])
	# Barque retournée sur le sable.
	var hull := xf.translated_local(Vector3(4.6, 0, -0.5))
	hull.origin.y = map.height_at(hull.origin.x, hull.origin.z) - 0.1
	var keel0 := hull * Vector3(0, 0.75, -2.2)
	var keel1 := hull * Vector3(0, 0.75, 1.7)
	for s: float in [-1.0, 1.0]:
		var q0 := hull * Vector3(s * 0.2, 0.0, -2.5)
		var q1 := hull * Vector3(s * 0.85, 0.0, -0.8)
		var q2 := hull * Vector3(s * 0.8, 0.0, 1.8)
		var out := hull.basis.x * s + Vector3.UP * 0.5
		StreetInfraBuilder._quad(kit, keel0, q0, q1, q1, out, Color(0.85, 0.35, 0.2))
		StreetInfraBuilder._quad(kit, keel0, q1, q2, keel1, out, Color(0.85, 0.35, 0.2))
	StreetInfraBuilder._quad(kit, keel1, keel1, hull * Vector3(0.8, 0, 1.8), hull * Vector3(-0.8, 0, 1.8), hull.basis.z, WHITE.darkened(0.1))
	_collide_box(Vector3(1.4, 0.7, 4.0), hull.translated_local(Vector3(0, 0.3, -0.2)), Surfaces.Type.WOOD)
	_campfire(xf * Vector3(-3.6, 0, -2.0))
