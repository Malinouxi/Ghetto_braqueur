class_name AircraftWatch
extends RefCounted
## Les passants et ce qui vole (retours d'après la 1.9) : un hélicoptère qui
## se pose ou rase le sol pousse les gens hors de son souffle ; plus loin,
## les curieux approchent, s'arrêtent en cercle et regardent, d'autres s'en
## vont. Un appareil qui passe au ras des têtes à pleine vitesse, lui, fait fuir.
## Tenu par Pedestrians, qui l'appelle toutes les EVERY images.

const EVERY := 10
## Hauteur (m) sous laquelle le souffle écarte les gens, et sous laquelle on
## remarque un appareil.
const WIND_GAP := 12.0
const NOTICE_GAP := 30.0
## Jusqu'où (m, à plat) les gens le remarquent.
const NOTICE := 48.0
## Curieux au plus autour d'un appareil, et part de ceux qui le remarquent.
const MAX_WATCHERS := 14
const CURIOUS := 0.55
const LEAVES := 0.25
## Écartés par le souffle, ils restent plus souvent (ils ont eu chaud).
const STAYS_NEAR := 0.7
## Au ras du sol à cette vitesse (m/s) : panique.
const BUZZ_SPEED := 16.0
const BUZZ_GAP := 9.0

var manager: Pedestrians
var _rng := RandomNumberGenerator.new()
## Visites : instance_id → [numéro, dernière image] (on retire au sort à
## chaque nouvelle visite d'un appareil, pas à chaque image).
var _visits := {}
var _tick := 0


func _init(peds: Pedestrians) -> void:
	manager = peds
	_rng.randomize()


## Rayon (m) que le souffle vide autour de l'appareil.
static func wind_radius(craft: Aircraft) -> float:
	var reach := craft.data.wingspan * 0.5 if craft.data.is_plane() else craft.data.rotor_radius
	return reach * 1.4 + 4.0


## En marche et assez bas pour qu'on le remarque.
static func is_noticed(craft: Aircraft) -> bool:
	if craft.is_wrecked() or craft.ground_gap > NOTICE_GAP:
		return false
	if craft is Helicopter:
		return (craft as Helicopter).rotor > 0.35
	return craft.driver != null


func update() -> void:
	_tick += 1
	var her := manager._player_pos
	for node in manager.get_tree().get_nodes_in_group(Vehicle.GROUP):
		var craft := node as Aircraft
		if craft and is_noticed(craft) and craft.global_position.distance_to(her) < Pedestrians.DESPAWN:
			_around(craft)


func _around(craft: Aircraft) -> void:
	var id := craft.get_instance_id()
	var visit: Array = _visits.get(id, [0, -100])
	if _tick - int(visit[1]) > 30:
		visit[0] = int(visit[0]) + 1
	visit[1] = _tick
	_visits[id] = visit
	var key := "%d/%d" % [id, visit[0]]
	var at := craft.global_position
	var wind := wind_radius(craft)
	var fast := craft.linear_velocity.length() > BUZZ_SPEED and craft.ground_gap < BUZZ_GAP
	var watchers := 0
	for ped in manager.active():
		if ped.curious:
			watchers += 1
	for ped in manager.active():
		if not ped.can_notice_aircraft():
			continue
		var d := Vector2(ped.global_position.x - at.x, ped.global_position.z - at.z).length()
		if d > NOTICE or absf(ped.global_position.y - (at.y - craft.ground_gap)) > 6.0:
			continue
		if fast and d < wind:
			ped.alarm(at)
			continue
		var seen: bool = ped.get_meta(&"craft", "") == key
		if d < wind and craft.ground_gap < WIND_GAP:
			if ped.state == Pedestrian.State.BACK_OFF and ped.target.distance_to(at) > wind:
				continue
			var stays := ped.curious if seen else _rng.randf() < STAYS_NEAR
			ped.set_meta(&"craft", key)
			ped.make_room(_spot(ped, at, wind + _rng.randf_range(1.0, 6.0)), at, stays, true)
			continue
		if ped.state == Pedestrian.State.WATCH:
			ped.keep_watching(at, _rng.randf_range(4.0, 9.0))
			continue
		if seen or fast:
			continue
		ped.set_meta(&"craft", key)
		var roll := _rng.randf()
		if roll < CURIOUS and watchers < MAX_WATCHERS:
			watchers += 1
			var ring := minf(d, wind + _rng.randf_range(2.0, 10.0))
			ped.make_room(_spot(ped, at, ring), at, true, false)
		elif roll > 1.0 - LEAVES:
			ped.make_room(_spot(ped, at, d + 14.0), at, false, false)


## Où se tenir à `radius` m de l'appareil, du côté où il est déjà : sur la
## terre, sans traverser un mur, hors de la chaussée si possible.
func _spot(ped: Pedestrian, center: Vector3, radius: float) -> Vector3:
	var from := ped.global_position
	var out := Vector2(from.x - center.x, from.z - center.z)
	var angle := out.angle() if out.length_squared() > 0.01 else _rng.randf() * TAU
	var fallback := from
	for turn: float in [0.0, 0.35, -0.35, 0.8, -0.8, 1.4, -1.4]:
		var p := Vector2(center.x, center.z) + Vector2.from_angle(angle + turn) * radius
		if manager.map.coast_distance_at(p.x, p.y) < 1.5:
			continue
		var to := Vector3(p.x, manager.map.walk_height_at(p.x, p.y), p.y)
		if absf(to.y - from.y) > 3.0 or not manager.ray(from + Vector3.UP * 0.9, to + Vector3.UP * 0.9).is_empty():
			continue
		if manager.map.road_clearance_at(p.x, p.y).x > 0.0:
			return to
		if fallback == from:
			fallback = to
	return fallback
