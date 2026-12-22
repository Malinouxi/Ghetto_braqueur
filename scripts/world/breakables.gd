class_name Breakables
extends Node3D
## La casse en ville. En voiture, un choc assez fort plie les lampadaires et les
## feux tricolores (le carrefour passe alors en « chacun son tour », orange
## clignotant), renverse les cabines téléphoniques (plus d'appel à la police de
## là) et arrache les bouches d'incendie : un geyser qui soulève les voitures.
## Les vitrines éclatent sous les balles ou un choc violent, les vitres des
## voitures sous les balles. Tout est réparé quand l'héroïne est loin.
##
## Le mobilier est dessiné par les MultiMesh d'IslandBuilder : casser un objet,
## c'est cacher son instance, couper sa forme de collision et poser une épave.
## Un choc est vu une image avant le contact (position, vitesse) : la collision
## est coupée à temps et la voiture passe en perdant un peu de vitesse.

## Façons de casser : poteau plié, cabine couchée, bouche d'incendie, meuble
## qui se renverse sur place, objet qui vole, objet lourd qui glisse, objet qui
## part en miettes, fût qui explose.
enum Mode { POLE, BOOTH, HYDRANT, SCATTER, FLY, SHOVE, CRUMBLE, BLAST }
## Débris : verre, bois, tôle, terre cuite, feuilles, papier, braises.
const DEBRIS := {&"verre": Color(0.72, 0.86, 0.95), &"bois": Color(0.62, 0.43, 0.25), &"tole": Color(0.6, 0.62, 0.65),
		&"pierre": Color(0.68, 0.5, 0.4), &"feuilles": Color(0.24, 0.5, 0.16), &"papier": Color(0.93, 0.9, 0.82),
		&"braises": Color(1.0, 0.5, 0.1), &"ordures": Color(0.35, 0.33, 0.3)}
## Ce qui se casse : [façon, vitesse de choc (m/s) qui casse (moins vite, on
## s'arrête dessus), fraction de vitesse perdue, rayon au sol (m), balles qu'il
## encaisse (0 : à l'épreuve des balles et des coups), débris]. Absents : les
## poteaux électriques (leurs fils), les perrons et les rampes des ruelles.
const RULES := {
	&"lampadaire": [Mode.POLE, 6.0, 0.2, 0.12, 0, &"verre"], &"feu": [Mode.POLE, 6.0, 0.2, 0.12, 0, &"verre"],
	&"panneau_rue": [Mode.POLE, 2.5, 0.05, 0.06, 0, &"tole"], &"horloge": [Mode.POLE, 6.0, 0.2, 0.18, 0, &"verre"],
	&"cabine": [Mode.BOOTH, 9.0, 0.35, 0.5, 9, &"verre"], &"kiosque": [Mode.CRUMBLE, 8.0, 0.35, 0.9, 14, &"papier"],
	&"arret_bus": [Mode.SCATTER, 9.0, 0.35, 1.3, 14, &"verre"], &"bouche_incendie": [Mode.HYDRANT, 1.5, 0.03, 0.2, 6, &"tole"],
	&"terrasse": [Mode.SCATTER, 1.5, 0.04, 1.2, 4, &"bois"], &"bistrot": [Mode.SCATTER, 1.5, 0.03, 0.8, 3, &"bois"],
	&"dominos": [Mode.SCATTER, 1.5, 0.04, 0.8, 3, &"bois"], &"etal": [Mode.SCATTER, 2.0, 0.08, 0.9, 5, &"bois"],
	&"palettes": [Mode.SCATTER, 3.0, 0.12, 0.8, 5, &"bois"], &"cartons": [Mode.FLY, 1.0, 0.02, 0.5, 1, &"papier"],
	&"barriere": [Mode.FLY, 1.5, 0.04, 0.9, 3, &"bois"], &"panneau_travaux": [Mode.FLY, 1.0, 0.02, 0.4, 2, &"tole"],
	&"cone": [Mode.FLY, 0.8, 0.01, 0.2, 1, &"tole"], &"banc": [Mode.SCATTER, 4.0, 0.12, 0.7, 6, &"bois"],
	&"poubelle": [Mode.FLY, 1.5, 0.04, 0.28, 2, &"ordures"], &"sacs": [Mode.CRUMBLE, 1.0, 0.02, 0.5, 2, &"ordures"],
	&"pneus": [Mode.FLY, 1.5, 0.04, 0.4, 0, &"ordures"], &"parasol": [Mode.FLY, 1.0, 0.01, 0.12, 2, &"papier"],
	&"carcasse": [Mode.SHOVE, 7.0, 0.45, 1.3, 0, &"tole"], &"cales": [Mode.SHOVE, 7.0, 0.45, 1.3, 0, &"tole"],
	&"benne": [Mode.SHOVE, 6.0, 0.4, 0.9, 0, &"ordures"], &"caisses_poisson": [Mode.SCATTER, 1.5, 0.05, 0.6, 2, &"bois"],
	&"filets": [Mode.SCATTER, 1.5, 0.03, 0.6, 0, &"bois"], &"boombox": [Mode.FLY, 0.8, 0.01, 0.3, 1, &"tole"],
	&"parcmetre": [Mode.FLY, 2.5, 0.05, 0.08, 4, &"tole"], &"journaux": [Mode.FLY, 1.5, 0.05, 0.28, 3, &"papier"],
	&"distributeur": [Mode.FLY, 5.0, 0.22, 0.5, 8, &"verre"], &"boite_lettres": [Mode.FLY, 3.0, 0.1, 0.3, 5, &"papier"],
	&"borne": [Mode.FLY, 4.5, 0.1, 0.12, 0, &"tole"], &"bac_fleurs": [Mode.CRUMBLE, 3.5, 0.12, 0.6, 3, &"pierre"],
	&"haie": [Mode.CRUMBLE, 2.0, 0.08, 0.7, 0, &"feuilles"], &"bougainvillier": [Mode.CRUMBLE, 1.5, 0.05, 0.4, 4, &"feuilles"],
	&"cactus": [Mode.CRUMBLE, 1.5, 0.04, 0.3, 2, &"pierre"], &"arbre": [Mode.POLE, 6.5, 0.25, 0.17, 0, &"feuilles"],
	&"douche": [Mode.SCATTER, 4.0, 0.12, 0.3, 6, &"tole"], &"longue_vue": [Mode.FLY, 2.5, 0.05, 0.15, 4, &"tole"],
	&"cabine_bain": [Mode.CRUMBLE, 4.0, 0.2, 0.8, 8, &"bois"], &"transat": [Mode.FLY, 1.0, 0.02, 0.6, 2, &"bois"],
	&"glaciere": [Mode.FLY, 0.8, 0.01, 0.3, 1, &"verre"], &"velos": [Mode.SCATTER, 2.0, 0.06, 0.9, 4, &"tole"],
	&"poubelle_renversee": [Mode.FLY, 1.0, 0.03, 0.5, 2, &"ordures"], &"brasero": [Mode.FLY, 1.5, 0.04, 0.3, 3, &"braises"],
	&"canape": [Mode.SHOVE, 1.5, 0.1, 0.8, 5, &"papier"], &"caddie": [Mode.FLY, 1.0, 0.03, 0.4, 3, &"tole"],
	&"fut": [Mode.BLAST, 2.5, 0.06, 0.31, 2, &"tole"], &"bobine": [Mode.SHOVE, 3.0, 0.14, 0.65, 6, &"bois"],
}
## Sommes ramassées dans ce qui avale des pièces (min, max).
const COINS := {&"parcmetre": Vector2i(3, 12), &"distributeur": Vector2i(8, 30), &"cabine": Vector2i(2, 9)}
## Places assises perdues avec leur meuble : distance au centre (m).
const SEATS := {&"banc": 1.0, &"bistrot": 1.4, &"terrasse": 1.6, &"dominos": 1.4, &"cabine": 0.8}
## Palmier : une berline le couche à cette vitesse (m/s) ; plus lourde, moins
## vite. Part de la vitesse qu'elle y laisse.
const PALM_SPEED := 11.0
const PALM_MASS := 1200.0
const PALM_SLOWDOWN := 0.45
const PALM_RADIUS := 0.3
## Fût : délai avant l'explosion (s) et rayon (m).
const FUSE := 0.18
const BLAST_RADIUS := 6.0
## Objets qui volent en même temps, au plus (au-delà, ils tombent sur place).
const MAX_FLYING := 24
## Vitesse vers la façade (m/s) qui fait éclater une vitrine.
const WINDOW_BREAK_SPEED := 7.0
## Réparé quand l'héroïne est à plus de ça (m), et pas sous ses yeux.
const RESTORE_DISTANCE := 200.0
const RESTORE_EVERY := 1.0
## Côté des cases de la grille de recherche (m).
const GRID := 32.0
## Le geyser d'une bouche d'incendie : durée (s), hauteur (m), rayon (m), et sa
## poussée sur une voiture juste au-dessus (en g, elle faiblit avec la hauteur).
const JET_TIME := 45.0
const JET_HEIGHT := 7.0
const JET_RADIUS := 1.2
const JET_LIFT := 1.6
const SHARDS := 4
const VOICES := 6
const GLASS_COLOR := Color(0.72, 0.86, 0.95)


