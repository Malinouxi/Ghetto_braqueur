class_name StepRide
extends MissionStep
## Concha conduit, Marisol tire (Acte 4, 4/6) : la voiture `vehicle` de la
## mission (au volant de laquelle elle vient de monter, ou créée ici) roule
## jusqu'à `place`. `waves` berlines de tueurs (`ChaseCar`) la prennent en
## chasse l'une après l'autre, `at_once` à la fois. Fini à l'arrivée, tueurs
## semés (en épave) ou pas. `lend` : l'arme prêtée pour la course.

@export var vehicle: StringName = &"voiture"
@export var model: VehicleData
@export var paint := Color(0, 0, 0, 0)
@export var place := ""
@export var waves := 4
@export var at_once := 2
@export var wave_every := 9.0
@export var lend: StringName = &"pm"
@export var lend_ammo := 240
@export var arrive_toast := ""
## La trace de sa voiture, un point tous les tant de mètres : les tueurs
## apparaissent dessus, derrière elle.
const TRAIL_STEP := 5.0
const TRAIL_BACK := 50.0
const TRAIL_MIN := 38.0
## Allure de Concha (m/s) : elle laisse les tueurs s'approcher (« un arrêt
## est un arrêt »), et file quand ils sont tout près ou qu'il n'y a personne.
const PACE := 14.5
const PACE_CLOSE := 19.0
const CLOSE := 22.0


func _key(run: MissionRun) -> String:
	return "course_%s" % run.step


func _data(run: MissionRun) -> Dictionary:
	if not run.vars.has(_key(run)):
		run.vars[_key(run)] = {"cars": [], "sent": 0, "cd": 5.0, "trail": PackedVector2Array(), "killed": 0}
	return run.vars[_key(run)]


func begin(run: MissionRun) -> void:
	run.vars.erase(_key(run))
	var d := _data(run)
	var p := run.player()
	var v := run.vehicle(vehicle)
	if v == null and model:
		v = run.spawn_parked(vehicle, model, run.actor_position(), 12.0, paint)
	if v == null or p == null:
		return
	if p.vehicle != v:
		if p.vehicle:
			p.exit_vehicle()
		p.enter_vehicle(v)
	var concha := CharacterVisual.new()
	concha.name = "Concha"
	v.seat_parent().add_child(concha)
	concha.setup(Specialists.look(Specialists.CHAUFFEUSE))
	run.add_prop(concha)
	d["concha"] = concha
	if lend != &"":
		run.add_prop(WeaponLoan.lend(lend, lend_ammo))
		run.missions.add_child(run.props[-1])
	var ride := Chauffeur.new(v, concha, run.world().map)
	ride.goal = run.resolve(place)
	ride.locked = true
	p.set_chauffeur(ride)


func cars(run: MissionRun) -> Array:
	return _data(run)["cars"]


## Les berlines encore dans la course.
func active(run: MissionRun) -> int:
	var n := 0
	for c: Variant in cars(run):
		if is_instance_valid(c) and (c as ChaseCar).is_active():
			n += 1
	return n


func objective(run: MissionRun) -> String:
	var n := active(run)
	if n > 0:
		return "%s (%s à tes trousses)" % [text, "1 berline" if n == 1 else "%d berlines" % n]
	return text


func target(run: MissionRun) -> Vector3:
	return run.resolve(place)


func target_radius(_run: MissionRun) -> float:
	return 5.0


func tick(run: MissionRun, delta: float) -> Result:
	var d := _data(run)
	var p := run.player()
	var v := run.vehicle(vehicle)
	if v == null or v.is_wrecked():
		run.fail_reason = "La voiture est morte. Concha exige une minute de silence."
		return Result.FAILED
	if p == null or p.vehicle != v or p.chauffeur == null:
		run.fail_reason = "Tu as sauté en marche. Concha n'attend jamais les retardataires."
		return Result.FAILED
	var trail: PackedVector2Array = d["trail"]
	var at := Vector2(v.global_position.x, v.global_position.z)
	if trail.is_empty() or trail[trail.size() - 1].distance_to(at) > TRAIL_STEP:
		trail.append(at)
		if trail.size() > 60:
			trail = trail.slice(trail.size() - 60)
		d["trail"] = trail
	var killed := 0
	for c: Variant in d["cars"]:
		if not is_instance_valid(c) or not (c as ChaseCar).is_active():
			killed += 1
	if killed > int(d["killed"]):
		d["killed"] = killed
		d["cd"] = minf(float(d["cd"]), 4.0)
	d["cd"] = float(d["cd"]) - delta
	if float(d["cd"]) <= 0.0 and int(d["sent"]) < waves and active(run) < at_once:
		if _send(run, d):
			d["cd"] = wave_every
	p.chauffeur.pace = _pace(run, v)
	if p.chauffeur.arrived:
		return Result.DONE
	return Result.RUNNING


func _pace(run: MissionRun, v: Vehicle) -> float:
	for c: Variant in cars(run):
		if is_instance_valid(c) and (c as ChaseCar).is_active() \
				and (c as ChaseCar).global_position.distance_to(v.global_position) > CLOSE:
			return PACE
	return PACE_CLOSE


## Une berline sur la trace de sa voiture, loin derrière.
func _send(run: MissionRun, d: Dictionary) -> bool:
	var spot := behind(run)
	if spot.is_empty():
		return false
	var at: Vector2 = spot[0]
	var way: Vector2 = spot[1]
	var map := run.world().map
	var xf := Transform3D(Basis.looking_at(Vector3(way.x, 0.0, way.y), Vector3.UP), Vector3(at.x, map.ground_at(at.x, at.y) + 0.6, at.y))
	var car := ChaseCar.launch(run.missions, run.player(), map, xf, int(d["sent"]))
	car.respot = behind.bind(run)
	car.cart.linear_velocity = Vector3(way.x, 0.0, way.y) * 16.0
	(d["cars"] as Array).append(car)
	run.add_prop(car)
	d["sent"] = int(d["sent"]) + 1
	return true


## Un point de sa trace à environ TRAIL_BACK m derrière : [position, sens] ;
## [] si elle n'a pas encore assez roulé, ou s'il y a déjà quelqu'un.
func behind(run: MissionRun) -> Array:
	var trail: PackedVector2Array = _data(run)["trail"]
	var back := int(TRAIL_BACK / TRAIL_STEP)
	var i := trail.size() - 1 - back
	if i < 1:
		return []
	var at := trail[i]
	var her := run.actor_position()
	if at.distance_to(Vector2(her.x, her.z)) < TRAIL_MIN:
		return []
	for c: Variant in _data(run)["cars"]:
		if is_instance_valid(c) and Vector2((c as Node3D).global_position.x, (c as Node3D).global_position.z).distance_to(at) < 9.0:
			return []
	return [at, (trail[i + 1] - trail[i - 1]).normalized()]


func finish(run: MissionRun) -> void:
	var p := run.player()
	if p:
		p.set_chauffeur(null)
	for c: Variant in cars(run):
		if is_instance_valid(c):
			(c as ChaseCar).calm = true
	run.drop_vehicle(vehicle)
	# Tirer en ville attire du monde : au terminus, Concha les a semés.
	GameState.wanted.clear(&"terminus")
	if not arrive_toast.is_empty():
		EventBus.toast_requested.emit(arrive_toast)


## Capture : `--mission=fredo_5,1`.
func stage(run: MissionRun) -> void:
	_data(run)["cd"] = 3.0
