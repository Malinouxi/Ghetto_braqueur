class_name Weather
extends Node3D
## Météo (J6) : averses et brouillard du matin, tirés au sort pour chaque jour.
##
## Environ un jour sur trois, une averse de 3 à 5 heures de jeu (autant de
## minutes réelles avec la journée de 24 minutes) ; un matin sur trois environ,
## du brouillard qui se lève entre 8 h 30 et 10 h. Le premier jour, il fait
## toujours beau : la carte postale. Le menu Debug force la pluie, le brouillard
## ou le beau temps (`mode`).
##
## Les autres systèmes lisent les valeurs statiques (comme `DayNight.night`) :
## `rain` (intensité de 0 à 1), `wet` (routes mouillées : vite trempées sous la
## pluie, sèches deux heures et demie après), `fog` (0 à 1). `DayNight`
## couvre le ciel et rapproche le brouillard, la variable globale de shader
## `wetness` assombrit et fait briller les routes, `Vehicle` perd de
## l'adhérence, `Traffic` roule plus doucement, `Pedestrians` vide les rues
## et la plage, la police et les témoins voient moins loin (`sight()`).

enum Mode { AUTO, RAIN, FOG, DRY }

const MODE_NAMES: Array[String] = ["auto", "pluie forcée", "brouillard forcé", "beau temps forcé"]
## Sel du tirage de la météo du jour (mélangé au numéro du jour).
const SALT := 131
const RAIN_CHANCE := 1.0 / 3.0
const FOG_CHANCE := 0.3
## Début possible et durée d'une averse (heures de jeu).
const RAIN_START := Vector2(7.0, 21.0)
const RAIN_HOURS := Vector2(3.0, 5.0)
## L'averse monte et s'arrête en RAIN_RAMP heure de jeu.
const RAIN_RAMP := 0.35
## Routes trempées en WET_HOURS sous la pluie, sèches DRY_HOURS après.
const WET_HOURS := 0.6
const DRY_HOURS := 2.5
## Brouillard du matin : monte de FOG_FROM à FOG_FULL (heures), tient
## jusqu'à FOG_HOLD, puis se lève entre FOG_HOLD et l'heure tirée (FOG_LIFT).
const FOG_FROM := 3.5
const FOG_FULL := 5.0
const FOG_HOLD := 7.0
const FOG_LIFT := Vector2(8.5, 10.0)
## Vitesse à laquelle on rejoint la météo voulue (par seconde réelle), pour
## qu'un changement du menu Debug ne soit pas brutal.
const RAIN_RATE := 0.35
const FOG_RATE := 0.2
const WET_RATE := 1.0 / 30.0
const DRY_RATE := 1.0 / 60.0
## Plus de N heures d'un coup (sommeil, menu Debug) : on saute à la météo voulue.
const JUMP_HOURS := 0.5
## Vue (police, témoins) sous une pluie battante, dans un brouillard épais.
const RAIN_SIGHT := 0.8
const FOG_SIGHT := 0.55
## Pluie : nombre de gouttes, boîte d'apparition autour de la caméra (m),
## hauteur au-dessus d'elle, vitesse de chute (m/s).
const DROPS := 2000
const DROP_BOX := Vector3(22.0, 0.5, 22.0)
const DROP_HEIGHT := 13.0
const DROP_SPEED := Vector2(19.0, 24.0)
const DROP_SIZE := Vector2(0.03, 0.8)
const RAIN_SHADER := preload("res://shaders/rain.gdshader")
const SOUND_RATE := 22050
const SOUND_SECONDS := 2.0
## Volume du bruit de pluie à pleine averse (dB).
const SOUND_DB := -9.0
## Messages quand l'averse ou le brouillard arrive (pas au chargement).
const RAIN_LINES: Array[String] = [
	"Il pleut. La route glisse : doucement dans les virages.",
	"Averse tropicale : les passants rentrent, les flics voient moins loin.",
	"La pluie lave les trottoirs. Pas les consciences.",
]
const FOG_LINES: Array[String] = [
	"Brouillard sur Puerto Ghetto : les flics n'y voient pas à trente mètres.",
	"Purée de pois ce matin. Idéal pour les affaires discrètes.",
]