## Un objet du mobilier qui se casse.
class Piece:
	extends RefCounted
	var kind: StringName
	## Modèle (PropMeshes.variant_for) : l'épave est la même.
	var variant := 0
	var height := 1.0
	## Balles ou coups déjà reçus.
	var hits := 0
	## Places assises (ou cabine) condamnées avec lui.
	var points: Array[int] = []
	## Palmier : son espèce (-1 : ce n'en est pas un) et son maillage de loin.
	var species := -1
	var far: MultiMesh
	var position := Vector3.ZERO
	var yaw := 0.0
	## Feu tricolore : son carrefour (index dans map.junctions), ou -1, et son
	## cycle (décalage, groupe : voir IslandMap.Prop.traffic_signal).
	var junction := -1
	var signal_data := Vector2.ZERO
	## Groupe affiché par ses lampes (TrafficSignals.BROKEN : orange clignotant).
	var signal_group := 0.0
	## Cabine : son point d'appel (index dans map.scenario_points), ou -1.
	var point := -1
	var multimesh: MultiMesh
	var index := -1
	var transform := Transform3D.IDENTITY
	var body := RID()
	var shape := -1
	## Lampadaire : sa flaque de lumière au sol.
	var pool: MultiMesh
	var pool_index := -1
	var pool_transform := Transform3D.IDENTITY
	var broken := false
	var wreck: Node3D
	var jet: CPUParticles3D
	var jet_time := 0.0


## Une vitrine (du décor, ou d'une supérette).
class Pane:
	extends RefCounted
	## Centre de la vitre ; -Z regarde la rue.
	var transform := Transform3D.IDENTITY
	## Demi-largeur, demi-hauteur.
	var half := Vector2.ONE
	var shop: ShopSite
	var broken := false
	var wreck: Node3D


var map: IslandMap
var traffic: Traffic
var shops: Shops
## Où est l'héroïne (pour réparer loin d'elle).
var tracked := Callable()
## Prop -> [MultiMesh, n°, RID du corps, n° de forme] et lampadaire -> [MultiMesh, n°, Transform3D]
## (IslandBuilder.prop_slots et pool_slots).
var prop_slots := {}
var pool_slots := {}
## Palmiers : [Transform3D, espèce, MultiMesh de près, de loin, n°, corps, n° de forme].
var palm_slots: Array = []
var pickups: Pickups
var pieces: Array[Piece] = []
var panes: Array[Pane] = []

var _grid := {}
var _pane_grid := {}
var _broken_pieces: Array[Piece] = []
var _broken_panes: Array[Pane] = []
var _jets: Array[Piece] = []
## Objets en l'air : [nœud, vitesse, rotation, axe, repos, lourd].
var _flying: Array = []
## Fûts allumés : [temps restant, position, qui].
var _fuses: Array = []
## Carrefour -> nombre de ses feux pliés.
var _dead_junctions := {}
var _restore_cd := RESTORE_EVERY
var _shards: Array[CPUParticles3D] = []
var _shard_next := 0
var _voices: Array[AudioStreamPlayer3D] = []
var _voice_next := 0
var _rng := RandomNumberGenerator.new()

## Points de scénario (cabines) hors d'usage : index -> vrai.
static var _broken_points := {}
static var _water: StandardMaterial3D
static var _stubs := {}
static var _window_meshes := {}


## Cabine `idx` (index dans map.scenario_points) démolie ?
static func point_broken(idx: int) -> bool:
	return _broken_points.has(idx)


static func set_point_broken(idx: int, broken: bool) -> void:
	if broken:
		_broken_points[idx] = true
	else:
		_broken_points.erase(idx)


const GROUP := &"casse"
## La casse de l'île en cours (ou null).
static var current: Breakables


## Ce type d'objet se casse-t-il ?
static func breaks(kind: StringName) -> bool:
	return RULES.has(kind)


