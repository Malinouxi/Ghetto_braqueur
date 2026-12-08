class_name StepLoseWanted
extends MissionStep
## Semer la police (plus aucune étoile). Fini tout de suite si personne ne la
## cherche.


func objective(_run: MissionRun) -> String:
	return text if not text.is_empty() else "Sème la police !"


func tick(_run: MissionRun, _delta: float) -> Result:
	return Result.DONE if GameState.wanted.stars == 0 else Result.RUNNING
