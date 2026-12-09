class_name HeliPads
extends Node3D
## Les hélicoptères des hélistations (J7, IslandMap.helipads) : un vrai
## Helicopter posé sur chaque aire dès le chargement (endormi, il ne coûte
## rien). Pris et laissé ailleurs, abîmé ou en épave, il est remis sur son
## aire, comme neuf, quand elle est loin de l'aire et de lui.

## Distance (m) au-delà de laquelle on peut le remettre en place sans qu'elle le voie.
const RETURN_FAR := 350.0
## Plus loin que ça de son aire, il en est parti.
const AWAY := 25.0
## On vérifie une fois toutes ces images de physique.
const CHECK_EVERY := 90

var map: IslandMap
## Un hélicoptère par aire (même ordre que map.helipads), ou null.
var helis: Array[Helicopter] = []
var _ids: Array[int] = []
var _frame := 0


func _ready() -> void:
	for i in map.helipads.size():
		helis.append(null)
		_ids.append(0)
		_spawn(i)


## L'hélicoptère de l'aire `index`, posé dessus.
func _spawn(index: int) -> void:
	var pad := map.helipads[index]
	var data := VehicleCatalog.aircraft(pad["heli"])
	if data == null:
		return
	var heli := Helicopter.create_heli(data)
	heli.transform = Helipads.heli_transform(pad)
	heli.set_meta(&"helipad", index)
	add_child(heli)
	helis[index] = heli
	_ids[index] = heli.get_instance_id()


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame % CHECK_EVERY != 0:
		return
	var world := IslandWorld.current
	if world == null or not world.is_ready:
		return
	var her := world.actor_position()
	for i in helis.size():
		refresh(i, her)


## Remet l'hélicoptère de l'aire `index` en place si elle (en `her`) est loin.
func refresh(index: int, her: Vector3) -> void:
	var pad: Vector3 = map.helipads[index]["position"]
	if her.distance_to(pad) < RETURN_FAR:
		return
	var heli: Helicopter = null
	if is_instance_valid(instance_from_id(_ids[index])):
		heli = helis[index]
	if heli != null:
		if heli.driver != null:
			return
		var moved := heli.global_position.distance_to(pad) > AWAY
		if not moved and not heli.is_wrecked() and heli.health > 0.99:
			return
		if her.distance_to(heli.global_position) < RETURN_FAR:
			return
		heli.queue_free()
	_spawn(index)
