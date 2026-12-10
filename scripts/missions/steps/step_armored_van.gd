class_name StepArmoredVan
extends MissionStep
## Le fourgon blindé (J8) : il part de `place` (+ `offset`) dans la
## circulation ; on l'arrête comme on peut (ArmoredVan), l'alarme part
## (`alarm_stars`), les convoyeurs sortent ; on perce les portes arrière
## (`drill_time` s collée derrière) et les sacs de billets marqués vont dans
## le butin (`loot`, run.vars["butin"]). Raté s'il la sème (`ESCAPE` m, une
## fois qu'elle l'a approché).

const ESCAPE := 450.0
## Elle l'a eu à moins de ça une fois : à partir de là, il peut la semer.
const SEEN := 200.0

@export var place := ""
@export var offset := Vector3.ZERO
@export var model: VehicleData
@export var drill_time := 10.0
@export var guards := 3
@export var loot := 8000
@export var alarm_stars := 2
@export var stop_text := "Arrête le fourgon blindé : bloque-le, braque le chauffeur ou défonce-le."
@export var drill_text := "Perce les portes arrière : reste collée derrière le fourgon"
@export var alarm_toast := "Le convoyeur a appuyé sur le bouton de la radio. La police arrive !"


func _key(run: MissionRun) -> String:
	return "fourgon_%s" % run.step


func van(run: MissionRun) -> ArmoredVan:
	var v: Variant = run.vars.get(_key(run))
	return v as ArmoredVan if v != null and is_instance_valid(v) else null


func begin(run: MissionRun) -> void:
	if van(run):
		return
	var node := ArmoredVan.spawn(run.world(), run.resolve(place) + offset, model, run.data.id)
	if node == null:
		push_warning("Fourgon blindé : pas de route près de « %s »" % place)
		return
	node.drill_time = drill_time
	node.guard_count = guards
	run.missions.add_child(node)
	run.add_prop(node)
	run.vars[_key(run)] = node
	run.vars["alarme"] = false
	if not run.vars.has("butin"):
		run.vars["butin"] = 0


func objective(run: MissionRun) -> String:
	var v := van(run)
	if v == null or v.phase == ArmoredVan.Phase.DRIVING:
		return stop_text
	return "%s (%d %%)" % [drill_text, roundi(v.drill * 100.0)]


func target(run: MissionRun) -> Vector3:
	var v := van(run)
	if v == null or not v.is_valid():
		return Vector3.INF
	if v.phase == ArmoredVan.Phase.DRIVING:
		return v.van.global_position + Vector3.UP * 3.2
	return v.rear_point()


func target_radius(run: MissionRun) -> float:
	var v := van(run)
	return 1.2 if v and v.phase != ArmoredVan.Phase.DRIVING else 0.0


func tick(run: MissionRun, delta: float) -> Result:
	var v := van(run)
	if v == null or not v.is_valid():
		run.fail_reason = "Le fourgon blindé a disparu."
		return Result.FAILED
	var p := run.player()
	var at := run.actor_position()
	var dist := v.van.global_position.distance_to(at)
	if dist < SEEN:
		run.vars[_key(run) + "_vu"] = true
	if v.phase == ArmoredVan.Phase.DRIVING and dist > ESCAPE and bool(run.vars.get(_key(run) + "_vu", false)):
		run.fail_reason = "Le fourgon blindé t'a semée. Les billets dorment à la banque."
		return Result.FAILED
	v.step(delta, at, p != null and p.vehicle == null)
	if v.phase != ArmoredVan.Phase.DRIVING:
		_alarm(run, v)
	if v.phase == ArmoredVan.Phase.OPEN:
		return Result.DONE
	return Result.RUNNING


func _alarm(run: MissionRun, v: ArmoredVan) -> void:
	if bool(run.vars.get("alarme", false)):
		return
	run.vars["alarme"] = true
	for i in alarm_stars - GameState.wanted.stars:
		GameState.wanted.add_star(v.van.global_position)
	EventBus.toast_requested.emit(alarm_toast)


func finish(run: MissionRun) -> void:
	run.vars["butin"] = int(run.vars.get("butin", 0)) + loot
	EventBus.toast_requested.emit("Les portes cèdent : %d $ en sacs marqués Fortaleza !" % loot)