static var rain := 0.0
static var wet := 0.0
static var fog := 0.0
static var mode := Mode.AUTO
static var _forecasts := {}
static var _sound: AudioStreamWAV

var _drops: GPUParticles3D
var _noise: AudioStreamPlayer
var _last_hour := NAN
var _last_day := -1
var _warm_frames := 0
var _cam_prev := Vector3.INF
var _wet_sent := -1.0
var _raining := false
var _foggy := false
var _rng := RandomNumberGenerator.new()


## La météo d'un jour : {"rain": [début, fin] ou [], "strength", "fog" (0 à 1),
## "lift" (heure où le brouillard est levé)}. Les tirages sont toujours faits,
## dans le même ordre : changer une règle ne décale pas les autres jours.
static func forecast(day: int) -> Dictionary:
	if _forecasts.has(day):
		return _forecasts[day]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SALT, day])
	var rains := rng.randf() < RAIN_CHANCE
	var start := rng.randf_range(RAIN_START.x, RAIN_START.y)
	var hours := rng.randf_range(RAIN_HOURS.x, RAIN_HOURS.y)
	var strength := rng.randf_range(0.7, 1.0)
	var foggy := rng.randf() < FOG_CHANCE
	var lift := rng.randf_range(FOG_LIFT.x, FOG_LIFT.y)
	var thick := rng.randf_range(0.7, 1.0)
	if day <= 1:
		rains = false
		foggy = false
	var f := {
		"rain": [start, start + hours] if rains else [],
		"strength": strength,
		"fog": thick if foggy else 0.0,
		"lift": lift,
	}
	if _forecasts.size() > 64:
		_forecasts.clear()
	_forecasts[day] = f
	return f


## Intensité de la pluie voulue ce jour à cette heure (averse de la veille au
## soir comprise).
static func rain_at(day: int, hour: float) -> float:
	return maxf(_rain_in(forecast(day), hour), _rain_in(forecast(day - 1), hour + 24.0))


## Routes mouillées voulues ce jour à cette heure.
static func wet_at(day: int, hour: float) -> float:
	return maxf(_wet_in(forecast(day), hour), _wet_in(forecast(day - 1), hour + 24.0))


static func fog_at(day: int, hour: float) -> float:
	var f := forecast(day)
	var thick: float = f["fog"]
	if thick <= 0.0:
		return 0.0
	var up := smoothstep(FOG_FROM, FOG_FULL, hour)
	var down := 1.0 - smoothstep(FOG_HOLD, f["lift"], hour)
	return thick * minf(up, down)


static func _rain_in(f: Dictionary, hour: float) -> float:
	var span: Array = f["rain"]
	if span.is_empty():
		return 0.0
	var up := clampf((hour - float(span[0])) / RAIN_RAMP, 0.0, 1.0)
	var down := clampf((float(span[1]) - hour) / RAIN_RAMP, 0.0, 1.0)
	return minf(up, down) * float(f["strength"])


static func _wet_in(f: Dictionary, hour: float) -> float:
	var span: Array = f["rain"]
	if span.is_empty() or hour < float(span[0]):
		return 0.0
	if hour <= float(span[1]):
		return clampf((hour - float(span[0])) / WET_HOURS, 0.0, 1.0)
	return clampf(1.0 - (hour - float(span[1])) / DRY_HOURS, 0.0, 1.0)


## Ce que la police et les témoins voient (1 = par beau temps).
static func sight() -> float:
	return minf(lerpf(1.0, RAIN_SIGHT, rain), lerpf(1.0, FOG_SIGHT, fog))


## Temps gris : phares allumés, même en plein jour.
static func gloomy() -> bool:
	return rain > 0.45 or fog > 0.4


## La circulation lève le pied sur route mouillée.
static func caution() -> float:
	return lerpf(1.0, 0.8, wet)


