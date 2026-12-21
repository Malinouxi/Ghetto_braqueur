class_name ArcadePanel
extends Control
## Cabines (6/6) : les bornes de l'Arcade Galaxia (jeu en pause), ouvertes
## par « Jouer aux bornes » au comptoir quand l'arcade est à elle. Deux jeux :
## « Mouettes Invaders » (`InvadersGame`) et « Tío Racer » (`RacerGame`),
## dessinés en gros pixels dans `_screen`. Records dans
## `GameState.flags["record_arcade_<jeu>"]`, affichés aussi dans la salle.
## Tactile : flèches à gauche, Tir à droite. Clavier : flèches ou A/D, Espace,
## Échap.

const GAMES: Array[StringName] = [&"mouettes", &"racer"]
const TITLES := {&"mouettes": "MOUETTES INVADERS", &"racer": "TÍO RACER"}
const FLAG := "record_arcade_%s"
const SCREEN_SIZE := Vector2(560, 400)
const SKY := Color(0.03, 0.02, 0.08)
const GULL := Color(0.95, 0.95, 1.0)
const CANNON := Color(1.0, 0.35, 0.75)
const SHOT := Color(1.0, 0.85, 0.3)
const DROP := Color(0.85, 0.95, 0.6)
const ROAD := Color(0.16, 0.15, 0.2)
const VERGE := Color(0.1, 0.45, 0.25)
const CAR_TINTS := [Color(0.2, 0.9, 0.95), Color(1.0, 0.85, 0.3), Color(0.55, 1.0, 0.3), Color(0.75, 0.45, 1.0)]

static var current: ArcadePanel

## Jeu en cours : &"" = choix de la borne.
var game_id: StringName = &""
## Prix d'une partie (Retours 3/5) : 1 $ à la borne du trottoir, gratuit
## quand l'Arcade Galaxia est à elle.
var price := 0
var invaders: InvadersGame
var racer: RacerGame
## Dernière partie : nouveau record ?
var new_record := false
var _left := false
var _right := false
var _fire := false
var _was_paused := false
var _screen: Control
var _status: Label
var _title: Label
var _menu: VBoxContainer
var _pad: Array[Control] = []
var _scroll := 0.0
## La partie finie est comptée (écran « GAME OVER »).
var _ended := false


func _ready() -> void:
	current = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(TouchControls.BLOCKER_GROUP)
	visible = false
	add_child(UiStyle.dim(0.6))
	var panel := UiStyle.panel()
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	# Flèches à gauche (pouce gauche).
	var arrows := VBoxContainer.new()
	arrows.alignment = BoxContainer.ALIGNMENT_CENTER
	arrows.add_theme_constant_override("separation", 14)
	row.add_child(arrows)
	arrows.add_child(_hold_button("◀", -1))
	arrows.add_child(_hold_button("▶", 1))
	# L'écran au milieu.
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 6)
	row.add_child(mid)
	_title = UiStyle.neon_title("ARCADE GALAXIA", 30)
	mid.add_child(_title)
	_status = UiStyle.label("", 20, UiStyle.MONEY)
	_status.label_settings.font = UiStyle.retro_font()
	mid.add_child(_status)
	var frame := Control.new()
	frame.custom_minimum_size = SCREEN_SIZE
	mid.add_child(frame)
	_screen = Control.new()
	_screen.custom_minimum_size = SCREEN_SIZE
	_screen.clip_contents = true
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.draw.connect(_draw_screen)
	frame.add_child(_screen)
	_menu = VBoxContainer.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.add_theme_constant_override("separation", 12)
	frame.add_child(_menu)
	# Tir et sortie à droite (pouce droit).
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 14)
	row.add_child(right)
	var fire := UiStyle.button("TIR", UiStyle.GO_COLOR, 150.0)
	fire.custom_minimum_size = Vector2(150, 130)
	fire.button_down.connect(_set_fire.bind(true))
	fire.button_up.connect(_set_fire.bind(false))
	right.add_child(fire)
	_pad.append(fire)
	var quit := UiStyle.button("Quitter", UiStyle.STOP_COLOR, 150.0)
	quit.pressed.connect(_on_quit)
	right.add_child(quit)


func _exit_tree() -> void:
	if current == self:
		current = null


func _hold_button(text: String, dir: int) -> Button:
	var b := UiStyle.button(text, UiStyle.BUTTON_COLOR, 130.0)
	b.custom_minimum_size = Vector2(130, 130)
	b.add_theme_font_size_override("font_size", 44)
	b.button_down.connect(_press.bind(dir, true))
	b.button_up.connect(_press.bind(dir, false))
	_pad.append(b)
	return b


static func record(game: StringName) -> int:
	return int(GameState.flags.get(FLAG % game, 0))


