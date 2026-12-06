extends TestSuite

const S := Surfaces.Type
const T := Surfaces.Tire


func test_road_tires_on_dry_asphalt_have_full_grip() -> void:
	assert_almost(Surfaces.grip(S.ASPHALT, T.ROAD), 1.0)


func test_sport_tires_beat_road_tires_on_asphalt() -> void:
	assert_true(Surfaces.grip(S.ASPHALT, T.SPORT) > Surfaces.grip(S.ASPHALT, T.ROAD))


func test_offroad_tires_win_on_loose_surfaces() -> void:
	for surface in [S.DIRT, S.GRAVEL, S.GRASS, S.SAND, S.MUD]:
		var offroad := Surfaces.grip(surface, T.OFFROAD)
		assert_true(offroad > Surfaces.grip(surface, T.ROAD), "tout-terrain > route sur %s" % Surfaces.NAMES[surface])
		assert_true(offroad > Surfaces.grip(surface, T.SPORT), "tout-terrain > sport sur %s" % Surfaces.NAMES[surface])


func test_supercar_is_bad_on_sand() -> void:
	assert_true(Surfaces.grip(S.SAND, T.SPORT) < 0.25)


func test_rain_reduces_grip_on_asphalt() -> void:
	var dry := Surfaces.grip(S.ASPHALT, T.ROAD, 0.0)
	var wet := Surfaces.grip(S.ASPHALT, T.ROAD, 1.0)
	assert_almost(wet, dry * 0.7)


func test_rain_does_not_change_sand() -> void:
	assert_almost(Surfaces.grip(S.SAND, T.ROAD, 1.0), Surfaces.grip(S.SAND, T.ROAD, 0.0))


func test_flat_tire_keeps_some_grip() -> void:
	assert_almost(Surfaces.grip(S.ASPHALT, T.ROAD, 0.0, 0.0), 0.3)


func test_every_surface_has_complete_data() -> void:
	for surface: int in S.values():
		assert_true(Surfaces.GRIP.has(surface), "GRIP %d" % surface)
		assert_true(Surfaces.ROLLING_RESISTANCE.has(surface), "ROLLING %d" % surface)
		assert_true(Surfaces.WET_PENALTY.has(surface), "WET %d" % surface)
		assert_true(Surfaces.NAMES.has(surface), "NAMES %d" % surface)
		for tire: int in T.values():
			assert_true(Surfaces.TIRE_AFFINITY[tire].has(surface), "affinité %d/%d" % [tire, surface])


func test_surface_read_from_collider_metadata() -> void:
	var body := StaticBody3D.new()
	assert_eq(Surfaces.from_collider(body), S.ASPHALT, "par défaut")
	body.set_meta(Surfaces.META_KEY, S.MUD)
	assert_eq(Surfaces.from_collider(body), S.MUD)
	assert_eq(Surfaces.from_collider(null), S.ASPHALT, "sans objet")
	body.free()
