class_name PayphoneCalls
extends Node3D
## Les cabines qui sonnent (Cabines 1/6) : quand elle passe près d'une cabine
## en état de marche, il arrive qu'elle sonne (sonnerie en 3D, icône sur le
## radar). Décrocher : une voix propose un défi chronométré (ChallengeData,
## data/challenges), à accepter ou non ; c'est une petite mission construite
## à la volée (`build`, job « cabine », sans « Réessayer »), jouée par
## Missions. L'arme d'un défi est prêtée, puis reprise. Records :
## flags["record_cabine_<id>"] (meilleur temps), flags["cabine_<id>_fois"].
##
## Au plus un appel par cabine et par jour ; jamais en mission, recherchée,
## en service (Jobs), ni dans les COOLDOWN s après un défi.

const PATHS: Array[String] = [
	"res://data/challenges/carnage_batte.tres",
	"res://data/challenges/carnage_pompe.tres",
	"res://data/challenges/assurance.tres",
	"res://data/challenges/chemise_jaune.tres",
	"res://data/challenges/porcelaine.tres",
	"res://data/challenges/accouchement.tres",
	"res://data/challenges/flics.tres",
	"res://data/challenges/pizza.tres",
]
const JOB := &"cabine"
## Il faut avoir fait la première mission de Chucho (elle a un nom en ville).
const UNLOCK_FLAG := "mission_chucho_1"
## Une cabine peut sonner quand elle passe à moins de ça (m)...
const RING_RANGE := 15.0
## ... une fois sur tant (un tirage par passage).
const RING_CHANCE := 0.4
## Elle raccroche si elle s'éloigne au-delà (m), ou au bout de RING_TIME s.
const HANG_UP_RANGE := 45.0
const RING_TIME := 30.0
## Pour décrocher : devant la cabine, à moins de ça (m).
const REACH := 2.2
## Pas de sonnerie dans les COOLDOWN s après un défi, ni dans les RING_GAP s
## après une autre sonnerie.
const COOLDOWN := 120.0
const RING_GAP := 45.0
const CHECK_EVERY := 0.5
## Cabines qui ont sonné aujourd'hui (flags).
const DAY_FLAG := "cabines_jour"
const CALLED_FLAG := "cabines_appelees"
## Défis réussis, tous confondus (le carnet).
const DONE_FLAG := "defis_reussis"
const HINT := "Décrocher"
const RING_TOAST := "Le téléphone de la cabine sonne..."
const HANG_UP_LINES: Array[String] = [
	"Clic. Tonalité. La voix est vexée.",
	"« Mauviette. » Clic.",
	"« Je rappellerai quelqu'un d'autre. Quelqu'un de bien. » Clic.",
]
## Allure de référence pour la prime d'un trajet (m) : en dessous, moins payé.
const REFERENCE_TRIP := 600.0

static var current: PayphoneCalls

var world: IslandWorld
var map: IslandMap
## Cabines (index dans map.scenario_points).
var booths: Array[int] = []
var catalog: Array[ChallengeData] = []
## La cabine qui sonne (index), ou -1.
var ringing := -1
## Le défi proposé (panneau ouvert), puis en cours.
var offered: ChallengeData
var challenge: ChallengeData
var _ring_left := 0.0
var _rolled := {}
var _clock := 0.0
var _quiet_until := 0.0
var _check := 0.0
var _loan := {}
var _started_at := 0.0
var _last_id := &""
var _bell: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


static func load_catalog() -> Array[ChallengeData]:
	var out: Array[ChallengeData] = []
	for path in PATHS:
		var c := load(path) as ChallengeData
		if c:
			out.append(c)
	return out


static func find(id: StringName) -> ChallengeData:
	for path in PATHS:
		var c := load(path) as ChallengeData
		if c and c.id == id:
			return c
	return null


func setup(new_map: IslandMap) -> void:
	map = new_map
	booths.clear()
	if map:
		for i in map.scenario_points.size():
			if map.scenario_points[i].kind == &"cabine":
				booths.append(i)


func _ready() -> void:
	current = self
	_rng.randomize()
	catalog = load_catalog()
	_bell = AudioStreamPlayer3D.new()
	_bell.name = "Sonnerie"
	_bell.unit_size = 10.0
	_bell.max_distance = 90.0
	_bell.volume_db = -4.0
	add_child(_bell)
	SoundKit.get_sound(&"sonnerie")
	SoundKit.get_sound(&"decroche")
	EventBus.mission_started.connect(_on_mission_started)
	EventBus.mission_passed.connect(_on_mission_passed)
	EventBus.mission_ended.connect(_on_mission_ended)


