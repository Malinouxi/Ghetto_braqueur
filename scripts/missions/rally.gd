class_name Rally
extends Race
## Rallye du Volcan (J6) : au départ (lieu « Rallye du Volcan »), au volant de
## n'importe quoi qui roule, le bouton du HUD lance la course. Une suite de
## portes le long des pistes (IslandMap.rally_gates). Le meilleur temps (s) est
## dans GameState.flags["record_rallye"].

const JOB := &"rallye"
const RECORD_KEY := "record_rallye"
## Une porte est passée à moins de sa demi-largeur + ça (m).
const GATE_MARGIN := 5.0
## Limite de temps : vitesse moyenne minimale (m/s) et marge (s).
const MIN_PACE := 7.0
const SPARE_TIME := 30.0


static func record() -> float:
	return record_of(RECORD_KEY)


func job() -> StringName:
	return JOB


func title() -> String:
	return "Rallye du Volcan"


func record_key() -> String:
	return RECORD_KEY


func start_point() -> Vector3:
	return map.rally_gates[0].position if map and map.rally_gates.size() >= 2 else Vector3.INF


func accepts(v: Vehicle) -> bool:
	return not v is Boat and not v is Aircraft


func build() -> MissionData:
	return Rally.build_for(map)


func abandon_text() -> String:
	return "Rallye abandonné. Les cabras se moquent de toi."


func map_label() -> String:
	return ""


func quit_text() -> String:
	return "Abandonner le rallye"


## La course : une étape par porte (la première est la ligne de départ).
static func build_for(m: IslandMap) -> MissionData:
	if m == null or m.rally_gates.size() < 2:
		return null
	var points: Array[Vector3] = []
	var radii := PackedFloat32Array()
	for i in range(1, m.rally_gates.size()):
		points.append(m.rally_gates[i].position)
		radii.append(m.rally_gates[i].half_width + GATE_MARGIN)
	var data := compose(&"job_rallye", JOB, "Rallye du Volcan", m.rally_gates[0].position, points, radii,
			MIN_PACE, SPARE_TIME, "Porte", "Trop lent : même les cabras sont arrivées avant toi.", record() <= 0.0)
	data.outro = PackedStringArray(["marisol|Le volcan n'a même pas eu le temps d'entrer en éruption."])
	return data
