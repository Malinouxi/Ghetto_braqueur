class_name WantedHud
extends Control
## Étoiles de recherche, en haut au centre de l'écran, et ce qu'il faut faire
## pour semer la police : sortir de la zone de recherche, puis rester cachée
## quelques secondes. Les étoiles clignotent quand la police ne la voit pas, et
## la dernière gagnée grossit un instant. Un policier la tient : jauge des
## menottes (il faut s'arracher avant qu'elle soit pleine).
## Refonte « Rétro » : étoiles éteintes au contour cyan, étoiles gagnées qui
## passent du rose au bleu comme un gyrophare.

const STAR_RADIUS := 21.0
const GAP := 50.0
const ON := UiStyle.NEON_PINK
const ON_ALT := Color(0.25, 0.55, 1.0)
## Changements de couleur par seconde (gyrophare).
const FLASH_RATE := 3.0
const OFF := Color(0.0, 0.0, 0.0, 0.18)
const OUTLINE := Color(0.08, 0.03, 0.06, 0.95)
const OFF_OUTLINE := Color(UiStyle.NEON_CYAN, 0.6)
const TEXT := Color(1.0, 0.95, 0.85)
const CUFFS := Color(0.35, 0.6, 1.0)
const BAR_SIZE := Vector2(240.0, 12.0)

var _label: Label
var _pop := 0.0
var _time := 0.0


func _ready() -> void:
	name = "Etoiles"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_left = -170.0
	offset_right = 170.0
	offset_top = 6.0
	offset_bottom = 110.0
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-60.0, 54.0)
	_label.size = Vector2(460.0, 30.0)
	var ls := LabelSettings.new()
	ls.font_size = 20
	ls.font_color = TEXT
	ls.outline_size = 6
	ls.outline_color = Color(0, 0, 0, 0.9)
	_label.label_settings = ls
	add_child(_label)
	GameState.wanted.stars_changed.connect(_on_stars_changed)
	_refresh()


func _on_stars_changed(stars: int, previous: int) -> void:
	if stars > previous:
		_pop = 1.0


func _process(delta: float) -> void:
	_time += delta
	_pop = maxf(_pop - delta * 2.0, 0.0)
	_refresh()


func _refresh() -> void:
	var wanted := GameState.wanted
	visible = wanted.stars > 0
	if visible:
		var units := _units()
		_label.text = status_text(wanted, _arrest_progress(), units != null and units.heroine_in_vehicle())
		queue_redraw()


func _units() -> PoliceUnits:
	var world := IslandWorld.current
	if world == null or world.police == null:
		return null
	return world.police.units


## Progression des menottes (0 à 1).
func _arrest_progress() -> float:
	var units := _units()
	return units.arrest_progress() if units else 0.0


## Ce qu'il faut faire, en une ligne.
static func status_text(wanted: Wanted, arrest := 0.0, in_car := false) -> String:
	if wanted.stars <= 0:
		return ""
	if arrest > 0.0:
		return "On t'arrache de ta voiture ! Fonce !" if in_car else "Menottes ! Dégage-toi !"
	if wanted.seen:
		return "Repérée !"
	if wanted.outside:
		return "Planque-toi encore %d s" % ceili(wanted.time_left())
	return "Sors de la zone de recherche"


func _draw() -> void:
	var wanted := GameState.wanted
	# Clignote quand la police ne la voit pas.
	var dim := not wanted.seen and sin(_time * 7.0) < -0.35
	for i in Wanted.MAX_STARS:
		var c := Vector2(size.x * 0.5 + (i - 2) * GAP, STAR_RADIUS + 6.0)
		var active := i < wanted.stars
		var r := STAR_RADIUS
		if active and i == wanted.stars - 1:
			r *= 1.0 + 0.6 * _pop
		if not active:
			draw_polyline(_closed(star_points(c, r)), OFF_OUTLINE, 2.0, true)
			draw_colored_polygon(star_points(c, r), OFF)
			continue
		var alpha := 0.35 if dim else 1.0
		draw_colored_polygon(star_points(c, r + 3.5), Color(OUTLINE, OUTLINE.a * alpha))
		draw_colored_polygon(star_points(c, r), Color(star_color(_time, i), alpha))
	var arrest := _arrest_progress()
	if arrest > 0.0:
		var bar := Rect2(Vector2((size.x - BAR_SIZE.x) * 0.5, 88.0), BAR_SIZE)
		draw_rect(bar.grow(3.0), OUTLINE)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * arrest, bar.size.y)), CUFFS)


## Couleur d'une étoile gagnée : rose et bleu en alternance, une étoile sur
## deux décalée (gyrophare).
static func star_color(time: float, index: int) -> Color:
	return ON if (int(time * FLASH_RATE) + index) % 2 == 0 else ON_ALT


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	pts.append(pts[0])
	return pts


## Étoile à cinq branches, pointe en haut.
static func star_points(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + k * PI / 5.0
		var r := radius if k % 2 == 0 else radius * 0.45
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts
