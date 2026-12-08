class_name StepTalk
extends MissionStep
## Une scène de dialogue : les répliques `lines` défilent, puis on passe à
## la suite (on peut toucher l'écran pour accélérer).


func tick(run: MissionRun, _delta: float) -> Result:
	return Result.RUNNING if run.is_talking() else Result.DONE
