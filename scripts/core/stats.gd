class_name Stats
extends Node
## Cabines (3/6) : les compteurs du carnet (nœud « Carnet » de l'île), dans
## GameState.flags["stat_<clé>"] (sauvegardés avec la partie) :
## - distances (m) à pied (et à la nage), sur la route, en bateau, en vol,
##   mesurées toutes les SAMPLE s (un saut de plus de TELEPORT m ne compte pas) ;
## - écouteurs de l'EventBus : véhicules empruntés (chaque véhicule une fois),
##   gens renversés, meurtres, policiers abattus, polices semées, arrestations,
##   hôpital, boutiques braquées, véhicules partis en fumée, codes de triche.
## `notebook(info)` : les lignes du carnet (page « Carnet » du menu pause).

const SAMPLE := 0.5
const TELEPORT := 60.0
const PREFIX := "stat_"
## Distances, par façon de se déplacer.
const FOOT := &"m_pied"
const ROAD := &"m_route"
const SEA := &"m_bateau"
const AIR := &"m_vol"
## Compteurs.
const VEHICLES := &"vehicules"
const RUN_OVER := &"renverses"
const KILLS := &"meurtres"
const COPS := &"flics"
const LOST := &"semee"
const ARRESTS := &"arrestations"
const DEATHS := &"hopital"
const ROBBERIES := &"braquages"
const BLASTS := &"explosions"
const CHEATS := &"triches"
## Une partie qui a triché (rien n'est bloqué, le carnet le dit).
const CHEATER_FLAG := "tricheuse"

var world: IslandWorld
var _timer := 0.0
var _last := Vector3.INF
var _wanted: Wanted


static func key(stat: StringName) -> String:
	return PREFIX + String(stat)


static func value(stat: StringName) -> float:
	return float(GameState.flags.get(key(stat), 0.0))


static func count(stat: StringName) -> int:
	return int(value(stat))


static func add(stat: StringName, amount := 1.0) -> void:
	GameState.flags[key(stat)] = value(stat) + amount


func _ready() -> void:
	EventBus.crime_committed.connect(_on_crime)
	EventBus.vehicle_entered.connect(_on_vehicle_entered)
	EventBus.player_died.connect(_on_died)
	EventBus.player_arrested.connect(_on_arrested)
	EventBus.shop_robbed.connect(_on_robbed)
	EventBus.vehicle_exploded.connect(_on_exploded)
	_watch_wanted()


func _watch_wanted() -> void:
	if _wanted == GameState.wanted:
		return
	if _wanted and _wanted.cleared.is_connected(_on_cleared):
		_wanted.cleared.disconnect(_on_cleared)
	_wanted = GameState.wanted
	_wanted.cleared.connect(_on_cleared)


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or world == null or world.player == null:
		return
	_timer = SAMPLE
	_watch_wanted()
	var at := world.actor_position()
	if _last != Vector3.INF:
		travel(_last.distance_to(at), mode_of(world.player.vehicle))
	_last = at


## Compte `meters` parcourus de la façon `mode` (pas les téléportations).
static func travel(meters: float, mode: StringName) -> void:
	if meters > 0.05 and meters < TELEPORT:
		add(mode, meters)


## Façon de se déplacer : à pied, sur la route, en bateau, en vol.
static func mode_of(vehicle: Node3D) -> StringName:
	if vehicle == null:
		return FOOT
	if vehicle is Aircraft:
		return AIR
	if vehicle is Boat:
		return SEA
	return ROAD


func _on_crime(kind: StringName, _at: Vector3, _severity: int, offender: Node) -> void:
	if not offender is Player:
		return
	match kind:
		&"pieton_renverse":
			add(RUN_OVER)
		&"meurtre":
			add(KILLS)
		&"policier_tue":
			add(COPS)


func _on_vehicle_entered(vehicle: Node3D) -> void:
	if vehicle and not vehicle.has_meta(&"stat_compte"):
		vehicle.set_meta(&"stat_compte", true)
		add(VEHICLES)


func _on_cleared(reason: StringName) -> void:
	if reason == &"semee":
		add(LOST)


func _on_died(_cause: String) -> void:
	add(DEATHS)


func _on_arrested() -> void:
	add(ARRESTS)


func _on_robbed(_site: Node3D, _cash: int) -> void:
	add(ROBBERIES)


func _on_exploded(_vehicle: Node3D) -> void:
	add(BLASTS)


# --- Le carnet ----------------------------------------------------------------------------------

static func km(stat: StringName) -> String:
	return "%.1f km" % (value(stat) / 1000.0)


## Les lignes du carnet : [intitulé, valeur]. `info` : voir Completion.info.
static func notebook(info: Dictionary) -> Array:
	var lines: Array = []
	var items := Completion.items(info)
	lines.append(["Jeu complété", "%d %%" % Completion.percent(info)])
	for item: Array in items:
		lines.append([item[0], "%d / %d" % [item[1], item[2]]])
	lines.append(["À pied (et à la nage)", km(FOOT)])
	lines.append(["Sur la route", km(ROAD)])
	lines.append(["En bateau", km(SEA)])
	lines.append(["Dans les airs", km(AIR)])
	lines.append(["Véhicules « empruntés »", str(count(VEHICLES))])
	lines.append(["Gens renversés", "%d. Excuses présentées : 0." % count(RUN_OVER)])
	lines.append(["Passants envoyés au paradis", str(count(KILLS))])
	lines.append(["Policiers abattus", str(count(COPS))])
	lines.append(["Polices semées", str(count(LOST))])
	lines.append(["Arrestations", "%d. Avocat : toujours le même." % count(ARRESTS)])
	lines.append(["Séjours à l'hôpital", str(count(DEATHS))])
	lines.append(["Boutiques braquées", str(count(ROBBERIES))])
	lines.append(["Véhicules partis en fumée", str(count(BLASTS))])
	lines.append(["Plus gros combo de cascades", str(StuntScore.record())])
	if GameState.flags.get(CHEATER_FLAG, false):
		lines.append(["Tricheuse", "%d codes composés. La cabine s'en souvient." % count(CHEATS)])
	return lines
