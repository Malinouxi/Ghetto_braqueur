class_name StreetSounds
extends Node3D
## Les bruits de la rue (jalon « Vie », étape 6), trois sources sonores en
## tout, déplacées vers ce qui est le plus près de l'héroïne :
## - la musique latine **étouffée derrière les fenêtres** : le soir, une
##   façade sur `WINDOW_SHARE` des quartiers à néons joue la boucle « salsa »
##   (filtrée : on n'entend que les basses et les cuivres sourds) ;
## - le **bourdonnement des néons** : la nuit, l'enseigne la plus proche (plus
##   fort si elle grésille : `NeonSigns.State.BUZZ`) ;
## - des **sirènes au loin** de temps en temps, la nuit en ville, quand elle
##   n'est pas recherchée (sinon, ce sont les vraies).

const TICK := 0.5
const WINDOW_RANGE := 26.0
## Part des façades qui mettent la musique.
const WINDOW_SHARE := 0.22
const WINDOW_FROM := 18.5
const WINDOW_UNTIL := 2.5
const WINDOW_LIFT := 4.0
## Le son passe à travers la vitre : tout ce qui est aigu est coupé.
const WINDOW_CUTOFF := 650.0
const NEON_RANGE := 14.0
## Sirènes au loin : entre deux (s), durée, distance (m).
const SIREN_EVERY := Vector2(70.0, 160.0)
const SIREN_TIME := Vector2(5.0, 9.0)
const SIREN_DISTANCE := 170.0
const SALT := 157

var music: MusicDirector
var day_night: DayNight
var target: Node3D
var map: IslandMap
## Façades qui jouent de la musique (devant la fenêtre, à l'étage).
var windows := PackedVector3Array()
## Enseignes : position, et si elles grésillent.
var neons := PackedVector3Array()
var neon_buzz := PackedByteArray()
var window_player: AudioStreamPlayer3D
var neon_player: AudioStreamPlayer3D
var siren_player: AudioStreamPlayer3D
var window_current := -1
var neon_current := -1
var _timer := 0.0
var _siren_next := 0.0
var _siren_left := 0.0
var _rng := RandomNumberGenerator.new()


static func create(island: IslandMap) -> StreetSounds:
	var s := StreetSounds.new()
	s.name = "BruitsDeRue"
	s.map = island
	for b: IslandMap.Building in island.buildings:
		if b.front == 0.0 or b.row != 0 or b.base >= 0:
			continue
		var zone := island.zone_at(b.position.x, b.position.z)
		if zone == null or zone.neon_signs <= 0.0:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = IslandGenerator.spot_seed(SALT, b.position)
		if rng.randf() >= WINDOW_SHARE:
			continue
		var out := Basis(Vector3.UP, b.yaw).z * b.front
		var at := b.position + out * (b.size.z * 0.5 + 0.2) + Vector3.UP * WINDOW_LIFT
		# Rue en pente : à l'étage vu du trottoir, pas du bas de l'immeuble.
		at.y = maxf(at.y, island.ground_at(at.x, at.z) + WINDOW_LIFT - 0.6)
		s.windows.append(at)
	for sign: Dictionary in NeonSigns.plan(island):
		s.neons.append(sign["center"])
		var buzz := 0
		for st: int in sign["states"]:
			if st == NeonSigns.State.BUZZ:
				buzz = 1
		s.neon_buzz.append(buzz)
	return s


func _ready() -> void:
	_rng.randomize()
	_siren_next = _rng.randf_range(SIREN_EVERY.x, SIREN_EVERY.y)
	window_player = _player(WINDOW_RANGE, -9.0)
	window_player.attenuation_filter_cutoff_hz = WINDOW_CUTOFF
	window_player.attenuation_filter_db = -6.0
	neon_player = _player(NEON_RANGE, -16.0)
	neon_player.unit_size = 2.5
	neon_player.stream = SoundKit.get_sound(&"neon")
	siren_player = _player(SIREN_DISTANCE * 2.0, -10.0)
	siren_player.unit_size = 40.0
	siren_player.attenuation_filter_cutoff_hz = 2200.0
	siren_player.stream = PoliceSounds.get_sound(&"sirene")


func _player(range_m: float, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = Settings.AMBIENCE_BUS
	p.unit_size = 6.0
	p.max_distance = range_m
	p.volume_db = db
	add_child(p)
	return p


## La musique passe derrière les fenêtres à cette heure.
static func windows_at(hour: float) -> bool:
	return hour >= WINDOW_FROM or hour < WINDOW_UNTIL


static func nearest(spots: PackedVector3Array, at: Vector3, range_m: float) -> int:
	var best := -1
	var best_d := range_m * range_m
	for i in spots.size():
		var d := at.distance_squared_to(spots[i])
		if d < best_d:
			best_d = d
			best = i
	return best


func _process(delta: float) -> void:
	if target == null:
		return
	_update_siren(delta)
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = TICK
	var here := target.global_position
	var hour := day_night.hour if day_night else 12.0
	# Musique derrière les fenêtres.
	var w := nearest(windows, here, WINDOW_RANGE) if windows_at(hour) else -1
	if w < 0:
		window_player.stop()
		window_current = -1
	else:
		if window_player.stream == null and music:
			window_player.stream = music.stream(&"salsa")
		if w != window_current or not window_player.playing:
			window_current = w
			window_player.global_position = windows[w]
			# La boucle « salsa » est calculée dans un fil : jouée dès qu'elle est prête.
			if window_player.stream:
				window_player.play(_rng.randf() * window_player.stream.get_length())
	# Néons, la nuit.
	var n := nearest(neons, here, NEON_RANGE) if DayNight.night > 0.5 else -1
	if n < 0:
		neon_player.stop()
		neon_current = -1
	elif n != neon_current:
		neon_current = n
		neon_player.global_position = neons[n]
		neon_player.volume_db = -11.0 if neon_buzz[n] == 1 else -17.0
		neon_player.play(_rng.randf() * SoundKit.NEON_TIME)


## De temps en temps, la nuit en ville : une sirène qui passe au loin.
func _update_siren(delta: float) -> void:
	if _siren_left > 0.0:
		_siren_left -= delta
		siren_player.volume_db = -10.0 - 18.0 * (1.0 - clampf(_siren_left / 1.5, 0.0, 1.0))
		if _siren_left <= 0.0:
			siren_player.stop()
		return
	_siren_next -= delta
	if _siren_next > 0.0:
		return
	_siren_next = _rng.randf_range(SIREN_EVERY.x, SIREN_EVERY.y)
	if not siren_wanted(DayNight.night, GameState.wanted.stars if GameState.wanted else 0, _in_town()):
		return
	var a := _rng.randf() * TAU
	siren_player.global_position = target.global_position + Vector3(cos(a), 0.2, sin(a)) * SIREN_DISTANCE
	siren_player.volume_db = -10.0
	siren_player.play()
	_siren_left = _rng.randf_range(SIREN_TIME.x, SIREN_TIME.y)


## Une sirène au loin : la nuit, en ville, quand elle n'est pas recherchée.
static func siren_wanted(night: float, stars: int, in_town: bool) -> bool:
	return night > 0.5 and stars == 0 and in_town


func _in_town() -> bool:
	if map == null:
		return false
	var p := target.global_position
	var zone := map.zone_at(p.x, p.z)
	return zone != null and zone.neon_signs > 0.0
