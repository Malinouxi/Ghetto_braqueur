class_name Docks
extends RefCounted
## Port et aérodrome (J6), en deux temps dans IslandGenerator :
## - `reserve()` juste après la grille d'occupation : le terre-plein du quai et
##   l'aire des avions restent libres (ni immeubles, ni boutiques, ni parkings) ;
## - `place()` à la fin (tirage à part, `L.SEED + 89`) : grues portiques,
##   conteneurs (des caisses font des marches pour grimper dessus), cargo à quai
##   et sa passerelle, chariot élévateur, point d'export, bittes d'amarrage,
##   mâts d'éclairage, postes des vigiles, dockers ; à l'aérodrome, avions garés,
##   tour de contrôle, manche à air, balises de piste, vigiles, mécanos.
## Données : IslandMap.boxes (conteneurs, caisses), IslandMap.port et
## IslandMap.airfield. Construction : DocksBuilder.

const L := preload("res://scripts/world/island/island_layout.gd")
const G := preload("res://scripts/world/island/island_generator.gd")

## Conteneur de 40 pieds (largeur, hauteur, longueur), caisse en bois (cube).
const CONTAINER := Vector3(2.44, 2.59, 12.19)
const CRATE := 1.2
const CONTAINER_COLORS := [
	Color(0.62, 0.17, 0.12), Color(0.15, 0.3, 0.55), Color(0.18, 0.42, 0.25), Color(0.85, 0.45, 0.1),
	Color(0.55, 0.56, 0.56), Color(0.88, 0.88, 0.85), Color(0.7, 0.55, 0.15), Color(0.35, 0.18, 0.4),
]
## Grues portiques : position le long du quai (z), rails à 3 m et 21 m du bord,
## pieds écartés de 14 m le long du quai, poutre à 30 m.
const CRANES_Z := [-166.0, -86.0]
const CRANE_RAILS := Vector2(3.0, 21.0)
const CRANE_GAUGE := 14.0
const CRANE_HEIGHT := 30.0
## Parc à conteneurs : entre le deuxième rail et l'impasse (distance au bord du quai).
const YARD_U := Vector2(24.5, 50.0)
const YARD_AISLE := 7.0
## Cargo : longueur, largeur, pont (m au-dessus de l'eau), milieu le long du quai.
const SHIP_LENGTH := 104.0
const SHIP_BEAM := 17.0
const SHIP_DECK := 6.6
const SHIP_Z := -126.0
const SHIP_GAP := 1.2
const SHIP_NAME := "SANTA CHATARRA"
## Point d'export : distance au bord du quai, z (à côté du milieu du cargo).
const EXPORT_AT := Vector2(12.0, -126.0)
const EXPORT_SIZE := Vector2(7.0, 10.0)
const BOLLARD_STEP := 15.0
## Guérite des vigiles, entre le parc et l'impasse (distance au bord, z).
const BOOTH_AT := Vector2(53.0, -144.0)
## Échelles du quai : n-ième intervalle entre deux défenses (tous les 12 m).
const LADDERS := [0, 10, 12, 14]
## Fond de l'eau au pied du quai (m).
const QUAY_DEPTH := -8.0
## Aérodrome : balises tous les 50 m de chaque côté de la piste.
const RUNWAY_LIGHT_STEP := 50.0
## Avions (genre, x, z, cap, fichier de data/aircraft s'il se pilote : J7)
## sur l'aire de l'aérodrome. Le bimoteur (piloté depuis la refonte) est au fond de l'aire :
## devant lui, il barrait la route des avionnettes qui roulent vers l'est.
const PLANES := [
	[&"avionnette", -1080.0, -916.0, 0.0, "gaviota"], [&"avionnette", -1062.0, -916.0, 0.15, "tucan"],
	[&"avionnette", -1044.0, -914.0, -0.1, "pelicano"], [&"bimoteur", -1000.0, -896.0, 0.35, "abuela"],
]
const TOWER_AT := Vector2(-1086.0, -894.0)
## Points de scénario des gens qui travaillent là (sans mobilier).
const WORK_POINTS: Array[StringName] = [&"docker", &"mecano"]
const WINDSOCK_AT := Vector2(-1165.0, -938.0)

var gen: IslandGenerator
var map: IslandMap
var rng := RandomNumberGenerator.new()


# --- Réservation (avant les immeubles) ----------------------------------------------