func _exit_tree() -> void:
	if current == self:
		current = null


# --- Cabines --------------------------------------------------------------------------

func booth_point(idx: int) -> IslandMap.ScenarioPoint:
	return map.scenario_points[idx]


## Devant la cabine (côté rue), là où l'on décroche.
func booth_front(idx: int) -> Vector3:
	return Police.booth_front(booth_point(idx))


## La cabine en état de marche la plus proche de `at`, à moins de `reach` m (ou -1).
func booth_near(at: Vector3, reach: float) -> int:
	var best := -1
	var best_d := reach
	for idx in booths:
		if Breakables.point_broken(idx):
			continue
		var p := booth_point(idx).position
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < best_d and absf(p.y - at.y) < 6.0:
			best_d = d
			best = idx
	return best


## La cabine a-t-elle déjà sonné aujourd'hui ?
static func called_today(idx: int) -> bool:
	if int(GameState.flags.get(DAY_FLAG, -1)) != GameState.day:
		return false
	return (GameState.flags.get(CALLED_FLAG, []) as Array).has(idx)


static func mark_called(idx: int) -> void:
	if int(GameState.flags.get(DAY_FLAG, -1)) != GameState.day:
		GameState.flags[DAY_FLAG] = GameState.day
		GameState.flags[CALLED_FLAG] = []
	var list: Array = GameState.flags.get(CALLED_FLAG, [])
	if not list.has(idx):
		list.append(idx)
	GameState.flags[CALLED_FLAG] = list


## Une cabine peut-elle sonner en ce moment ? "" : oui ; sinon pourquoi pas.
## `ringing_now` : elle sonne déjà (le calme d'après une sonnerie ne compte pas).
func ring_refusal(ringing_now := false) -> String:
	if not GameState.flags.get(UNLOCK_FLAG, false):
		return "pas encore connue"
	var m := Missions.current
	if m and m.run:
		return "en mission"
	if Jobs.current and Jobs.current.kind != &"":
		return "en service"
	if GameState.wanted.stars > 0:
		return "recherchée"
	if offered or challenge:
		return "défi en cours"
	if _clock < _quiet_until and not ringing_now:
		return "trop tôt"
	return ""


func _physics_process(delta: float) -> void:
	_clock += delta
	_check -= delta
	if _check > 0.0 or world == null or not world.is_ready:
		return
	_check = CHECK_EVERY
	update(world.actor_position(), CHECK_EVERY)


## Une vérification : la sonnerie en cours, ou une cabine qui se met à sonner.
func update(her: Vector3, elapsed: float) -> void:
	if ringing >= 0:
		_ring_left -= elapsed
		var far := booth_point(ringing).position.distance_to(her) > HANG_UP_RANGE
		if _ring_left <= 0.0 or far or Breakables.point_broken(ringing) or not ring_refusal(true).is_empty():
			stop_ring()
		return
	for idx: int in _rolled.keys():
		if booth_point(idx).position.distance_to(her) > HANG_UP_RANGE:
			_rolled.erase(idx)
	if not ring_refusal().is_empty():
		return
	var idx := booth_near(her, RING_RANGE)
	if idx < 0 or _rolled.has(idx) or called_today(idx):
		return
	_rolled[idx] = true
	if _rng.randf() < RING_CHANCE:
		ring(idx)


func ring(idx: int) -> void:
	ringing = idx
	_ring_left = RING_TIME
	_quiet_until = _clock + RING_GAP
	mark_called(idx)
	_bell.stream = SoundKit.get_sound(&"sonnerie")
	_bell.global_position = booth_point(idx).position + Vector3.UP * 1.6
	if _bell.is_inside_tree():
		_bell.play()
	EventBus.toast_requested.emit(RING_TOAST)


func stop_ring() -> void:
	ringing = -1
	if _bell.playing:
		_bell.stop()


## Où sonne la cabine (radar), ou INF.
func ringing_position() -> Vector3:
	return booth_point(ringing).position if ringing >= 0 else Vector3.INF


