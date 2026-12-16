class_name Jobs
extends Node
## Jobs répétables : courses de taxi (au volant d'un taxi), livraisons
## express (au volant d'un fourgon), et depuis le jalon « Vie » (étape 5)
## ambulancière (un blessé à conduire à l'hôpital) et pompière (des feux de
## poubelle à éteindre au jet du camion), sirène hurlante. Le HUD montre un bouton quand elle
## conduit l'un des deux ; chaque niveau est une petite mission construite à
## la volée (MissionData.job) et jouée par Missions. Réussie, la suivante
## démarre tant qu'elle reste au volant, un peu plus loin et un peu plus vite.
## Meilleur niveau : GameState.flags["record_<job>"].

const KINDS := {
	&"taxi": {"styles": [&"taxi"], "tag": &"taxi", "start": "Faire le taxi", "done": ["course réussie", "courses réussies"]},
	&"livraison": {"styles": [&"van"], "tag": &"fourgon", "start": "Livraisons express", "done": ["tournée réussie", "tournées réussies"]},
	&"ambulance": {"styles": [&"ambulance"], "tag": &"ambulance", "start": "Ambulancière", "done": ["patient sauvé", "patients sauvés"]},
	&"pompier": {"styles": [&"fire"], "tag": &"camion", "start": "Pompière", "done": ["intervention réussie", "interventions réussies"]},
}
## Pause entre deux niveaux (s).
const NEXT_DELAY := 2.5
## Vitesse moyenne demandée (m/s) : au début, puis en plus par niveau, au plus.
const PACE := Vector3(9.0, 0.45, 13.5)
const TAXI_LINES := [
	"client|Je suis en retard pour mon mariage. Le troisième, mais quand même.",
	"client|Vous avez la radio ? Mettez la cassette de Julio !",
	"client|Pas par la Corniche, j'ai le mal de mer.",
	"client|C'est un vrai taxi, ça ? Il sent la sardine.",
	"client|Suivez cette voiture ! ... Non, je plaisante. Mais vite.",
	"client|Ma femme m'attend. Enfin, l'autre femme. Roulez.",
	"client|Si on arrive à l'heure, je vous laisse un pourboire. Une montre de Chucho.",
]
const PARCEL_LINES := [
	"marisol|« Fragile ». C'est écrit dessus. Ça fait tic-tac, aussi.",
	"marisol|Des cassettes pirates. Tout le monde veut le dernier Julio.",
	"marisol|Un colis pour le Maire. Ça sent le jambon et les pots-de-vin.",
	"marisol|Douze flamants roses en plastique. Express, bien sûr.",
]
const AMBULANCE_LINES := [
	"patient|Je suis tombé du balcon. Enfin, on m'a aidé à tomber.",
	"patient|C'est grave, docteur ? ... Vous êtes docteur ? Vous avez un pistolet.",
	"patient|Doucement dans les virages, j'ai encore un bout de dauphin dans le ventre.",
	"patient|Mettez la sirène ! J'ai toujours rêvé d'entendre ma propre sirène.",
]
const FIRE_LINES := [
	"marisol|Une poubelle en feu. Le seul barbecue gratuit de Puerto Ghetto.",
	"marisol|Le camion fait du 40 en côte, mais il a une sirène. Ça compense.",
	"marisol|Éteindre des feux. Pour une fois, ce n'est pas moi qui les allume.",
]

static var current: Jobs

var missions: Missions
## Le job en cours (vide : aucun).
var kind: StringName
var level := 0
var _rng := RandomNumberGenerator.new()
var _next_timer := -1.0


func _ready() -> void:
	current = self
	_rng.randomize()
	EventBus.mission_passed.connect(_on_passed)
	EventBus.mission_ended.connect(_on_ended)


func _exit_tree() -> void:
	if current == self:
		current = null


## Le job que ce véhicule permet (vide : aucun).
static func kind_for(v: Vehicle) -> StringName:
	if v == null:
		return &""
	for k: StringName in KINDS:
		if v.data.body_style in KINDS[k]["styles"]:
			return k
	return &""


