class_name Race
extends Node
## Course chronométrée (J6, J7) : au départ, dans le bon véhicule, le bouton du
## HUD lance la course. Une suite de portes (une étape StepGoTo chacune, chrono
## commun `StepGoTo.shared_clock`), une limite de temps large, le meilleur
## temps (s) dans GameState.flags[record_key()] ; la première arrivée paie
## mieux, un record battu rapporte un bonus. Les sous-classes donnent les
## portes, le véhicule qu'il faut et les textes : Rally (le volcan), BoatRace
## (le tour de l'île en bateau), AirRace (les anneaux dans le ciel).
##
## Chaque course s'inscrit dans `all` : le HUD montre le bouton de celle qui
## en propose un (`button_for`).

const TAG := &"bolide"
## Prime : la première arrivée, les suivantes, en plus pour un record battu.
const FIRST_REWARD := 300
const REWARD := 100
const RECORD_BONUS := 100

static var all: Array[Race] = []

var missions: Missions
var map: IslandMap


func _ready() -> void:
	all.append(self)
	EventBus.mission_passed.connect(_on_passed)


func _exit_tree() -> void:
	all.erase(self)


# --- À redéfinir ----------------------------------------------------------------

func job() -> StringName:
	return &""


## Nom de la course (bouton du HUD, titre de la mission).
func title() -> String:
	return ""


func record_key() -> String:
	return "record_%s" % job()


## Départ (la première porte) ; Vector3.INF : pas de course.
func start_point() -> Vector3:
	return Vector3.INF


## On a le bouton à moins de ça du départ (m, à plat ; en hauteur, `start_height`).
func start_radius() -> float:
	return 22.0


func start_height() -> float:
	return 8.0


## Ce véhicule peut courir.
func accepts(_v: Vehicle) -> bool:
	return true


## La course (une étape par porte après le départ), ou null.
func build() -> MissionData:
	return null


func abandon_text() -> String:
	return "Course abandonnée."


## Nom du départ sur la carte (vide : déjà un lieu de la carte).
func map_label() -> String:
	return title()


## Bouton pendant la course.
func quit_text() -> String:
	return "Abandonner la course"


# --- Commun ---------------------------------------------------------------------

static func record_of(key: String) -> float:
	return float(GameState.flags.get(key, 0.0))


func best() -> float:
	return record_of(record_key())


func is_racing() -> bool:
	return missions != null and missions.run != null and missions.run.data.job == job()


## Au départ, prête à partir avec ce véhicule ?
func can_start(v: Vehicle) -> bool:
	if missions == null or missions.run != null or map == null:
		return false
	if v == null or v.has_meta(&"mission") or v.is_wrecked() or not accepts(v):
		return false
	var start := start_point()
	if start == Vector3.INF:
		return false
	var p := v.global_position
	return Vector2(p.x - start.x, p.z - start.z).length() < start_radius() and absf(p.y - start.y) < start_height()


## Texte du bouton du HUD (vide : pas de bouton).
func button_text(v: Vehicle) -> String:
	if is_racing():
		return quit_text()
	if can_start(v):
		return title()
	return ""


func press(v: Vehicle) -> void:
	if is_racing():
		missions.abandon()
		EventBus.toast_requested.emit(abandon_text())
	elif can_start(v):
		start(v)


func start(v: Vehicle) -> void:
	var data := build()
	if data == null:
		return
	missions.start(data, {TAG: v})
	var record := best()
	EventBus.toast_requested.emit("%s : %d %s, chrono lancé !%s" % [title(), data.steps.size(), gate_word(true),
			"  Record : %s" % StepGoTo.clock_text(record, true) if record > 0.0 else ""])


## « portes » (ou « anneaux »...).
func gate_word(plural: bool) -> String:
	return "portes" if plural else "Porte"


## La course qui propose un bouton pour ce véhicule (celle qu'on court
## d'abord), ou null.
static func button_for(v: Vehicle) -> Race:
	for race in all:
		if race.is_racing():
			return race
	for race in all:
		if not race.button_text(v).is_empty():
			return race
	return null


## Une mission de course : une étape par point (chrono commun, limite de temps
## tirée de la longueur et d'une vitesse moyenne minimale `pace` (m/s), plus
## `spare` s). `first` : le départ (compte dans la longueur, pas une étape).
static func compose(id: StringName, job_id: StringName, name: String, first: Vector3, points: Array[Vector3],
		radii: PackedFloat32Array, pace: float, spare: float, word: String, late: String, first_time: bool) -> MissionData:
	var data := MissionData.new()
	data.id = id
	data.job = job_id
	data.giver = &""
	data.act = 0
	data.title = name
	var length := 0.0
	var previous := first
	var steps: Array = []
	for i in points.size():
		length += points[i].distance_to(previous)
		previous = points[i]
		var go := StepGoTo.new()
		go.point = points[i]
		go.radius = radii[i]
		go.vehicle = TAG
		go.shared_clock = true
		go.text = "Arrivée !" if i == points.size() - 1 else "%s %d/%d" % [word, i + 1, points.size() - 1]
		go.late_text = late
		steps.append(go)
	var limit := ceilf(length / pace + spare)
	for go: StepGoTo in steps:
		go.time_limit = limit
	data.steps = steps
	data.reward = FIRST_REWARD if first_time else REWARD
	return data


func _on_passed(data: Resource, _reward: int) -> void:
	var mission := data as MissionData
	if mission == null or mission.job != job() or not mission.has_meta(&"clock"):
		return
	finish(float(mission.get_meta(&"clock")))


## Temps d'arrivée : record et message (public pour les tests).
func finish(time: float) -> bool:
	var record := best()
	var beaten := record <= 0.0 or time < record
	if beaten:
		GameState.flags[record_key()] = time
		if record > 0.0:
			GameState.add_money(RECORD_BONUS)
	var text := "Arrivée en %s." % StepGoTo.clock_text(time, true)
	if beaten and record > 0.0:
		text += "  NOUVEAU RECORD ! (+%d $)" % RECORD_BONUS
	elif not beaten:
		text += "  Record : %s." % StepGoTo.clock_text(record, true)
	EventBus.toast_requested.emit(text)
	return beaten
