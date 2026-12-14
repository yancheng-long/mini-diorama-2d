extends SceneTree

# Run with a live audio device and --script tools/verify_field.gd.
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
	g._clock_paused = true
	g._rain_timer = 1000
	g._immunity = 1000
	var max_angle := 0.0
	for rain in [0.0, 0.5, 1.0]:
		var prev: Dictionary = g.world.sample_lighting(0.0, rain)
		for k in range(1, 14401):
			var sample: Dictionary = g.world.sample_lighting(k / 600.0, rain)
			assert(sample.sun_dir.is_finite() and sample.sun_dir.is_normalized())
			max_angle = maxf(max_angle, prev.sun_dir.angle_to(sample.sun_dir))
			for key in ["ambient", "sun", "atmo_tint"]:
				var a: Color = prev[key]
				var b: Color = sample[key]
				assert(maxf(absf(a.r-b.r), maxf(absf(a.g-b.g),absf(a.b-b.b))) < 0.005)
			assert(absf(sample.shadow_gain - prev.shadow_gain) < 0.005)
			prev = sample
	assert(max_angle < 0.005)
	print("PASS full day, max radians per six seconds ", max_angle)
	assert(AudioServer.get_bus_index("Field") > 0)
	assert(AudioServer.get_bus_effect(0,0) is AudioEffectHardLimiter)
	for voice in g._field_audio._beds:
		assert(voice.playing and voice.stream.loop and voice.bus == &"Field")
	assert(g._field_audio._beds.size() == 4)
	var record := AudioEffectRecord.new()
	var slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, record)
	record.set_recording_active(true)
	g._hour = 17.5
	g._rain_active = false
	g._rain_intensity = 0.0
	Input.action_press("walk_right")
	var end := Time.get_ticks_msec() + 2000
	var footsteps := 0
	var previous: int = g._field_audio._last_step
	while Time.get_ticks_msec() < end:
		await process_frame
		var stepped: bool = previous != g._field_audio._last_step
		assert(stepped == g._gait.landed)
		previous = g._field_audio._last_step
		if stepped:
			footsteps += 1
	assert(footsteps > 1)
	print("PASS synchronized footfalls ", footsteps)
	g._rain_active = true
	g._lightning_cd = 1.0
	await create_timer(2.0).timeout
	Input.action_release("walk_right")
	g.combat.play_sfx(g.SFX_PAPER)
	await create_timer(0.5).timeout
	g.combat.play_sfx(g.SFX_BOX)
	await create_timer(0.5).timeout
	for i in 30:
		g.combat.play_sfx(g.SFX_COIN)
	var count := 0
	for voice in g.combat._effects.voices:
		if voice.playing and voice.stream == g.SFX_COIN:
			count += 1
	assert(count == 1)
	await create_timer(4.0).timeout
	assert(g._rain_intensity > 0.98)
	g.player_pos = WorldData.SHOP_INTERIOR_RECT.get_center()
	await create_timer(2.5).timeout
	assert(g._shelter > 0.98)
	assert(g._field_audio._beds[3].volume_linear > g._field_audio._beds[2].volume_linear)
	record.set_recording_active(false)
	var wav := record.get_recording()
	assert(wav != null and wav.get_length() > 9.0)
	var err := wav.save_to_wav(ProjectSettings.globalize_path("res://audit/" + prefix + "field_mix.wav"))
	assert(err == OK)
	AudioServer.remove_bus_effect(0, slot)
	print("PASS mixer, shelter, duplicate suppression, seconds ",wav.get_length())
	unload_current_scene()
	for frame in 20:
		await process_frame
		OS.delay_msec(10)
	quit()