func _ready() -> void:
	name = "Casse"
	add_to_group(GROUP)
	current = self
	_broken_points.clear()
	_rng.randomize()
	if map:
		var seats := {}
		for i in map.scenario_points.size():
			_add_index(seats, map.scenario_points[i].position, i)
		for prop in map.props:
			if prop_slots.has(prop):
				var piece := add_prop(prop, prop_slots[prop], pool_slots.get(prop, []))
				if SEATS.has(piece.kind):
					for i: int in _near(seats, prop.position, 2.0):
						var p := map.scenario_points[i]
						if p.position.distance_to(prop.position) < float(SEATS[piece.kind]) and (p.kind == &"cabine") == (piece.kind == &"cabine"):
							piece.points.append(i)
							if p.kind == &"cabine":
								piece.point = i
		for slot: Array in palm_slots:
			add_palm(slot)
		for sf in map.storefronts:
			var x0 := -sf.width * 0.5 + 1.45
			var x1 := sf.width * 0.5 - 0.2
			var xf := Transform3D(Basis(Vector3.UP, sf.yaw), sf.position) * Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, 1.45, -0.03))
			add_window(xf, Vector2((x1 - x0) * 0.5, 0.925))
	if shops:
		for site in shops.sites:
			for pane: AABB in site.panes:
				add_window(site.global_transform * Transform3D(Basis.IDENTITY, pane.get_center()), Vector2(pane.size.x, pane.size.y) * 0.5, site)
	for i in SHARDS:
		_shards.append(_shard_particles())
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 12.0
		voice.max_distance = 150.0
		add_child(voice)
		_voices.append(voice)
	EventBus.bullet_hit.connect(_on_bullet_hit)
	# Préparé au chargement : rien à fabriquer au moment du choc (à-coup).
	for id: StringName in [&"verre", &"tole", &"jet_eau", &"bois", &"craquement", &"chute_arbre"]:
		CombatSounds.get_sound(id)
	for kind: StringName in RULES:
		_stub_mesh(kind)
		if RULES[kind][0] == Mode.POLE:
			for v in PropMeshes.variants(kind):
				PropMeshes.dead_mesh(kind, v)
	Palms.stump_mesh()
	Palms.coconut_mesh()
	_water_material()


func _exit_tree() -> void:
	_broken_points.clear()
	if current == self:
		current = null


## Ajoute un palmier (`slot` : voir `palm_slots`).
func add_palm(slot: Array) -> Piece:
	var piece := Piece.new()
	piece.kind = &"palmier"
	piece.transform = slot[0]
	piece.position = piece.transform.origin
	piece.species = slot[1]
	piece.multimesh = slot[2]
	piece.far = slot[3]
	piece.index = slot[4]
	piece.body = slot[5]
	piece.shape = slot[6]
	piece.height = Palms.HEIGHT[piece.species] * piece.transform.basis.get_scale().y
	pieces.append(piece)
	_add_to(_grid, piece.position, piece)
	return piece


## Ajoute un objet cassable (`slot` : voir IslandBuilder.prop_slots).
func add_prop(prop: IslandMap.Prop, slot: Array, pool: Array = []) -> Piece:
	var piece := Piece.new()
	piece.kind = prop.kind
	piece.position = prop.position
	piece.yaw = prop.yaw
	piece.junction = prop.junction
	piece.signal_data = prop.traffic_signal
	piece.signal_group = prop.traffic_signal.y
	piece.multimesh = slot[0]
	piece.index = slot[1]
	piece.transform = Transform3D(Basis(Vector3.UP, prop.yaw), prop.position)
	piece.body = slot[2]
	piece.shape = slot[3]
	piece.variant = slot[4] if slot.size() > 4 else 0
	piece.height = maxf(PropMeshes.mesh(piece.kind, piece.variant).get_aabb().end.y, 0.4)
	if not pool.is_empty():
		piece.pool = pool[0]
		piece.pool_index = pool[1]
		piece.pool_transform = pool[2]
	pieces.append(piece)
	_add_to(_grid, piece.position, piece)
	return piece


## Ajoute une vitrine : `xform` au centre de la vitre (-Z côté rue), `half` sa
## demi-taille ; `shop` : la supérette à qui elle appartient (son verre éclate).
func add_window(xform: Transform3D, half: Vector2, shop: ShopSite = null) -> Pane:
	var pane := Pane.new()
	pane.transform = xform
	pane.half = half
	pane.shop = shop
	panes.append(pane)
	_add_to(_pane_grid, xform.origin, pane)
	return pane


func _physics_process(delta: float) -> void:
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v == null or v.on_rails or v.freeze or v.sleeping:
			continue
		var vel := v.linear_velocity
		if Vector2(vel.x, vel.z).length_squared() < 1.4 * 1.4:
			continue
		_check_vehicle(v, vel, delta)
	_update_jets(delta)
	_update_flying(delta)
	_update_fuses(delta)
	_restore_cd -= delta
	if _restore_cd <= 0.0:
		_restore_cd = RESTORE_EVERY
		_restore_far()


# --- Chocs en voiture -------------------------------------------------------------

func _check_vehicle(v: Vehicle, vel: Vector3, delta: float) -> void:
	var xf := v.global_transform
	var inv := xf.basis.inverse()
	var hx := v.data.body_size.x * 0.5
	var hz := v.data.body_size.z * 0.5
	var speed := vel.length()
	var reach := hz + speed * delta * 2.0 + 1.0
	var local_vel := inv * vel
	for item: Piece in _near(_grid, xf.origin, reach):
		if item.broken:
			continue
		var rel := item.position - xf.origin
		if absf(rel.y) > 3.0:
			continue
		var local := inv * rel
		var off := Vector2(local.x - clampf(local.x, -hx, hx), local.z - clampf(local.z, -hz, hz))
		var dist := off.length()
		var palm := item.species >= 0
		var r := PALM_RADIUS if palm else float(RULES[item.kind][3])
		# Vitesse à laquelle on fonce sur l'objet (dessus : toute la vitesse).
		var closing := speed if dist < 0.001 else Vector2(local_vel.x, local_vel.z).dot(off / dist)
		if dist - r > maxf(closing, 0.0) * delta * 1.5 + 0.08:
			continue
		if closing >= (palm_speed(v.mass) if palm else float(RULES[item.kind][1])):
			break_piece(item, vel, v)
			v.linear_velocity *= 1.0 - (clampf(PALM_SLOWDOWN * PALM_MASS / v.mass, 0.12, 0.7) if palm else float(RULES[item.kind][2]))
			EventBus.stimulus_emitted.emit(&"accident", item.position, 15.0, v)
	for pane: Pane in _near(_pane_grid, xf.origin, reach + 2.0):
		if pane.broken:
			continue
		var to_pane := pane.transform.affine_inverse()
		# Vitesse vers la façade (+Z de la vitre : on rentre dans le mur).
		var into := (to_pane.basis * vel).z
		if into < WINDOW_BREAK_SPEED:
			continue
		var margin := into * delta * 1.5 + 0.35
		var y := v.data.ground_clearance + v.data.body_size.y * 0.5
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var c := to_pane * (xf * Vector3(corner.x * hx, y, corner.y * hz))
			if absf(c.x) < pane.half.x and c.z > -margin and c.z < 0.6 and absf(c.y) < pane.half.y + 1.2:
				break_pane(pane, pane.transform * Vector3(c.x, clampf(c.y, -pane.half.y, pane.half.y), 0.0), pane.transform.basis.z)
				break


