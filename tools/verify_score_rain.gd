extends SceneTree

# Run in real time with --max-fps 60. Only the first rest is advanced.
const BUSES := ["Master", "Field", "Music"]


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_identifier():
		quit(1)
		return
	var prefix := "res://audit/" + args[0]
	for bus in BUSES:
		if FileAccess.file_exists(prefix + bus + ".wav"):
			push_error("Use a fresh capture name")
			quit(1)
			return
	var deck := CassetteDeck.new()
	root.add_child(deck)
	deck.attach_badge(root)
	var field := preload("res://scripts/field_audio.gd").new()
	root.add_child(field)
	deck.load_tape(CassetteDeck.RED, Vector2.ZERO)
	for i in 65:
		field.update_mix(.1, 0, 1, 0, false, null)
		deck.tick_inventory(.02, true, true, "", Vector2.ZERO, Vector2(1280, 720))
		await process_frame
	var tracks := {}
	for bus in BUSES:
		var record := AudioEffectRecord.new()
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), record)
		record.set_recording_active(true)
		tracks[bus] = record
	deck.toggle_play()
	deck.score._rest_at = 16.0
	var t := 0.0
	var hit := false
	var swapped := false
	var heard_fill := false
	while t < 42:
		await process_frame
		var dt := root.get_process_delta_time()
		t += dt
		if t >= 19 and not hit:
			deck.score.on_defeat()
			hit = true
		if t >= 29.5 and not swapped:
			deck.load_tape(CassetteDeck.BLUE, Vector2.ZERO)
			swapped = true
		deck.score.observe(dt, false, 40 if t > 35 else 0, t >= 16 and t < 19, 0)
		if t > 13 and t < 15:
			assert(deck.score.presence == 0.0 and deck.playing)
		if t > 17 and t < 18:
			assert(deck.score.presence == 1.0)
		if deck.score.fill_gain > .8:
			heard_fill = true
	assert(heard_fill and deck.score.mood == deck.score.Mood.ROAD)
	for bus in BUSES:
		tracks[bus].set_recording_active(false)
	for bus in BUSES:
		var wav: AudioStreamWAV = tracks[bus].get_recording()
		assert(wav.get_length() > 40 and wav.stereo)
		var result := wav.save_to_wav(ProjectSettings.globalize_path(prefix + bus + ".wav"))
		assert(result == OK)
		var id := AudioServer.get_bus_index(bus)
		AudioServer.remove_bus_effect(id, AudioServer.get_bus_effect_count(id) - 1)
		print(bus, " ", wav.get_length())
	deck.eject()
	deck.queue_free()
	field.queue_free()
	await create_timer(.3).timeout
	print("PASS rain, scheduled rest, danger wake-up, fill and swap")
	quit()
