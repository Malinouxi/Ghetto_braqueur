class_name IsletBuilder
extends PartsBuilder
## Maillages et collisions de l'Îlot des Contrebandiers (voir Islet), par
## partie (voir PartsBuilder) :
## - « big » : le phare, le ponton, la cabane (vus du large) ;
## - « small » : caisses de contrebande, bittes d'amarrage, dedans de la
##   cabane ;
## - « glow » : la lanterne du phare et la lampe de la cabane (la nuit).
## Le faisceau tournant du phare est à part (lighthouse_beam.gdshader).

const WHITE := Color(0.95, 0.94, 0.9)
const RED := Color(0.8, 0.1, 0.08)
const STONE := Color(0.55, 0.53, 0.5)
const DARK := Color(0.08, 0.08, 0.09)
const WOOD := Color(0.5, 0.36, 0.22)
const PLANK := Color(0.62, 0.5, 0.34)
const RUST := Color(0.5, 0.27, 0.15)
const STEEL := Color(0.62, 0.63, 0.65)
const LAMP := Color(1.0, 0.88, 0.55)
## Bandes du fût du phare (de bas en haut).
const BANDS := 5
const BEAM_SHADER := preload("res://shaders/lighthouse_beam.gdshader")
## Faisceau : portée, largeur à la lanterne et au bout (m).
const BEAM_LENGTH := 70.0
const BEAM_WIDTH := Vector2(0.8, 9.0)


static func build(builder: IslandBuilder) -> void:
	if builder.map.islet.is_empty():
		return
	IsletBuilder.new()._run(builder)


func _run(builder: IslandBuilder) -> void:
	_start(builder, "Ilot")
	ranges["big"] = 1400.0
	ranges["glow"] = 2500.0
	var islet := map.islet
	_build_jetty(islet["jetty"])
	_build_shack(islet["shack"], islet["stash"])
	for box: IslandMap.Box in islet["crates"]:
		_build_crate(box)
	_build_lighthouse(islet["lighthouse"]["position"])
	_finish()


# --- Ponton --------------------------------------------------------------------

## Planches sur pilotis, du sable jusqu'au bout de la crique ; bittes
## d'amarrage le long du bord où mouille le hors-bord.
func _build_jetty(jetty: Dictionary) -> void:
	var from: Vector3 = jetty["from"]
	var to: Vector3 = jetty["to"]
	var w: float = jetty["width"]
	var dir := (to - from).normalized()
	# Il s'enfonce de 2 m dans le sable, côté plage.
	var start := from - dir * 2.0
	var length := start.distance_to(to)
	var basis := Basis(Vector3.UP, atan2(-dir.x, -dir.z))
	var mid := (start + to) * 0.5
	var deck_y := to.y
	var kit := _kit(mid, "big")
	var small := _kit(mid, "small")
	var xf := Transform3D(basis, Vector3(mid.x, deck_y - 0.12, mid.z))
	kit.add_box(Vector3(w, 0.24, length), xf, PLANK)
	_collide_box(Vector3(w, 0.4, length), Transform3D(basis, Vector3(mid.x, deck_y - 0.2, mid.z)), Surfaces.Type.WOOD)
	# Joints des planches.
	var t := 0.6
	while t < length:
		var p := start + dir * t
		small.add_box(Vector3(w - 0.1, 0.02, 0.05), Transform3D(basis, Vector3(p.x, deck_y + 0.005, p.z)), WOOD)
		t += 0.6
	# Pilotis tous les 3 m sur les deux bords ; bittes côté +Z (le hors-bord).
	var side := basis.x
	t = 2.5
	while t < length + 0.1:
		var p := start + dir * minf(t, length - 0.2)
		for s: float in [-1.0, 1.0]:
			var post := p + side * s * (w * 0.5 - 0.1)
			var bottom := minf(map.height_at(post.x, post.z), -0.5) - 0.3
			kit.add_box(Vector3(0.24, deck_y - bottom, 0.24), Transform3D(Basis.IDENTITY, Vector3(post.x, (deck_y + bottom) * 0.5 - 0.1, post.z)), WOOD.darkened(0.3))
		t += 3.0
	for k in 3:
		var p := to - dir * (2.0 + k * 5.0) + Vector3(0, 0, 1) * (w * 0.5 - 0.25)
		small.add_cylinder(0.12, 0.15, 0.45, 6, Transform3D(Basis.IDENTITY, Vector3(p.x, deck_y + 0.22, p.z)), DARK)
	# Le panneau, au pied du ponton.
	var board := from + Vector3(0, 0, -w * 0.5 - 0.6) - dir * 1.5
	board.y = map.height_at(board.x, board.z)
	kit.add_box(Vector3(0.12, 1.6, 0.12), Transform3D(Basis.IDENTITY, board + Vector3(0, 0.8, 0)), WOOD)
	kit.add_box(Vector3(1.7, 0.7, 0.06), Transform3D(basis, board + Vector3(0, 1.55, 0)), WOOD.lightened(0.15))
	# Lisible depuis la mer (face au large).
	var seaward := Basis(Vector3.UP, atan2(-dir.x, -dir.z) + PI)
	var face := Transform3D(seaward, board + Vector3(0, 1.55, 0) + seaward.z * 0.04)
	_label("PLÁTANOS S.A.", 0.2, face.translated_local(Vector3(0, 0.12, 0)), RED, DARK, 40.0)
	_label("import-export · pas de questions", 0.1, face.translated_local(Vector3(0, -0.14, 0)), WHITE, DARK, 25.0)


