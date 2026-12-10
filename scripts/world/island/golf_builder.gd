class_name GolfBuilder
extends PartsBuilder
## Maillages et collisions du golf du Flamant Rose (voir GolfCourse), par
## partie (voir PartsBuilder) :
## - « ground » : greens, avant-greens, départs, bunkers ;
## - « big » : club-house ;
## - « small » : drapeaux, plots de départ, sacs, bancs, panneaux ;
## - « glow » : fenêtres et enseigne du club-house.

const GREEN := Color(0.16, 0.66, 0.14)
const FRINGE := Color(0.13, 0.48, 0.1)
const TEE := Color(0.18, 0.6, 0.13)
const SAND := Color(0.95, 0.88, 0.68)
const SAND_LIP := Color(0.8, 0.72, 0.5)
const WHITE := Color(0.96, 0.96, 0.94)
const PINK := Color(1.0, 0.1, 0.4)
const PINK_WALL := Color(1.0, 0.36, 0.46)
const DARK := Color(0.07, 0.07, 0.08)
const GLASS := Color(0.12, 0.2, 0.26)
const LAMP := Color(1.0, 0.84, 0.6)
const WOOD := Color(0.55, 0.38, 0.24)
const RED := Color(0.85, 0.12, 0.1)
const BAG_COLORS := [Color(0.1, 0.2, 0.55), Color(0.75, 0.1, 0.12), Color(0.95, 0.95, 0.9), Color(0.1, 0.45, 0.25)]
## Flamant rose (en plastique ou en statue) : corps, pattes et bec.
const FLAMINGO := Color(0.98, 0.45, 0.62)
const FLAMINGO_LEGS := Color(0.85, 0.35, 0.45)


static func build(builder: IslandBuilder) -> void:
	if builder.map.golf.is_empty():
		return
	GolfBuilder.new()._run(builder)


func _run(builder: IslandBuilder) -> void:
	_start(builder, "Golf")
	for hole: Dictionary in map.golf["holes"]:
		_build_hole(hole)
	_build_clubhouse(map.golf["clubhouse"])
	_finish()


# --- Trous ---------------------------------------------------------------------------

func _build_hole(hole: Dictionary) -> void:
	var green: Vector3 = hole["green"]
	var g2 := Vector2(green.x, green.z)
	var ground := _kit(green, "ground")
	var r := GolfCourse.GREEN_RADIUS
	var fringe := (r + GolfCourse.FRINGE) / r
	_patch(ground, g2, Vector2(r, r), 0.0, [0.0, 0.4, 0.75, 1.0, fringe], [GREEN, GREEN, GREEN, FRINGE], 28)
	for bunker: Dictionary in hole["bunkers"]:
		var at: Vector3 = bunker["position"]
		_patch(_kit(at, "ground"), Vector2(at.x, at.z), bunker["size"], bunker["yaw"],
				[0.0, 0.55, 1.0, 1.15], [SAND, SAND, SAND_LIP], 20, LIFT * 1.2)
	_build_flag(hole)
	_build_tee(hole)


## Trou (disque noir), mât blanc et fanion rose.
func _build_flag(hole: Dictionary) -> void:
	var flag: Vector3 = hole["flag"]
	var kit := _kit(flag)
	_patch(_kit(flag, "ground"), Vector2(flag.x, flag.z), Vector2(0.18, 0.18), 0.0, [0.0, 1.0], [DARK], 10, LIFT * 1.5)
	kit.add_cylinder(0.03, 0.03, 2.6, 6, Transform3D(Basis.IDENTITY, flag + Vector3(0, 1.3, 0)), WHITE)
	var top := flag + Vector3(0, 2.58, 0)
	# Le fanion flotte dans le vent de la mer (vers l'ouest).
	var tip := top + Vector3(-1.1, -0.3, 0.15)
	var low := top + Vector3(0, -0.7, 0)
	kit.add_triangle(top, tip, low, PINK)
	kit.add_triangle(top, low, tip, PINK)


