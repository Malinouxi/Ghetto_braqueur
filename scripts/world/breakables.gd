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

const KINDS := [&"lampadaire", &"feu", &"cabine", &"bouche_incendie", &"terrasse", &"bistrot", &"etal", &"palettes", &"cartons",
		&"barriere", &"panneau_travaux"]
## Ce qui se renverse et s'éparpille (jalon « Monde ») : tables et chaises des
## terrasses, étals, palettes, cartons.
const FURNITURE := [&"terrasse", &"bistrot", &"etal", &"palettes", &"cartons", &"barriere", &"panneau_travaux"]
## Vitesse de choc (m/s) qui casse l'objet ; moins vite, on s'arrête dessus.
const BREAK_SPEED := {&"lampadaire": 6.0, &"feu": 6.0, &"cabine": 9.0, &"bouche_incendie": 1.5,
		&"terrasse": 1.5, &"bistrot": 1.5, &"etal": 2.0, &"palettes": 3.0, &"cartons": 1.0,
		&"barriere": 1.5, &"panneau_travaux": 1.0}
## Vitesse perdue au choc (fraction).
const SLOWDOWN := {&"lampadaire": 0.2, &"feu": 0.2, &"cabine": 0.35, &"bouche_incendie": 0.03,
		&"terrasse": 0.04, &"bistrot": 0.03, &"etal": 0.08, &"palettes": 0.12, &"cartons": 0.02,
		&"barriere": 0.04, &"panneau_travaux": 0.02}
## Rayon de l'objet au sol (m).
const RADIUS := {&"lampadaire": 0.12, &"feu": 0.12, &"cabine": 0.5, &"bouche_incendie": 0.2,
		&"terrasse": 1.2, &"bistrot": 0.8, &"etal": 0.9, &"palettes": 0.8, &"cartons": 0.5,
		&"barriere": 1.2, &"panneau_travaux": 0.45}
## Une voiture lancée contre une vitrine la fait éclater (m/s).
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
const VOICES := 4
const GLASS_COLOR := Color(0.72, 0.86, 0.95)


## Un objet du mobilier qui se casse.
class Piece:
	extends RefCounted
	var kind: StringName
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
var pieces: Array[Piece] = []
var panes: Array[Pane] = []

var _grid := {}
var _pane_grid := {}
var _broken_pieces: Array[Piece] = []
var _broken_panes: Array[Pane] = []
var _jets: Array[Piece] = []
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


func _ready() -> void:
	name = "Casse"
	add_to_group(GROUP)
	_broken_points.clear()
	_rng.randomize()
	if map:
		var booths := {}
		for i in map.scenario_points.size():
			var p := map.scenario_points[i]
			if p.kind == &"cabine":
				booths[_cell(p.position)] = (booths.get(_cell(p.position), []) as Array) + [i]
		for prop in map.props:
			if prop_slots.has(prop):
				var piece := add_prop(prop, prop_slots[prop], pool_slots.get(prop, []))
				if piece.kind == &"cabine":
					for i: int in booths.get(_cell(prop.position), []):
						if map.scenario_points[i].position.distance_to(prop.position) < 0.8:
							piece.point = i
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
	for id: StringName in [&"verre", &"tole", &"jet_eau"]:
		CombatSounds.get_sound(id)
	for kind: StringName in KINDS:
		_stub_mesh(kind)
	for kind: StringName in [&"lampadaire", &"feu"]:
		PropMeshes.dead_mesh(kind)
	_water_material()


func _exit_tree() -> void:
	_broken_points.clear()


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
		var r: float = RADIUS[item.kind]
		# Vitesse à laquelle on fonce sur l'objet (dessus : toute la vitesse).
		var closing := speed if dist < 0.001 else Vector2(local_vel.x, local_vel.z).dot(off / dist)
		if dist - r > maxf(closing, 0.0) * delta * 1.5 + 0.08:
			continue
		if closing >= float(BREAK_SPEED[item.kind]):
			break_piece(item, vel)
			v.linear_velocity *= 1.0 - float(SLOWDOWN[item.kind])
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

## Casse l'objet, poussé dans le sens de `push` (vitesse de la voiture).
func break_piece(piece: Piece, push: Vector3) -> void:
	if piece.broken:
		return
	piece.broken = true
	_broken_pieces.append(piece)
	piece.multimesh.set_instance_transform(piece.index, Transform3D(Basis.from_scale(Vector3.ZERO), piece.position))
	if piece.body.is_valid() and piece.shape >= 0:
		PhysicsServer3D.body_set_shape_disabled(piece.body, piece.shape, true)
	if piece.pool:
		piece.pool.set_instance_transform(piece.pool_index, Transform3D(Basis.from_scale(Vector3.ZERO), piece.position))
	var dir := Vector3(push.x, 0.0, push.z)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Basis(Vector3.UP, piece.yaw) * Vector3.FORWARD
	var top := piece.position + Vector3.UP
	match piece.kind:
		&"lampadaire", &"feu":
			piece.wreck = _bent_pole(piece, dir)
			_play(&"tole", top)
			if piece.kind == &"feu":
				_set_junction_dead(piece.junction, true)
		&"cabine":
			piece.wreck = _tipped_booth(piece, dir)
			_play(&"tole", top)
			_play(&"verre", top)
			_burst(top, dir, 40)
			if piece.point >= 0:
				set_point_broken(piece.point, true)
		&"bouche_incendie":
			piece.wreck = _geyser(piece)
			_play(&"tole", piece.position, -4.0)
			piece.jet_time = JET_TIME
			_jets.append(piece)
		_:
			piece.wreck = _scattered(piece, dir)
			_play(&"tole", top, -8.0)
			_burst(top, dir, 18)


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
func smash_around(at: Vector3, radius: float) -> void:
	for piece: Piece in _near(_grid, at, radius):
		if piece.position.distance_to(at) <= radius:
			break_piece(piece, piece.position - at)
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
	if piece.kind == &"feu":
		_set_junction_dead(piece.junction, false)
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
	mesh.mesh = PropMeshes.dead_mesh(piece.kind)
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
	mesh.mesh = PropMeshes.mesh(piece.kind)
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
	mesh.mesh = PropMeshes.mesh(piece.kind)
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


func _burst(at: Vector3, direction: Vector3, amount: int) -> void:
	var p := _shards[_shard_next]
	_shard_next = (_shard_next + 1) % SHARDS
	p.amount = amount
	ParticleBuffer.blank(p)
	p.global_position = at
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
		&"lampadaire", &"feu":
			kit.add_cylinder(0.16, 0.16, 0.4, 6, Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)), PropMeshes.DARK)
			kit.add_cylinder(0.11, 0.1, 0.5, 6, Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), PropMeshes.METAL)
		&"cabine":
			kit.add_box(Vector3(1.0, 0.06, 1.0), Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), PropMeshes.METAL)
			kit.add_box(Vector3(0.9, 0.02, 0.9), Transform3D(Basis.IDENTITY, Vector3(0, 0.07, 0)), Color(0.1, 0.1, 0.11))
		&"terrasse", &"bistrot", &"etal", &"palettes", &"cartons", &"barriere", &"panneau_travaux":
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
	_stubs[kind] = kit.commit(MeshKit.vertex_color_material(0.75))
	return _stubs[kind]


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
