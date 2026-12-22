class_name MusicDirector
extends Node
## Musique et ambiances de l'île (J9), nœud « Musique » :
## - la musique suit la situation (`mood_for`) : calme, mission en cours,
##   poursuite (recherchée ; elle reste un moment après les étoiles semées) ;
##   fondu enchaîné de FADE s entre deux boucles de MusicSynth ;
## - les ambiances (SoundKit) se mélangent selon l'endroit (`ambience_mix`) :
##   rumeur de la ville, vagues près du rivage, jungle le jour loin des villes,
##   grillons la nuit ; plus bas en voiture ;
## - une fanfare à la réussite ou à l'échec d'une mission (la musique se tait
##   un instant).
## Les boucles sont calculées dans des fils (WorkerThreadPool) : la musique
## commence quand la première est prête.

## En dessous, une ambiance est arrêtée (dB).
const SILENT_DB := -60.0
const FADE := 2.5
## Après les étoiles semées, la poursuite continue encore (s).
const CHASE_HOLD := 5.0
const MUSIC_DB := -9.0
const AMBIENCE_DB := -12.0
## Les fanfares coupent la musique pendant ce temps (s).
const DUCK_TIME := 2.2

var world: IslandWorld
## Faux dans les tests : pas de calcul des boucles au démarrage.
var render_on_ready := true
var mood: StringName = &""
var music_players: Array[AudioStreamPlayer] = []
var ambience_players := {}
var _streams := {}
var _tasks := {}
## Une boîte par calcul (`SoundJob`), créée ici : un fil n'écrit que dans
## la sienne (jamais dans un dictionnaire partagé : pas sûr entre fils).
var _jobs := {}
## Calcul des boucles des moteurs (EngineLoops), -1 : aucun.
var _engines_task := -1
var _active := 0
var _chase_left := 0.0
var _duck := 0.0
var _jingle: AudioStreamPlayer
var _timer := 0.0
var _born := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_born = Time.get_ticks_msec()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = Settings.MUSIC_BUS
		p.volume_db = -80.0
		add_child(p)
		music_players.append(p)
	for id in SoundKit.AMBIENCES:
		var p := AudioStreamPlayer.new()
		p.bus = Settings.AMBIENCE_BUS
		p.volume_db = -80.0
		add_child(p)
		ambience_players[id] = p
	_jingle = AudioStreamPlayer.new()
	_jingle.bus = Settings.MUSIC_BUS
	add_child(_jingle)
	SoundKit.prepare_short()
	# La détonation d'une épave (17 ms à fabriquer : pas au moment où elle saute).
	CombatSounds.get_sound(&"explosion")
	EventBus.mission_passed.connect(_on_mission_passed)
	EventBus.mission_failed.connect(_on_mission_failed)
	EventBus.vehicle_entered.connect(_on_vehicle_entered)
	if not render_on_ready:
		return
	# Calme d'abord : c'est la première qu'on entend.
	for m in MusicSynth.MOODS:
		_start_job(m, _render_music)
	for a in SoundKit.AMBIENCES:
		_start_job(a, _render_ambience)
	for e: StringName in MusicSynth.EXTRA:
		_start_job(e, _render_music)
	# Cabines (2/6) : les chansons des cassettes déjà trouvées (seulement
	# celles-là : la mémoire du téléphone).
	for song in Collection.songs_unlocked():
		ensure_song(song)
	# Les boucles des moteurs (v1.0.5), chargées ici, calculées dans un fil.
	var datas: Array = VehicleCatalog.load_all() + VehicleCatalog.load_services() + VehicleCatalog.load_boats()
	for path in VehicleCatalog.AIR_PATHS:
		datas.append(load(path))
	_engines_task = WorkerThreadPool.add_task(EngineLoops.prepare.bind(datas), false, "Sons des moteurs")


func _start_job(id: StringName, job: Callable) -> void:
	var box := SoundJob.new()
	_jobs[id] = box
	_tasks[id] = WorkerThreadPool.add_task(job.bind(id, box), false, "Son %s" % id)


