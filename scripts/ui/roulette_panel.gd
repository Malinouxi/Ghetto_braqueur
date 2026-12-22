class_name RoulettePanel
extends Control
## Acte 4 (1/6) : la roulette du *Flamant Rose* (jeu en pause) : une mise, une
## case, « Lancer ». La roue et la bille à gauche, le tapis à droite. Règles et
## argent dans `RouletteGame` : la mise est payée et le numéro tiré au lancer,
## le gain versé quand la bille s'arrête (ou si l'on quitte avant).

const SPIN_TIME := 3.6
const WHEEL_SIZE := 300.0
const CELL := Vector2(49, 50)
const RED := Color(0.78, 0.1, 0.13)
const BLACK := Color(0.2, 0.19, 0.24)
const GREEN := Color(0.07, 0.45, 0.22)
const CROUPIER := {
	true: ["« Le %d. La dame sourit, le Don moins. »", "« %d ! La maison vous félicite. Les dents serrées. »"],
	false: ["« Le %d. La maison vous remercie. »", "« %d. Dommage. Le bar est à gauche. »", "« Le %d. C'est un beau numéro. Pour nous. »"],
}

static var current: RoulettePanel

var rng := RandomNumberGenerator.new()
var bet: StringName = &"rouge"
var stake := RouletteGame.STAKES[0]
## Lancer en cours : numéro tiré, mise et case figées ; −1 : la roue attend.
var drawn := -1
var last := -1
var history: Array[int] = []
var _spin := 0.0
var _spin_bet: StringName
var _spin_stake := 0
var _angle := 0.0
var _was_paused := false
var _wheel: Control
var _said: Label
var _status: Label
var _choice: Label
var _go: Button
var _bets := {}
var _stakes := {}


