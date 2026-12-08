class_name StepGoTo
extends MissionStep
## Aller quelque part : un lieu nommé, un donneur (« giver:fredo »), ou un
## décalage depuis le lieu. Avec `vehicle` : il faut y arriver au volant du
## véhicule de mission de ce nom, et il y est laissé (`leave_vehicle`).
## `no_wanted` : on ne valide pas avec des étoiles (« Sème les flics ! »).

@export var place := ""
@export var offset := Vector3.ZERO
@export var radius := 4.0
@export var vehicle: StringName
@export var leave_vehicle := false
@export var no_wanted := false
@export var wanted_text := "Sème les flics avant d'y aller !"


func begin(run: MissionRun) -> void:
	run.vars["goto_%s" % run.step] = run.resolve(place) + offset


func target(run: MissionRun) -> Vector3:
	return run.vars.get("goto_%s" % run.step, Vector3.INF)


func target_radius(_run: MissionRun) -> float:
	return radius


func objective(run: MissionRun) -> String:
	if no_wanted and GameState.wanted.stars > 0:
		return wanted_text
	if vehicle != &"" and not run.in_vehicle(vehicle):
		return "Remonte dans la %s !" % run.vehicle_name(vehicle)
	return text


func tick(run: MissionRun, _delta: float) -> Result:
	if vehicle != &"" and run.vehicle_lost(vehicle):
		return Result.FAILED
	var at := run.actor_position()
	var goal := target(run)
	if Vector2(at.x - goal.x, at.z - goal.z).length() > radius or absf(at.y - goal.y) > 6.0:
		return Result.RUNNING
	if vehicle != &"" and not run.in_vehicle(vehicle):
		return Result.RUNNING
	if no_wanted and GameState.wanted.stars > 0:
		return Result.RUNNING
	return Result.DONE


func finish(run: MissionRun) -> void:
	if leave_vehicle and vehicle != &"":
		run.drop_vehicle(vehicle)
