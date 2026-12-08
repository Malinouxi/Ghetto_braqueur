class_name StepRob
extends MissionStep
## Braquer une boutique : la plus proche du lieu `place` qui a une caisse
## (et, si `shop_id` est donné, de cette enseigne). Fini quand elle repart
## avec de l'argent (sac plein ou alarme). Tuer le caissier fait rater.

@export var place := ""
## Enseigne voulue (data/shops/<id>.tres) ; vide : n'importe laquelle.
@export var shop_id: StringName
@export var killed_text := "Le caissier est mort : sa caisse est partie avec lui."


func begin(run: MissionRun) -> void:
	var chosen := pick(run)
	run.vars["rob_%s" % run.step] = chosen.index if chosen else -1
	run.vars["rob_count_%s" % run.step] = chosen.times_robbed if chosen else 0


## La boutique visée : ouverte, caisse pleine, la plus proche du lieu.
func pick(run: MissionRun) -> ShopSite:
	var world := run.world()
	if world == null or world.shops == null:
		return null
	var near := run.resolve(place)
	var best: ShopSite = null
	var best_d := INF
	for candidate in world.shops.sites:
		if not candidate.data.can_be_robbed() or (shop_id != &"" and candidate.shop.id != shop_id):
			continue
		# Caisse vide (braquée il y a peu) ou caissier mort : une autre.
		if candidate.is_empty() or (candidate.clerk and not candidate.clerk.alive):
			continue
		var d := candidate.global_position.distance_to(near)
		if d < best_d:
			best_d = d
			best = candidate
	return best


func site(run: MissionRun) -> ShopSite:
	var idx: int = run.vars.get("rob_%s" % run.step, -1)
	var world := run.world()
	if idx < 0 or world == null or world.shops == null or idx >= world.shops.sites.size():
		return null
	return world.shops.sites[idx]


func target(run: MissionRun) -> Vector3:
	var s := site(run)
	return s.counter.global_position if s else Vector3.INF


func target_radius(_run: MissionRun) -> float:
	return 1.2


func objective(run: MissionRun) -> String:
	var s := site(run)
	if s and s.holdup.is_active():
		return "Garde-le en joue (Crier : il se presse) et ne t'éloigne pas !"
	return text


func tick(run: MissionRun, _delta: float) -> Result:
	var s := site(run)
	if s == null:
		run.fail_reason = "Pas de boutique à braquer."
		return Result.FAILED
	if s.times_robbed > int(run.vars.get("rob_count_%s" % run.step, 0)):
		return Result.DONE
	if s.clerk and not s.clerk.alive:
		run.fail_reason = killed_text
		return Result.FAILED
	return Result.RUNNING

