class_name StepGoTo
extends MissionStep
## Aller quelque part : un lieu nommé, un donneur (« giver:fredo »), ou un
## décalage depuis le lieu. Avec `vehicle` : il faut y arriver au volant du
## véhicule de mission de ce nom, et il y est laissé (`leave_vehicle`).
## `no_wanted` : on ne valide pas avec des étoiles (« Sème les flics ! »).
## `min_health` : trop abîmé en route, c'est raté. `time_limit` : chrono (s).
## `shared_clock` : un seul chrono pour une suite d'étapes (le rallye).

@export var place := ""
## Un point précis (jobs) à la place du lieu nommé ; INF : on prend `place`.
@export var point := Vector3.INF
@export var offset := Vector3.ZERO
@export var radius := 4.0
@export var vehicle: StringName
@export var leave_vehicle := false
@export var no_wanted := false
@export var wanted_text := "Sème les flics avant d'y aller !"
## Le véhicule doit arriver en meilleur état que ça (0 : peu importe).
@export var min_health := 0.0
## Vitesse en dessous de laquelle on est « arrêtée » (km/h).
const STOP_KMH := 8.0

## Temps pour y arriver (s, 0 : pas de chrono) ; compté depuis le début de l'étape.
@export var time_limit := 0.0
@export var late_text := "Trop tard !"
## Chrono commun (rallye) : il part à la première étape qui l'a et compte
## pour toutes les suivantes ; `time_limit` est alors la limite de toute la
## course, et l'objectif montre le temps écoulé. À la fin de l'étape, le
## temps est noté dans les métadonnées de la mission (`clock`).
@export var shared_clock := false
## Course en mer ou dans les airs : le GPS y va à vol d'oiseau.
@export var direct := false
## Anneau dans le ciel : il faut passer à moins de `radius` de son centre (en
## 3D) ; pas de repère au sol (la course dessine ses anneaux).
@export var ring := false
## Il faut s'arrêter (presque) au point (déposer un client, un colis).
@export var stop := false
@export var stop_text := "Arrête-toi !"


func begin(run: MissionRun) -> void:
	run.vars["goto_%s" % run.step] = (point if point != Vector3.INF else run.resolve(place)) + offset
	run.vars["goto_start_%s" % run.step] = run.elapsed
	if shared_clock and _starts_clock(run):
		run.vars["clock_start"] = run.elapsed


## Première étape au chrono commun (on y repart aussi après « Réessayer »).
func _starts_clock(run: MissionRun) -> bool:
	for i in mini(run.step, run.data.steps.size()):
		var other := run.data.steps[i] as StepGoTo
		if other and other.shared_clock:
			return false
	return true


## Secondes depuis le départ du chrono de l'étape (ou du chrono commun).
func clock(run: MissionRun) -> float:
	var key := "clock_start" if shared_clock else "goto_start_%s" % run.step
	return run.elapsed - float(run.vars.get(key, run.elapsed))


## Secondes qui restent au chrono (INF : pas de chrono).
func time_left(run: MissionRun) -> float:
	if time_limit <= 0.0:
		return INF
	return time_limit - clock(run)


## « 1:05 » (ou « 1:05.3 » avec les dixièmes).
static func clock_text(seconds: float, tenths := false) -> String:
	var t := maxf(seconds, 0.0)
	if tenths:
		var d := floori(t * 10.0)
		return "%d:%02d.%d" % [d / 600, (d / 10) % 60, d % 10]
	var secs := floori(t)
	return "%d:%02d" % [secs / 60, secs % 60]


func target(run: MissionRun) -> Vector3:
	return run.vars.get("goto_%s" % run.step, Vector3.INF)


func target_radius(_run: MissionRun) -> float:
	return radius


func shows_marker(_run: MissionRun) -> bool:
	return not ring


func flies_there(_run: MissionRun) -> bool:
	return direct or ring


## Elle est au point (dans l'anneau, pour un anneau).
func reached(at: Vector3, goal: Vector3) -> bool:
	if ring:
		return at.distance_to(goal) <= radius
	return Vector2(at.x - goal.x, at.z - goal.z).length() <= radius and absf(at.y - goal.y) <= 6.0


func objective(run: MissionRun) -> String:
	if shared_clock:
		return "%s  %s" % [_objective(run), clock_text(clock(run))]
	var left := time_left(run)
	if left != INF:
		var secs := ceili(maxf(left, 0.0))
		return "%s  %d:%02d" % [_objective(run), secs / 60, secs % 60]
	return _objective(run)


func _objective(run: MissionRun) -> String:
	if stop and vehicle != &"" and run.in_vehicle(vehicle):
		var goal := target(run)
		var at := run.actor_position()
		if Vector2(at.x - goal.x, at.z - goal.z).length() < radius and run.vehicle(vehicle).get_speed_kmh() > STOP_KMH:
			return stop_text
	if no_wanted and GameState.wanted.stars > 0:
		return wanted_text
	if vehicle != &"" and not run.in_vehicle(vehicle):
		return "Remonte dans la %s !" % run.vehicle_name(vehicle)
	return text


func tick(run: MissionRun, _delta: float) -> Result:
	if vehicle != &"" and run.vehicle_lost(vehicle):
		return Result.FAILED
	if vehicle != &"" and min_health > 0.0 and run.vehicle(vehicle).health < min_health:
		run.fail_reason = "La %s est trop abîmée : le client n'en voudra pas." % run.vehicle_name(vehicle)
		return Result.FAILED
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	var at := run.actor_position()
	var goal := target(run)
	if not reached(at, goal):
		return Result.RUNNING
	if vehicle != &"" and not run.in_vehicle(vehicle):
		return Result.RUNNING
	if no_wanted and GameState.wanted.stars > 0:
		return Result.RUNNING
	if stop and vehicle != &"" and run.vehicle(vehicle).get_speed_kmh() > STOP_KMH:
		return Result.RUNNING
	return Result.DONE


func finish(run: MissionRun) -> void:
	if shared_clock:
		run.data.set_meta(&"clock", clock(run))
	if leave_vehicle and vehicle != &"":
		run.drop_vehicle(vehicle)