## Le bouton du HUD : son texte, vide s'il ne doit pas s'afficher.
func button_text(v: Vehicle) -> String:
	if missions == null:
		return ""
	if is_working():
		return "Fin du service"
	if missions.run == null and kind_for(v) != &"" and not v.has_meta(&"mission"):
		return KINDS[kind_for(v)]["start"]
	return ""


func is_working() -> bool:
	return kind != &"" and missions != null and (missions.run == null or missions.run.data.job == kind)


## Le bouton du HUD a été touché.
func press(v: Vehicle) -> void:
	if is_working():
		stop()
	elif kind_for(v) != &"":
		start(kind_for(v), v)


func start(k: StringName, v: Vehicle) -> void:
	if missions == null or missions.run or v == null:
		return
	kind = k
	level = 1
	_launch(v)


func stop() -> void:
	if kind == &"":
		return
	var done := level - 1
	var words: Array = KINDS[kind]["done"]
	var p := missions.world.player if missions and missions.world else null
	if p and p.vehicle and p.vehicle.data.is_emergency():
		p.vehicle.set_siren(false)
	kind = &""
	_next_timer = -1.0
	if missions and missions.run and missions.run.data.job != &"":
		missions.abandon()
	EventBus.toast_requested.emit("Fin du service : %d %s." % [done, words[1] if done > 1 else words[0]])


func _launch(v: Vehicle) -> void:
	var world := missions.world
	var data := build(kind, level, v.global_position, world.map if world else null, _rng)
	if data == null:
		EventBus.toast_requested.emit("Pas de client dans le coin. Essaie en ville.")
		kind = &""
		return
	if v.data.is_emergency():
		v.set_siren(true)
	missions.start(data, {KINDS[kind]["tag"]: v})


func _on_passed(data: Resource, _reward: int) -> void:
	var mission := data as MissionData
	if mission == null or mission.job == &"" or mission.job != kind:
		return
	var key := "record_%s" % kind
	GameState.flags[key] = maxi(int(GameState.flags.get(key, 0)), level)
	level += 1
	_next_timer = NEXT_DELAY


func _on_ended() -> void:
	# Abandon depuis le panneau d'échec : le service s'arrête.
	if kind != &"" and missions and missions.run == null:
		stop()


func _physics_process(delta: float) -> void:
	if _next_timer < 0.0:
		return
	_next_timer -= delta
	if _next_timer > 0.0:
		return
	_next_timer = -1.0
	var p := missions.world.player if missions and missions.world else null
	var v := p.vehicle if p else null
	if kind != &"" and missions.run == null and kind_for(v) == kind:
		_launch(v)
	else:
		stop()


# --- Construction des niveaux ----------------------------------------------------------

