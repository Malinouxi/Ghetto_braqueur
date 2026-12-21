class_name StepKeepWanted
extends MissionStep
## Occuper la police (Cabines 1/6, défi « Les flics m'ennuient ») : elle
## monte tout de suite à `stars` étoiles et doit les garder `duration` s sans
## finir au poste ni à l'hôpital. Si elle les sème avant, c'est raté (la voix
## voulait qu'on les occupe). Les étoiles restent après : débrouille-toi.

@export var stars := 3
@export var duration := 120.0
@export var lost_text := "Tu les as semés trop tôt. Je t'avais dit de les occuper."


func begin(run: MissionRun) -> void:
	run.vars["flics_debut_%s" % run.step] = run.elapsed
	var at := run.actor_position()
	while GameState.wanted.stars < stars:
		GameState.wanted.add_star(at)


func time_left(run: MissionRun) -> float:
	return duration - (run.elapsed - float(run.vars.get("flics_debut_%s" % run.step, run.elapsed)))


func objective(run: MissionRun) -> String:
	var line := text % stars if text.contains("%d") else text
	return "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(time_left(run), 0.0)))]


func tick(run: MissionRun, _delta: float) -> Result:
	if time_left(run) <= 0.0:
		return Result.DONE
	if GameState.wanted.stars < stars:
		run.fail_reason = lost_text
		return Result.FAILED
	return Result.RUNNING