## Le bouton « Décrocher » : elle est devant la cabine qui sonne.
func can_answer(at: Vector3) -> bool:
	if ringing < 0:
		return false
	var front := booth_front(ringing)
	return Vector2(front.x - at.x, front.z - at.z).length() < REACH and absf(front.y - at.y) < 2.0


## Elle décroche : la voix propose un défi (panneau Accepter / Plus tard).
func answer() -> MissionData:
	if ringing < 0:
		return null
	var at := booth_point(ringing).position
	stop_ring()
	_bell.stream = SoundKit.get_sound(&"decroche")
	if _bell.is_inside_tree():
		_bell.play()
	var pick := choose(at)
	if pick.is_empty():
		EventBus.toast_requested.emit("Personne au bout du fil. Juste quelqu'un qui respire.")
		return null
	offered = pick[0]
	_last_id = offered.id
	var data: MissionData = pick[1]
	EventBus.mission_offered.emit(data, null)
	return data


## Un défi possible depuis `at` (pas le même que la dernière fois) :
## [ChallengeData, MissionData], ou [] s'il n'y en a aucun.
func choose(at: Vector3) -> Array:
	var order := catalog.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: ChallengeData = order[i]
		order[i] = order[j]
		order[j] = tmp
	var fallback: Array = []
	for c: ChallengeData in order:
		var data := build(c, at, map, _rng)
		if data == null:
			continue
		if c.id != _last_id:
			return [c, data]
		fallback = [c, data]
	return fallback


## Elle a dit non : la voix raccroche.
func declined() -> void:
	offered = null
	_quiet_until = _clock + RING_GAP
	EventBus.toast_requested.emit(HANG_UP_LINES[_rng.randi() % HANG_UP_LINES.size()])


# --- Le défi en cours -----------------------------------------------------------------

func _on_mission_started(data: Resource) -> void:
	var mission := data as MissionData
	if mission == null or mission.job != JOB:
		return
	if offered:
		challenge = offered
	offered = null
	if challenge == null:
		return
	_started_at = _clock
	if challenge.weapon != &"" and _loan.is_empty():
		_loan = GameState.arsenal.lend(challenge.weapon, challenge.ammo)


func _on_mission_passed(data: Resource, _reward: int) -> void:
	var mission := data as MissionData
	if mission == null or mission.job != JOB or challenge == null:
		return
	var time := maxf(_clock - _started_at, 0.1)
	var best := record_of(challenge.id)
	var count := int(GameState.flags.get(count_flag(challenge.id), 0)) + 1
	GameState.flags[count_flag(challenge.id)] = count
	GameState.flags[DONE_FLAG] = int(GameState.flags.get(DONE_FLAG, 0)) + 1
	if challenge.timed_record():
		if best <= 0.0 or time < best:
			GameState.flags[record_flag(challenge.id)] = snappedf(time, 0.1)
			EventBus.toast_requested.emit("Défi réussi en %s : nouveau record !" % StepGoTo.clock_text(time, true))
		else:
			EventBus.toast_requested.emit("Défi réussi en %s (record : %s)." % [StepGoTo.clock_text(time, true), StepGoTo.clock_text(best, true)])
	else:
		EventBus.toast_requested.emit("Défi réussi (%d fois)." % count)
	_end()


func _on_mission_ended() -> void:
	if challenge:
		_end()


func _end() -> void:
	if not _loan.is_empty():
		GameState.arsenal.take_back(_loan)
		_loan = {}
	challenge = null
	_quiet_until = _clock + COOLDOWN


static func record_flag(id: StringName) -> String:
	return "record_cabine_%s" % id


static func count_flag(id: StringName) -> String:
	return "cabine_%s_fois" % id


## Meilleur temps (s), ou 0.
static func record_of(id: StringName) -> float:
	return float(GameState.flags.get(record_flag(id), 0.0))


# --- Construction d'un défi -----------------------------------------------------------

## Le lieu nommé où aller depuis `at` : un de `c.places` (ou n'importe lequel)
## à une distance comprise dans `c.distance` ; "" s'il n'y en a pas.
static func pick_place(c: ChallengeData, at: Vector3, map: IslandMap, rng: RandomNumberGenerator) -> String:
	if map == null:
		return ""
	var names: Array[String] = []
	if c.places.is_empty():
		for l in map.landmarks:
			names.append(String(l["name"]))
	else:
		for n in c.places:
			names.append(n)
	var ok: Array[String] = []
	for n in names:
		var l := map.landmark(n)
		if l.is_empty():
			continue
		var p: Vector3 = l["position"]
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d >= c.distance.x and d <= c.distance.y:
			ok.append(n)
	if ok.is_empty():
		return ""
	return ok[rng.randi() % ok.size()]


