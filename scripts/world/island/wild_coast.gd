class_name WildCoast
extends RefCounted
## La côte sauvage et les hauteurs, côté jeu (jalon « Relief ») :
## - `reserve()` avant les boutiques et la végétation : le pont, le toit de la
##   grotte, les miradors, les tremplins de falaise et leurs pistes d'élan ;
## - `place()` après le tout-terrain : la grotte marine et son magot, les
##   miradors (lieux nommés), les campements des criques, l'arche et les
##   aiguilles au large, les tremplins ajoutés à `IslandMap.jumps`.
## Données : `IslandMap.wild_coast` ; construction : WildCoastBuilder.
## Relief lui-même (falaises, criques, collines) : Relief.

const L := preload("res://scripts/world/island/island_layout.gd")
const G := preload("res://scripts/world/island/island_generator.gd")

## Tirages à part (palmiers des criques).
const SALT := 191

## La grotte : axe (x), entrée et fond (z : la mer est au nord), demi-largeur et
## hauteur de la voûte, demi-largeur du rocher qui la couvre.
const CAVE_X := 200.0
const CAVE_MOUTH := -1130.0
const CAVE_BACK := -1052.0
const CAVE_HALF := 13.5
const CAVE_HEIGHT := 10.0
const CAVE_ROOF_HALF := 27.0
## Plage au fond de la grotte : de là au fond, le sable monte doucement.
const CAVE_BEACH := -1073.0
const CAVE_SLOPE := 0.11
const CAVE_STASH := Vector2(203.0, -1059.0)
const STASH_MONEY := 2500
const STASH_FLAG := "grotte_trouvee"

## Miradors : id, nom (lieu du GPS), place (x, z), vers où l'on regarde,
## position du lieu nommé sur la route.
const LOOKOUTS := [
	{"id": &"cerro", "name": "Mirador del Cerro", "at": Vector2(822, -256), "look": Vector2(1, 0.25), "road": Vector2(806, -270)},
	{"id": &"loco", "name": "Cap Loco", "at": Vector2(-243, -1128), "look": Vector2(-0.35, -1), "road": Vector2(-222, -1106)},
	{"id": &"puente", "name": "Puente de la Calanque", "at": Vector2(-192, -978), "look": Vector2(1, -0.7), "road": Vector2(-192, -961)},
	{"id": &"brava", "name": "Punta Brava", "at": Vector2(1152, -690), "look": Vector2(0.9, -0.5), "road": Vector2(1127, -676)},
	{"id": &"este", "name": "Cap Este", "at": Vector2(1322, -146), "look": Vector2(1, 0.3), "road": Vector2(1308, -165)},
]
const LOOKOUT_RADIUS := 9.0

## Tremplins de falaise : lèvre (x, z), direction, longueur de l'élan dégagé
## (m), `sea` : on finit dans l'eau (sinon, de l'autre côté du ravin).
const CLIFF_JUMPS := [
	{"at": Vector2(-218, -1149), "dir": Vector2(4, -42), "run": 45.0, "sea": true},
	{"at": Vector2(1150, -742), "dir": Vector2(22, -62), "run": 50.0, "sea": true},
	{"at": Vector2(1348, -167), "dir": Vector2(82, -7), "run": 45.0, "sea": true},
	{"at": Vector2(527, -1138), "dir": Vector2(0, -1), "run": 55.0, "sea": true},
	{"at": Vector2(-139, -838), "dir": Vector2(-1, 0), "run": 80.0, "sea": false},
]
## Tremplin de falaise : largeur, hauteur de la lèvre, longueur (m).
const CLIFF_RAMP := Vector3(5.0, 2.4, 11.0)
## Vol au-dessus du ravin, longueur dégagée derrière (m).
const GAP_LANDING := 75.0

## Aiguilles de rocher au large : [centre, rayon, hauteur].
const STACKS := [
	[Vector2(-330, -1190), 7.0, 17.0], [Vector2(-312, -1204), 4.0, 9.0], [Vector2(96, -1168), 6.0, 14.0],
	[Vector2(330, -1140), 5.0, 11.0], [Vector2(724, -1100), 7.0, 19.0], [Vector2(742, -1112), 4.0, 8.0],
	[Vector2(905, -985), 6.0, 13.0], [Vector2(1105, -830), 7.0, 18.0], [Vector2(1240, -640), 6.0, 14.0],
	[Vector2(1385, -300), 7.0, 16.0], [Vector2(1398, -286), 3.5, 7.0], [Vector2(1350, 60), 5.0, 11.0],
]
## L'arche : on passe dessous en bateau (le long de X).
const ARCH_AT := Vector2(545, -1192)
const ARCH_DEPTH := 11.0
const ARCH_HALF := 8.5
const ARCH_HEIGHT := 11.0

## Criques habitées : [genre, place, vers où ça regarde].
const CAMPS := [
	[&"hippies", Vector2(-309, -988), Vector2(0, -1)],
	[&"epave", Vector2(400, -977), Vector2(0, -1)],
	[&"pecheurs", Vector2(868, -821), Vector2(0.3, -1)],
	[&"epave", Vector2(1016, -677), Vector2(0.2, -1)],
	[&"pecheurs", Vector2(1276, 60), Vector2(1, 0)],
]
const COVE_PALMS := 7

var gen: IslandGenerator
var map: IslandMap


## Sol de la grotte en `p` (NAN ailleurs) : une plage qui monte vers le fond.
static func cave_floor(p: Vector2) -> float:
	if absf(p.x - CAVE_X) > CAVE_HALF + 3.0 or p.y < CAVE_BEACH - 4.0 or p.y > CAVE_BACK:
		return NAN
	return (p.y - CAVE_BEACH) * CAVE_SLOPE