# --- Casse ----------------------------------------------------------------------

## Vitesse (m/s) à laquelle un véhicule de `mass` kg couche un palmier.
static func palm_speed(mass: float) -> float:
	return clampf(PALM_SPEED * sqrt(PALM_MASS / maxf(mass, 1.0)), 5.0, 20.0)


## Casse l'objet, poussé dans le sens de `push` (vitesse de la voiture), par
## `by` (le véhicule, ou l'héroïne et ses armes ; null : on ne sait pas).
func break_piece(piece: Piece, push: Vector3, by: Node3D = null) -> void:
	if piece.broken:
		return
	piece.broken = true
	_broken_pieces.append(piece)
	piece.multimesh.set_instance_transform(piece.index, Transform3D(Basis.from_scale(Vector3.ZERO), piece.position))
	if piece.body.is_valid() and piece.shape >= 0:
		PhysicsServer3D.body_set_shape_disabled(piece.body, piece.shape, true)
	if piece.pool:
		piece.pool.set_instance_transform(piece.pool_index, Transform3D(Basis.from_scale(Vector3.ZERO), piece.position))
	if piece.far:
		piece.far.set_instance_transform(piece.index, Transform3D(Basis.from_scale(Vector3.ZERO), piece.position))
	for i in piece.points:
		set_point_broken(i, true)
	if piece.point >= 0:
		set_point_broken(piece.point, true)
	if piece.kind == &"boombox":
		Boomboxes.mute(piece.position, true)
	var dir := Vector3(push.x, 0.0, push.z)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Basis(Vector3.UP, piece.yaw) * Vector3.FORWARD
	var top := piece.position + Vector3.UP
	if piece.species >= 0:
		piece.wreck = _fell(piece, push, by)
		return
	var rule: Array = RULES[piece.kind]
	var debris: StringName = rule[5]
	match rule[0]:
		Mode.POLE:
			piece.wreck = _bent_pole(piece, dir)
			_play(&"craquement" if piece.kind == &"arbre" else &"tole", top)
			if debris != &"verre":
				_burst(piece.position + Vector3.UP * piece.height * 0.7, dir, 24, debris)
			if piece.kind == &"feu":
				_set_junction_dead(piece.junction, true)
		Mode.BOOTH:
			piece.wreck = _tipped_booth(piece, dir)
			_play(&"tole", top)
			_play(&"verre", top)
			_burst(top, dir, 40)
		Mode.HYDRANT:
			piece.wreck = _geyser(piece)
			_play(&"tole", piece.position, -4.0)
			piece.jet_time = JET_TIME
			_jets.append(piece)
		Mode.FLY, Mode.SHOVE:
			piece.wreck = _launched(piece, push, dir, rule[0] == Mode.SHOVE)
			_play(_noise(debris), top, -5.0)
			_burst(piece.position + Vector3.UP * minf(piece.height * 0.6, 1.0), dir, 14, debris)
		Mode.CRUMBLE:
			piece.wreck = _crumbled(piece)
			_play(_noise(debris), top, -4.0)
			_burst(piece.position + Vector3.UP * minf(piece.height * 0.5, 1.0), dir, 40, debris)
			if debris == &"pierre":
				_burst(top, dir, 16, &"feuilles")
		Mode.BLAST:
			piece.wreck = _launched(piece, push, dir, false)
			_play(&"tole", top, -4.0)
			_fuses.append([FUSE, piece.wreck, _culprit(by)])
		_:
			piece.wreck = _scattered(piece, dir)
			_play(_noise(debris), top, -6.0)
			_burst(top, dir, 18, debris)
	if COINS.has(piece.kind) and pickups:
		var range_c: Vector2i = COINS[piece.kind]
		pickups.drop_cash(piece.position + dir * 0.8, _rng.randi_range(range_c.x, range_c.y))


static func _noise(debris: StringName) -> StringName:
	match debris:
		&"verre":
			return &"verre"
		&"tole", &"braises":
			return &"tole"
	return &"bois"


## À qui la faute : l'héroïne (à pied ou au volant), ou personne.
static func _culprit(by: Node3D) -> Node3D:
	var v := by as Vehicle
	if v:
		return v.driver as Player if v.is_player_driven() else null
	return by as Player


# --- Balles et coups --------------------------------------------------------------

## Une balle de l'héroïne va de `from` à `to` (là où elle s'arrête) : le
## premier objet fragile sur sa route encaisse `power` balles. Vrai si touché.
func bullet_line(from: Vector3, to: Vector3, by: Node3D, power := 1) -> bool:
	var line := to - from
	var length := line.length()
	if length < 0.01:
		return false
	# Le tir s'arrête sur la surface des objets solides : on regarde juste derrière.
	var end := to + line / length * 0.3
	var best: Piece = null
	var best_d := INF
	var seen := {}
	var steps := ceili(length / GRID) + 1
	for k in steps + 1:
		var p := from.lerp(end, float(k) / steps)
		for item: Piece in _near(_grid, p, 2.0):
			if seen.has(item):
				continue
			seen[item] = true
			if item.broken or item.species >= 0 or int(RULES[item.kind][4]) <= 0:
				continue
			var r := float(RULES[item.kind][3]) + 0.05
			var foot := item.position + Vector3.UP * minf(r, item.height * 0.5)
			var head := item.position + Vector3.UP * maxf(item.height - r, item.height * 0.5)
			var along := Combat.ray_hits_capsule(from, end, foot, head, r)
			if along >= 0.0 and along * length < best_d:
				best_d = along * length
				best = item
	if best == null:
		return false
	_damage(best, line, by, power)
	return true


## Un coup porté devant elle (batte, poings...) : casse ce qui est fragile.
## Vrai si quelque chose a pris.
func strike(origin: Vector3, forward: Vector3, reach: float, by: Node3D, power := 1) -> bool:
	var best: Piece = null
	var best_d := INF
	for item: Piece in _near(_grid, origin, reach + 1.5):
		if item.broken or item.species >= 0 or int(RULES[item.kind][4]) <= 0 or absf(item.position.y - origin.y) > 1.5:
			continue
		var to := item.position - origin
		to.y = 0.0
		var d := maxf(to.length() - float(RULES[item.kind][3]), 0.0)
		if d < best_d and d < reach and (to.length() < 0.6 or forward.dot(to.normalized()) > 0.35):
			best_d = d
			best = item
	if best == null:
		return false
	_damage(best, forward, by, power)
	return true


