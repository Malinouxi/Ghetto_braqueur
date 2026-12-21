class_name InvadersGame
extends RefCounted
## Cabines (6/6) : « Mouettes Invaders », la borne de l'Arcade Galaxia. Une
## escadrille de mouettes descend en zigzag et lâche des fientes ; le canon à
## churros de Marisol tire d'en bas. Logique pure (pas de nœud), dessinée par
## `ArcadePanel`. Terrain de 0 à 1 en x et en y (y vers le bas).

const COLS := 7
const ROWS := 4
const CELL := Vector2(0.1, 0.075)
## Demi-taille d'une mouette pour les touches.
const GULL_HALF := Vector2(0.035, 0.026)
const START := Vector2(0.2, 0.12)
const LIVES := 3
const PLAYER_Y := 0.92
const PLAYER_SPEED := 0.75
const PLAYER_HALF := 0.045
const SHOT_SPEED := 1.4
const MAX_SHOTS := 2
const COOLDOWN := 0.3
const DROP_SPEED := 0.45
## Une fiente toutes les `DROP_EVERY` s (moins à chaque vague).
const DROP_EVERY := 1.1
const STEP_DOWN := 0.035
## Plus bas que ça, les mouettes ont gagné.
const GROUND := 0.84
## Invincible un moment après une fiente reçue.
const HIT_GRACE := 1.2

var rng := RandomNumberGenerator.new()
var player_x := 0.5
var shots: Array[Vector2] = []
var drops: Array[Vector2] = []
## Mouettes en vie, `row * COLS + col`.
var alive := PackedByteArray()
var fleet := START
var direction := 1.0
var score := 0
var lives := LIVES
var wave := 1
var over := false
## Battement d'ailes (pour le dessin).
var flap := 0.0
var grace := 0.0
var _cooldown := 0.0
var _drop_timer := DROP_EVERY


func _init(seed_value := 0) -> void:
	rng.seed = seed_value if seed_value != 0 else randi()
	_new_wave()


func _new_wave() -> void:
	alive.resize(COLS * ROWS)
	alive.fill(1)
	fleet = START
	direction = 1.0
	shots.clear()
	drops.clear()
	_drop_timer = DROP_EVERY


func left_count() -> int:
	var n := 0
	for a in alive:
		n += a
	return n


func gull_position(i: int) -> Vector2:
	return fleet + Vector2(i % COLS, i / COLS) * CELL


## Vitesse de l'escadrille : plus vite à chaque vague et quand elles sont peu.
func fleet_speed() -> float:
	var thinned := 1.0 - float(left_count()) / float(COLS * ROWS)
	return 0.07 + 0.025 * (wave - 1) + 0.22 * thinned * thinned


## Une image : `move` de −1 à 1, `fire` tenu.
func step(delta: float, move: float, fire: bool) -> void:
	if over:
		return
	flap += delta
	grace = maxf(grace - delta, 0.0)
	_cooldown = maxf(_cooldown - delta, 0.0)
	player_x = clampf(player_x + clampf(move, -1.0, 1.0) * PLAYER_SPEED * delta, PLAYER_HALF, 1.0 - PLAYER_HALF)
	if fire and _cooldown <= 0.0 and shots.size() < MAX_SHOTS:
		shots.append(Vector2(player_x, PLAYER_Y - 0.04))
		_cooldown = COOLDOWN
	_move_fleet(delta)
	_move_shots(delta)
	_move_drops(delta)
	if left_count() == 0:
		score += 100 * wave
		wave += 1
		_new_wave()


func _move_fleet(delta: float) -> void:
	fleet.x += direction * fleet_speed() * delta
	var lo := 1.0
	var hi := 0.0
	var bottom := 0.0
	for i in alive.size():
		if alive[i] == 1:
			var p := gull_position(i)
			lo = minf(lo, p.x)
			hi = maxf(hi, p.x)
			bottom = maxf(bottom, p.y)
	if (direction > 0.0 and hi > 1.0 - GULL_HALF.x) or (direction < 0.0 and lo < GULL_HALF.x):
		direction = -direction
		fleet.y += STEP_DOWN
	if bottom > GROUND:
		lives = 0
		over = true
	_drop_timer -= delta
	if _drop_timer <= 0.0:
		_drop_timer = maxf(DROP_EVERY - 0.12 * (wave - 1), 0.4) * rng.randf_range(0.6, 1.3)
		var shooter := _lowest_in_random_column()
		if shooter >= 0:
			drops.append(gull_position(shooter) + Vector2(0.0, GULL_HALF.y))


## La mouette la plus basse d'une colonne tirée au sort (−1 : plus personne).
func _lowest_in_random_column() -> int:
	var columns: Array[int] = []
	for c in COLS:
		for r in ROWS:
			if alive[r * COLS + c] == 1:
				columns.append(c)
				break
	if columns.is_empty():
		return -1
	var c: int = columns[rng.randi() % columns.size()]
	for r in range(ROWS - 1, -1, -1):
		if alive[r * COLS + c] == 1:
			return r * COLS + c
	return -1


func _move_shots(delta: float) -> void:
	for s in range(shots.size() - 1, -1, -1):
		var shot := shots[s] + Vector2.UP * SHOT_SPEED * delta
		shots[s] = shot
		if shot.y < 0.0:
			shots.remove_at(s)
			continue
		for i in alive.size():
			if alive[i] == 0:
				continue
			var d := (gull_position(i) - shot).abs()
			if d.x < GULL_HALF.x and d.y < GULL_HALF.y:
				alive[i] = 0
				score += 10 * (ROWS - i / COLS) * wave
				shots.remove_at(s)
				break


func _move_drops(delta: float) -> void:
	for d in range(drops.size() - 1, -1, -1):
		var drop := drops[d] + Vector2.DOWN * DROP_SPEED * delta
		drops[d] = drop
		if drop.y > 1.0:
			drops.remove_at(d)
			continue
		if grace <= 0.0 and absf(drop.x - player_x) < PLAYER_HALF and drop.y > PLAYER_Y - 0.03:
			drops.remove_at(d)
			lives -= 1
			grace = HIT_GRACE
			if lives <= 0:
				over = true
