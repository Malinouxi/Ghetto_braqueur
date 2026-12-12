class_name UiStyle
extends RefCounted
## Style commun des menus (J9) : panneau sombre à bord néon rose, gros boutons
## tactiles, titres en néon. Utilisé par l'écran titre, la pause et les réglages.

const PANEL_COLOR := Color(0.07, 0.05, 0.1, 0.94)
const NEON_PINK := Color(1.0, 0.35, 0.75)
const NEON_CYAN := Color(0.2, 0.9, 0.95)
const BUTTON_COLOR := Color(0.28, 0.14, 0.36)
const GO_COLOR := Color(0.16, 0.5, 0.3)
const STOP_COLOR := Color(0.5, 0.14, 0.2)
## Palette du HUD (refonte « Rétro ») : argent vert fluo, vie rose néon,
## énergie bleu électrique, heure jaune doré.
const MONEY := Color(0.22, 1.0, 0.08)
const HEALTH := Color(1.0, 0.16, 0.52)
const ENERGY := Color(0.0, 0.94, 1.0)
const GOLD := Color(1.0, 0.8, 0.28)
## Inclinaison et graisse de la police des titres et des chiffres (police du
## moteur penchée : pas de fichier de police en plus).
const SLANT := 0.2
const EMBOLDEN := 0.55

static var _retro_font: FontVariation


## Police des titres et des chiffres du HUD : celle du moteur, penchée et
## grasse, façon affiche des années 80 (créée une fois).
static func retro_font() -> FontVariation:
	if _retro_font == null:
		_retro_font = FontVariation.new()
		_retro_font.base_font = ThemeDB.fallback_font
		_retro_font.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(SLANT, 1.0), Vector2.ZERO)
		_retro_font.variation_embolden = EMBOLDEN
		_retro_font.spacing_glyph = 1
	return _retro_font


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(14)
	style.set_border_width_all(3)
	style.border_color = NEON_PINK
	style.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", style)
	return p


static func label(text: String, size: int, color := Color.WHITE, outline := 6) -> Label:
	var l := Label.new()
	l.text = text
	var settings := LabelSettings.new()
	settings.font_size = size
	settings.font_color = color
	settings.outline_size = outline
	settings.outline_color = Color(0, 0, 0, 0.9)
	l.label_settings = settings
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Titre en néon (rose, contour cyan).
static func neon_title(text: String, size: int) -> Label:
	var l := label(text, size, NEON_PINK, maxi(size / 10, 4))
	l.label_settings.outline_color = NEON_CYAN
	l.label_settings.font = retro_font()
	return l


static func button(text: String, color := BUTTON_COLOR, width := 420.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 60)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(SoundKit.ui)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		match state:
			"hover": sb.bg_color = color.lightened(0.15)
			"pressed": sb.bg_color = color.darkened(0.3)
			"disabled": sb.bg_color = color.darkened(0.5)
			_: sb.bg_color = color
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(10)
		b.add_theme_stylebox_override(state, sb)
	return b


## Fond sombre plein écran qui prend les touches.
static func dim(alpha := 0.5) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, alpha)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r
