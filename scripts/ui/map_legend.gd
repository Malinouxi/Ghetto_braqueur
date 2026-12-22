class_name MapLegend
extends Control
## Légende de la carte plein écran (Retours 1/5) : chaque icône de la carte
## avec ce qu'elle veut dire, sur deux colonnes, dans un panneau sombre à
## droite. Ouverte et fermée par le bouton « Légende » de la carte.

const ROW := 34.0
const COLUMN := 250.0
const PAD := 14.0
const ICON_X := 22.0
const TEXT_SIZE := 17
const BACK := Color(0.05, 0.03, 0.08, 0.86)
const FRAME := Color(1.0, 0.45, 0.75)

## [clé de l'icône, texte]. Dans l'ordre des colonnes, de haut en bas.
const ENTRIES := [
	[&"moi", "Elle"],
	[&"planque", "La planque"],
	[&"lieu", "Lieu"],
	[&"commissariat", "Commissariat"],
	[&"hopital", "Hôpital"],
	[&"public", "Bâtiment public"],
	[&"garage", "Garage de Tío Fredo"],
	[&"arcade", "Arcade (borne à 1 $)"],
	[&"armes", "Armurerie"],
	[&"vetements", "Vêtements"],
	[&"superette", "Supérette"],
	[&"stand", "Stand de bouffe"],
	[&"station", "Station-service"],
	[&"appareil", "Hélico ou avion"],
	[&"a_elle", "Business à elle"],
	[&"a_vendre", "Business à vendre"],
	[&"donneur", "Mission à prendre"],
	[&"course", "Départ de course"],
	[&"gps", "Destination du GPS"],
	[&"territoire", "Territoire d'une bande"],
	[&"recherche", "Zone de recherche"],
	[&"temoin", "Témoin qui appelle"],
	[&"garee", "Garage de la planque"],
]


## Icônes dessinées au dernier passage (les tests le vérifient).
var drawn := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	size = panel_size()


static func rows() -> int:
	return ceili(ENTRIES.size() / 2.0)


static func panel_size() -> Vector2:
	return Vector2(COLUMN * 2.0 + PAD * 2.0, rows() * ROW + PAD * 2.0)


## Où est la n-ième entrée : centre de son icône.
static func icon_at(n: int) -> Vector2:
	var column := n / rows()
	var row := n % rows()
	return Vector2(PAD + column * COLUMN + ICON_X, PAD + row * ROW + ROW * 0.5)


func toggle() -> void:
	visible = not visible
	if visible:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, panel_size())
	draw_rect(r, BACK)
	draw_rect(r, FRAME, false, 2.0)
	var font := ThemeDB.fallback_font
	drawn = 0
	for n in ENTRIES.size():
		var entry: Array = ENTRIES[n]
		var at := icon_at(n)
		if draw_icon(self, at, entry[0]):
			drawn += 1
		var pos := at + Vector2(ICON_X + 4.0, TEXT_SIZE * 0.36)
		draw_string_outline(font, pos, entry[1], HORIZONTAL_ALIGNMENT_LEFT, COLUMN - ICON_X * 2.0, TEXT_SIZE, 5, MapScreen.OUTLINE)
		draw_string(font, pos, entry[1], HORIZONTAL_ALIGNMENT_LEFT, COLUMN - ICON_X * 2.0, TEXT_SIZE, MapScreen.TEXT_COLOR)