## Un point est-il dans la grotte (sous sa voûte) ?
static func in_cave(p: Vector3) -> bool:
	return absf(p.x - CAVE_X) < CAVE_HALF and p.z > CAVE_MOUTH and p.z < CAVE_BACK and p.y < CAVE_HEIGHT


func reserve(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	for bridge: Array in L.BRIDGES:
		_block(bridge[0], Vector2.RIGHT, Vector2(float(bridge[1]), 40.0))
	var mid := Vector2(CAVE_X, (CAVE_MOUTH + CAVE_BACK) * 0.5)
	_block(mid, Vector2.RIGHT, Vector2(CAVE_ROOF_HALF + 2.0, (CAVE_BACK - CAVE_MOUTH) * 0.5 + 6.0))
	for spot: Dictionary in LOOKOUTS:
		_block(spot["at"], Vector2.RIGHT, Vector2.ONE * LOOKOUT_RADIUS)
	for spec: Dictionary in CLIFF_JUMPS:
		var dir := (spec["dir"] as Vector2).normalized()
		var run: float = spec["run"]
		var ahead := 16.0 if spec["sea"] else GAP_LANDING
		_block((spec["at"] as Vector2) + dir * (ahead - run - CLIFF_RAMP.z) * 0.5, dir, Vector2((ahead + run + CLIFF_RAMP.z) * 0.5, 4.5))
	for camp: Array in CAMPS:
		_block(camp[1], Vector2.RIGHT, Vector2(7.0, 7.0))


## Réserve les cases libres d'un rectangle (jamais celles des routes).
func _block(center: Vector2, u: Vector2, half: Vector2) -> void:
	for q in gen._rect_points(center, u, half, 1.0):
		var k := gen._occ_index(q)
		if k >= 0 and gen._occ[k] == 0:
			gen._occ[k] = G.OCC_SOLID


func place(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	var data := {}
	data["cave"] = {"position": Vector3(CAVE_X, 0.0, CAVE_MOUTH), "stash": _on_ground(CAVE_STASH)}
	var lookouts: Array[Dictionary] = []
	for spec: Dictionary in LOOKOUTS:
		var look := (spec["look"] as Vector2).normalized()
		var road: Vector2 = spec["road"]
		var yaw := atan2(-look.x, -look.y)
		lookouts.append({"id": spec["id"], "name": spec["name"], "position": _on_ground(spec["at"]), "yaw": yaw})
		map.landmarks.append({"name": spec["name"],
				"position": Vector3(road.x, map.height_at(road.x, road.y) + G.ROAD_SINK + 0.3, road.y), "yaw": yaw})
	data["lookouts"] = lookouts
	var camps: Array[Dictionary] = []
	for camp: Array in CAMPS:
		var look: Vector2 = camp[2]
		camps.append({"kind": camp[0], "position": _on_ground(camp[1]), "yaw": atan2(-look.x, -look.y)})
	data["camps"] = camps
	map.wild_coast = data
	_place_jumps()
	_place_palms()


func _on_ground(p: Vector2) -> Vector3:
	return Vector3(p.x, map.height_at(p.x, p.y), p.y)


func _place_jumps() -> void:
	for spec: Dictionary in CLIFF_JUMPS:
		var lip: Vector2 = spec["at"]
		var f := (spec["dir"] as Vector2).normalized()
		var side := Vector2(-f.y, f.x) * CLIFF_RAMP.x * 0.5
		var back := lip - f * CLIFF_RAMP.z
		var jump := IslandMap.Jump.new()
		jump.forward = Vector3(f.x, 0.0, f.y)
		jump.width = CLIFF_RAMP.x
		jump.height = CLIFF_RAMP.y
		jump.length = CLIFF_RAMP.z
		# Une lèvre droite, à la hauteur du plus haut des deux coins ; au pied,
		# le bois suit le terrain.
		var ground := PackedFloat32Array()
		for q: Vector2 in [back - side, back + side, lip - side, lip + side]:
			ground.append(map.height_at(q.x, q.y))
		# Au bord d'une falaise le sol plonge déjà : la rampe monte depuis son pied.
		var base := (ground[0] + ground[1]) * 0.5
		ground[2] = base
		ground[3] = base
		jump.ground = ground
		jump.position = Vector3(lip.x, base + jump.height, lip.y)
		jump.zone_index = map.zone_index_at(back.x, back.y)
		jump.cliff = true
		jump.sea = spec["sea"]
		map.jumps.append(jump)


## Quelques palmiers dans chaque crique de sable, au-dessus de la laisse de mer.
func _place_palms() -> void:
	var rng := RandomNumberGenerator.new()
	for c in Relief.COVES.size():
		rng.seed = G.local_seed(SALT, c)
		var center: Vector2 = Relief.COVES[c][0]
		var placed := 0
		for attempt in 60:
			if placed >= COVE_PALMS:
				break
			var p := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 38.0)
			var h := map.height_at(p.x, p.y)
			var k := gen._occ_index(p)
			var tilt := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.05, 0.3))
			var size := rng.randf_range(0.8, 1.25)
			if h < 0.9 or h > 5.0 or k < 0 or gen._occ[k] != 0 or map.coast_distance_at(p.x, p.y) < 4.0:
				continue
			gen._mark_disc(p, 1.5)
			map.palms.append(Transform3D(tilt * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * size), Vector3(p.x, h - 0.2, p.y)))
			placed += 1
