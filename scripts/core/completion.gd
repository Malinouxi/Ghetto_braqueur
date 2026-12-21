class_name Completion
extends RefCounted
## Cabines (3/6) : le pourcentage de jeu complété (carnet du menu pause) :
## une liste de choses à faire, chacune avec son poids (`WEIGHTS`) ; une ligne
## à moitié faite compte à moitié. Tout vient de GameState.flags.
## `info` (voir `info_for`) : ce que seule l'île sait (nombre de sauts) ; sans
## elle, la ligne est sautée.

## [intitulé, poids], dans l'ordre du carnet.
const WEIGHTS := {
	&"missions": ["Missions", 40.0],
	&"defis": ["Défis des cabines réussis", 6.0],
	&"cassettes": ["Cassettes pirates", 8.0],
	&"flamants": ["Flamants de Don Fortuna", 4.0],
	&"sauts": ["Sauts uniques", 6.0],
	&"courses": ["Courses terminées", 8.0],
	&"territoires": ["Territoires pris", 10.0],
	&"affaires": ["Business achetés", 8.0],
}

static var _challenges: Array[StringName] = []
static var _missions: Array[StringName] = []


## Ce que l'île sait : nombre de tremplins (terre et mer).
static func info_for(world: IslandWorld) -> Dictionary:
	if not is_instance_valid(world) or world.map == null:
		return {}
	return {"sauts": world.map.jumps.size(), "sauts_mer": IslandLayout.SEA_JUMPS.size()}


## [intitulé, fait, total, poids] pour chaque chose à faire.
static func items(info := {}) -> Array:
	var out: Array = []
	out.append(_item(&"missions", _done_missions(), _mission_ids().size()))
	var challenges := _challenge_ids()
	var passed := 0
	for id in challenges:
		if int(GameState.flags.get(PayphoneCalls.count_flag(id), 0)) > 0:
			passed += 1
	out.append(_item(&"defis", passed, challenges.size()))
	out.append(_item(&"cassettes", Collection.found().size(), Collectibles.CASSETTES))
	# Les flamants, et Don Fortuna remis à sa place.
	var flamingos := Collection.broken().size() + (1 if GameState.flags.get(Collection.FORTUNA_FLAG, false) else 0)
	out.append(_item(&"flamants", flamingos, Collectibles.FLAMINGOS + 1))
	if info.has("sauts"):
		var jumps := 0
		for i in int(info["sauts"]):
			if StuntJumps.done(i):
				jumps += 1
		for i in int(info.get("sauts_mer", 0)):
			if GameState.flags.get(SeaJumps.flag(i), false):
				jumps += 1
		out.append(_item(&"sauts", jumps, int(info["sauts"]) + int(info.get("sauts_mer", 0))))
	var races := race_keys()
	var raced := 0
	for k in races:
		if float(GameState.flags.get(k, 0.0)) > 0.0:
			raced += 1
	out.append(_item(&"courses", raced, races.size()))
	var to_take := 0
	for n in Turf.count():
		if Turf.first_gang(n) != Turf.CHISPA:
			to_take += 1
	out.append(_item(&"territoires", Turf.taken_count(), to_take))
	var owned := 0
	var businesses := Businesses.data_list()
	for b in businesses:
		if Businesses.owns(b.id):
			owned += 1
	out.append(_item(&"affaires", owned, businesses.size()))
	return out


static func _item(id: StringName, done: int, total: int) -> Array:
	var w: Array = WEIGHTS[id]
	return [w[0], mini(done, total), total, w[1]]


## Pourcentage complété (0 à 100, arrondi vers le bas : 100 seulement si tout).
static func percent(info := {}) -> int:
	var sum := 0.0
	var weight := 0.0
	for item: Array in items(info):
		if int(item[2]) <= 0:
			continue
		sum += float(item[3]) * float(item[1]) / float(item[2])
		weight += float(item[3])
	if weight <= 0.0:
		return 0
	return int(floor(sum / weight * 100.0 + 0.0001))


## Clés des records des courses : rallye, tour de l'île, anneaux, rues.
static func race_keys() -> Array[String]:
	var out: Array[String] = ["record_%s" % Rally.JOB, "record_%s" % BoatRace.JOB, "record_%s" % AirRace.JOB]
	for i in IslandLayout.STREET_RACES.size():
		out.append("record_rue_%d" % i)
	return out


static func _mission_ids() -> Array[StringName]:
	if _missions.is_empty():
		for m in MissionCatalog.load_all():
			_missions.append(m.id)
	return _missions


static func _done_missions() -> int:
	var n := 0
	for id in _mission_ids():
		if GameState.flags.get("mission_%s" % id, false):
			n += 1
	return n


static func _challenge_ids() -> Array[StringName]:
	if _challenges.is_empty():
		for path in PayphoneCalls.PATHS:
			var c := load(path) as ChallengeData
			if c:
				_challenges.append(c.id)
	return _challenges