## Dessine l'icône de la carte qui porte cette clé (les mêmes fonctions que
## la carte et le radar, pour qu'elles se ressemblent toujours).
static func draw_icon(ci: CanvasItem, at: Vector2, key: StringName) -> bool:
	var o := MapScreen.OUTLINE
	match key:
		&"moi":
			var d := Vector2(0, -1)
			var s := Vector2(1, 0)
			ci.draw_colored_polygon(PackedVector2Array([at + d * 13.0, at - d * 8.0 + s * 10.0, at - d * 3.0, at - d * 8.0 - s * 10.0]), o)
			ci.draw_colored_polygon(PackedVector2Array([at + d * 10.0, at - d * 6.0 + s * 7.5, at - d * 3.0, at - d * 6.0 - s * 7.5]), Color.WHITE)
		&"planque", &"lieu":
			ci.draw_circle(at, 7.0, o)
			ci.draw_circle(at, 5.0, MapScreen.HOME_COLOR if key == &"planque" else Color(1.0, 0.85, 0.3))
		&"commissariat":
			Radar.draw_service(ci, at, ServiceModel.COMMISSARIAT)
		&"hopital":
			Radar.draw_service(ci, at, ServiceModel.HOPITAL)
		&"public":
			Radar.draw_service(ci, at, LandmarkModel.MAIRIE)
		&"garage":
			Radar.draw_service(ci, at, LandmarkModel.GARAGE)
		&"arcade":
			Radar.draw_service(ci, at, LandmarkModel.ARCADE)
		&"armes":
			Radar.draw_gun_icon(ci, at)
		&"vetements":
			Radar.draw_shirt_icon(ci, at)
		&"appareil":
			Radar.draw_aircraft_icon(ci, at)
		&"superette", &"stand":
			Radar.draw_shop_icon(ci, at, key == &"superette")
		&"station":
			Radar.draw_station_icon(ci, at)
		&"a_elle", &"a_vendre":
			Radar.draw_dollar(ci, at, key == &"a_elle")
		&"donneur":
			Radar.draw_giver(ci, at, Color(1.0, 0.85, 0.3), 0.9)
		&"course":
			ci.draw_rect(Rect2(at - Vector2(8, 8), Vector2(16, 16)), o)
			for k in 4:
				ci.draw_rect(Rect2(at - Vector2(6, 6) + Vector2(k % 2, k / 2) * 6.0, Vector2(6, 6)),
						Color.WHITE if (k % 2 + k / 2) % 2 == 0 else Color(0.1, 0.1, 0.1))
		&"gps":
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -14), at + Vector2(11, 0), at + Vector2(0, 14), at + Vector2(-11, 0)]), o)
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -10), at + Vector2(7, 0), at + Vector2(0, 10), at + Vector2(-7, 0)]), MapScreen.ROUTE_COLOR)
		&"territoire":
			var color: Color = Turf.COLORS[&"requins"]
			var r := Rect2(at - Vector2(12, 9), Vector2(24, 18))
			ci.draw_rect(r, Color(color, 0.3))
			ci.draw_rect(r, Color(color, 0.8), false, 2.0)
		&"recherche":
			var red := Color(1.0, 0.12, 0.18)
			ci.draw_circle(at, 11.0, Color(red, 0.25))
			ci.draw_arc(at, 11.0, 0.0, TAU, 24, red, 2.5, true)
		&"temoin":
			Radar.draw_caller(ci, at, 1.3)
		&"garee":
			draw_stored_car(ci, at)
		_:
			return false
	return true


## Une voiture rangée au garage de la planque : un carré orange, une voiture
## blanche dessinée dedans.
static func draw_stored_car(ci: CanvasItem, at: Vector2, scale := 1.0) -> void:
	var r := 9.0 * scale
	ci.draw_rect(Rect2(at - Vector2(r + 2.0, r + 2.0), Vector2(r + 2.0, r + 2.0) * 2.0), MapScreen.OUTLINE)
	ci.draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Garage.BAY_COLOR)
	ci.draw_rect(Rect2(at + Vector2(-6.0, -1.0) * scale, Vector2(12.0, 4.0) * scale), Color.WHITE)
	ci.draw_rect(Rect2(at + Vector2(-3.5, -4.0) * scale, Vector2(7.0, 3.5) * scale), Color.WHITE)
	ci.draw_circle(at + Vector2(-3.5, 3.5) * scale, 1.8 * scale, MapScreen.OUTLINE)
	ci.draw_circle(at + Vector2(3.5, 3.5) * scale, 1.8 * scale, MapScreen.OUTLINE)


## Toucher la légende la referme.
func _gui_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and not event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed):
		visible = false
		accept_event()
