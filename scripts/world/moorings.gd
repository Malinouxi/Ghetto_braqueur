class_name Moorings
extends Node3D
## Bateaux pilotables posés à leur place (J7) : hors-bords et vedettes de la
## marina (Seaside.DRIVABLE), jet-skis de la location de la plage, hors-bord
## des contrebandiers à l'Îlot (Islet).
##
## De loin, ce ne sont que des copies (un MultiMesh par modèle et par
## couleur, trois appels de dessin pour toute une rangée) qui suivent la houle.
## À moins de ACTIVE_RADIUS m de l'héroïne (à pied, à la nage ou en bateau),
## la copie cède la place à un vrai bateau au mouillage (Boat) : on peut y
## monter, le heurter, le voler. Une place dont le bateau est parti reste vide
## tant qu'elle est dans le coin (comme ParkedCars) ; un bateau abandonné loin
## de tout disparaît.
##
## Location : prendre un jet-ski coûte son prix (`rental_price`) ; sans
## l'argent, c'est du vol (délit « vol_bateau »), et le loueur crie au voleur.

const ACTIVE_RADIUS := 35.0
const RELEASE_RADIUS := 55.0
## Au-delà, une place vide se regarnit et un bateau abandonné disparaît.
const DESPAWN_RADIUS := 320.0
## Les copies ne suivent la houle qu'à cette distance de la caméra.
const BOB_RANGE := 260.0
const VIS_RANGE := 700.0
const TICK := 0.25
## Couleurs par modèle (tirées par place, graine fixe).
const PAINTS := {
	"cigarro_veloz": [Color(0.8, 0.08, 0.1), Color(0.06, 0.06, 0.07), Color(0.95, 0.95, 0.93)],
	"bling_bling_32": [Color(0.1, 0.45, 0.6), Color(0.08, 0.14, 0.3)],
	"delfin_900": [Color(0.95, 0.35, 0.6), Color(1.0, 0.75, 0.1), Color(0.2, 0.75, 0.85)],
}
const RENTAL_LINES: Array[String] = [
	"Location : %d $. « Ramenez-le entier, señorita ! »",
	"Location : %d $. « Pas de cascade près des baigneurs, hein ! »",
]
const THEFT_LINES: Array[String] = [
	"Le loueur : « Au voleur ! Mon jet-ski ! »",
	"Le loueur : « Hé ! On paie d'abord ! Police ! »",
]

var map: IslandMap

## Places : {"file", "data", "position" (à la flottaison), "yaw", "paint",
## "price" (0 : pas une location), "group", "slot"}.
var spots: Array[Dictionary] = []
## Une copie par (modèle, couleur) : {"mesh": MultiMeshInstance3D, "spots": [...]}.
var _groups: Array[Dictionary] = []
## Place → vrai bateau au mouillage.
var _boats := {}
## Places dont le bateau est parti (vides tant qu'on est dans le coin).
var _taken := {}
## Bateaux partis de leur place (pris, puis laissés quelque part).
var _loose: Array[Boat] = []
var _timer := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_collect()
	_build_groups()
	EventBus.vehicle_entered.connect(_on_vehicle_entered)


func _collect() -> void:
	for boat: Dictionary in map.marina.get("boats", []):
		var kind: StringName = boat["kind"]
		if Seaside.DRIVABLE.has(kind):
			_add_spot(Seaside.DRIVABLE[kind], boat["position"], boat["yaw"], 0)
	var rental: Dictionary = map.beach.get("rental", {})
	for p: Vector3 in rental.get("skis", PackedVector3Array()):
		_add_spot(Seaside.RENTAL_BOAT, p, rental["yaw"], rental["price"])
	# Le hors-bord noir des contrebandiers, au ponton de l'Îlot.
	var smugglers: Dictionary = map.islet.get("boat", {})
	if not smugglers.is_empty():
		_add_spot(smugglers["file"], smugglers["position"], smugglers["yaw"], 0, Islet.BOAT_PAINT)


## Ajoute une place (aussi pour les tests) ; `paint` imposée, ou tirée au sort
## (graine fixe) parmi PAINTS si sa composante rouge est négative.
func _add_spot(file: String, at: Vector3, yaw: float, price: int, paint := Color(-1, 0, 0)) -> void:
	var data := VehicleCatalog.boat(file)
	if data == null:
		return
	if paint.r < 0.0:
		var paints: Array = PAINTS.get(file, [data.body_color])
		_rng.seed = IslandGenerator.spot_seed(Seaside.SALT + 7, at)
		paint = paints[_rng.randi() % paints.size()]
	spots.append({"file": file, "data": data, "position": Vector3(at.x, 0.0, at.z), "yaw": yaw,
			"paint": paint, "price": price, "group": -1, "slot": -1})


