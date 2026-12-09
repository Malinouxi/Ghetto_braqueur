class_name VillasBuilder
extends PartsBuilder
## Maillages et collisions des villas des Hauts et des pavillons des Palmiers
## (voir Villas), par partie (voir PartsBuilder) :
## - « ground » : piscines (margelle et parois) ;
## - « small » : transats, échelles, bouées, piliers et battants des portails,
##   boîtes aux lettres, flamants en plastique ;
## - « glow » : l'eau des piscines et les lanternes des piliers (la nuit).

const STONE := Color(0.95, 0.93, 0.88)
const WATER := Color(0.04, 0.5, 0.72)
const CHROME := Color(0.78, 0.8, 0.83)
const IRON := Color(0.08, 0.08, 0.09)
const GOLD := Color(0.88, 0.7, 0.24)
const LANTERN := Color(1.0, 0.86, 0.55)
const WHITE := Color(0.96, 0.96, 0.94)
## Matelas des transats, un jeu de couleurs par villa. Non typé exprès.
const MATTRESSES := [Color(0.15, 0.35, 0.75), Color(0.98, 0.45, 0.62), Color(1.0, 0.85, 0.25),
		Color(0.2, 0.7, 0.6), Color(0.95, 0.95, 0.92)]
const FLOAT_CHANCE := 0.5
const SIGN_TEXT := "PROPIEDAD PRIVADA\nRESPUESTA ARMADA"
## Boîtes aux lettres des pavillons. Non typé exprès.
const MAILBOXES := [Color(0.75, 0.77, 0.8), Color(0.08, 0.08, 0.1), Color(0.12, 0.3, 0.7),
		Color(0.85, 0.85, 0.82), Color(0.2, 0.45, 0.25)]


static func build(builder: IslandBuilder) -> void:
	if builder.map.villas.is_empty() and builder.map.pavilions.is_empty():
		return
	VillasBuilder.new()._run(builder)


func _run(builder: IslandBuilder) -> void:
	_start(builder, "Villas")
	for villa: Dictionary in map.villas:
		var rng := RandomNumberGenerator.new()
		var gate: Transform3D = villa["gate"]
		rng.seed = IslandGenerator.spot_seed(Villas.SALT, gate.origin, 1)
		_build_gate(villa, map.gardens[villa["garden"]])
		if villa.has("pool"):
			_build_pool(villa, rng)
		var mattress: Color = MATTRESSES[rng.randi() % MATTRESSES.size()]
		for lounger: Transform3D in villa["loungers"]:
			_build_lounger(lounger, mattress)
	for pavilion: Dictionary in map.pavilions:
		if pavilion.has("mailbox"):
			var xf: Transform3D = pavilion["mailbox"]
			_build_mailbox(xf, MAILBOXES[absi(IslandGenerator.spot_seed(Villas.SALT, xf.origin, 2)) % MAILBOXES.size()])
		for flamingo: Transform3D in pavilion["flamingos"]:
			GolfBuilder.flamingo(_kit(flamingo.origin), flamingo, Villas.FLAMINGO_SCALE)
	_finish()


# --- Piscine ---------------------------------------------------------------------

## Bassin : margelle et parois en pierre jusque sous le terrain, eau turquoise
## (éclairée la nuit), échelle chromée, parfois une bouée flamant rose.
func _build_pool(villa: Dictionary, rng: RandomNumberGenerator) -> void:
	var xf: Transform3D = villa["pool"]
	var size: Vector2 = villa["pool_size"]
	var depth: float = xf.origin.y - float(villa["pool_bottom"])
	var kit := _kit(xf.origin, "ground")
	var rim := 0.5
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	for face: float in [-1.0, 1.0]:
		_box(kit, xf, Vector3(size.x + rim * 2.0, depth, rim), Vector3(0, -depth * 0.5, face * (hz + rim * 0.5)), STONE)
		_box(kit, xf, Vector3(rim, depth, size.y), Vector3(face * (hx + rim * 0.5), -depth * 0.5, 0), STONE)
	var y := -Villas.WATER_BELOW_RIM
	var a := xf * Vector3(-hx, y, -hz)
	var b2 := xf * Vector3(hx, y, -hz)
	var c := xf * Vector3(hx, y, hz)
	var d := xf * Vector3(-hx, y, hz)
	var glow := _kit(xf.origin, "glow")
	if (d - a).cross(b2 - a).y > 0.0:
		glow.add_quad(a, b2, c, d, WATER)
	else:
		glow.add_quad(a, d, c, b2, WATER)
	# Échelle au bout de la piscine, côté maison.
	var small := _kit(xf.origin)
	for x: float in [-0.25, 0.25]:
		var foot := xf * Vector3(hx - 0.8 + x, -0.45, -hz + 0.12)
		small.add_cylinder(0.025, 0.025, 1.2, 6, Transform3D(xf.basis, foot + Vector3(0, 0.6, 0)), CHROME)
		_box(small, xf, Vector3(0.05, 0.05, 0.35), Vector3(hx - 0.8 + x, 0.72, -hz - 0.05), CHROME)
	if rng.randf() < FLOAT_CHANCE:
		var at := Vector3(rng.randf_range(-hx + 1.2, hx - 1.2), y, rng.randf_range(-hz + 1.0, hz - 1.0))
		var spin := Basis(Vector3.UP, rng.randf() * TAU)
		var ring := Transform3D(xf.basis * spin, xf * at)
		small.add_cylinder(0.55, 0.55, 0.2, 12, Transform3D(ring.basis, ring.origin + Vector3(0, 0.04, 0)),
				GolfBuilder.FLAMINGO)
		GolfBuilder.flamingo(small, Transform3D(ring.basis, ring * Vector3(0, 0.0, 0.25)), 0.9)


