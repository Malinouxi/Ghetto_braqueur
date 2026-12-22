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
