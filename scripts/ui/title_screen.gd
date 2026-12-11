class_name TitleScreen
extends CanvasLayer
## Écran titre (J9), par-dessus l'île chargée : une caméra tourne lentement
## au-dessus de l'héroïne pendant que la ville vit, le titre en néon et les
## boutons Continuer (ou Jouer), Nouvelle partie (confirmée si une partie
## existe), Réglages, Quitter. Montré au lancement (sans argument en ligne de
## commande) et depuis la pause (« Écran titre »). Le HUD et l'héroïne sont
## mis de côté tant qu'il est ouvert.

signal play_pressed
signal new_game_pressed

## Tour de caméra (s), rayon et hauteur (m) autour de l'héroïne.
const ORBIT_TIME := 90.0
const ORBIT_RADIUS := 70.0
const ORBIT_HEIGHT := 38.0

var has_save := false
var camera: Camera3D
var settings: SettingsPanel
var _center := Vector3.ZERO
var _angle := 0.0
var _main: Control
var _confirm: Control
var _play: Button
var _new: Button


## Au lancement : seulement en vrai jeu (pas de capture, de test, d'argument),
## ou avec --titre (captures).
static func wanted_at_launch() -> bool:
	var args := OS.get_cmdline_user_args()
	if args.has("--titre"):
		return true
	return args.is_empty() and DisplayServer.get_name() != "headless"


## Version du jeu (réglages du projet), affichée en bas à droite.
static func version_text() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "?"))


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# Un voile en bas, pour lire les boutons sur la ville.
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.08, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(shade)

	_main = VBoxContainer.new()
	_main.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_main.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_main.grow_vertical = Control.GROW_DIRECTION_BOTH
	_main.add_theme_constant_override("separation", 12)
	root.add_child(_main)
	_main.add_child(UiStyle.neon_title("GHETTO BRAQUEUR", 76))
	_main.add_child(UiStyle.label("Puerto Ghetto · 1980 · L'île est à vous (à crédit)", 24, Color(1.0, 0.8, 0.5)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	_main.add_child(gap)
	_play = UiStyle.button("Jouer", UiStyle.GO_COLOR, 460.0)
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play.pressed.connect(_on_play)
	_main.add_child(_play)
	_new = UiStyle.button("Nouvelle partie", UiStyle.BUTTON_COLOR, 460.0)
	_new.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_new.pressed.connect(_on_new)
	_main.add_child(_new)
	var tune := UiStyle.button("Réglages", UiStyle.BUTTON_COLOR, 460.0)
	tune.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tune.pressed.connect(_on_settings)
	_main.add_child(tune)
	var quit := UiStyle.button("Quitter", UiStyle.STOP_COLOR, 460.0)
	quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	quit.pressed.connect(func() -> void: get_tree().quit())
	_main.add_child(quit)

	_confirm = UiStyle.panel()
	_confirm.visible = false
	var version := UiStyle.label("v" + version_text(), 18, Color(1, 1, 1, 0.55))
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -160
	version.offset_top = -40
	version.offset_right = -16
	version.offset_bottom = -12
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(version)
	root.add_child(_confirm)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_confirm.add_child(box)
	box.add_child(UiStyle.label("Effacer la partie en cours ?", 30, Color.WHITE))
	box.add_child(UiStyle.label("Marisol repart de zéro : 60 $, une dette, pas d'amis.", 20, Color(1.0, 0.85, 0.55)))
	var yes := UiStyle.button("Oui, tout effacer", UiStyle.STOP_COLOR)
	yes.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	yes.pressed.connect(_start_new)
	box.add_child(yes)
	var no := UiStyle.button("Non, garder ma partie", UiStyle.GO_COLOR)
	no.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	no.pressed.connect(func() -> void:
		_confirm.visible = false
		_main.visible = true)
	box.add_child(no)

	settings = SettingsPanel.new()
	settings.name = "Reglages"
	root.add_child(settings)
	settings.closed.connect(func() -> void: _main.visible = true)


## Montre l'écran titre autour de `center` (l'héroïne).
func show_over(world: Node3D, center: Vector3, saved: bool) -> void:
	has_save = saved
	_center = center
	_play.text = "Continuer (jour %d · %d $)" % [GameState.day, GameState.money] if saved else "Jouer"
	_new.visible = saved
	_main.visible = true
	_confirm.visible = false
	settings.visible = false
	if camera == null:
		camera = Camera3D.new()
		camera.name = "CameraTitre"
		camera.far = 3000.0
		camera.process_mode = Node.PROCESS_MODE_ALWAYS
		world.add_child(camera)
	_angle = 0.0
	_place_camera()
	camera.make_current()
	visible = true


func is_open() -> bool:
	return visible


func _process(delta: float) -> void:
	if not visible or camera == null:
		return
	_angle += delta * TAU / ORBIT_TIME
	_place_camera()


func _place_camera() -> void:
	var at := _center + Vector3(sin(_angle), 0.0, cos(_angle)) * ORBIT_RADIUS + Vector3.UP * ORBIT_HEIGHT
	camera.global_position = at
	camera.look_at(_center + Vector3.UP * 4.0)


func close() -> void:
	visible = false
	if camera:
		camera.queue_free()
		camera = null


func _on_play() -> void:
	close()
	play_pressed.emit()


func _on_new() -> void:
	_main.visible = false
	_confirm.visible = true


func _start_new() -> void:
	close()
	new_game_pressed.emit()


func _on_settings() -> void:
	_main.visible = false
	settings.open()
