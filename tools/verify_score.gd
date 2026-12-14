extends SceneTree

# Real-time test. --max-fps 60 --script tools/verify_score.gd -- fresh_label
const Score = preload("res://scripts/adaptive_score.gd")
var deck: CassetteDeck


func _initialize() -> void:
	run.call_deferred()


func exercise_rules() -> void:
	var s := Score.new()
	for i in 24:
		s.observe(.1, i % 2 == 0, 0, false, 0)
	assert(s.target == Score.Mood.DAILY)
	s.observe(1.3, true, 0, false, 0)
	assert(s.target == Score.Mood.HOME)
	s.observe(.5, true, -19, false, 0)
	s.observe(2.1, true, 0, false, 0)
	assert(s.target == Score.Mood.ROAD)
	s.observe(.1, true, 30, true, 0)
	assert(s.target == Score.Mood.TENSION)
	s.on_defeat()
	s.observe(.1, true, 30, true, 0)
	assert(s.target == Score.Mood.FURY)
	s.on_defeat()
	s.observe(6, false, 0, false, 0)
	assert(s.target == Score.Mood.FURY)
	s.observe(2, false, 0, false, 0)
	assert(s.target == Score.Mood.TENSION)
	s.observe(5, false, 0, false, 0)
	assert(s.target == Score.Mood.DAILY)
	s.on_hurt()
	s.observe(.01, false, 0, false, 0)
	assert(s.target == Score.Mood.TENSION)
	s.observe(7, false, 0, false, 75)
	s.observe(7, false, 0, false, 60)
	assert(s.target == Score.Mood.TENSION)
	print("PASS mood priority, debounce, stress and recovery")


func exercise_grid() -> void:
	for id in [CassetteDeck.RED, CassetteDeck.BLUE]:
		var s := Score.new()
		s.album(id)
		var beat: float = s._beat
		s.advance(0.0, 0.0)
		assert(s._rest_at >= 80.0 and s._rest_at <= 112.0)
		s.target = Score.Mood.ROAD
		s.advance(.01, beat * .49)
		assert(s.mood == Score.Mood.DAILY)
		s.advance(.01, beat * .5)
		s.advance(.01, beat * 2.6)
		assert(s.mood == Score.Mood.ROAD and s.gains[3] > .6)
		s.target = Score.Mood.FURY
		s.advance(.01, beat * 2.74)
		assert(s.mood == Score.Mood.ROAD)
		s.advance(.01, beat * 2.75)
		assert(s.mood == Score.Mood.FURY)
		s.advance(.01, beat * 3.5)
		assert(s.fill_gain > .9 and s.gains[5] == 0 and s.gains[3] > .4)
		s.advance(.01, beat * 4.1)
		assert(s.fill_gain == 0 and s.gains[5] > .75 and s.gains[1] > .9)
		s.target = Score.Mood.DAILY
		s.advance(.01, beat * 6)
		var stop: float = s._rest_at
		s.advance(.01, beat * (stop - 2))
		assert(is_equal_approx(s.presence, .5))
		s.advance(.01, beat * stop)
		assert(s.presence == 0.0 and s._return_at - stop >= 24.0)
		var back: float = s._return_at
		s.advance(.01, beat * (back - .1))
		assert(s.presence == 0.0)
		s.advance(.01, beat * (back + 2.0))
		assert(s.presence == 1.0)
		s.advance(.01, beat * 191.9)
		s.advance(.01, beat * .1)
		assert(s._cycle == 192.0)
	print("PASS quarter and half beat, additive kit, fill, phrase rest and loop")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_identifier():
		quit(1)
		return
	var file := "res://audit/" + args[0] + "_score.wav"
	if FileAccess.file_exists(file):
		quit(1)
		return
	exercise_rules()
	exercise_grid()
	deck = CassetteDeck.new()
	root.add_child(deck)
	deck.attach_badge(root)
	deck.load_tape(CassetteDeck.RED, Vector2.ZERO)
	insert()
	var bus := AudioServer.get_bus_index("Music")
	var fx := AudioEffectRecord.new()
	var slot := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, fx)
	fx.set_recording_active(true)
	deck.toggle_play()
	for tape in [CassetteDeck.RED, CassetteDeck.BLUE]:
		if tape == CassetteDeck.BLUE:
			deck.load_tape(tape, Vector2.ZERO)
			insert()
			assert(deck.playing and deck._previous.playing)
		for mood in [0, 1, 2, 3, 4]:
			if mood == 4:
				deck.score.on_defeat()
			var before := deck._music.get_playback_position()
			var t := 0.0
			while t < (4.85 if mood == 4 else 7.0):
				await process_frame
				var dt := root.get_process_delta_time()
				t += dt
				deck.score.observe(dt, mood == 1, 48.0 if mood == 2 else 0.0, mood == 3, 15.0)
			assert(deck.score.mood == mood and deck.playing)
			assert(deck._music.get_playback_position() > before + t - .35)
			assert(not deck._previous.playing)
			for i in 6:
				var expected := float(Score.MIX[mood][i])
				if mood >= Score.Mood.TENSION and i == 3:
					expected = Score.MIX[Score.Mood.ROAD][3] * .64
				assert(absf(deck.score.gains[i] - expected) < .01)
			print("PASS ", tape, " ", Score.LABELS[mood], " ", deck._music.get_playback_position())
		await recovery()
	fx.set_recording_active(false)
	var wav := fx.get_recording()
	assert(wav != null and wav.get_length() > 84.0)
	assert(wav.save_to_wav(ProjectSettings.globalize_path(file)) == OK)
	AudioServer.remove_bus_effect(bus, slot)
	print("PASS recorded score ", wav.get_length())
	var original := deck._music
	deck.load_tape(CassetteDeck.RED, Vector2.ZERO)
	insert()
	await create_timer(.53).timeout
	deck.toggle_play()
	assert(deck._music.stream_paused and deck._previous.stream_paused)
	deck.toggle_play()
	var prior := original.volume_linear
	deck.load_tape(CassetteDeck.BLUE, Vector2.ZERO)
	assert(deck._music == original and is_equal_approx(prior, deck._music.volume_linear))
	insert()
	await create_timer(.55).timeout
	deck.toggle_play()
	deck.load_tape(CassetteDeck.RED, Vector2.ZERO)
	insert()
	assert(not deck.playing and not deck._previous.playing)
	deck.toggle_play()
	deck.eject()
	assert(not deck._music.playing and deck._previous.stream == null)
	deck.queue_free()
	await create_timer(.25).timeout
	print("PASS swap, pause and eject")
	quit()


func insert() -> void:
	for i in 32:
		deck.tick_inventory(.02, true, true, "", Vector2.ZERO, Vector2(1280, 720))


func recovery() -> void:
	var t := 0.0
	while t < 10.0:
		await process_frame
		var dt := root.get_process_delta_time()
		t += dt
		deck.score.observe(dt, false, 0, false, 0)
	assert(deck.score.mood == Score.Mood.DAILY)
