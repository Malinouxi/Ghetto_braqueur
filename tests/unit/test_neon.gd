extends TestSuite
## Refonte « Rétro » (2/5) : néons des façades, lampadaires teintés selon le
## quartier, spots des palmiers, palettes pastel contre ghetto brut.

const IslandTests := preload("res://tests/unit/test_island.gd")


static func _map() -> IslandMap:
	return IslandTests._map()


func test_glyphs() -> void:
	assert_eq(NeonSigns.glyph("A"), 0)
	assert_eq(NeonSigns.glyph("Z"), 25)
	assert_eq(NeonSigns.glyph("é"), -1, "pas d'accents dans la police du néon")
	assert_eq(NeonSigns.glyph(""), -1)


## Tous les mots des quartiers s'écrivent avec la police (A à Z, 7 lettres au plus).
func test_zone_words_fit_the_font() -> void:
	var map := _map()
	for zone in map.zones:
		for word: String in zone.neon_words:
			assert_true(word.length() >= 2 and word.length() <= 7, "%s : %s" % [zone.id, word])
			for k in word.length():
				assert_true(NeonSigns.glyph(word[k]) >= 0, "%s : lettre « %s »" % [zone.id, word[k]])
		if zone.neon_signs > 0.0 or zone.palm_spots > 0.0:
			assert_false(zone.neon_colors.is_empty(), "%s : couleurs des néons" % zone.id)


## Les enseignes vont où il faut : plage, marina et centre surtout, quelques
## lames fatiguées au ghetto, rien chez les riches ; lames au-dessus des
## boutiques et sous le toit, collées à la façade.
func test_signs_are_placed_by_district() -> void:
	var map := _map()
	var signs := NeonSigns.plan(map)
	var per_zone := {}
	var broken := 0
	for s: Dictionary in signs:
		var b: IslandMap.Building = map.buildings[s["building"]]
		var zone := map.zone_at(b.position.x, b.position.z)
		per_zone[zone.id] = int(per_zone.get(zone.id, 0)) + 1
		assert_eq(b.row, 0, "seulement sur rue")
		if s["kind"] == &"lame":
			var c: Vector3 = s["center"]
			var h: float = s["height"]
			assert_true(c.y - h * 0.5 >= b.position.y + NeonSigns.BLADE_BOTTOM - 0.01, "au-dessus des enseignes des boutiques")
			assert_true(c.y + h * 0.5 <= b.position.y + b.size.y, "sous le toit")
			var out := Basis(Vector3.UP, b.yaw).z * b.front
			var from_facade := (c - b.position).dot(out) - b.size.z * 0.5
			assert_between(from_facade, NeonSigns.BLADE_DEPTH * 0.5, NeonSigns.BLADE_DEPTH * 0.5 + 0.05, "lame collée à la façade")
			assert_eq((s["states"] as PackedInt32Array).size(), (s["word"] as String).length(), "un état par lettre")
			for st: int in s["states"]:
				if st != NeonSigns.State.STEADY:
					broken += 1
	assert_true(int(per_zone.get(&"plage", 0)) >= 10, "la plage brille : %s" % per_zone)
	assert_true(int(per_zone.get(&"centre", 0)) >= 5, "le centre aussi : %s" % per_zone)
	assert_eq(int(per_zone.get(&"riche", 0)), 0, "pas de néon chez les riches")
	assert_true(broken > 0, "quelques lettres qui grésillent ou mortes")
	# Même plan à chaque fois (graines propres à chaque bâtiment).
	assert_eq(NeonSigns.plan(map).size(), signs.size(), "tirage stable")


## Les lettres regardent vers l'extérieur de leur face (pas à l'envers).
func test_letters_face_outward() -> void:
	var tubes := MeshKit.new()
	tubes.with_uv = true
	var boards := MeshKit.new()
	var sign := {"kind": &"lame", "word": "BAR", "color": Color(1, 0.2, 0.6),
		"states": PackedInt32Array([0, 1, 2]), "center": Vector3(0, 8, 0),
		"normal": Vector3.RIGHT, "along": Vector3.FORWARD, "height": 3.15}
	NeonSigns.add_sign(tubes, boards, sign)
	assert_eq(tubes.vertices.size(), 3 * 2 * 6, "trois lettres sur les deux faces")
	assert_false(boards.is_empty(), "panneau")
	assert_true(tubes.normals[0].is_equal_approx(Vector3.RIGHT), "première face vers +X")
	assert_true(tubes.normals[tubes.normals.size() - 1].is_equal_approx(Vector3.LEFT), "seconde face vers -X")
	# Lettre et état codés dans les UV : B stable, puis A qui grésille.
	assert_eq(int(floor(tubes.uvs[0].x * 0.5)), 1, "lettre B")
	assert_eq(int(floor(tubes.uvs[0].y * 0.5)), NeonSigns.State.STEADY)
	assert_eq(int(floor(tubes.uvs[6].x * 0.5)), 0, "lettre A")
	assert_eq(int(floor(tubes.uvs[6].y * 0.5)), NeonSigns.State.BUZZ, "elle grésille")


## Lampadaires au sodium au ghetto, spots colorés sous les palmiers de la plage.
func test_lamps_and_palm_spots() -> void:
	var map := _map()
	var by_id := {}
	for zone in map.zones:
		by_id[zone.id] = zone
	var ghetto: ZoneData = by_id[&"ghetto"]
	var plage: ZoneData = by_id[&"plage"]
	assert_true(ghetto.lamp_tint.r > 0.9 and ghetto.lamp_tint.b < 0.3, "sodium orange au ghetto")
	assert_true(plage.lamp_tint.b > ghetto.lamp_tint.b, "plus froid à la plage")
	var spots := IslandBuilder.palm_spots(map)
	assert_true(spots.size() > 20, "des spots sous les palmiers : %d" % spots.size())
	for spot: Array in spots:
		var p: Vector3 = spot[0]
		assert_true(map.zone_at(p.x, p.z).palm_spots > 0.0, "seulement là où il en faut")
	assert_eq(IslandBuilder.palm_spots(map).size(), spots.size(), "tirage stable")


## Pastel au bord de mer, brut au ghetto.
func test_district_palettes() -> void:
	var map := _map()
	var by_id := {}
	for zone in map.zones:
		by_id[zone.id] = zone
	for id: StringName in [&"plage", &"marina", &"riche"]:
		for c: Color in (by_id[id] as ZoneData).building_colors:
			assert_true(c.get_luminance() > 0.6, "%s : pastel clair" % id)
	for id: StringName in [&"ghetto", &"port"]:
		for c: Color in (by_id[id] as ZoneData).building_colors:
			assert_true(c.get_luminance() < 0.65 and c.s < 0.6, "%s : béton, rouille" % id)
