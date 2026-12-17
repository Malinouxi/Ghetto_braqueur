class_name StepInterior
extends MissionStep
## Un coup dans un intérieur visitable (jalon « Intérieurs ») : entrer dans le
## bâtiment `building` (par n'importe quelle porte), aller au point `spot` de
## son plan, y rester à pied `work_time` secondes (percer, copier, emporter :
## on peut s'interrompre, ça reprend où ça en était), puis ressortir. Fini
## quand elle est dehors avec l'objet.
##
## À la prise : `loot` dans le butin (run.vars["butin"]), les gardes de
## l'intérieur se fâchent et l'alarme donne `alarm_stars` étoiles (0 : rien).

## Distance au point pour travailler (m, à plat), et écart de hauteur toléré.
const REACH := 1.4
const FLOOR_GAP := 1.2

@export var building: StringName
@export var spot := ""
@export var work_time := 6.0
@export var loot := 0
@export var alarm_stars := 0
@export var enter_text := "Entre dans le bâtiment"
@export var work_text := "Fais ce que tu as à faire"
@export var out_text := "Ressors avec la marchandise"
@export var done_toast := ""


func _key(run: MissionRun) -> String:
	return "interieur_%s" % run.step


func interior(run: MissionRun) -> Interior:
	var world := run.world()
	if world == null or world.interiors == null:
		return null
	return world.interiors.find(building)


func progress(run: MissionRun) -> float:
	return float(run.vars.get(_key(run) + "_avance", 0.0))


func taken(run: MissionRun) -> bool:
	return progress(run) >= 1.0


## Elle est dans le bon intérieur.
func inside(run: MissionRun) -> bool:
	var it := interior(run)
	return it != null and Interiors.inside and Interiors.here == it


func begin(run: MissionRun) -> void:
	if not run.vars.has("butin"):
		run.vars["butin"] = 0


func objective(run: MissionRun) -> String:
	if taken(run):
		return out_text
	if not inside(run):
		return enter_text
	var pct := roundi(progress(run) * 100.0)
	return "%s (%d %%)" % [work_text, pct] if pct > 0 else work_text


func target(run: MissionRun) -> Vector3:
	var it := interior(run)
	if it == null:
		return Vector3.INF
	if not inside(run):
		return Vector3.INF if taken(run) else it.door
	if taken(run):
		var exit: int = clampi(Interiors.door_index, 0, it.doors.size() - 1)
		return it.doors[exit]["inside"]
	return it.to_world(it.plan.spots.get(spot, it.plan.entry))


func target_radius(_run: MissionRun) -> float:
	return 1.0


func tick(run: MissionRun, delta: float) -> Result:
	var it := interior(run)
	if it == null or not it.plan.spots.has(spot):
		run.fail_reason = "Le bâtiment a disparu. Il faudra demander au cadastre."
		return Result.FAILED
	if taken(run):
		return Result.RUNNING if inside(run) else Result.DONE
	var p := run.player()
	if not inside(run) or p == null or p.vehicle != null:
		return Result.RUNNING
	var at := it.to_world(it.plan.spots[spot])
	var d := at - p.global_position
	if Vector2(d.x, d.z).length() > REACH or absf(d.y) > FLOOR_GAP:
		return Result.RUNNING
	var now := minf(progress(run) + delta / maxf(work_time, 0.01), 1.0)
	run.vars[_key(run) + "_avance"] = now
	if now >= 1.0:
		_take(run, it, p.global_position)
	return Result.RUNNING


func _take(run: MissionRun, it: Interior, at: Vector3) -> void:
	run.vars["butin"] = int(run.vars.get("butin", 0)) + loot
	if not done_toast.is_empty():
		EventBus.toast_requested.emit(done_toast)
	if alarm_stars <= 0:
		return
	if it.guards:
		it.guards.provoke()
	for i in alarm_stars - GameState.wanted.stars:
		GameState.wanted.add_star(Interiors.surface(at))
