class_name DayNight
extends Node3D
## Cycle jour/nuit : soleil, lune, couleurs du ciel, brouillard, ambiance.
##
## Une journée de jeu dure `day_minutes` minutes réelles. La variable globale
## de shader `night` (0 = plein jour, 1 = nuit noire) allume les fenêtres et
## assombrit la mer ; les autres systèmes lisent `DayNight.night`.

## Heure, ciel en haut, horizon, couleur et énergie du soleil, lumière ambiante.
## Le coucher de soleil est volontairement rose et violet : années 80 oblige.
const KEYS := [
	[0.0, Color(0.01, 0.015, 0.05), Color(0.05, 0.05, 0.13), Color(1, 1, 1), 0.0, 0.25],
	[5.0, Color(0.04, 0.04, 0.12), Color(0.15, 0.1, 0.2), Color(1, 0.6, 0.4), 0.0, 0.3],
	[6.0, Color(0.25, 0.3, 0.55), Color(0.95, 0.55, 0.45), Color(1, 0.6, 0.4), 0.6, 0.45],
	[8.0, Color(0.28, 0.5, 0.85), Color(0.8, 0.82, 0.85), Color(1, 0.93, 0.82), 1.0, 0.55],
	[12.0, Color(0.22, 0.48, 0.9), Color(0.75, 0.85, 0.92), Color(1, 0.98, 0.92), 1.05, 0.55],
	[16.5, Color(0.28, 0.45, 0.82), Color(0.92, 0.82, 0.65), Color(1, 0.88, 0.7), 1.05, 0.55],
	[18.2, Color(0.3, 0.22, 0.55), Color(1.0, 0.45, 0.35), Color(1, 0.5, 0.3), 0.7, 0.55],
	[19.2, Color(0.1, 0.06, 0.25), Color(0.5, 0.18, 0.38), Color(1, 0.4, 0.3), 0.0, 0.4],
	[20.5, Color(0.02, 0.02, 0.07), Color(0.07, 0.05, 0.16), Color(1, 1, 1), 0.0, 0.28],
	[24.0, Color(0.01, 0.015, 0.05), Color(0.05, 0.05, 0.13), Color(1, 1, 1), 0.0, 0.25],
]
const TIME_SCALES: Array[float] = [1.0, 10.0, 0.0]
## Brouillard : début, fin (m) et opacité au loin, par beau temps, sous la
## pluie et dans le brouillard du matin.
## Teinte de la mer lointaine, sous l'horizon (fois la couleur de l'horizon).
const SEA_HAZE := Color(0.5, 0.72, 0.92)
const FOG_CLEAR := Vector3(350.0, 1500.0, 0.01)
const FOG_RAIN := Vector3(25.0, 420.0, 0.55)
const FOG_THICK := Vector3(4.0, 140.0, 0.92)

## Couleurs (J9) et lueur des lumières, de jour et de nuit.
const SATURATION := 1.12
const CONTRAST := 1.03
const GLOW_DAY := 0.2
const GLOW_NIGHT := 0.85
static var night := 0.0
## Heure courante (0 à 24), lisible partout (boutiques, passants) ; midi sans cycle.
static var clock := 12.0

## Heure de la journée (0 à 24).
@export var hour := 17.0
## Durée d'une journée en minutes réelles.
@export var day_minutes := 24.0
## Accélération du temps (0 = figé).
var time_scale := 1.0

var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _sky: ProceduralSkyMaterial
var _env: Environment
var _street_lights := false


func _ready() -> void:
	add_to_group(&"day_night")
	_sky = ProceduralSkyMaterial.new()
	_sky.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = FOG_CLEAR.x
	_env.fog_depth_end = FOG_CLEAR.y
	_env.fog_density = FOG_CLEAR.z
	_env.fog_depth_curve = 1.4
	_env.fog_sky_affect = 0.0
	# Couleurs des années 80 (J9) : un peu plus saturées et contrastées, avec
	# la lueur (même réglage : passes sur toute l'image, chères sur téléphone).
	_env.adjustment_saturation = SATURATION
	_env.adjustment_contrast = CONTRAST
	# Lueur des néons et des phares (J9) : seulement ce qui brille vraiment.
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_env.glow_hdr_threshold = 1.0
	_env.glow_strength = 1.0
	_env.glow_bloom = 0.0
	for i in 7:
		_env.set_glow_level(i, 1.0 if i in [1, 2, 3] else 0.0)
	_apply_glow_setting()
	EventBus.settings_changed.connect(_apply_glow_setting)
	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "Soleil"
	_sun.shadow_enabled = Settings.shadows
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 80.0
	_sun.add_to_group(&"sun")
	add_child(_sun)
	_moon = DirectionalLight3D.new()
	_moon.name = "Lune"
	_moon.light_color = Color(0.55, 0.65, 1.0)
	_moon.light_energy = 0.25
	_moon.shadow_enabled = false
	add_child(_moon)
	_apply()


func _process(delta: float) -> void:
	# Temps figé : on applique quand même (la météo continue de changer).
	if time_scale > 0.0:
		var next := hour + delta * time_scale * 24.0 / (day_minutes * 60.0)
		if next >= 24.0:
			GameState.day += 1
		hour = fmod(next, 24.0)
	_apply()


## Lueur selon la nuit : discrète le jour, les néons rayonnent la nuit.
static func glow_for(night_amount: float) -> float:
	return lerpf(GLOW_DAY, GLOW_NIGHT, clampf(night_amount, 0.0, 1.0))


func _apply_glow_setting() -> void:
	_env.glow_enabled = Settings.glow
	_env.adjustment_enabled = Settings.glow


