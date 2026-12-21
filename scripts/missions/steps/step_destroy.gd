class_name StepDestroy
extends MissionStep
## Faire sauter `count` véhicules (Cabines 1/6, défi « Démolition ») :
## n'importe lesquels, n'importe comment (Vehicle.explosions compte). Chrono :
## `time_limit` depuis le début de l'étape.
##
## Avec `vehicle_model` (Cabines 4/6, « Le club de bridge ») : `count`
## voitures précises, garées à environ `distance` m du lieu `place` (couleurs
## `paints`), à cabosser : chacune compte quand son état tombe sous
## `dent_below` (ou qu'elle saute).

@export var count := 5
@export var time_limit := 0.0
@export var late_text := "Trop tard !"
@export var vehicle_model: VehicleData
@export var place := ""
@export var distance := 30.0
@export var paints := PackedColorArray()
@export var dent_below := 0.6


func begin(run: MissionRun) -> void:
	run.vars["boum_debut_%s" % run.step] = Vehicle.explosions
	run.vars["boum_temps_%s" % run.step] = run.elapsed
	if vehicle_model:
		var at := run.resolve(place)
		for i in count:
			var paint := paints[i % paints.size()] if not paints.is_empty() else Color(0, 0, 0, 0)
			run.spawn_parked(target_tag(i), vehicle_model, at, distance + i * 9.0, paint)


static func target_tag(i: int) -> StringName:
	return StringName("cible_%d" % i)


## La voiture `i` est assez cabossée (ou en miettes).
func dented(run: MissionRun, i: int) -> bool:
	var v := run.vehicle(target_tag(i))
	return v == null or v.is_wrecked() or v.health < dent_below


func destroyed(run: MissionRun) -> int:
	if vehicle_model:
		var n := 0
		for i in count:
			if dented(run, i):
				n += 1
		return n
	return Vehicle.explosions - int(run.vars.get("boum_debut_%s" % run.step, Vehicle.explosions))


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get("boum_temps_%s" % run.step, run.elapsed)))


func objective(run: MissionRun) -> String:
	var left := maxi(count - destroyed(run), 0)
	var line := text % left if text.contains("%d") else "%s (%d)" % [text, left]
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


func tick(run: MissionRun, _delta: float) -> Result:
	if destroyed(run) >= count:
		return Result.DONE
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	return Result.RUNNING


func target(run: MissionRun) -> Vector3:
	if vehicle_model == null:
		return Vector3.INF
	var her := run.actor_position()
	var best := Vector3.INF
	for i in count:
		if dented(run, i):
			continue
		var at := run.vehicle(target_tag(i)).global_position
		if best == Vector3.INF or at.distance_to(her) < best.distance_to(her):
			best = at
	return best
