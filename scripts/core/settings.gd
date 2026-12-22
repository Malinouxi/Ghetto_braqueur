extends Node
## Réglages du joueur (graphismes, commandes, contenu), sauvegardés dans user://.
##
## `apply()` pousse les valeurs vers le moteur. Les options proposées dans le
## menu sont listées dans les constantes ci-dessous.

const PATH := "user://settings.cfg"
const RENDER_SCALES: Array[float] = [0.5, 0.6, 0.75, 0.85, 1.0]
const FPS_CAPS: Array[int] = [30, 60, 120]
const MSAA_LABELS: Array[String] = ["Non", "2x", "4x"]
const DRIVE_SCHEMES: Array[String] = ["Joystick", "Boutons", "Inclinaison"]
enum DriveScheme { JOYSTICK, BUTTONS, TILT }
## Commandes de vol (J7) : un joystick (il va là où on pousse, boutons Monter
## et Descendre) ou deux (gauche : monter, descendre, tourner ; droite : pencher).
const FLY_SCHEMES: Array[String] = ["Un joystick", "Deux joysticks"]
enum FlyScheme { ONE_STICK, TWO_STICKS }
const VOLUME_STEPS: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
## Bus audio créés au démarrage (le volume de chacun est réglable).
const VEHICLE_BUS := &"Vehicules"
const MUSIC_BUS := &"Musique"
const AMBIENCE_BUS := &"Ambiance"
## Préréglages graphiques (J9) : résolution 3D, ombres, anti-aliasing. « Perso »
## dès qu'on touche à l'un des trois à la main.
## Rendu rétro (refonte « Rétro », RetroRenderer) : 3D dessinée en petit et
## agrandie en pixels nets, couleurs tramées, sommets qui tremblent.
## « Hybride » : 360 lignes, tremblement léger ; « PS1 » : 240 lignes, fort ;
## « Non » : rendu d'avant (résolution 3D, anti-aliasing).
const RETRO_LABELS: Array[String] = ["Non", "Hybride", "PS1"]
enum Retro { OFF, HYBRID, PURE }
const QUALITY_LABELS: Array[String] = ["Bas", "Moyen", "Haut", "Perso"]
enum Quality { LOW, MEDIUM, HIGH, CUSTOM }
## Version des préréglages : quand elle change, les réglages enregistrés sur un
## préréglage (pas « Perso ») le reprennent tel qu'il est maintenant.
## 2 : la lueur seulement en Haut (trop chère sur téléphone, 30 images/s).
const PRESETS_VERSION := 2
const QUALITY_PRESETS := [
	{"render_scale": 0.6, "shadows": false, "msaa": 0, "glow": false},
	{"render_scale": 0.75, "shadows": true, "msaa": 1, "glow": false},
	{"render_scale": 1.0, "shadows": true, "msaa": 1, "glow": true},
]

## Échelle de la résolution 3D interne (1.0 = résolution native de l'écran).
var render_scale: float = 0.75
## Plafond d'images par seconde.
var max_fps: int = 60
var shadows: bool = true
## 0 = désactivé, 1 = 2x, 2 = 4x.
var msaa: int = 1
var show_stats: bool = true
## Effets de sang (désactivables).
var blood: bool = true
var camera_sensitivity: float = 1.0
## Affiche les commandes tactiles même sans écran tactile (tests sur PC).
var force_touch_controls: bool = false
## Commandes tactiles de conduite (voir DriveScheme).
var drive_scheme: int = DriveScheme.JOYSTICK
## Conduite assistée (voir Vehicle.assisted) : direction dosée, dérapages
## entretenus, nez tenu dans les sauts. Non : la conduite d'avant.
var drive_assist: bool = true
## Inverse le sens de l'inclinaison (selon l'orientation du téléphone).
var tilt_invert: bool = false
## Commandes de vol (voir FlyScheme).
var fly_scheme: int = FlyScheme.ONE_STICK
## Volume des véhicules (moteur, pneus), de 0 (coupé) à 1.
var vehicle_volume: float = 0.5
## Volume général (bus Master), de 0 à 1.
var master_volume: float = 1.0
## Musique d'ambiance (J9) et bruits d'ambiance (ville, mer...), de 0 à 1.
var music_volume: float = 0.75
var ambience_volume: float = 0.75
## Préréglage graphique (voir Quality).
var quality: int = Quality.MEDIUM
## Outils de test : bouton « Debug » (menu de triche) en haut à droite.
var debug_tools: bool = true
## Lueur autour des néons, phares et feux (J9) : chère sur téléphone
## (passes en plus sur toute l'image), seulement en qualité Haute.
var glow: bool = false
## Bulles d'astuces la première fois (J9).
var tips: bool = true
## Rendu rétro (voir Retro).
var retro: int = Retro.HYBRID
## Cabines (2/6) : le morceau de l'autoradio (&"" : la musique de
## l'ambiance ; sinon une chanson de Collection.SONGS, si elle est débloquée).
var radio: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	# « -- --touch » en ligne de commande : affiche les commandes tactiles sur PC.
	if "--touch" in OS.get_cmdline_user_args():
		force_touch_controls = true
	# « -- --no-shadows » : coupe les ombres (comparaisons de rendu).
	if "--no-shadows" in OS.get_cmdline_user_args():
		shadows = false
	# « -- --retro=0|1|2 » : rendu rétro forcé (Non, Hybride, PS1), comparaisons.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--retro="):
			retro = clampi(arg.trim_prefix("--retro=").to_int(), 0, RETRO_LABELS.size() - 1)
	apply()


