class_name Boomboxes
extends Node3D
## La musique des boombox de trottoir (jalon « Vie », étape 2) : une seule
## source sonore, posée sur la boombox la plus proche de l'héroïne (moins de
## `RANGE`), qui joue la boucle « salsa » de `MusicSynth` (calculée dans un
## fil par `MusicDirector`). Le jour seulement (de `FROM` à `UNTIL` h), et pas
## sous la pluie : on rentre la radio.

const RANGE := 38.0
const FROM := 9.0
const UNTIL := 23.0
const TICK := 0.5
## Hauteur des haut-parleurs (m).
const LIFT := 0.5

var music: MusicDirector
var day_night: DayNight
var target: Node3D
## Positions des boombox de l'île.
var spots := PackedVector3Array()
var player: AudioStreamPlayer3D
var current := -1
var _timer := 0.0


static func create(map: IslandMap) -> Boomboxes:
	var b := Boomboxes.new()
	b.name = "Boomboxes"
	for prop in map.props:
		if prop.kind == &"boombox":
			b.spots.append(prop.position)
	return b


## Boombox cassées (positions arrondies) : elles se taisent.
static var _muted := {}


static func mute(at: Vector3, quiet: bool) -> void:
	var key := Vector3i(at.round())
	if quiet:
		_muted[key] = true
	else:
		_muted.erase(key)


func _exit_tree() -> void:
	_muted.clear()


func _ready() -> void:
	player = AudioStreamPlayer3D.new()
	player.bus = Settings.AMBIENCE_BUS
	player.unit_size = 6.0
	player.max_distance = RANGE
	player.volume_db = -4.0
	add_child(player)


## Les boombox jouent à cette heure, par ce temps.
static func playing_at(hour: float, rain: float) -> bool:
	return hour >= FROM and hour < UNTIL and rain < 0.2


## La boombox la plus proche de `at` à moins de `RANGE`, ou -1.
func nearest(at: Vector3) -> int:
	var best := -1
	var best_d := RANGE * RANGE
	for i in spots.size():
		var d := at.distance_squared_to(spots[i])
		if d < best_d and not _muted.has(Vector3i(spots[i].round())):
			best_d = d
			best = i
	return best


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or target == null:
		return
	_timer = TICK
	var hour := day_night.hour if day_night else 12.0
	var pick := nearest(target.global_position) if playing_at(hour, Weather.rain) else -1
	if pick < 0:
		if player.playing:
			player.stop()
		current = -1
		return
	if player.stream == null and music:
		player.stream = music.stream(&"salsa")
	if player.stream == null:
		return
	if pick != current:
		current = pick
		player.global_position = spots[pick] + Vector3(0, LIFT, 0)
		# Pas toujours au début du morceau.
		player.play(randf() * player.stream.get_length())
	elif not player.playing:
		player.play()
