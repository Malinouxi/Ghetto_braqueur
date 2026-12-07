class_name TrafficSignals
extends RefCounted
## Feux tricolores des grands carrefours. Un même cycle partout (vert, orange,
## tout rouge), décalé d'un carrefour à l'autre. Deux groupes de branches : celles
## dans l'axe `Junction.signal_axis` (groupe 0) et les autres (groupe 1), qui ont
## le vert à tour de rôle. Les feux du ghetto sont en panne (orange clignotant) :
## on y passe chacun son tour, comme avant.
##
## L'heure des feux est celle de la circulation (`Traffic`), envoyée au shader
## des lampes à chaque image : ce que l'on voit est ce que les voitures respectent.

const GREEN := 0
const AMBER := 1
const RED := 2
## Groupe des feux en panne.
const BROKEN := 2

const GREEN_TIME := 12.0
const AMBER_TIME := 3.0
const ALL_RED := 1.0
const HALF := GREEN_TIME + AMBER_TIME + ALL_RED
const CYCLE := HALF * 2.0

## Distances depuis le bout de la voie (le bord du carrefour, là où commence le
## virage des voitures) : passage piéton, ligne d'arrêt, poteau du feu.
const CROSS_NEAR := 1.5
const CROSS_FAR := 4.5
const STOP_LINE := 5.0
const POLE_AT := 5.6

const LAMP_SHADER := preload("res://shaders/traffic_light.gdshader")

static var _material: ShaderMaterial


## État du feu d'un groupe à l'instant `time` (GREEN, AMBER ou RED).
static func state(time: float, offset: float, group: int) -> int:
	var t := fposmod(time + offset - float(group) * HALF, CYCLE)
	if t < GREEN_TIME:
		return GREEN
	if t < GREEN_TIME + AMBER_TIME:
		return AMBER
	return RED


## Point du bout d'une branche, à `from_edge` mètres du carrefour, et direction
## qui s'éloigne du carrefour : [Vector3, Vector2].
static func arm_point(road: IslandMap.Road, at_start: bool, from_edge: float) -> Array:
	var s := road.trim_start + from_edge if at_start else road.length() - road.trim_end - from_edge
	var at: Array = IslandBuilder.road_point(road, s)
	var dir: Vector3 = at[1]
	var away := Vector2(dir.x, dir.z) * (1.0 if at_start else -1.0)
	return [at[0], away]


## Matériau des lampes (partagé par tous les feux).
static func lamp_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = LAMP_SHADER
		_material.set_shader_parameter(&"green_time", GREEN_TIME)
		_material.set_shader_parameter(&"amber_time", AMBER_TIME)
		_material.set_shader_parameter(&"half_cycle", HALF)
	return _material


## Avance l'heure des lampes (appelé par la circulation à chaque image).
static func set_time(time: float) -> void:
	lamp_material().set_shader_parameter(&"signal_time", fposmod(time, CYCLE * 100.0))