## Un niveau du job `k` en partant de `from` (null : pas d'endroit trouvé).
static func build(k: StringName, lvl: int, from: Vector3, map: IslandMap, rng: RandomNumberGenerator) -> MissionData:
	var data := MissionData.new()
	data.job = k
	data.id = StringName("job_%s" % k)
	data.giver = &""
	data.act = 0
	var tag: StringName = KINDS[k]["tag"]
	var pace := minf(PACE.x + PACE.y * (lvl - 1), PACE.z)
	if k == &"taxi":
		data.title = "Course n°%d" % lvl
		var pickup := curb_point(map, rng, from, 60.0, 300.0)
		var drop := curb_point(map, rng, pickup[0] if not pickup.is_empty() else from, 250.0, 650.0 + 40.0 * mini(lvl, 8))
		if pickup.is_empty() or drop.is_empty():
			return null
		var pick := StepPickup.new()
		pick.point = pickup[0]
		pick.heading = pickup[1]
		pick.vehicle = tag
		pick.look_seed = rng.randi()
		pick.text = "Va chercher le client (repère jaune)."
		pick.checkpoint = true
		var go := _drop(drop[0], tag, route_length(map, pickup[0], drop[0]) / pace + 12.0)
		go.text = "Dépose le client !"
		go.late_text = "Trop tard : le client est descendu sans payer."
		go.lines = PackedStringArray([TAXI_LINES[rng.randi() % TAXI_LINES.size()]])
		data.steps = [pick, go]
		data.reward = snappedi(30 + roundi(route_length(map, pickup[0], drop[0]) * 0.08) + 10 * lvl, 5)
		data.outro = PackedStringArray(["client|Merci ! Gardez la monnaie. Enfin, ce qu'il en reste."])
	elif k == &"ambulance":
		data.title = "Urgence n°%d" % lvl
		var hospital := hospital_curb(map, rng)
		var victim := curb_point(map, rng, from, 120.0, 380.0 + 30.0 * mini(lvl, 8))
		if victim.is_empty() or hospital == Vector3.INF:
			return null
		var pick := StepPickup.new()
		pick.point = victim[0]
		pick.heading = victim[1]
		pick.vehicle = tag
		pick.look_seed = rng.randi()
		pick.pose = CharacterVisual.Pose.LIE
		pick.style = [&"moyen", &"ghetto", &"affaires", &"plage"][rng.randi() % 4]
		pick.text = "Un blessé t'attend (repère jaune). Fonce !"
		pick.board_text = "Arrête-toi : on charge le blessé."
		pick.checkpoint = true
		var go := _drop(hospital, tag, route_length(map, victim[0], hospital) / pace + 15.0)
		go.text = "Conduis-le à l'hôpital San Judas !"
		go.stop_text = "Arrête-toi devant l'hôpital !"
		go.late_text = "Trop tard : le patient est guéri tout seul et refuse de payer."
		go.min_health = 0.25
		go.lines = PackedStringArray([AMBULANCE_LINES[rng.randi() % AMBULANCE_LINES.size()]])
		data.steps = [pick, go]
		data.reward = snappedi(45 + roundi(route_length(map, victim[0], hospital) * 0.08) + 12 * lvl, 5)
		data.outro = PackedStringArray(["patient|Merci, docteur ! ... Ah non, c'est la fille qui a volé l'ambulance."])
	elif k == &"pompier":
		data.title = "Intervention n°%d" % lvl
		var fires := mini(1 + (lvl - 1) / 2, 3)
		var at := from
		var steps: Array = []
		for i in fires:
			var spot := curb_point(map, rng, at, 120.0, 380.0)
			if spot.is_empty():
				return null
			var fire := StepExtinguish.new()
			fire.point = spot[0]
			fire.vehicle = tag
			fire.duration = 6.0
			fire.time_limit = ceilf(route_length(map, at, spot[0]) / pace + 24.0)
			fire.text = "Une poubelle flambe (%d/%d) ! Arrête-toi à côté pour l'arroser." % [i + 1, fires] if fires > 1 \
					else "Une poubelle flambe ! Arrête-toi à côté pour l'arroser."
			if i == 0:
				fire.lines = PackedStringArray([FIRE_LINES[rng.randi() % FIRE_LINES.size()]])
			fire.checkpoint = i == 0
			steps.append(fire)
			at = spot[0]
		data.steps = steps
		data.reward = snappedi(50 * fires + 15 * lvl, 5)
	else:
		data.title = "Tournée n°%d" % lvl
		var drops := mini(1 + (lvl - 1) / 2, 3)
		var at := from
		var total := 0.0
		var steps: Array = []
		for i in drops:
			var spot := curb_point(map, rng, at, 150.0, 420.0)
			if spot.is_empty():
				return null
			var length := route_length(map, at, spot[0])
			total += length
			var go := _drop(spot[0], tag, length / pace + 10.0)
			go.text = "Livre le colis %d/%d !" % [i + 1, drops] if drops > 1 else "Livre le colis !"
			go.late_text = "Trop tard : le client a refusé le colis."
			go.min_health = 0.3
			if i == 0:
				go.lines = PackedStringArray([PARCEL_LINES[rng.randi() % PARCEL_LINES.size()]])
			go.checkpoint = i == 0
			steps.append(go)
			at = spot[0]
		data.steps = steps
		data.reward = snappedi(40 * drops + roundi(total * 0.05) + 15 * lvl, 5)
	return data


