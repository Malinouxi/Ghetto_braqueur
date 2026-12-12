class_name GarbageRound
extends Node
## La tournée des éboueurs (jalon « Vie », étape 3) : un camion poubelle
## (`GarbageCar`) circule dans les quartiers de la ville le jour, pas trop
## loin de l'héroïne. Quand il disparaît (trop loin, volé, détruit), un autre
## revient au bout de `COOLDOWN` s, hors de sa vue.

const FROM := 6.0
const UNTIL := 20.0
const COOLDOWN := 45.0
const SPAWN_NEAR := 70.0
const SPAWN_FAR := 160.0
const TICK := 2.0
## Quartiers où passe la benne (pas sur les pistes ni la campagne).
const ROAD_KINDS: Array[StringName] = [&"avenue", &"rue"]

var traffic: Traffic
var day_night: DayNight
## Le camion en cours (son conducteur), ou null.
var truck: GarbageCar
var _truck_id := 0
var _cooldown := 8.0
var _timer := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "Eboueurs"
	_rng.randomize()


## La benne passe à cette heure.
static func on_duty(hour: float) -> bool:
	return hour >= FROM and hour < UNTIL


func alive() -> bool:
	return truck != null and is_instance_id_valid(_truck_id) and truck.mode != TrafficCar.Mode.GONE


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or traffic == null:
		return
	_timer = TICK
	if alive():
		return
	truck = null
	_cooldown -= TICK
	if _cooldown > 0.0:
		return
	if not on_duty(day_night.hour if day_night else 12.0):
		return
	if spawn(SPAWN_NEAR, SPAWN_FAR, get_viewport().get_camera_3d()):
		_cooldown = COOLDOWN


## Fait partir un camion entre `near` et `far` mètres de l'héroïne (hors de la
## vue de `camera`, si donnée). Vrai s'il est parti.
func spawn(near: float, far: float, camera: Camera3D) -> bool:
	for attempt in 4:
		var spot := traffic.find_spawn(near, far, camera)
		if spot.is_empty():
			continue
		var road := traffic.map.roads[spot[0]]
		if not road.type in ROAD_KINDS:
			continue
		var data := VehicleCatalog.service("basurero")
		var car := GarbageCar.new()
		var dir := 1 if _rng.randf() < 0.5 else -1
		var v := traffic.add_car(car, data, CharacterLook.random(&"eboueur", _rng), spot[0], spot[1], dir)
		car.temper = 0.8
		car.cruise = traffic.cruise_speed(car)
		car.speed = 0.0
		v.set_meta(&"service", &"eboueurs")
		truck = car
		_truck_id = car.get_instance_id()
		return true
	return false
