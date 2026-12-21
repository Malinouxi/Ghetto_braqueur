class_name StepRob
extends MissionStep
## Braquer une boutique : la plus proche du lieu `place` qui a une caisse
## (et, si `shop_id` est donné, de cette enseigne). Fini quand elle repart
## avec de l'argent (sac plein ou alarme). Tuer le caissier fait rater.

@export var place := ""
## Enseigne voulue (data/shops/<id>.tres) ; vide : n'importe laquelle.
@export var shop_id: StringName
@export var killed_text := "Le caissier est mort : sa caisse est partie avec lui."
## Chrono (s) : depuis le début de l'étape, ou (`shared_clock`) depuis le
## premier braquage d'une suite d'étapes au chrono commun (« Les conserves » :
## trois supérettes en 5 minutes, Cabines 4/6). 0 : pas de chrono.
@export var time_limit := 0.0
@export var shared_clock := false
@export var late_text := "Trop tard !"


func begin(run: MissionRun) -> void:
	var chosen := pick(run)
	run.vars["rob_%s" % run.step] = chosen.index if chosen else -1
	run.vars["rob_count_%s" % run.step] = chosen.times_robbed if chosen else 0
	if not shared_clock or _starts_clock(run):
		run.vars[_clock_key(run)] = run.elapsed


## Première étape au chrono commun (on y repart aussi après « Réessayer »).
func _starts_clock(run: MissionRun) -> bool:
	for i in mini(run.step, run.data.steps.size()):
		var other := run.data.steps[i] as StepRob
		if other and other.shared_clock:
			return false
	return true


func _clock_key(run: MissionRun) -> String:
	return "rob_clock" if shared_clock else "rob_clock_%s" % run.step


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get(_clock_key(run), run.elapsed)))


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
	var line := text
	if s and s.holdup.is_active():
		line = "Garde-le en joue (Crier : il se presse) et ne t'éloigne pas !"
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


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
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	return Result.RUNNING