# --- Cabane des contrebandiers ------------------------------------------------------

## Planches, toit de tôle à deux pans, porte vers le ponton (−Z local),
## lampe au-dessus de la porte ; dedans, une table et la caisse du magot.
func _build_shack(shack: Dictionary, stash: Vector3) -> void:
	var at: Vector3 = shack["position"]
	var basis := Basis(Vector3.UP, shack["yaw"])
	var size := Islet.SHACK_SIZE
	var kit := _kit(at, "big")
	var small := _kit(at, "small")
	var low := INF
	var high := -INF
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p := at + basis * Vector3(c.x * size.x * 0.5, 0, c.y * size.z * 0.5)
		var h := map.height_at(p.x, p.z)
		low = minf(low, h)
		high = maxf(high, h)
	var base := low - 0.3
	var wall_h := high + size.y - base
	var mid_y := base + wall_h * 0.5
	var th := 0.15
	var door := 1.1
	var walls := [
		[Vector3(size.x, wall_h, th), Vector3(0, 0, size.z * 0.5)],
		[Vector3(th, wall_h, size.z), Vector3(-size.x * 0.5, 0, 0)],
		[Vector3(th, wall_h, size.z), Vector3(size.x * 0.5, 0, 0)],
		[Vector3((size.x - door) * 0.5, wall_h, th), Vector3(-(size.x + door) * 0.25, 0, -size.z * 0.5)],
		[Vector3((size.x - door) * 0.5, wall_h, th), Vector3((size.x + door) * 0.25, 0, -size.z * 0.5)],
	]
	for i in walls.size():
		var wall: Array = walls[i]
		var xf := Transform3D(basis, Vector3(at.x, mid_y, at.z) + basis * (wall[1] as Vector3))
		kit.add_box(wall[0], xf, WOOD.darkened(0.06 * (i % 3)))
		_collide_box(wall[0], xf, Surfaces.Type.WOOD)
	var lintel_h := wall_h - (high + 2.1 - base)
	kit.add_box(Vector3(door, lintel_h, th), Transform3D(basis, Vector3(at.x, high + 2.1 + lintel_h * 0.5, at.z) + basis * Vector3(0, 0, -size.z * 0.5)), WOOD)
	# Plancher qui suit le sable.
	var fl: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := at + basis * Vector3(c.x * (size.x * 0.5 - th), 0, c.y * (size.z * 0.5 - th))
		p.y = map.height_at(p.x, p.z) + 0.04
		fl.append(p)
	kit.add_quad(fl[0], fl[1], fl[2], fl[3], PLANK.darkened(0.25))
	# Toit de tôle rouillée.
	var roof_y := high + size.y
	var pitch := 0.3
	var ridge := size.x * 0.5 * tan(pitch)
	for s: float in [-1.0, 1.0]:
		kit.add_box(Vector3(size.x * 0.5 / cos(pitch) + 0.5, 0.08, size.z + 1.0),
				Transform3D(basis * Basis(Vector3.BACK, -s * pitch), Vector3(at.x, roof_y + ridge * 0.5 + 0.05, at.z) + basis * Vector3(s * size.x * 0.25, 0, 0)),
				RUST.lightened(0.06 if s > 0.0 else 0.0))
	for end_z: float in [-1.0, 1.0]:
		var z := end_z * size.z * 0.5
		var l := at + basis * Vector3(-size.x * 0.5, 0, z)
		var r := at + basis * Vector3(size.x * 0.5, 0, z)
		var top := at + basis * Vector3(0, 0, z)
		l.y = roof_y
		r.y = roof_y
		top.y = roof_y + ridge
		StreetInfraBuilder._quad(kit, l, r, top, top, basis.z * end_z, WOOD.darkened(0.12))
	# Lampe-tempête au-dessus de la porte.
	var lamp := at + basis * Vector3(0.9, 0, -size.z * 0.5 - 0.2)
	lamp.y = high + 2.3
	_kit(at, "glow").add_box(Vector3(0.22, 0.3, 0.22), Transform3D(basis, lamp), LAMP)
	small.add_box(Vector3(0.28, 0.06, 0.28), Transform3D(basis, lamp + Vector3(0, 0.18, 0)), DARK)
	# Dedans : une table, des bidons, la caisse du magot.
	var table := at + basis * Vector3(-1.4, 0, 0.9)
	table.y = map.height_at(table.x, table.z)
	small.add_box(Vector3(1.2, 0.08, 0.8), Transform3D(basis, table + Vector3(0, 0.75, 0)), PLANK)
	small.add_box(Vector3(1.0, 0.72, 0.6), Transform3D(basis, table + Vector3(0, 0.36, 0)), WOOD.darkened(0.25))
	for k in 3:
		var can := at + basis * Vector3(-2.2 + k * 0.45, 0, -1.4)
		can.y = map.height_at(can.x, can.z)
		small.add_cylinder(0.2, 0.2, 0.6, 8, Transform3D(Basis.IDENTITY, can + Vector3(0, 0.3, 0)), Color(0.15, 0.35, 0.2) if k != 1 else RED)
	small.add_box(Vector3(0.9, 0.6, 0.7), Transform3D(basis, stash + Vector3(0, 0.3, 0)), Color(0.45, 0.33, 0.18))
	var sign_at := at + basis * Vector3(-1.4, 0, -size.z * 0.5 - 0.1)
	sign_at.y = high + 1.7
	_label("FERMÉ", 0.24, Transform3D(Basis(Vector3.UP, float(shack["yaw"]) + PI), sign_at), RED, DARK, 30.0)
	_label("(surtout pour la police)", 0.1, Transform3D(Basis(Vector3.UP, float(shack["yaw"]) + PI), sign_at - Vector3(0, 0.24, 0)), WHITE, DARK, 18.0)


