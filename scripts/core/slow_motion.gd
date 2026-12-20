class_name SlowMotion
extends RefCounted
## Ralenti et arrêts sur image (Bitume 2/6) : la seule source de vérité pour
## `Engine.time_scale`. Chacun demande un ralenti (`request` : vitesse du temps,
## durée en secondes réelles, priorité) sous un nom ; la plus forte priorité
## l'emporte, puis la plus lente. Les durées se comptent en temps réel
## (Time.get_ticks_msec) : un ralenti ne s'allonge pas lui-même.
##
## `update()` est appelé à chaque image par le nœud « Ralenti » de l'île
## (`SlowMotion.Ticker`) ; `reset()` à la sortie de l'île et dans les tests.
## Pas de réglage (choix du joueur) : le ralenti est court et pas trop fréquent
## (`COOLDOWN` entre deux ralentis de cinéma).

## Ralenti du menu Debug (permanent, passe avant tout).
const DEBUG := &"debug"
const DEBUG_PRIORITY := 100
## Arrêt sur image : vitesse du temps, priorité, écart minimal (ms réelles).
const HIT_STOP_SCALE := 0.05
const HIT_STOP_PRIORITY := 50
const HIT_STOP_GAP := 500
## Deux ralentis de cinéma (`cinema`) pas à moins de tant (ms réelles).
const COOLDOWN := 4000
## Sous cette vitesse du temps, le son garde sa hauteur (un arrêt sur image ne
## fait pas « vrrrou »).
const AUDIO_FROM := 0.2

## Nom → [vitesse, fin (ms, INF : sans fin), priorité].
static var _requests := {}
static var _last_hit_stop := -100000
static var _last_cinema := -100000


## Demande un ralenti : `scale` (vitesse du temps), pendant `seconds` (réelles ;
## INF : jusqu'à `release`). Renvoie faux s'il est refusé (`cinema` : un autre
## ralenti de cinéma vient d'avoir lieu).
static func request(id: StringName, scale: float, seconds: float, priority := 0, cinema := false) -> bool:
	var now := Time.get_ticks_msec()
	if cinema:
		if now - _last_cinema < COOLDOWN or is_slowed():
			return false
		_last_cinema = now
	var until := INF if is_inf(seconds) else float(now) + seconds * 1000.0
	_requests[id] = [scale, until, priority]
	_apply()
	return true


static func release(id: StringName) -> void:
	if _requests.erase(id):
		_apply()


## Arrêt sur image de `ms` millisecondes (réelles), pas plus d'un toutes les
## HIT_STOP_GAP ms.
static func hit_stop(ms: float) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_hit_stop < HIT_STOP_GAP or _requests.has(DEBUG):
		return false
	_last_hit_stop = now
	return request(&"arret", HIT_STOP_SCALE, ms / 1000.0, HIT_STOP_PRIORITY)


## Un ralenti en cours (hors menu Debug) ?
static func is_slowed() -> bool:
	for id: StringName in _requests:
		if id != DEBUG:
			return true
	return false


static func has(id: StringName) -> bool:
	return _requests.has(id)


## Retire les demandes finies (appelé à chaque image).
static func update() -> void:
	if _requests.is_empty():
		return
	var now := float(Time.get_ticks_msec())
	var done: Array[StringName] = []
	for id: StringName in _requests:
		if now >= float(_requests[id][1]):
			done.append(id)
	for id in done:
		_requests.erase(id)
	if not done.is_empty():
		_apply()


## La vitesse du temps voulue : plus forte priorité, puis la plus lente.
static func current_scale() -> float:
	var best := 1.0
	var best_priority := -INF
	for id: StringName in _requests:
		var r: Array = _requests[id]
		var priority := float(r[2])
		var scale := float(r[0])
		if priority > best_priority or (priority == best_priority and scale < best):
			best_priority = priority
			best = scale
	return best


static func _apply() -> void:
	var scale := current_scale()
	Engine.time_scale = scale
	# Son plus grave pendant un vrai ralenti, inchangé pendant un arrêt sur image.
	AudioServer.playback_speed_scale = clampf(scale + 0.25, 0.5, 1.0) if scale >= AUDIO_FROM else 1.0


## Tout repart à vitesse normale (sortie de l'île, tests).
static func reset() -> void:
	_requests.clear()
	_last_hit_stop = -100000
	_last_cinema = -100000
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0


## Une voiture saute à moins de tant (m) d'elle : ralenti de cinéma.
const EXPLOSION_RANGE := 25.0
const EXPLOSION_SLOW := 0.35
const EXPLOSION_SLOW_TIME := 0.8


## Nœud « Ralenti » de l'île : fait avancer les durées (temps réel, même en
## pause) et ralentit les explosions de voitures tout près d'elle.
class Ticker:
	extends Node

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		EventBus.vehicle_exploded.connect(_on_vehicle_exploded)

	func _process(_delta: float) -> void:
		SlowMotion.update()

	func _exit_tree() -> void:
		if EventBus.vehicle_exploded.is_connected(_on_vehicle_exploded):
			EventBus.vehicle_exploded.disconnect(_on_vehicle_exploded)
		SlowMotion.reset()

	func _on_vehicle_exploded(vehicle: Node3D) -> void:
		var player := get_tree().get_first_node_in_group(&"player") as Node3D
		if player and is_instance_valid(vehicle) \
				and player.global_position.distance_to(vehicle.global_position) < SlowMotion.EXPLOSION_RANGE:
			SlowMotion.request(&"explosion", SlowMotion.EXPLOSION_SLOW, SlowMotion.EXPLOSION_SLOW_TIME, 10, true)
