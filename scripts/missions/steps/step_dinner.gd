class_name StepDinner
extends MissionStep
## « Le rendez-vous » (Acte 4, 1/6) : rejoindre `giver` à sa table du
## *Flamant Rose* (il y est assis, il n'est plus devant la porte), puis
## l'écouter : les répliques `dinner` défilent (on peut les passer).

@export var giver: StringName = &"enzo"
@export var radius := 1.7
@export var dinner := PackedStringArray()


func _key(run: MissionRun, what: String) -> String:
	return "diner_%s_%s" % [what, run.step]


func guest(run: MissionRun) -> CharacterVisual:
	var v: Variant = run.vars.get(_key(run, "invite"))
	return v as CharacterVisual if v != null and is_instance_valid(v) else null


func begin(run: MissionRun) -> void:
	run.vars[_key(run, "assise")] = false
	if guest(run) or Casino.current == null or Casino.current.service == null:
		return
	run.vars[_key(run, "parti")] = GiverAway.send(run, giver)
	var visual := CharacterVisual.new()
	visual.name = "EnzoATable"
	run.missions.add_child(visual)
	visual.global_transform = Casino.current.table_xf()
	visual.setup(MissionCatalog.look(giver))
	visual.set_pose(CharacterVisual.Pose.SIT, true)
	run.add_prop(visual)
	run.vars[_key(run, "invite")] = visual


func target(run: MissionRun) -> Vector3:
	return Vector3.INF if run.vars.get(_key(run, "assise"), false) else run.resolve("casino:table")


func target_radius(_run: MissionRun) -> float:
	return radius


func objective(run: MissionRun) -> String:
	return "Le dîner" if run.vars.get(_key(run, "assise"), false) else text


func tick(run: MissionRun, _delta: float) -> Result:
	if run.vars.get(_key(run, "assise"), false):
		return Result.RUNNING if run.is_talking() else Result.DONE
	var p := run.player()
	if p == null or p.vehicle:
		return Result.RUNNING
	var goal := run.resolve("casino:table")
	var her := run.actor_position()
	if Vector2(her.x - goal.x, her.z - goal.z).length() < radius and absf(her.y - goal.y) < 2.5:
		run.vars[_key(run, "assise")] = true
		run.missions.say(dinner)
	return Result.RUNNING


func finish(run: MissionRun) -> void:
	var g := guest(run)
	if g:
		g.queue_free()
	var away: Variant = run.vars.get(_key(run, "parti"))
	if away != null and is_instance_valid(away):
		(away as Node).queue_free()