## Résultat d'un calcul fait dans un fil.
class SoundJob:
	extends RefCounted
	var result: AudioStreamWAV


static func _render_music(id: StringName, box: SoundJob) -> void:
	box.result = MusicSynth.render(id, MusicSynth.EXTRA.get(id, 8))


## Calcule la chanson `id` (MusicSynth.SONGS) si ce n'est pas déjà fait ou
## en cours (une chanson débloquée).
func ensure_song(id: StringName) -> void:
	if _streams.has(id) or _tasks.has(id) or not MusicSynth.SONGS.has(id) or not render_on_ready:
		return
	_start_job(id, _render_music)


## Ce que joue l'autoradio : la chanson choisie (Collection.station) quand
## elle est au volant d'un véhicule qui en a un, sinon &"" (l'humeur).
static func radio_for(vehicle: Node3D, station: StringName) -> StringName:
	return station if station != &"" and radio_in(vehicle) else &""


## Une boucle prête (humeur, ambiance, `MusicSynth.EXTRA`), ou null.
func stream(id: StringName) -> AudioStreamWAV:
	return _streams.get(id)


static func _render_ambience(id: StringName, box: SoundJob) -> void:
	box.result = SoundKit.make(id)


func _exit_tree() -> void:
	# Ne jamais laisser un fil écrire dans un nœud libéré.
	for id: StringName in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[id])
	_tasks.clear()
	if _engines_task >= 0:
		EngineLoops.cancel = true
		WorkerThreadPool.wait_for_task_completion(_engines_task)
		EngineLoops.cancel = false
		_engines_task = -1


## Récupère les boucles finies.
func _collect() -> void:
	for id: StringName in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[id]):
			WorkerThreadPool.wait_for_task_completion(_tasks[id])
			_tasks.erase(id)
			var box: SoundJob = _jobs[id]
			_jobs.erase(id)
			if box.result == null:
				continue
			_streams[id] = box.result
			print("Son « %s » prêt après %d ms" % [id, Time.get_ticks_msec() - _born])
			if ambience_players.has(id):
				var p: AudioStreamPlayer = ambience_players[id]
				p.stop()
				p.stream = _streams[id]


## L'humeur de la musique : poursuite si recherchée, mission si une mission
## tourne, calme sinon.
static func mood_for(wanted: bool, chase_left: float, mission: bool) -> StringName:
	if wanted or chase_left > 0.0:
		return &"poursuite"
	return &"mission" if mission else &"calme"


## Poids de chaque ambiance (0 à 1) : `coast` = distance au rivage (m),
## `city` = densité de passants du quartier, `night` (0 à 1), `in_car`.
static func ambience_mix(coast: float, city: float, night: float, in_car: bool) -> Dictionary:
	var sea := clampf(1.0 - absf(coast) / 70.0, 0.0, 1.0)
	var town := clampf(city / 3.0, 0.0, 1.0)
	var wild := (1.0 - town) * (1.0 - sea * 0.6)
	var mix := {
		&"ville": town * 0.9,
		&"mer": sea,
		&"jungle": wild * (1.0 - night),
		&"grillons": night * (1.0 - town * 0.6),
	}
	if in_car:
		for k: StringName in mix:
			mix[k] *= 0.35
	return mix


func _process(delta: float) -> void:
	_collect()
	_duck = maxf(_duck - delta, 0.0)
	var wanted := GameState.wanted.is_wanted()
	_chase_left = CHASE_HOLD if wanted else maxf(_chase_left - delta, 0.0)
	var running := world != null and world.missions != null and world.missions.is_running()
	var want := mood_for(wanted, _chase_left, running)
	var song := radio_for(world.player.vehicle if world and world.player else null, Collection.station())
	# La discothèque (DiscoPlan) : la musique de la maison.
	if Interiors.inside and is_instance_valid(Interiors.here) and Interiors.here.plan.music != &"":
		song = Interiors.here.plan.music
	if song != &"":
		ensure_song(song)
		if _streams.has(song):
			want = song
	if Settings.music_volume <= 0.0:
		# Musique coupée : rien ne joue (rien à mélanger).
		for p in music_players:
			p.stop()
		mood = &""
	elif want != mood and _streams.has(want):
		_switch_to(want)
	# Fondu : la boucle active monte, l'autre descend.
	for i in music_players.size():
		var p := music_players[i]
		var target := MUSIC_DB if i == _active and mood != &"" else -60.0
		if _duck > 0.0:
			target = -60.0
		var speed := 60.0 / FADE * delta
		p.volume_db = move_toward(p.volume_db, target, speed if target > p.volume_db else speed * 1.5)
		if p.volume_db <= -59.0 and p.playing and i != _active:
			p.stop()
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.25
		_update_ambience()


