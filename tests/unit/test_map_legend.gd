extends TestSuite
## Légende de la carte (Retours 1/5).


func test_every_entry_fits_its_column() -> void:
	var font := ThemeDB.fallback_font
	var keys := {}
	for entry: Array in MapLegend.ENTRIES:
		assert_false(keys.has(entry[0]), "une seule ligne par icône : %s" % entry[0])
		keys[entry[0]] = true
		var width := font.get_string_size(entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1, MapLegend.TEXT_SIZE).x
		assert_true(width <= MapLegend.COLUMN - MapLegend.ICON_X * 2.0, "« %s » tient dans sa colonne (%d px)" % [entry[1], width])


func test_legend_fits_above_the_buttons() -> void:
	# Écran de référence en paysage : 1600 × 720, barre de boutons en bas.
	var s := MapLegend.panel_size()
	assert_true(s.x + 24.0 < 1600.0 * 0.5, "la moitié droite de la carte au plus")
	assert_true(70.0 + s.y < 720.0 - MapScreen.BAR_HEIGHT - 12.0, "au-dessus des boutons")
	for n in MapLegend.ENTRIES.size():
		var at := MapLegend.icon_at(n)
		assert_true(Rect2(Vector2.ZERO, s).has_point(at), "icône %d dans le panneau" % n)


func test_legend_toggles_and_draws() -> void:
	var legend := MapLegend.new()
	add_node(legend)
	assert_false(legend.visible, "fermée au départ")
	legend.toggle()
	assert_true(legend.visible, "ouverte par le bouton")
	await legend.get_tree().process_frame
	await legend.get_tree().process_frame
	assert_eq(legend.drawn, MapLegend.ENTRIES.size(), "toutes les icônes ont un dessin")
	legend.toggle()
	assert_false(legend.visible, "refermée")
