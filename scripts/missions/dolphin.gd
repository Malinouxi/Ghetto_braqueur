class_name Dolphin
extends Node3D
## Le dauphin de « Le dauphin » (Cabines 5/6) : Fidel, le grand dauphin
## farceur qui a volé la casquette de capitaine du Pêcheur Philosophe et la
## porte sur la tête. Il fait des ronds dans l'eau ; quand elle approche à
## moins de `FLEE_RANGE` m, il file par bonds (`RUN_TIME` s à `SPEED` m/s,
## plus vite qu'un bateau de pêche, moins vite qu'un jet-ski) en sautant
## hors de l'eau, puis s'arrête `REST_TIME` s pour faire le malin : c'est là
## qu'on l'accoste. Il ne nage qu'en eau profonde (`MIN_DEPTH`), sans trop
## s'éloigner de chez lui (`LEASH`). Avancé par StepDolphin.

enum Mode { PLAY, RUN, REST }

const SPEED := 15.0
const RUN_TIME := 4.0
const REST_TIME := 2.2
const FLEE_RANGE := 40.0
const LEASH := 160.0
const MIN_DEPTH := 3.0
const PROBE := 8.0
const RETHINK := 0.4
## Un bond tous les tant de mètres, et sa hauteur (m).
const LEAP_EVERY := 11.0
const LEAP_HEIGHT := 1.4
const SKIN := Color(0.45, 0.52, 0.6)
const BELLY := Color(0.86, 0.88, 0.9)
const CAP := Color(0.08, 0.12, 0.3)

var home := Vector3.ZERO
var mode := Mode.PLAY
var heading := 0.0
var timer := 0.0
## Hauteur du bond en cours au-dessus de l'eau (m).
var leap := 0.0

var _run := 0.0
var _rethink := 0.0
var _time := 0.0
var _model: MeshInstance3D
var _rng := RandomNumberGenerator.new()

static var _mesh: ArrayMesh


static func create(at: Vector3) -> Dolphin:
	var d := Dolphin.new()
	d.name = "Dauphin"
	d.home = at
	d.position = at
	d._rng.seed = 777
	return d


func _ready() -> void:
	_model = MeshInstance3D.new()
	_model.mesh = dolphin_mesh()
	_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.visibility_range_end = 300.0
	add_child(_model)


## Un pas : elle est en `her`.
func advance(delta: float, her: Vector3) -> void:
	_time += delta
	var away := Vector3(position.x - her.x, 0.0, position.z - her.z)
	var near := away.length() < FLEE_RANGE
	var speed := 0.0
	match mode:
		Mode.PLAY:
			# Il fait des ronds en attendant.
			heading += delta * 0.6
			speed = 3.0
			if near:
				_start_run(her)
		Mode.REST:
			timer -= delta
			if timer <= 0.0:
				if near:
					_start_run(her)
				else:
					mode = Mode.PLAY
		Mode.RUN:
			timer -= delta
			_rethink -= delta
			if _rethink <= 0.0:
				_rethink = RETHINK
				heading = choose_heading(her)
			speed = SPEED
			if timer <= 0.0:
				mode = Mode.REST
				timer = REST_TIME
	if speed > 0.0:
		var dir := Vector3(-sin(heading), 0.0, -cos(heading))
		var next := position + dir * speed * delta
		if water_ok(next):
			position = next
			_run += speed * delta
		else:
			heading = choose_heading(her)
	# Les bonds : un arc tous les LEAP_EVERY m en fuyant.
	leap = 0.0
	if mode == Mode.RUN:
		var f := fposmod(_run, LEAP_EVERY) / LEAP_EVERY
		if f < 0.45:
			leap = sin(f / 0.45 * PI) * LEAP_HEIGHT
	position.y = Sea.height_at(position.x, position.z) - 0.12 + leap
	rotation.y = heading
	if _model:
		# Le nez monte en début de bond, plonge à la fin ; au repos, il se
		# dresse sur la queue pour narguer.
		_model.rotation.x = 0.0
		if leap > 0.0:
			var f := fposmod(_run, LEAP_EVERY) / LEAP_EVERY / 0.45
			_model.rotation.x = lerpf(0.6, -0.6, f)
		elif mode == Mode.REST:
			_model.rotation.x = 1.2
			_model.position.y = 0.5 + sin(_time * 8.0) * 0.1
		if mode != Mode.REST:
			_model.position.y = 0.0