func _ready() -> void:
	current = self
	rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(TouchControls.BLOCKER_GROUP)
	visible = false
	# Par-dessus les astuces et les messages du HUD.
	z_index = 20
	add_child(UiStyle.dim(0.6))
	var panel := UiStyle.panel()
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	panel.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	left.add_child(UiStyle.neon_title("LE FLAMANT ROSE", 28))
	_wheel = Control.new()
	_wheel.custom_minimum_size = Vector2(WHEEL_SIZE, WHEEL_SIZE)
	_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wheel.draw.connect(_draw_wheel)
	left.add_child(_wheel)
	_said = UiStyle.label("", 18)
	_said.custom_minimum_size = Vector2(WHEEL_SIZE, 76)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_said)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	row.add_child(right)
	_status = UiStyle.label("", 20, UiStyle.MONEY)
	right.add_child(_status)
	right.add_child(_build_table())
	right.add_child(_bet_row([&"douzaine_1", &"douzaine_2", &"douzaine_3"]))
	right.add_child(_bet_row([&"manque", &"pair", &"rouge", &"noir", &"impair", &"passe"]))
	var stakes := HBoxContainer.new()
	stakes.add_theme_constant_override("separation", 6)
	right.add_child(stakes)
	for s in RouletteGame.STAKES:
		var b := UiStyle.button("%d $" % s, UiStyle.BUTTON_COLOR, 0.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(choose_stake.bind(s))
		stakes.add_child(b)
		_stakes[s] = b
	_choice = UiStyle.label("", 20, UiStyle.GOLD)
	right.add_child(_choice)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	right.add_child(foot)
	_go = UiStyle.button("LANCER", UiStyle.GO_COLOR, 0.0)
	_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_go.size_flags_stretch_ratio = 2.0
	_go.pressed.connect(spin)
	foot.add_child(_go)
	var quit := UiStyle.button("Quitter la table", UiStyle.STOP_COLOR, 0.0)
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(close)
	foot.add_child(quit)


func _exit_tree() -> void:
	if current == self:
		current = null


static func color_of(n: int) -> Color:
	if n == 0:
		return GREEN
	return RED if RouletteGame.is_red(n) else BLACK


## Le tapis : le zéro, puis douze colonnes de trois.
func _build_table() -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	var zero := _cell(0)
	zero.size_flags_vertical = Control.SIZE_FILL
	box.add_child(zero)
	var grid := GridContainer.new()
	grid.columns = 12
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	box.add_child(grid)
	for line in 3:
		for col in 12:
			grid.add_child(_cell(col * 3 + 3 - line))
	return box


func _cell(n: int) -> Button:
	var b := UiStyle.button(str(n), color_of(n), CELL.x)
	b.custom_minimum_size = CELL
	b.pressed.connect(choose.bind(StringName("n%d" % n)))
	_bets[StringName("n%d" % n)] = b
	return b


func _bet_row(ids: Array[StringName]) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	for id in ids:
		var tint := UiStyle.BUTTON_COLOR
		if id == &"rouge":
			tint = RED
		elif id == &"noir":
			tint = BLACK
		var b := UiStyle.button(RouletteGame.label_of(id), tint, 0.0)
		b.custom_minimum_size = Vector2(0, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(choose.bind(id))
		_bets[id] = b
		box.add_child(b)
	return box


func open() -> void:
	if not visible:
		_was_paused = get_tree().paused
	visible = true
	get_tree().paused = true
	_said.text = "« Faites vos jeux. La maison paie jusqu'à %d $ par jour, après elle boude. »" % RouletteGame.DAILY_CAP
	_refresh()


func close() -> void:
	if not visible:
		return
	if drawn >= 0:
		_stop()
	visible = false
	get_tree().paused = _was_paused


func choose(id: StringName) -> void:
	bet = id
	_refresh()


func choose_stake(s: int) -> void:
	stake = s
	_refresh()


func spin() -> void:
	if drawn >= 0:
		return
	var refused := RouletteGame.refusal(bet, stake)
	if not refused.is_empty():
		_said.text = refused
		SoundKit.ui(&"crac", -8.0)
		return
	RouletteGame.place(bet, stake)
	_spin_bet = bet
	_spin_stake = stake
	drawn = rng.randi_range(0, 36)
	_spin = SPIN_TIME
	_said.text = "« Rien ne va plus ! »"
	_refresh()


## La bille s'arrête : gain versé, annonce du croupier.
func _stop() -> void:
	var n := drawn
	drawn = -1
	_spin = 0.0
	last = n
	history.push_front(n)
	if history.size() > 8:
		history.pop_back()
	var won := RouletteGame.wins(_spin_bet, n)
	var back := RouletteGame.settle(_spin_bet, _spin_stake, n)
	var lines: Array = CROUPIER[won]
	_said.text = String(lines[rng.randi() % lines.size()]) % n
	if won:
		_said.text += "\n+%d $" % (back - _spin_stake)
		if back < _spin_stake * (RouletteGame.payout_of(_spin_bet) + 1):
			_said.text += " (plafond du jour)"
	SoundKit.ui(&"caisse" if won else &"crac", -6.0)
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	if drawn >= 0:
		_spin -= delta
		_angle += delta * (1.0 + 3.0 * clampf(_spin / SPIN_TIME, 0.0, 1.0))
		if _spin <= 0.0:
			_stop()
	else:
		_angle += delta * 0.25
	_wheel.queue_redraw()


func _refresh() -> void:
	_status.text = "En poche : %d $     Aujourd'hui : %+d $" % [GameState.money, RouletteGame.net_today()]
	_choice.text = "%d $ sur « %s » (%d pour 1)" % [stake, RouletteGame.label_of(bet), RouletteGame.payout_of(bet)]
	for id: StringName in _bets:
		(_bets[id] as Button).modulate = Color.WHITE if id == bet else Color(0.72, 0.72, 0.72)
		(_bets[id] as Button).add_theme_color_override("font_color", UiStyle.GOLD if id == bet else Color.WHITE)
	for s: int in _stakes:
		(_stakes[s] as Button).modulate = Color(1.5, 1.3, 0.8) if s == stake else Color.WHITE
	_go.disabled = drawn >= 0


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_ESCAPE:
			close()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			spin()
		_:
			return
	get_viewport().set_input_as_handled()


func _draw_wheel() -> void:
	var c := Vector2.ONE * WHEEL_SIZE * 0.5
	var r := WHEEL_SIZE * 0.5 - 4.0
	_wheel.draw_circle(c, r, Color(0.32, 0.17, 0.08))
	var count := RouletteGame.WHEEL.size()
	var font := ThemeDB.fallback_font
	for k in count:
		var a0 := _angle + TAU * (k - 0.5) / count
		var a1 := _angle + TAU * (k + 0.5) / count
		var u := Vector2.from_angle(a0)
		var v := Vector2.from_angle(a1)
		_wheel.draw_colored_polygon(PackedVector2Array([c + u * r * 0.62, c + u * r * 0.9, c + v * r * 0.9, c + v * r * 0.62]), color_of(RouletteGame.WHEEL[k]))
		var a := (a0 + a1) * 0.5
		_wheel.draw_set_transform(c + Vector2.from_angle(a) * r * 0.79, a + PI * 0.5)
		_wheel.draw_string(font, Vector2(-12, 5), str(RouletteGame.WHEEL[k]), HORIZONTAL_ALIGNMENT_CENTER, 24, 13, Color.WHITE)
		_wheel.draw_set_transform(Vector2.ZERO)
	_wheel.draw_circle(c, r * 0.6, Color(0.45, 0.26, 0.12))
	_wheel.draw_circle(c, r * 0.34, UiStyle.GOLD.darkened(0.25))
	for k in 4:
		_wheel.draw_line(c, c + Vector2.from_angle(_angle + k * PI * 0.5) * r * 0.5, UiStyle.GOLD, 5.0)
	# La bille : en vol elle tourne à l'envers et se pose sur le numéro tiré.
	var n := drawn if drawn >= 0 else last
	if n >= 0:
		var left := clampf(_spin / SPIN_TIME, 0.0, 1.0) if drawn >= 0 else 0.0
		var slot := _angle + TAU * RouletteGame.WHEEL.find(n) / count
		var ball := c + Vector2.from_angle(slot - left * left * 26.0) * r * lerpf(0.67, 0.95, smoothstep(0.1, 0.5, left))
		_wheel.draw_circle(ball, 7.0, Color.WHITE)
	# Au milieu, le dernier numéro.
	if last >= 0 and drawn < 0:
		_wheel.draw_circle(c, 30.0, color_of(last))
		_wheel.draw_string(UiStyle.retro_font(), c + Vector2(-30, 12), str(last), HORIZONTAL_ALIGNMENT_CENTER, 60, 34, Color.WHITE)
	# Les derniers tirages, en haut à gauche.
	for i in history.size():
		var p := Vector2(12, 12 + i * 26.0)
		_wheel.draw_rect(Rect2(p - Vector2(12, 12), Vector2(24, 24)), Color(color_of(history[i]), 0.9))
		_wheel.draw_string(font, p + Vector2(-12, 5), str(history[i]), HORIZONTAL_ALIGNMENT_CENTER, 24, 13, Color.WHITE)
