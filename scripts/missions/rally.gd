class_name Rally
extends Node
## Rallye du Volcan (J6) : au départ (lieu « Rallye du Volcan »), au volant de
## n'importe quoi, le bouton du HUD lance la course. Une suite de portes le long
## des pistes (IslandMap.rally_gates), un chrono commun (StepGoTo.shared_clock),
## une limite de temps large. Le meilleur temps (s) est dans
## GameState.flags["record_rallye"].

const JOB := &"rallye"
const TAG := &"bolide"
const RECORD_KEY := "record_rallye"
## Distance au départ pour avoir le bouton (m).
const START_RADIUS := 22.0
## Une porte est passée à moins de sa demi-largeur + ça (m).
const GATE_MARGIN := 5.0
## Limite de temps : vitesse moyenne minimale (m/s) et marge (s).
const MIN_PACE := 7.0
const SPARE_TIME := 30.0
## Prime : la première arrivée, les suivantes, en plus pour un record battu.
const FIRST_REWARD := 300
const REWARD := 100
const RECORD_BONUS := 100

static var current: Rally

var missions: Missions
var map: IslandMap


func _ready() -> void:
	current = self
	EventBus.mission_passed.connect(_on_passed)


func _exit_tree() -> void:
	if current == self:
		current = null


static func record() -> float:
	return float(GameState.flags.get(RECORD_KEY, 0.0))


func is_racing() -> bool:
	return missions != null and missions.run != null and missions.run.data.job == JOB


## Au départ, prête à partir avec ce véhicule ?
func can_start(v: Vehicle) -> bool:
	if missions == null or missions.run != null or map == null or map.rally_gates.size() < 2:
		return false
	if v == null or v.has_meta(&"mission") or v.is_wrecked():
		return false
	var start := map.rally_gates[0].position
	var p := v.global_position
	return Vector2(p.x - start.x, p.z - start.z).length() < START_RADIUS


## Texte du bouton du HUD (vide : pas de bouton).
func button_text(v: Vehicle) -> String:
	if is_racing():
		return "Abandonner le rallye"
	if can_start(v):
		return "Rallye du Volcan"
	return ""


func press(v: Vehicle) -> void:
	if is_racing():
		missions.abandon()
		EventBus.toast_requested.emit("Rallye abandonné. Les cabras se moquent de toi.")
	elif can_start(v):
		start(v)


func start(v: Vehicle) -> void:
	var data := build(map)
	if data == null:
		return
	missions.start(data, {TAG: v})
	var best := record()
	EventBus.toast_requested.emit("Rallye du Volcan : %d portes, chrono lancé !%s" % [data.steps.size(),
			"  Record : %s" % StepGoTo.clock_text(best, true) if best > 0.0 else ""])


## La course : une étape par porte (la première est la ligne de départ).
static func build(m: IslandMap) -> MissionData:
	if m == null or m.rally_gates.size() < 2:
		return null
	var data := MissionData.new()
	data.id = &"job_rallye"
	data.job = JOB
	data.giver = &""
	data.act = 0
	data.title = "Rallye du Volcan"
	var length := 0.0
	var steps: Array = []
	var count := m.rally_gates.size()
	for i in range(1, count):
		var gate := m.rally_gates[i]
		length += gate.position.distance_to(m.rally_gates[i - 1].position)
		var go := StepGoTo.new()
		go.point = gate.position
		go.radius = gate.half_width + GATE_MARGIN
		go.vehicle = TAG
		go.shared_clock = true
		go.text = "Arrivée !" if i == count - 1 else "Porte %d/%d" % [i, count - 2]
		go.late_text = "Trop lent : même les cabras sont arrivées avant toi."
		steps.append(go)
	var limit := ceilf(length / MIN_PACE + SPARE_TIME)
	for go: StepGoTo in steps:
		go.time_limit = limit
	data.steps = steps
	data.reward = REWARD if record() > 0.0 else FIRST_REWARD
	data.outro = PackedStringArray(["marisol|Le volcan n'a même pas eu le temps d'entrer en éruption."])
	return data


func _on_passed(data: Resource, _reward: int) -> void:
	var mission := data as MissionData
	if mission == null or mission.job != JOB or not mission.has_meta(&"clock"):
		return
	finish(float(mission.get_meta(&"clock")))


## Temps d'arrivée : record et message (public pour les tests).
func finish(time: float) -> bool:
	var best := record()
	var beaten := best <= 0.0 or time < best
	if beaten:
		GameState.flags[RECORD_KEY] = time
		if best > 0.0:
			GameState.add_money(RECORD_BONUS)
	var text := "Arrivée en %s." % StepGoTo.clock_text(time, true)
	if beaten and best > 0.0:
		text += "  NOUVEAU RECORD ! (+%d $)" % RECORD_BONUS
	elif not beaten:
		text += "  Record : %s." % StepGoTo.clock_text(best, true)
	EventBus.toast_requested.emit(text)
	return beaten
