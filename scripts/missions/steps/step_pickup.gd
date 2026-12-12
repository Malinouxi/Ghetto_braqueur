class_name StepPickup
extends MissionStep
## Prendre un client (taxi) : il attend au bord du trottoir en `point` ; il
## monte quand le véhicule de mission `vehicle` s'arrête près de lui.

const RADIUS := 7.0
const STOP_KMH := 8.0

@export var point := Vector3.ZERO
@export var heading := 0.0
@export var vehicle: StringName = &"taxi"
@export var look_seed := 0
## Pose du client (`CharacterVisual.Pose`, 0 : debout) et tenue imposée
## (vide : au hasard). Ambulance : un blessé allongé.
@export var pose := 0
@export var style: StringName = &""
@export var board_text := "Arrête-toi : le client monte."


func begin(run: MissionRun) -> void:
	var key := "client_%s" % run.step
	var old: Variant = run.vars.get(key)
	if old != null and is_instance_valid(old):
		return
	var client := CharacterVisual.new()
	client.name = "Client"
	var rng := RandomNumberGenerator.new()
	rng.seed = look_seed
	var styles := ["moyen", "affaires", "plage", "ghetto"]
	var chosen := style if style != &"" else StringName(styles[rng.randi() % styles.size()])
	client.setup(CharacterLook.random(chosen, rng))
	if pose != 0:
		client.set_pose(pose as CharacterVisual.Pose, true)
	client.visibility_range_end = 160.0
	run.missions.add_child(client)
	client.global_position = point
	client.rotation.y = heading
	run.add_prop(client)
	run.vars[key] = client


func target(_run: MissionRun) -> Vector3:
	return point


func target_radius(_run: MissionRun) -> float:
	return 3.0


func objective(run: MissionRun) -> String:
	if not run.in_vehicle(vehicle):
		return "Remonte dans ton %s !" % run.vehicle_name(vehicle)
	var at := run.actor_position()
	if Vector2(at.x - point.x, at.z - point.z).length() < RADIUS:
		return board_text
	return text


func tick(run: MissionRun, delta: float) -> Result:
	var client: Variant = run.vars.get("client_%s" % run.step)
	if client != null and is_instance_valid(client):
		(client as CharacterVisual).animate(delta, 0.0)
	if run.vehicle_lost(vehicle):
		return Result.FAILED
	if not run.in_vehicle(vehicle):
		return Result.RUNNING
	var at := run.actor_position()
	if Vector2(at.x - point.x, at.z - point.z).length() > RADIUS or run.vehicle(vehicle).get_speed_kmh() > STOP_KMH:
		return Result.RUNNING
	return Result.DONE


## Il monte : il disparaît (il est dans le taxi).
func finish(run: MissionRun) -> void:
	var client: Variant = run.vars.get("client_%s" % run.step)
	if client != null and is_instance_valid(client):
		(client as Node).queue_free()
