class_name StepIgnite
extends MissionStep
## Allumer des bûchers (Cabines 4/6, « Le signe » du Prophète) : un Pyre à
## chaque décalage `points` autour du lieu `place` (posé au sol). L'arme
## `weapon` est prêtée avec `ammo` munitions le temps de l'étape (WeaponLoan :
## rendue à la fin de l'étape, ou quoi qu'il arrive à la fin de la mission). Fini quand tous brûlent. Chrono : `time_limit`.

@export var place := ""
@export var points := PackedVector3Array()
@export var weapon: StringName = &"lance_flammes"
@export var ammo := 160
@export var time_limit := 0.0
@export var late_text := "Trop tard : la marée a éteint le signe."
@export var lit_toast := "Bûcher allumé : %d / %d"


func begin(run: MissionRun) -> void:
	var map := run.world().map if run.world() else null
	var at := run.resolve(place)
	var pyres: Array = []
	for offset in points:
		var p := at + offset
		p.y = map.height_at(p.x, p.z) if map else p.y
		var pyre := Pyre.new()
		pyre.name = "Bucher"
		pyre.position = p
		run.missions.add_child(pyre)
		run.add_prop(pyre)
		pyre.lit_up.connect(_on_lit.bind(run))
		pyres.append(pyre)
	run.vars["buchers"] = pyres
	run.vars["buchers_debut"] = run.elapsed
	if weapon != &"":
		var loan := WeaponLoan.lend(weapon, ammo)
		run.missions.add_child(loan)
		run.add_prop(loan)
		run.vars["pret"] = loan


## Le signe brûle : l'arme prêtée est rendue tout de suite.
func finish(run: MissionRun) -> void:
	var loan: Variant = run.vars.get("pret")
	if loan != null and is_instance_valid(loan):
		(loan as WeaponLoan).give_back()


func _pyres(run: MissionRun) -> Array:
	return run.vars.get("buchers", [])


func lit_count(run: MissionRun) -> int:
	var n := 0
	for p: Variant in _pyres(run):
		if is_instance_valid(p) and (p as Pyre).lit:
			n += 1
	return n


func _on_lit(run: MissionRun) -> void:
	if not lit_toast.is_empty():
		EventBus.toast_requested.emit(lit_toast % [lit_count(run), _pyres(run).size()])


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get("buchers_debut", run.elapsed)))


func tick(run: MissionRun, _delta: float) -> Result:
	var all := _pyres(run)
	if all.is_empty():
		run.fail_reason = "Pas de bûcher à allumer."
		return Result.FAILED
	if lit_count(run) >= all.size():
		return Result.DONE
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	return Result.RUNNING


func objective(run: MissionRun) -> String:
	var line := "%s (%d / %d)" % [text, lit_count(run), _pyres(run).size()]
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


func target(run: MissionRun) -> Vector3:
	var her := run.actor_position()
	var best := Vector3.INF
	for p: Variant in _pyres(run):
		if not is_instance_valid(p) or (p as Pyre).lit:
			continue
		var at := (p as Pyre).global_position
		if best == Vector3.INF or at.distance_to(her) < best.distance_to(her):
			best = at
	return best


func target_radius(_run: MissionRun) -> float:
	return 3.0