## Caisse de contrebande : planches en croix, « PLÁTANOS » au pochoir.
func _build_crate(box: IslandMap.Box) -> void:
	var kit := _kit(box.position, "small")
	var xf := box.transform()
	kit.add_box(box.size, xf, box.color)
	var h := box.size * 0.5
	var slat := box.color.darkened(0.3)
	for s: float in [-1.0, 1.0]:
		var face := xf.basis.z * s * (h.z + 0.02)
		DocksBuilder.beam(kit, xf * Vector3(-h.x + 0.08, -h.y + 0.08, 0) + face, xf * Vector3(h.x - 0.08, h.y - 0.08, 0) + face, 0.07, slat)
	_collide_box(box.size, xf, Surfaces.Type.WOOD)
	if box.position.y - map.height_at(box.position.x, box.position.z) < 0.1:
		var face := Transform3D(xf.basis * Basis(Vector3.UP, PI), xf * Vector3(0, 0.05, -h.z - 0.03))
		_label("PLÁTANOS", 0.16, face, Color(0.15, 0.12, 0.1), Color(0, 0, 0, 0), 25.0)


# --- Phare ------------------------------------------------------------------------

## Socle de pierre, fût à bandes blanches et rouges qui s'affine, galerie à
## garde-corps, lanterne (allumée la nuit), toit conique rouge.
func _build_lighthouse(at: Vector3) -> void:
	var kit := _kit(at, "big")
	var small := _kit(at, "small")
	var y := at.y - 0.6
	kit.add_cylinder(3.4, 3.2, 1.8, 10, Transform3D(Basis.IDENTITY, Vector3(at.x, y + 0.9, at.z)), STONE)
	_collide_box(Vector3(6.0, 1.8, 6.0), Transform3D(Basis.IDENTITY, Vector3(at.x, y + 0.9, at.z)), Surfaces.Type.CONCRETE)
	y += 1.8
	var h := Islet.LIGHTHOUSE_HEIGHT
	var band := h / BANDS
	for i in BANDS:
		var r0 := lerpf(Islet.LIGHTHOUSE_BASE, Islet.LIGHTHOUSE_TOP, float(i) / BANDS)
		var r1 := lerpf(Islet.LIGHTHOUSE_BASE, Islet.LIGHTHOUSE_TOP, float(i + 1) / BANDS)
		kit.add_cylinder(r0, r1, band, 14, Transform3D(Basis.IDENTITY, Vector3(at.x, y + band * (i + 0.5), at.z)), WHITE if i % 2 == 0 else RED, false)
	_collide_box(Vector3(3.6, h, 3.6), Transform3D(Basis.IDENTITY, Vector3(at.x, y + h * 0.5, at.z)), Surfaces.Type.CONCRETE)
	# Porte, côté crique (ouest), et deux hublots.
	kit.add_box(Vector3(0.2, 2.0, 1.0), Transform3D(Basis.IDENTITY, Vector3(at.x - Islet.LIGHTHOUSE_BASE + 0.02, y + 1.0, at.z)), DARK)
	for k in 2:
		var r := lerpf(Islet.LIGHTHOUSE_BASE, Islet.LIGHTHOUSE_TOP, (6.0 + k * 4.0) / h)
		kit.add_box(Vector3(0.2, 0.6, 0.45), Transform3D(Basis.IDENTITY, Vector3(at.x - r + 0.03, y + 6.0 + k * 4.0, at.z)), DARK)
	y += h
	# Galerie et garde-corps.
	kit.add_cylinder(2.4, 2.4, 0.3, 14, Transform3D(Basis.IDENTITY, Vector3(at.x, y + 0.15, at.z)), DARK)
	for k in 14:
		var a := TAU * k / 14.0
		var p := Vector3(at.x + cos(a) * 2.25, y + 0.3, at.z + sin(a) * 2.25)
		small.add_box(Vector3(0.06, 0.9, 0.06), Transform3D(Basis.IDENTITY, p + Vector3(0, 0.45, 0)), DARK)
		var q := Vector3(at.x + cos(a + TAU / 14.0) * 2.25, y + 1.2, at.z + sin(a + TAU / 14.0) * 2.25)
		DocksBuilder.beam(small, p + Vector3(0, 0.9, 0), q, 0.06, DARK)
	y += 0.3
	# Lanterne : la vitre jaune s'allume la nuit, montants noirs.
	_kit(at, "glow").add_cylinder(1.15, 1.15, 1.8, 10, Transform3D(Basis.IDENTITY, Vector3(at.x, y + 0.9, at.z)), LAMP)
	for k in 5:
		var a := TAU * k / 5.0
		kit.add_box(Vector3(0.1, 1.8, 0.1), Transform3D(Basis.IDENTITY, Vector3(at.x + cos(a) * 1.18, y + 0.9, at.z + sin(a) * 1.18)), DARK)
	y += 1.8
	kit.add_cylinder(1.5, 0.0, 1.3, 10, Transform3D(Basis.IDENTITY, Vector3(at.x, y + 0.65, at.z)), RED)
	small.add_cylinder(0.18, 0.18, 0.5, 6, Transform3D(Basis.IDENTITY, Vector3(at.x, y + 1.5, at.z)), DARK)
	_build_beam(Vector3(at.x, y - 0.9, at.z))


