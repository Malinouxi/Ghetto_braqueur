class_name StepDynamite
extends MissionStep
## La pêche à la dynamite (Cabines 5/6, le Pêcheur Philosophe) : un banc de
## poissons (FishShoal) tourne à chaque décalage `points` autour du lieu
## `place` ; une grenade qui explose sous l'eau près d'un banc le fait
## remonter. L'arme `weapon` est prêtée avec `ammo` munitions (WeaponLoan,
## rendue à la fin). Plus rien à lancer et des bancs qui nagent encore (après
## `EMPTY_GRACE` s, le temps que la dernière explose) : raté. Chrono :
## `time_limit`.

const EMPTY_GRACE := 4.0

@export var place := ""
@export var points := PackedVector3Array()
@export var weapon: StringName = &"grenade"
@export var ammo := 6
@export var time_limit := 0.0
@export var late_text := "Trop tard : les poissons sont partis au large."
@export var empty_text := "Plus de grenades. Les mérous se moquent de toi."
@export var blast_toast := "Banc pêché : %d / %d"


func begin(run: MissionRun) -> void:
	var at := run.resolve(place)
	var shoals: Array = []
	for i in points.size():
		var p := at + points[i]
		p.y = 0.0
		var shoal := FishShoal.create(p, i * 2.1)
		run.missions.add_child(shoal)
		run.add_prop(shoal)
		shoal.blown_up.connect(_on_blown.bind(run))
		shoals.append(shoal)
	run.vars["bancs"] = shoals
	run.vars["bancs_debut"] = run.elapsed
	run.vars["bancs_vide"] = 0.0
	if weapon != &"":
		var loan := WeaponLoan.lend(weapon, ammo)
		run.missions.add_child(loan)
		run.add_prop(loan)
		run.vars["pret"] = loan


func finish(run: MissionRun) -> void:
	var loan: Variant = run.vars.get("pret")
	if loan != null and is_instance_valid(loan):
		(loan as WeaponLoan).give_back()


func shoals(run: MissionRun) -> Array:
	return run.vars.get("bancs", [])


func caught(run: MissionRun) -> int:
	var n := 0
	for s: Variant in shoals(run):
		if is_instance_valid(s) and (s as FishShoal).blasted:
			n += 1
	return n


func _on_blown(run: MissionRun) -> void:
	if not blast_toast.is_empty():
		EventBus.toast_requested.emit(blast_toast % [caught(run), shoals(run).size()])


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get("bancs_debut", run.elapsed)))


func tick(run: MissionRun, delta: float) -> Result:
	var all := shoals(run)
	if all.is_empty():
		run.fail_reason = "Pas de poisson à pêcher."
		return Result.FAILED
	if caught(run) >= all.size():
		return Result.DONE
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	if weapon != &"" and GameState.arsenal.total_ammo(weapon) <= 0:
		run.vars["bancs_vide"] = float(run.vars.get("bancs_vide", 0.0)) + delta
		if float(run.vars["bancs_vide"]) > EMPTY_GRACE:
			run.fail_reason = empty_text
			return Result.FAILED
	else:
		run.vars["bancs_vide"] = 0.0
	return Result.RUNNING


func objective(run: MissionRun) -> String:
	var line := "%s (%d / %d)" % [text, caught(run), shoals(run).size()]
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


func target(run: MissionRun) -> Vector3:
	var her := run.actor_position()
	var best := Vector3.INF
	for s: Variant in shoals(run):
		if not is_instance_valid(s) or (s as FishShoal).blasted:
			continue
		var at := (s as FishShoal).global_position
		if best == Vector3.INF or at.distance_to(her) < best.distance_to(her):
			best = at
	return best


func target_radius(_run: MissionRun) -> float:
	return FishShoal.ORBIT + 2.0


func flies_there(_run: MissionRun) -> bool:
	return true
