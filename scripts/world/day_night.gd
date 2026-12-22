class_name DayNight
extends Node3D
## Cycle jour/nuit : soleil, lune, couleurs du ciel, brouillard, ambiance.
##
## Une journée de jeu dure `day_minutes` minutes réelles. La variable globale
## de shader `night` (0 = plein jour, 1 = nuit noire) allume les fenêtres et
## assombrit la mer ; les autres systèmes lisent `DayNight.night`.

## Heure, ciel en haut, horizon, couleur et énergie du soleil, lumière ambiante,
## bande au-dessus de l'horizon, teinte du brouillard (refonte « Rétro »).
## Miami 1986 : brume rose pâle le jour, heure dorée puis rose qui dure
## (17 h à 19 h 30), ciel violet profond et brume violette la nuit.
const KEYS := [
	[0.0, Color(0.02, 0.01, 0.07), Color(0.12, 0.05, 0.22), Color(1, 1, 1), 0.0, 0.25, Color(0.07, 0.03, 0.16), Color(0.1, 0.07, 0.24)],
	[5.0, Color(0.05, 0.03, 0.14), Color(0.32, 0.12, 0.32), Color(1, 0.5, 0.45), 0.0, 0.3, Color(0.16, 0.06, 0.26), Color(0.26, 0.12, 0.3)],
	[6.0, Color(0.22, 0.2, 0.5), Color(1.0, 0.55, 0.4), Color(1, 0.58, 0.45), 0.6, 0.45, Color(0.95, 0.42, 0.62), Color(0.95, 0.6, 0.62)],
	[8.0, Color(0.25, 0.5, 0.88), Color(0.93, 0.83, 0.86), Color(1, 0.93, 0.84), 1.0, 0.55, Color(0.68, 0.74, 0.93), Color(0.95, 0.82, 0.87)],
	[12.0, Color(0.18, 0.47, 0.92), Color(0.86, 0.88, 0.95), Color(1, 0.98, 0.92), 1.05, 0.55, Color(0.58, 0.77, 0.96), Color(0.94, 0.86, 0.91)],
	[16.0, Color(0.24, 0.44, 0.86), Color(0.98, 0.84, 0.76), Color(1, 0.9, 0.75), 1.05, 0.55, Color(0.76, 0.72, 0.9), Color(0.98, 0.8, 0.8)],
	[17.4, Color(0.3, 0.3, 0.7), Color(1.0, 0.62, 0.36), Color(1, 0.66, 0.42), 0.9, 0.55, Color(1.0, 0.42, 0.62), Color(1.0, 0.64, 0.6)],
	[18.2, Color(0.17, 0.06, 0.33), Color(1.0, 0.4, 0.3), Color(1, 0.48, 0.34), 0.6, 0.52, Color(1.0, 0.37, 0.62), Color(0.92, 0.42, 0.55)],
	[19.4, Color(0.08, 0.03, 0.2), Color(0.58, 0.16, 0.4), Color(1, 0.4, 0.3), 0.0, 0.4, Color(0.32, 0.08, 0.32), Color(0.42, 0.16, 0.42)],
	[20.5, Color(0.02, 0.015, 0.08), Color(0.11, 0.06, 0.22), Color(1, 1, 1), 0.0, 0.28, Color(0.06, 0.03, 0.15), Color(0.1, 0.08, 0.25)],
	[24.0, Color(0.02, 0.01, 0.07), Color(0.12, 0.05, 0.22), Color(1, 1, 1), 0.0, 0.25, Color(0.07, 0.03, 0.16), Color(0.1, 0.07, 0.24)],
]
const TIME_SCALES: Array[float] = [1.0, 10.0, 0.0]
## Brouillard : début, fin (m) et opacité au loin, par beau temps, sous la
## pluie et dans le brouillard du matin.
## Teinte de la mer lointaine, sous l'horizon (fois la couleur de l'horizon).
const SEA_HAZE := Color(0.5, 0.72, 0.92)
const FOG_CLEAR := Vector3(200.0, 1400.0, 0.25)
const FOG_RAIN := Vector3(25.0, 420.0, 0.55)
const FOG_THICK := Vector3(4.0, 140.0, 0.92)

## Couleurs (J9) et lueur des lumières, de jour et de nuit.
const SATURATION := 1.12
const CONTRAST := 1.03
const GLOW_DAY := 0.2
const GLOW_NIGHT := 0.85
## Éclairage des intérieurs (jalon « Intérieurs ») : plafonniers chauds.
const INDOOR_LIGHT := Color(1.0, 0.94, 0.82)
const INDOOR_ENERGY := 0.55
const INDOOR_AMBIENT := Color(0.9, 0.85, 0.78)
const INDOOR_AMBIENT_ENERGY := 0.38
## Vers la lune (dessinée par le ciel, et d'où vient sa lumière).
const MOON_DIR := Vector3(0.45, 0.5, -0.74)
const MOON_ENERGY := 0.42
## Lumière du ciel ajoutée la nuit : on doit voir où on marche.
const NIGHT_FILL := 0.3
## Blanc de l'image : au-delà de 1, les surfaces claires au soleil gardent
## leur couleur au lieu de virer au blanc.
const WHITE := 1.7
const EXPOSURE := 1.16
## Nuages : part du ciel par beau temps, en plus par temps couvert ; dérive
## par heure de jeu.
const CLOUDS_CLEAR := 0.62
const CLOUDS_GREY := 0.35
const CLOUD_DRIFT := Vector2(0.55, 0.2)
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
var _sky: ShaderMaterial
var _env: Environment
var _street_lights := false


