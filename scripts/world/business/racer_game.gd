class_name RacerGame
extends RefCounted
## Cabines (6/6) : « Tío Racer », l'autre borne de l'Arcade Galaxia. Vue de
## dessus, trois voies, des voitures en face qui arrivent de plus en plus vite ;
## on change de voie, on ramasse les pesos, au premier choc c'est fini. Logique
## pure, dessinée par `ArcadePanel`. Terrain de 0 à 1 (y vers le bas).

const LANES := 3
const PLAYER_Y := 0.84
## Longueur d'une voiture (en hauteur d'écran) et demi-largeur pour les chocs.
const CAR_LENGTH := 0.12
const CAR_HALF := 0.075
const START_SPEED := 0.55
const MAX_SPEED := 1.7
const ACCEL := 0.025
## Vitesse du coup de volant (voies par seconde).
const STEER := 7.0
const PESO_POINTS := 50
## Écart entre deux rangées d'obstacles, en hauteur d'écran.
const GAP := Vector2(0.38, 0.6)

var rng := RandomNumberGenerator.new()
var lane := 1
## Position réelle (en voies), qui rejoint `lane`.
var x := 1.0
var speed := START_SPEED
var distance := 0.0
var pesos := 0
var over := false
## Obstacles : {"lane": int, "y": float, "peso": bool, "tint": int}.
var things: Array[Dictionary] = []
var _next_row := 0.0


func _init(seed_value := 0) -> void:
	rng.seed = seed_value if seed_value != 0 else randi()
	_next_row = 0.3


static func lane_x(l: float) -> float:
	return (l + 0.5) / LANES


func player_screen_x() -> float:
	return lane_x(x)


func score() -> int:
	return int(distance * 10.0) + pesos * PESO_POINTS


## Un coup de volant : −1 à gauche, +1 à droite.
func steer(dir: int) -> void:
	if over:
		return
	lane = clampi(lane + signi(dir), 0, LANES - 1)


func step(delta: float) -> void:
	if over:
		return
	speed = minf(speed + ACCEL * delta, MAX_SPEED)
	var dy := speed * delta
	distance += dy
	x = move_toward(x, float(lane), STEER * delta)
	_next_row -= dy
	if _next_row <= 0.0:
		_spawn_row()
		_next_row = rng.randf_range(GAP.x, GAP.y)
	var px := player_screen_x()
	for i in range(things.size() - 1, -1, -1):
		var t := things[i]
		t["y"] = float(t["y"]) + dy
		if float(t["y"]) > 1.0 + CAR_LENGTH:
			things.remove_at(i)
			continue
		var close_y := absf(float(t["y"]) - PLAYER_Y) < CAR_LENGTH * (0.5 if t["peso"] else 0.85)
		var close_x := absf(lane_x(int(t["lane"])) - px) < CAR_HALF * 1.6
		if close_y and close_x:
			if t["peso"]:
				pesos += 1
				things.remove_at(i)
			else:
				over = true


## Une rangée : une ou deux voitures, toujours une voie libre ; parfois un peso.
func _spawn_row() -> void:
	var lanes := [0, 1, 2]
	for i in range(lanes.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: int = lanes[i]
		lanes[i] = lanes[j]
		lanes[j] = tmp
	var cars := 2 if speed > 0.9 and rng.randf() < 0.45 else 1
	for k in cars:
		things.append({"lane": lanes[k], "y": -CAR_LENGTH, "peso": false, "tint": rng.randi() % 4})
	if rng.randf() < 0.5:
		things.append({"lane": lanes[LANES - 1], "y": -CAR_LENGTH * 0.5, "peso": true, "tint": 0})
