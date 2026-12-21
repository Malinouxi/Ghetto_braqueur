class_name StepPlant
extends MissionStep
## Poser quelque chose à des endroits précis (Les Affaires 5/6) : coller des
## affiches, poser une bombe. À pied, arrêtée à moins de `reach` m d'un point,
## pendant `hold_time` s. Les points : les panneaux publicitaires les plus
## proches du lieu (`source` = "pub"), des décalages autour du lieu
## (`points`), ou la voiture de mission `vehicle_model` garée près du lieu
## (retenue sous `tag`).
##
## `guards` : des vigiles autour (sécurité privée) ; s'ils la voient
## (`aggro_range`), c'est raté (« sans être vue »). `fuse` : la voiture saute
## tant de secondes après la dernière pose (« Éloigne-toi ! »).

@export var place := ""
@export var source := ""
@export var count := 1
@export var points := PackedVector3Array()
@export var vehicle_model: VehicleData
@export var tag: StringName = &"cible"
@export var paint := Color(0, 0, 0, 0)
@export var reach := 3.5
@export var hold_time := 2.0
@export var noun := "affiches"
@export var done_toast := ""
@export var time_limit := 0.0
@export var late_text := "Trop tard !"
@export var guards := 0
@export var aggro_range := 12.0
@export var seen_text := "Les vigiles t'ont vue."
@export var fuse := 0.0
## Elle doit être à au moins tant de mètres quand ça saute (sinon : « Trop près »).
@export var safe_distance := 0.0

const GUARD_CREW := &"vigiles_plant"


func begin(run: MissionRun) -> void:
	var at := run.resolve(place)
	var list: Array = []
	if vehicle_model:
		var v := run.vehicle(tag)
		if v == null:
			v = run.spawn_parked(tag, vehicle_model, at, 20.0, paint)
		at = v.global_position
		list.append(v.global_position)
	elif source == "pub":
		list = billboards_near(run.missions.world.map if run.missions.world else null, at, count)
	else:
		for p in points:
			list.append(at + p)
	run.vars["plant_points"] = list
	run.vars["plant_done"] = []
	run.vars["plant_hold"] = 0.0
	run.vars["plant_fuse"] = -1.0
	run.vars["plant_start"] = run.elapsed
	if guards > 0 and run.crew(GUARD_CREW) == null:
		var c := run.spawn_crew(GUARD_CREW, at, guards, false, 4.0, &"securite")
		c.aggro_range = aggro_range


## Les `n` panneaux publicitaires les plus proches de `at` (pied du panneau).
static func billboards_near(map: IslandMap, at: Vector3, n: int) -> Array:
	var out: Array = []
	if map == null:
		return out
	var boards: Array = map.billboards.duplicate()
	boards.sort_custom(func(a: IslandMap.Billboard, b: IslandMap.Billboard) -> bool:
		return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	for i in mini(n, boards.size()):
		var bb: IslandMap.Billboard = boards[i]
		out.append(Vector3(bb.position.x, map.ground_at(bb.position.x, bb.position.z), bb.position.z))
	return out


func remaining(run: MissionRun) -> Array:
	var out: Array = []
	var done: Array = run.vars.get("plant_done", [])
	var list: Array = run.vars.get("plant_points", [])
	for i in list.size():
		if not done.has(i):
			out.append(i)
	return out


func _point(run: MissionRun, i: int) -> Vector3:
	if vehicle_model:
		var v := run.vehicle(tag)
		if v:
			return v.global_position
	return (run.vars["plant_points"] as Array)[i]


func tick(run: MissionRun, delta: float) -> Result:
	var c := run.crew(GUARD_CREW)
	if c and c.hostile:
		run.fail_reason = seen_text
		return Result.FAILED
	if vehicle_model and run.vehicle(tag) == null:
		run.fail_reason = "La cible a disparu."
		return Result.FAILED
	var fuse_left: float = run.vars.get("plant_fuse", -1.0)
	if fuse_left >= 0.0:
		fuse_left -= delta
		run.vars["plant_fuse"] = fuse_left
		if fuse_left > 0.0:
			return Result.RUNNING
		var v := run.vehicle(tag)
		var close := v != null and run.actor_position().distance_to(v.global_position) < safe_distance
		if v:
			v.explode()
		if close:
			run.fail_reason = "Trop près ! Les journalistes t'ont filmée en train de courir."
			return Result.FAILED
		return Result.DONE
	if time_limit > 0.0 and run.elapsed - float(run.vars.get("plant_start", 0.0)) > time_limit:
		run.fail_reason = late_text
		return Result.FAILED
	var p := run.player()
	var her := run.actor_position()
	var here := -1
	if p and p.vehicle == null and p.velocity.length() < 1.5:
		for i: int in remaining(run):
			var at := _point(run, i)
			if Vector2(at.x - her.x, at.z - her.z).length() < reach and absf(at.y - her.y) < 4.0:
				here = i
				break
	if here < 0:
		run.vars["plant_hold"] = 0.0
		return Result.RUNNING
	var hold := float(run.vars.get("plant_hold", 0.0)) + delta
	run.vars["plant_hold"] = hold
	if hold < hold_time:
		return Result.RUNNING
	run.vars["plant_hold"] = 0.0
	(run.vars["plant_done"] as Array).append(here)
	var left := remaining(run).size()
	var total := (run.vars["plant_points"] as Array).size()
	if not done_toast.is_empty():
		EventBus.toast_requested.emit(done_toast % [total - left, total] if done_toast.count("%d") == 2 else done_toast)
	SoundKit.ui(&"clic", -4.0)
	if left > 0:
		return Result.RUNNING
	if fuse > 0.0:
		run.vars["plant_fuse"] = fuse
		return Result.RUNNING
	return Result.DONE


func finish(run: MissionRun) -> void:
	var c := run.crew(GUARD_CREW)
	if c:
		c.release()


func objective(run: MissionRun) -> String:
	var fuse_left: float = run.vars.get("plant_fuse", -1.0)
	if fuse_left >= 0.0:
		return "Éloigne-toi ! %s" % StepGoTo.clock_text(maxf(fuse_left, 0.0))
	var total := (run.vars.get("plant_points", []) as Array).size()
	var line := text
	if total > 1:
		line = "%s (%d / %d)" % [text, total - remaining(run).size(), total]
	if float(run.vars.get("plant_hold", 0.0)) > 0.0:
		line += " · tiens bon..."
	if time_limit > 0.0:
		var left := time_limit - (run.elapsed - float(run.vars.get("plant_start", 0.0)))
		line += " %s" % StepGoTo.clock_text(maxf(left, 0.0))
	return line


func target(run: MissionRun) -> Vector3:
	if float(run.vars.get("plant_fuse", -1.0)) >= 0.0:
		return Vector3.INF
	var her := run.actor_position()
	var best := Vector3.INF
	for i: int in remaining(run):
		var at := _point(run, i)
		if best == Vector3.INF or at.distance_to(her) < best.distance_to(her):
			best = at
	return best


func target_radius(_run: MissionRun) -> float:
	return 0.0 if vehicle_model else reach
