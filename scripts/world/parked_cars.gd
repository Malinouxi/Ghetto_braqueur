class_name ParkedCars
extends Node3D
## Voitures garées le long des trottoirs : modèle et couleur selon la richesse
## du quartier (épaves rouillées au ghetto, sportives rouges chez les riches).
##
## Il y a des centaines de places sur l'île, mais seules les plus proches de
## l'héroïne reçoivent une voiture ; les autres sont retirées quand elle
## s'éloigne. Une fois posée, une voiture s'endort et ne coûte plus rien tant
## qu'on ne la touche pas. Chaque place a toujours la même voiture (graine fixe),
## quand elle en a une : selon l'heure, les voitures changent de quartier
## (`spot_used`, Commute).

const SPAWN_RADIUS := 110.0
const DESPAWN_RADIUS := 150.0
const MAX_CARS := 18
const SPAWNS_PER_TICK := 2
const TICK := 0.4
const GRID := 64.0

var map: IslandMap

var _catalog := {}
## Index de place → voiture.
var _cars := {}
## Places dont la voiture a été volée : vides tant qu'on reste dans le coin.
var _taken := {}
## Places réservées (voitures de mission) : on n'y gare rien.
var _reserved := {}
var _grid := {}
var _timer := 0.0


func _ready() -> void:
	for path in VehicleCatalog.PATHS:
		_catalog[path.get_file().get_basename()] = load(path)
	for i in map.parking.size():
		var p := map.parking[i].position
		var cell := Vector2i(floori(p.x / GRID), floori(p.z / GRID))
		# Un tableau « Packed » sorti du dictionnaire est une copie : on le remet.
		var list: PackedInt32Array = _grid.get(cell, PackedInt32Array())
		list.append(i)
		_grid[cell] = list
	EventBus.vehicle_entered.connect(_on_vehicle_entered)


## Après une téléportation : retire et pose tout de suite.
func refresh_now() -> void:
	_timer = TICK
	_tick(MAX_CARS)


func car_count() -> int:
	return _cars.size()


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = TICK
	_tick(SPAWNS_PER_TICK)


func _center() -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	return player.global_position if player else Vector3.ZERO


func _tick(budget: int) -> void:
	var center := _center()
	for idx: int in _cars.keys():
		var v := _cars[idx] as Vehicle
		if not is_instance_valid(v):
			_cars.erase(idx)
		elif v.driver == null and v.global_position.distance_to(center) > DESPAWN_RADIUS:
			v.queue_free()
			_cars.erase(idx)
	for idx: int in _taken.keys():
		if map.parking[idx].position.distance_to(center) > DESPAWN_RADIUS:
			_taken.erase(idx)
	var near := spots_near(center, SPAWN_RADIUS)
	for idx in near:
		if _cars.size() >= MAX_CARS or budget <= 0:
			break
		if _cars.has(idx) or _taken.has(idx) or _reserved.has(idx):
			continue
		if map.parking[idx].position.distance_to(center) < 5.0:
			continue
		if not spot_used(idx, DayNight.clock):
			continue
		_spawn(idx)
		budget -= 1


## La place a-t-elle une voiture à cette heure ? Les quartiers où l'on dort
## se vident le jour, ceux où l'on travaille se vident la nuit (Commute). Une
## place à véhicule imposé (voiturette du golf) est toujours prise.
func spot_used(idx: int, hour: float) -> bool:
	var spot := map.parking[idx]
	if spot.model != &"":
		return true
	return Commute.parked(map.zones[spot.zone_index - 1].id, idx, hour)


## Réserve une place (voiture de mission) : la voiture garée là, s'il y en a
## une sans conducteur, s'en va.
func reserve(idx: int) -> void:
	_reserved[idx] = true
	var v: Variant = _cars.get(idx)
	if v != null and is_instance_valid(v) and (v as Vehicle).driver == null:
		(v as Vehicle).queue_free()
		_cars.erase(idx)


func release(idx: int) -> void:
	_reserved.erase(idx)


func is_reserved(idx: int) -> bool:
	return _reserved.has(idx)


## Places dans un rayon, de la plus proche à la plus lointaine.
func spots_near(center: Vector3, radius: float) -> Array[int]:
	var found: Array[int] = []
	var r := ceili(radius / GRID)
	var c := Vector2i(floori(center.x / GRID), floori(center.z / GRID))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var list: PackedInt32Array = _grid.get(c + Vector2i(dx, dz), PackedInt32Array())
			for idx in list:
				if map.parking[idx].position.distance_to(center) <= radius:
					found.append(idx)
	found.sort_custom(func(a: int, b: int) -> bool:
		return map.parking[a].position.distance_squared_to(center) < map.parking[b].position.distance_squared_to(center))
	return found


func _spawn(idx: int) -> void:
	var spot := map.parking[idx]
	var zone := map.zones[spot.zone_index - 1]
	var rng := RandomNumberGenerator.new()
	rng.seed = idx * 7919 + 17
	var model: String = String(spot.model) if spot.model != &"" else zone.pick_vehicle(rng)
	# Trop long pour la place (dépanneuse dans une case de parking) : on retire.
	for attempt in 4:
		if not _catalog.has(model) or vehicle_length(_catalog[model]) <= spot.length:
			break
		model = zone.pick_vehicle(rng)
	if not _catalog.has(model) or vehicle_length(_catalog[model]) > spot.length:
		_taken[idx] = true
		return
	var v := Vehicle.create(_catalog[model])
	v.paint = zone.pick_vehicle_color(rng)
	v.transform = Transform3D(Basis(Vector3.UP, spot.yaw), spot.position + Vector3.UP * 0.35)
	v.set_meta(&"parking_spot", idx)
	add_child(v)
	_cars[idx] = v


## Longueur hors tout (le bras de levage d'une dépanneuse compris).
static func vehicle_length(data: VehicleData) -> float:
	return data.body_size.z + (VehicleModel.TOW_ARM + 0.3 if data.body_style == &"tow" else 0.0)


## Elle prend une voiture garée : la place reste vide ; une sportive à
## alarme se met à hurler (une seule fois).
func _on_vehicle_entered(vehicle: Node3D) -> void:
	if vehicle.has_meta(&"parking_spot"):
		var idx: int = vehicle.get_meta(&"parking_spot")
		_taken[idx] = true
		var car := vehicle as Vehicle
		if car and car.data.alarm and not car.has_meta(&"alarm_rang"):
			car.set_meta(&"alarm_rang", true)
			CarAlarm.ring(car, get_tree().get_first_node_in_group(&"player"))