## Transat : pieds, matelas et coussin (la tête en +Z).
func _build_lounger(xf: Transform3D, mattress: Color) -> void:
	var kit := _kit(xf.origin)
	var w := Villas.LOUNGER.x
	var l := Villas.LOUNGER.y
	var top := Villas.LOUNGER_HEIGHT
	_box(kit, xf, Vector3(w, 0.06, l), Vector3(0, top - 0.1, 0), WHITE)
	_box(kit, xf, Vector3(w - 0.06, 0.07, l - 0.06), Vector3(0, top - 0.035, 0), mattress)
	_box(kit, xf, Vector3(w - 0.2, 0.06, 0.28), Vector3(0, top + 0.03, l * 0.5 - 0.22), WHITE)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_box(kit, xf, Vector3(0.05, top - 0.1, 0.05), Vector3(x * (w * 0.5 - 0.05), (top - 0.1) * 0.5, z * (l * 0.5 - 0.08)), WHITE)


## Boîte aux lettres américaine sur son poteau, drapeau rouge levé (du
## courrier : des factures).
func _build_mailbox(xf: Transform3D, color: Color) -> void:
	var kit := _kit(xf.origin)
	_box(kit, xf, Vector3(0.08, 1.05, 0.08), Vector3(0, 0.52, 0), WHITE)
	_box(kit, xf, Vector3(0.24, 0.22, 0.46), Vector3(0, 1.15, 0.05), color)
	_box(kit, xf, Vector3(0.2, 0.06, 0.44), Vector3(0, 1.28, 0.05), color)
	_box(kit, xf, Vector3(0.02, 0.18, 0.05), Vector3(0.13, 1.33, -0.05), Color(0.9, 0.1, 0.08))


# --- Portail -----------------------------------------------------------------------

## Deux piliers à lanterne et deux battants en fer forgé ouverts vers le jardin
## (à pointes dorées) ; une plaque de mise en garde chez ceux qui ont un vigile.
func _build_gate(villa: Dictionary, garden: IslandMap.Garden) -> void:
	var xf: Transform3D = villa["gate"]
	var kit := _kit(xf.origin)
	var glow := _kit(xf.origin, "glow")
	var height := garden.wall_height + Villas.PILLAR_ABOVE_WALL
	var half := StreetInfra.GATE * 0.5
	var p := Villas.PILLAR
	for side: float in [-1.0, 1.0]:
		var at := xf * Vector3(side * (half + p * 0.5), 0.0, 0.0)
		at.y = map.height_at(at.x, at.z)
		var pillar := Transform3D(xf.basis, at)
		_box(kit, pillar, Vector3(p, height + 0.3, p), Vector3(0, (height - 0.3) * 0.5, 0), garden.wall_color)
		_box(kit, pillar, Vector3(p + 0.1, 0.1, p + 0.1), Vector3(0, height + 0.05, 0), WHITE)
		_box(glow, pillar, Vector3(0.22, 0.28, 0.22), Vector3(0, height + 0.24, 0), LANTERN)
		_box(kit, pillar, Vector3(0.28, 0.05, 0.28), Vector3(0, height + 0.41, 0), IRON)
		_collide_box(Vector3(p, height, p), Transform3D(xf.basis, pillar * Vector3(0, height * 0.5, 0)))
		# Battant ouvert : charnière contre le pilier, tourné vers le jardin (−Z).
		var hinge := xf * Vector3(side * half, 0.0, 0.0)
		hinge.y = map.height_at(hinge.x, hinge.z)
		var turn := Villas.LEAF_OPEN if side < 0.0 else PI - Villas.LEAF_OPEN
		_build_leaf(kit, Transform3D(xf.basis * Basis(Vector3.UP, turn), hinge), half)
	if villa.has("guard"):
		var side := -1.0 if (xf.affine_inverse() * (villa["guard"] as Vector3)).x < 0.0 else 1.0
		var at := xf * Vector3(side * (half + p * 0.5), 0.0, p * 0.5 + 0.02)
		at.y = map.height_at(at.x, at.z) + 1.25
		var plate := Transform3D(xf.basis, at)
		_box(kit, plate, Vector3(0.36, 0.26, 0.02), Vector3.ZERO, Color(0.75, 0.1, 0.08))
		_label(SIGN_TEXT, 0.05, Transform3D(xf.basis, plate * Vector3(0, 0, 0.015)), WHITE, IRON, 30.0)


## Battant de `width` m le long de son X local : traverses, barreaux, pointes.
func _build_leaf(kit: MeshKit, xf: Transform3D, width: float) -> void:
	for y: float in [0.2, 1.0, 1.5]:
		_box(kit, xf, Vector3(width, 0.05, 0.04), Vector3(width * 0.5, y, 0), IRON)
	var bars := 5
	for k in bars:
		var x := (float(k) + 0.5) * width / bars
		_box(kit, xf, Vector3(0.025, 1.45, 0.025), Vector3(x, 0.88, 0), IRON)
		_box(kit, xf, Vector3(0.05, 0.1, 0.05), Vector3(x, 1.65, 0), GOLD)
