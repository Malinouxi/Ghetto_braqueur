class_name ArrestIncident
extends Incident
## Contrôle de police qui tourne à la bagarre : une voiture de patrouille garée
## de travers, gyrophares allumés ; un suspect mains contre le mur, un agent
## derrière lui, l'autre à la radio. Le suspect finit par détaler, l'agent
## le rattrape, petite mêlée, puis tout le monde monte en voiture. Un coup de
## feu à côté, et chacun court de son côté.

enum Phase { CONTROL, BREAK, SCUFFLE, ESCORT, GONE }

const CONTROL_TIME := Vector2(10.0, 16.0)
const SCUFFLE_TIME := 2.6
const RUN_AWAY := 9.0
## Ce que crie le suspect en détalant (si l'héroïne est tout près).
const LINES: Array[String] = [
	"« C'est pas mon kilo, m'sieur l'agent, c'est celui de mon cousin ! »",
	"« Je cours pas, je fais mon jogging ! »",
	"« Vous me confondez avec mon frère jumeau, Julio ! »",
	"« J'ai des droits ! J'ai vu ça dans Miami Vice ! »",
]

## Où l'on se tient : contre le mur, face à la rue (`facing` : -Z vers la rue).
var facing := 0.0
var car: Vehicle
var suspect: CharacterVisual
var suspect_look: CharacterLook
var cops: Array[CharacterVisual] = []
var cop_looks: Array[CharacterLook] = []
var phase := Phase.CONTROL
var heroine: Node3D
var _timer := 0.0
var _run_dir := Vector3.ZERO


func label() -> String:
	return "contrôle de police"


func _ready() -> void:
	name = "Controle"
	rng.randomize()
	var out := Vector3(-sin(facing), 0.0, -cos(facing))
	var along := Vector3(-out.z, 0.0, out.x)
	var p := global_position
	suspect_look = CharacterLook.random(&"ghetto", rng)
	suspect = new_visual(suspect_look, p, facing + PI)
	suspect.set_pose(CharacterVisual.Pose.HANDS_UP, true)
	for k in 2:
		var look := CharacterLook.random(&"policier", rng)
		cop_looks.append(look)
		var at := p + out * (1.1 if k == 0 else 2.3) + along * (0.3 if k == 0 else 1.4)
		var v := new_visual(look, at)
		Incident.face(v, p - at)
		v.set_pose(CharacterVisual.Pose.AIM_ONE if k == 0 else CharacterVisual.Pose.PHONE, true)
		cops.append(v)
	_timer = rng.randf_range(CONTROL_TIME.x, CONTROL_TIME.y)
	_run_dir = along * (1.0 if rng.randf() < 0.5 else -1.0)
	_park_car(out, along)


## La voiture de patrouille, garée de travers au bord de la route.
func _park_car(out: Vector3, along: Vector3) -> void:
	var p := global_position
	var clear := map.road_clearance_at(p.x, p.z).x
	var at := p + out * (clear + 1.4) - along * 3.0
	var t := along
	var yaw := atan2(-t.x, -t.z) - 0.35
	var data := load("res://data/vehicles/patrulla.tres") as VehicleData
	car = VehicleCatalog.instantiate(data)
	car.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, map.height_at(at.x, at.z) + 0.3, at.z))
	get_parent().add_child(car)
	car.set_meta(&"service", &"controle")
	car.set_beacons(true)


func tick(delta: float) -> void:
	super(delta)
	if phase == Phase.CONTROL:
		for v in _actors():
			v.animate(delta, 0.0)
	elif phase == Phase.SCUFFLE:
		suspect.animate(delta, 0.0)
		cops[0].animate(delta, 0.0)
	match phase:
		Phase.CONTROL:
			_timer -= delta
			if _timer <= 0.0:
				suspect.set_pose(CharacterVisual.Pose.NONE)
				cops[0].set_pose(CharacterVisual.Pose.NONE)
				phase = Phase.BREAK
				if heroine and heroine.global_position.distance_to(global_position) < 35.0:
					EventBus.toast_requested.emit(LINES[rng.randi() % LINES.size()])
				_timer = RUN_AWAY / Incident.RUN
		Phase.BREAK:
			_timer -= delta
			if _timer > 0.0:
				walk(suspect, suspect.global_position + _run_dir * 2.0, Incident.RUN, delta)
			else:
				suspect.animate(delta, 0.0)
			var caught := walk(cops[0], suspect.global_position - _run_dir * 0.7, Incident.RUN * 1.15, delta)
			cops[1].animate(delta, 0.0)
			if caught or suspect.global_position.distance_to(cops[0].global_position) < 0.9:
				suspect.set_pose(CharacterVisual.Pose.COWER)
				Incident.face(cops[0], suspect.global_position - cops[0].global_position)
				cops[0].set_pose(CharacterVisual.Pose.PUNCH)
				phase = Phase.SCUFFLE
				_timer = SCUFFLE_TIME
		Phase.SCUFFLE:
			_timer -= delta
			walk(cops[1], suspect.global_position - _run_dir * 1.6, Incident.WALK * 1.5, delta)
			if _timer <= 0.0:
				suspect.set_pose(CharacterVisual.Pose.HANDS_UP)
				cops[0].set_pose(CharacterVisual.Pose.NONE)
				phase = Phase.ESCORT
		Phase.ESCORT:
			if car == null or not is_instance_valid(car) or car.is_player_driven():
				finished = true
				phase = Phase.GONE
				return
			var xf := car.global_transform
			var back_door := xf * Vector3(-car.data.body_size.x * 0.5 - 0.6, 0.0, 0.7)
			var all_in := true
			if suspect and is_instance_valid(suspect):
				if walk(suspect, back_door, Incident.WALK, delta):
					suspect.queue_free()
					suspect = null
				else:
					all_in = false
			for k in cops.size():
				var v := cops[k]
				if v == null or not is_instance_valid(v):
					continue
				var front_door := xf * Vector3((-1.0 if k == 0 else 1.0) * (car.data.body_size.x * 0.5 + 0.6), 0.0, -0.5)
				var target := back_door + (v.global_position - back_door).normalized() * 0.9 if suspect else front_door
				if walk(v, target, Incident.WALK, delta) and suspect == null:
					v.queue_free()
					cops[k] = null
				else:
					all_in = false
			if all_in:
				phase = Phase.GONE
				finished = true


func _actors() -> Array[CharacterVisual]:
	var list: Array[CharacterVisual] = []
	if suspect and is_instance_valid(suspect):
		list.append(suspect)
	for v in cops:
		if v and is_instance_valid(v):
			list.append(v)
	return list


## Coup de feu, agression tout près : chacun pour soi.
func disturb(danger: Vector3) -> void:
	if phase == Phase.GONE:
		return
	if suspect and is_instance_valid(suspect):
		_flee(suspect, suspect_look, danger)
		suspect = null
	for k in cops.size():
		if cops[k] and is_instance_valid(cops[k]):
			_flee(cops[k], cop_looks[k], danger)
			cops[k] = null
	phase = Phase.GONE
	finished = true


## Au retrait : la voiture part avec la scène (sauf si l'héroïne l'a prise).
func _exit_tree() -> void:
	if car and is_instance_valid(car) and not car.is_player_driven() and car.driver == null:
		car.queue_free()