func _damage(piece: Piece, line: Vector3, by: Node3D, power: int) -> void:
	piece.hits += power
	var dir := line.normalized()
	if piece.hits >= int(RULES[piece.kind][4]):
		break_piece(piece, dir * 3.5, by)
	else:
		_burst(piece.position + Vector3.UP * piece.height * 0.6 - dir * float(RULES[piece.kind][3]), -dir, 6, RULES[piece.kind][5])
		_play(_noise(RULES[piece.kind][5]), piece.position + Vector3.UP, -14.0)


# --- Palmiers -----------------------------------------------------------------------

func _fell(piece: Piece, push: Vector3, by: Node3D) -> Node3D:
	var tree_node := FallingPalm.new()
	tree_node.setup(piece.species, piece.transform, push)
	tree_node.by = by
	tree_node.offender = _culprit(by)
	if map:
		tree_node.ground = map.ground_at
	add_child(tree_node)
	_play(&"craquement", piece.position + Vector3.UP)
	_burst(piece.position + Vector3.UP * 0.8, push, 30, &"bois")
	return tree_node


## Le tronc touche le sol : bruit sourd, poussière et feuilles.
func palm_landed(palm: FallingPalm) -> void:
	_play(&"chute_arbre", palm.along(0.6), 2.0)
	_burst(palm.along(1.0), Vector3.ZERO, 40, &"feuilles")
	_burst(palm.along(0.5), Vector3.ZERO, 20, &"bois")


# --- Objets en l'air ------------------------------------------------------------------

## L'objet part avec le choc ; lourd (`heavy`), il glisse sans se retourner.
func _launched(piece: Piece, push: Vector3, dir: Vector3, heavy: bool) -> Node3D:
	var root := _wreck_root(piece)
	root.basis = Basis(Vector3.UP, piece.yaw)
	# Il tourne autour de son milieu, pas de son pied.
	root.position.y += piece.height * 0.5
	var mesh := MeshInstance3D.new()
	mesh.position.y = -piece.height * 0.5
	mesh.mesh = PropMeshes.mesh(piece.kind, piece.variant)
	mesh.visibility_range_end = 150.0
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	if RULES[piece.kind][5] == &"braises":
		mesh.set_instance_shader_parameter(&"lights_on", 0.25)
	var speed := clampf(Vector2(push.x, push.z).length(), 2.0, 22.0)
	var side := dir.cross(Vector3.UP) * _rng.randf_range(-0.25, 0.25)
	var vel := (dir + side) * speed * (0.45 if heavy else _rng.randf_range(0.75, 1.05))
	vel.y = 0.0 if heavy else clampf(speed * 0.28, 1.2, 5.0) * _rng.randf_range(0.8, 1.2)
	var spin := 0.0 if heavy else clampf(speed * 0.7, 2.0, 10.0)
	if _flying.size() >= MAX_FLYING:
		_rest(_flying[0])
		_flying.remove_at(0)
	_flying.append([root, vel, spin, Vector3.UP.cross(dir).normalized(), piece, heavy])
	return root


