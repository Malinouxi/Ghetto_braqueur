class_name StepMeet
extends MissionStep
## Aller parler à une recrue (Acte 4, 4/6) : elle attend au lieu `place` (+
## `offset`, ramenée sur le trottoir le plus proche si `sidewalk`). Bouton
## « Parler à... », puis les répliques `talk`. `clears_wanted` : elle fait
## perdre sa trace à la police (Luz pirate le standard).

const REACH := 2.8

@export var role: StringName
@export var place := ""
@export var offset := Vector3.ZERO
@export var sidewalk := true
@export var talk := PackedStringArray()
@export var pose := CharacterVisual.Pose.NONE
@export var clears_wanted := false
@export var clear_toast := ""


func _key(run: MissionRun) -> String:
	return "rencontre_%s" % run.step


func figure(run: MissionRun) -> MissionFigure:
	var v: Variant = run.vars.get(_key(run))
	return v as MissionFigure if is_instance_valid(v) and not (v as Node).is_queued_for_deletion() else null


func begin(run: MissionRun) -> void:
	run.vars[_key(run) + "_dit"] = false
	if figure(run):
		return
	var at := run.resolve(place) + offset
	var world := run.world()
	if sidewalk and world:
		var crew := GangCrew.create(world)
		run.missions.add_child(crew)
		var spots := crew.free_spots(at, 1)
		crew.free()
		if not spots.is_empty():
			at = spots[0]
	var f := MissionFigure.new()
	f.name = "Recrue"
	run.missions.add_child(f)
	f.dress(Specialists.look(role), pose)
	f.global_position = at
	run.add_prop(f)
	run.vars[_key(run)] = f


func target(run: MissionRun) -> Vector3:
	var f := figure(run)
	return f.global_position if f else Vector3.INF


func target_radius(_run: MissionRun) -> float:
	return 1.4


func said(run: MissionRun) -> bool:
	return bool(run.vars.get(_key(run) + "_dit", false))


func shows_marker(run: MissionRun) -> bool:
	return not said(run)


func can_talk(run: MissionRun) -> bool:
	var f := figure(run)
	var p := run.player()
	return f != null and p != null and p.vehicle == null and not said(run) \
			and p.global_position.distance_to(f.global_position) < REACH


func action_text(run: MissionRun) -> String:
	return "Parler à %s" % Specialists.title(role) if can_talk(run) else ""


func act(run: MissionRun) -> void:
	if not can_talk(run):
		return
	run.vars[_key(run) + "_dit"] = true
	figure(run).talk()
	if clears_wanted and GameState.wanted.is_wanted():
		GameState.wanted.clear(&"piratage")
		if not clear_toast.is_empty():
			EventBus.toast_requested.emit(clear_toast)
	run.missions.say(talk)


func tick(run: MissionRun, _delta: float) -> Result:
	if figure(run) == null:
		run.fail_reason = "%s est partie. Sans dire au revoir." % Specialists.title(role)
		return Result.FAILED
	return Result.DONE if said(run) and not run.is_talking() else Result.RUNNING