func _build_groups() -> void:
	var by_key := {}
	for i in spots.size():
		var spot := spots[i]
		var key := "%s/%s" % [spot["file"], (spot["paint"] as Color).to_html()]
		if not by_key.has(key):
			by_key[key] = _groups.size()
			_groups.append({"spots": PackedInt32Array()})
		var g: int = by_key[key]
		spot["group"] = g
		spot["slot"] = (_groups[g]["spots"] as PackedInt32Array).size()
		var list: PackedInt32Array = _groups[g]["spots"]
		list.append(i)
		_groups[g]["spots"] = list
	for g in _groups.size():
		var list: PackedInt32Array = _groups[g]["spots"]
		var first := spots[list[0]]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = VehicleModel.body_mesh(first["data"], first["paint"])
		mm.instance_count = list.size()
		var instance := MultiMeshInstance3D.new()
		instance.name = "Amarres_%d" % g
		instance.multimesh = mm
		instance.visibility_range_end = VIS_RANGE
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Les copies sont reposées sur la houle à chaque image (_process) : pas
		# d'interpolation physique (avertissement de Godot sinon).
		instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(instance)
		_groups[g]["mesh"] = instance
		for slot in list.size():
			mm.set_instance_transform(slot, _bob_transform(spots[list[slot]]))


## La copie posée sur la houle à sa place, penchée comme elle.
static func _bob_transform(spot: Dictionary) -> Transform3D:
	var p: Vector3 = spot["position"]
	var slope := Sea.slope_at(p.x, p.z) * 0.6 if Sea.active() else Vector2.ZERO
	var tilt := Basis.from_euler(Vector3(-slope.y, 0.0, slope.x))
	var height := Sea.height_at(p.x, p.z) if Sea.active() else 0.0
	return Transform3D(tilt * Basis(Vector3.UP, spot["yaw"]), Vector3(p.x, height, p.z))


## Une place sans copie (son vrai bateau est là, ou il est parti).
func _hidden(idx: int) -> bool:
	return _boats.has(idx) or _taken.has(idx)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	for group in _groups:
		var mm := (group["mesh"] as MultiMeshInstance3D).multimesh
		var list: PackedInt32Array = group["spots"]
		for slot in list.size():
			var idx := list[slot]
			var spot := spots[idx]
			if _hidden(idx):
				mm.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ZERO), spot["position"]))
			elif eye.distance_squared_to(spot["position"]) < BOB_RANGE * BOB_RANGE:
				mm.set_instance_transform(slot, _bob_transform(spot))


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = TICK
	refresh()


## Ce que l'héroïne contrôle : elle, ou son véhicule.
func _center() -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return Vector3.INF
	return player.vehicle.global_position if player.vehicle else player.global_position


## Vrais bateaux près d'elle, copies ailleurs ; places vides regarnies de loin.
func refresh() -> void:
	var center := _center()
	if center == Vector3.INF:
		return
	for idx in spots.size():
		var spot := spots[idx]
		var d: float = Vector2(center.x - spot["position"].x, center.z - spot["position"].z).length()
		if _boats.has(idx):
			var boat := _boats[idx] as Boat
			if not is_instance_valid(boat):
				_boats.erase(idx)
				_taken[idx] = true
			elif boat.driver != null or not boat.moored or _left_spot(boat, spot):
				# Parti (pris, poussé) : la place reste vide.
				_boats.erase(idx)
				_taken[idx] = true
				_loose.append(boat)
			elif d > RELEASE_RADIUS:
				boat.queue_free()
				_boats.erase(idx)
		elif _taken.has(idx):
			if d > DESPAWN_RADIUS:
				_taken.erase(idx)
		elif d < ACTIVE_RADIUS:
			_spawn(idx)
	for i in range(_loose.size() - 1, -1, -1):
		var boat := _loose[i]
		if not is_instance_valid(boat):
			_loose.remove_at(i)
		elif boat.driver == null and boat.global_position.distance_to(center) > DESPAWN_RADIUS:
			boat.queue_free()
			_loose.remove_at(i)


static func _left_spot(boat: Boat, spot: Dictionary) -> bool:
	var p: Vector3 = spot["position"]
	return Vector2(boat.global_position.x - p.x, boat.global_position.z - p.z).length() > 3.0


func _spawn(idx: int) -> void:
	var spot := spots[idx]
	var boat := Boat.create_boat(spot["data"])
	boat.paint = spot["paint"]
	boat.transform = Transform3D(Basis(Vector3.UP, spot["yaw"]), spot["position"])
	boat.set_meta(&"mooring", idx)
	if int(spot["price"]) > 0:
		boat.set_meta(&"rental_price", int(spot["price"]))
	add_child(boat)
	boat.moor()
	_boats[idx] = boat


## Le vrai bateau d'une place (tests), ou null.
func boat_at(idx: int) -> Boat:
	var boat: Variant = _boats.get(idx)
	return boat if boat != null and is_instance_valid(boat) else null


## Elle prend un bateau amarré : la place reste vide ; une location se paie
## (ou se vole, sous les yeux du loueur).
func _on_vehicle_entered(vehicle: Node3D) -> void:
	if not vehicle.has_meta(&"mooring") or vehicle.get_parent() != self:
		return
	var idx: int = vehicle.get_meta(&"mooring")
	_taken[idx] = true
	if not vehicle.has_meta(&"rental_price"):
		return
	var price: int = vehicle.get_meta(&"rental_price")
	vehicle.remove_meta(&"rental_price")
	var player := get_tree().get_first_node_in_group(&"player")
	if GameState.spend(price):
		EventBus.toast_requested.emit(RENTAL_LINES[_rng.randi() % RENTAL_LINES.size()] % price)
	else:
		EventBus.toast_requested.emit(THEFT_LINES[_rng.randi() % THEFT_LINES.size()])
		EventBus.crime_committed.emit(&"vol_bateau", vehicle.global_position, 1, player)
