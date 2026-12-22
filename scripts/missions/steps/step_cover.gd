class_name StepCover
extends StepEliminate
## Éliminer une bande pendant qu'El Mudo couvre d'en haut (Acte 4, 4/6) :
## `Marksman` posté sur le toit ou la pile de conteneurs qui voit le mieux.

@export var cover_text := "El Mudo couvre"


func sniper(run: MissionRun) -> Marksman:
	var v: Variant = run.vars.get("tireur_%s" % run.step)
	return v as Marksman if is_instance_valid(v) and not (v as Node).is_queued_for_deletion() else null


func begin(run: MissionRun) -> void:
	super(run)
	if sniper(run):
		return
	var center := run.resolve(place) + offset
	var world := run.world()
	if world == null:
		return
	var perch := Marksman.find_perch(world.map, center, world.get_world_3d().direct_space_state if world.is_inside_tree() else null)
	if perch == Vector3.INF:
		return
	var m := Marksman.post(run.missions, perch, center)
	run.vars["tireur_%s" % run.step] = m
	run.add_prop(m)


func objective(run: MissionRun) -> String:
	var m := sniper(run)
	var base := super(run)
	return "%s · %s : %d" % [base, cover_text, m.kills] if m and m.kills > 0 else base


func stage(run: MissionRun) -> void:
	var p := run.player()
	var center := run.resolve(place) + offset
	p.respawn_at(Transform3D(Basis(), center + Vector3(0, 0.3, 14)))
	if run.crew(crew):
		run.crew(crew).provoke()
