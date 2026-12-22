extends TestSuite
## Refonte « Matières » : ciel nuageux, nuits lisibles, étalonnage de l'image
## rétro, mémoire des particules.


func _day_night(at_hour: float) -> DayNight:
	var dn := DayNight.new()
	dn.hour = at_hour
	dn.time_scale = 0.0
	add_node(dn)
	return dn


func _sky(dn: DayNight) -> ShaderMaterial:
	return dn.environment().sky.sky_material as ShaderMaterial


func test_nights_are_readable() -> void:
	var dn := _day_night(0.0)
	assert_true(dn.environment().ambient_light_energy >= 0.5, "on voit où on marche")
	dn.set_hour(12.0)
	assert_true(dn.environment().ambient_light_energy < 0.6, "le jour ne change pas")


func test_clouds_drift_and_cover() -> void:
	var dn := _day_night(12.0)
	var clear: float = _sky(dn).get_shader_parameter(&"cloud_cover")
	var at: Vector2 = _sky(dn).get_shader_parameter(&"cloud_shift")
	dn.set_hour(13.0)
	assert_true((_sky(dn).get_shader_parameter(&"cloud_shift") as Vector2).distance_to(at) > 0.1, "ils avancent")
	Weather.rain = 1.0
	dn.set_hour(13.0)
	assert_true(float(_sky(dn).get_shader_parameter(&"cloud_cover")) > clear, "plus de nuages sous la pluie")
	Weather.rain = 0.0


func test_moonlight_comes_from_the_moon() -> void:
	var dn := _day_night(0.0)
	var moon := dn.get_node("Lune") as DirectionalLight3D
	assert_true(moon.visible)
	assert_true(moon.global_basis.z.dot(DayNight.MOON_DIR.normalized()) > 0.999, "la lumière vient de la lune dessinée")


func test_grading_is_done_once() -> void:
	var before := Settings.glow
	for glow: bool in [true, false]:
		Settings.glow = glow
		RetroRenderer.apply_settings()
		var grade: float = (RetroRenderer._screen.material as ShaderMaterial).get_shader_parameter(&"grade")
		assert_almost(grade, 0.0 if glow else 1.0)
	Settings.glow = before
	RetroRenderer.apply_settings()


## Un CPUParticles3D dont on règle `amount` dessine de la mémoire au hasard
## (triangle noir sur le ciel) : ParticleBuffer.blank juste après, partout.
func test_every_emitter_is_blanked() -> void:
	var gpu := ["weather.gd", "wilds_builder.gd"]
	var setter := RegEx.create_from_string("^\\t+([\\w.]+)\\.amount = ")
	var found := 0
	for path in _scripts("res://scripts"):
		if path.get_file() in gpu:
			continue
		var rows := FileAccess.get_file_as_string(path).split("\n")
		for i in rows.size():
			var hit := setter.search(rows[i])
			if hit:
				found += 1
				assert_true(rows[i + 1].contains("ParticleBuffer.blank(%s)" % hit.get_string(1)), "%s:%d" % [path, i + 1])
	assert_true(found > 15, "émetteurs trouvés")


func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


# --- Personnages et voitures ------------------------------------------------------

func test_vehicle_finishes() -> void:
	assert_eq(BlenderModel.finish_of("peinture"), BlenderModel.LACQUER, "la peinture est laquée")
	assert_eq(BlenderModel.finish_of("Chrome.001"), BlenderModel.CHROME, "les chromes brillent")
	assert_eq(BlenderModel.finish_of("caoutchouc"), BlenderModel.MATTE, "les pneus restent mats")
	var data := load("res://data/vehicles/fantasia_rosa.tres") as VehicleData
	var colors: PackedColorArray = VehicleModel.body_mesh(data, Color(0.1, 0.4, 0.9)).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var seen := {}
	for c in colors:
		seen[roundi(c.a * 2.0)] = true
	assert_eq(seen.size(), 3, "laque, chrome et mat sur la même carrosserie")


## Les reflets glissent d'une facette à l'autre, mais une arête vive le reste.
func test_smoothing_keeps_sharp_edges() -> void:
	for degrees: float in [15.0, 80.0]:
		var a := deg_to_rad(degrees)
		var verts := PackedVector3Array([Vector3(0, 0, 1), Vector3.ZERO, Vector3(-1, 0, 0),
				Vector3.ZERO, Vector3(0, 0, 1), Vector3(cos(a), -sin(a), 0)])
		var flat := PackedVector3Array()
		for i in [0, 3]:
			var n := (verts[i + 2] - verts[i]).cross(verts[i + 1] - verts[i]).normalized()
			flat.append_array([n, n, n])
		var smooth := BlenderModel.smoothed(verts, flat)
		assert_eq(smooth[1].is_equal_approx(flat[1]), degrees > 45.0, "pli de %d°" % int(degrees))
		assert_true(smooth[1].is_normalized(), "normale unitaire")
		assert_true(smooth[2].is_equal_approx(flat[2]), "un sommet seul garde la sienne")


func test_character_materials_and_normals() -> void:
	var look := CharacterLook.marisol()
	var arrays := CharacterModel.mesh_for(look).surface_get_arrays(0)
	var kinds := {}
	var bad := 0
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for c: Color in arrays[Mesh.ARRAY_COLOR]:
		var kind := roundi((1.0 - c.a) * 255.0)
		kinds[kind] = true
		if kind < 0 or kind >= CharacterModel.Kind.size():
			bad += 1
	assert_eq(bad, 0, "matières connues du shader")
	for kind: int in [CharacterModel.Kind.FACE_WOMAN, CharacterModel.Kind.HAIR, CharacterModel.Kind.CROP, CharacterModel.Kind.PANTS]:
		assert_true(kinds.has(kind), "matière %d présente" % kind)
	# Triangles tournés du même côté que leurs normales (sinon ils disparaissent).
	for i in range(0, verts.size(), 3):
		var face := (verts[i + 2] - verts[i]).cross(verts[i + 1] - verts[i])
		if face.dot(normals[i] + normals[i + 1] + normals[i + 2]) < -1e-9:
			bad += 1
	assert_eq(bad, 0, "aucune face à l'envers")


func test_uniforms_and_patterns() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	assert_eq(CharacterLook.random(&"policier", rng).motif, CharacterLook.Motif.BADGE, "les policiers portent l'insigne")
	assert_eq(CharacterLook.random(&"eboueur", rng).motif, CharacterLook.Motif.REFLECTIVE, "les éboueurs, les bandes")
	var seen := {}
	for i in 80:
		seen[CharacterLook.random(&"moyen", rng).motif] = true
	assert_true(seen.size() >= 5, "des hauts variés (%d motifs)" % seen.size())
	# Le shader a les mêmes numéros que le script.
	var code := FileAccess.get_file_as_string("res://shaders/character.gdshader")
	for kind: String in ["HAIR", "SKIN", "PANTS", "HAWAI", "TANK", "SHOE", "CROP", "BELTED"]:
		assert_true(code.contains("const int %s = %d;" % [kind, CharacterModel.Kind[kind]]), "matière %s" % kind)
	for motif: String in ["STRIPES", "SUNSET", "TIE", "BADGE", "REFLECTIVE"]:
		assert_true(code.contains("const int %s = %d;" % [motif, CharacterLook.Motif[motif]]), "motif %s" % motif)