func _update_flying(delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var item: Array = _flying[i]
		if not is_instance_valid(item[0]):
			_flying.remove_at(i)
			continue
		var root: Node3D = item[0]
		var vel: Vector3 = item[1]
		var piece: Piece = item[4]
		var heavy: bool = item[5]
		if heavy:
			vel = vel.move_toward(Vector3.ZERO, 9.0 * delta)
		else:
			vel.y -= 9.8 * delta
		var from := root.global_position
		var step := vel * delta
		# Un mur : il rebondit mollement.
		var flat := Vector3(step.x, 0.0, step.z)
		if flat.length_squared() > 0.0001:
			var query := PhysicsRayQueryParameters3D.create(from, from + flat + flat.normalized() * 0.4, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.6:
				vel = vel.bounce(hit["normal"]) * 0.3
				step = vel * delta
		root.global_position += step
		if float(item[2]) > 0.0:
			root.basis = Basis(item[3], float(item[2]) * delta) * root.basis
		var floor_y := _ground(root.global_position, piece)
		var lift := _lift(root, piece)
		if heavy or root.global_position.y - lift <= floor_y:
			root.global_position.y = floor_y + lift
			if heavy:
				if vel.length() < 0.2:
					_flying.remove_at(i)
					continue
			elif absf(vel.y) > 2.0:
				vel = Vector3(vel.x * 0.55, -vel.y * 0.3, vel.z * 0.55)
				item[2] = float(item[2]) * 0.6
			else:
				_rest(item)
				_flying.remove_at(i)
				continue
		item[1] = vel


## Posé pour de bon : couché sur le flanc, à plat sur le sol.
func _rest(item: Array) -> void:
	if not is_instance_valid(item[0]) or bool(item[5]):
		return
	var root: Node3D = item[0]
	var piece: Piece = item[4]
	var long := piece.height > float(RULES[piece.kind][3]) * 1.6
	var yaw := root.rotation.y
	root.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5 if long else (PI if _rng.randf() < 0.5 else 0.0))
	root.global_position.y = _ground(root.global_position, piece) + _lift(root, piece)


## Hauteur du milieu de l'objet au-dessus de son point le plus bas.
func _lift(root: Node3D, piece: Piece) -> float:
	var box := PropMeshes.mesh(piece.kind, piece.variant).get_aabb()
	var low := INF
	for k in 8:
		low = minf(low, (root.basis * (box.get_endpoint(k) - Vector3.UP * piece.height * 0.5)).y)
	return -low


func _ground(p: Vector3, piece: Piece) -> float:
	return map.ground_at(p.x, p.z) if map else piece.position.y


func _update_fuses(delta: float) -> void:
	for i in range(_fuses.size() - 1, -1, -1):
		var fuse: Array = _fuses[i]
		fuse[0] = float(fuse[0]) - delta
		if float(fuse[0]) > 0.0:
			continue
		_fuses.remove_at(i)
		if not is_instance_valid(fuse[1]):
			continue
		var root: Node3D = fuse[1]
		root.visible = false
		var boom := Explosion.spawn(get_parent(), root.global_position + Vector3.UP * 0.2, null, BLAST_RADIUS)
		boom.offender = fuse[2] if is_instance_valid(fuse[2]) else null


## Plus rien debout : des débris au sol.
func _crumbled(piece: Piece) -> Node3D:
	var root := _wreck_root(piece)
	var stub := MeshInstance3D.new()
	stub.mesh = _stub_mesh(piece.kind)
	stub.rotation.y = piece.yaw
	stub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stub.visibility_range_end = 90.0
	root.add_child(stub)
	return root


## Fait éclater la vitrine en `at` (vers `direction`).
func break_pane(pane: Pane, at: Vector3, direction: Vector3) -> void:
	if pane.shop:
		pane.shop.shatter(at)
	elif pane.broken:
		return
	else:
		pane.wreck = _broken_window(pane)
	if not pane.broken:
		pane.broken = true
		_broken_panes.append(pane)
	_play(&"verre", at)
	_burst(at, direction, 30)


## Captures et debug : casse tout à moins de `radius` m de `at`.
## `by` : à qui la faute (une arme lourde de l'héroïne).
func smash_around(at: Vector3, radius: float, by: Node3D = null) -> void:
	for piece: Piece in _near(_grid, at, radius):
		if piece.position.distance_to(at) <= radius:
			break_piece(piece, (piece.position - at).normalized() * 7.0, by)
	for pane: Pane in _near(_pane_grid, at, radius):
		if pane.transform.origin.distance_to(at) <= radius:
			break_pane(pane, pane.transform.origin, pane.transform.basis.z)
	for node in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var v := node as Vehicle
		if v and v.global_position.distance_to(at) <= radius:
			v.shatter_glass(v.to_global(Vector3(0, v.data.ground_clearance + v.data.body_size.y + 0.3, v.data.cabin_offset_z - v.data.cabin_size.z * 0.4)))


func _on_bullet_hit(at: Vector3, direction: Vector3, collider: Object) -> void:
	var v := collider as Vehicle
	if v:
		v.damage(Vehicle.BULLET_DAMAGE)
		if v.shatter_glass(at):
			_play(&"verre", at, -3.0)
			_burst(at, direction, 16)
		return
	for pane: Pane in _near(_pane_grid, at, 6.0):
		if pane.broken and pane.shop == null:
			continue
		var local := pane.transform.affine_inverse() * at
		if absf(local.x) <= pane.half.x + 0.05 and absf(local.y) <= pane.half.y + 0.05 and absf(local.z) < 0.35:
			break_pane(pane, at, direction)
			return


## Feux d'un carrefour hors service (au moins un poteau plié) : les autres
## clignotent à l'orange et la circulation passe chacun son tour.
func _set_junction_dead(junction: int, dead: bool) -> void:
	if junction < 0:
		return
	var count: int = _dead_junctions.get(junction, 0) + (1 if dead else -1)
	if count > 0:
		_dead_junctions[junction] = count
	else:
		_dead_junctions.erase(junction)
	if (dead and count != 1) or (not dead and count != 0):
		return
	for piece in pieces:
		if piece.kind == &"feu" and piece.junction == junction:
			piece.signal_group = float(TrafficSignals.BROKEN) if dead else piece.signal_data.y
			piece.multimesh.set_instance_custom_data(piece.index, Color(piece.signal_data.x, piece.signal_group, 0.0, 0.0))
	if traffic and map and junction < map.junctions.size():
		traffic.set_signals_working(map.junctions[junction], not dead)


# --- Réparations ------------------------------------------------------------------

func _restore_far() -> void:
	var at: Vector3 = tracked.call() if tracked.is_valid() else _player_position()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	for piece: Piece in _broken_pieces.duplicate():
		if _may_restore(piece.position, at, camera):
			restore_piece(piece)
	for pane: Pane in _broken_panes.duplicate():
		if _may_restore(pane.transform.origin, at, camera):
			restore_pane(pane)


func _may_restore(p: Vector3, at: Vector3, camera: Camera3D) -> bool:
	var d := p.distance_to(at)
	if d < RESTORE_DISTANCE:
		return false
	return camera == null or d > RESTORE_DISTANCE * 2.0 or not camera.is_position_in_frustum(p + Vector3.UP)


func restore_piece(piece: Piece) -> void:
	if not piece.broken:
		return
	piece.broken = false
	_broken_pieces.erase(piece)
	_jets.erase(piece)
	piece.jet_time = 0.0
	piece.jet = null
	piece.multimesh.set_instance_transform(piece.index, piece.transform)
	if piece.body.is_valid() and piece.shape >= 0:
		PhysicsServer3D.body_set_shape_disabled(piece.body, piece.shape, false)
	if piece.pool:
		piece.pool.set_instance_transform(piece.pool_index, piece.pool_transform)
	if piece.wreck:
		piece.wreck.queue_free()
		piece.wreck = null
	piece.hits = 0
	if piece.far:
		piece.far.set_instance_transform(piece.index, piece.transform)
	if piece.kind == &"feu":
		_set_junction_dead(piece.junction, false)
	if piece.kind == &"boombox":
		Boomboxes.mute(piece.position, false)
	for i in piece.points:
		set_point_broken(i, false)
	if piece.point >= 0:
		set_point_broken(piece.point, false)


func restore_pane(pane: Pane) -> void:
	if not pane.broken:
		return
	pane.broken = false
	_broken_panes.erase(pane)
	if pane.shop:
		pane.shop.repair_glass()
	if pane.wreck:
		pane.wreck.queue_free()
		pane.wreck = null


# --- Geysers ----------------------------------------------------------------------

func _update_jets(delta: float) -> void:
	if _jets.is_empty():
		return
	var vehicles := get_tree().get_nodes_in_group(Vehicle.GROUP)
	for piece: Piece in _jets.duplicate():
		piece.jet_time -= delta
		if piece.jet_time <= 0.0:
			_jets.erase(piece)
			if piece.jet:
				piece.jet.emitting = false
				var audio := piece.jet.get_parent().get_node_or_null(^"Jet") as AudioStreamPlayer3D
				if audio:
					audio.stop()
			continue
		for node in vehicles:
			var v := node as Vehicle
			if v == null or v.on_rails or v.freeze:
				continue
			var rel := v.global_position - piece.position
			if Vector2(rel.x, rel.z).length() > JET_RADIUS + v.data.body_size.x * 0.5:
				continue
			# Le bas de caisse (l'origine du véhicule est sous ses roues).
			var h := rel.y + v.rest_compression() + v.data.ground_clearance
			if h < 0.0 or h > JET_HEIGHT:
				continue
			v.sleeping = false
			v.apply_central_force(Vector3.UP * v.mass * 9.8 * JET_LIFT * (1.0 - h / JET_HEIGHT))


# --- Épaves et effets ---------------------------------------------------------------

## Poteau plié au pied, couché dans le sens du choc, lampe éteinte.
func _bent_pole(piece: Piece, dir: Vector3) -> Node3D:
	var root := _wreck_root(piece)
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropMeshes.dead_mesh(piece.kind, piece.variant)
	var axis := Vector3.UP.cross(dir).normalized()
	var r := Basis(axis, _rng.randf_range(0.75, 1.0))
	var pivot := Vector3(0, 0.45, 0)
	mesh.transform = Transform3D(r, pivot - r * pivot) * Transform3D(Basis(Vector3.UP, piece.yaw), Vector3.ZERO)
	mesh.visibility_range_end = 320.0
	root.add_child(mesh)
	var stub := MeshInstance3D.new()
	stub.mesh = _stub_mesh(piece.kind)
	stub.rotation.y = piece.yaw
	stub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stub.visibility_range_end = 160.0
	root.add_child(stub)
	return root


## Cabine renversée sur le flanc, vitres en miettes.
func _tipped_booth(piece: Piece, dir: Vector3) -> Node3D:
	var root := _wreck_root(piece)
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropMeshes.mesh(piece.kind, piece.variant)
	var axis := Vector3.UP.cross(dir).normalized()
	var r := Basis(axis, _rng.randf_range(1.35, 1.5))
	var pivot := dir * 0.5
	mesh.transform = Transform3D(r, pivot - r * pivot) * Transform3D(Basis(Vector3.UP, piece.yaw), Vector3.ZERO)
	mesh.visibility_range_end = 220.0
	root.add_child(mesh)
	var stub := MeshInstance3D.new()
	stub.mesh = _stub_mesh(piece.kind)
	stub.rotation.y = piece.yaw
	stub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stub.visibility_range_end = 120.0
	root.add_child(stub)
	return root


## Mobilier renversé (tables, étal, palettes) : couché dans le sens du choc,
## un peu plus loin, et des débris au sol.
func _scattered(piece: Piece, dir: Vector3) -> Node3D:
	var root := _wreck_root(piece)
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropMeshes.mesh(piece.kind, piece.variant)
	var axis := Vector3.UP.cross(dir).normalized()
	var r := Basis(axis, _rng.randf_range(1.2, 1.55)) * Basis(Vector3.UP, _rng.randf_range(-0.6, 0.6))
	mesh.transform = Transform3D(r, dir * _rng.randf_range(0.8, 1.8) + Vector3.UP * 0.25) \
			* Transform3D(Basis(Vector3.UP, piece.yaw), Vector3.ZERO)
	mesh.visibility_range_end = 140.0
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	var stub := MeshInstance3D.new()
	stub.mesh = _stub_mesh(piece.kind)
	stub.rotation.y = piece.yaw
	stub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stub.visibility_range_end = 80.0
	root.add_child(stub)
	return root


## Bouche d'incendie arrachée : un moignon et un geyser (avec son bruit).
func _geyser(piece: Piece) -> Node3D:
	var root := _wreck_root(piece)
	var stub := MeshInstance3D.new()
	stub.mesh = _stub_mesh(piece.kind)
	stub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stub)
	var jet := CPUParticles3D.new()
	jet.name = "Geyser"
	jet.amount = 70
	ParticleBuffer.blank(jet)
	jet.lifetime = 1.7
	jet.local_coords = false
	jet.position = Vector3(0, 0.25, 0)
	jet.direction = Vector3.UP
	jet.spread = 5.0
	jet.initial_velocity_min = 10.5
	jet.initial_velocity_max = 12.0
	jet.gravity = Vector3(0, -9.8, 0)
	jet.scale_amount_min = 0.6
	jet.scale_amount_max = 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	jet.scale_amount_curve = grow
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.7)
	quad.material = _water_material()
	jet.mesh = quad
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, JET_HEIGHT + 3.0, 6))
	jet.visibility_range_end = 200.0
	root.add_child(jet)
	piece.jet = jet
	var audio := AudioStreamPlayer3D.new()
	audio.name = "Jet"
	audio.stream = CombatSounds.get_sound(&"jet_eau")
	audio.unit_size = 6.0
	audio.max_distance = 70.0
	audio.volume_db = -6.0
	audio.position = Vector3(0, 1.0, 0)
	root.add_child(audio)
	if is_inside_tree():
		audio.play()
	return root


