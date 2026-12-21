class_name StepDestroy
extends MissionStep
## Faire sauter `count` véhicules (Cabines 1/6, défi « Démolition ») :
## n'importe lesquels, n'importe comment (Vehicle.explosions compte). Chrono :
## `time_limit` depuis le début de l'étape.

@export var count := 5
@export var time_limit := 0.0
@export var late_text := "Trop tard !"


func begin(run: MissionRun) -> void:
	run.vars["boum_debut_%s" % run.step] = Vehicle.explosions
	run.vars["boum_temps_%s" % run.step] = run.elapsed


func destroyed(run: MissionRun) -> int:
	return Vehicle.explosions - int(run.vars.get("boum_debut_%s" % run.step, Vehicle.explosions))


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get("boum_temps_%s" % run.step, run.elapsed)))


func objective(run: MissionRun) -> String:
	var left := maxi(count - destroyed(run), 0)
	var line := text % left if text.contains("%d") else "%s (%d)" % [text, left]
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


func tick(run: MissionRun, _delta: float) -> Result:
	if destroyed(run) >= count:
		return Result.DONE
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	return Result.RUNNING