## L'environnement (tests).
func environment() -> Environment:
	return _env


func set_hour(value: float) -> void:
	hour = fposmod(value, 24.0)
	_apply()


## Direction vers le soleil : il se lève à l'est (+x) à 6 h, passe au sud
## (+z) à midi et se couche à l'ouest à 18 h.
static func sun_direction(at_hour: float) -> Vector3:
	var phase := (at_hour - 6.0) / 12.0 * PI
	var elevation := sin(phase) * deg_to_rad(70.0)
	return Vector3(cos(elevation) * cos(phase), sin(elevation), cos(elevation) * sin(phase) + 0.25).normalized()


func _apply() -> void:
	clock = hour
	var k := _keyframe(hour)
	# Météo : ciel couvert (gris de même luminosité), soleil voilé, brouillard
	# rapproché (Weather).
	var grey := maxf(Weather.rain, Weather.fog * 0.85)
	var top := overcast(k[1], grey)
	var horizon := overcast(k[2], grey)
	_sky.sky_top_color = top
	_sky.sky_horizon_color = horizon
	# Sous l'horizon (vu de haut, au-delà de la mer dessinée) : la mer au loin.
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = Color(horizon.r * SEA_HAZE.r, horizon.g * SEA_HAZE.g, horizon.b * SEA_HAZE.b)
	_env.fog_light_color = horizon
	var fog_range := fog_distances(Weather.rain, Weather.fog)
	_env.fog_depth_begin = fog_range.x
	_env.fog_depth_end = fog_range.y
	_env.fog_density = fog_range.z
	_env.fog_sky_affect = maxf(Weather.fog, Weather.rain * 0.6)
	# Ambiance : couleur du ciel adoucie vers le gris, sinon tout vire au bleu.
	_env.ambient_light_color = top.lerp(horizon, 0.5).lerp(Color(0.75, 0.75, 0.75), 0.35)
	_env.ambient_light_energy = k[5] * (1.0 - 0.12 * Weather.rain)
	var to_sun := sun_direction(hour)
	night = 1.0 - smoothstep(-0.12, 0.1, to_sun.y)
	_env.glow_intensity = glow_for(night)
	var energy: float = k[4] * (1.0 - 0.75 * Weather.rain) * (1.0 - 0.55 * Weather.fog)
	_sun.visible = energy > 0.01 and to_sun.y > -0.05
	_sun.light_color = k[3]
	_sun.light_energy = energy
	if _sun.visible:
		_sun.basis = Basis.looking_at(-to_sun, Vector3.UP)
	_moon.visible = night > 0.3
	if _moon.visible:
		_moon.basis = Basis.looking_at(Vector3(-0.3, -0.8, 0.5).normalized(), Vector3.UP)
	_sky.sun_curve = 0.1
	RenderingServer.global_shader_parameter_set(&"night", night)
	var lights := night > 0.3
	if lights != _street_lights and is_inside_tree():
		_street_lights = lights
		get_tree().call_group(IslandBuilder.STREET_LIGHTS, &"set_instance_shader_parameter", &"lights_on", 1.0 if lights else 0.0)


## Renvoie l'état des lumières à tout le groupe (une seconde après la
## construction de l'île). Contournement : Godot perd parfois la valeur d'un
## paramètre d'instance posée pendant les premières images (la planque restait
## éteinte la nuit), et ignore ensuite une nouvelle valeur identique. On passe
## donc par l'autre valeur avant de remettre la bonne.
func refresh_lights() -> void:
	if not is_inside_tree():
		return
	var on := 1.0 if _street_lights else 0.0
	get_tree().call_group(IslandBuilder.STREET_LIGHTS, &"set_instance_shader_parameter", &"lights_on", 1.0 - on)
	get_tree().call_group(IslandBuilder.STREET_LIGHTS, &"set_instance_shader_parameter", &"lights_on", on)


## Couleur du ciel par temps couvert : vers un gris de même luminosité.
static func overcast(c: Color, amount: float) -> Color:
	var l := c.get_luminance() * 0.92
	return c.lerp(Color(l, l, l * 1.06), clampf(amount, 0.0, 1.0) * 0.85)


## Brouillard (début, fin, opacité au loin) : léger voile par beau temps,
## rapproché sous la pluie, épais dans le brouillard du matin.
static func fog_distances(rain: float, fog: float) -> Vector3:
	var begin := lerpf(FOG_CLEAR.x, FOG_RAIN.x, rain)
	var end := lerpf(FOG_CLEAR.y, FOG_RAIN.y, rain)
	var density := lerpf(FOG_CLEAR.z, FOG_RAIN.z, rain)
	return Vector3(lerpf(begin, FOG_THICK.x, fog), lerpf(end, FOG_THICK.y, fog), lerpf(density, FOG_THICK.z, fog))


static func _keyframe(at_hour: float) -> Array:
	for i in range(1, KEYS.size()):
		var b: Array = KEYS[i]
		if at_hour <= b[0]:
			var a: Array = KEYS[i - 1]
			var t := inverse_lerp(a[0], b[0], at_hour)
			return [at_hour, (a[1] as Color).lerp(b[1], t), (a[2] as Color).lerp(b[2], t),
					(a[3] as Color).lerp(b[3], t), lerpf(a[4], b[4], t), lerpf(a[5], b[5], t)]
	return KEYS[0]


## Texte de l'heure pour le menu (« 17 h 30 »).
static func format_hour(value: float) -> String:
	var minutes := int(value * 60.0) % (24 * 60)
	return "%d h %02d" % [minutes / 60, minutes % 60]
