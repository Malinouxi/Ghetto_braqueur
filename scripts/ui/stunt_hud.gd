class_name StuntHud
extends Control
## Affichage du score de cascades (Bitume 1/6), au-dessus du compteur : les
## figures en cours (néon cyan) et le score « 1 240 × 3 » (jaune) ; à
## l'encaissement, les dollars en vert (« ¡ CASCADA ! +124 $ ») ; un choc :
## « ¡ CHOCADO ! » en rouge.

const FIGURE_COLOR := Color(0.3, 0.95, 1.0)
const SCORE_COLOR := Color(1.0, 0.85, 0.2)
const CASH_COLOR := UiStyle.MONEY
const BROKEN_COLOR := Color(1.0, 0.2, 0.25)
const RECORD_COLOR := Color(1.0, 0.45, 0.85)
## Le combo s'affiche à partir de tant de points (sans le multiplicateur).
const SHOW_FROM := 20.0
const RESULT_TIME := 1.6

var score: StuntScore
var _figures: Label
var _total: Label
var _result: Label
var _result_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_figures = _label(28, FIGURE_COLOR, -262, -222)
	_total = _label(44, SCORE_COLOR, -224, -164)
	_result = _label(44, CASH_COLOR, -300, -164)
	_result.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_result.modulate.a = 0.0
	_refresh()


func _label(font_size: int, color: Color, top: float, bottom: float) -> Label:
	var label := Label.new()
	var settings := LabelSettings.new()
	settings.font = UiStyle.retro_font()
	settings.font_size = font_size
	settings.font_color = color
	settings.outline_size = 8
	settings.outline_color = Color(0.1, 0.0, 0.15, 0.9)
	label.label_settings = settings
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.offset_left = -420
	label.offset_right = 420
	label.offset_top = top
	label.offset_bottom = bottom
	add_child(label)
	return label


func _process(_delta: float) -> void:
	if score == null and IslandWorld.current and IslandWorld.current.stunt_score:
		attach(IslandWorld.current.stunt_score)


func attach(s: StuntScore) -> void:
	score = s
	score.changed.connect(_refresh)
	score.cashed.connect(_on_cashed)
	score.broken.connect(_on_broken)
	_refresh()


func _refresh() -> void:
	var shown := score != null and score.multiplier > 0 and score.points >= SHOW_FROM
	_figures.visible = shown
	_total.visible = shown
	if not shown:
		return
	_figures.text = figures_text(score.live, score.last_figure)
	_total.text = total_text(int(score.points), score.multiplier)


## Les figures en cours, ou la dernière.
static func figures_text(live: Array[StringName], last: StringName) -> String:
	var names := PackedStringArray()
	for f in live:
		names.append(StuntScore.NAMES.get(f, String(f)))
	if names.is_empty() and last != &"":
		names.append(StuntScore.NAMES.get(last, String(last)))
	return "  ·  ".join(names)


static func total_text(points: int, multiplier: int) -> String:
	return "%s × %d" % [thousands(points), multiplier]


## 12345 → « 12 345 ».
static func thousands(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = " " + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out


func _on_cashed(total: int, dollars: int, record: bool) -> void:
	var text := "¡ CASCADA ! %s" % thousands(total)
	if dollars > 0:
		text = "¡ CASCADA ! +%d $" % dollars
	if record:
		text += "\nNOUVEAU RECORD !"
	_show_result(text, RECORD_COLOR if record and dollars == 0 else CASH_COLOR)


func _on_broken(_total: int) -> void:
	_show_result("¡ CHOCADO !", BROKEN_COLOR)


func _show_result(text: String, color: Color) -> void:
	_result.text = text
	_result.label_settings.font_color = color
	if _result_tween:
		_result_tween.kill()
	_result.modulate.a = 1.0
	_result_tween = create_tween()
	_result_tween.tween_interval(RESULT_TIME)
	_result_tween.tween_property(_result, "modulate:a", 0.0, 0.5)
