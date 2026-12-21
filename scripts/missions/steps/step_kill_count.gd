class_name StepKillCount
extends MissionStep
## Abattre `count` gangsters d'une bande (`style`) avec une arme imposée
## (Cabines 1/6, défi « Carnage ») : la bande arrive, hostile, d'une
## couronne de `ring` m autour du lieu ; un gangster tombé alors qu'elle n'a
## pas `weapon` en main (ou qu'elle est au volant) fait rater le défi. L'arme
## est prêtée par PayphoneCalls (et reprise à la fin). Chrono : `time_limit`
## depuis le début de l'étape.

@export var place := ""
@export var count := 6
@export var style := &"requins"
@export var crew: StringName = &"carnage"
## Arme imposée (vide : n'importe laquelle).
@export var weapon := &""
## Ils apparaissent à cette distance du lieu, au moins (m).
@export var ring := 26.0
## Ils viennent à la batte (corps à corps) plutôt qu'au pistolet.
@export var melee := false
@export var time_limit := 0.0
@export var late_text := "Trop tard !"
@export var wrong_text := "Avec l'arme que je t'ai dite. Pas autrement."


func _start_key(run: MissionRun) -> String:
	return "tuer_debut_%s" % run.step


func begin(run: MissionRun) -> void:
	run.vars[_start_key(run)] = run.elapsed
	if run.crew(crew) != null:
		return
	var c := run.spawn_crew(crew, run.resolve(place), count, false, ring, style)
	c.set_melee(melee)
	c.provoke()
	run.vars["tuer_vivants_%s" % run.step] = c.alive_count()


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get(_start_key(run), run.elapsed)))


func target(run: MissionRun) -> Vector3:
	var c := run.crew(crew)
	if c == null:
		return Vector3.INF
	var g := c.nearest_alive(run.actor_position())
	return g.global_position + Vector3.UP * 0.6 if g else Vector3.INF


func objective(run: MissionRun) -> String:
	var c := run.crew(crew)
	var left := c.alive_count() if c else count
	var line := text % left if text.contains("%d") else "%s (%d)" % [text, left]
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


## La bonne arme en main, à pied.
func right_weapon(run: MissionRun) -> bool:
	if weapon == &"":
		return true
	var p := run.player()
	return GameState.arsenal.current == weapon and (p == null or p.vehicle == null)


func tick(run: MissionRun, _delta: float) -> Result:
	var c := run.crew(crew)
	if c == null:
		run.fail_reason = "La bande a disparu."
		return Result.FAILED
	var key := "tuer_vivants_%s" % run.step
	var alive := c.alive_count()
	if alive < int(run.vars.get(key, alive)):
		if not right_weapon(run):
			run.fail_reason = wrong_text
			return Result.FAILED
	run.vars[key] = alive
	if alive == 0:
		return Result.DONE
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	return Result.RUNNING
