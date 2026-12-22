class_name PuttHud
extends Control
## La jauge du putt (Acte 4, 3/6), en haut au centre : la puissance va et
## vient, la zone verte est la bonne, le petit drapeau marque le trou.

const SIZE := Vector2(460.0, 76.0)
const BAR := Rect2(24.0, 40.0, 412.0, 24.0)
const BACK := Color(0.05, 0.02, 0.06, 0.72)
const EMPTY := Color(1.0, 1.0, 1.0, 0.16)
const GOOD := Color(0.25, 0.9, 0.35)
const CURSOR := Color(1.0, 0.95, 0.85)
const FLAG := Color(1.0, 0.3, 0.55)

var _title: Label


func _ready() -> void:
	name = "Putt"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = 205.0
	offset_bottom = 205.0 + SIZE.y
	_title = Label.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size = Vector2(SIZE.x, 24.0)
	_title.add_theme_font_size_override(&"font_size", 20)
	add_child(_title)
	visible = false


## La partie en cours, quand c'est à elle de jouer (sinon null).
static func putting() -> GolfRound:
	var m := Missions.current
	if m == null or not m.is_running():
		return null
	var step := m.run.current() as StepGolf
	var r := step.round_of(m.run) if step else null
	return r if r and r.can_putt() else null


func _process(_delta: float) -> void:
	var r := putting()
	visible = r != null
	if visible:
		_title.text = "TROU À %d M : FORCE DU PUTT" % roundi(r.her_distance())
		queue_redraw()


func _draw() -> void:
	var r := putting()
	if r == null:
		return
	draw_rect(Rect2(Vector2.ZERO, SIZE), BACK)
	draw_rect(BAR, EMPTY)
	var zone := GolfRound.sweet_spot(r.her_distance())
	draw_rect(Rect2(BAR.position.x + BAR.size.x * zone.x, BAR.position.y, BAR.size.x * (zone.y - zone.x), BAR.size.y), GOOD)
	var pole := BAR.position.x + BAR.size.x * r.her_distance() / GolfRound.MAX_ROLL
	draw_line(Vector2(pole, BAR.position.y - 6.0), Vector2(pole, BAR.end.y), CURSOR, 2.0)
	draw_rect(Rect2(pole, BAR.position.y - 6.0, 10.0, 7.0), FLAG)
	draw_rect(Rect2(BAR.position.x + BAR.size.x * r.power() - 3.0, BAR.position.y - 4.0, 6.0, BAR.size.y + 8.0), CURSOR)
