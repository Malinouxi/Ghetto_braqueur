class_name RacerCar
extends ResponderCar
## Un pilote d'une course de rue (Bitume 6/6) : il attend sur la grille de
## départ, phares allumés, puis file de porte en porte (itinéraire routier de
## ResponderCar), sans piler devant l'héroïne : il la contourne. Vitesse selon
## le niveau de la course, avec un peu d'élastique : plus vite quand il est
## loin derrière elle, moins vite quand il est loin devant.

## Part de la vitesse de pointe visée en ligne droite, par niveau.
const SHARE: Array[float] = [0.62, 0.72, 0.8]
## Élastique : écart (m) pour l'effet entier, et effet (±).
const BAND_GAP := 250.0
const BAND := 0.15
## Une porte est passée à moins de ça (m).
const GATE_REACH := 15.0
## Au départ, ils lui cèdent le passage pendant tant de secondes (elle est
## sur la ligne, eux derrière : pas d'auto-tamponneuses).
const POLITE_TIME := 5.0

## À l'arrivée (la course note le rang).
signal crossed_line(car: RacerCar)

## Le parcours : la ligne de départ puis les portes (la dernière : l'arrivée).
var gates: Array[Vector3] = []
## Prochaine porte visée (gates.size() : arrivé).
var gate := 1
var level := 0
## Avance de l'héroïne sur le parcours (m), tenue à jour par la course.
var heroine_progress := 0.0
## Ordre d'arrivée (0 : pas arrivé).
var finish_order := 0
var racing := false
var _polite := 0.0


func _init() -> void:
	yields_to_heroine = false


## Sur la grille : arrêté, frein à main.
func wait_at_start() -> void:
	racing = false
	task = Task.PARKED
	mode = Mode.PHYSICS


## Le départ est donné.
func launch(course: Array[Vector3], course_level: int) -> void:
	gates = course
	level = clampi(course_level, 0, SHARE.size() - 1)
	gate = 1
	finish_order = 0
	racing = true
	task = Task.GOING
	vehicle.input_handbrake = false
	_polite = POLITE_TIME
	yields_to_heroine = true


func finished() -> bool:
	return finish_order > 0


## Avance sur le parcours (m).
func progress() -> float:
	return progress_at(gates, gate, vehicle.global_position)


## Avance (m) de qui est en `at` et vise la porte `next_gate` (≥ 1) : le
## parcours jusqu'à la porte d'avant, plus ce qui est fait du tronçon. INF :
## arrivé.
static func progress_at(course: Array[Vector3], next_gate: int, at: Vector3) -> float:
	if next_gate >= course.size():
		return INF
	if next_gate < 1 or course.size() < 2:
		return 0.0
	var done := 0.0
	for i in range(1, next_gate):
		done += _flat(course[i], course[i - 1])
	var to_next := _flat(at, course[next_gate])
	return done + maxf(_flat(course[next_gate], course[next_gate - 1]) - to_next, 0.0)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Vitesse visée : niveau et élastique.
func max_speed() -> float:
	if not racing:
		return super()
	return vehicle.data.top_speed_kmh / 3.6 * SHARE[level] * band(progress(), heroine_progress)


## Facteur d'élastique : > 1 s'il est derrière elle, < 1 devant.
static func band(mine: float, hers: float) -> float:
	if is_inf(mine):
		return 1.0
	return 1.0 + clampf((hers - mine) / BAND_GAP, -1.0, 1.0) * BAND


func step_physics(delta: float) -> void:
	if mode == Mode.GONE:
		return
	if not racing or task != Task.GOING:
		super(delta)
		return
	honk_cooldown -= delta
	if _polite > 0.0:
		_polite -= delta
		yields_to_heroine = _polite > 0.0
	if gate >= gates.size():
		return
	var at := vehicle.global_position
	var target := gates[gate]
	if Vector2(at.x - target.x, at.z - target.z).length() < GATE_REACH:
		gate += 1
		if gate >= gates.size():
			racing = false
			task = Task.PARKED
			crossed_line.emit(self)
			_stop()
			return
		target = gates[gate]
	# Jamais « arrivé » sur une porte : on vise plus loin que ARRIVE, dans
	# l'axe du tronçon (un point fixe : pas de nouvel itinéraire à chaque image).
	var axis := target - gates[gate - 1]
	axis.y = 0.0
	_drive_to(target + axis.normalized() * ARRIVE * 1.5, delta, false)
