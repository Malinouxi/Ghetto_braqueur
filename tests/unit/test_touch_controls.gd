extends TestSuite


func test_stick_inside_deadzone_is_zero() -> void:
	assert_eq(TouchControls.compute_stick(Vector2(5, 0), 100.0, 0.12), Vector2.ZERO)


func test_stick_full_deflection_is_one() -> void:
	var v := TouchControls.compute_stick(Vector2(0, -100), 100.0, 0.12)
	assert_almost(v.length(), 1.0)
	assert_almost(v.y, -1.0)


func test_stick_beyond_radius_is_clamped() -> void:
	assert_almost(TouchControls.compute_stick(Vector2(300, 0), 100.0, 0.12).length(), 1.0)


func test_stick_is_rescaled_after_deadzone() -> void:
	# À mi-chemin entre la zone morte et le bord : 0,5.
	var v := TouchControls.compute_stick(Vector2(56, 0), 100.0, 0.12)
	assert_almost(v.x, 0.5, 0.001)


func test_stick_with_zero_radius_is_safe() -> void:
	assert_eq(TouchControls.compute_stick(Vector2(10, 10), 0.0, 0.12), Vector2.ZERO)
