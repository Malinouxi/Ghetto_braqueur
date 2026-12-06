extends TestSuite


func test_spring_rate_matches_frequency() -> void:
	# k = m (2πf)² : 300 kg à 1 Hz ≈ 11 844 N/m.
	assert_almost(VehicleMath.spring_rate(300.0, 1.0), 300.0 * pow(TAU, 2.0), 0.01)


func test_suspension_never_pulls() -> void:
	assert_eq(VehicleMath.suspension_force(0.1, -50.0, 30000.0, 3000.0, 1e6), 0.0)


func test_suspension_is_capped() -> void:
	assert_eq(VehicleMath.suspension_force(0.5, 10.0, 30000.0, 3000.0, 1000.0), 1000.0)


func test_engine_force_limited_by_traction_then_power() -> void:
	assert_eq(VehicleMath.engine_force(100000.0, 7000.0, 0.0), 7000.0)
	assert_almost(VehicleMath.engine_force(100000.0, 7000.0, 50.0), 2000.0)


func test_drag_balances_power_at_top_speed() -> void:
	var power := 120000.0
	var top := 50.0
	var c := VehicleMath.drag_coefficient(power, top)
	assert_almost(c * top * top, power / top, 0.001)


func test_friction_circle_keeps_small_forces() -> void:
	assert_eq(VehicleMath.friction_circle(300.0, 400.0, 1000.0), Vector3(300.0, 400.0, 0.0))


func test_friction_circle_scales_big_forces() -> void:
	var r := VehicleMath.friction_circle(3000.0, 4000.0, 1000.0)
	assert_almost(Vector2(r.x, r.y).length(), 1000.0, 0.01)
	assert_almost(r.x / r.y, 0.75, 0.0001, "direction conservée")
	assert_almost(r.z, 0.8, 0.0001, "taux de glisse")


func test_steering_reduces_with_speed() -> void:
	assert_almost(VehicleMath.steer_factor(0.0, 0.35), 1.0)
	assert_almost(VehicleMath.steer_factor(100.0, 0.35), 0.35)


func test_gears_go_up_with_speed() -> void:
	var low := VehicleMath.gear_and_rpm(3.0, 50.0, 5, 800.0, 6000.0)
	var high := VehicleMath.gear_and_rpm(49.0, 50.0, 5, 800.0, 6000.0)
	assert_eq(int(low.x), 1)
	assert_eq(int(high.x), 5)
	assert_between(high.y, 800.0, 6000.0, "régime borné")


func test_idle_rpm_at_standstill() -> void:
	assert_almost(VehicleMath.gear_and_rpm(0.0, 50.0, 5, 800.0, 6000.0).y, 800.0)
