class_name StepLoseWanted
extends MissionStep
## Semer la police (plus aucune étoile). Fini tout de suite si personne ne la
## cherche, après `wait` secondes (le temps qu'un témoin appelle).

## Attente avant de conclure que personne ne la cherche (s).
@export var wait := 0.0


func begin(run: MissionRun) -> void:
	run.vars["lose_start_%s" % run.step] = run.elapsed


func objective(_run: MissionRun) -> String:
	return text if not text.is_empty() else "Sème la police !"


func tick(run: MissionRun, _delta: float) -> Result:
	if GameState.wanted.stars > 0:
		return Result.RUNNING
	var since := run.elapsed - float(run.vars.get("lose_start_%s" % run.step, run.elapsed))
	return Result.DONE if since >= wait else Result.RUNNING