func reserve(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	var z0: float = L.PORT_QUAY_Z.x - 6.0
	var z1: float = L.PORT_QUAY_Z.y + 6.0
	_reserve_rect(Rect2(L.PORT_QUAY_X, z0, L.PORT_APRON, z1 - z0))
	_reserve_rect(L.AIRFIELD_APRON)


func _reserve_rect(r: Rect2) -> void:
	var x := r.position.x
	while x <= r.end.x:
		var z := r.position.y
		while z <= r.end.y:
			var k := gen._occ_index(Vector2(x, z))
			if k >= 0 and gen._occ[k] == 0:
				gen._occ[k] = G.OCC_SOLID
			z += G.OCC_CELL
		x += G.OCC_CELL


## Dans le terre-plein du port (aplani à PORT_LEVEL), avec une marge.
static func in_port_apron(p: Vector2, margin := 0.0) -> bool:
	return p.x >= L.PORT_QUAY_X - margin and p.x <= L.PORT_QUAY_X + L.PORT_APRON + margin \
			and p.y >= L.PORT_QUAY_Z.x - margin and p.y <= L.PORT_QUAY_Z.y + margin


## Poids de l'aplanissement du terre-plein (1 dedans et sous l'impasse qui le
## longe, 0 à 14 m de plus côté terre) : IslandGenerator._compute_heights.
static func port_flatten(p: Vector2) -> float:
	var fade := 14.0
	var du := maxf(p.x - (L.PORT_QUAY_X + L.PORT_APRON + 10.0), 0.0)
	var dz := maxf(maxf(L.PORT_QUAY_Z.x - p.y, p.y - L.PORT_QUAY_Z.y), 0.0)
	if p.x < L.PORT_QUAY_X - 2.0:
		return 0.0
	return 1.0 - smoothstep(0.0, fade, Vector2(du, dz).length())


## Le quai est droit : 1 le long du quai (pas de bruit sur la côte), 0 à
## 20 m de ses bouts. IslandGenerator._distance_field.
static func straight_coast(p: Vector2) -> float:
	if absf(p.x - L.PORT_QUAY_X) > 40.0:
		return 0.0
	var dz := maxf(maxf(L.PORT_QUAY_Z.x - p.y, p.y - L.PORT_QUAY_Z.y), 0.0)
	return 1.0 - smoothstep(0.0, 20.0, dz)


## Eau profonde au pied du quai (jusqu'à 30 m du bord).
static func in_port_water(p: Vector2) -> bool:
	return p.x < L.PORT_QUAY_X and p.x > L.PORT_QUAY_X - 30.0 \
			and p.y > L.PORT_QUAY_Z.x - 10.0 and p.y < L.PORT_QUAY_Z.y + 10.0


static func in_airfield_apron(p: Vector2) -> bool:
	return L.AIRFIELD_APRON.has_point(p)


## Point du quai : `u` m du bord vers la terre, `z` le long du quai.
static func quay_point(u: float, z: float) -> Vector2:
	return Vector2(L.PORT_QUAY_X + u, z)


# --- Placement (à la fin) ---------------------------------------------------------

func place(generator: IslandGenerator) -> void:
	gen = generator
	map = generator.map
	rng.seed = L.SEED + 89
	_place_port()
	_place_airfield()


func _v3(p: Vector2, y := NAN) -> Vector3:
	return Vector3(p.x, map.height_at(p.x, p.y) if is_nan(y) else y, p.y)


func _place_port() -> void:
	var level: float = L.PORT_LEVEL
	var port := map.port
	port["level"] = level
	port["quay"] = [_v3(quay_point(0.0, L.PORT_QUAY_Z.x), level), _v3(quay_point(0.0, L.PORT_QUAY_Z.y), level)]
	# Grues portiques : le milieu entre leurs quatre pieds.
	var cranes: Array[Vector3] = []
	for z: float in CRANES_Z:
		cranes.append(_v3(quay_point((CRANE_RAILS.x + CRANE_RAILS.y) * 0.5, z), level))
	port["cranes"] = cranes
	# Cargo amarré, la proue au nord ; la passerelle monte en biais le long du quai.
	var ship_x: float = L.PORT_QUAY_X - SHIP_GAP - SHIP_BEAM * 0.5
	port["ship"] = {"position": Vector3(ship_x, 0.0, SHIP_Z), "yaw": 0.0, "length": SHIP_LENGTH,
			"beam": SHIP_BEAM, "deck": SHIP_DECK, "name": SHIP_NAME}
	var gang_z := SHIP_Z + SHIP_LENGTH * 0.5 - 30.0
	port["gangway"] = [_v3(quay_point(1.8, gang_z), level), Vector3(L.PORT_QUAY_X - SHIP_GAP - 1.3, SHIP_DECK, gang_z - 13.0)]
	port["export"] = {"position": _v3(quay_point(EXPORT_AT.x, EXPORT_AT.y), level), "yaw": 0.0, "size": EXPORT_SIZE}
	port["board"] = {"position": _v3(quay_point(EXPORT_AT.x + EXPORT_SIZE.x * 0.5 + 2.0, EXPORT_AT.y - EXPORT_SIZE.y * 0.5 - 1.0), level),
			"yaw": PI * 0.5}
	var bollards := PackedVector3Array()
	var z: float = L.PORT_QUAY_Z.x + 4.0
	while z < L.PORT_QUAY_Z.y - 2.0:
		bollards.append(_v3(quay_point(0.7, z), level))
		z += BOLLARD_STEP
	port["bollards"] = bollards
	# Échelles pour sortir de l'eau (J7), entre deux défenses, pas le long du
	# cargo (il touche presque le quai).
	for n: int in LADDERS:
		var lz: float = L.PORT_QUAY_Z.x + 12.0 + 12.0 * n
		map.ladders.append({"position": Vector3(L.PORT_QUAY_X - 0.8, level + 0.05, lz), "out": Vector3.LEFT,
				"bottom": -1.8, "site": &"port"})
	map.basins.append({"rect": Rect2(L.PORT_QUAY_X - 30.0, L.PORT_QUAY_Z.x - 10.0, 29.2, L.PORT_QUAY_Z.y - L.PORT_QUAY_Z.x + 20.0),
			"depth": QUAY_DEPTH})
	_place_yard(level)
	# Chariot élévateur entre deux rangées, une palette sur la fourche.
	port["forklift"] = {"position": _v3(quay_point(YARD_U.x - 2.0, -58.0), level), "yaw": PI * 0.5}
	port["booth"] = _v3(quay_point(BOOTH_AT.x, BOOTH_AT.y), level)
	# Mâts d'éclairage le long du parc.
	var masts := PackedVector3Array()
	for mz: float in [-180.0, -126.0, -70.0, -20.0]:
		masts.append(_v3(quay_point(CRANE_RAILS.y + 2.0, mz), level))
	port["masts"] = masts
	# Vigiles : à la guérite, au bout sud du parc, au pied de la passerelle,
	# au bout nord du quai.
	port["guards"] = [_v3(quay_point(BOOTH_AT.x - 2.5, BOOTH_AT.y + 2.0), level), _v3(quay_point(L.PORT_APRON - 4.0, -38.5), level),
			_v3(quay_point(4.0, gang_z + 3.0), level), _v3(quay_point(14.0, L.PORT_QUAY_Z.x + 8.0), level)]
	# Dockers : autour des grues, du point d'export et du chariot.
	var zid := map.zone_index_at(L.PORT_QUAY_X + 10.0, SHIP_Z)
	var talk := CharacterVisual.Pose.TALK
	var dockers := [[10.0, CRANES_Z[0] + 10.0, talk], [11.5, CRANES_Z[0] + 11.0, talk], [9.0, CRANES_Z[1] - 9.0, CharacterVisual.Pose.PHONE],
			[17.0, EXPORT_AT.y + 7.0, talk], [18.2, EXPORT_AT.y + 7.8, talk], [YARD_U.x - 6.0, -52.0, CharacterVisual.Pose.NONE]]
	for d: Array in dockers:
		var at := quay_point(d[0], d[1])
		gen._add_point(&"docker", _v3(at, level), rng.randf() * TAU, d[2], zid)


## Rangées de conteneurs entre le deuxième rail et l'impasse : blocs de deux
## longueurs, allées entre eux ; des piles de 1 à 3 (parfois vides). Un bloc
## sert d'escalier (caisse, 1, 2, 3 conteneurs, avec une caisse à chaque marche).
func _place_yard(level: float) -> void:
	var across := int((YARD_U.y - YARD_U.x) / (CONTAINER.x + 0.15))
	var block := CONTAINER.z * 2.0 + 0.4
	var z: float = L.PORT_QUAY_Z.x + 4.0
	var climb_done := false
	while z + block <= L.PORT_QUAY_Z.y - 2.0:
		var climb := not climb_done and z + block > EXPORT_AT.y - 20.0
		for row in 2:
			var cz := z + CONTAINER.z * 0.5 + row * (CONTAINER.z + 0.4)
			for i in across:
				var u := YARD_U.x + CONTAINER.x * 0.5 + i * (CONTAINER.x + 0.15)
				var stack := _stack_height(climb and row == 0, i)
				for level_n in stack:
					var c := IslandMap.Box.new()
					c.kind = &"conteneur"
					c.size = CONTAINER
					c.position = _v3(quay_point(u, cz), level + level_n * CONTAINER.y)
					c.color = CONTAINER_COLORS[rng.randi() % CONTAINER_COLORS.size()]
					map.boxes.append(c)
				if climb and row == 0 and i < 3:
					# Les marches : une caisse au pied de la première pile, puis
					# une sur chaque pile, contre la suivante (plus haute d'un étage).
					var step_u := u - CONTAINER.x * 0.5 - CRATE * 0.6
					if i > 0:
						step_u = u - CONTAINER.x * 0.5 - 0.15 - CRATE * 0.5 - 0.05
					_crate(quay_point(step_u, cz), level + i * CONTAINER.y)
		if climb:
			climb_done = true
			map.port["climb"] = _v3(quay_point(YARD_U.x - 1.5, z + CONTAINER.z * 0.5), level)
		z += block + YARD_AISLE
	# Quelques caisses en vrac au bord du parc (loin des grues, de l'export,
	# du chariot et des marches).
	for k in 8:
		var at := quay_point(YARD_U.x - 1.8, lerpf(L.PORT_QUAY_Z.x + 10.0, L.PORT_QUAY_Z.y - 10.0, rng.randf()))
		var clear := absf(at.y - EXPORT_AT.y) > EXPORT_SIZE.y and absf(at.y + 58.0) > 5.0
		for cz: float in CRANES_Z:
			clear = clear and absf(at.y - cz) > CRANE_GAUGE
		if clear and map.port.has("climb"):
			clear = absf(at.y - (map.port["climb"] as Vector3).z) > CONTAINER.z
		if clear:
			_crate(at, level)


## Hauteur d'une pile (escalier : 1, 2, 3 pour les trois premières).
func _stack_height(climb: bool, i: int) -> int:
	var roll := rng.randf()
	if climb and i < 3:
		return i + 1
	if roll < 0.08:
		return 0
	if roll < 0.4:
		return 1
	if roll < 0.82:
		return 2
	return 3


func _crate(at: Vector2, base: float) -> void:
	var c := IslandMap.Box.new()
	c.kind = &"caisse"
	c.size = Vector3.ONE * CRATE
	c.position = Vector3(at.x, base, at.y)
	c.yaw = rng.randf_range(-0.15, 0.15)
	c.color = Color(0.55, 0.4, 0.22).darkened(rng.randf_range(0.0, 0.2))
	map.boxes.append(c)


func _place_airfield() -> void:
	var field := map.airfield
	var planes: Array[Dictionary] = []
	for spec: Array in PLANES:
		var at := Vector2(spec[1], spec[2])
		var plane := {"kind": spec[0], "position": _v3(at), "yaw": spec[3]}
		if spec.size() > 4:
			plane["plane"] = spec[4]
		planes.append(plane)
	field["planes"] = planes
	field["tower"] = {"position": _v3(TOWER_AT), "yaw": 0.0}
	field["windsock"] = _v3(WINDSOCK_AT)
	# Balises des deux côtés de la piste d'envol.
	var lights := PackedVector3Array()
	for road in map.roads:
		if road.type != &"piste_avion":
			continue
		var length := road.length()
		var s := 10.0
		while s < length - 5.0:
			var at: Array = IslandBuilder.road_point(road, s)
			var center: Vector3 = at[0]
			var along: Vector3 = at[1]
			var across := Vector3(-along.z, 0.0, along.x).normalized()
			for side: float in [-1.0, 1.0]:
				var p := center + across * side * (road.half_width + 1.0)
				p.y = map.height_at(p.x, p.z)
				lights.append(p)
			s += RUNWAY_LIGHT_STEP
	field["lights"] = lights
	var apron: Rect2 = L.AIRFIELD_APRON
	# Le vigile de l'aire au fond (côté piste, il était sur le chemin des avions).
	field["guards"] = [_v3(Vector2(apron.end.x - 4.0, apron.end.y - 6.0)), _v3(TOWER_AT + Vector2(6.0, 4.0))]
	var zid := map.zone_index_at(apron.get_center().x, apron.get_center().y)
	for spec: Array in [[-1071.0, -906.0, CharacterVisual.Pose.TALK], [-1069.5, -905.0, CharacterVisual.Pose.TALK],
			[-1022.0, -903.0, CharacterVisual.Pose.PHONE]]:
		gen._add_point(&"mecano", _v3(Vector2(spec[0], spec[1])), rng.randf() * TAU, spec[2], zid)