func _start_run(her: Vector3) -> void:
	mode = Mode.RUN
	timer = RUN_TIME
	_rethink = 0.0
	heading = choose_heading(her)


## Assez d'eau pour un dauphin.
func water_ok(p: Vector3) -> bool:
	return Sea.depth_at(p.x, p.z) >= MIN_DEPTH


## Le cap qui l'éloigne d'elle le mieux, en eau profonde, sans trop
## s'éloigner de chez lui ; acculé, il se repose (on l'accoste).
func choose_heading(her: Vector3) -> float:
	var away := Vector3(position.x - her.x, 0.0, position.z - her.z)
	var base := atan2(-away.x, -away.z) if away.length_squared() > 0.01 else heading
	var best := heading
	var best_score := -INF
	for k in range(-7, 8):
		var a := base + k * deg_to_rad(24.0)
		var dir := Vector3(-sin(a), 0.0, -cos(a))
		var probe := position + dir * PROBE
		if not water_ok(probe) or not water_ok(position + dir * 2.0):
			continue
		var score := cos(k * deg_to_rad(24.0))
		score -= maxf(Vector2(probe.x - home.x, probe.z - home.z).length() - LEASH, 0.0) * 0.08
		score += _rng.randf_range(-0.2, 0.2)
		if score > best_score:
			best_score = score
			best = a
	if best_score == -INF:
		mode = Mode.REST
		timer = REST_TIME
	return best


## Le dauphin (rostre vers −Z), la casquette du Pêcheur sur la tête.
static func dolphin_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var kit := MeshKit.new()
	var at := func(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	kit.add_box(Vector3(0.5, 0.5, 1.5), at.call(0.0, 0.0, 0.0), SKIN)
	kit.add_box(Vector3(0.42, 0.18, 1.3), at.call(0.0, -0.18, -0.02), BELLY)
	kit.add_box(Vector3(0.38, 0.38, 0.5), at.call(0.0, 0.03, -0.9), SKIN)
	kit.add_box(Vector3(0.14, 0.12, 0.32), at.call(0.0, -0.05, -1.28), SKIN)
	kit.add_box(Vector3(0.36, 0.36, 0.6), at.call(0.0, 0.0, 1.0), SKIN)
	kit.add_box(Vector3(0.2, 0.22, 0.5), at.call(0.0, 0.0, 1.45), SKIN)
	# Aileron, nageoires, queue.
	kit.add_box(Vector3(0.06, 0.4, 0.34), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0.0, 0.38, 0.15)), SKIN)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.36, 0.05, 0.2), Transform3D(Basis(Vector3.BACK, side * 0.4), Vector3(side * 0.34, -0.2, -0.35)), SKIN)
		kit.add_box(Vector3(0.38, 0.05, 0.22), Transform3D(Basis(Vector3.UP, side * 0.35), Vector3(side * 0.2, 0.0, 1.78)), SKIN)
		# Œil (un peu moqueur).
		kit.add_box(Vector3(0.04, 0.06, 0.06), at.call(side * 0.19, 0.1, -0.95), Color(0.08, 0.08, 0.1))
	# La casquette de capitaine : bleu marine, visière, ancre dorée.
	kit.add_box(Vector3(0.34, 0.14, 0.34), at.call(0.0, 0.29, -0.85), CAP)
	kit.add_box(Vector3(0.4, 0.03, 0.4), at.call(0.0, 0.37, -0.85), Color(0.97, 0.97, 0.95))
	kit.add_box(Vector3(0.3, 0.03, 0.14), at.call(0.0, 0.23, -1.06), Color(0.05, 0.05, 0.06))
	kit.add_box(Vector3(0.08, 0.08, 0.01), at.call(0.0, 0.3, -1.03), Color(1.0, 0.8, 0.25))
	_mesh = kit.commit(MeshKit.vertex_color_material(0.35))
	return _mesh
