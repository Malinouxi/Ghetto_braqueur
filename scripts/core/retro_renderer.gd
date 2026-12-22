extends Node
## Rendu rétro (refonte « Rétro ») : la 3D est dessinée dans une petite image
## (360 lignes en « Hybride », 240 en « PS1 ») qui partage le monde de la
## fenêtre, puis agrandie sans flou (pixels nets) et tramée en 15 bits
## (`shaders/retro_screen.gdshader`) derrière l'interface, qui reste nette.
## La fenêtre elle-même ne dessine plus de 3D (`disable_3d`) : beaucoup moins
## de pixels à calculer pour le téléphone.
##
## La caméra de la petite image recopie, à chaque image, la caméra en cours de
## la fenêtre (héroïne, écran titre, vue d'ensemble...) : le jeu continue de
## ne connaître que celle-là (`get_viewport().get_camera_3d()`).
## Les sommets tremblent (`retro_snap`, `shaders/include/retro.gdshaderinc`).

## Lignes de la petite image, par mode (Settings.Retro) ; 0 = pleine résolution.
const HEIGHTS: Array[int] = [0, 360, 240]
## Taille d'une case de la grille du tremblement, en pixels de la petite image.
const SNAP_PIXELS: Array[float] = [0.0, 1.0, 2.0]
## Niveaux par canal moins un (tramage 15 bits).
const COLOR_LEVELS := 31.0
## Calque de l'image : derrière toute l'interface.
const LAYER := -100

var viewport: SubViewport
var camera: Camera3D
var active := false
var _layer: CanvasLayer
var _screen: TextureRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Après la caméra de l'héroïne et celle de l'écran titre (déplacées dans _process).
	process_priority = 1000
	viewport = SubViewport.new()
	viewport.name = "ImageRetro"
	viewport.world_3d = get_tree().root.find_world_3d()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(viewport)
	camera = Camera3D.new()
	camera.name = "CameraRetro"
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.add_child(camera)
	camera.make_current()
	_layer = CanvasLayer.new()
	_layer.layer = LAYER
	_layer.visible = false
	add_child(_layer)
	_screen = TextureRect.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.stretch_mode = TextureRect.STRETCH_SCALE
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.texture = viewport.get_texture()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/retro_screen.gdshader")
	_screen.material = mat
	_layer.add_child(_screen)
	EventBus.settings_changed.connect(apply_settings)
	get_tree().root.size_changed.connect(apply_settings)
	apply_settings()


func _process(_delta: float) -> void:
	if active:
		copy_camera()


## Reprend le mode rétro des réglages (appelé à chaque changement de réglage
## et quand la fenêtre change de taille).
func apply_settings() -> void:
	var mode: int = clampi(Settings.retro, 0, HEIGHTS.size() - 1)
	var root := get_tree().root
	active = HEIGHTS[mode] > 0
	root.disable_3d = active
	_layer.visible = active
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	var size := internal_size(root.size, HEIGHTS[mode])
	if active:
		viewport.size = size
		RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
		copy_camera()
	(_screen.material as ShaderMaterial).set_shader_parameter(&"levels", COLOR_LEVELS if active else 0.0)
	(_screen.material as ShaderMaterial).set_shader_parameter(&"grade", 0.0 if Settings.glow else 1.0)
	RenderingServer.global_shader_parameter_set(&"retro_snap", snap_grid(size, SNAP_PIXELS[mode]) if active else Vector2.ZERO)
	# Ombres en disques sous les gens et les véhicules (étape 4).
	BlobShadow.set_enabled(get_tree(), active)


## Taille de la petite image pour une fenêtre et un nombre de lignes : même
## forme que la fenêtre, jamais plus grande qu'elle.
static func internal_size(window: Vector2i, lines: int) -> Vector2i:
	if lines <= 0 or window.y <= 0 or window.x <= 0:
		return window
	var h := mini(lines, window.y)
	return Vector2i(maxi(roundi(float(h) * window.x / window.y), 1), h)


## Grille du tremblement (cases par demi-écran) pour une image et une taille
## de case en pixels ; zéro = pas de tremblement.
static func snap_grid(size: Vector2i, pixels: float) -> Vector2:
	if pixels <= 0.0:
		return Vector2.ZERO
	return Vector2(size) * 0.5 / pixels


## Recopie la caméra en cours de la fenêtre dans la petite image.
func copy_camera() -> void:
	var source := get_tree().root.get_camera_3d()
	if source == null or not source.is_inside_tree():
		return
	camera.global_transform = source.global_transform
	camera.projection = source.projection
	camera.fov = source.fov
	camera.size = source.size
	camera.near = source.near
	camera.far = source.far
	camera.keep_aspect = source.keep_aspect
	camera.h_offset = source.h_offset
	camera.v_offset = source.v_offset
	camera.frustum_offset = source.frustum_offset
	camera.cull_mask = source.cull_mask
	camera.environment = source.environment
	camera.attributes = source.attributes


## Viewports qui dessinent de la 3D (mesures : temps GPU, rendu).
func render_viewports() -> Array[RID]:
	var list: Array[RID] = [get_tree().root.get_viewport_rid()]
	if active:
		list.append(viewport.get_viewport_rid())
	return list


## Texte court pour les statistiques (« rétro 800×360 »).
func describe() -> String:
	return "rétro %d×%d" % [viewport.size.x, viewport.size.y] if active else "3D %d %%" % roundi(Settings.render_scale * 100.0)