func _ready() -> void:
	add_to_group(&"day_night")
	# Ciel des années 80 (refonte « Rétro ») : shader préparé au chargement.
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = WHITE
	_env.tonemap_exposure = EXPOSURE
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
	_moon.light_energy = MOON_ENERGY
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
	var band := overcast(k[6], grey)
	_sky.set_shader_parameter(&"top_color", top)
	_sky.set_shader_parameter(&"band_color", band)
	_sky.set_shader_parameter(&"horizon_color", horizon)
	# Sous l'horizon (vu de haut, au-delà de la mer dessinée) : la mer au loin.
	_sky.set_shader_parameter(&"ground_horizon", horizon)
	_sky.set_shader_parameter(&"ground_bottom", Color(horizon.r * SEA_HAZE.r, horizon.g * SEA_HAZE.g, horizon.b * SEA_HAZE.b))
	_env.fog_light_color = overcast(k[7], grey)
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
	_env.ambient_light_energy += NIGHT_FILL * night
	_env.glow_intensity = glow_for(night)
	var energy: float = k[4] * (1.0 - 0.75 * Weather.rain) * (1.0 - 0.55 * Weather.fog)
	_sun.visible = energy > 0.01 and to_sun.y > -0.05
	_sun.light_color = k[3]
	_sun.light_energy = energy
	if _sun.visible:
		_sun.basis = Basis.looking_at(-to_sun, Vector3.UP)
	_moon.visible = night > 0.3
	if _moon.visible:
		_moon.basis = Basis.looking_at(-MOON_DIR.normalized(), Vector3.UP)
	_sky.set_shader_parameter(&"sun_dir", to_sun)
	_sky.set_shader_parameter(&"sun_color", k[3])
	_sky.set_shader_parameter(&"sun_visible", clampf(1.0 - grey * 1.1, 0.0, 1.0))
	_sky.set_shader_parameter(&"sunset", sunset_amount(to_sun.y))
	# Nuages : crème au soleil, teintés par lui quand il est bas ; l'ombre prend
	# la couleur du ciel. La nuit, à peine plus clairs que lui.
	var sunlit := Color(1.0, 0.99, 0.97).lerp(k[3], 0.25 + 0.55 * sunset_amount(to_sun.y))
	_sky.set_shader_parameter(&"cloud_light", overcast(sunlit.lerp(horizon.lerp(band, 0.4), night), grey))
	_sky.set_shader_parameter(&"cloud_shade", band.lerp(top, 0.3).lerp(Color(0.8, 0.78, 0.88), 0.35 * (1.0 - night)))
	_sky.set_shader_parameter(&"cloud_cover", CLOUDS_CLEAR + CLOUDS_GREY * grey)
	_sky.set_shader_parameter(&"cloud_shift", CLOUD_DRIFT * (float(GameState.day) * 24.0 + hour))
	_sky.set_shader_parameter(&"moon_dir", MOON_DIR.normalized())
	_sky.set_shader_parameter(&"stars", smoothstep(0.55, 1.0, night) * (1.0 - grey))
	if Interiors.inside:
		_apply_indoors()
	RenderingServer.global_shader_parameter_set(&"night", night)
	_share_sky(top, horizon)
	var lights := night > 0.3
	if lights != _street_lights and is_inside_tree():
		_street_lights = lights
		get_tree().call_group(IslandBuilder.STREET_LIGHTS, &"set_instance_shader_parameter", &"lights_on", 1.0 if lights else 0.0)


## Le ciel que reflètent les carrosseries, les chromes et les vitres
## (shaders/include/reflection.gdshaderinc) ; dedans, celui des plafonniers.
func _share_sky(top: Color, horizon: Color) -> void:
	var high := (INDOOR_AMBIENT * 0.55 if Interiors.inside else top).srgb_to_linear()
	var low := (INDOOR_LIGHT * 0.7 if Interiors.inside else horizon).srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"sky_high", Vector3(high.r, high.g, high.b))
	RenderingServer.global_shader_parameter_set(&"sky_low", Vector3(low.r, low.g, low.b))


## Dans un intérieur (Interiors) : la lumière des plafonniers, la même de
## jour comme de nuit. Le « soleil » éclaire d'en haut, un peu de biais (les
## murs du dedans ne portent pas d'ombre) ; pas de brouillard.
func _apply_indoors() -> void:
	_sun.visible = true
	_sun.light_color = INDOOR_LIGHT
	_sun.light_energy = INDOOR_ENERGY
	_sun.basis = Basis.looking_at(Vector3(-0.3, -1.0, -0.45).normalized(), Vector3.UP)
	_moon.visible = false
	_env.ambient_light_color = INDOOR_AMBIENT
	_env.ambient_light_energy = INDOOR_AMBIENT_ENERGY
	_env.fog_depth_begin = 400.0
	_env.fog_depth_end = 1000.0
	_env.fog_density = 0.0
	_env.fog_sky_affect = 0.0
	_env.glow_intensity = GLOW_DAY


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
			var out := [at_hour]
			for j in range(1, a.size()):
				out.append(lerp(a[j], b[j], t))
			return out
	return KEYS[0]


## Soleil couchant (0 = haut dans le ciel, 1 = sur l'horizon) : grand disque
## rayé du ciel rétro.
static func sunset_amount(sun_height: float) -> float:
	return 1.0 - smoothstep(0.04, 0.4, sun_height)


## Texte de l'heure pour le menu (« 17 h 30 »).
static func format_hour(value: float) -> String:
	var minutes := int(value * 60.0) % (24 * 60)
	return "%d h %02d" % [minutes / 60, minutes % 60]