## Le défi `c` lancé depuis la cabine en `at` : une MissionData (job
## « cabine »), ou null s'il n'a pas de sens ici (pas de destination).
static func build(c: ChallengeData, at: Vector3, map: IslandMap, rng: RandomNumberGenerator) -> MissionData:
	var data := MissionData.new()
	data.id = StringName("cabine_%s" % c.id)
	data.job = JOB
	data.giver = &""
	data.act = 0
	data.retry = false
	data.title = c.title
	data.pitch = c.pitch
	data.reward = c.reward
	if not c.outro.is_empty():
		data.outro = PackedStringArray(["voix|%s" % c.outro])
	var record := record_of(c.id)
	if record > 0.0 and c.timed_record():
		data.pitch += "\n(Ton record : %s)" % StepGoTo.clock_text(record, true)
	match c.kind:
		ChallengeData.CARNAGE:
			var s := StepKillCount.new()
			s.count = c.count
			s.style = c.style
			s.melee = c.melee
			s.weapon = c.weapon
			s.time_limit = c.time_limit
			s.late_text = c.late_text
			s.text = c.objective
			data.steps = [s]
		ChallengeData.DEMOLITION:
			var s := StepDestroy.new()
			s.count = c.count
			s.time_limit = c.time_limit
			s.late_text = c.late_text
			s.text = c.objective
			data.steps = [s]
		ChallengeData.TARGET:
			var s := StepMark.new()
			s.model = c.vehicle
			s.flee_distance = c.distance.y
			s.time_limit = c.time_limit
			s.late_text = c.late_text
			s.text = c.objective
			data.steps = [s]
		ChallengeData.FRAGILE:
			var place := pick_place(c, at, map, rng)
			if place.is_empty() or c.vehicle == null:
				return null
			var trip := _trip(map, at, place)
			var steal := StepSteal.new()
			steal.model = c.vehicle
			steal.distance = 14.0
			steal.tag = &"valise"
			steal.text = "Monte dans la %s : la valise est sur le siège" % c.vehicle.display_name
			var go := StepGoTo.new()
			go.place = place
			go.vehicle = &"valise"
			go.radius = 7.0
			go.stop = true
			go.leave_vehicle = true
			go.min_health = c.min_health
			go.health_label = "Porcelaine"
			go.health_text = "Crac. La porcelaine est en miettes. Les explosifs, par chance, non."
			go.time_limit = _rush_time(c, trip)
			go.late_text = c.late_text
			go.text = c.objective % place if c.objective.contains("%s") else c.objective
			data.steps = [steal, go]
			data.reward = _trip_reward(c.reward, trip)
		ChallengeData.RUSH:
			var place := pick_place(c, at, map, rng)
			if place.is_empty():
				return null
			var trip := _trip(map, at, place)
			var go := StepGoTo.new()
			go.place = place
			go.radius = 8.0
			go.time_limit = _rush_time(c, trip)
			go.late_text = c.late_text
			go.text = c.objective % place if c.objective.contains("%s") else c.objective
			data.steps = [go]
			data.reward = _trip_reward(c.reward, trip)
		ChallengeData.COPS:
			var s := StepKeepWanted.new()
			s.stars = c.stars
			s.duration = c.time_limit
			s.text = c.objective
			data.steps = [s]
		_:
			return null
	return data


static func _trip(map: IslandMap, at: Vector3, place: String) -> float:
	var p: Vector3 = map.landmark(place)["position"]
	return Vector2(p.x - at.x, p.z - at.z).length()


## Le chrono d'un trajet : à vol d'oiseau × 1,3 (les rues) à l'allure demandée,
## plus le temps de trouver une voiture.
static func _rush_time(c: ChallengeData, trip: float) -> float:
	return ceilf((trip * 1.3 / c.pace + 25.0) / 5.0) * 5.0


## Prime d'un trajet, selon sa longueur (arrondie à 50 $, de 200 à 1 500 $).
static func _trip_reward(base: int, trip: float) -> int:
	var r := base * clampf(trip / REFERENCE_TRIP, 0.6, 1.6)
	return clampi(roundi(r / 50.0) * 50, 200, 1500)