## Vitrine du décor brisée : l'intérieur noir derrière, des éclats sur les bords.
func _broken_window(pane: Pane) -> Node3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = broken_window_mesh(pane.half)
	# Juste devant la vitrine allumée (elle est éteinte, maintenant).
	mesh.transform = pane.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.035))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 200.0
	add_child(mesh)
	return mesh


func _wreck_root(piece: Piece) -> Node3D:
	var root := Node3D.new()
	root.position = piece.position
	add_child(root)
	return root


func _burst(at: Vector3, direction: Vector3, amount: int, debris := &"verre") -> void:
	var p := _shards[_shard_next]
	_shard_next = (_shard_next + 1) % SHARDS
	p.amount = amount
	ParticleBuffer.blank(p)
	p.global_position = at
	# Matériau lumineux : assombri la nuit, sauf le verre et les braises.
	p.color = DEBRIS[debris]
	if debris != &"verre" and debris != &"braises":
		p.color = p.color.darkened(0.65 * DayNight.night)
	p.scale_amount_max = 1.2 if debris == &"verre" else 2.6
	var d := Vector3(direction.x, 0.0, direction.z)
	p.direction = (d.normalized() + Vector3.UP * 0.6).normalized() if d.length_squared() > 0.01 else Vector3.UP
	p.restart()


func _play(id: StringName, at: Vector3, volume_db := 0.0) -> void:
	var voice := _voices[_voice_next]
	_voice_next = (_voice_next + 1) % VOICES
	voice.stream = CombatSounds.get_sound(id)
	voice.volume_db = volume_db
	voice.pitch_scale = _rng.randf_range(0.9, 1.1)
	voice.global_position = at
	if voice.is_inside_tree():
		voice.play()


func _shard_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 30
	ParticleBuffer.blank(p)
	p.lifetime = 0.9
	p.local_coords = false
	p.spread = 55.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.angle_max = 180.0
	p.color = GLASS_COLOR
	var bit := BoxMesh.new()
	bit.size = Vector3(0.06, 0.005, 0.045)
	# Le matériau des impacts de balles : déjà prêt, pas d'à-coup à la première casse.
	bit.material = CombatFx._glow_material()
	p.mesh = bit
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 6, 8))
	add_child(p)
	return p


func _player_position() -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D if is_inside_tree() else null
	return player.global_position if player else Vector3.INF


# --- Grille -----------------------------------------------------------------------

static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / GRID), floori(p.z / GRID))


static func _add_to(grid: Dictionary, p: Vector3, item: RefCounted) -> void:
	var key := _cell(p)
	if not grid.has(key):
		grid[key] = []
	(grid[key] as Array).append(item)


static func _add_index(grid: Dictionary, p: Vector3, index: int) -> void:
	var key := _cell(p)
	if not grid.has(key):
		grid[key] = []
	(grid[key] as Array).append(index)


static func _near(grid: Dictionary, p: Vector3, radius: float) -> Array:
	var out: Array = []
	var a := _cell(p - Vector3(radius, 0, radius))
	var b := _cell(p + Vector3(radius, 0, radius))
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			out.append_array(grid.get(Vector2i(x, z), []))
	return out