## Deux pinceaux opposés, chacun en croix (à plat et debout) pour avoir du
## volume de partout ; ils tournent dans le shader.
func _build_beam(center: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for dir: float in [-1.0, 1.0]:
		for upright: bool in [false, true]:
			var corners: Array[Vector3] = []
			for c: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1)]:
				var half := lerpf(BEAM_WIDTH.x, BEAM_WIDTH.y, c.x) * 0.5 * c.y
				var x := dir * c.x * BEAM_LENGTH
				# Un peu vers le bas au bout : il balaie la mer, pas le ciel.
				var drop := -c.x * 6.0
				corners.append(Vector3(x, drop + half, 0.0) if upright else Vector3(x, drop, half))
			var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uvs[i])
				st.add_vertex(corners[i])
	var material := ShaderMaterial.new()
	material.shader = BEAM_SHADER
	var beam := MeshInstance3D.new()
	beam.name = "Ilot_faisceau"
	beam.mesh = st.commit()
	beam.material_override = material
	beam.position = center
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Il tourne dans le shader : boîte englobante de tout le tour.
	beam.custom_aabb = AABB(Vector3(-BEAM_LENGTH, -8.0, -BEAM_LENGTH), Vector3(BEAM_LENGTH * 2.0, 16.0, BEAM_LENGTH * 2.0))
	beam.visibility_range_end = ranges["glow"]
	beam.add_to_group(IslandBuilder.STREET_LIGHTS)
	node.add_child(beam)
