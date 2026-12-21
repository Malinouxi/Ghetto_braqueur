class_name StepDolphin
extends MissionStep
## Reprendre la casquette au dauphin (Cabines 5/6, le Pêcheur Philosophe) :
## Fidel (Dolphin) attend en `offset` du lieu `place` (dans l'eau profonde
## la plus proche) et file quand elle approche. À la barre d'un bateau, à
## moins de `boat_reach` m, ou à la nage, à moins de `swim_reach` m : la
## casquette est reprise. Chrono : `time_limit` depuis le début de l'étape.

@export var place := ""
@export var offset := Vector3.ZERO
@export var boat_reach := 6.0
@export var swim_reach := 1.8
@export var time_limit := 180.0
@export var late_text := "Fidel est parti à Cuba avec la casquette."
@export var caught_toast := "Casquette reprise ! Fidel fait la tête (et des bulles)."


func begin(run: MissionRun) -> void:
	var at := run.resolve(place) + offset
	if Sea.depth_at(at.x, at.z) < Dolphin.MIN_DEPTH and run.missions.world:
		var water := run.missions.world.water_near(at)
		if water != Vector3.INF:
			at = water
	at.y = 0.0
	var d := Dolphin.create(at)
	run.missions.add_child(d)
	run.add_prop(d)
	run.vars["dauphin"] = d
	run.vars["dauphin_debut"] = run.elapsed


func dolphin(run: MissionRun) -> Dolphin:
	var d: Variant = run.vars.get("dauphin")
	return d as Dolphin if d != null and is_instance_valid(d) else null


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get("dauphin_debut", run.elapsed)))


## Elle est assez près pour lui reprendre la casquette.
func close_enough(run: MissionRun, d: Dolphin) -> bool:
	var p := run.player()
	var her := run.actor_position()
	var flat := Vector2(d.position.x - her.x, d.position.z - her.z).length()
	if p and p.vehicle is Boat:
		return flat < boat_reach
	if p and p.is_swimming():
		return flat < swim_reach
	return false


func tick(run: MissionRun, delta: float) -> Result:
	var d := dolphin(run)
	if d == null:
		run.fail_reason = late_text
		return Result.FAILED
	if close_enough(run, d):
		d.queue_free()
		if not caught_toast.is_empty():
			EventBus.toast_requested.emit(caught_toast)
		return Result.DONE
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	d.advance(delta, run.actor_position())
	return Result.RUNNING


func objective(run: MissionRun) -> String:
	var line := text
	var d := dolphin(run)
	if d and d.mode == Dolphin.Mode.REST:
		line = "%s · il fait le malin, fonce !" % text
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


func target(run: MissionRun) -> Vector3:
	var d := dolphin(run)
	return d.global_position if d else Vector3.INF


func flies_there(_run: MissionRun) -> bool:
	return true
