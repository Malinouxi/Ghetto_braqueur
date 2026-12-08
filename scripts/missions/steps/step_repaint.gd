class_name StepRepaint
extends MissionStep
## Faire repeindre le véhicule de mission `vehicle` à l'atelier de Tío Fredo
## (emplacement bleu, menu « Repeindre »). Fini quand sa couleur a changé.

@export var vehicle: StringName = &"voiture"


func begin(run: MissionRun) -> void:
	var v := run.vehicle(vehicle)
	if v:
		run.vars["paint_%s" % run.step] = v.paint


func target(_run: MissionRun) -> Vector3:
	return Workshop.current.bay if Workshop.current else Vector3.INF


func target_radius(_run: MissionRun) -> float:
	return Workshop.BAY_RADIUS


func objective(run: MissionRun) -> String:
	if not run.in_vehicle(vehicle):
		return "Remonte dans la %s !" % run.vehicle_name(vehicle)
	if GameState.wanted.stars > 0 and GameState.wanted.seen:
		return "Les flics te voient : décroche-les avant l'atelier !"
	return text


func tick(run: MissionRun, _delta: float) -> Result:
	if run.vehicle_lost(vehicle):
		return Result.FAILED
	var v := run.vehicle(vehicle)
	var before: Color = run.vars.get("paint_%s" % run.step, v.paint)
	return Result.RUNNING if v.paint.is_equal_approx(before) else Result.DONE
