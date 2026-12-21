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
## Une jauge de la marchandise dans l'objectif (« Porcelaine ») : 100 % au
## départ, 0 % à `min_health` ; et la raison de l'échec quand elle casse.
@export var health_label := ""
@export var health_text := ""
## La marchandise se gâte aussi avec le temps (Cabines 6/6 : le plat
## refroidit) : la jauge perd tout en `cool_time` s depuis le début de
## l'étape (0 : seulement les chocs). Vide, c'est raté (`health_text`).
@export var cool_time := 0.0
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
## Hors-bords des Barracudas lancés à ses trousses au départ (acte 2), à
## CHASER_DISTANCE m derrière elle ; partis à l'arrivée.
@export var chasers := 0
## Étoiles à l'arrivée (un piège : acte 2), et la réplique qui va avec.
@export var arrival_stars := 0
## Écart de hauteur toléré à l'arrivée (m) : petit pour le pont d'un navire,
## qu'on ne valide pas depuis le quai en contrebas.
@export var height_tolerance := 6.0
@export var arrival_toast := ""
## Renverser quelqu'un en route fait rater (Cabines 5/6, « Le parcours » :
## pas un golfeur) ; vide : peu importe. Compté depuis la première étape qui
## l'a (Stats.RUN_OVER).
@export var no_hit_text := ""
const CHASER_DISTANCE := 140.0


func begin(run: MissionRun) -> void:
	run.vars["goto_%s" % run.step] = (point if point != Vector3.INF else run.resolve(place)) + offset
	run.vars["goto_start_%s" % run.step] = run.elapsed
	var v := run.vehicle(vehicle) if vehicle != &"" else null
	if v:
		run.vars["goto_health_%s" % run.step] = v.health
	if chasers > 0 and chasers_left(run).is_empty():
		_spawn_chasers(run)
	if shared_clock and _starts_clock(run):
		run.vars["clock_start"] = run.elapsed
	if not no_hit_text.is_empty() and (_starts_no_hit(run) or not run.vars.has("renverses_depart")):
		run.vars["renverses_depart"] = Stats.count(Stats.RUN_OVER)


## Première étape au chrono commun (on y repart aussi après « Réessayer »).
func _starts_clock(run: MissionRun) -> bool:
	for i in mini(run.step, run.data.steps.size()):
		var other := run.data.steps[i] as StepGoTo
		if other and other.shared_clock:
			return false
	return true


## Première étape « sans renverser personne » (on repart de zéro après
## « Réessayer »).
func _starts_no_hit(run: MissionRun) -> bool:
	for i in mini(run.step, run.data.steps.size()):
		var other := run.data.steps[i] as StepGoTo
		if other and not other.no_hit_text.is_empty():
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


func _spawn_chasers(run: MissionRun) -> void:
	var list: Array = []
	var her := run.actor_position()
	var p := run.player()
	var body: Node3D = p.vehicle if p and p.vehicle else p
	var back := body.global_basis.z if body else Vector3.BACK
	back.y = 0.0
	back = back.normalized() if back.length_squared() > 0.01 else Vector3.BACK
	for i in chasers:
		var spread := (float(i) - (chasers - 1) * 0.5) * 0.5
		var at := her + back.rotated(Vector3.UP, spread) * CHASER_DISTANCE
		var water := run.missions.world.water_near(at) if run.missions.world else Vector3.INF
		if water == Vector3.INF:
			continue
		var to_her := Vector3(her.x - water.x, 0.0, her.z - water.z)
		var yaw := atan2(-to_her.x, -to_her.z)
		var r := RivalBoat.spawn(run.missions, p, RivalBoat.Mode.CHASE, Transform3D(Basis(Vector3.UP, yaw), water))
		run.add_prop(r)
		list.append(r)
	run.vars["chasers_%s" % run.step] = list


## Les poursuivants encore à flot.
func chasers_left(run: MissionRun) -> Array[RivalBoat]:
	var out: Array[RivalBoat] = []
	for r: Variant in run.vars.get("chasers_%s" % run.step, []):
		if is_instance_valid(r) and (r as RivalBoat).is_active():
			out.append(r)
	return out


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
	return Vector2(at.x - goal.x, at.z - goal.z).length() <= radius and absf(at.y - goal.y) <= height_tolerance


## Ce qui reste de la marchandise (1 au départ, 0 à `min_health`).
func cargo(run: MissionRun) -> float:
	var v := run.vehicle(vehicle) if vehicle != &"" else null
	if v == null:
		return 0.0
	var start := float(run.vars.get("goto_health_%s" % run.step, 1.0))
	var left := clampf((v.health - min_health) / maxf(start - min_health, 0.01), 0.0, 1.0)
	if cool_time > 0.0:
		var since := run.elapsed - float(run.vars.get("goto_start_%s" % run.step, run.elapsed))
		left = minf(left, clampf(1.0 - since / cool_time, 0.0, 1.0))
	return left


func objective(run: MissionRun) -> String:
	if not health_label.is_empty() and vehicle != &"" and run.in_vehicle(vehicle):
		var line := "%s  (%s : %d %%)" % [_objective(run), health_label, roundi(cargo(run) * 100.0)]
		var t := time_left(run)
		return line if t == INF else "%s  %s" % [line, clock_text(ceilf(maxf(t, 0.0)))]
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
	if vehicle != &"" and (min_health > 0.0 and run.vehicle(vehicle).health < min_health or cool_time > 0.0 and cargo(run) <= 0.0):
		run.fail_reason = health_text if not health_text.is_empty() else "La %s est trop abîmée : le client n'en voudra pas." % run.vehicle_name(vehicle)
		return Result.FAILED
	if time_left(run) <= 0.0:
		run.fail_reason = late_text
		return Result.FAILED
	if not no_hit_text.is_empty() and Stats.count(Stats.RUN_OVER) > int(run.vars.get("renverses_depart", Stats.count(Stats.RUN_OVER))):
		run.fail_reason = no_hit_text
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
	for r: Variant in run.vars.get("chasers_%s" % run.step, []):
		if is_instance_valid(r):
			(r as Node).queue_free()
	run.vars.erase("chasers_%s" % run.step)
	for i in arrival_stars:
		GameState.wanted.add_star(run.actor_position())
	if arrival_stars > 0 and arrival_toast != "":
		EventBus.toast_requested.emit(arrival_toast)
	if shared_clock:
		run.data.set_meta(&"clock", clock(run))
	if leave_vehicle and vehicle != &"":
		run.drop_vehicle(vehicle)
