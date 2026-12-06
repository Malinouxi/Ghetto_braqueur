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
## Inverse le sens de l'inclinaison (selon l'orientation du téléphone).
var tilt_invert: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	# « -- --touch » en ligne de commande : affiche les commandes tactiles sur PC.
	if "--touch" in OS.get_cmdline_user_args():
		force_touch_controls = true
	apply()


## Remet chaque valeur dans un intervalle valide (fichier corrompu ou ancien).
func sanitize() -> void:
	render_scale = clampf(render_scale, 0.25, 1.0)
	if max_fps not in FPS_CAPS:
		max_fps = 60
	msaa = clampi(msaa, 0, MSAA_LABELS.size() - 1)
	camera_sensitivity = clampf(camera_sensitivity, 0.2, 3.0)
	drive_scheme = clampi(drive_scheme, 0, DRIVE_SCHEMES.size() - 1)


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
	EventBus.settings_changed.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key: String in _keys():
		cfg.set_value("reglages", key, get(key))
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
	sanitize()


## Passe à l'option suivante d'une liste (utilisé par le menu).
static func next_in(options: Array, current: Variant) -> Variant:
	var i := options.find(current)
	return options[(i + 1) % options.size()]


func _keys() -> PackedStringArray:
	return PackedStringArray([
		"render_scale", "max_fps", "shadows", "msaa", "show_stats",
		"blood", "camera_sensitivity", "force_touch_controls",
		"drive_scheme", "tilt_invert",
	])
