class_name Police
extends Node3D
## La police et ceux qui l'appellent.
##
## Les témoins : un délit de l'héroïne (EventBus.crime_committed) n'est vu que
## par les passants assez proches qui le voient (ou qui entendent les coups de
## feu). Certains courent à la cabine téléphonique la plus proche et appellent
## pendant quelques secondes (pastille jaune au-dessus d'eux, point sur le
## radar) : s'ils y arrivent, le délit est signalé (GameState.wanted : étoiles
## et zone de recherche). On les en empêche en les rattrapant : frappés,
## braqués, tués. Un témoin sorti de la zone simulée (trop loin de l'héroïne)
## finit son appel quand même.
##
## Un délit n'est signalé qu'une fois, même si plusieurs témoins l'appellent.
##
## Les policiers eux-mêmes (voitures de patrouille, policiers à pied : voir
## PoliceUnits) signalent tout de suite ce qu'ils voient.

const SEE_RANGE := 30.0
const HEAR_RANGE := 45.0
const MAX_CALLERS := 3
const BOOTH_RANGE := 160.0
const CALL_TIME := Vector2(5.0, 8.0)
const MARKER_HEIGHT := 2.3
const TOAST_EVERY := 4.0
## Ce que dit le témoin au téléphone, selon le pire délit qu'il a vu.
const CALL_LINES := {
	&"coups_de_feu": "« Allô, la police ? Une folle tire sur tout ce qui bouge ! »",
	&"tir_silencieux": "« Allô ? Une dame tire sur les gens. Très poliment. Sans bruit. »",
	&"meurtre": "« Police ? Il y a un mort ! La tueuse est habillée en rose ! »",
	&"pieton_renverse": "« Un chauffard vient d'écraser quelqu'un, il ne s'est même pas arrêté ! »",
	&"braquage_voiture": "« On vient de voler une voiture sous mes yeux ! »",
	&"vol_voiture": "« Police ? On vole une voiture de sport, l'alarme réveille toute la rue ! »",
	&"vol_bateau": "« Police ? Une fille en rose file avec mon jet-ski sans payer ! »",
	&"braquage_bateau": "« On vient de voler un bateau en pleine mer ! Le patron est à la flotte ! »",
	&"braquage": "« Au secours, on braque le magasin ! »",
	&"braquage_express": "« On vient de braquer ma caisse ! Une fille en rose ! »",
}
## Délits qu'on entend sans les voir : coups de feu, alarme de voiture.
const HEARD: Array[StringName] = [&"coups_de_feu", &"vol_voiture"]
const CALL_LINE := "« Allô, la police ? On agresse les gens en pleine rue, ici ! »"


## Un témoin en train d'appeler.
class Call:
	extends RefCounted
	var id := 0
	var ped_id := 0
	var booth := -1
	## Délits vus : [numéro, sorte, gravité].
	var crimes: Array = []
	var worst := &""
	var worst_stars := 0
	## Où était l'héroïne au dernier délit vu.
	var seen_at := Vector3.ZERO
	## Le témoin a disparu (trop loin) : l'appel aboutit dans `eta` secondes.
	var virtual := false
	var eta := 0.0
	var marker: MeshInstance3D


var map: IslandMap
var pedestrians: Pedestrians
var traffic: Traffic
## Les policiers dans les rues.
var units: PoliceUnits
## Position de l'héroïne (à pied ou en voiture).
var tracked: Callable
## Chance d'appeler forcée (tests) ; négative : selon le quartier.
var call_chance := -1.0

