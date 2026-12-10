class_name StepBoatChase
extends MissionStep
## Rattraper un hors-bord des Barracudas (acte 2) qui fuit avec la
## marchandise : il part à flot près du lieu `place` (+ `offset`), elle
## l'éperonne jusqu'à ce que son moteur cale, puis l'aborde. Fini quand elle
## est à sa barre ; il devient le véhicule de mission `tag`. Raté s'il coule,
## si elle le perd (plus de LOSE_DISTANCE m) ou perd son propre bateau
## (`vehicle`).

const LOSE_DISTANCE := 600.0

@export var place := ""
@export var offset := Vector3.ZERO
## Son bateau de mission, pour la poursuite.
@export var vehicle: StringName
## Nom du hors-bord pris, pour les étapes suivantes.
@export var tag: StringName = &"barracuda"
@export var board_text := "Le moteur a calé : aborde le hors-bord !"


func begin(run: MissionRun) -> void:
	var old := rival(run)
	if old:
		return
	var at := run.resolve(place) + offset
	var water := run.missions.world.water_near(at) if run.missions.world else Vector3.INF
	if water == Vector3.INF:
		water = Vector3(at.x, Sea.height_at(at.x, at.z), at.z)
	var her := run.actor_position()
	var away := Vector3(water.x - her.x, 0.0, water.z - her.z)
	var yaw := atan2(-away.x, -away.z) if away.length_squared() > 1.0 else 0.0
	var r := RivalBoat.spawn(run.missions, run.player(), RivalBoat.Mode.FLEE, Transform3D(Basis(Vector3.UP, yaw), water))
	run.add_prop(r)
	run.vars[_key(run)] = r


func _key(run: MissionRun) -> String:
	return "rival_%s" % run.step


func rival(run: MissionRun) -> RivalBoat:
	var r: Variant = run.vars.get(_key(run))
	if r == null or not is_instance_valid(r) or (r as Node).is_queued_for_deletion():
		return null
	return r as RivalBoat


func target(run: MissionRun) -> Vector3:
	var r := rival(run)
	return r.boat.global_position if r and is_instance_valid(r.boat) else Vector3.INF


func flies_there(_run: MissionRun) -> bool:
	return true


func objective(run: MissionRun) -> String:
	if vehicle != &"" and not run.in_vehicle(vehicle):
		return "Remonte dans ton %s !" % run.vehicle_name(vehicle)
	var r := rival(run)
	if r and r.stalled:
		return board_text
	return text


func tick(run: MissionRun, _delta: float) -> Result:
	var r := rival(run)
	if r == null or not is_instance_valid(r.boat):
		run.fail_reason = "Les Barracudas ont disparu."
		return Result.FAILED
	if r.boarded or run.player() and run.player().vehicle == r.boat:
		run.vehicles[tag] = r.boat
		r.boat.set_meta(&"mission", run.data.id)
		return Result.DONE
	if r.boat.is_wrecked():
		run.fail_reason = "Le hors-bord des Barracudas a coulé, avec la marchandise."
		return Result.FAILED
	if vehicle != &"" and run.vehicle_lost(vehicle):
		return Result.FAILED
	if run.actor_position().distance_to(r.boat.global_position) > LOSE_DISTANCE:
		run.fail_reason = "Les Barracudas t'ont semée."
		return Result.FAILED
	return Result.RUNNING


func finish(run: MissionRun) -> void:
	var r := rival(run)
	if r and r.boarded:
		# Le bateau est à elle : l'équipage (déjà à l'eau) s'en va.
		r.queue_free()
	run.vars.erase(_key(run))
