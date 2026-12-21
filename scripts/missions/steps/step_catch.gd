class_name StepCatch
extends MissionStep
## Rattraper le chat insolent (Cabines 4/6) : il attend à `distance` m du
## lieu `place` et fuit quand elle approche (AlleyCat). À pied, à moins de
## `reach` m : attrapé. L'écraser en voiture fait rater (le dentier avec).
## Chrono : `time_limit` depuis le début de l'étape.

@export var place := ""
@export var distance := 25.0
@export var reach := 1.3
@export var time_limit := 150.0
@export var late_text := "Général Moustache s'est enfui avec le dentier."
@export var run_over_text := "Tu as écrasé le chat. Et le dentier avec."
@export var caught_toast := "Attrapé ! Le dentier est un peu baveux."


func begin(run: MissionRun) -> void:
	var map := run.world().map if run.world() else null
	var at := start_spot(map, run.resolve(place), distance)
	var cat := AlleyCat.create(map, at)
	run.missions.add_child(cat)
	run.add_prop(cat)
	run.vars["chat"] = cat
	run.vars["chat_debut"] = run.elapsed


## Où il attend : sur un trottoir, hors des bâtiments, à environ
## `distance` m de `at` (le premier bon endroit en tournant autour).
static func start_spot(map: IslandMap, at: Vector3, distance: float) -> Vector3:
	if map == null:
		return at
	var grid := Collectibles.building_grid(map)
	for ring in 4:
		var d := distance + ring * 6.0
		for k in 16:
			var a := TAU * k / 16.0
			var p := at + Vector3(cos(a), 0.0, sin(a)) * d
			if map.is_land(p.x, p.z) and map.coast_distance_at(p.x, p.z) > 3.0 \
					and not Collectibles.in_building(map, p, 1.0, grid) \
					and map.road_clearance_at(p.x, p.z).x > 0.5 and map.road_clearance_at(p.x, p.z).x < AlleyCat.STREET - 0.4:
				p.y = map.height_at(p.x, p.z)
				return p
	return at


func cat(run: MissionRun) -> AlleyCat:
	var c: Variant = run.vars.get("chat")
	return c as AlleyCat if c != null and is_instance_valid(c) else null


func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - (run.elapsed - float(run.vars.get("chat_debut", run.elapsed)))


func tick(run: MissionRun, delta: float) -> Result:
	var c := cat(run)
	if c == null:
		run.fail_reason = late_text
		return Result.FAILED
	var p := run.player()
	var her := run.actor_position()
	var flat := Vector2(c.position.x - her.x, c.position.z - her.z).length()
	if p and p.vehicle:
		var v := p.vehicle
		var local := v.global_transform.affine_inverse() * c.global_position
		var half := v.data.body_size * 0.5
		if v.linear_velocity.length() > 2.0 and absf(local.x) < half.x + 0.2 and absf(local.z) < half.z + 0.2:
			run.fail_reason = run_over_text
			return Result.FAILED
	elif flat < reach and absf(c.position.y - her.y) < 1.5:
		c.queue_free()
		if not caught_toast.is_empty():
			EventBus.toast_requested.emit(caught_toast)
		return Result.DONE
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	c.advance(delta, her)
	return Result.RUNNING


func objective(run: MissionRun) -> String:
	var line := text
	var c := cat(run)
	if c and c.mode == AlleyCat.Mode.REST:
		line = "%s · il te nargue, vas-y !" % text
	var t := time_left(run)
	return line if t == INF else "%s  %s" % [line, StepGoTo.clock_text(ceilf(maxf(t, 0.0)))]


func target(run: MissionRun) -> Vector3:
	var c := cat(run)
	return c.global_position if c else Vector3.INF