## Les passants pressent le pas sous la pluie.
static func hurry() -> float:
	return lerpf(1.0, 1.55, rain)


## Ce qu'en dit le menu Debug : « pluie (averse de 14 h à 18 h) ».
static func describe(day: int, hour: float) -> String:
	var now := "pluie" if rain > 0.05 else ("brouillard" if fog > 0.05 else ("route mouillée" if wet > 0.05 else "beau"))
	var f := forecast(day)
	var span: Array = f["rain"]
	var plan := "averse de %d h à %d h" % [int(span[0]), int(fmod(span[1], 24.0))] if not span.is_empty() else "pas d'averse"
	if float(f["fog"]) > 0.0:
		plan += ", brouillard au matin"
	return "%s (%s, aujourd'hui : %s)" % [now, MODE_NAMES[mode], plan]


## Revient aux valeurs du beau temps (fin de partie, entre deux tests).
static func reset() -> void:
	rain = 0.0
	wet = 0.0
	fog = 0.0
	mode = Mode.AUTO
	RenderingServer.global_shader_parameter_set(&"wetness", 0.0)


func _ready() -> void:
	_drops = _make_drops()
	add_child(_drops)
	_noise = AudioStreamPlayer.new()
	_noise.name = "BruitDePluie"
	_noise.stream = rain_sound()
	_noise.volume_db = -80.0
	add_child(_noise)
	_update(0.0, true)


func _exit_tree() -> void:
	reset()


## Prépare la pluie au chargement (sous l'écran de chargement) : sinon la
## compilation de ses shaders figerait le jeu à la première averse.
func warm_up() -> void:
	_warm_frames = 3


func _process(delta: float) -> void:
	_update(delta, false)


## Menu Debug et captures : force une météo (`now` : tout de suite, sans transition).
func force(new_mode: Mode, now := false) -> void:
	mode = new_mode
	if now and is_inside_tree():
		_update(0.0, true)


## Menu Debug : auto → pluie → brouillard → beau → auto.
func next_mode() -> void:
	force(((mode + 1) % Mode.size()) as Mode)


func _update(delta: float, snap: bool) -> void:
	var hour := DayNight.clock
	var day := GameState.day
	if not is_nan(_last_hour):
		var dh := hour - _last_hour + (24.0 if day > _last_day else 0.0)
		if absf(dh) > JUMP_HOURS:
			snap = true
	_last_hour = hour
	_last_day = day
	var want := _targets(day, hour)
	if snap:
		rain = want.x
		wet = want.y
		fog = want.z
	else:
		rain = move_toward(rain, want.x, RAIN_RATE * delta)
		fog = move_toward(fog, want.z, FOG_RATE * delta)
		wet = move_toward(wet, want.y, (WET_RATE if want.y > wet else DRY_RATE) * delta)
	_announce(snap)
	if absf(wet - _wet_sent) > 0.004:
		_wet_sent = wet
		RenderingServer.global_shader_parameter_set(&"wetness", wet)
	_update_drops()
	_update_noise()


## Prévient quand l'averse ou le brouillard arrive (pas après un saut dans le temps).
func _announce(snap: bool) -> void:
	var raining := rain > 0.05
	var foggy := fog > 0.15
	if not snap and raining and not _raining:
		EventBus.toast_requested.emit(RAIN_LINES[_rng.randi() % RAIN_LINES.size()])
	elif not snap and foggy and not _foggy:
		EventBus.toast_requested.emit(FOG_LINES[_rng.randi() % FOG_LINES.size()])
	_raining = raining
	_foggy = foggy


## Pluie, routes mouillées, brouillard voulus.
func _targets(day: int, hour: float) -> Vector3:
	match mode:
		Mode.RAIN:
			return Vector3(1.0, 1.0, 0.0)
		Mode.FOG:
			return Vector3(0.0, 0.0, 1.0)
		Mode.DRY:
			return Vector3.ZERO
	return Vector3(rain_at(day, hour), wet_at(day, hour), fog_at(day, hour))


