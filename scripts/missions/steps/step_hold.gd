class_name StepHold
extends MissionStep
## Tenir une zone (Les Affaires 3/6 : la fin d'une guerre de territoire) :
## rester dans le rectangle `area` (x, z) pendant `duration` secondes, avec
## `count` retardataires qui arrivent sur elle (bande `crew`). Sortie de la
## zone plus de `grace` secondes d'affilée : ratée. Les retardataires n'ont
## pas besoin d'être tous abattus.

@export var area := Rect2()
@export var duration := 45.0
@export var grace := 10.0
@export var count := 3
@export var crew: StringName = &"retardataires"
@export var style := &"requins"
@export var place := ""
@export var away_text := "Tu as abandonné le secteur."


func begin(run: MissionRun) -> void:
	run.vars["tenir"] = 0.0
	run.vars["dehors"] = 0.0
	if count > 0 and run.crew(crew) == null:
		var c := run.spawn_crew(crew, run.resolve(place), count, false, 0.0, style)
		c.provoke()


func inside(at: Vector3) -> bool:
	return area.has_point(Vector2(at.x, at.z))


func tick(run: MissionRun, delta: float) -> Result:
	if inside(run.actor_position()):
		run.vars["dehors"] = 0.0
		run.vars["tenir"] = float(run.vars.get("tenir", 0.0)) + delta
	else:
		run.vars["dehors"] = float(run.vars.get("dehors", 0.0)) + delta
		if float(run.vars["dehors"]) > grace:
			run.fail_reason = away_text
			return Result.FAILED
	return Result.DONE if float(run.vars["tenir"]) >= duration else Result.RUNNING


func objective(run: MissionRun) -> String:
	var left := maxf(duration - float(run.vars.get("tenir", 0.0)), 0.0)
	if not inside(run.actor_position()):
		return "Reviens dans le secteur ! %s" % StepGoTo.clock_text(maxf(grace - float(run.vars.get("dehors", 0.0)), 0.0))
	return "%s %s" % [text, StepGoTo.clock_text(left)]


func target(run: MissionRun) -> Vector3:
	if inside(run.actor_position()):
		return Vector3.INF
	var c := area.get_center()
	var at := run.resolve(place)
	return Vector3(c.x, at.y, c.y) if at == Vector3.INF else at


func shows_marker(_run: MissionRun) -> bool:
	return true
