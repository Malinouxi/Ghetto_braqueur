class_name WeaponCatalog
extends RefCounted
## Toutes les armes du jeu, dans l'ordre où on les fait défiler.

const ORDER: Array[StringName] = [&"poings", &"batte", &"rouleau", &"fer_7", &"hachoir", &"pistolet", &"pistolet_or", &"pm", &"pompe", &"fusil_chasse", &"harpon", &"minigun", &"lance_flammes", &"grenade", &"molotov", &"balles_golf", &"roquettes"]

static var _cache := {}


## Charge data/weapons/<id>.tres (mis en cache), ou null si l'arme n'existe pas.
static func find(id: StringName) -> WeaponData:
	if not _cache.has(id):
		var path := "res://data/weapons/%s.tres" % id
		_cache[id] = load(path) as WeaponData if ResourceLoader.exists(path) else null
	return _cache[id]


static func order_of(id: StringName) -> int:
	return ORDER.find(id)


static func load_all() -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	for id in ORDER:
		var data := find(id)
		if data:
			out.append(data)
	return out