## Aire de départ, plots, panneau du trou, banc et sac de golf.
func _build_tee(hole: Dictionary) -> void:
	var tee: Vector3 = hole["tee"]
	var xf := Transform3D(Basis(Vector3.UP, hole["tee_yaw"]), tee)
	_flat_rect(_kit(tee, "ground"), xf, GolfCourse.TEE_SIZE, TEE)
	var kit := _kit(tee)
	for side: float in [-1.0, 1.0]:
		var at := xf * Vector3(side * 2.0, 0.0, -1.0)
		at.y = map.height_at(at.x, at.z) + 0.1
		kit.add_cylinder(0.12, 0.12, 0.2, 6, Transform3D(Basis.IDENTITY, at), RED)
	# Panneau : poteau et planche, au coin arrière gauche.
	var post := xf * Vector3(-4.2, 0.0, 2.0)
	post.y = map.height_at(post.x, post.z)
	var sign_xf := Transform3D(xf.basis, post)
	_box(kit, sign_xf, Vector3(0.1, 1.3, 0.1), Vector3(0, 0.65, 0), WOOD)
	_box(kit, sign_xf, Vector3(1.1, 0.7, 0.06), Vector3(0, 1.35, 0), Color(0.1, 0.35, 0.18))
	var text := "TROU %d\nPAR %d · %d m" % [hole["number"], hole["par"], roundi(hole["length"])]
	# Lisible en arrivant derrière le départ (face +Z) : le Label3D regarde +Z.
	_label(text, 0.18, Transform3D(xf.basis, sign_xf * Vector3(0, 1.35, 0.04)), WHITE, DARK)
	# Banc, au coin arrière droit, face au trou.
	var bench := xf * Vector3(4.6, 0.0, 2.2)
	bench.y = map.height_at(bench.x, bench.z)
	var bench_xf := Transform3D(xf.basis, bench)
	_box(kit, bench_xf, Vector3(1.6, 0.08, 0.45), Vector3(0, 0.45, 0), WOOD)
	_box(kit, bench_xf, Vector3(1.6, 0.4, 0.06), Vector3(0, 0.7, 0.2), WOOD)
	for x: float in [-0.7, 0.7]:
		_box(kit, bench_xf, Vector3(0.08, 0.45, 0.4), Vector3(x, 0.22, 0), DARK)
	_collide_box(Vector3(1.6, 0.9, 0.5), Transform3D(xf.basis, bench_xf * Vector3(0, 0.45, 0.05)), Surfaces.Type.WOOD)
	# Le sac du golfeur, posé contre ses pieds.
	var bag := xf * Vector3(1.7, 0.0, 0.6)
	bag.y = map.height_at(bag.x, bag.z)
	var color: Color = BAG_COLORS[int(hole["number"]) % BAG_COLORS.size()]
	var tilt := Basis(xf.basis.z, 0.25) * xf.basis
	kit.add_cylinder(0.14, 0.13, 0.9, 8, Transform3D(tilt, bag + tilt * Vector3(0, 0.45, 0)), color)
	for k in 3:
		var head := bag + tilt * Vector3((k - 1) * 0.06, 1.0 + k * 0.03, 0.03)
		kit.add_box(Vector3(0.05, 0.08, 0.1), Transform3D(tilt, head), Color(0.75, 0.75, 0.78))


# --- Club-house ----------------------------------------------------------------------

