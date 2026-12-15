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
	var calm_dest := "res://audit/" + args[0] + "_calm.wav"
	if FileAccess.file_exists(dest) or FileAccess.file_exists(calm_dest):
		quit(1)
		return
	var probe := Score.new()
	# The downbeat and drum fill belong to the Ash cassette. The new
	# empty-deck piano intentionally fades to silence during combat.
	probe.album(CassetteDeck.ASH)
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
	assert(music.score._calm and is_equal_approx(music.score._beat, 60.0 / 68.0))
	for channel in 7:
		assert(music.stream.get_sync_stream(channel) == Score.CALM_TRACKS[channel + 1])
	print("PASS lower fridge Home and Ash, seven empty-deck piano stems")
	var bag: BackpackUI = g.hud.backpack
	var tape := bag.cassette_deck
	var vinyl := bag.turntable_deck
	await create_timer(1.35).timeout
	assert(tape.loaded_id.is_empty() and not tape._has_player)
	assert(music.playing and is_equal_approx(music.volume_linear, 2.0) and music.get_playback_position() > .5)
	print("PASS automatic empty-deck start")
	g.set_process(false)
	bag.set_process(false)
	# Residents can put the spawn point in TENSION. Wait through the next
	# eight-beat boundary and the four-beat fade before recording daily music.
	tape.score.target = Score.Mood.DAILY
	var settle := 0.0
	while (music.score.mood != Score.Mood.DAILY or music.score._duration > 0.0) and settle < 12.0:
		await process_frame
		var dt := root.get_process_delta_time()
		settle += dt
		music.update_score(dt, tape, vinyl, false)
	assert(music.score.mood == Score.Mood.DAILY and music.score._duration == 0.0)
	var bus := AudioServer.get_bus_index("Music")
	# Monitor the piano through the actual Music fader and master limiter.
	# A pre-fader 16-bit recorder would clip legal floating-point peaks
	# before the Music bus applies its -3 dB gain.
	var master := AudioServer.get_bus_index("Master")
	var master_slot := AudioServer.get_bus_effect_count(master)
	var fx := AudioEffectRecord.new()
	AudioServer.set_bus_solo(bus, true)
	AudioServer.add_bus_effect(master, fx)
	fx.set_recording_active(true)
	for cue in [[Score.Mood.DAILY, 2.0], [Score.Mood.TENSION, 4.0], [Score.Mood.FURY, 3.2], [Score.Mood.HOME, 11.5]]:
		var state: int = cue[0]
		tape.score.target = state
		var t := 0.0
		var duration: float = cue[1]
		while t < duration:
			await process_frame
			var dt := root.get_process_delta_time()
			t += dt
			music.update_score(dt, tape, vinyl, false)
			assert(music.score.fill_gain == 0.0)
		assert(music.score.mood == state)
		for channel in 6:
			assert(is_equal_approx(music.score.gains[channel], Score.CALM_MIX[state][channel]))
	fx.set_recording_active(false)
	var calm := fx.get_recording()
	assert(calm.get_length() > 19.0)
	var result := calm.save_to_wav(ProjectSettings.globalize_path(calm_dest))
	assert(result == OK)
	AudioServer.remove_bus_effect(master, master_slot)
	AudioServer.set_bus_solo(bus, false)
	print("PASS empty-deck combat silence and piano return")

	# Preserve the existing 54 s non-silent, five-theme capture and its
	# level checks, now through the actual deck that owns this arrangement.
	tape.score.target = Score.Mood.DAILY
	tape.load_tape(CassetteDeck.ASH, Vector2.ZERO)
	for i in 36:
		tape.tick_inventory(.02, true, true, "", Vector2.ZERO, Vector2(1280,720))
		music.update_score(.02, tape, vinyl, false)
		await process_frame
	assert(music.stream_paused)
	var slot := AudioServer.get_bus_effect_count(bus)
	fx = AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus, fx)
	fx.set_recording_active(true)
	tape.toggle_play()
	assert(tape.playing and tape.score._ash)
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
			fill = fill or tape.score.fill_gain > .6
			if state == 1 and t > 6.9:
				for i in [1,3,4,5,6]:
					assert(tape._music.stream.get_sync_stream_volume(i) < -85.0)
		assert(tape.score.mood == state and music.stream_paused)
		print("PASS Ash ", Score.LABELS[state], " ", tape._music.get_playback_position())
	assert(fill and music.get_child_count() == 0)
	fx.set_recording_active(false)
	var wav := fx.get_recording()
	assert(wav.get_length() > 52.0)
	var err := wav.save_to_wav(ProjectSettings.globalize_path(dest))
	assert(err == OK)
	AudioServer.remove_bus_effect(bus, slot)
	tape.eject()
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
				assert(tape._music.stream.get_sync_stream(channel) == Score.ASH_TRACKS[channel + 1])
				assert(tape._music.stream.get_sync_stream(channel) != music.stream.get_sync_stream(channel))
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
