class_name StreetRace
extends Race
## Course de rue la nuit (Bitume 6/6) : de 21 h à 4 h, trois pilotes attendent
## sur la grille de départ (L.STREET_RACES : ghetto, port, front de mer),
## phares allumés. Le bouton du HUD fait miser (100, 500 ou 2 000 $ selon
## l'endroit) et donne le départ : les portes suivent les rues
## (`map.graph.route`), les rivaux (RacerCar) aussi. Première : POT × la mise ;
## sinon la mise est perdue. Un policier qui voit passer la course donne une
## étoile (une fois par course).

const OPEN_FROM := 21.0
const OPEN_UNTIL := 4.0
## Gagner rend POT × la mise (la mise comprise).
const POT := 3
const RIVALS := 3
## Une porte tous les tant de mètres de rue ; rayon d'une porte (m).
const GATE_SPACING := 150.0
const GATE_RADIUS := 14.0
## Limite de temps : allure minimale (m/s) et marge (s).
const PACE := 8.0
const SPARE := 45.0
## Les rivaux attendent quand elle est à moins de tant (m) ; partent au-delà
## de LEAVE_RADIUS (ou au lever du jour).
const WAIT_RADIUS := 140.0
const LEAVE_RADIUS := 190.0
const GRID_GAP := 7.0
const GRID_SIDE := 3.2
const TICK := 0.25
## Voitures des rivaux par niveau, et le moteur que Fredo leur a monté.
const RIVAL_MODELS := [
	["grosso_familia", "sedanita", "furgon"],
	["sedanita", "mulo_4x4", "pulga_playera"],
	["vendetta_turbo", "vendetta_turbo", "sedanita"],
]
const RIVAL_ENGINE: Array[int] = [0, 2, 2]
const SEEN_CRIME := &"course_de_rue"

## Index dans L.STREET_RACES.
var index := 0
var traffic: Traffic
var police: Police
## La ligne de départ puis les portes (la dernière : l'arrivée).
var course: Array[Vector3] = []
var rivals: Array[RacerCar] = []
## La course est lancée (jusqu'à la fin de la mission).
var running := false
var bet := 0
var _arrivals := 0
var _reported := false
var _timer := 0.0
var _layer: CanvasLayer
var _rank: Label


## `i` : la course de L.STREET_RACES.
func setup(i: int, m: IslandMap) -> void:
	index = i
	map = m
	course = build_course(m, IslandLayout.STREET_RACES[i])


func _ready() -> void:
	super()
	EventBus.mission_ended.connect(_on_mission_ended)
	_layer = CanvasLayer.new()
	_layer.layer = 5
	_layer.visible = false
	add_child(_layer)
	_rank = Label.new()
	_rank.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_rank.offset_top = 205
	_rank.offset_left = -200
	_rank.offset_right = 200
	_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rank.add_theme_font_override("font", UiStyle.retro_font())
	_rank.add_theme_font_size_override("font_size", 40)
	_rank.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	_rank.add_theme_color_override("font_outline_color", Color(0.1, 0.02, 0.15))
	_rank.add_theme_constant_override("outline_size", 10)
	_layer.add_child(_rank)


func info() -> Dictionary:
	return IslandLayout.STREET_RACES[index]


