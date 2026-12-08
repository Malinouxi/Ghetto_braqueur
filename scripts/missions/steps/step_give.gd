class_name StepGive
extends MissionStep
## Un donneur lui remet quelque chose (une arme et des munitions, de
## l'argent), puis ses répliques défilent.

@export var weapon: StringName
@export var ammo := 0
@export var money := 0


func begin(_run: MissionRun) -> void:
	if weapon != &"":
		GameState.arsenal.give(weapon, ammo)
	if money > 0:
		GameState.add_money(money)


func tick(run: MissionRun, _delta: float) -> Result:
	return Result.RUNNING if run.is_talking() else Result.DONE
