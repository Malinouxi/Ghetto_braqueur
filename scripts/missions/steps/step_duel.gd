class_name StepDuel
extends MissionStep
## Duel de voitures sur la route (Acte 4, 1/6 : Enzo Fortuna, sur la
## Corniche). Une voiture prêtée (`loan`) et celle du rival (SuitorCar)
## attendent sur la ligne ; quand elle est au volant (de n'importe quoi qui
## roule), arrêtée sur la ligne, compte à rebours et départ. Portes le long
## des rues (`StreetRace.build_course`). Raté : trop lente, le rival arrive
## avant elle ou perd sa voiture.

enum Phase { GRID, COUNTDOWN, RACING }

const COUNTDOWN := 3.0
const START_RADIUS := 16.0
const LANE := 2.1
const LEAD := 8.0

@export var start := Vector2.ZERO
@export var via := PackedVector2Array()
@export var arrival := Vector2.ZERO
@export var rival: StringName = &"enzo"
@export var rival_model: VehicleData
@export var loan_model: VehicleData
@export var level := 1
@export var time_limit := 180.0
@export var late_text := "Trop tard !"
@export var beaten_text := "Il a gagné !"
@export var broken_text := "Sa voiture est cassée."
## Répliques au départ, à mi-course, et quand il « tombe en panne ».
@export var go_lines := PackedStringArray()
@export var half_lines := PackedStringArray()
@export var crawl_lines := PackedStringArray()


func _key(run: MissionRun, what: String) -> String:
	return "duel_%s_%s" % [what, run.step]


func phase(run: MissionRun) -> Phase:
	return int(run.vars.get(_key(run, "phase"), Phase.GRID)) as Phase


func course(run: MissionRun) -> Array[Vector3]:
	return run.vars.get(_key(run, "parcours"), [] as Array[Vector3])


func gate(run: MissionRun) -> int:
	return int(run.vars.get(_key(run, "porte"), 1))


func rival_car(run: MissionRun) -> SuitorCar:
	var c: Variant = run.vars.get(_key(run, "rival"))
	return c as SuitorCar if c != null and is_instance_valid(c) else null


func build_course(map: IslandMap) -> Array[Vector3]:
	return StreetRace.build_course(map, {"start": start, "via": Array(via), "finish": arrival})


static func length_of(points: Array[Vector3]) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += RacerCar._flat(points[i], points[i - 1])
	return total


## Place sur la grille : elle à droite sur la ligne, lui à gauche, une longueur
## devant (les rivaux suivent l'axe de la route : à sa hauteur, il restait
## coincé contre sa portière).
static func slot(points: Array[Vector3], map: IslandMap, side: float, lead := 0.0) -> Transform3D:
	var ahead := points[1] - points[0]
	ahead.y = 0.0
	ahead = ahead.normalized()
	var at := points[0] + Vector3(-ahead.z, 0.0, ahead.x) * LANE * side + ahead * lead
	at.y = map.ground_at(at.x, at.z) + 0.4
	return Transform3D(Basis.looking_at(ahead, Vector3.UP), at)


func begin(run: MissionRun) -> void:
	run.vars[_key(run, "phase")] = Phase.GRID
	run.vars[_key(run, "porte")] = 1
	run.vars.erase(_key(run, "mi_course"))
	run.vars.erase(_key(run, "panne"))
	var world := run.world()
	if world == null or world.map == null:
		return
	var points := build_course(world.map)
	run.vars[_key(run, "parcours")] = points
	if points.size() < 2:
		return
	if loan_model and run.vehicle(&"voiture") == null:
		run.spawn_vehicle(&"voiture", loan_model, Color(0, 0, 0, 0), slot(points, world.map, 1.0))
	if world.traffic == null or rival_car(run):
		return
	if Casino.current:
		Casino.current.take_car()
	run.vars[_key(run, "parti")] = GiverAway.send(run, rival)
	var car := SuitorCar.new()
	var v := world.traffic.add_free_car(car, rival_model, MissionCatalog.look(rival), slot(points, world.map, -1.0, LEAD))
	v.set_meta(&"mission", run.data.id)
	car.total = length_of(points)
	car.wait_at_start()
	run.vars[_key(run, "rival")] = car
	var handle := StepMark.Handle.new()
	handle.car = car
	run.missions.add_child(handle)
	run.add_prop(handle)


## Elle conduit quelque chose qui roule.
static func can_race(p: Player) -> bool:
	return p != null and p.vehicle != null and not p.vehicle is Boat and not p.vehicle is Aircraft


