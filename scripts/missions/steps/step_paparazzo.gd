class_name StepPaparazzo
extends StepMark
## Le paparazzi (Acte 4, 1/6) : comme StepMark (il file à moto, tombe, court à
## pied), mais c'est sa pellicule qu'on veut : le rattraper à pied suffit, il
## la donne. L'abattre marche aussi. Une roquette dans la moto : la pellicule
## brûle, c'est raté.

const CATCH := 2.2

## Le journal où il porte la photo (un lieu nommé).
@export var home := ""
@export var burnt_text := "La pellicule a brûlé avec la moto."
@export var caught_lines := PackedStringArray()


func _look(rng: RandomNumberGenerator) -> CharacterLook:
	var look := CharacterLook.random(&"moyen", rng)
	var S := CharacterLook.Slot
	look.top = &"veste"
	look.hat = &"casquette"
	look.glasses = true
	look.colors[S.TOP] = Color(0.72, 0.62, 0.42)
	look.colors[S.HAT] = Color(0.6, 0.1, 0.12)
	return look


func _home(map: IslandMap, from: Vector3) -> Vector3:
	var l := map.landmark(home) if map else {}
	return super(map, from) if l.is_empty() else l["position"]


func tick(run: MissionRun, delta: float) -> Result:
	if phase(run) == Phase.ON_FOOT:
		var ped := runner(run)
		var p := run.player()
		if ped and ped.alive and ped.visible and p and p.vehicle == null \
				and ped.global_position.distance_to(run.actor_position()) < CATCH:
			ped.marked = false
			run.vars[_key(run, "phase")] = Phase.DEAD
			run.missions.say(caught_lines)
			return Result.DONE
	var c := car(run)
	var burnt := c != null and c.mode != TrafficCar.Mode.GONE and is_instance_valid(c.vehicle) and c.vehicle.exploded
	var result := super(run, delta)
	if burnt and result == Result.DONE:
		run.fail_reason = burnt_text
		return Result.FAILED
	return result