## Enregistre un score ; vrai si c'est un nouveau record.
static func submit(game: StringName, score: int) -> bool:
	if score <= record(game):
		return false
	GameState.flags[FLAG % game] = score
	if Businesses.current:
		Businesses.current.refresh_board()
	return true


func open(price_per_game := 0) -> void:
	price = price_per_game
	if not visible:
		_was_paused = get_tree().paused
	visible = true
	get_tree().paused = true
	_show_menu()
	SoundKit.ui(&"cassette", -8.0)


func close() -> void:
	if not visible:
		return
	_finish()
	visible = false
	_left = false
	_right = false
	_fire = false
	get_tree().paused = _was_paused


func start(game: StringName) -> void:
	if price > 0 and not GameState.spend(price):
		_status.text = "Pas un sou : une partie, c'est %d $." % price
		SoundKit.ui(&"crac", -6.0)
		return
	game_id = game
	new_record = false
	_ended = false
	invaders = InvadersGame.new() if game == &"mouettes" else null
	racer = RacerGame.new() if game == &"racer" else null
	_title.text = TITLES[game]
	_menu.visible = false
	for b in _pad:
		b.visible = true
	_pad[_pad.size() - 1].visible = game == &"mouettes"
	_refresh_status()
	_screen.queue_redraw()


## Partie finie ou abandonnée : record éventuel.
func _finish() -> void:
	var score := current_score()
	if game_id != &"" and score > 0:
		new_record = submit(game_id, score) or new_record


func current_score() -> int:
	if invaders:
		return invaders.score
	if racer:
		return racer.score()
	return 0


func is_over() -> bool:
	return (invaders != null and invaders.over) or (racer != null and racer.over)


func _show_menu() -> void:
	game_id = &""
	invaders = null
	racer = null
	_title.text = "ARCADE GALAXIA"
	_status.text = "Une pièce, une partie : %d $." % price if price > 0 else "Choisis ta borne. C'est la maison qui paie."
	for b in _pad:
		b.visible = false
	for child in _menu.get_children():
		child.queue_free()
	for game in GAMES:
		var b := UiStyle.button("%s\nrecord : %d%s" % [TITLES[game], record(game), " · %d $" % price if price > 0 else ""], UiStyle.BUTTON_COLOR, 380.0)
		b.custom_minimum_size = Vector2(380, 86)
		b.pressed.connect(start.bind(game))
		_menu.add_child(b)
	_menu.visible = true
	_screen.queue_redraw()


func _game_over() -> void:
	_ended = true
	_finish()
	for child in _menu.get_children():
		child.queue_free()
	var said := UiStyle.label("GAME OVER\n%s%d" % ["NOUVEAU RECORD ! " if new_record else "score ", current_score()], 30,
		UiStyle.GOLD if new_record else UiStyle.NEON_PINK)
	said.label_settings.font = UiStyle.retro_font()
	_menu.add_child(said)
	var again := UiStyle.button("Rejouer (%d $)" % price if price > 0 else "Rejouer", UiStyle.GO_COLOR, 300.0)
	again.pressed.connect(start.bind(game_id))
	_menu.add_child(again)
	var back := UiStyle.button("Autre borne", UiStyle.BUTTON_COLOR, 300.0)
	back.pressed.connect(_show_menu)
	_menu.add_child(back)
	_menu.visible = true
	SoundKit.ui(&"crac", -6.0)


func _on_quit() -> void:
	if game_id != &"" and not is_over():
		_finish()
		_show_menu()
	else:
		close()


func _press(dir: int, down: bool) -> void:
	if dir < 0:
		_left = down
	else:
		_right = down
	if down and racer:
		racer.steer(dir)


func _set_fire(down: bool) -> void:
	_fire = down


func _process(delta: float) -> void:
	if not visible or game_id == &"" or _ended:
		return
	if is_over():
		_game_over()
		return
	delta = minf(delta, 0.05)
	_scroll += delta
	var move := 0.0
	if _left or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if _right or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	if invaders:
		var lives := invaders.lives
		invaders.step(delta, move, _fire or Input.is_key_pressed(KEY_SPACE))
		if invaders.lives < lives:
			SoundKit.ui(&"crac", -12.0)
	elif racer:
		racer.step(delta)
	_refresh_status()
	_screen.queue_redraw()


func _refresh_status() -> void:
	if invaders:
		_status.text = "SCORE %d   RECORD %d   VAGUE %d   %s" % [invaders.score, record(game_id), invaders.wave, "♥".repeat(maxi(invaders.lives, 0))]
	elif racer:
		_status.text = "SCORE %d   RECORD %d   %d KM/H" % [racer.score(), record(game_id), roundi(racer.speed * 160.0)]


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	if key == null:
		return
	match key.keycode:
		KEY_ESCAPE:
			_on_quit()
		KEY_LEFT, KEY_A:
			if racer:
				racer.steer(-1)
		KEY_RIGHT, KEY_D:
			if racer:
				racer.steer(1)
		KEY_ENTER, KEY_KP_ENTER:
			if is_over() or game_id == &"":
				start(game_id if game_id != &"" else GAMES[0])
		_:
			return
	get_viewport().set_input_as_handled()


