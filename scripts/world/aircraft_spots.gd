class_name AircraftSpots
extends Node3D
## Les appareils qui attendent (J7) : un hélicoptère sur chaque hélistation
## (IslandMap.helipads) et les avionnettes de l'aérodrome (celles de
## `map.airfield["planes"]` qui ont un fichier « plane »), de vrais Aircraft
## dès le chargement (endormis, ils ne coûtent rien). Pris et laissé ailleurs,
## abîmé ou en épave, un appareil est remis à sa place, comme neuf, quand elle
## est loin de la place et de lui.

## Distance (m) au-delà de laquelle on peut le remettre en place sans qu'elle le voie.
const RETURN_FAR := 350.0
## Plus loin que ça de sa place, il en est parti.
const AWAY := 25.0
## Les appareils de fuite (« lazy ») existent quand elle est à moins de ça de
## leur place, et disparaissent au-delà de LAZY_FAR s'ils n'ont pas bougé.
const LAZY_NEAR := 420.0
const LAZY_FAR := 560.0
## On vérifie une fois toutes ces images de physique.
const CHECK_EVERY := 90

var map: IslandMap
## Les places : {"position", "transform", "file" (data/aircraft)},
## hélistations d'abord (même ordre que map.helipads), puis les avions.
var spots: Array[Dictionary] = []
## Un appareil par place (même ordre que `spots`), ou null.
var crafts: Array[Aircraft] = []
var _ids: Array[int] = []
## Places prises par une mission (Cabines 6/6, l'hélicoptère du promoteur) :
## index → instance_id de ce qui l'occupe ; rien n'y revient tant qu'il existe.
var held := {}
var _frame := 0


## Les places d'un plan : hélistations, avionnettes de l'aérodrome, puis les
## autres (IslandMap.aircraft_spots).
static func spots_of(island: IslandMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pad: Dictionary in island.helipads:
		out.append({"position": pad["position"], "transform": Helipads.heli_transform(pad), "file": pad["heli"]})
	if island.airfield.has("planes"):
		for plane: Dictionary in island.airfield["planes"]:
			if plane.has("plane"):
				var at: Vector3 = plane["position"]
				out.append({"position": at, "file": plane["plane"],
						"transform": rest_transform(VehicleCatalog.aircraft(plane["plane"]), at, float(plane["yaw"]))})
	for spot: Dictionary in island.aircraft_spots:
		out.append({"position": spot["position"], "file": spot["file"], "afloat": spot.get("afloat", false),
				"lazy": spot.get("lazy", false), "transform": rest_transform(VehicleCatalog.aircraft(spot["file"]), spot["position"], float(spot["yaw"]))})
	return out


## Posé en `at`, au cap `yaw` : un hélicoptère centré sur son rotor, un avion
## sur ses roues (sur sa queue s'il a la roulette derrière).
static func rest_transform(data: VehicleData, at: Vector3, yaw: float) -> Transform3D:
	if data.is_plane():
		return PlaneModel.parked_transform(data, at, yaw)
	var basis := Basis(Vector3.UP, yaw)
	return Transform3D(basis, at - basis * Vector3(0.0, 0.0, HeliModel.rotor_middle(data)) + Vector3.UP * 0.05)


func _ready() -> void:
	spots = spots_of(map)
	for i in spots.size():
		crafts.append(null)
		_ids.append(0)
		if not spots[i].get("lazy", false):
			_spawn(i)


## L'appareil de la place `index`, posé dessus.
func _spawn(index: int) -> void:
	var spot := spots[index]
	var data := VehicleCatalog.aircraft(spot["file"])
	if data == null:
		return
	var craft := VehicleCatalog.instantiate(data) as Aircraft
	craft.transform = spot["transform"]
	craft.set_meta(&"spot", index)
	add_child(craft)
	if spot.get("afloat", false) and craft is Seaplane:
		(craft as Seaplane).moor()
	crafts[index] = craft
	_ids[index] = craft.get_instance_id()


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame % CHECK_EVERY != 0:
		return
	var world := IslandWorld.current
	if world == null or not world.is_ready:
		return
	var her := world.actor_position()
	for i in crafts.size():
		refresh(i, her)


## Remet l'appareil de la place `index` en place si elle (en `her`) est loin.
func refresh(index: int, her: Vector3) -> void:
	if held.has(index):
		if is_instance_valid(instance_from_id(int(held[index]))):
			return
		held.erase(index)
	var at: Vector3 = spots[index]["position"]
	if spots[index].get("lazy", false) and _refresh_lazy(index, her.distance_to(at)):
		return
	if her.distance_to(at) < RETURN_FAR:
		return
	var craft: Aircraft = null
	if is_instance_valid(instance_from_id(_ids[index])):
		craft = crafts[index]
	if craft != null:
		if craft.driver != null:
			return
		var moved := craft.global_position.distance_to(at) > AWAY
		if not moved and not craft.is_wrecked() and craft.health > 0.99:
			return
		if her.distance_to(craft.global_position) < RETURN_FAR:
			return
		craft.queue_free()
	_spawn(index)


## Un appareil « lazy » : créé quand elle approche, retiré quand elle s'en va
## s'il n'a pas servi. Vrai si c'est réglé pour cette fois.
func _refresh_lazy(index: int, distance: float) -> bool:
	var alive := is_instance_valid(instance_from_id(_ids[index]))
	if not alive:
		if distance < LAZY_NEAR and distance > 60.0:
			_spawn(index)
		return true
	if distance < LAZY_FAR:
		return false
	var craft := crafts[index]
	if craft != null and craft.driver == null and craft.global_position.distance_to(spots[index]["position"]) < AWAY:
		crafts[index] = null
		_ids[index] = 0
		craft.queue_free()
		return true
	return false
