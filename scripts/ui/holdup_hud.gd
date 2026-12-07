class_name HoldupHud
extends Control
## Le braquage express en cours, en haut au centre (sous les étoiles) : la
## jauge d'intimidation (repère : en dessous, il lorgne l'alarme), le sac et
## ce qu'il contient, et ce qu'il faut faire.

const SIZE := Vector2(340.0, 112.0)
const BAR := Vector2(300.0, 16.0)
const BACK := Color(0.05, 0.02, 0.06, 0.72)
const EMPTY := Color(1.0, 1.0, 1.0, 0.16)
const SCARED := Color(1.0, 0.55, 0.12)
const CALM := Color(0.95, 0.15, 0.15)
const CASH := Color(0.35, 0.95, 0.45)
const TEXT := Color(1.0, 0.95, 0.85)
const WARN := Color(1.0, 0.35, 0.3)

var _title: Label
var _bag: Label
var _status: Label
var _time := 0.0


func _ready() -> void:
	name = "Braquage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = 118.0
	offset_bottom = 118.0 + SIZE.y
	_title = _label(Vector2(0.0, 2.0), 20, TEXT)
	_title.text = "BRAQUAGE : intimidation"
	_bag = _label(Vector2(0.0, 44.0), 18, CASH)
	_status = _label(Vector2(0.0, 84.0), 18, TEXT)
	visible = false


func _label(at: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = at
	label.size = Vector2(SIZE.x, 24.0)
	var ls := LabelSettings.new()
	ls.font_size = font_size
	ls.font_color = color
	ls.outline_size = 6
	ls.outline_color = Color(0, 0, 0, 0.9)
	label.label_settings = ls
	add_child(label)
	return label


func _process(delta: float) -> void:
	_time += delta
	var site := ShopSite.robbing
	visible = site != null and site.holdup.is_active()
	if not visible:
		return
	var h := site.holdup
	_bag.text = bag_text(h)
	_status.text = status_text(h)
	var warn := h.is_nervous()
	_status.label_settings.font_color = WARN if warn and sin(_time * 12.0) > -0.3 else TEXT
	queue_redraw()


## « Sac : 84 $ / 220 $ ».
static func bag_text(h: Holdup) -> String:
	return "Sac : %d $ / %d $" % [h.loot(), h.cash]


## Ce qu'il faut faire, en une ligne.
static func status_text(h: Holdup) -> String:
	if h.is_nervous():
		return "Il lorgne le bouton d'alarme !"
	if not h.is_aimed():
		return "Vise-le, sinon il sonne l'alarme !"
	return "Crie ou tire en l'air : plus vite !"


func _draw() -> void:
	var site := ShopSite.robbing
	if site == null:
		return
	var h := site.holdup
	draw_rect(Rect2(Vector2.ZERO, SIZE), BACK)
	var x := (SIZE.x - BAR.x) * 0.5
	# Intimidation : du rouge (calme, dangereux) à l'orange (terrifié).
	var bar := Rect2(Vector2(x, 28.0), BAR)
	draw_rect(bar, EMPTY)
	draw_rect(Rect2(bar.position, Vector2(BAR.x * h.intimidation, BAR.y)), CALM.lerp(SCARED, h.intimidation))
	var mark := bar.position.x + BAR.x * Holdup.NERVOUS
	draw_line(Vector2(mark, bar.position.y - 3.0), Vector2(mark, bar.end.y + 3.0), Color.WHITE, 2.0)
	# Le sac.
	var sack := Rect2(Vector2(x, 68.0), Vector2(BAR.x, 10.0))
	draw_rect(sack, EMPTY)
	draw_rect(Rect2(sack.position, Vector2(BAR.x * h.bag, sack.size.y)), CASH)