func target(run: MissionRun) -> Vector3:
	var points := course(run)
	if points.size() < 2:
		return Vector3.INF
	if phase(run) == Phase.RACING:
		return points[mini(gate(run), points.size() - 1)]
	var loaned := run.vehicle(&"voiture")
	if loaned and not can_race(run.player()):
		return loaned.global_position + Vector3.UP * 2.0
	return points[0]


func target_radius(run: MissionRun) -> float:
	if phase(run) == Phase.RACING:
		return StreetRace.GATE_RADIUS
	return 0.0 if not can_race(run.player()) and run.vehicle(&"voiture") else 6.0


func time_left(run: MissionRun) -> float:
	return time_limit - (run.elapsed - float(run.vars.get(_key(run, "depart"), run.elapsed)))


func objective(run: MissionRun) -> String:
	match phase(run):
		Phase.COUNTDOWN:
			return "Départ dans %d..." % ceili(float(run.vars.get(_key(run, "rebours"), 0.0)))
		Phase.RACING:
			if not can_race(run.player()):
				return "Remonte en voiture !"
			return "Porte %d/%d  %s" % [gate(run), course(run).size() - 1, StepGoTo.clock_text(ceilf(maxf(time_left(run), 0.0)))]
	if not can_race(run.player()):
		return text
	return "Arrête-toi sur la ligne, à côté de lui"


func her_progress(run: MissionRun) -> float:
	return RacerCar.progress_at(course(run), gate(run), run.actor_position())


func tick(run: MissionRun, delta: float) -> Result:
	var points := course(run)
	var car := rival_car(run)
	if points.size() < 2 or car == null:
		run.fail_reason = broken_text
		return Result.FAILED
	if car.mode == TrafficCar.Mode.GONE or not is_instance_valid(car.vehicle) or car.vehicle.is_wrecked():
		run.fail_reason = broken_text
		return Result.FAILED
	var her := run.actor_position()
	var driving := can_race(run.player())
	match phase(run):
		Phase.GRID, Phase.COUNTDOWN:
			var ready := driving and RacerCar._flat(her, points[0]) < START_RADIUS and run.player().vehicle.get_speed_kmh() < 12.0
			if not ready:
				run.vars[_key(run, "phase")] = Phase.GRID
				return Result.RUNNING
			if phase(run) == Phase.GRID:
				run.vars[_key(run, "phase")] = Phase.COUNTDOWN
				run.vars[_key(run, "rebours")] = COUNTDOWN
			var left := float(run.vars[_key(run, "rebours")]) - delta
			run.vars[_key(run, "rebours")] = left
			if left <= 0.0:
				_launch(run, car, points)
		Phase.RACING:
			return _race(run, car, points, her, driving)
	return Result.RUNNING


func _launch(run: MissionRun, car: SuitorCar, points: Array[Vector3]) -> void:
	run.vars[_key(run, "phase")] = Phase.RACING
	run.vars[_key(run, "depart")] = run.elapsed
	car.launch(points, level)
	car.honk()
	run.missions.say(go_lines)


func _race(run: MissionRun, car: SuitorCar, points: Array[Vector3], her: Vector3, driving: bool) -> Result:
	var mine := her_progress(run)
	car.heroine_progress = mine
	if maxf(mine, car.progress() if not is_inf(car.progress()) else 0.0) > car.total * 0.3 and not run.vars.has(_key(run, "mi_course")):
		run.vars[_key(run, "mi_course")] = true
		run.missions.say(half_lines)
	if car.is_crawling() and not run.vars.has(_key(run, "panne")):
		run.vars[_key(run, "panne")] = true
		run.missions.say(crawl_lines)
	var g := gate(run)
	if driving and RacerCar._flat(her, points[g]) < StreetRace.GATE_RADIUS and absf(her.y - points[g].y) < 8.0:
		g += 1
		run.vars[_key(run, "porte")] = g
		if g >= points.size():
			return Result.DONE
	if not car.racing:
		run.fail_reason = beaten_text
		return Result.FAILED
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	return Result.RUNNING


## Fini : il se gare là où il est, et retourne devant le casino.
func finish(run: MissionRun) -> void:
	var car := rival_car(run)
	if car:
		car.racing = false
		car.vehicle.remove_meta(&"mission")
		car.leave(car.vehicle.global_position - car.vehicle.global_basis.z * 400.0)
	var away: Variant = run.vars.get(_key(run, "parti"))
	if away != null and is_instance_valid(away):
		(away as Node).queue_free()
