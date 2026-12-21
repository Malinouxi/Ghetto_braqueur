class_name AlleyCat
extends Node3D
## Le chat insolent de « Le chat insolent » (Cabines 4/6) : Général
## Moustache, le chat roux du voisin, le dentier de Mamie Paulette dans la
## gueule. Il attend assis ; quand elle approche à moins de `FLEE_RANGE` m,
## il détale par à-coups (`RUN_TIME` s à `SPEED` m/s, plus vite qu'elle ne
## court, moins vite qu'elle ne sprinte) puis s'arrête `REST_TIME` s pour la
## narguer : c'est là qu'on l'attrape. Il fuit en s'éloignant d'elle par les
## rues et les trottoirs (à moins de `STREET` m de la chaussée : pas dans les
## jardins clos), jamais dans les bâtiments ni dans l'eau, et sans trop
## quitter son quartier (`LEASH` m autour de son point de départ). Avancé par
## StepCatch.

enum Mode { IDLE, RUN, REST }

const SPEED := 7.2
const RUN_TIME := 3.2
const REST_TIME := 1.6
const FLEE_RANGE := 14.0
const LEASH := 45.0
## Regarde aussi loin devant lui avant de choisir sa route (m).
const PROBE := 3.0
const RETHINK := 0.3
## Au plus tant de mètres du bord de la chaussée (le trottoir fait 2 m).
const STREET := 2.4
const FUR := Color(0.92, 0.5, 0.16)
const STRIPES := Color(0.62, 0.28, 0.08)
const WHITE := Color(0.96, 0.95, 0.9)

var map: IslandMap
var home := Vector3.ZERO
var mode := Mode.IDLE
var heading := 0.0
var timer := 0.0

var _grid := {}
var _rethink := 0.0
var _time := 0.0
var _model: MeshInstance3D
var _rng := RandomNumberGenerator.new()

static var _mesh: ArrayMesh


static func create(on: IslandMap, at: Vector3, grid := {}) -> AlleyCat:
	var cat := AlleyCat.new()
	cat.name = "ChatInsolent"
	cat.map = on
	cat.home = at
	cat.position = at
	cat._grid = grid if not grid.is_empty() else Collectibles.building_grid(on)
	cat._rng.seed = 4242
	return cat


func _ready() -> void:
	_model = MeshInstance3D.new()
	_model.mesh = cat_mesh()
	_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.visibility_range_end = 120.0
	add_child(_model)


## Un pas : elle est en `her`.
func advance(delta: float, her: Vector3) -> void:
	_time += delta
	var away := Vector3(position.x - her.x, 0.0, position.z - her.z)
	var near := away.length() < FLEE_RANGE
	match mode:
		Mode.IDLE:
			if near:
				_start_run(her)
		Mode.REST:
			timer -= delta
			_face(her)
			if timer <= 0.0:
				if near:
					_start_run(her)
				else:
					mode = Mode.IDLE
		Mode.RUN:
			timer -= delta
			_rethink -= delta
			if _rethink <= 0.0:
				_rethink = RETHINK
				heading = choose_heading(her)
			var dir := Vector3(-sin(heading), 0.0, -cos(heading))
			var next := position + dir * SPEED * delta
			if heading_ok(next):
				position = next
			else:
				heading = choose_heading(her)
			if timer <= 0.0:
				mode = Mode.REST
				timer = REST_TIME
	if map:
		position.y = map.height_at(position.x, position.z)
	rotation.y = heading
	if _model:
		var hop := absf(sin(_time * 13.0)) * 0.14 if mode == Mode.RUN else 0.0
		_model.position.y = hop
		# Assis (au repos), il se redresse : la tête plus haute.
		_model.rotation.x = 0.0 if mode == Mode.RUN else 0.35


func _start_run(her: Vector3) -> void:
	mode = Mode.RUN
	timer = RUN_TIME
	_rethink = 0.0
	heading = choose_heading(her)


func _face(her: Vector3) -> void:
	var to := Vector3(her.x - position.x, 0.0, her.z - position.z)
	if to.length_squared() > 0.01:
		heading = atan2(-to.x, -to.z)


## Un endroit où un chat peut courir : une rue ou un trottoir, sur la terre
## ferme, hors des bâtiments, pas au ras de l'eau.
func heading_ok(p: Vector3) -> bool:
	if map == null:
		return true
	if not map.is_land(p.x, p.z) or map.coast_distance_at(p.x, p.z) < 1.5:
		return false
	if map.road_clearance_at(p.x, p.z).x > STREET:
		return false
	return not Collectibles.in_building(map, p, 0.3, _grid)


## Le cap qui l'éloigne d'elle le mieux (sans trop s'éloigner de chez lui) ;
## acculé, il reste où il est (on l'attrape).
func choose_heading(her: Vector3) -> float:
	var away := Vector3(position.x - her.x, 0.0, position.z - her.z)
	var base := atan2(-away.x, -away.z) if away.length_squared() > 0.01 else heading
	var best := heading
	var best_score := -INF
	for k in range(-6, 7):
		var a := base + k * deg_to_rad(25.0)
		var dir := Vector3(-sin(a), 0.0, -cos(a))
		var probe := position + dir * PROBE
		if not heading_ok(probe) or not heading_ok(position + dir * 1.0):
			continue
		var score := cos(k * deg_to_rad(25.0))
		score -= maxf(Vector2(probe.x - home.x, probe.z - home.z).length() - LEASH, 0.0) * 0.15
		score += _rng.randf_range(-0.15, 0.15)
		if score > best_score:
			best_score = score
			best = a
	if best_score == -INF:
		mode = Mode.REST
		timer = REST_TIME
	return best


## Le chat (museau vers −Z), le dentier dans la gueule.
static func cat_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var kit := MeshKit.new()
	var at := func(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	kit.add_box(Vector3(0.2, 0.18, 0.45), at.call(0.0, 0.25, 0.02), FUR)
	for k in 3:
		kit.add_box(Vector3(0.21, 0.04, 0.05), at.call(0.0, 0.33, -0.12 + k * 0.12), STRIPES)
	kit.add_box(Vector3(0.17, 0.15, 0.15), at.call(0.0, 0.36, -0.24), FUR)
	kit.add_box(Vector3(0.1, 0.06, 0.05), at.call(0.0, 0.31, -0.33), WHITE)
	for side: float in [-1.0, 1.0]:
		kit.add_box(Vector3(0.05, 0.07, 0.03), at.call(side * 0.05, 0.47, -0.25), FUR)
		kit.add_box(Vector3(0.03, 0.03, 0.01), at.call(side * 0.045, 0.39, -0.32), Color(0.4, 0.85, 0.2))
		for z: float in [-0.13, 0.17]:
			kit.add_box(Vector3(0.05, 0.17, 0.05), at.call(side * 0.07, 0.085, z), FUR)
	# La queue dressée, insolente.
	kit.add_box(Vector3(0.04, 0.3, 0.04), Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.0, 0.45, 0.27)), STRIPES)
	# Le dentier de Mamie : deux rangées de dents bien blanches et la gencive rose.
	kit.add_box(Vector3(0.11, 0.025, 0.05), at.call(0.0, 0.3, -0.36), Color(0.95, 0.45, 0.5))
	kit.add_box(Vector3(0.1, 0.03, 0.04), at.call(0.0, 0.32, -0.37), Color(1, 1, 0.97))
	_mesh = kit.commit(MeshKit.vertex_color_material(0.8))
	return _mesh