var _calls: Array[Call] = []
var _reported := {}
var _next_crime := 0
var _next_call := 0
var _booths := PackedInt32Array()
var _markers: Array[MeshInstance3D] = []
var _marker_mesh: QuadMesh
var _marker_material: ShaderMaterial
var _audio: AudioStreamPlayer
var _toast_cd := 0.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in map.scenario_points.size():
		if map.scenario_points[i].kind == &"cabine":
			_booths.append(i)
	_marker_mesh = QuadMesh.new()
	_marker_mesh.size = Vector2(0.6, 0.6)
	_marker_material = ShaderMaterial.new()
	_marker_material.shader = preload("res://shaders/phone_marker.gdshader")
	# Pastilles créées d'avance : le shader est compilé au chargement, pas au
	# premier témoin (saccade).
	for i in MAX_CALLERS:
		var marker := _take_marker()
		_markers.append(marker)
	_audio = AudioStreamPlayer.new()
	_audio.volume_db = -6.0
	add_child(_audio)
	units = PoliceUnits.new()
	units.name = "Unites"
	units.map = map
	units.traffic = traffic
	units.pedestrians = pedestrians
	units.tracked = tracked
	add_child(units)
	EventBus.crime_committed.connect(_on_crime)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_arrested.connect(_forget_calls)
	if pedestrians:
		pedestrians.caller_despawned.connect(_on_caller_despawned)
	GameState.wanted.stars_changed.connect(_on_stars_changed)
	GameState.wanted.cleared.connect(_on_cleared)


func _process(delta: float) -> void:
	_time += delta
	_toast_cd -= delta
	if tracked.is_valid():
		GameState.wanted.step(delta, tracked.call())
	_update_calls(delta)


# --- Témoins ------------------------------------------------------------------