## Remet chaque valeur dans un intervalle valide (fichier corrompu ou ancien).
func sanitize() -> void:
	render_scale = clampf(render_scale, 0.25, 1.0)
	if max_fps not in FPS_CAPS:
		max_fps = 60
	msaa = clampi(msaa, 0, MSAA_LABELS.size() - 1)
	camera_sensitivity = clampf(camera_sensitivity, 0.2, 3.0)
	drive_scheme = clampi(drive_scheme, 0, DRIVE_SCHEMES.size() - 1)
	fly_scheme = clampi(fly_scheme, 0, FLY_SCHEMES.size() - 1)
	vehicle_volume = clampf(vehicle_volume, 0.0, 1.0)
	master_volume = clampf(master_volume, 0.0, 1.0)
	music_volume = clampf(music_volume, 0.0, 1.0)
	ambience_volume = clampf(ambience_volume, 0.0, 1.0)
	quality = clampi(quality, 0, QUALITY_LABELS.size() - 1)
	retro = clampi(retro, 0, RETRO_LABELS.size() - 1)
	if quality != Quality.CUSTOM and not matches_preset(quality):
		quality = Quality.CUSTOM


func apply() -> void:
	sanitize()
	var root := get_tree().root
	root.scaling_3d_scale = render_scale
	# FSR 1 n'existe qu'avec le rendu Forward+ ; le rendu Mobile utilise le bilinéaire.
	var fsr_available := RenderingServer.get_current_rendering_method() == "forward_plus"
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if fsr_available and render_scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	root.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][msaa]
	Engine.max_fps = max_fps
	get_tree().set_group(&"sun", &"shadow_enabled", shadows)
	set_bus_volume(VEHICLE_BUS, vehicle_volume)
	set_bus_volume(MUSIC_BUS, music_volume)
	set_bus_volume(AMBIENCE_BUS, ambience_volume)
	AudioServer.set_bus_mute(0, master_volume <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.001)))
	EventBus.settings_changed.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key: String in _keys():
		cfg.set_value("reglages", key, get(key))
	cfg.set_value("reglages", "presets_version", PRESETS_VERSION)
	var err := cfg.save(PATH)
	if err != OK:
		push_warning("Impossible de sauvegarder les réglages (%s)" % error_string(err))


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for key: String in _keys():
		var current: Variant = get(key)
		var value: Variant = cfg.get_value("reglages", key, current)
		if typeof(value) == typeof(current):
			set(key, value)
	upgrade_presets(int(cfg.get_value("reglages", "presets_version", 1)))
	sanitize()


## Réglages enregistrés avec d'anciens préréglages : on reprend le préréglage
## choisi tel qu'il est maintenant (« Perso » ne bouge pas).
func upgrade_presets(saved_version: int) -> void:
	if saved_version < PRESETS_VERSION and quality < QUALITY_PRESETS.size():
		set_quality(quality)


## Règle le volume d'un bus audio (créé s'il n'existe pas encore), de 0 à 1.
static func set_bus_volume(bus_name: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, &"Master")
	AudioServer.set_bus_mute(index, volume <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.001)))


## Texte d'un volume pour le menu.
static func volume_label(volume: float) -> String:
	return "coupé" if volume <= 0.0 else "%d %%" % roundi(volume * 100.0)


## Passe à l'option suivante d'une liste (utilisé par le menu).
static func next_in(options: Array, current: Variant) -> Variant:
	var i := options.find(current)
	return options[(i + 1) % options.size()]


func _keys() -> PackedStringArray:
	return PackedStringArray([
		"render_scale", "max_fps", "shadows", "msaa", "show_stats",
		"blood", "camera_sensitivity", "force_touch_controls",
		"drive_scheme", "drive_assist", "tilt_invert", "vehicle_volume", "fly_scheme",
		"master_volume", "quality", "debug_tools", "music_volume", "ambience_volume", "glow", "tips", "retro", "radio",
	])


## Applique un préréglage graphique (Bas, Moyen, Haut ; « Perso » ne change rien).
func set_quality(level: int) -> void:
	quality = level
	if level < QUALITY_PRESETS.size():
		var preset: Dictionary = QUALITY_PRESETS[level]
		render_scale = preset["render_scale"]
		shadows = preset["shadows"]
		msaa = preset["msaa"]
		glow = preset["glow"]


## Préréglage suivant (Bas → Moyen → Haut → Bas).
func next_quality() -> void:
	set_quality((quality + 1) % QUALITY_PRESETS.size() if quality < QUALITY_PRESETS.size() else Quality.LOW)


## Vrai si les réglages graphiques sont ceux du préréglage `level`.
func matches_preset(level: int) -> bool:
	if level >= QUALITY_PRESETS.size():
		return false
	var preset: Dictionary = QUALITY_PRESETS[level]
	return is_equal_approx(render_scale, preset["render_scale"]) and shadows == preset["shadows"] 			and msaa == preset["msaa"] and glow == preset["glow"]