func _draw_screen() -> void:
	var s := SCREEN_SIZE
	_screen.draw_rect(Rect2(Vector2.ZERO, s), SKY)
	if invaders:
		_draw_invaders(s)
	elif racer:
		_draw_racer(s)
	else:
		# Étoiles de l'écran d'attente.
		for i in 40:
			var p := Vector2(fposmod(i * 0.618, 1.0), fposmod(i * 0.377 + _scroll * 0.02, 1.0)) * s
			_screen.draw_rect(Rect2(p.floor(), Vector2(3, 3)), Color(1, 1, 1, 0.5))
	_screen.draw_rect(Rect2(Vector2.ZERO, s), UiStyle.NEON_CYAN, false, 3.0)


func _draw_invaders(s: Vector2) -> void:
	var g := invaders
	var up := fposmod(g.flap * 3.0, 1.0) < 0.5
	for i in g.alive.size():
		if g.alive[i] == 0:
			continue
		var c := g.gull_position(i) * s
		_screen.draw_rect(Rect2(c - Vector2(7, 4), Vector2(14, 8)), GULL)
		_screen.draw_rect(Rect2(c + Vector2(5, -2), Vector2(6, 3)), SHOT)
		var wing := -10.0 if up else 2.0
		_screen.draw_rect(Rect2(c + Vector2(-20, wing), Vector2(13, 4)), GULL)
		_screen.draw_rect(Rect2(c + Vector2(7, wing), Vector2(13, 4)), GULL)
	for shot in g.shots:
		_screen.draw_rect(Rect2(shot * s - Vector2(2, 8), Vector2(4, 14)), SHOT)
	for drop in g.drops:
		_screen.draw_rect(Rect2(drop * s - Vector2(4, 4), Vector2(8, 8)), DROP)
	var p := Vector2(g.player_x, InvadersGame.PLAYER_Y) * s
	if g.grace <= 0.0 or fposmod(g.grace * 8.0, 1.0) < 0.5:
		_screen.draw_rect(Rect2(p - Vector2(24, 0), Vector2(48, 14)), CANNON)
		_screen.draw_rect(Rect2(p - Vector2(5, 16), Vector2(10, 18)), CANNON)
	_screen.draw_rect(Rect2(Vector2(0, s.y * 0.97), Vector2(s.x, s.y * 0.03)), VERGE)


func _draw_racer(s: Vector2) -> void:
	var g := racer
	_screen.draw_rect(Rect2(Vector2.ZERO, s), VERGE)
	var margin := s.x * 0.06
	_screen.draw_rect(Rect2(Vector2(margin, 0), Vector2(s.x - margin * 2.0, s.y)), ROAD)
	var dash := fposmod(g.distance * s.y, 60.0)
	for l in range(1, RacerGame.LANES):
		var x := s.x * float(l) / RacerGame.LANES
		var y := dash - 60.0
		while y < s.y:
			_screen.draw_rect(Rect2(Vector2(x - 2, y), Vector2(4, 30)), Color(1, 1, 1, 0.6))
			y += 60.0
	var car := Vector2(RacerGame.CAR_HALF * 1.6 * s.x, RacerGame.CAR_LENGTH * s.y)
	for t in g.things:
		var c := Vector2(RacerGame.lane_x(int(t["lane"])), float(t["y"])) * s
		if t["peso"]:
			_screen.draw_circle(c, 11.0, SHOT)
			_screen.draw_rect(Rect2(c - Vector2(2, 7), Vector2(4, 14)), Color(0.5, 0.35, 0.05))
		else:
			_draw_car(c, car, CAR_TINTS[int(t["tint"]) % CAR_TINTS.size()])
	_draw_car(Vector2(g.player_screen_x(), RacerGame.PLAYER_Y) * s, car, CANNON)


func _draw_car(c: Vector2, size: Vector2, tint: Color) -> void:
	_screen.draw_rect(Rect2(c - size * 0.5, size), tint)
	_screen.draw_rect(Rect2(c - Vector2(size.x * 0.35, size.y * 0.25), Vector2(size.x * 0.7, size.y * 0.2)), SKY)
	for wheel in [Vector2(-0.55, -0.3), Vector2(0.45, -0.3), Vector2(-0.55, 0.2), Vector2(0.45, 0.2)]:
		_screen.draw_rect(Rect2(c + size * wheel, Vector2(size.x * 0.1, size.y * 0.18)), Color.BLACK)
