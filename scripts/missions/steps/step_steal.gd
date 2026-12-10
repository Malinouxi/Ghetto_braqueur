class_name StepSteal
extends MissionStep
## Voler une voiture précise : elle est garée sur une place de parking à
## environ `distance` m du lieu `place`, peinte en `paint`. Fini quand
## l'héroïne est au volant. Le véhicule est retenu sous le nom `tag`.
## Un bateau (`model.is_boat()`) attend à flot dans l'eau la plus proche du lieu.

@export var model: VehicleData
@export var place := ""
@export var distance := 30.0
@export var paint := Color(0, 0, 0, 0)
@export var tag: StringName = &"voiture"
## Étoiles en la prenant (une alarme, des témoins...) ; 0 : discret.
@export var wanted_stars := 0
## Requins qui la gardent (ils tirent quand elle approche) ; 0 : personne.
@export var guards := 0


func begin(run: MissionRun) -> void:
	if run.vehicles.has(tag) and is_instance_valid(run.vehicles[tag]):
		return
	var v: Vehicle
	if model.is_boat():
		v = run.spawn_afloat(tag, model, run.resolve(place), paint)
	else:
		v = run.spawn_parked(tag, model, run.resolve(place), distance, paint)
	if guards > 0:
		run.spawn_crew(&"gardes_%s" % tag, v.global_position, guards, false, 3.5)


func target(run: MissionRun) -> Vector3:
	var v := run.vehicle(tag)
	return v.global_position if v else Vector3.INF


func tick(run: MissionRun, _delta: float) -> Result:
	var v := run.vehicle(tag)
	if v == null:
		run.fail_reason = "La voiture a disparu."
		return Result.FAILED
	return Result.DONE if run.in_vehicle(tag) else Result.RUNNING


func finish(run: MissionRun) -> void:
	for i in wanted_stars:
		GameState.wanted.add_star(run.actor_position())
