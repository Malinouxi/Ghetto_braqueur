class_name StepJogger
extends MissionStep
## Le contrat Aérobic (Cabines 6/6, le Notaire) : Rick Sueur (Jogger) court
## sur la promenade du front de mer (IslandMap.beach["promenade"]), parti du
## point de la promenade le plus proche du lieu `place`. L'abattre. Chrono :
## `time_limit` depuis le début de l'étape.

@export var place := ""
@export var time_limit := 240.0
@export var late_text := "Rick Sueur a fini son footing. Il est rentré tourner sa cassette."
@export var done_toast := "Contrat rempli. Rick Sueur a fait son dernier étirement."


func begin(run: MissionRun) -> void:
	var map := run.world().map if run.world() else null
	var points := PackedVector3Array()
	if map and map.beach.has("promenade"):
		points = map.beach["promenade"]
	var at := run.resolve(place)
	var start := 0.0
	var best := INF
	for i in points.size():
		var d := Vector2(points[i].x - at.x, points[i].z - at.z).length()
		if d < best:
			best = d
			start = float(i)
	var j := Jogger.create(map, points, start, 1984)
	run.missions.add_child(j)
	run.add_prop(j)
	run.vars["presentateur"] = j
	run.vars["presentateur_debut"] = run.elapsed


func jogger(run: MissionRun) -> Jogger:
	var j: Variant = run.vars.get("presentateur")
	return j as Jogger if j != null and is_instance_valid(j) else null


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get("presentateur_debut", run.elapsed)))


func tick(run: MissionRun, delta: float) -> Result:
	var j := jogger(run)
	if j == null:
		run.fail_reason = late_text
		return Result.FAILED
	if j.is_dead():
		if not done_toast.is_empty():
			EventBus.toast_requested.emit(done_toast)
		return Result.DONE
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	j.advance(delta, run.actor_position())
	return Result.RUNNING


func objective(run: MissionRun) -> String:
	var line := text
	var j := jogger(run)
	if j and j.state == Jogger.State.PANT:
		line = "%s · il est essoufflé !" % text
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


func target(run: MissionRun) -> Vector3:
	var j := jogger(run)
	return j.global_position if j else Vector3.INF