func _on_crime(kind: StringName, at: Vector3, severity: int, offender: Node) -> void:
	if offender == null or not offender.is_in_group(&"player"):
		return
	_next_crime += 1
	var crime := [_next_crime, kind, severity]
	var seen_at: Vector3 = tracked.call() if tracked.is_valid() else at
	# Sous les yeux de la police : signalé tout de suite.
	if units and units.witnessed(at):
		var before := GameState.wanted.stars
		GameState.wanted.report(kind, seen_at, severity)
		if before == 0:
			_toast("Un flic t'a vue ! Police !", true)
		return
	if pedestrians == null:
		return
	var heard := HEARD.has(kind)
	# Pluie, brouillard : on voit moins loin (Weather.sight), on entend pareil.
	var reach := HEAR_RANGE if heard else SEE_RANGE * Weather.sight()
	var candidates: Array[Pedestrian] = []
	for ped in pedestrians.active():
		if not ped.can_witness() or ped.global_position.distance_to(at) > reach:
			continue
		if not heard and not _sees(ped, at):
			continue
		var call := _call_of(ped)
		if call:
			_add_crime(call, crime, seen_at)
		else:
			candidates.append(ped)
	candidates.sort_custom(func(a: Pedestrian, b: Pedestrian) -> bool:
		return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for ped in candidates:
		if active_calls() >= MAX_CALLERS:
			break
		if _rng.randf() < _chance(ped, kind):
			_start_call(ped, crime, seen_at)


## Le passant voit-il ce point (pas de mur entre les deux) ?
func _sees(ped: Pedestrian, at: Vector3) -> bool:
	return pedestrians.ray(ped.global_position + Vector3.UP * 1.6, at + Vector3.UP * 1.0).is_empty()


## Chance qu'un témoin appelle : on balance moins au ghetto que chez les riches,
## et plus quand c'est grave.
func _chance(ped: Pedestrian, kind: StringName) -> float:
	if call_chance >= 0.0:
		return call_chance
	var zone: ZoneData = map.zones[ped.zone_index - 1] if ped.zone_index > 0 else null
	var wealth := zone.wealth if zone else 0.5
	var rule: Array = Wanted.CRIMES.get(kind, [1, 1.0])
	return clampf(lerpf(0.4, 0.8, wealth) + 0.1 * (int(rule[0]) - 1), 0.0, 0.95)


func _start_call(ped: Pedestrian, crime: Array, seen_at: Vector3) -> bool:
	# Luz est dans le coin : plus une cabine ne marche.
	if Squad.jams(ped.global_position):
		return false
	var booth := find_booth(ped.global_position)
	if booth < 0:
		return false
	_next_call += 1
	var call := Call.new()
	call.id = _next_call
	call.ped_id = ped.get_instance_id()
	call.booth = booth
	call.marker = _take_marker()
	_add_crime(call, crime, seen_at)
	_calls.append(call)
	ped.go_call(booth, _rng.randf_range(CALL_TIME.x, CALL_TIME.y), call.id)
	_toast("Un témoin court appeler la police !")
	return true


func _add_crime(call: Call, crime: Array, seen_at: Vector3) -> void:
	for known: Array in call.crimes:
		if known[0] == crime[0]:
			return
	call.crimes.append(crime)
	call.seen_at = seen_at
	var rule: Array = Wanted.CRIMES.get(crime[1], [crime[2], 1.0])
	if int(rule[0]) >= call.worst_stars:
		call.worst_stars = int(rule[0])
		call.worst = crime[1]


func _call_of(ped: Pedestrian) -> Call:
	for call in _calls:
		if not call.virtual and call.ped_id == ped.get_instance_id() and ped.call_id == call.id:
			return call
	return null


## Cabine la plus proche (index dans map.scenario_points) qu'on peut rejoindre
## en ligne droite sans traverser d'immeuble, ou -1.
func find_booth(from: Vector3) -> int:
	var options: Array = []
	for idx in _booths:
		var p := map.scenario_points[idx].position
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d <= BOOTH_RANGE and not _booth_taken(idx) and not Breakables.point_broken(idx):
			options.append([d, idx])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(options.size(), 4):
		var idx: int = options[i][1]
		if _path_clear(from, booth_front(map.scenario_points[idx])):
			return idx
	return -1


## Devant la cabine, côté rue (on y entre par là).
static func booth_front(point: IslandMap.ScenarioPoint) -> Vector3:
	return point.position + Vector3(sin(point.yaw), 0.0, cos(point.yaw)) * 0.6


func _booth_taken(idx: int) -> bool:
	for call in _calls:
		if call.booth == idx and not call.virtual:
			return true
	return false


## Deux rayons à 3 m de haut (au-dessus du mobilier, sous les toits) : un
## immeuble les coupe tous les deux, un lampadaire un seul.
func _path_clear(a: Vector3, b: Vector3) -> bool:
	if pedestrians == null:
		return true
	var up := Vector3.UP * 3.0
	var flat := b - a
	flat.y = 0.0
	var side := Vector3(-flat.z, 0.0, flat.x).normalized() * 0.5
	return pedestrians.ray(a + up, b + up).is_empty() or pedestrians.ray(a + up + side, b + up + side).is_empty()


func active_calls() -> int:
	return _calls.size()


## Témoins visibles en train d'appeler : [position, avancement de l'appel].
func callers() -> Array:
	var out: Array = []
	for call in _calls:
		var ped := instance_from_id(call.ped_id) as Pedestrian if not call.virtual else null
		if ped:
			out.append([ped.global_position, ped.call_progress()])
	return out


# --- Suivi des appels -------------------------------------------------------------

func _update_calls(delta: float) -> void:
	for call in _calls.duplicate():
		if call.virtual:
			call.eta -= delta
			if call.eta <= 0.0:
				_complete(call)
			continue
		var ped := instance_from_id(call.ped_id) as Pedestrian
		if ped == null or ped.call_id != call.id:
			_drop(call, ped)
		elif ped.call_made:
			ped.call_id = 0
			ped.call_made = false
			_complete(call)
		elif not ped.is_calling():
			ped.call_id = 0
			_drop(call, ped)
		elif Breakables.point_broken(call.booth):
			_booth_wrecked(call, ped)
		else:
			_show_marker(call, ped)


## La cabine du témoin vient d'être démolie : il court à une autre, s'il y en
## a une ; sinon l'appel tombe à l'eau.
func _booth_wrecked(call: Call, ped: Pedestrian) -> void:
	var other := find_booth(ped.global_position)
	if other < 0:
		ped.call_id = 0
		ped.stop_call()
		_remove(call)
		_toast("Cabine en miettes : le témoin n'appellera pas.", true)
		return
	call.booth = other
	ped.go_call(other, _rng.randf_range(CALL_TIME.x, CALL_TIME.y), call.id)
	_toast("Cabine en miettes : le témoin court à une autre.")


func _on_caller_despawned(call_id: int, eta: float) -> void:
	for call in _calls:
		if call.id == call_id:
			call.virtual = true
			call.eta = eta
			_release_marker(call)


## L'appel aboutit : les délits qu'il raconte (pas encore signalés) comptent.
func _complete(call: Call) -> void:
	var fresh := false
	for crime: Array in call.crimes:
		if _reported.has(crime[0]):
			continue
		_reported[crime[0]] = true
		GameState.wanted.report(crime[1], call.seen_at, crime[2])
		fresh = true
	# Après coup : retirer le dernier appel oublie les délits déjà signalés.
	_remove(call)
	if fresh:
		EventBus.toast_requested.emit(CALL_LINES.get(call.worst, CALL_LINE))
		_toast_cd = TOAST_EVERY


func _drop(call: Call, ped: Pedestrian) -> void:
	_remove(call)
	if ped and not ped.alive:
		_toast("Témoin réduit au silence.", true)
	else:
		_toast("Le témoin n'appellera pas.", true)


func _remove(call: Call) -> void:
	_calls.erase(call)
	_release_marker(call)
	if _calls.is_empty():
		# Plus personne ne raconte ces délits-là : on peut oublier leurs numéros.
		_reported.clear()


func _on_player_died(_cause: String) -> void:
	_forget_calls()
	GameState.wanted.clear(&"morte")


## Morte ou arrêtée : les appels en cours ne comptent plus.
func _forget_calls() -> void:
	for call in _calls.duplicate():
		var ped := instance_from_id(call.ped_id) as Pedestrian
		if ped and ped.call_id == call.id:
			ped.call_id = 0
		_remove(call)


# --- Retours au joueur ---------------------------------------------------------------

func _on_stars_changed(stars: int, previous: int) -> void:
	if stars > previous and is_inside_tree():
		_audio.stream = PoliceSounds.get_sound(&"etoile")
		_audio.play()


func _on_cleared(reason: StringName) -> void:
	if (reason != &"semee" and reason != &"pot_de_vin") or not is_inside_tree():
		return
	_audio.stream = PoliceSounds.get_sound(&"semee")
	_audio.play()
	# Le pot-de-vin a sa propre réplique (Bribe).
	if reason == &"semee":
		EventBus.toast_requested.emit("Semée ! La police a perdu ta trace.")


func _toast(text: String, force := false) -> void:
	if _toast_cd > 0.0 and not force:
		return
	_toast_cd = TOAST_EVERY
	EventBus.toast_requested.emit(text)


func _take_marker() -> MeshInstance3D:
	var marker: MeshInstance3D
	if _markers.is_empty():
		marker = MeshInstance3D.new()
		marker.mesh = _marker_mesh
		marker.material_override = _marker_material
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Le shader l'agrandit avec la distance : on ne la coupe pas trop tôt au bord de l'écran.
		marker.extra_cull_margin = 4.0
		marker.top_level = true
		add_child(marker)
	else:
		marker = _markers.pop_back()
	marker.visible = false
	return marker


func _release_marker(call: Call) -> void:
	if call.marker:
		call.marker.visible = false
		_markers.append(call.marker)
		call.marker = null


func _show_marker(call: Call, ped: Pedestrian) -> void:
	if call.marker == null:
		return
	var progress := ped.call_progress()
	call.marker.visible = true
	call.marker.global_position = ped.global_position + Vector3.UP * MARKER_HEIGHT
	call.marker.set_instance_shader_parameter(&"progress", progress)
	# Clignote de plus en plus vite à mesure que l'appel avance.
	var speed := 4.0 + progress * 10.0
	call.marker.set_instance_shader_parameter(&"alpha", 0.85 + 0.15 * sin(_time * speed))