## Donne une boucle toute faite (tests).
func set_stream(id: StringName, stream: AudioStreamWAV) -> void:
	_streams[id] = stream


func _switch_to(next: StringName) -> void:
	mood = next
	_active = 1 - _active
	var p := music_players[_active]
	# Jamais changer le son d'un lecteur qui joue encore (fin de fondu).
	p.stop()
	p.stream = _streams[next]
	p.volume_db = -40.0
	p.play()


func _update_ambience() -> void:
	if world == null or world.map == null or world.player == null:
		return
	var at := world.actor_position()
	var zone := world.map.zone_at(at.x, at.z)
	var mix := ambience_mix(world.map.coast_distance_at(at.x, at.z),
			zone.pedestrian_density if zone else 0.0, DayNight.night, world.player.vehicle != null)
	for id: StringName in ambience_players:
		var p: AudioStreamPlayer = ambience_players[id]
		# Dans un intérieur : ni mer, ni ville, ni grillons.
		var w: float = mix.get(id, 0.0) if Settings.ambience_volume > 0.0 and not Interiors.inside else 0.0
		var target := maxf(AMBIENCE_DB + linear_to_db(maxf(w, 0.001)), SILENT_DB)
		_steer_ambience(p, target)


## Une ambiance inaudible ne joue pas (rien à mélanger) ; elle repart, d'un
## endroit au hasard de la boucle, dès qu'il en faut.
func _steer_ambience(p: AudioStreamPlayer, target: float) -> void:
	if target <= SILENT_DB + 1.0:
		p.volume_db = lerpf(p.volume_db, SILENT_DB, 0.3)
		if p.playing and p.volume_db <= SILENT_DB + 1.0:
			p.stop()
		return
	if not p.playing:
		if p.stream == null:
			return
		p.volume_db = SILENT_DB
		p.play(randf() * (p.stream as AudioStreamWAV).get_length())
	p.volume_db = lerpf(p.volume_db, target, 0.3)


func _on_mission_passed(_data: Resource, _reward: int) -> void:
	_play_jingle(&"reussite")


func _on_mission_failed(_reason: String) -> void:
	_play_jingle(&"echec")


## Elle monte en voiture : l'autoradio grésille, puis la musique reprend
## ailleurs dans la boucle (on a changé de station). Pas sur une moto, un
## bateau ou ce qui vole : pas d'autoradio.
func _on_vehicle_entered(vehicle: Node3D) -> void:
	if not radio_in(vehicle) or Settings.music_volume <= 0.0 or mood == &"":
		return
	_jingle.stop()
	_jingle.stream = SoundKit.get_sound(&"radio")
	_jingle.volume_db = -10.0
	_jingle.play()
	_duck = SoundKit.RADIO_TIME
	var p := music_players[_active]
	if p.stream:
		p.volume_db = -40.0
		p.play(randf() * (p.stream as AudioStreamWAV).get_length())


static func radio_in(vehicle: Node3D) -> bool:
	var car := vehicle as Vehicle
	return car != null and car.data != null and not car.data.is_open() and not car.data.is_aircraft() and not car.data.is_boat()


func _play_jingle(id: StringName) -> void:
	if Settings.music_volume <= 0.0:
		return
	_jingle.stop()
	_jingle.stream = SoundKit.get_sound(id)
	_jingle.volume_db = -4.0
	_jingle.play()
	_duck = DUCK_TIME
