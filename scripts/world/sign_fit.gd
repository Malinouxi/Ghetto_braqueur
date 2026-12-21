class_name SignFit
## Taille des lettres d'une enseigne (Label3D) pour qu'elle tienne dans sa
## largeur (Retours 1/5 : des textes débordaient des façades). On mesure le
## texte avec la police des Label3D (celle du moteur : le projet n'en pose
## pas d'autre), contour compris, au lieu d'une largeur moyenne par lettre.


## Largeur en pixels de police du texte (la ligne la plus longue), contour compris.
static func text_width(text: String, font_size: int, outline: int) -> float:
	var font := ThemeDB.fallback_font
	var widest := 0.0
	for line in text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return widest + outline * 2.0


## `pixel_size` qui fait tenir `text` dans `max_width` mètres, sans dépasser
## `max_pixel` (la taille voulue quand il y a de la place).
static func pixel_size(text: String, font_size: int, outline: int, max_width: float, max_pixel: float) -> float:
	var w := text_width(text, font_size, outline)
	if w <= 0.0:
		return max_pixel
	return minf(max_pixel, max_width / w)


## Largeur en mètres d'une enseigne déjà posée.
static func width_of(label: Label3D) -> float:
	return text_width(label.text, label.font_size, label.outline_size) * label.pixel_size


## Réduit l'enseigne si elle dépasse `max_width`.
static func fit(label: Label3D, max_width: float) -> void:
	label.pixel_size = pixel_size(label.text, label.font_size, label.outline_size, max_width, label.pixel_size)
