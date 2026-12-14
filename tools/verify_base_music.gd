extends SceneTree

# Real-time capture. The first seconds run the actual world with an empty deck.
const Score := preload("res://scripts/adaptive_score.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_identifier():
		quit(1)
		return
	var dest := "res://audit/" + args[0] + "_base.wav"
	if FileAccess.file_exists(dest):
		quit(1)
		return
	var probe := Score.new()
	probe.album("base")
	probe.advance(.01, 0.0)
	probe.target = Score.Mood.HOME
	probe.advance(.01, 7.95 * probe._beat)
	assert(probe.mood == Score.Mood.DAILY)
	probe.target = Score.Mood.ROAD
	probe.advance(.01, 8.01 * probe._beat)
	assert(probe.mood == Score.Mood.ROAD)
	probe.target = Score.Mood.FURY
	probe.advance(.01, 10.9 * probe._beat)
	assert(probe.mood == Score.Mood.ROAD)
	probe.advance(.01, 11.4 * probe._beat)
	assert(probe.fill_gain > 1.0 and probe.gains[5] == 0.0)
	probe.advance(.01, 12.1 * probe._beat)
	assert(probe.gains[5] > .95 and probe._rest_at == 192.0)
	print("PASS two-bar entry, superseded cue, pickup and downbeat")
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	var music = g._world_music
	var found := 0
	var ash_count := 0
	for item in g.rv.inner_containers[0].zones[1].items:
		if item.id == CassetteDeck.ASH:
			ash_count += int(item.count)
		if item.id == CassetteDeck.HOME:
			found += 1
	assert(ash_count == 1 and CassetteDeck.is_tape(CassetteDeck.ASH))
	assert(found == 1 and CassetteDeck.is_tape(CassetteDeck.HOME))
	assert(music.stream.get_sync_stream(0).resource_path.ends_with("/ash_bed.ogg"))
	print("PASS fridge home cassette and ash score")
	var bag: BackpackUI = g.hud.backpack
	var tape := bag.cassette_deck
	var vinyl := bag.turntable_deck
	await create_timer(1.35).timeout
	assert(tape.loaded_id.is_empty() and not tape._has_player)
	assert(music.playing and is_equal_approx(music.volume_linear, 2.0) and music.get_playback_position() > .5)
	print("PASS automatic empty-deck start")
	g.set_process(false)
	bag.set_process(false)
	var bus := AudioServer.get_bus_index("Music")
	var fx := AudioEffectRecord.new()
	var slot := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, fx)
	fx.set_recording_active(true)
	var fill := false
	for state in [0,1,2,3,4,0]:
		tape.score.target = state
		var t := 0.0
		var duration := 14.0 if state == 2 else 8.0
		while t < duration:
			await process_frame
			var dt := root.get_process_delta_time()
			t += dt
			music.update_score(dt, tape, vinyl, false)
			fill = fill or music.score.fill_gain > .6
			if state == 1 and t > 6.9:
				for i in [1,3,4,5,6]:
					assert(music.stream.get_sync_stream_volume(i) < -85.0)
		assert(music.score.mood == state)
		print("PASS ", Score.LABELS[state], " ", music.get_playback_position())
	assert(fill and music.get_child_count() == 0)
	fx.set_recording_active(false)
	var wav := fx.get_recording()
	assert(wav.get_length() > 52.0)
	var err := wav.save_to_wav(ProjectSettings.globalize_path(dest))
	assert(err == OK)
	AudioServer.remove_bus_effect(bus, slot)
	for id in [CassetteDeck.RED, CassetteDeck.BLUE, CassetteDeck.HOME, CassetteDeck.ASH]:
		tape.load_tape(id,Vector2.ZERO)
		for i in 36:
			tape.tick_inventory(.02,true,true,"",Vector2.ZERO,Vector2(1280,720))
			music.update_score(.02,tape,vinyl,false)
			await process_frame
		assert(music.stream_paused)
		tape.toggle_play()
		await create_timer(.3).timeout
		assert(tape.playing and tape._music.playing)
		if id == CassetteDeck.ASH:
			assert(tape.score._ash and tape.loaded_id == id)
			for channel in 7:
				assert(tape._music.stream.get_sync_stream(channel) == music.stream.get_sync_stream(channel))
			print("PASS ash cassette, seven synchronized stems")
		if id == CassetteDeck.HOME:
			assert(tape._music.stream.get_sync_stream(0).resource_path.ends_with("/base_bed.ogg"))
		tape.toggle_play()
		music.update_score(.02,tape,vinyl,false)
		assert(music.stream_paused)
		tape.eject()
		for i in 65:
			music.update_score(.02,tape,vinyl,false)
			await process_frame
		assert(music.playing and not music.stream_paused and is_equal_approx(music.volume_linear, 2.0))
	vinyl.playing = true
	vinyl._music.volume_linear = .85
	music.update_score(.5,tape,vinyl,false)
	assert(music.stream_paused)
	vinyl.playing = false
	music.update_score(1.3,tape,vinyl,false)
	assert(not music.stream_paused)
	unload_current_scene()
	await create_timer(.4).timeout
	print("PASS base instruments, metal fill, tapes, eject and vinyl")
	quit()
