class_name Gps
extends Node
## GPS : destination choisie sur la carte, itinéraire par la route jusqu'à elle.
##
## L'itinéraire est recalculé quand l'héroïne s'est déplacée d'une dizaine de
## mètres (il part toujours de la route la plus proche d'elle) ; il est
## effacé à l'arrivée. Le radar et la carte le dessinent. Une destination de
## mission reste jusqu'à ce que la mission en change (pas de « Vous êtes
## arrivée » : la mission dit quand c'est fait) ; celle d'une course en mer ou
## dans les airs se rejoint à vol d'oiseau.

const REFRESH_DISTANCE := 12.0
const ARRIVAL_DISTANCE := 25.0

var map: IslandMap
## Fonction qui renvoie la position suivie (l'héroïne ou sa voiture).
var tracked: Callable

## Destination (x, z), ou Vector2.INF s'il n'y en a pas.
var target := Vector2.INF
## Points (x, z) de l'itinéraire, du plus proche au plus lointain.
var route := PackedVector2Array()
## Destination tenue par une mission (`set_target(..., true)`).
var held := false
## À vol d'oiseau : une ligne droite, sans route.
var direct := false
var _computed_from := Vector2.INF


func has_target() -> bool:
	return target != Vector2.INF


func set_target(point: Vector2, hold := false, straight := false) -> void:
	target = point
	held = hold
	direct = straight
	_computed_from = Vector2.INF
	_update(true)
	EventBus.gps_changed.emit()


func clear() -> void:
	target = Vector2.INF
	held = false
	direct = false
	route = PackedVector2Array()
	EventBus.gps_changed.emit()


## Longueur restante de l'itinéraire (m).
func remaining() -> float:
	return IslandMap.RoadGraph.length_of(route)


func _physics_process(_delta: float) -> void:
	if has_target():
		_update(false)


func _position() -> Vector2:
	var p: Vector3 = tracked.call()
	return Vector2(p.x, p.z)


func _update(force: bool) -> void:
	var from := _position()
	if from.distance_to(target) < ARRIVAL_DISTANCE:
		if held:
			_computed_from = from
			route = PackedVector2Array([from, target])
			return
		clear()
		EventBus.toast_requested.emit("Vous êtes arrivée.")
		return
	if not force and from.distance_to(_computed_from) < REFRESH_DISTANCE:
		return
	_computed_from = from
	if direct:
		route = PackedVector2Array([from, target])
		return
	route = map.graph.route(from, target)
	if not route.is_empty():
		# Dernier bout à vol d'oiseau, de la route jusqu'au point choisi.
		route.append(target)
