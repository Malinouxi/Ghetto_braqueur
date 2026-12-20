class_name StepFence
extends MissionStep
## Écouler le butin marqué (J8) chez le receleur, Don Chatarra, à la casse :
## il le reprend moins sa commission (`commission`), mais seulement si
## personne ne la suit (pas d'étoile). Paie `run.vars["butin"]` × (1 −
## commission) ; « Rien à vendre » si le sac est vide.

@export var giver := &"chatarra"
@export var commission := 0.3
@export var wanted_text := "Don Chatarra ne reçoit pas les flics : sème-les d'abord !"
@export var radius := 3.0
## Répliques du receleur au moment de payer (« qui|texte », %d : la somme).
@export var pay_lines := PackedStringArray()


func spot(run: MissionRun) -> Vector3:
	return run.resolve("giver:%s" % giver)


func payout(run: MissionRun) -> int:
	return roundi(int(run.vars.get("butin", 0)) * (1.0 - rate()))


## Sa commission : moins avec le vidéo-club (Les Affaires 1/6).
func rate() -> float:
	return Businesses.fence_commission(commission)


func objective(run: MissionRun) -> String:
	if GameState.wanted.stars > 0:
		return wanted_text
	return "%s ($%d, moins %d %%)" % [text, int(run.vars.get("butin", 0)), roundi(rate() * 100.0)]


func target(run: MissionRun) -> Vector3:
	return spot(run)


func target_radius(_run: MissionRun) -> float:
	return radius


func tick(run: MissionRun, _delta: float) -> Result:
	if GameState.wanted.stars > 0:
		return Result.RUNNING
	var d := run.actor_position() - spot(run)
	if Vector2(d.x, d.z).length() > radius + (3.0 if run.player() and run.player().vehicle else 0.0):
		return Result.RUNNING
	return Result.DONE


func finish(run: MissionRun) -> void:
	if run.failed:
		return
	var pay := payout(run)
	run.vars["butin"] = 0
	var p := run.player()
	if p and p.loot_bags > 0:
		p.set_loot_bags(0)
	if pay <= 0:
		return
	GameState.add_money(pay)
	GameState.flags["butin_ecoule"] = int(GameState.flags.get("butin_ecoule", 0)) + pay
	EventBus.toast_requested.emit("Don Chatarra t'en donne $%d. Le reste, c'est « pour les frais »." % pay)
