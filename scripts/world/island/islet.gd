class_name Islet
extends RefCounted
## L'Îlot des Contrebandiers (J7), au large du sud-est : une colline coiffée
## d'un phare (allumé la nuit), une crique à l'ouest avec un ponton en bois où
## mouille le hors-bord noir des contrebandiers (Moorings), leur cabane et
## leurs caisses de « bananes » sur la plage, trois gardes armés (SiteGuards)
## et le magot (Pickups.place_stash) dans la cabane.
##
## Relief : `hill_height` (ajouté par IslandGenerator._compute_heights) ;
## la crique est une encoche du polygone de l'îlot (IslandLayout.COAST).
## Données : IslandMap.islet ; construit par IsletBuilder. Dernière passe du
## générateur, tirages au sel SALT : rien ne bouge ailleurs.

const L := preload("res://scripts/world/island/island_layout.gd")

const SALT := 137
const LANDMARK := "Îlot des Contrebandiers"
## Ponton : largeur, dessus au-dessus de la mer, longueur au-delà du rivage (m).
const JETTY_WIDTH := 2.4
const JETTY_DECK := 0.8
const JETTY_REACH := 24.0
## Le hors-bord des contrebandiers, le long du ponton (côté +Z), proue au large.
const BOAT := "cigarro_veloz"
const BOAT_PAINT := Color(0.06, 0.06, 0.07)
## Cabane (comme celle de l'ermite, WildsBuilder) : au nord du ponton.
const SHACK_SIZE := Vector3(5.5, 2.5, 4.0)
const SHACK_FROM_JETTY := Vector2(5.0, -11.0)
## Caisse du magot, dans la cabane (repère de la cabane).
const SHACK_STASH := Vector3(1.4, 0.0, 1.0)
const STASH_FLAG := "ilot_magot"
const STASH_MONEY := 2500
## Phare : hauteur du fût, rayon à la base et au sommet (m).
const LIGHTHOUSE_HEIGHT := 15.0
const LIGHTHOUSE_BASE := 2.3
const LIGHTHOUSE_TOP := 1.6
## Caisses de contrebande empilées entre la cabane et le ponton.
const CRATE := Vector3(1.2, 0.9, 1.0)
## Cocotiers autour de la crique : combien, et la place qu'on leur laisse.
const PALMS := 10
const CLEARING := 9.0

var map: IslandMap
var _rng := RandomNumberGenerator.new()


## Colline du phare : un dôme avec un plateau au sommet.
static func hill_height(p: Vector2) -> float:
	var r := p.distance_to(L.ISLET_HILL)
	if r >= L.ISLET_HILL_RADIUS:
		return 0.0
	return L.ISLET_HILL_HEIGHT * smoothstep(L.ISLET_HILL_RADIUS, L.ISLET_HILL_TOP, r)


func place(gen: IslandGenerator) -> void:
	map = gen.map
	var islet := {}
	if not _place_jetty(islet):
		return
	_place_shack(islet)
	_place_crates(islet)
	_place_lighthouse(islet)
	_place_guards(islet)
	_place_palms(islet)
	map.islet = islet
	var root: Vector3 = islet["jetty"]["from"]
	var look := L.ISLET_HILL - Vector2(root.x, root.z)
	map.landmarks.append({
		"name": LANDMARK,
		"position": Vector3(root.x + 3.0, map.height_at(root.x + 3.0, root.z) + IslandGenerator.ROAD_SINK + 0.3, root.z),
		"yaw": atan2(-look.x, -look.y),
	})


## Le ponton part du fond de la crique vers l'ouest, là où le sable arrive à
## hauteur de son dessus ; le hors-bord mouille à côté.
func _place_jetty(islet: Dictionary) -> bool:
	var dir := Vector2(-1.0, 0.0)
	var start := L.ISLET_COVE - dir * 30.0
	var land_end := Vector2.INF
	for i in 120:
		var q := start + dir * (i * 0.5)
		if map.height_at(q.x, q.y) <= JETTY_DECK - 0.05:
			land_end = q
			break
	if land_end == Vector2.INF:
		return false
	var edge := land_end
	for i in 120:
		var q := land_end + dir * (i * 0.5)
		edge = q
		if map.height_at(q.x, q.y) < 0.0:
			break
	var sea_end := edge + dir * JETTY_REACH
	var out := Vector3(dir.x, 0.0, dir.y)
	# Assez bas pour qu'on s'y hisse depuis l'eau (Player.HOIST_HEIGHT) : pas d'échelle.
	islet["jetty"] = {"from": Vector3(land_end.x, JETTY_DECK, land_end.y),
			"to": Vector3(sea_end.x, JETTY_DECK, sea_end.y), "width": JETTY_WIDTH}
	var boat := sea_end - dir * 8.0 + Vector2(0.0, 1.0) * (JETTY_WIDTH * 0.5 + 1.8)
	islet["boat"] = {"position": Vector3(boat.x, 0.0, boat.y), "yaw": atan2(-out.x, -out.z), "file": BOAT}
	return true


