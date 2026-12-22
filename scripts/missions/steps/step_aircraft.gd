class_name StepAircraft
extends MissionStep
## Monter dans l'appareil de la mission (Acte 4, 2/6), rangé sous le nom
## `vehicle`. Sans `place` : il attend sur sa place habituelle de l'île
## (AircraftSpots, celle du fichier `file`), à la place de l'appareil
## ordinaire. Avec `place` : posé là (décalage `offset`).

@export var vehicle: StringName = &"avion"
@export var file := "pelicano"
@export var place := ""
@export var offset := Vector3.ZERO
@export var yaw_deg := 0.0
@export var paint := Color(0, 0, 0, 0)


func begin(run: MissionRun) -> void:
	var data := VehicleCatalog.aircraft(file)
	if data == null or run.vehicle(vehicle) != null:
		return
	var world := run.world()
	if not place.is_empty():
		var at := run.resolve(place) + offset
		if world and world.map:
			at.y = world.map.ground_at(at.x, at.z)
		run.spawn_vehicle(vehicle, data, paint, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), at + Vector3.UP * 0.1))
		return
	var xform := Transform3D(Basis(), run.actor_position() + Vector3(8, 0.2, 0))
	var spots := world.aircraft_spots if world else null
	var index := -1
	var list: Array[Dictionary] = []
	if spots:
		list = spots.spots
	elif world and world.map:
		list = AircraftSpots.spots_of(world.map)
	for i in list.size():
		if list[i]["file"] == file:
			index = i
			xform = list[i]["transform"]
			break
	if spots and index >= 0:
		# L'appareil ordinaire laisse sa place (s'il y est, et vide).
		var craft: Variant = spots.crafts[index]
		if craft != null and is_instance_valid(craft) and (craft as Aircraft).driver == null \
				and (craft as Aircraft).global_position.distance_to(xform.origin) < 12.0:
			(craft as Aircraft).free()
			spots.crafts[index] = null
	var v := run.spawn_vehicle(vehicle, data, paint, xform)
	if spots and index >= 0:
		spots.held[index] = v.get_instance_id()


func target(run: MissionRun) -> Vector3:
	var v := run.vehicle(vehicle)
	return v.global_position + Vector3.UP * 3.2 if v else Vector3.INF


func tick(run: MissionRun, _delta: float) -> Result:
	var v := run.vehicle(vehicle)
	if v == null or v.is_wrecked():
		run.fail_reason = "L'appareil est une épave. Il n'a même pas décollé."
		return Result.FAILED
	return Result.DONE if run.in_vehicle(vehicle) else Result.RUNNING