static func _drop(at: Vector3, tag: StringName, seconds: float) -> StepGoTo:
	var go := StepGoTo.new()
	go.point = at
	go.radius = 7.0
	go.vehicle = tag
	go.stop = true
	go.stop_text = "Arrête-toi pour déposer !"
	go.time_limit = ceilf(seconds)
	return go


## Un point au bord d'un trottoir (rue ou avenue) entre `dmin` et `dmax` m de
## `near` : [position, cap vers la chaussée], ou vide.
static func curb_point(map: IslandMap, rng: RandomNumberGenerator, near: Vector3, dmin: float, dmax: float) -> Array:
	if map == null or map.roads.is_empty():
		return []
	for attempt in 300:
		var road := map.roads[rng.randi() % map.roads.size()]
		if road.type != &"rue" and road.type != &"avenue":
			continue
		var lo := road.trim_start + 6.0
		var hi := road.length() - road.trim_end - 6.0
		if hi <= lo:
			continue
		var at: Array = IslandBuilder.road_point(road, rng.randf_range(lo, hi))
		var center: Vector3 = at[0]
		var along: Vector3 = at[1]
		var across := Vector3(-along.z, 0.0, along.x).normalized()
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := center + across * side * (road.half_width + 1.0)
		var d := Vector2(p.x - near.x, p.z - near.z).length()
		if d < dmin or d > dmax:
			continue
		var clearance := map.road_clearance_at(p.x, p.z).x
		if clearance < 0.4 or clearance > IslandGenerator.SIDEWALK - 0.4:
			continue
		p.y = map.ground_at(p.x, p.z)
		var to_road := -across * side
		return [p, atan2(-to_road.x, -to_road.z)]
	return []


## Le bord du trottoir le plus proche de la porte de l'hôpital (INF : pas
## d'hôpital).
static func hospital_curb(map: IslandMap, _rng: RandomNumberGenerator) -> Vector3:
	if map == null:
		return Vector3.INF
	var svc := map.service(ServiceModel.HOPITAL)
	if svc == null:
		return Vector3.INF
	return nearest_curb(map, svc.exit)


## Le point de bord de trottoir (rue, avenue ou route) le plus proche de `near`.
static func nearest_curb(map: IslandMap, near: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	for road in map.roads:
		if road.type == &"piste" or road.elevated:
			continue
		var lo := road.trim_start + 4.0
		var hi := road.length() - road.trim_end - 4.0
		var s := lo
		while s <= hi:
			var at: Array = IslandBuilder.road_point(road, s)
			s += 3.0
			var center: Vector3 = at[0]
			if Vector2(center.x - near.x, center.z - near.z).length() > best_d + road.half_width + 2.0:
				continue
			var along: Vector3 = at[1]
			var across := Vector3(-along.z, 0.0, along.x).normalized()
			for side: float in [-1.0, 1.0]:
				var p := center + across * side * (road.half_width + 1.0)
				var d := Vector2(p.x - near.x, p.z - near.z).length()
				if d >= best_d:
					continue
				var clearance := map.road_clearance_at(p.x, p.z).x
				if clearance < 0.4 or clearance > IslandGenerator.SIDEWALK - 0.4:
					continue
				best_d = d
				best = Vector3(p.x, map.ground_at(p.x, p.z), p.z)
	return best


## Longueur du trajet par les routes (à vol d'oiseau × 1,4 sans graphe).
static func route_length(map: IslandMap, a: Vector3, b: Vector3) -> float:
	var straight := Vector2(a.x - b.x, a.z - b.z).length()
	if map == null or map.graph == null:
		return straight * 1.4
	var route := map.graph.route(Vector2(a.x, a.z), Vector2(b.x, b.z))
	return maxf(IslandMap.RoadGraph.length_of(route), straight) if not route.is_empty() else straight * 1.4
