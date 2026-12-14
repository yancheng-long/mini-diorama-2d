extends SceneTree

# GPU/CPU parity, including negative tiles, elevated receivers and drifting wraps.
# Requires a rendered viewport. Use --fixed-fps 60 --script tools/verify_sky.gd.
const Clouds := preload("res://scripts/cloud_field.gd")
const SAMPLE_SIZE := Vector2i(128, 72)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var field := Clouds.new()
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
#include "res://shaders/clouds.gdshaderinc"
uniform vec2 ray;
uniform float height;
void fragment(){
	vec2 p = (UV - 0.5) * vec2(2057.0, 1440.0);
	float v = cloud_cover(p + height * ray);
	COLOR = vec4(vec3(v), 1.0);
}"""
	mat.shader = shader
	field.bind(mat)
	var viewport := SubViewport.new()
	viewport.size = SAMPLE_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var rect := ColorRect.new()
	rect.size = Vector2(SAMPLE_SIZE)
	rect.material = mat
	viewport.add_child(rect)
	var ray := Vector2(-1.22, 0.38)
	mat.set_shader_parameter("ray", ray)
	var error := 0.0
	for t in [0.0, 36.56, 36.58, 81.0, 43200.0]:
		var height := 0.0 if t == 0.0 else 119.0
		field.advance(t, 0.91, 0.12, ray)
		field.submit(mat)
		mat.set_shader_parameter("height", height)
		await RenderingServer.frame_post_draw
		var img := viewport.get_texture().get_image()
		assert(img != null)
		for y in SAMPLE_SIZE.y:
			for x in SAMPLE_SIZE.x:
				var uv := (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(SAMPLE_SIZE)
				var point := (uv - Vector2(0.5, 0.5)) * Vector2(2057, 1440)
				var expected := field.coverage(point, height)
				error = maxf(error, absf(expected - img.get_pixel(x, y).r))
				assert(absf(expected - field.coverage(point + ray * height)) < 0.0001)
	assert(error < 0.04, "Unexpected GPU cloud density: %s" % error)
	print("PASS cloud CPU/GPU max absolute error ", error)
	viewport.queue_free()
	var delta_max := 0.0
	var last := 0.0
	var low := 1.0
	var high := 0.0
	for frame in 7200:
		field.advance(float(frame) / 60.0, 1.0, 0.0, ray)
		var v := field.coverage(Vector2(-34, -34))
		low = minf(v, low)
		high = maxf(v, high)
		if frame:
			delta_max = maxf(delta_max, absf(v - last))
		last = v
	assert(delta_max < 0.06 and low < 0.1 and high > 0.9)
	field.advance(30.0, 1.0, 1.0, ray)
	assert(is_zero_approx(field.coverage(Vector2.ZERO)))
	print("PASS wrap / noon / night, maximum cloud change per 60 Hz frame ", delta_max)
	await verify_scene()
	quit()


func verify_scene() -> void:
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	g._clock_paused = true
	g._hour = 12.0
	g._rain_timer = 9999.0
	g._immunity = 9999.0
	g._update_lighting()
	g._zoom_goal = 1.55
	g.player_pos = Vector2(90, 90)
	for j in 80:
		g.crowd.spawn_resident(true, false, g.player_pos)
	for i in 125:
		await process_frame
	var renderer: StackRenderer2D = g._renderer
	var sig := renderer._static_sig
	var initial := renderer.clouds.drift
	for i in 120:
		await process_frame
		assert(renderer._static_sig == sig, "Moving residents reshuffled static submissions")
	assert(renderer.clouds.drift != initial)
	g.set_process(false)
	var fixed_cloud := renderer.clouds.coverage(Vector2(13, -30), 44.0)
	var fixed_drift := renderer.clouds.drift
	for i in 32:
		g._cam_angle = TAU * (i + 1) / 32.0
		g._cam_zoom = lerpf(1.55, 5.5, float(i) / 31.0)
		g._tick_camera(0.0)
		g._render_frame()
		await process_frame
		assert(renderer.clouds.drift == fixed_drift)
		assert(is_equal_approx(renderer.clouds.coverage(Vector2(13, -30), 44.0), fixed_cloud))
		assert(renderer._static_sig != sig, "Camera orientation must invalidate static draws")
		sig = renderer._static_sig
	print("PASS stable static ordering, moving clouds, 360 degree rotation and zoom")
	verify_shadow_and_wind(renderer)
	await verify_rain(g)
	unload_current_scene()
	for i in 20:
		await process_frame
		OS.delay_msec(10)


func verify_shadow_and_wind(renderer: StackRenderer2D) -> void:
	var saved := renderer.active_lights
	renderer.active_lights = [
		{"pos": Vector2(-76.0, 0.0), "radius": 148.0, "z": 24.0, "color": Color(1.85, 1.02, 0.42)},
		{"pos": Vector2(76.0, 0.0), "radius": 148.0, "z": 24.0, "color": Color(1.85, 1.02, 0.42)},
	]
	renderer._prepare_lights()
	var previous := renderer._local_shadow_projection(Vector2(-50.0, 0.0), 1.0)
	var max_motion := 0.0
	for i in range(-499, 501):
		var p := Vector2(i * 0.1, 0.0)
		var projection := renderer._local_shadow_projection(p, 1.0)
		assert(projection.z > 0.99 and projection.is_finite())
		if i == 0:
			assert(absf(projection.x) < 0.001)
		max_motion = maxf(max_motion, absf(projection.x - previous.x))
		previous = projection
	assert(max_motion < 0.02 and previous.x < -0.8)
	renderer.active_lights = []
	renderer._prepare_lights()
	assert(renderer._local_shadow_projection(Vector2.ZERO, 1.0) == Vector3.ZERO)
	renderer.active_lights = saved
	renderer._prepare_lights()
	var old_phase := renderer._leaf_phase
	renderer.advance_wind(0.0, renderer.wind_time, true)
	assert(renderer._leaf_phase == old_phase)
	for i in 60:
		renderer.advance_wind(1.0 / 60.0, 86400.0 + i / 60.0, i < 30)
		var shift := fposmod(renderer._leaf_phase - old_phase, 100.0 * TAU)
		assert(shift > 0.07 and shift < 0.09)
		old_phase = renderer._leaf_phase
	print("PASS opposing lights and gusts, maximum shadow shift per 0.1u ", max_motion)


func verify_rain(g: Node) -> void:
	# Verify one frame spanning each phase wrap plus long-session precision.
	var rates := Vector3(17.05, 16.92, 15.18)
	for rate in [17.05, 16.92, 15.18]:
		for t in [1024.0 / rate - 1.0 / 120.0, 43200.0, 86400.0]:
			var first: Vector3 = g._rain_phase(t)
			var next: Vector3 = g._rain_phase(t + 1.0 / 60.0)
			for i in 3:
				assert(first[i] >= 0.0 and first[i] < 1024.0)
				assert(absf(fposmod(next[i] - first[i], 1024.0) - rates[i] / 60.0) < 0.00015)
	# Static test surface isolates the actual rain shader from gameplay
	# animations. The same dark blue backdrop is used for each phase.
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 360)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var wall := ColorRect.new()
	wall.color = Color(0.12, 0.15, 0.21)
	wall.size = Vector2(vp.size)
	vp.add_child(wall)
	var rain := ColorRect.new()
	rain.size = wall.size
	var mat: ShaderMaterial = g._rain_mat.duplicate()
	rain.material = mat
	vp.add_child(rain)
	mat.set_shader_parameter("u_night_mix", 1.0)
	mat.set_shader_parameter("u_rain_intensity", 1.0)
	mat.set_shader_parameter("u_indoor_mix", 0.0)
	mat.set_shader_parameter("u_fall", Vector3.ZERO)
	mat.set_shader_parameter("u_mist_offset", Vector2.ZERO)
	await RenderingServer.frame_post_draw
	var a := vp.get_texture().get_image()
	mat.set_shader_parameter("u_fall", Vector3(1024, 1024, 1024))
	mat.set_shader_parameter("u_mist_offset", Vector2(1024, 1024))
	await RenderingServer.frame_post_draw
	var b := vp.get_texture().get_image()
	var diff := a.compute_image_metrics(b, false)
	# Metrics are in 8-bit channel values, not normalized floats.
	assert(diff["mean"] < 0.01 and diff["max"] <= 1.0, "Rain seam: %s" % diff)
	mat.set_shader_parameter("u_fall", g._rain_phase(1.0 / 60.0))
	await RenderingServer.frame_post_draw
	var c := vp.get_texture().get_image()
	var motion := a.compute_image_metrics(c, false)
	assert(motion["mean"] > 0.2, "No visible rain motion")
	print("PASS rain phase over 24h, 8-bit wrap error ", diff["mean"], " / motion ", motion["mean"])
	vp.queue_free()
