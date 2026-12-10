class_name Bribe
extends RefCounted
## Pot-de-vin au Commissaire Lebœuf (acte 2). Une fois qu'elle l'a rencontré
## (mission « La part du Commissaire »), recherchée, elle peut l'appeler d'une
## cabine téléphonique en état de marche : il efface ses étoiles contre de
## l'argent, d'autant plus cher qu'il y a d'étoiles et qu'elle l'a déjà
## appelé (il prend goût aux affaires).

## Mission après laquelle elle a son numéro.
const UNLOCK_FLAG := "mission_leboeuf_1"
## Nombre d'appels déjà payés (GameState.flags, sauvegardé).
const COUNT_FLAG := "pots_de_vin"
## Prix d'une étoile au premier appel ($), hausse à chaque appel payé.
const PER_STAR := 300
const RAISE := 0.25
## Distance à la cabine (devant, côté rue) pour l'appeler (m).
const REACH := 1.8
const HINT := "Appeler Lebœuf : %d $"
const PAID_LINES: Array[String] = [
	"Lebœuf : « Un malentendu, les gars. Cette dame est une amie de la famille. »",
	"Lebœuf : « Dossier classé. Il a pris feu. Tout seul. »",
	"Lebœuf : « Mes hommes cherchent une rousse en Vespa. Ce n'est pas toi ? Parfait. »",
	"Lebœuf : « Un plaisir. Les prix montent, comme le reste. Inflation. »",
]
const BROKE_LINE := "Lebœuf : « %d $. Je ne fais pas crédit, ma jolie. »"

## Cabines (index dans map.scenario_points), par carte.
static var _booths: Array[int] = []
static var _booths_map := 0


static func unlocked() -> bool:
	return bool(GameState.flags.get(UNLOCK_FLAG, false))


static func times_paid() -> int:
	return int(GameState.flags.get(COUNT_FLAG, 0))


## Prix pour effacer `stars` étoiles après `times` appels payés, arrondi à 50 $.
static func price(stars: int, times: int) -> int:
	return roundi(PER_STAR * stars * (1.0 + RAISE * times) / 50.0) * 50


static func current_price() -> int:
	return price(GameState.wanted.stars, times_paid())


## Peut-elle l'appeler d'ici ? (numéro connu, recherchée, à pied devant une
## cabine qui marche.)
static func available(map: IslandMap, at: Vector3) -> bool:
	return unlocked() and GameState.wanted.stars > 0 and booth_near(map, at) >= 0


## Cabine en état de marche à portée de `at` (index du point), ou -1.
static func booth_near(map: IslandMap, at: Vector3) -> int:
	if map == null:
		return -1
	if _booths_map != map.get_instance_id():
		_booths_map = map.get_instance_id()
		_booths.clear()
		for i in map.scenario_points.size():
			if map.scenario_points[i].kind == &"cabine":
				_booths.append(i)
	for idx in _booths:
		var point := map.scenario_points[idx]
		if Breakables.point_broken(idx):
			continue
		var front := Police.booth_front(point)
		if Vector2(front.x - at.x, front.z - at.z).length() < REACH and absf(front.y - at.y) < 2.0:
			return idx
	return -1


## Elle paie : les étoiles s'effacent. Faux (et Lebœuf le dit) si elle n'a
## pas l'argent.
static func pay() -> bool:
	var cost := current_price()
	if GameState.wanted.stars <= 0:
		return false
	var refusal := _refusal()
	if refusal != "":
		EventBus.toast_requested.emit(refusal)
		return false
	if not GameState.spend(cost):
		EventBus.toast_requested.emit(BROKE_LINE % cost)
		return false
	var times := times_paid()
	GameState.flags[COUNT_FLAG] = times + 1
	GameState.wanted.clear(&"pot_de_vin")
	EventBus.toast_requested.emit(PAID_LINES[times % PAID_LINES.size()])
	return true


## Pendant une mission où il a été « acheté » (MissionData.no_bribe) : sa
## réplique de répondeur ; sinon "".
static func _refusal() -> String:
	var m := Missions.current
	if m and is_instance_valid(m) and m.run and m.run.data:
		return m.run.data.no_bribe
	return ""
