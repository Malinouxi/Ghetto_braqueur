class_name StepConvince
extends MissionStep
## « Le recouvrement » (Cabines 5/6, le Caddie) : un mauvais payeur (Debtor)
## sur chacun des lieux `places` (« golf:2 »...), à `spread` m du drapeau.
## Les convaincre au corps à corps (Debtor.HITS coups chacun) ; un mort ne
## paie pas : raté. Fini quand tous ont payé. Chrono : `time_limit`.

@export var places := PackedStringArray()
@export var spread := 4.0
@export var time_limit := 0.0
@export var late_text := "Trop tard : les mauvais payeurs sont rentrés chez leur avocat."
@export var dead_text := "Un mort ne rembourse pas. Le Caddie va devoir passer ça en pertes."
@export var paid_toast := "Dette réglée : %d / %d"


func begin(run: MissionRun) -> void:
	var map := run.world().map if run.world() else null
	var rng := RandomNumberGenerator.new()
	var list: Array = []
	for i in places.size():
		var at := run.resolve(places[i])
		at += Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * spread
		if map:
			at.y = map.walk_height_at(at.x, at.z)
		rng.seed = 5150 + i
		var d := Debtor.create(map, at, CharacterLook.random(&"golfeur", rng), 5150 + i)
		run.missions.add_child(d)
		run.add_prop(d)
		d.convinced.connect(_on_paid.bind(run))
		list.append(d)
	run.vars["debiteurs"] = list
	run.vars["debiteurs_debut"] = run.elapsed


func debtors(run: MissionRun) -> Array:
	return run.vars.get("debiteurs", [])


func paid_count(run: MissionRun) -> int:
	var n := 0
	for d: Variant in debtors(run):
		if is_instance_valid(d) and (d as Debtor).is_paid():
			n += 1
	return n


func _on_paid(run: MissionRun) -> void:
	if not paid_toast.is_empty():
		EventBus.toast_requested.emit(paid_toast % [paid_count(run), debtors(run).size()])


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get("debiteurs_debut", run.elapsed)))


func tick(run: MissionRun, delta: float) -> Result:
	var all := debtors(run)
	if all.is_empty():
		run.fail_reason = "Personne à qui réclamer."
		return Result.FAILED
	var her := run.actor_position()
	for d: Variant in all:
		if not is_instance_valid(d) or (d as Debtor).is_dead():
			run.fail_reason = dead_text
			return Result.FAILED
		(d as Debtor).advance(delta, her)
	if paid_count(run) >= all.size():
		return Result.DONE
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	return Result.RUNNING


func objective(run: MissionRun) -> String:
	var line := "%s (%d / %d)" % [text, paid_count(run), debtors(run).size()]
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


func target(run: MissionRun) -> Vector3:
	var her := run.actor_position()
	var best := Vector3.INF
	for d: Variant in debtors(run):
		if not is_instance_valid(d) or (d as Debtor).is_paid():
			continue
		var at := (d as Debtor).global_position
		if best == Vector3.INF or at.distance_to(her) < best.distance_to(her):
			best = at
	return best


func target_radius(_run: MissionRun) -> float:
	return 3.0
