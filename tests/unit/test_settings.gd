extends TestSuite

const SettingsScript := preload("res://scripts/core/settings.gd")


func test_sanitize_clamps_invalid_values() -> void:
	var s: Node = SettingsScript.new()
	s.render_scale = 4.0
	s.max_fps = 7
	s.msaa = 9
	s.camera_sensitivity = -1.0
	s.sanitize()
	assert_almost(s.render_scale, 1.0)
	assert_eq(s.max_fps, 60)
	assert_eq(s.msaa, 2)
	assert_almost(s.camera_sensitivity, 0.2)
	s.free()


func test_next_in_cycles_and_wraps() -> void:
	assert_eq(SettingsScript.next_in([30, 60, 120], 60), 120)
	assert_eq(SettingsScript.next_in([30, 60, 120], 120), 30)
	assert_eq(SettingsScript.next_in([30, 60, 120], 45), 30, "valeur inconnue → première option")
