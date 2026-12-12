extends TestSuite
## Jalon « Vie » (6/6) : musique derrière les fenêtres, néons qui bourdonnent,
## sirènes au loin.

const IslandTests := preload("res://tests/unit/test_island.gd")


func test_sources_are_placed_in_town() -> void:
	var map := IslandTests._map()
	var s := StreetSounds.create(map)
	assert_true(s.windows.size() > 20, "des fenêtres qui jouent (%d)" % s.windows.size())
	assert_true(s.neons.size() > 20, "des enseignes (%d)" % s.neons.size())
	assert_eq(s.neon_buzz.size(), s.neons.size())
	var buzzing := 0
	for b in s.neon_buzz:
		buzzing += b
	assert_true(buzzing > 0 and buzzing < s.neons.size(), "certaines grésillent (%d)" % buzzing)
	for p in s.windows:
		var zone := map.zone_at(p.x, p.z)
		assert_true(zone != null and zone.neon_signs > 0.0, "dans un quartier à néons")
		assert_true(p.y > map.ground_at(p.x, p.z) + 2.0, "à l'étage")
	var again := StreetSounds.create(map)
	assert_eq(again.windows, s.windows, "toujours les mêmes façades")
	s.free()
	again.free()


func test_hours_and_sirens() -> void:
	assert_true(StreetSounds.windows_at(21.0))
	assert_true(StreetSounds.windows_at(1.0))
	assert_false(StreetSounds.windows_at(12.0), "pas à midi")
	assert_true(StreetSounds.siren_wanted(1.0, 0, true))
	assert_false(StreetSounds.siren_wanted(0.0, 0, true), "pas le jour")
	assert_false(StreetSounds.siren_wanted(1.0, 2, true), "recherchée : les vraies suffisent")
	assert_false(StreetSounds.siren_wanted(1.0, 0, false), "pas dans la jungle")


func test_nearest_follows_her() -> void:
	var map := IslandTests._map()
	var s := StreetSounds.create(map)
	var hero := Node3D.new()
	add_node(hero)
	s.target = hero
	var dn := DayNight.new()
	dn.hour = 21.0
	s.day_night = dn
	add_node(s)
	var w := s.windows[0]
	hero.global_position = w - Vector3(0, StreetSounds.WINDOW_LIFT, 0) + Vector3(0, 0, 0.5)
	s._process(1.0)
	assert_eq(s.window_current, StreetSounds.nearest(s.windows, hero.global_position, StreetSounds.WINDOW_RANGE), "la façade la plus proche")
	assert_true(s.window_current >= 0)
	dn.hour = 12.0
	s._process(1.0)
	assert_eq(s.window_current, -1, "plus de musique à midi")
	assert_false(s.window_player.playing)
	dn.free()


func test_neon_hum_loops() -> void:
	var wav := SoundKit.get_sound(&"neon")
	assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "en boucle")
	assert_true(wav.loop_end > SoundKit.RATE, "plus d'une seconde")
	assert_true(wav.data.size() / 2 >= wav.loop_end + SoundKit.LOOP_PAD, "marge après la boucle")
