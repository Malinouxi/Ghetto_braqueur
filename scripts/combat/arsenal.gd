class_name Arsenal
extends RefCounted
## Les armes de l'héroïne et leurs munitions (une instance dans GameState).
## Les poings sont toujours là ; une arme à feu a un chargeur et une réserve.

signal changed

const FISTS := &"poings"

var owned: Array[StringName] = [FISTS]
var current: StringName = FISTS
## Balles dans le chargeur, et en réserve, par arme à feu.
var clip := {}
var reserve := {}


func reset() -> void:
	owned.assign([FISTS])
	current = FISTS
	clip.clear()
	reserve.clear()
	changed.emit()


func has(id: StringName) -> bool:
	return owned.has(id)


func weapon() -> WeaponData:
	return WeaponCatalog.find(current)


## Donne l'arme (si elle manque) et des munitions. `select` : on la prend en main.
func give(id: StringName, ammo := 0, select := true) -> void:
	var data := WeaponCatalog.find(id)
	if data == null:
		return
	if not has(id):
		owned.append(id)
		owned.sort_custom(func(a: StringName, b: StringName) -> bool:
			return WeaponCatalog.order_of(a) < WeaponCatalog.order_of(b))
		clip[id] = 0
		reserve[id] = 0
		if select:
			current = id
	if data.is_gun() and ammo > 0:
		reserve[id] = int(reserve.get(id, 0)) + ammo
		if int(clip.get(id, 0)) == 0:
			_refill(id)
	changed.emit()


func clip_ammo(id := current) -> int:
	return int(clip.get(id, 0))


func reserve_ammo(id := current) -> int:
	return int(reserve.get(id, 0))


func total_ammo(id := current) -> int:
	return clip_ammo(id) + reserve_ammo(id)


## Une arme utilisable : de corps à corps, ou avec des munitions.
func is_usable(id: StringName) -> bool:
	var data := WeaponCatalog.find(id)
	return data != null and has(id) and (data.melee or total_ammo(id) > 0)


func select(id: StringName) -> bool:
	if not has(id):
		return false
	if id != current:
		current = id
		changed.emit()
	return true


## Arme suivante (on saute les armes à feu vides). Renvoie l'arme en main.
func next() -> StringName:
	var start := owned.find(current)
	for step in range(1, owned.size() + 1):
		var id := owned[(start + step) % owned.size()]
		if is_usable(id):
			select(id)
			break
	return current


func can_fire() -> bool:
	var data := weapon()
	return data.melee or clip_ammo() > 0


## Une balle de moins dans le chargeur.
func consume() -> void:
	if weapon().melee:
		return
	clip[current] = maxi(clip_ammo() - 1, 0)
	changed.emit()


func can_reload() -> bool:
	var data := weapon()
	return data.is_gun() and clip_ammo() < data.clip_size and reserve_ammo() > 0


func reload() -> void:
	_refill(current)
	changed.emit()


func _refill(id: StringName) -> void:
	var data := WeaponCatalog.find(id)
	if data == null or data.melee:
		return
	var n := mini(data.clip_size - clip_ammo(id), reserve_ammo(id))
	clip[id] = clip_ammo(id) + n
	reserve[id] = reserve_ammo(id) - n