## La cabane, porte (−Z local) tournée vers le ponton, sur le sable sec.
func _place_shack(islet: Dictionary) -> void:
	var root: Vector3 = islet["jetty"]["from"]
	var at := Vector2(root.x, root.z) + SHACK_FROM_JETTY
	# Assez haut pour ne pas avoir les pieds dans l'eau : on recule vers l'est.
	for i in 30:
		if map.height_at(at.x, at.y) > 1.0:
			break
		at.x += 1.0
	var yaw := PI
	islet["shack"] = {"position": Vector3(at.x, map.height_at(at.x, at.y), at.y), "yaw": yaw}
	var stash := Vector3(at.x, 0.0, at.y) + Basis(Vector3.UP, yaw) * SHACK_STASH
	stash.y = map.height_at(stash.x, stash.z)
	islet["stash"] = stash


## Piles de caisses entre la cabane et le ponton (deux de haut au plus).
func _place_crates(islet: Dictionary) -> void:
	var root: Vector3 = islet["jetty"]["from"]
	var shack: Vector3 = islet["shack"]["position"]
	var center := Vector2(root.x, root.z).lerp(Vector2(shack.x, shack.z), 0.5) + Vector2(3.5, 0.0)
	_rng.seed = IslandGenerator.spot_seed(SALT, Vector3(center.x, 0.0, center.y))
	var crates: Array[IslandMap.Box] = []
	for i in 5:
		var spot := center + Vector2((i % 3) * 1.4, (i / 3) * 1.3)
		var height := 2 if _rng.randf() < 0.5 else 1
		var yaw := _rng.randf_range(-0.15, 0.15)
		for level in height:
			var box := IslandMap.Box.new()
			box.kind = &"caisse"
			box.size = CRATE
			box.yaw = yaw + _rng.randf_range(-0.05, 0.05)
			box.position = Vector3(spot.x, map.height_at(spot.x, spot.y) + level * CRATE.y, spot.y)
			box.color = Color(0.62, 0.48, 0.3).darkened(_rng.randf_range(0.0, 0.25))
			crates.append(box)
	islet["crates"] = crates


func _place_lighthouse(islet: Dictionary) -> void:
	var top := L.ISLET_HILL
	islet["lighthouse"] = {"position": Vector3(top.x, map.height_at(top.x, top.y), top.y)}


## Trois gardes : au pied du ponton, devant la cabane, près des caisses ;
## ils regardent vers l'entrée de la crique.
func _place_guards(islet: Dictionary) -> void:
	var root: Vector3 = islet["jetty"]["from"]
	var shack: Vector3 = islet["shack"]["position"]
	var crates: Array[IslandMap.Box] = islet["crates"]
	var posts := [root + Vector3(2.5, 0.0, 2.6), shack + Vector3(-1.0, 0.0, 4.0),
			crates[0].position + Vector3(-1.5, 0.0, -1.6)]
	var guards: Array[Vector3] = []
	var headings: Array[float] = []
	for p: Vector3 in posts:
		var at := Vector3(p.x, map.height_at(p.x, p.z), p.z)
		guards.append(at)
		var look := Vector2(L.ISLET_COVE.x - 60.0 - at.x, L.ISLET_COVE.y - at.z)
		headings.append(atan2(-look.x, -look.y))
	islet["guards"] = guards
	islet["guard_yaws"] = headings


## Ni cocotier ni plante dans les clairières ; une palmeraie autour de la crique.
func _place_palms(islet: Dictionary) -> void:
	var clear: Array[Vector3] = [islet["shack"]["position"], islet["lighthouse"]["position"], islet["jetty"]["from"]]
	for box: IslandMap.Box in islet["crates"]:
		clear.append(box.position)
	for i in range(map.palms.size() - 1, -1, -1):
		if not _clear_of(map.palms[i].origin, clear):
			map.palms.remove_at(i)
	for i in range(map.plants.size() - 1, -1, -1):
		if not _clear_of(map.plants[i].position, clear):
			map.plants.remove_at(i)
	_rng.seed = IslandGenerator.local_seed(SALT, 1)
	var placed := 0
	for attempt in 80:
		if placed >= PALMS:
			break
		var angle := _rng.randf() * TAU
		var p := L.ISLET_COVE + Vector2(cos(angle), sin(angle)) * _rng.randf_range(14.0, 45.0)
		var at := Vector3(p.x, map.height_at(p.x, p.y), p.y)
		if at.y < 0.9 or map.coast_distance_at(p.x, p.y) < 4.0 or not _clear_of(at, clear):
			continue
		var tilt := Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.05, 0.25))
		var basis := tilt * Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * _rng.randf_range(0.85, 1.3))
		map.palms.append(Transform3D(basis, at - Vector3(0, 0.2, 0)))
		clear.append(at)
		placed += 1


## Assez loin (à plat) de tout ce qu'on dégage (pas de lambda : la génération
## tourne dans un fil d'exécution).
static func _clear_of(p: Vector3, clear: Array[Vector3]) -> bool:
	for c in clear:
		if Vector2(p.x - c.x, p.z - c.z).length() < CLEARING:
			return false
	return true


## Gardes de l'îlot : postes et caps (pour SiteGuards).
static func guard_posts(m: IslandMap) -> Array:
	return Array(m.islet.get("guards", []))


static func guard_headings(m: IslandMap) -> Array:
	return Array(m.islet.get("guard_yaws", []))