func _update_drops() -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var warming := _warm_frames > 0
	if warming:
		_warm_frames -= 1
	var show := (rain > 0.01 or warming) and camera != null
	# Seulement quand ça change : `emitting` repart au serveur de rendu à
	# chaque affectation, même identique.
	if show != _drops.visible:
		_drops.visible = show
		_drops.emitting = show
	if not show:
		_cam_prev = Vector3.INF
		return
	_drops.amount_ratio = 1.0 if warming else clampf(rain, 0.0, 1.0)
	var at := camera.global_position
	# On sème un peu devant quand ça roule vite : sinon on sort de l'averse.
	var lead := Vector3.ZERO
	if _cam_prev != Vector3.INF:
		var dt := maxf(get_process_delta_time(), 0.001)
		lead = ((at - _cam_prev) / dt).limit_length(45.0) * 0.55
		lead.y = 0.0
	_cam_prev = at
	if warming:
		at += -camera.global_basis.z * 4.0
	_drops.global_position = at + lead + Vector3.UP * DROP_HEIGHT


func _update_noise() -> void:
	var loud := rain > 0.01
	if loud and not _noise.playing:
		_noise.play()
	elif not loud and _noise.playing:
		_noise.stop()
	if loud:
		_noise.volume_db = SOUND_DB + linear_to_db(maxf(rain, 0.001))


static func _make_drops() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Pluie"
	p.amount = DROPS
	p.lifetime = (DROP_HEIGHT + 4.0) / DROP_SPEED.x
	p.local_coords = false
	p.fixed_fps = 0
	p.emitting = false
	p.visible = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-DROP_BOX.x - 30.0, -DROP_HEIGHT - 12.0, -DROP_BOX.z - 30.0),
			Vector3(DROP_BOX.x * 2.0 + 60.0, DROP_HEIGHT + 16.0, DROP_BOX.z * 2.0 + 60.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = DROP_BOX
	# Un peu de vent : la pluie tombe de biais.
	pm.direction = Vector3(0.12, -1.0, 0.06)
	pm.spread = 2.0
	pm.initial_velocity_min = DROP_SPEED.x
	pm.initial_velocity_max = DROP_SPEED.y
	pm.gravity = Vector3.ZERO
	pm.color = Color(1, 1, 1, 1)
	pm.scale_min = 0.8
	pm.scale_max = 1.2
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = DROP_SIZE
	var mat := ShaderMaterial.new()
	mat.shader = RAIN_SHADER
	quad.material = mat
	p.draw_pass_1 = quad
	return p


## Bruit de pluie en boucle : souffle filtré et gouttes qui claquent (fondu
## enchaîné de la fin sur le début : la boucle ne s'entend pas).
static func rain_sound() -> AudioStreamWAV:
	if _sound:
		return _sound
	var rng := RandomNumberGenerator.new()
	rng.seed = SALT
	var n := int(SOUND_RATE * SOUND_SECONDS)
	var fade := int(SOUND_RATE * 0.25)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low := 0.0
	var mid := 0.0
	var drop := 0.0
	var drop_low := 0.0
	for i in n + fade:
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.06)
		mid = lerpf(mid, white, 0.45)
		if rng.randf() < 0.0035:
			drop = rng.randf_range(0.25, 0.8)
		drop *= 0.985
		drop_low = lerpf(drop_low, white * drop, 0.5)
		raw[i] = low * 1.1 + (mid - low) * 0.32 + drop_low * 0.6
	var samples := raw.slice(0, n)
	for i in fade:
		var f := float(i) / fade
		samples[i] = raw[i] * f + raw[n + i] * (1.0 - f)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(samples[i] * 0.8, -1.0, 1.0) * 32767.0))
	_sound = AudioStreamWAV.new()
	_sound.format = AudioStreamWAV.FORMAT_16_BITS
	_sound.mix_rate = SOUND_RATE
	_sound.data = data
	_sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_sound.loop_begin = 0
	_sound.loop_end = n
	return _sound
