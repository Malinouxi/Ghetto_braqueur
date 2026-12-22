class_name SaveGame
extends RefCounted
## Sauvegarde de la partie : un seul emplacement, en JSON dans user://.
##
## On sauvegarde en dormant à la planque (Hideout) et, plus tard, après chaque
## mission réussie. On recharge au lancement du jeu, devant la planque.
## Le fichier porte un numéro de version : `migrate()` met les anciennes
## sauvegardes à jour quand le format change (une étape par version).

## 2 (Bitume 5/6) : garage de la planque (`flags["garage"]`, fiches de voitures).
const VERSION := 2

## Fichier de sauvegarde (les tests en prennent un autre).
static var path := "user://partie.json"
## La sauvegarde a déjà été relue depuis le lancement : en revenant du circuit
## d'essai, on garde la partie en cours au lieu de la recharger.
static var loaded_once := false


static func exists() -> bool:
	return FileAccess.file_exists(path)


## L'état de la partie à écrire (GameState, plus l'heure du jour).
static func capture(hour: float) -> Dictionary:
	return {
		"version": VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"day": GameState.day,
		"hour": snappedf(hour, 0.01),
		"money": GameState.money,
		"health": snappedf(GameState.health, 0.1),
		"armor": snappedf(GameState.armor, 0.1),
		"arsenal": GameState.arsenal.to_dict(),
		"flags": GameState.flags.duplicate(true),
	}


## Écrit d'abord dans un fichier à côté, puis le renomme : une coupure en
## pleine écriture ne détruit pas l'ancienne sauvegarde.
static func write(data: Dictionary) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_warning("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	if dir.file_exists(path.get_file()):
		dir.remove(path.get_file())
	return dir.rename(temp.get_file(), path.get_file()) == OK


## Sauvegarde maintenant (heure du monde donnée).
static func save(hour: float) -> bool:
	return write(capture(hour))


## La sauvegarde relue et mise à jour, ou {} s'il n'y en a pas (ou si elle est
## illisible, ou d'une version future).
static func read() -> Dictionary:
	if not exists():
		return {}
	var json := JSON.new()
	var parsed: Variant = json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null
	if not parsed is Dictionary:
		push_warning("Sauvegarde illisible : %s" % path)
		return {}
	return migrate(parsed)


## Met une sauvegarde d'une ancienne version au format actuel.
static func migrate(data: Dictionary) -> Dictionary:
	var version := int(data.get("version", 0))
	if version > VERSION:
		push_warning("Sauvegarde d'une version plus récente (%d)" % version)
		return {}
	# Version 0 : rien à reprendre (le format commence à 1).
	if version < 2:
		# Garage de la planque : vide.
		var flags: Variant = data.get("flags", {})
		if flags is Dictionary and not (flags as Dictionary).get("garage") is Array:
			(flags as Dictionary)["garage"] = []
	data["version"] = VERSION
	return data


## Applique une sauvegarde relue à GameState. Renvoie l'heure à remettre.
static func apply(data: Dictionary) -> float:
	GameState.new_game()
	GameState.day = maxi(int(data.get("day", 1)), 1)
	GameState.money = int(data.get("money", GameState.START_MONEY))
	GameState.health = clampf(float(data.get("health", GameState.MAX_HEALTH)), 1.0, GameState.MAX_HEALTH)
	GameState.health_changed.emit(GameState.health, 0.0)
	GameState.armor = float(data.get("armor", 0.0))
	GameState.arsenal.from_dict(data.get("arsenal", {}))
	var flags: Variant = data.get("flags", {})
	if flags is Dictionary:
		GameState.flags = (flags as Dictionary).duplicate(true)
	GameState.outfit_changed.emit(Outfits.current())
	return fposmod(float(data.get("hour", 8.0)), 24.0)


static func erase() -> void:
	for file: String in [path, path + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