## Parcours : départ, points de passage et arrivée recalés sur les rues,
## l'itinéraire du GPS entre eux, une porte tous les GATE_SPACING m.
static func build_course(m: IslandMap, def: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if m == null or m.graph == null:
		return out
	var stops: Array[Vector2] = [def["start"]]
	for p: Vector2 in def.get("via", []):
		stops.append(p)
	stops.append(def["finish"])
	var line := PackedVector2Array()
	for i in stops.size() - 1:
		var leg := m.graph.route(stops[i], stops[i + 1])
		for p in leg:
			if line.is_empty() or line[line.size() - 1].distance_to(p) > 1.0:
				line.append(p)
	if line.size() < 2:
		return out
	out.append(_on_ground(m, line[0]))
	var since := 0.0
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var seg := a.distance_to(b)
		var walked := 0.0
		while since + (seg - walked) >= GATE_SPACING:
			walked += GATE_SPACING - since
			since = 0.0
			out.append(_on_ground(m, a.lerp(b, walked / seg)))
		since += seg - walked
	var last := line[line.size() - 1]
	if since > GATE_SPACING * 0.35 or out.size() < 2:
		out.append(_on_ground(m, last))
	else:
		out[out.size() - 1] = _on_ground(m, last)
	return out


static func _on_ground(m: IslandMap, p: Vector2) -> Vector3:
	return Vector3(p.x, m.ground_at(p.x, p.y), p.y)


## Longueur du parcours (m, à plat).
func length() -> float:
	var total := 0.0
	for i in range(1, course.size()):
		total += RacerCar._flat(course[i], course[i - 1])
	return total


static func is_open(hour: float) -> bool:
	return hour >= OPEN_FROM or hour < OPEN_UNTIL


# --- Race -----------------------------------------------------------------------

func job() -> StringName:
	return StringName("rue_%d" % index)


func title() -> String:
	return String(info()["name"])


## Bouton du HUD : court (la place est comptée), la mise dedans.
func button_text(v: Vehicle) -> String:
	if is_racing():
		return quit_text()
	if can_start(v):
		return "Courir : mise %d $" % int(info()["bet"])
	return ""


func start_point() -> Vector3:
	if course.size() < 2 or not (running or is_open(DayNight.clock)):
		return Vector3.INF
	return course[0]


func map_label() -> String:
	return String(info()["name"])


func accepts(v: Vehicle) -> bool:
	return not v is Boat and not v is Aircraft


func quit_text() -> String:
	return "Abandonner (mise perdue)"


func abandon_text() -> String:
	return "Tu abandonnes. Ta mise reste sur le capot du gagnant."


func build() -> MissionData:
	var points: Array[Vector3] = []
	var radii := PackedFloat32Array()
	for i in range(1, course.size()):
		points.append(course[i])
		radii.append(GATE_RADIUS)
	var data := compose(StringName("job_rue_%d" % index), job(), String(info()["name"]), course[0], points, radii,
			PACE, SPARE, "Porte", "Trop lent : ils sont déjà en train de compter ta mise.", false)
	data.reward = 0
	data.outro = PackedStringArray()
	return data


## Mise, puis départ (elle et les rivaux en même temps).
func start(v: Vehicle) -> void:
	bet = int(info()["bet"])
	if not GameState.spend(bet):
		EventBus.toast_requested.emit("Pas de mise, pas de course : il faut %d $." % bet)
		return
	running = true
	_arrivals = 0
	_reported = false
	super(v)
	if missions.run == null or missions.run.data.job != job():
		# La course n'a pas pu partir : on rend la mise.
		running = false
		GameState.add_money(bet)
		return
	if rivals.is_empty():
		_spawn_rivals()
	for r in rivals:
		r.launch(course, int(info()["level"]))
		r.crossed_line.connect(_on_rival_arrived)
	_layer.visible = true
	_update_rank()


## Rang d'arrivée de l'héroïne, paiement, record.
func finish(time: float) -> bool:
	var rank := _arrivals + 1
	var record := best()
	var beaten := record <= 0.0 or time < record
	if beaten:
		GameState.flags[record_key()] = time
	var text := ""
	if rank == 1:
		GameState.add_money(bet * POT)
		text = "¡ GANADORA ! %s, +%d $." % [StepGoTo.clock_text(time, true), bet * POT]
	else:
		text = "%de sur %d. Ta mise de %d $ est partie." % [rank, RIVALS + 1, bet]
	if beaten and record > 0.0:
		text += "  Record battu !"
	EventBus.toast_requested.emit(text)
	_arrivals += 1
	return beaten


## Rang en cours (1 : en tête) : les rivaux arrivés, puis ceux qui sont plus
## avancés qu'elle.
func current_rank() -> int:
	var hers := heroine_progress()
	var rank := 1
	for r in rivals:
		if r.finished() or r.progress() > hers:
			rank += 1
	return rank


## Avance de l'héroïne sur le parcours (m) : l'étape en cours = la porte visée.
func heroine_progress() -> float:
	var run := missions.run if missions else null
	if run == null or run.data.job != job():
		return 0.0
	var at := _heroine_position()
	return RacerCar.progress_at(course, run.step + 1, at)


func _heroine_position() -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D if is_inside_tree() else null
	return player.global_position if player else course[0]


func _on_rival_arrived(car: RacerCar) -> void:
	_arrivals += 1
	car.finish_order = _arrivals


func _on_mission_ended() -> void:
	if not running:
		return
	running = false
	_layer.visible = false
	for r in rivals:
		if r.crossed_line.is_connected(_on_rival_arrived):
			r.crossed_line.disconnect(_on_rival_arrived)
		if r.mode != TrafficCar.Mode.GONE and is_instance_valid(r.vehicle):
			# Ils repartent (la circulation les efface loin d'elle).
			r.racing = false
			r.leave(r.vehicle.global_position + -r.vehicle.global_basis.z * 400.0)
	rivals.clear()


# --- Grille et rivaux -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = TICK
	_prune()
	if running:
		var hers := heroine_progress()
		for r in rivals:
			r.heroine_progress = hers
		_update_rank()
		_watch_police()
		return
	if course.size() < 2 or traffic == null:
		return
	var d := _heroine_position().distance_to(course[0])
	var open := is_open(DayNight.clock)
	if rivals.is_empty() and open and d < WAIT_RADIUS and (missions == null or missions.run == null):
		_spawn_rivals()
	elif not rivals.is_empty() and (not open or d > LEAVE_RADIUS):
		for r in rivals:
			traffic.remove_car(r)
		rivals.clear()


## Les rivaux volés (ou disparus) ne courent plus.
func _prune() -> void:
	for r in rivals.duplicate():
		if r.mode == TrafficCar.Mode.GONE or not is_instance_valid(r.vehicle):
			rivals.erase(r)


func _spawn_rivals() -> void:
	if traffic == null or course.size() < 2:
		return
	var level := clampi(int(info()["level"]), 0, RIVAL_MODELS.size() - 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("rue_%d_%d" % [index, GameState.day])
	for i in RIVALS:
		var data := load("res://data/vehicles/%s.tres" % RIVAL_MODELS[level][i]) as VehicleData
		if data == null:
			continue
		var car := RacerCar.new()
		var v := traffic.add_free_car(car, data, CharacterLook.random(&"ghetto", rng), grid_slot(i))
		v.set_meta(&"racer", true)
		if RIVAL_ENGINE[level] > 0:
			var t := VehicleTuning.new()
			t.engine = RIVAL_ENGINE[level]
			t.tires = Surfaces.Tire.SPORT
			v.retune(t)
		car.wait_at_start()
		rivals.append(car)


## Place n° `i` de la grille, derrière la ligne, deux par rang.
func grid_slot(i: int) -> Transform3D:
	var ahead := course[1] - course[0]
	ahead.y = 0.0
	ahead = ahead.normalized()
	var right := Vector3(-ahead.z, 0.0, ahead.x)
	var at := course[0] - ahead * GRID_GAP * (1 + i / 2) + right * GRID_SIDE * (1.0 if i % 2 == 0 else -1.0)
	at.y = map.ground_at(at.x, at.z) + 0.4
	return Transform3D(Basis.looking_at(ahead, Vector3.UP), at)


func _update_rank() -> void:
	_rank.text = "POSITION %d/%d" % [current_rank(), RIVALS + 1]


## Un policier qui voit passer la course : une étoile (une fois).
func _watch_police() -> void:
	if _reported or police == null or police.units == null:
		return
	var at := _heroine_position()
	if police.units.witnessed(at):
		_reported = true
		GameState.wanted.report(SEEN_CRIME, at, 1)
		EventBus.toast_requested.emit("Un flic a vu passer la course ! Police !")
