class_name Hideout
extends Node3D
## La planque : le studio de Chucho, au-dessus de la laverie (LandmarkModel
## PLANQUE). Devant la porte, le bouton Action devient « Dormir » : l'écran
## passe au noir, le temps avance (jusqu'au matin la nuit, six heures le
## jour), la vie remonte, et la partie est sauvegardée (SaveGame).
##
## Pas question de dormir avec la police aux trousses.

const HINT := "Dormir (et sauvegarder)"
## Distance à la porte pour pouvoir dormir (m).
const RANGE := 2.4
## Réveil du matin, et sieste de la journée (h).
const MORNING := 8.0
const NAP := 6.0
const FADE := 0.5
const HOLD := 1.8
const WAKE_LINES: Array[String] = [
	"Chucho ronfle comme un hors-bord. Tu as quand même dormi.",
	"Réveillée par l'essorage de la laverie. Il est %s.",
	"Chucho a mangé tes céréales. Encore.",
	"Rêve étrange : Capitaine Morue te réclamait des intérêts sur tes rêves.",
]

static var current: Hideout

var world: IslandWorld
## Devant la porte, face à la rue (repère monde).
var exit_transform := Transform3D.IDENTITY
## Porte (repère monde), là où l'on peut dormir.
var door := Vector3.ZERO
var sleeping := false

var _layer: CanvasLayer
var _black: ColorRect
var _label: Label
var _rng := RandomNumberGenerator.new()


## `svc` : le bâtiment de la planque placé par le générateur.
func setup(svc: IslandMap.Service) -> void:
	exit_transform = svc.exit_transform()
	door = svc.transform() * LandmarkModel.door_local(svc.kind)
	door.y = svc.exit.y


func _ready() -> void:
	current = self
	_rng.randomize()
	_layer = CanvasLayer.new()
	_layer.layer = 40
	_layer.visible = false
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color(0.02, 0.01, 0.04)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_black)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 34)
	_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.6))
	_black.add_child(_label)


func _exit_tree() -> void:
	if current == self:
		current = null


## L'héroïne est devant la porte.
func is_near(at: Vector3) -> bool:
	return Vector2(at.x - door.x, at.z - door.z).length() < RANGE and absf(at.y - door.y) < 2.5


## Pourquoi on ne peut pas dormir maintenant (vide : on peut).
static func refusal() -> String:
	if GameState.wanted.stars > 0:
		return "Dormir avec les flics aux trousses ? Sème-les d'abord !"
	return ""


## Heure du réveil et jours passés, pour un coucher à `hour`.
## La nuit (20 h à 5 h) : réveil à 8 h. Le jour : une sieste de six heures.
static func wake_time(hour: float) -> Vector2:
	if hour >= 20.0:
		return Vector2(MORNING, 1.0)
	if hour < 5.0:
		return Vector2(MORNING, 0.0)
	var wake := hour + NAP
	return Vector2(fmod(wake, 24.0), 1.0 if wake >= 24.0 else 0.0)


## Dort : fondu au noir, temps qui passe, vie pleine, sauvegarde, réveil
## devant la porte.
func sleep() -> void:
	if sleeping:
		return
	var reason := refusal()
	if not reason.is_empty():
		EventBus.toast_requested.emit(reason)
		return
	sleeping = true
	var player := world.player if world else null
	if player:
		player.process_mode = Node.PROCESS_MODE_DISABLED
	_layer.visible = true
	_label.text = "Zzz..."
	_black.modulate.a = 0.0
	await create_tween().tween_property(_black, "modulate:a", 1.0, FADE).finished
	var saved := rest()
	# Au lit dans le studio (Interiors), elle s'y réveille.
	if player and not Interiors.inside:
		player.respawn_at(exit_transform)
	var line := WAKE_LINES[_rng.randi() % WAKE_LINES.size()]
	if line.contains("%s"):
		line = line % DayNight.format_hour(world.day_night.hour if world else MORNING)
	_label.text = "Jour %d · %s\n\n%s\n\n%s" % [GameState.day,
			DayNight.format_hour(world.day_night.hour if world else MORNING), line,
			"Partie sauvegardée." if saved else "Échec de la sauvegarde !"]
	await get_tree().create_timer(HOLD).timeout
	await create_tween().tween_property(_black, "modulate:a", 0.0, FADE).finished
	_layer.visible = false
	if player:
		player.process_mode = Node.PROCESS_MODE_INHERIT
	sleeping = false


## Le temps passe, la vie remonte, on sauvegarde. Renvoie vrai si la
## sauvegarde a réussi.
func rest() -> bool:
	var hour := world.day_night.hour if world else 12.0
	var wake := wake_time(hour)
	GameState.day += int(wake.y)
	if world:
		world.day_night.set_hour(wake.x)
	GameState.heal(GameState.MAX_HEALTH)
	# La part des quartiers (Les Affaires 3/6), mise de côté par Chucho.
	var share := Turf.collect()
	if share > 0:
		EventBus.toast_requested.emit("Chucho a mis de côté ta part des quartiers : +%d $." % share)
	var saved := SaveGame.save(wake.x)
	EventBus.game_saved.emit(saved)
	return saved
