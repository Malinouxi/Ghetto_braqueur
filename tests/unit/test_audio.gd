extends TestSuite
## Musique et bruitages synthétisés (J9).


func test_music_loops() -> void:
	for mood in MusicSynth.MOODS:
		var wav := MusicSynth.render(mood, 1)
		var n := MusicSynth.loop_samples(mood, 1)
		assert_eq(wav.data.size(), n * 2, "%s : une mesure" % mood)
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "%s en boucle" % mood)
		assert_true(_peak(wav) > 0.5, "%s : on l'entend" % mood)
		assert_true(_peak(wav) < 0.99, "%s : sans saturer" % mood)
	assert_true(MusicSynth.loop_samples(&"poursuite") < MusicSynth.loop_samples(&"calme"),
			"la poursuite va plus vite")


func test_sounds() -> void:
	for id in SoundKit.AMBIENCES:
		var wav := SoundKit.make(id)
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "%s en boucle" % id)
		assert_true(wav.data.size() > SoundKit.RATE * 2 * 4, "%s : quelques secondes" % id)
		assert_true(_peak(wav) > 0.3, "%s : on l'entend" % id)
	for id in SoundKit.SHORT:
		var wav := SoundKit.get_sound(id)
		assert_true(wav.data.size() > 0 and wav.data.size() < SoundKit.RATE * 2 * 3, "%s : court" % id)
		assert_true(_peak(wav) > 0.05, "%s : on l'entend" % id)
	assert_true(SoundKit.get_sound(&"clic") == SoundKit.get_sound(&"clic"), "en cache")


func test_mood_and_ambience() -> void:
	assert_eq(MusicDirector.mood_for(false, 0.0, false), &"calme")
	assert_eq(MusicDirector.mood_for(false, 0.0, true), &"mission")
	assert_eq(MusicDirector.mood_for(true, 0.0, true), &"poursuite")
	assert_eq(MusicDirector.mood_for(false, 2.0, false), &"poursuite", "encore un peu après")
	var beach := MusicDirector.ambience_mix(5.0, 4.0, 0.0, false)
	assert_true(beach[&"mer"] > 0.9 and beach[&"ville"] > 0.8, "plage : vagues et monde")
	var jungle := MusicDirector.ambience_mix(400.0, 0.0, 0.0, false)
	assert_almost(jungle[&"mer"], 0.0)
	assert_true(jungle[&"jungle"] > 0.9 and jungle[&"grillons"] < 0.01, "jungle de jour")
	var night := MusicDirector.ambience_mix(400.0, 0.0, 1.0, false)
	assert_true(night[&"grillons"] > 0.9 and night[&"jungle"] < 0.01, "grillons la nuit")
	var car := MusicDirector.ambience_mix(5.0, 4.0, 0.0, true)
	assert_true(car[&"mer"] < beach[&"mer"] * 0.5, "plus bas en voiture")


func test_director_switches_and_fades() -> void:
	GameState.new_game()
	var d := MusicDirector.new()
	d.render_on_ready = false
	add_node(d)
	d.set_stream(&"calme", MusicSynth.render(&"calme", 1))
	d.set_stream(&"poursuite", MusicSynth.render(&"poursuite", 1))
	d._process(0.1)
	assert_eq(d.mood, &"calme")
	var calm := d.music_players[d._active]
	for i in 60:
		d._process(0.1)
	assert_almost(calm.volume_db, MusicDirector.MUSIC_DB, 0.01, "monte au volume de la musique")
	GameState.wanted.add_star(Vector3.ZERO)
	d._process(0.1)
	assert_eq(d.mood, &"poursuite", "recherchée")
	for i in 60:
		d._process(0.1)
	assert_true(calm.volume_db <= -59.0, "le calme s'est tu")
	GameState.wanted.clear(&"test")
	d._process(1.0)
	assert_eq(d.mood, &"poursuite", "elle continue un peu")
	d._process(MusicDirector.CHASE_HOLD)
	d._process(0.1)
	assert_eq(d.mood, &"calme", "puis le calme revient")
	EventBus.mission_failed.emit("test")
	for i in 5:
		d._process(0.1)
	assert_true(d.music_players[d._active].volume_db < MusicDirector.MUSIC_DB, "la fanfare coupe la musique")


func _peak(wav: AudioStreamWAV) -> float:
	var top := 0
	for i in range(0, wav.data.size(), 2):
		top = maxi(top, absi(wav.data.decode_s16(i)))
	return top / 32767.0


func test_loops_rendered_in_threads_arrive() -> void:
	var d := MusicDirector.new()
	d.render_on_ready = true
	add_node(d)
	var start := Time.get_ticks_msec()
	while not d._tasks.is_empty() and Time.get_ticks_msec() - start < 30000:
		await tree.process_frame
	assert_true(d._tasks.is_empty(), "tous les calculs finis")
	assert_true(d._jobs.is_empty(), "boîtes vidées")
	for id in MusicSynth.MOODS + SoundKit.AMBIENCES:
		assert_true(d._streams.get(id) is AudioStreamWAV, "boucle %s prête" % id)
	var p: AudioStreamPlayer = d.ambience_players[&"mer"]
	assert_eq(p.stream, d._streams[&"mer"], "ambiance branchée")


func test_silent_sounds_do_not_play() -> void:
	GameState.new_game()
	var music := Settings.music_volume
	var ambience := Settings.ambience_volume
	var d := MusicDirector.new()
	d.render_on_ready = false
	add_node(d)
	var wav := SoundKit.make(&"grillons")
	var p: AudioStreamPlayer = d.ambience_players[&"grillons"]
	p.stream = wav
	d._steer_ambience(p, MusicDirector.AMBIENCE_DB)
	assert_true(p.playing, "une ambiance utile joue")
	for i in 20:
		d._steer_ambience(p, MusicDirector.SILENT_DB)
	assert_false(p.playing, "inaudible : arrêtée")
	d._steer_ambience(p, MusicDirector.AMBIENCE_DB)
	assert_true(p.playing, "repart quand il en faut")
	# Musique coupée dans les réglages : plus aucune boucle ne joue.
	d.set_stream(&"calme", MusicSynth.render(&"calme", 1))
	d._process(0.1)
	assert_true(d.music_players[d._active].playing, "la musique joue")
	Settings.music_volume = 0.0
	d._process(0.1)
	assert_false(d.music_players[0].playing or d.music_players[1].playing, "musique coupée : rien ne joue")
	EventBus.mission_passed.emit(null, 0)
	assert_false(d._jingle.playing, "pas de fanfare non plus")
	Settings.ambience_volume = 0.0
	d._timer = 0.0
	for i in 20:
		d._steer_ambience(p, MusicDirector.SILENT_DB)
	assert_false(p.playing)
	Settings.music_volume = music
	Settings.ambience_volume = ambience
	d._process(0.1)
	assert_true(d.music_players[d._active].playing, "le son revient")
