class_name Incident
extends Node3D
## Une urgence (jalon « Vie », étape 4) : quelque chose qui arrive dans la
## rue, hors de la vue de l'héroïne, et que la ville vient régler : un feu
## (`FireIncident`), quelqu'un à terre (`MedicalIncident`), un contrôle de
## police qui tourne à la bagarre (`ArrestIncident`). Le nœud est posé à
## l'endroit (`global_position`) ; ses personnages sont des `CharacterVisual`
## en coordonnées du monde (enfants directs). `Emergencies` le fait vivre
## (`tick`), lui envoie son véhicule (`responder_file`) et le retire quand
## c'est fini et loin d'elle.

const WALK := 1.7
const RUN := 4.6

var map: IslandMap
var traffic: Traffic
var pedestrians: Pedestrians
## Le véhicule d'intervention, une fois parti (null avant ou s'il est perdu).
var responder: ResponderCar
var _responder_id := 0
## L'équipe à pied : [{visual, look, door}].
var crew: Array = []
var age := 0.0
## Fini : plus rien ne se passe, on peut le retirer hors de sa vue.
var finished := false
var rng := RandomNumberGenerator.new()


## Fichier du véhicule à envoyer (`VehicleCatalog.service`), ou "".
func responder_file() -> String:
	return ""


## Tenue de l'équipe (`CharacterLook.random`).
func crew_style() -> StringName:
	return &"moyen"


## Où le véhicule se gare : au bord de la route la plus proche.
func parking_spot() -> Vector3:
	return global_position


## Le nom affiché dans le menu Debug et les journaux.
func label() -> String:
	return "urgence"


func tick(_delta: float) -> void:
	age += _delta


func has_responder() -> bool:
	return responder != null and is_instance_id_valid(_responder_id) and responder.mode != TrafficCar.Mode.GONE


func attach_responder(car: ResponderCar) -> void:
	responder = car
	_responder_id = car.get_instance_id()
	car.on_stolen = _on_stolen


## L'équipe descend du véhicule (deux personnes, une de chaque côté).
func unload_crew(count := 2) -> void:
	var data := responder.vehicle.data
	for k in count:
		var side := -1.0 if k == 0 else 1.0
		var door := Vector3(side * (data.body_size.x * 0.5 + 0.7), 0.0, data.cabin_offset_z)
		var look := CharacterLook.random(crew_style(), rng)
		var v := new_visual(look, responder.vehicle.global_transform * door)
		crew.append({"visual": v, "look": look, "door": door})
	responder.crew_out = true


## Un personnage de la scène, posé au sol en `at`.
func new_visual(look: CharacterLook, at: Vector3, yaw := 0.0) -> CharacterVisual:
	var v := CharacterVisual.new()
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.visibility_range_end = 90.0
	add_child(v)
	v.setup(look)
	v.top_level = true
	v.global_position = Vector3(at.x, map.walk_height_at(at.x, at.z), at.z)
	v.global_rotation = Vector3(0.0, yaw, 0.0)
	return v


## L'équipe remonte : chacun marche jusqu'à sa portière ; vrai quand tous
## sont à bord.
func board_crew(delta: float) -> bool:
	if not has_responder():
		return true
	var xf := responder.vehicle.global_transform
	var all_in := true
	for w: Dictionary in crew:
		var obj: Variant = w["visual"]
		if obj == null or not is_instance_valid(obj):
			continue
		var v := obj as CharacterVisual
		if walk(v, xf * (w["door"] as Vector3), WALK, delta):
			v.queue_free()
			w["visual"] = null
		else:
			all_in = false
	if all_in:
		crew.clear()
		responder.crew_out = false
	return all_in


## Un pas vers `target` ; vrai une fois arrivé.
func walk(v: CharacterVisual, target: Vector3, speed: float, delta: float) -> bool:
	var to := target - v.global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.35:
		v.animate(delta, 0.0)
		return true
	var p := v.global_position + to / d * minf(speed * delta, d)
	p.y = map.walk_height_at(p.x, p.z)
	v.global_position = p
	face(v, to)
	v.animate(delta, speed)
	return false


static func face(v: Node3D, dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		v.global_rotation = Vector3(0.0, atan2(-dir.x, -dir.z), 0.0)


## Tout le monde à pied s'enfuit (vol du véhicule, coups de feu) : ils
## deviennent des passants qui courent.
func scatter(danger: Vector3) -> void:
	for w: Dictionary in crew:
		_flee(w.get("visual"), w["look"], danger)
	crew.clear()
	finished = true


func _flee(v: Variant, look: CharacterLook, danger: Vector3) -> void:
	if v == null or not is_instance_valid(v):
		return
	var visual := v as CharacterVisual
	if pedestrians and visual.visible:
		pedestrians.spawn_fleeing(look, visual.global_position, visual.global_rotation.y, danger, false)
	visual.queue_free()


## Un coup de feu ou une agression à côté (`Emergencies._on_stimulus`) :
## rien par défaut.
func disturb(_danger: Vector3) -> void:
	pass


func _on_stolen(danger: Vector3) -> void:
	scatter(danger)


## Le véhicule repart d'où il vient (assez loin pour disparaître).
func send_back(siren := false) -> void:
	if has_responder():
		var away := responder.vehicle.global_position + (responder.vehicle.global_position - global_position).normalized() * 220.0
		responder.leave(away, siren)
		responder.crew_out = false


## Flammes (dégradé jaune, orange, suie) : `CPUParticles3D` du moteur en feu.
## À allumer (`emitting`) une fois dans la scène.
static func flames(amount := 24) -> CPUParticles3D:
	var f := VehicleModel.build_wheel_particles()
	f.name = "Flammes"
	f.amount = amount
	ParticleBuffer.blank(f)
	f.lifetime = 0.75
	f.gravity = Vector3(0, 4.5, 0)
	f.spread = 22.0
	f.initial_velocity_min = 0.6
	f.initial_velocity_max = 1.6
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.3
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1.0, 0.92, 0.45), Color(1.0, 0.45, 0.05), Color(0.18, 0.07, 0.03, 0.0)])
	f.color_ramp = ramp
	return f


## Fumée (noire au feu, blanche quand on l'éteint : `steam`).
static func smoke(steam := false) -> CPUParticles3D:
	var f := VehicleModel.build_wheel_particles()
	f.name = "Fumee"
	f.amount = 14
	ParticleBuffer.blank(f)
	f.lifetime = 2.6
	f.gravity = Vector3(0.4, 1.6, 0)
	f.spread = 12.0
	f.initial_velocity_min = 0.8
	f.initial_velocity_max = 1.6
	f.scale_amount_min = 1.0
	f.scale_amount_max = 2.2
	var c := Color(0.9, 0.9, 0.92) if steam else Color(0.12, 0.11, 0.11)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(c, 0.7), Color(c, 0.0)])
	f.color_ramp = ramp
	return f