# --- Maillages ----------------------------------------------------------------------

## Ce qui reste debout : le socle (et un bout de mât), ou le moignon de la
## bouche d'incendie, ou le plancher de la cabine.
static func _stub_mesh(kind: StringName) -> ArrayMesh:
	if _stubs.has(kind):
		return _stubs[kind]
	var kit := MeshKit.new()
	match kind:
		&"lampadaire", &"feu", &"horloge":
			kit.add_cylinder(0.16, 0.16, 0.4, 6, Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)), PropMeshes.DARK)
			kit.add_cylinder(0.11, 0.1, 0.5, 6, Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), PropMeshes.METAL)
		&"cabine":
			kit.add_box(Vector3(1.0, 0.06, 1.0), Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), PropMeshes.METAL)
			kit.add_box(Vector3(0.9, 0.02, 0.9), Transform3D(Basis.IDENTITY, Vector3(0, 0.07, 0)), Color(0.1, 0.1, 0.11))
		&"panneau_rue":
			kit.add_cylinder(0.05, 0.035, 0.3, 6, Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), PropMeshes.METAL)
		&"arbre":
			kit.add_cylinder(0.18, 0.15, 0.4, 7, Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)), PropMeshes.WOOD.darkened(0.3))
			kit.add_box(Vector3(1.1, 0.03, 1.1), Transform3D(Basis.IDENTITY, Vector3(0, 0.015, 0)), PropMeshes.DARK)
		&"haie", &"bougainvillier", &"cactus", &"bac_fleurs", &"sacs", &"kiosque", &"cabine_bain":
			_rubble(kit, kind)
		&"terrasse", &"bistrot", &"dominos", &"etal", &"palettes", &"caisses_poisson", &"filets", &"banc", &"velos", &"douche", &"arret_bus":
			# Débris : éclats de bois, une chaise, des papiers.
			for k in 5:
				var a := TAU * k / 5.0 + 0.4
				kit.add_box(Vector3(0.5, 0.03, 0.08), Transform3D(Basis(Vector3.UP, a * 1.7), Vector3(cos(a) * 0.6, 0.015, sin(a) * 0.5)),
						PropMeshes.WOOD.darkened(0.1 * (k % 2)))
			kit.add_box(Vector3(0.22, 0.01, 0.3), Transform3D(Basis(Vector3.UP, 0.7), Vector3(-0.3, 0.01, 0.4)), Color(0.88, 0.86, 0.8))
		_:
			var red := Color(0.85, 0.12, 0.1)
			kit.add_cylinder(0.12, 0.12, 0.22, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.11, 0)), red)
			kit.add_cylinder(0.14, 0.13, 0.05, 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.22, 0)), red.darkened(0.4))
	_stubs[kind] = kit.commit(PropMeshes.material())
	return _stubs[kind]


## Tas de miettes de ce qui s'est effondré : morceaux, terre, feuilles, planches.
static func _rubble(kit: MeshKit, kind: StringName) -> void:
	var colors: Array = {
		&"haie": [StreetMeshes.LEAF, StreetMeshes.LEAF.darkened(0.3), StreetMeshes.WOOD],
		&"bougainvillier": [StreetMeshes.LEAF, Color(0.9, 0.12, 0.55, 0.6), StreetMeshes.CLAY],
		&"cactus": [StreetMeshes.CLAY, StreetMeshes.SOIL, Color(0.25, 0.5, 0.28, 0.6)],
		&"bac_fleurs": [StreetMeshes.STONE, StreetMeshes.SOIL, StreetMeshes.LEAF],
		&"sacs": [Color(0.1, 0.1, 0.11), Color(0.9, 0.88, 0.8), Color(0.75, 0.2, 0.15)],
		&"kiosque": [PropMeshes.WOOD, Color(0.93, 0.9, 0.82), PropMeshes.METAL],
		&"cabine_bain": [StreetMeshes.PLANK, StreetMeshes.CREAM, StreetMeshes.TEAL],
	}[kind]
	var wide := 1.1 if kind == &"kiosque" or kind == &"cabine_bain" else 0.6
	var planks := wide > 1.0
	for k in 16:
		var a := k * 2.4
		var r := wide * sqrt((k + 0.5) / 16.0)
		var size := Vector3(0.9, 0.05, 0.16) if planks and k % 2 == 0 else Vector3(0.24, 0.12, 0.18) * (1.0 - 0.03 * k)
		var tilt := Basis(Vector3.UP, a * 1.3) * Basis(Vector3.RIGHT, 0.25 * (k % 3 - 1))
		kit.add_box(size, Transform3D(tilt, Vector3(cos(a) * r, 0.05 + 0.14 * (1.0 - r / wide), sin(a) * r)), colors[k % 3])


## Vitrine brisée (taille `half`) : fond noir et éclats de verre en dents de
## scie le long du cadre.
static func broken_window_mesh(half: Vector2) -> ArrayMesh:
	var key := "%.1f/%.1f" % [half.x, half.y]
	if _window_meshes.has(key):
		return _window_meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var kit := MeshKit.new()
	var dark := Color(0.04, 0.035, 0.04)
	# Faces vers -Z (la rue).
	kit.add_quad(Vector3(half.x, -half.y, 0), Vector3(half.x, half.y, 0), Vector3(-half.x, half.y, 0), Vector3(-half.x, -half.y, 0), dark)
	# Éclats : des triangles posés sur chaque bord, pointe vers le milieu.
	var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var inward := (Vector2.ZERO - (a + b) * 0.5).normalized()
		var length := a.distance_to(b)
		var count := maxi(int(length / 0.35), 2)
		for k in count:
			var t0 := float(k) / count
			var t1 := float(k + 1) / count
			var tip := a.lerp(b, rng.randf_range(t0, t1)) + inward * rng.randf_range(0.12, 0.5)
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var shade := GLASS_COLOR.darkened(rng.randf_range(0.0, 0.35))
			kit.add_triangle(Vector3(p0.x, p0.y, -0.005), Vector3(p1.x, p1.y, -0.005), Vector3(tip.x, tip.y, -0.005), shade)
	_window_meshes[key] = kit.commit(MeshKit.vertex_color_material(0.2))
	return _window_meshes[key]


static func _water_material() -> StandardMaterial3D:
	if _water == null:
		_water = StandardMaterial3D.new()
		_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_water.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		# Sans elle, une particule pas encore née (échelle zéro) est dessinée en
		# grand et en noir (premier dérapage de chaque voiture).
		_water.billboard_keep_scale = true
		_water.vertex_color_use_as_albedo = true
		_water.albedo_color = Color(0.82, 0.9, 1.0, 0.55)
		_water.albedo_texture = VehicleModel._puff_texture()
	return _water
