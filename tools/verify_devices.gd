extends SceneTree

# Requires a live audio driver. Run at --max-fps 60 (not --fixed-fps).
# Records the real bus after effects. Limit back-to-back interactions in
# the sample so each sound can also be auditioned on its own.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var prefix := ""
	if not args.is_empty():
		if not args[0].is_valid_identifier():
			push_error("Invalid recording label")
			quit(1)
			return
		prefix = args[0] + "_"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://audit"))
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	g.set_process(false)
	var bag: BackpackUI = g.hud.backpack
	# Isolated decks use the real device methods, without depending on loot.
	var tape := CassetteDeck.new()
	var vinyl := TurntableDeck.new()
	root.add_child(tape)
	root.add_child(vinyl)
	tape.attach_badge(g.hud)
	vinyl.attach_badge(g.hud)
	await create_timer(.25).timeout
	var record := AudioEffectRecord.new()
	var slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, record)
	record.set_recording_active(true)
	bag.open_bag()
	await create_timer(.82).timeout
	assert(not bag._zip_sfx.voices.is_empty() and bag._zip_sfx.voices[0].stream == bag.SFX_ZIP_OPEN)
	bag.close_bag()
	await create_timer(.68).timeout
	g.do_interact({"kind":"door"})
	assert(g.world.door_open)
	await create_timer(.72).timeout
	g.do_interact({"kind":"door"})
	assert(not g.world.door_open)
	await create_timer(.58).timeout
	for cue in [g.SFX_LOCK_CLICK, g.SFX_LOCK_UNLOCK, g.SFX_SWITCH, g.SFX_EQUIP, g.SFX_WATER]:
		g.combat.play_sfx(cue, -4, 0)
		await create_timer(.48).timeout
	await create_timer(.26).timeout
	var origin: Vector2 = g._camera.position
	var impacts: Array[float] = []
	for side in [-1, 1]:
		impacts.append(record.get_recording().get_length())
		g._field_audio.play_at(g.SFX_DOOR_BANG, origin + Vector2(side * 138, 0), -6.0)
		await create_timer(.71).timeout
	g._field_audio.play_at(g.SFX_ZOMBIE_SHRIEK, origin + Vector2(-64, 0), -8.0)
	await create_timer(1.04).timeout
	g.combat.play_sfx(CombatSystem.SFX_GLASS, -5, 0)
	await create_timer(.96).timeout
	print("PASS zipper, doors and spatial cues")
	tape.load_tape(CassetteDeck.RED, Vector2.ZERO)
	vinyl.load_vinyl(TurntableDeck.CREAM, Vector2.ZERO)
	for deck in [tape, vinyl]:
		deck.tick_inventory(.016, true, true, "", Vector2.ZERO, Vector2(1280, 720))
		deck.toggle_play()
		assert(not deck.playing)
	for i in 38:
		tape.tick_inventory(1.0 / 60.0, true, true, "", Vector2.ZERO, Vector2(1280,720))
		vinyl.tick_inventory(1.0 / 60.0, true, true, "", Vector2.ZERO, Vector2(1280,720))
		await process_frame
	for deck in [tape, vinyl]:
		deck.toggle_play()
		await create_timer(1.73).timeout
		assert(deck.playing and deck._music.playing)
		deck.toggle_play()
		await create_timer(.2).timeout
		var pos: float = deck._music.get_playback_position()
		assert(pos > 1.3 and deck._music.stream_paused)
		await create_timer(.23).timeout
		assert(absf(deck._music.get_playback_position() - pos) < .05)
		deck.toggle_play()
		await create_timer(.49).timeout
		assert(deck._music.get_playback_position() > pos + .20)
		if deck == vinyl:
			vinyl.installed = true
			vinyl.world_mode = false
			vinyl.tick_inventory(.016, false, false, "", Vector2.ZERO, Vector2(1280,720))
			assert(vinyl.playing and vinyl._has_player)
			vinyl.update_proximity_audio(Vector2.ZERO, Vector2(260,0))
			assert(vinyl._music.volume_db <= -79)
			vinyl.update_proximity_audio(Vector2.ZERO, Vector2.ZERO)
			for frame in 60:
				vinyl.mix_with_tape(1.0 / 60.0, true)
			assert(vinyl.playing and vinyl._music.volume_db < -18.0)
			for frame in 90:
				vinyl.mix_with_tape(1.0 / 60.0, false)
			assert(vinyl._music.volume_db > .9)
		deck.eject()
		assert(not deck.playing and not deck._music.stream_paused and deck.loaded_id.is_empty())
		await create_timer(.43).timeout
	print("PASS independent deck playback, pause/resume, attenuation and eject")
	record.set_recording_active(false)
	var wav := record.get_recording()
	assert(wav != null and wav.get_length() > 14.0)
	assert(wav.stereo and wav.format == AudioStreamWAV.FORMAT_16_BITS)
	var left_db := channel_difference(wav, impacts[0])
	var right_db := channel_difference(wav, impacts[1])
	assert(left_db > 1.0 and right_db < -1.0)
	print("PASS directional balance (L minus R dB) ", left_db, " / ", right_db)
	var err := wav.save_to_wav(ProjectSettings.globalize_path("res://audit/" + prefix + "devices.wav"))
	assert(err == OK)
	AudioServer.remove_bus_effect(0, slot)
	print("PASS recorded ",wav.get_length()," seconds")
	# Jump to the end of the real stream. Pausing during rewind must hold
	# the reels, then resume once. Removing the paused device releases it.
	tape.load_tape(CassetteDeck.BLUE, Vector2.ZERO)
	for i in 32:
		tape.tick_inventory(.02, true, true, "", Vector2.ZERO, Vector2(1280, 720))
	tape.toggle_play()
	await create_timer(.1).timeout
	tape._music.seek(tape._music.stream.get_length() - .15)
	await create_timer(.35).timeout
	assert(tape.rewind_left > 0.0)
	tape.toggle_play()
	var remaining := tape.rewind_left
	await create_timer(.16).timeout
	assert(tape.rewind_left == remaining)
	tape.toggle_play()
	await create_timer(1.06).timeout
	assert(tape.playing and tape._music.playing and tape.rewind_left == 0.0)
	tape.toggle_play()
	tape.tick_inventory(.02, false, false, "", Vector2.ZERO, Vector2(1280, 720))
	assert(not tape._music.stream_paused and not tape._music.playing)
	print("PASS automatic tape rewind, hold and device loss")
	tape.queue_free()
	vinyl.queue_free()
	unload_current_scene()
	for frame in 20:
		await process_frame
		OS.delay_msec(10)
	quit()


func channel_difference(wav: AudioStreamWAV, start: float) -> float:
	var pcm := wav.data
	var left := 0.0
	var right := 0.0
	for frame in range(int(wav.mix_rate * start), int(wav.mix_rate * (start + .55))):
		left += pow(float(pcm.decode_s16(frame * 4)), 2.0)
		right += pow(float(pcm.decode_s16(frame * 4 + 2)), 2.0)
	assert(minf(left, right) > 0.0)
	return linear_to_db(sqrt(left / right))