## Club-house rose à deux étages, face à l'avenue (−Z) : porche à colonnes,
## enseigne, terrasse côté parcours (+Z), flamant rose géant devant.
func _build_clubhouse(house: Dictionary) -> void:
	var at: Vector3 = house["position"]
	var size: Vector3 = house["size"]
	var xf := Transform3D(Basis(Vector3.UP, house["yaw"]), at)
	var kit := _kit(at, "big")
	var glow := _kit(at, "glow")
	var small := _kit(at)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	# Socle (rattrape la pente), murs, corniche et toit-terrasse.
	_box(kit, xf, Vector3(size.x + 0.4, 1.0, size.z + 0.4), Vector3(0, -0.35, 0), WHITE)
	_box(kit, xf, Vector3(size.x, size.y, size.z), Vector3(0, size.y * 0.5, 0), PINK_WALL)
	_box(kit, xf, Vector3(size.x + 1.2, 0.4, size.z + 1.2), Vector3(0, size.y + 0.2, 0), WHITE)
	_box(kit, xf, Vector3(size.x - 6.0, 1.6, size.z - 5.0), Vector3(0, size.y + 1.2, 0), PINK_WALL)
	_box(kit, xf, Vector3(size.x, 0.25, size.z + 0.1), Vector3(0, 3.4, 0), WHITE)
	_collide_box(Vector3(size.x, size.y + 1.0, size.z), Transform3D(xf.basis, xf * Vector3(0, size.y * 0.5 - 0.5, 0)))
	# Fenêtres des deux étages, devant et derrière (allumées la nuit).
	for face: float in [-1.0, 1.0]:
		var z := face * (hz + 0.03)
		var x := -hx + 2.0
		while x < hx - 1.5:
			for y: float in [1.8, 5.2]:
				if face < 0.0 and absf(x) < 3.0 and y < 3.0:
					continue
				_box(glow if y > 3.0 else kit, xf, Vector3(1.4, 1.5, 0.06), Vector3(x, y, z), LAMP if y > 3.0 else GLASS)
			x += 3.0
	# Porche : auvent sur quatre colonnes, porte vitrée.
	_box(kit, xf, Vector3(8.0, 0.3, 3.6), Vector3(0, 3.6, -hz - 1.8), WHITE)
	for x: float in [-3.6, -1.2, 1.2, 3.6]:
		_box(kit, xf, Vector3(0.35, 3.6, 0.35), Vector3(x, 1.8, -hz - 3.3), WHITE)
		_collide_box(Vector3(0.35, 3.6, 0.35), Transform3D(xf.basis, xf * Vector3(x, 1.8, -hz - 3.3)))
	_box(glow, xf, Vector3(2.4, 2.6, 0.06), Vector3(0, 1.3, -hz - 0.04), LAMP)
	_box(kit, xf, Vector3(0.12, 2.6, 0.1), Vector3(0, 1.3, -hz - 0.1), WHITE)
	# Enseignes : le nom au néon rose sur l'auvent, CLUB HOUSE en haut.
	var flip := Basis(Vector3.UP, PI)
	_label("GOLF DU FLAMANT ROSE", 0.55, Transform3D(xf.basis * flip, xf * Vector3(0, 3.6, -hz - 3.64)),
			Color(1.0, 0.55, 0.75), Color(0.35, 0.02, 0.15), 260.0)
	_label("CLUB HOUSE", 1.1, Transform3D(xf.basis * flip, xf * Vector3(0, size.y - 1.0, -hz - 0.08)),
			WHITE, Color(0.55, 0.15, 0.3), 400.0)
	_box(glow, xf, Vector3(7.6, 0.08, 0.08), Vector3(0, 3.3, -hz - 3.62), PINK)
	# Terrasse côté parcours : plancher, tables et parasols rose et blanc.
	_box(kit, xf, Vector3(size.x - 2.0, 0.3, 6.0), Vector3(0, 0.15, hz + 3.0), WOOD)
	_collide_box(Vector3(size.x - 2.0, 0.3, 6.0), Transform3D(xf.basis, xf * Vector3(0, 0.15, hz + 3.0)), Surfaces.Type.WOOD)
	for x: float in [-6.0, 0.0, 6.0]:
		var table := xf * Vector3(x, 0.3, hz + 3.2)
		small.add_cylinder(0.5, 0.5, 0.06, 10, Transform3D(xf.basis, table + Vector3(0, 0.72, 0)), WHITE)
		small.add_cylinder(0.04, 0.04, 2.3, 6, Transform3D(xf.basis, table + Vector3(0, 1.15, 0)), WHITE)
		kit.add_cylinder(1.6, 0.05, 0.5, 8, Transform3D(xf.basis, table + Vector3(0, 2.35, 0)), PINK if x == 0.0 else WHITE)
	# Le flamant rose géant, sur son socle, devant le porche.
	var statue := Transform3D(xf.basis * Basis(Vector3.UP, 0.6), xf * Vector3(-7.5, 0.0, -hz - 5.0))
	_box(kit, statue, Vector3(1.4, 0.8, 1.4), Vector3(0, 0.4, 0), WHITE)
	_collide_box(Vector3(1.4, 0.8, 1.4), Transform3D(statue.basis, statue * Vector3(0, 0.4, 0)))
	flamingo(kit, Transform3D(statue.basis, statue * Vector3(0, 0.8, 0)), 3.2)


## Flamant rose (pelouses des Palmiers, statue du golf) : environ 0,9 m de
## haut à l'échelle 1, sur ses deux pattes, le bec vers −Z.
static func flamingo(kit: MeshKit, xf: Transform3D, scale := 1.0) -> void:
	var s := Transform3D(xf.basis.scaled(Vector3.ONE * scale), xf.origin)
	for x: float in [-0.04, 0.04]:
		_box(kit, s, Vector3(0.018, 0.48, 0.018), Vector3(x, 0.24, 0.02), FLAMINGO_LEGS)
	var body := Transform3D(s.basis * Basis(Vector3.RIGHT, -0.25), s * Vector3(0, 0.56, 0.04))
	_box(kit, body, Vector3(0.16, 0.15, 0.32), Vector3.ZERO, FLAMINGO)
	_box(kit, body, Vector3(0.1, 0.08, 0.12), Vector3(0, 0.03, 0.2), FLAMINGO)
	var neck := Transform3D(s.basis * Basis(Vector3.RIGHT, 0.35), s * Vector3(0, 0.72, -0.12))
	_box(kit, neck, Vector3(0.045, 0.28, 0.045), Vector3.ZERO, FLAMINGO)
	_box(kit, s, Vector3(0.07, 0.07, 0.1), Vector3(0, 0.88, -0.18), FLAMINGO)
	var beak := Transform3D(s.basis * Basis(Vector3.RIGHT, -0.6), s * Vector3(0, 0.86, -0.26))
	_box(kit, beak, Vector3(0.03, 0.03, 0.09), Vector3.ZERO, Color(0.1, 0.1, 0.1))
