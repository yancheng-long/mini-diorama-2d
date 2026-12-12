class_name StackRenderer2D
extends Node2D

# High-performance batched 2.5D Sprite Stacking renderer with:
# - True per-pixel 3D normal-mapped sunlight & dynamic multi-source point/spot lights
# - Crisp outer-edge pixel outline for interactables
# - Continuous, gap-free, uniform-alpha CanvasGroup projected sun & point-light shadows
# - Frustum culling & adaptive horde LOD

const SHADER_STACK := preload("res://shaders/stack_lighting.gdshader")
const SHADER_OUTLINE := preload("res://shaders/stack_outline.gdshader")
const MAX_LIGHTS := 16
const MAX_DARK_Z := 8
const Z_BUCKETS := 640
const Z_MIN_OFFSET := 32.0
const Z_BUCKET_SCALE := 2.0  # 0.5u precision covering z = -32..+287.5 (sunken lowlands -> overpasses -> 5+ story rooftops!)

var items: Array[Dictionary] = []
var tracers: Array[Dictionary] = []
var muzzle_flashes: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var sound_ripples: Array[Dictionary] = []
var dark_zombies: Array[Dictionary] = []
var leaves: Array[Dictionary] = []
var blood_pools: Array[Dictionary] = []
var active_lights: Array[Dictionary] = []
var player_pos_3d: Vector3 = Vector3.ZERO

var camera_rotation: float = 0.0
var layer_spacing: float = 0.85
var sun_dir: Vector3 = Vector3(0.55, 0.35, 0.75)
var sun_color: Color = Color(1.05, 0.88, 0.70)
var ambient_color: Color = Color(0.36, 0.38, 0.44)
var night_mix: float = 0.0
var wind_time: float = 0.0
var wind_strength: float = 1.0
var outline_color: Color = Color(0.95, 0.96, 0.98, 0.96)
var occ_tex: Texture2D = null
var occ_origin: Vector2 = Vector2.ZERO
var occ_ax: Vector2 = Vector2.RIGHT
var occ_ay: Vector2 = Vector2.DOWN
var occ_size: Vector2 = Vector2.ONE
var occ_params: Vector4 = Vector4(0.0, 0.0, 2.0, 0.0) # floor_z, ceil_z, step_len, active
var view_center: Vector2 = Vector2.ZERO
var view_half_extents: Vector2 = Vector2(360.0, 220.0)

var _stack_mat := ShaderMaterial.new()
var _outline_mat := ShaderMaterial.new()
var _visible_cache: Array[Dictionary] = []
var _view_up := Vector2.UP
var _view_right := Vector2.RIGHT
var _z_buckets: Array = []
var _blood_node := Node2D.new()
var _sun_shadow_group := CanvasGroup.new()
var _sun_shadow_node := Node2D.new()
var _sun_shadow_sig: int = -1
var _shadow_group := CanvasGroup.new()
var _shadow_node := Node2D.new()
var _static_node := Node2D.new()
var _static_items: Array[Dictionary] = []
var _static_sig: int = -1
var _dyn_items: Array[Dictionary] = []
var _meta_pool: Array[Dictionary] = []
var _outline_group := CanvasGroup.new()
var _outline_node := Node2D.new()
var _fx_node := Node2D.new()

var _u_pos: Array[Vector4] = []
var _u_col: Array[Vector4] = []
var _u_dir: Array[Vector2] = []
var _u_dark_z_pos: Array[Vector4] = []
var _u_dark_z_dir: Array[Vector2] = []
var _last_stack_occ_tex: Texture2D = null
var _last_ground_occ_tex: Texture2D = null
var _atlas := StackTextureAtlas.new()


func _ready() -> void:
	_stack_mat.shader = SHADER_STACK
	material = _stack_mat

	_u_pos.resize(MAX_LIGHTS)
	_u_col.resize(MAX_LIGHTS)
	_u_dir.resize(MAX_LIGHTS)
	for i in MAX_LIGHTS:
		_u_pos[i] = Vector4.ZERO
		_u_col[i] = Vector4.ZERO
		_u_dir[i] = Vector2.RIGHT
	_u_dark_z_pos.resize(MAX_DARK_Z)
	_u_dark_z_dir.resize(MAX_DARK_Z)
	for i in MAX_DARK_Z:
		_u_dark_z_pos[i] = Vector4.ZERO
		_u_dark_z_dir[i] = Vector2.RIGHT

	_z_buckets.resize(Z_BUCKETS)
	for b in Z_BUCKETS:
		_z_buckets[b] = []

	_blood_node.z_index = -8
	_blood_node.use_parent_material = false
	_blood_node.draw.connect(_draw_blood_pools)
	add_child(_blood_node)

	# Dedicated CanvasGroup for directional Sun shadows -> smooth dawn/dusk fade-in/out with ZERO night overhead!
	_sun_shadow_group.z_index = -6
	_sun_shadow_group.use_parent_material = false
	_sun_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, 0.34)
	add_child(_sun_shadow_group)

	_sun_shadow_node.use_parent_material = false
	_sun_shadow_node.draw.connect(_draw_sun_shadows)
	_sun_shadow_group.add_child(_sun_shadow_node)

	# Dedicated CanvasGroup for dynamic point-light & spotlight shadows -> smooth distance/cone fade-in/out!
	_shadow_group.z_index = -5
	_shadow_group.use_parent_material = false
	_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, 0.44)
	add_child(_shadow_group)

	_shadow_node.use_parent_material = false
	_shadow_node.draw.connect(_draw_light_shadows)
	_shadow_group.add_child(_shadow_node)

	# Flattened CanvasGroup for pure outer-contour-only silhouette outlines (zero internal slice lines!)
	_outline_mat.shader = SHADER_OUTLINE
	_outline_group.z_index = 2
	_outline_group.use_parent_material = false
	_outline_group.material = _outline_mat
	_outline_group.fit_margin = 16.0
	add_child(_outline_group)

	_outline_node.use_parent_material = false
	_outline_node.draw.connect(_draw_outlines)
	_outline_group.add_child(_outline_node)

	_fx_node.z_index = 10
	_fx_node.use_parent_material = false
	_fx_node.draw.connect(_draw_fx)
	add_child(_fx_node)

	_static_node.z_index = -1
	_static_node.use_parent_material = true
	_static_node.draw.connect(_draw_static_cache)
	add_child(_static_node)


func sync_and_redraw(ground_mat: ShaderMaterial) -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	_view_up = up_dir
	_view_right = -up_dir.orthogonal()
	var down_dir := -up_dir
	# Rotation-safe frustum radius so rotating the camera NEVER pops wide buildings or items near edges!
	var view_rad := view_half_extents.length() + 340.0

	_visible_cache.clear()
	for item in items:
		var op: float = item.get("opacity", 1.0)
		if op <= 0.004:
			continue
		var p: Vector2 = item.pos
		if absf(p.x - view_center.x) > view_rad or absf(p.y - view_center.y) > view_rad:
			continue
		item._depth = down_dir.dot(p) + float(item.get("depth_bias", 0.0))
		_visible_cache.append(item)
	_visible_cache.sort_custom(_sort_depth)

	var count := mini(active_lights.size(), MAX_LIGHTS)
	for i in count:
		var l: Dictionary = active_lights[i]
		var lp: Vector2 = l.pos
		var lz: float = l.z
		var rad: float = l.radius
		var col: Color = l.color
		var cone: float = l.get("cone_cos", -1.0)
		var ldir: Vector2 = l.get("dir", Vector2.RIGHT)
		_u_pos[i] = Vector4(lp.x, lp.y, lz, rad)
		_u_col[i] = Vector4(col.r, col.g, col.b, cone)
		_u_dir[i] = ldir

	var sun_v3 := Vector3(sun_color.r, sun_color.g, sun_color.b)
	var amb_v3 := Vector3(ambient_color.r, ambient_color.g, ambient_color.b)

	_stack_mat.set_shader_parameter("u_sun_dir", sun_dir)
	_stack_mat.set_shader_parameter("u_sun_color", sun_v3)
	_stack_mat.set_shader_parameter("u_ambient_color", amb_v3)
	_stack_mat.set_shader_parameter("u_up_dir", up_dir)
	_stack_mat.set_shader_parameter("u_wind_strength", wind_strength)
	_stack_mat.set_shader_parameter("u_sun_proj", WorldData.shadow_proj_vec(sun_dir))
	_stack_mat.set_shader_parameter("u_shadow_step", layer_spacing)
	_stack_mat.set_shader_parameter("u_light_count", count)
	_stack_mat.set_shader_parameter("u_light_pos", _u_pos)
	_stack_mat.set_shader_parameter("u_light_col", _u_col)
	_stack_mat.set_shader_parameter("u_light_dir", _u_dir)
	if occ_tex != null and occ_tex != _last_stack_occ_tex:
		_stack_mat.set_shader_parameter("u_occ_map", occ_tex)
		_last_stack_occ_tex = occ_tex
	_stack_mat.set_shader_parameter("u_occ_origin", occ_origin)
	_stack_mat.set_shader_parameter("u_occ_ax", occ_ax)
	_stack_mat.set_shader_parameter("u_occ_ay", occ_ay)
	var dz_count := mini(dark_zombies.size(), MAX_DARK_Z)
	for i in dz_count:
		var dz: Dictionary = dark_zombies[i]
		var zp: Vector2 = dz.pos
		_u_dark_z_pos[i] = Vector4(zp.x, zp.y, float(dz.z), float(dz.alpha))
		_u_dark_z_dir[i] = Vector2(dz.dir)

	_stack_mat.set_shader_parameter("u_occ_size", occ_size)
	_stack_mat.set_shader_parameter("u_occ_params", occ_params)
	_stack_mat.set_shader_parameter("u_player_pos", player_pos_3d)
	_stack_mat.set_shader_parameter("u_dark_z_count", dz_count)
	_stack_mat.set_shader_parameter("u_dark_z_pos", _u_dark_z_pos)
	_stack_mat.set_shader_parameter("u_dark_z_dir", _u_dark_z_dir)

	if ground_mat != null:
		ground_mat.set_shader_parameter("u_sun_dir", sun_dir)
		ground_mat.set_shader_parameter("u_sun_color", sun_v3)
		ground_mat.set_shader_parameter("u_ambient_color", amb_v3)
		ground_mat.set_shader_parameter("u_light_count", count)
		ground_mat.set_shader_parameter("u_light_pos", _u_pos)
		ground_mat.set_shader_parameter("u_light_col", _u_col)
		ground_mat.set_shader_parameter("u_light_dir", _u_dir)
		if occ_tex != null and occ_tex != _last_ground_occ_tex:
			ground_mat.set_shader_parameter("u_occ_map", occ_tex)
			_last_ground_occ_tex = occ_tex
		ground_mat.set_shader_parameter("u_occ_origin", occ_origin)
		ground_mat.set_shader_parameter("u_occ_ax", occ_ax)
		ground_mat.set_shader_parameter("u_occ_ay", occ_ay)
		ground_mat.set_shader_parameter("u_occ_size", occ_size)
		ground_mat.set_shader_parameter("u_occ_params", occ_params)
		ground_mat.set_shader_parameter("u_player_pos", player_pos_3d)
		ground_mat.set_shader_parameter("u_dark_z_count", dz_count)
		ground_mat.set_shader_parameter("u_dark_z_pos", _u_dark_z_pos)
		ground_mat.set_shader_parameter("u_dark_z_dir", _u_dark_z_dir)

	# Smooth dawn/dusk fade for directional Sun shadows (hidden completely at deep night -> zero GPU cost!)
	var sun_strength := clampf(1.0 - night_mix * 1.15, 0.0, 1.0)
	var sun_fade := smoothstep(0.02, 0.42, sun_strength)
	_sun_shadow_group.visible = sun_fade > 0.005
	if _sun_shadow_group.visible:
		_sun_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, 0.36 * sun_fade)
		_sun_shadow_node.queue_redraw()

	# Dynamic point/spotlight shadows (hidden when no lights are active -> zero daytime cost!)
	_shadow_group.visible = active_lights.size() > 0
	if _shadow_group.visible:
		_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, lerpf(0.36, 0.48, night_mix))
		_shadow_node.queue_redraw()

	_blood_node.queue_redraw()
	for item in _visible_cache:
		var t: Texture2D = item.tex
		if t != null:
			_atlas.lookup(t, int(item.slices), int(item.rows))
	_atlas.flush()
	# Partition strictly low-height static props? Better: check static signature for caching
	# items flagged static/building/street-furniture when they don't sway or move!
	_static_items.clear()
	_dyn_items.clear()
	var s_sig := int(round(camera_rotation * 1000.0)) * 73856093
	s_sig ^= int(floor(view_center.x / 128.0)) * 19349663
	s_sig ^= int(floor(view_center.y / 128.0)) * 83492791
	for item in _visible_cache:
		var sw_f := float(item.get("wind_sway", 0.0))
		var t_ref: Texture2D = item.tex
		var is_cacheable := (
			sw_f <= 0.0
			and not bool(item.get("outline_only", false))
			and not bool(item.get("indoor_shadow", false))
			and not item.has("glass_panes")
			and int(item.get("crack_stage", 0)) == 0
			and float(item.get("flash", 0.0)) <= 0.001
			and float(item.get("holo", 0.0)) <= 0.001
			and t_ref != null
			and int(item.get("z_offset", 0.0)) <= 0.5
			and ("prop_yj_" in t_ref.resource_path or "env_overpass_pier" in t_ref.resource_path or "lamp" in t_ref.resource_path or "building_" in t_ref.resource_path or "apt_base" in t_ref.resource_path or "apt_wing" in t_ref.resource_path or "barber_shell" in t_ref.resource_path)
		)
		if is_cacheable:
			_static_items.append(item)
			var ip: Vector2 = item.pos
			s_sig ^= int(round(ip.x)) * 31 + int(round(ip.y)) * 17 + int(round(float(item.get("opacity", 1.0)) * 100.0)) * 13 + int(item.slices)
		else:
			_dyn_items.append(item)
	if s_sig != _static_sig:
		_static_sig = s_sig
		_static_node.queue_redraw()
	queue_redraw()
	_outline_mat.set_shader_parameter("outline_color", outline_color)
	_outline_node.queue_redraw()
	_fx_node.queue_redraw()


func _draw_blood_pools() -> void:
	var max_dx := view_half_extents.x + 88.0
	var max_dy := view_half_extents.y + 88.0
	var dark_col := Color(0.32, 0.03, 0.04, 0.92)
	for bp in blood_pools:
		var p: Vector2 = bp.pos
		if absf(p.x - view_center.x) > max_dx or absf(p.y - view_center.y) > max_dy:
			continue
		var r: float = bp.radius
		if r < 0.7:
			continue
		# Crisp pixel-snapped organic irregular blood pool (zero smooth circles!)
		var cx := floorf(p.x)
		var cy := floorf(p.y)
		var seed_f := float(bp.get("seed", int(absf(p.x * 13.0 + p.y * 29.0)) % 997))
		var ir := int(ceilf(r * 1.25))
		for dy in range(-ir, ir + 1):
			var span_start := 9999
			var span_end := -9999
			for dx in range(-ir, ir + 1):
				var ang := atan2(float(dy), float(dx))
				var wob := 0.78 + 0.24 * sin(ang * 3.0 + seed_f) + 0.18 * cos(ang * 5.0 - seed_f * 1.7) + 0.12 * sin(ang * 2.0 + seed_f * 0.6)
				var rr := r * wob
				if float(dx * dx + dy * dy) <= rr * rr:
					if span_start == 9999:
						span_start = dx
					span_end = dx
				elif span_start != 9999:
					_blood_node.draw_rect(Rect2(cx + float(span_start), cy + float(dy), float(span_end - span_start + 1), 1.0), dark_col)
					span_start = 9999
			if span_start != 9999:
				_blood_node.draw_rect(Rect2(cx + float(span_start), cy + float(dy), float(span_end - span_start + 1), 1.0), dark_col)
		# Irregular stray pixel blood splatters flicked around the puddle perimeter
		if r >= 2.2:
			var drops := mini(6, int(r * 0.75))
			for k in drops:
				var da := seed_f * 1.37 + float(k) * 2.39996
				var dist := r * (1.12 + 0.35 * fposmod(sin(da * 4.1) * 43.7, 1.0))
				var sx := floorf(cx + cos(da) * dist)
				var sy := floorf(cy + sin(da) * dist)
				var sz := 2.0 if (k % 3 == 0 and r > 5.0) else 1.0
				_blood_node.draw_rect(Rect2(sx, sy, sz, 1.0), dark_col)


func _tree_wind_sample(pos: Vector2, frac: float, sway: float, trunk_frac: float) -> Vector4:
	# Returns Vector4(dx, dy, drot, leaf_weight) — trunk stays 100% still, canopy has ultra-gentle breeze breath while leaves rustle!
	var w := smoothstep(trunk_frac, 1.0, frac)
	if w <= 0.001:
		return Vector4.ZERO
	var phase := wind_time * 1.35 + pos.x * 0.032 + pos.y * 0.021 + frac * 1.35
	var wave := sin(phase) + 0.30 * sin(phase * 1.97 + 1.15)
	var amp := w * sway * clampf(wind_strength, 0.5, 1.65)
	return Vector4(wave * 0.22 * amp, cos(phase * 0.82 + 0.4) * 0.10 * amp, sin(phase * 0.75) * 0.004 * amp, w)


func _sweep_reaches_view(start: Vector2, end: Vector2, radius: float) -> bool:
	# All slices lie along this sweep. A circle enclosing the whole footprint
	# covers arbitrary rotations, split-body poses and pixel rasterization.
	var a := start - view_center
	var b := end - view_center
	var limit_x := view_half_extents.x + radius
	var ax := a.dot(_view_right)
	var bx := b.dot(_view_right)
	if minf(ax, bx) > limit_x or maxf(ax, bx) < -limit_x:
		return false
	var limit_y := view_half_extents.y + radius
	var ay := a.dot(_view_up)
	var by := b.dot(_view_up)
	return minf(ay, by) <= limit_y and maxf(ay, by) >= -limit_y


func _draw_sun_shadows() -> void:
	# Directional Sun Shadows (CanvasGroup self_modulate smoothly fades them in at dawn & out at dusk!)
	var proj := WorldData.shadow_proj_vec(sun_dir)
	for item in _visible_cache:
		if item.get("no_shadow", false) or item.get("z_offset", 0.0) > 4.0:
			continue
		var op: float = float(item.get("opacity", 1.0))
		if op <= 0.02:
			continue
		# Smoothly fade shadow when an object/roof itself fades in or out!
		var sh_a := op * op
		var sh_col := Color(0.02, 0.03, 0.05, sh_a)
		var tex: Texture2D = item.tex
		var slices: int = item.slices
		var rows: int = item.rows
		var row: int = item.row
		var sw := float(tex.get_width()) / float(slices)
		var sh := float(tex.get_height()) / float(rows)
		var sub: Rect2 = item.get("sub_rect", Rect2(0, 0, sw, sh))
		var sc: Vector2 = item.scale
		var sp_mul: float = item.spacing_mul
		var dst := Rect2(-sub.size.x * 0.5, -sub.size.y * 0.5, sub.size.x, sub.size.y)
		var step_h := layer_spacing * sp_mul * sc.y

		var split_l: int = item.get("split_layer", -1)
		var u_rot: float = item.get("upper_rot", item.rot)
		var u_row: int = item.get("upper_row", row)
		var wind_sway := float(item.get("wind_sway", 0.0))
		var trunk_frac := float(item.get("wind_trunk_frac", 0.34))
		var p: Vector2 = item.pos
		var radius := (sub.size * sc).length() * 0.5 + 3.0 + absf(wind_sway)
		if not _sweep_reaches_view(p, p + proj * (float(slices - 1) * step_h), radius):
			continue
		var inv_max := 1.0 / float(maxi(1, slices - 1))
		var stride := 2 if slices >= 24 else 1
		var ae := _atlas.lookup(tex, slices, rows)
		var use_atlas := not ae.is_empty()
		var draw_tex: Texture2D = ae.tex if use_atlas else tex
		var origins: Array = ae.origins if use_atlas else []
		var i := 0
		while i < slices:
			var is_up := (split_l >= 0 and i >= split_l)
			var r_use := u_row if is_up else row
			var ang_use := u_rot if is_up else float(item.rot)
			var src_pos := (Vector2(origins[r_use * slices + i]) + sub.position) if use_atlas else Vector2(i * sw + sub.position.x, r_use * sh + sub.position.y)
			var src := Rect2(src_pos, sub.size)
			var off := proj * (float(i) * step_h)
			var cur_stride := stride
			if wind_sway > 0.0:
				var frac := float(i) * inv_max
				if frac >= trunk_frac:
					# Project every 3rd porous canopy slice with synchronized wind sway -> moving dappled Komorebi ground shadows!
					var ws := _tree_wind_sample(item.pos, frac, wind_sway, trunk_frac)
					off += Vector2(ws.x, ws.y)
					ang_use += ws.z
					cur_stride = 3
			_sun_shadow_node.draw_set_transform(p + off, ang_use, sc)
			_sun_shadow_node.draw_texture_rect_region(draw_tex, dst, src, sh_col)
			i += cur_stride


func _draw_light_shadows() -> void:
	# Point-Light & Spotlight Shadows with smooth continuous distance, cone-edge & intensity fade-in/out!
	if active_lights.is_empty():
		return
	var sun_strength := clampf(1.0 - night_mix * 1.15, 0.0, 1.0)
	var point_night_fade := smoothstep(0.45, 0.02, sun_strength)

	for item in _visible_cache:
		var slices: int = item.slices
		if slices >= 30 or item.get("no_shadow", false) or item.get("z_offset", 0.0) > 4.0:
			continue
		var op: float = float(item.get("opacity", 1.0))
		if op <= 0.02:
			continue
		var best_fade := 0.0
		var best_dir := Vector2.ZERO
		var best_ratio := 0.85
		var p: Vector2 = item.pos
		for l in active_lights:
			var is_spot: bool = float(l.get("cone_cos", -1.0)) > -0.5
			var time_fade := 1.0 if is_spot else point_night_fade
			if time_fade <= 0.01:
				continue
			var lp: Vector2 = l.pos
			var rad: float = l.radius
			var d := p.distance_to(lp)
			if d <= 2.5 or d >= rad:
				continue
			# Smooth fade-in near lamppost center & smooth fade-out near light radius edge (ZERO sudden pop!)
			var dist_fade := smoothstep(2.5, 9.5, d) * smoothstep(rad, rad * 0.62, d)
			var cone_fade := 1.0
			if is_spot:
				var to_p := (p - lp) / d
				var cone: float = l.get("cone_cos", -1.0)
				cone_fade = smoothstep(cone - 0.10, cone + 0.16, to_p.dot(l.get("dir", Vector2.RIGHT)))
				if cone_fade <= 0.01:
					continue
			var att := 1.0 - (d / rad)
			var col: Color = l.color
			var raw_w := att * att * maxf(col.r, maxf(col.g, col.b)) * (1.45 if is_spot else 1.0)
			var w_fade := smoothstep(0.03, 0.24, raw_w) * dist_fade * cone_fade * time_fade
			if w_fade > best_fade:
				best_fade = w_fade
				best_dir = (p - lp) / d
				best_ratio = clampf(d / maxf(9.0, float(l.z)), 0.55, 1.85) if is_spot else clampf(d / maxf(14.0, float(l.z)), 0.35, 1.35)

		if best_fade > 0.015:
			var f_comb := clampf(best_fade * op, 0.0, 1.0)
			# Quadratic per-slice alpha + smooth length emergence so shadows glide in/out seamlessly with ZERO pop!
			var slice_a := f_comb * f_comb
			var len_scale := lerpf(0.28, 1.0, smoothstep(0.0, 0.55, f_comb))
			var sh_col := Color(0.02, 0.03, 0.05, slice_a)
			var tex: Texture2D = item.tex
			var rows: int = item.rows
			var row: int = item.row
			var sw := float(tex.get_width()) / float(slices)
			var sh := float(tex.get_height()) / float(rows)
			var sc: Vector2 = item.scale
			var sp_mul: float = item.spacing_mul
			var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
			var step_h := layer_spacing * sp_mul * sc.y
			var shadow_end := p + best_dir * (float(slices - 1) * step_h * best_ratio * len_scale)
			var radius := (Vector2(sw, sh) * sc).length() * 0.5 + 3.0
			if not _sweep_reaches_view(p, shadow_end, radius):
				continue
			var split_l: int = item.get("split_layer", -1)
			var u_rot: float = item.get("upper_rot", item.rot)
			var u_row: int = item.get("upper_row", row)
			var ae := _atlas.lookup(tex, slices, rows)
			var use_atlas := not ae.is_empty()
			var draw_tex: Texture2D = ae.tex if use_atlas else tex
			var origins: Array = ae.origins if use_atlas else []
			var i := 0
			while i < slices:
				var is_up := (split_l >= 0 and i >= split_l)
				var r_use := u_row if is_up else row
				var ang_use := u_rot if is_up else float(item.rot)
				var src_pos := Vector2(origins[r_use * slices + i]) if use_atlas else Vector2(i * sw, r_use * sh)
				var src := Rect2(src_pos, Vector2(sw, sh))
				var off := best_dir * (float(i) * step_h * best_ratio * len_scale)
				_shadow_node.draw_set_transform(p + off, ang_use, sc)
				_shadow_node.draw_texture_rect_region(draw_tex, dst, src, sh_col)
				i += 1


func _draw_glass_pane(pane: PackedVector3Array, band: int, tex: Texture2D, origin: Vector2, up_dir: Vector2) -> void:
	# Split only for depth ordering. Each half is one continuous sloped surface.
	var t0 := float(band) * 0.5
	var t1 := t0 + 0.5
	var vertices := [
		pane[0].lerp(pane[2], t0), pane[1].lerp(pane[3], t0),
		pane[1].lerp(pane[3], t1), pane[0].lerp(pane[2], t1),
	]
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for vertex: Vector3 in vertices:
		points.append(origin + Vector2(vertex.x, vertex.y) + up_dir * vertex.z)
		colors.append(Color((vertex.z + Z_MIN_OFFSET) / 320.0, 0.0, 0.0, 1.0))
	if absf((points[1] - points[0]).cross(points[3] - points[0])) <= 0.001:
		return
	var uvs := PackedVector2Array([Vector2(0.0, 1.0 - t0), Vector2(1.0, 1.0 - t0), Vector2(1.0, 1.0 - t1), Vector2(0.0, 1.0 - t1)])
	draw_set_transform(Vector2.ZERO)
	draw_polygon(points, colors, uvs, tex)


func _draw_static_cache() -> void:
	# Rebuilt ONLY when camera rotates/pans across a cell or a static prop opacity changes!
	# Godot replays the compiled C++ RenderList on all other frames at ~0.05 ms CPU cost.
	var up_dir := Vector2.UP.rotated(camera_rotation)
	for b in Z_BUCKETS:
		(_z_buckets[b] as Array).clear()
	var n := _static_items.size()
	var s_meta: Array[Dictionary] = []
	s_meta.resize(n)
	for idx in n:
		var item := _static_items[idx]
		var tex: Texture2D = item.tex
		var slices: int = item.slices
		var rows: int = item.rows
		var row: int = item.row
		var sw := float(tex.get_width()) / float(slices)
		var sh := float(tex.get_height()) / float(rows)
		var sub: Rect2 = item.get("sub_rect", Rect2(0, 0, sw, sh))
		var sc: Vector2 = item.scale
		var step := layer_spacing * float(item.spacing_mul) * sc.y
		var base_z: float = item.get("z_offset", 0.0)
		var lod_step: int = item.lod_step
		var ae := _atlas.lookup(tex, slices, rows)
		s_meta[idx] = {
			"tex": tex, "atlas_tex": ae.get("tex", null), "atlas_origins": ae.get("origins", []),
			"sw": sw, "sh": sh, "sub": sub,
			"dst": Rect2(-sub.size.x * 0.5, -sub.size.y * 0.5, sub.size.x, sub.size.y),
			"pos": Vector2(item.pos), "rot": float(item.rot), "sc": sc,
			"row": row, "slices": slices, "opacity": float(item.get("opacity", 1.0)),
		}
		var i := 0
		while i < slices:
			var z_h := base_z + float(i) * step
			var bin := clampi(int(round((z_h + Z_MIN_OFFSET) * Z_BUCKET_SCALE)), 0, Z_BUCKETS - 1)
			var bucket: Array = _z_buckets[bin]
			bucket.append(idx)
			bucket.append(i)
			bucket.append(z_h)
			i += lod_step
	for b in Z_BUCKETS:
		var bucket: Array = _z_buckets[b]
		var b_len := bucket.size()
		if b_len == 0:
			continue
		var k := 0
		while k < b_len:
			var idx: int = bucket[k]
			var i: int = bucket[k + 1]
			var z_h: float = bucket[k + 2]
			k += 3
			var m := s_meta[idx]
			var sub: Rect2 = m.sub
			var a_tex: Texture2D = m.atlas_tex
			var use_atlas := a_tex != null
			var src_pos := Vector2(m.atlas_origins[int(m.row) * int(m.slices) + i]) + sub.position if use_atlas else Vector2(i * float(m.sw) + sub.position.x, int(m.row) * float(m.sh) + sub.position.y)
			var enc := Color(clampf((z_h + Z_MIN_OFFSET) / 320.0, 0.0, 1.0), 0.0, 0.0, float(m.opacity))
			_static_node.draw_set_transform(Vector2(m.pos) + up_dir * z_h, float(m.rot), Vector2(m.sc))
			_static_node.draw_texture_rect_region(a_tex if use_atlas else m.tex, m.dst, Rect2(src_pos, sub.size), enc)


func _draw() -> void:
	# Exact Global Z-Slice Painter's Algorithm (dynamic items only; static props live in _static_node!):
	var up_dir := Vector2.UP.rotated(camera_rotation)

	for b in Z_BUCKETS:
		(_z_buckets[b] as Array).clear()

	# Pre-compute per-item metadata once and push each slice into its exact height bucket
	var d_list := _dyn_items
	var meta_list: Array[Dictionary] = []
	meta_list.resize(d_list.size())
	for idx in d_list.size():
		var item := d_list[idx]
		if bool(item.get("outline_only", false)):
			continue
		var tex: Texture2D = item.tex
		var slices: int = item.slices
		var rows: int = item.rows
		var row: int = item.row
		var sw := float(tex.get_width()) / float(slices)
		var sh := float(tex.get_height()) / float(rows)
		var sub: Rect2 = item.get("sub_rect", Rect2(0, 0, sw, sh))
		var sc: Vector2 = item.scale
		var step := layer_spacing * float(item.spacing_mul) * sc.y
		var base_z: float = item.get("z_offset", 0.0)
		var lod_step: int = item.lod_step
		var inv_max := 1.0 / float(maxi(1, slices - 1))
		var lean := Vector2(item.lean_vec)
		var sway := float(item.get("wind_sway", 0.0))
		var has_grade := item.has("surface_grade")
		var grade := float(item.get("surface_grade", 0.0))
		var indoor_shadow := bool(item.get("indoor_shadow", false))
		var crack_stage := int(item.get("crack_stage", 0))
		var p: Vector2 = item.pos
		var start := p + up_dir * base_z
		var end := start + up_dir * (step * float(slices - 1)) + lean * 5.0
		var radius := (sub.size * sc).length() * 0.5 + 3.0 + absf(sway)
		if grade != 0.0:
			radius += (absf(sub.size.x * sc.x) * 0.5 + 1.0) * absf(grade)
		# Indoor shadows and crack strokes can extend beyond the sprite footprint.
		if not indoor_shadow and crack_stage == 0 and not _sweep_reaches_view(start, end, radius):
			continue
		var ae := _atlas.lookup(tex, slices, rows)
		meta_list[idx] = {
			"tex": tex, "atlas_tex": ae.get("tex", null), "atlas_origins": ae.get("origins", []),
			"sw": sw, "sh": sh, "sub": sub,
			"pos": p, "rot": float(item.rot), "rows": rows, "slices": slices,
			"has_grade": has_grade, "grade": grade, "holo": float(item.get("holo", 0.0)),
			"dst": Rect2(-sub.size.x * 0.5, -sub.size.y * 0.5, sub.size.x, sub.size.y),
			"sc": sc, "row": row, "flash": float(item.flash), "crack_stage": crack_stage,
			"lean_vec": lean, "opacity": float(item.get("opacity", 1.0)),
			"split_l": int(item.get("split_layer", -1)),
			"u_rot": float(item.get("upper_rot", item.rot)),
			"u_row": int(item.get("upper_row", row)),
			"wind_sway": sway,
			"wind_trunk_frac": float(item.get("wind_trunk_frac", 0.34)),
			"inv_max": inv_max,
		}
		if item.has("glass_panes"):
			meta_list[idx]["glass_panes"] = item.glass_panes
			meta_list[idx]["glass_tex"] = item.glass_tex
			var panes: Array = item.glass_panes
			for pane_idx in panes.size():
				var pane: PackedVector3Array = panes[pane_idx]
				for band in 2:
					var z := lerpf(pane[0].z, pane[2].z, 0.25 + float(band) * 0.5)
					var glass_bin := clampi(int(round((z + Z_MIN_OFFSET) * Z_BUCKET_SCALE)), 0, Z_BUCKETS - 1)
					var glass_bucket: Array = _z_buckets[glass_bin]
					glass_bucket.append(idx)
					glass_bucket.append(-2 - pane_idx * 2 - band)
					glass_bucket.append(z)
		if indoor_shadow:
			# Place shadow at base_z + 1.35 -> strictly ABOVE the 2-slice floor slab (z=0..1 -> +0.89)
			# and strictly UNDER the character's body! Works on Ground, 1F..5F, Balconies, Rooftop & RV!
			var sh_z := base_z + 1.35
			var sh_bin := clampi(int(round((sh_z + Z_MIN_OFFSET) * Z_BUCKET_SCALE)), 0, Z_BUCKETS - 1)
			var sb: Array = _z_buckets[sh_bin]
			sb.append(idx)
			sb.append(-1)
			sb.append(sh_z)
		var i := 0
		while i < slices:
			var z_h := base_z + float(i) * step
			var sort_z := z_h
			if i < 6 and has_grade:
				# Adjacent ramp strips can differ in center Z by an entire strip's rise.
				# Their concrete undersides must still sort behind the shared asphalt.
				sort_z -= 6.0
			var bin := clampi(int(round((sort_z + Z_MIN_OFFSET) * Z_BUCKET_SCALE)), 0, Z_BUCKETS - 1)
			var bucket: Array = _z_buckets[bin]
			bucket.append(idx)
			bucket.append(i)
			bucket.append(z_h)
			i += lod_step

	# Draw all buckets strictly from lowest Z to highest Z!
	var sun_proj := WorldData.shadow_proj_vec(sun_dir)
	var sun_str := clampf(1.0 - night_mix * 1.15, 0.0, 1.0)
	var sun_fade := smoothstep(0.02, 0.42, sun_str)
	for b in Z_BUCKETS:
		var bucket: Array = _z_buckets[b]
		var b_len := bucket.size()
		if b_len == 0:
			continue
		var k := 0
		while k < b_len:
			var idx: int = bucket[k]
			var i: int = bucket[k + 1]
			var z_h: float = bucket[k + 2]
			k += 3

			var m := meta_list[idx]
			if i < -1:
				var band_index := -i - 2
				_draw_glass_pane(m.glass_panes[band_index / 2], band_index % 2, m.glass_tex, m.pos, up_dir)
				continue
			if i == -1:
				# Exact 1-Pass 24-Slice Pixel-Art Shadow Union (100% identical to outdoor street CanvasGroup shadow!)
				if sun_fade > 0.01:
					var s_base: Vector2 = m.pos + up_dir * z_h
					var s_sc: Vector2 = m.sc
					var s_op: float = m.opacity
					var s_tex: Texture2D = m.tex
					var s_rows: int = int(m.rows)
					var s_row: int = int(m.row)
					var src0 := Rect2(0.0, float(s_row) * float(m.sh), float(m.sw), float(m.sh))
					var q_dst := Rect2(-38.0, -38.0, 76.0, 76.0)
					var s_enc := Color(float(s_row) / 25.0, float(s_rows) / 25.0, 0.65, 0.36 * sun_fade * s_op)
					draw_set_transform(s_base, float(m.rot), s_sc)
					draw_texture_rect_region(s_tex, q_dst, src0, s_enc)
				continue
			var tex: Texture2D = m.tex
			var sub: Rect2 = m.sub
			var dst: Rect2 = m.dst
			var sc: Vector2 = m.sc
			var opacity: float = m.opacity
			var frac := float(i) * float(m.inv_max)
			var layer_pos: Vector2 = m.pos + up_dir * z_h + Vector2(m.lean_vec) * (frac * 5.0)
			var is_up: bool = (int(m.split_l) >= 0 and i >= int(m.split_l))
			var r_use: int = int(m.u_row) if is_up else int(m.row)
			var ang_use: float = float(m.u_rot) if is_up else float(m.rot)
			var b_enc: float = m.holo
			var w_sway: float = float(m.wind_sway)
			if w_sway > 0.0:
				var ws := _tree_wind_sample(m.pos, frac, w_sway, float(m.wind_trunk_frac))
				layer_pos += Vector2(ws.x, ws.y)
				ang_use += ws.z
				if b_enc < 0.5:
					b_enc = clampf(ws.w * 0.45, 0.0, 0.45)
			var a_tex: Texture2D = m.atlas_tex
			var use_atlas := a_tex != null
			var src_pos := Vector2(m.atlas_origins[r_use * int(m.slices) + i]) + sub.position if use_atlas else Vector2(i * float(m.sw) + sub.position.x, r_use * float(m.sh) + sub.position.y)
			var src := Rect2(src_pos, sub.size)

			var enc := Color(clampf((z_h + Z_MIN_OFFSET) / 320.0, 0.0, 1.0), float(m.flash), b_enc, opacity)
			if m.has_grade:
				# Project the same endpoint height on both sides of each join.
				# Bleed half a world pixel across each edge to cover rasterization at rotated joins.
				# Sample inside the atlas slice so the lighting shader never sees a
				# neighboring height slice when reconstructing the surface normal.
				src.position.x += 2.0
				src.size.x -= 4.0
				var bleed := 0.5 / sc.x
				dst.position.x -= bleed
				dst.size.x += bleed * 2.0
				var slope_axis := Vector2.RIGHT + up_dir * float(m.grade)
				draw_set_transform_matrix(Transform2D(slope_axis * sc.x, Vector2.DOWN * sc.y, layer_pos))
			else:
				draw_set_transform(layer_pos, ang_use, sc)
			draw_texture_rect_region(a_tex if use_atlas else tex, dst, src, enc)
			# Progressive dark fracture cracks on damaged destructible doors & movable props (zero extra textures!)
			var c_stage: int = m.crack_stage
			if c_stage >= 1 and (i == int(m.slices) - 1 or i == int(m.slices) / 2):
				var cr_col := Color(0.0, 0.0, 0.80, 0.82 * opacity)
				var hw := minf(sub.size.x, 14.0) * 0.38
				var hh := minf(sub.size.y, 14.0) * 0.38
				draw_line(Vector2(-hw, -hh * 0.5), Vector2(0.0, 0.2), cr_col, 1.1)
				draw_line(Vector2(0.0, 0.2), Vector2(hw * 0.8, hh * 0.7), cr_col, 1.1)
				if c_stage >= 2:
					draw_line(Vector2(hw * 0.7, -hh * 0.7), Vector2(-0.5, 0.5), cr_col, 1.2)
					draw_line(Vector2(-0.5, 0.5), Vector2(-hw * 0.6, hh * 0.8), cr_col, 1.2)
					draw_line(Vector2(-hw * 0.2, -hh), Vector2(hw * 0.2, hh), cr_col, 1.0)


func _draw_outlines() -> void:
	# Draws all slices of any outlined item as a unified solid silhouette inside _outline_group;
	# stack_outline.gdshader then extracts ONLY the crisp outermost perimeter around the entire 3D stack!
	var up_dir := Vector2.UP.rotated(camera_rotation)
	var sil_col := Color(1.0, 1.0, 1.0, 1.0)
	for item in _visible_cache:
		var outline: float = float(item.outline)
		if outline <= 0.01:
			continue
		var tex: Texture2D = item.tex
		var slices: int = item.slices
		var rows: int = item.rows
		var row: int = item.row
		var sw := float(tex.get_width()) / float(slices)
		var sh := float(tex.get_height()) / float(rows)
		var sub: Rect2 = item.get("sub_rect", Rect2(0, 0, sw, sh))
		var sc: Vector2 = item.scale
		var step := layer_spacing * float(item.spacing_mul) * sc.y
		var base_z: float = item.get("z_offset", 0.0)
		var lean_vec: Vector2 = item.lean_vec
		var dst := Rect2(-sub.size.x * 0.5, -sub.size.y * 0.5, sub.size.x, sub.size.y)
		var inv_max := 1.0 / float(maxi(1, slices - 1))
		var split_l: int = item.get("split_layer", -1)
		var u_rot: float = item.get("upper_rot", item.rot)
		var u_row: int = item.get("upper_row", row)
		var i := 0
		while i < slices:
			var is_up := (split_l >= 0 and i >= split_l)
			var r_use := u_row if is_up else row
			var ang_use := u_rot if is_up else float(item.rot)
			var frac := float(i) * inv_max
			var z_h := base_z + float(i) * step
			var layer_pos: Vector2 = item.pos + up_dir * z_h + lean_vec * (frac * 5.0)
			var src := Rect2(i * sw + sub.position.x, r_use * sh + sub.position.y, sub.size.x, sub.size.y)
			_outline_node.draw_set_transform(layer_pos, ang_use, sc)
			_outline_node.draw_texture_rect_region(tex, dst, src, sil_col)
			i += 1


func _draw_fx() -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	var max_dx := view_half_extents.x + 88.0
	var max_dy := view_half_extents.y + 88.0

	for pt in particles:
		var p2: Vector2 = pt.pos + up_dir * float(pt.z)
		var s: float = pt.size
		_fx_node.draw_rect(Rect2(p2 - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), pt.col)

	for lf in leaves:
		var lp: Vector2 = lf.pos
		if absf(lp.x - view_center.x) > max_dx or absf(lp.y - view_center.y) > max_dy:
			continue
		var p2 := lp + up_dir * float(lf.z)
		_fx_node.draw_line(p2, p2 + Vector2(2.2, 1.0), lf.col, 1.4)

	# 1. Realistic supersonic traveling bullets (short blazing slug + faint wispy air wake, NO laser beams!)
	for tr in tracers:
		var z_off: Vector2 = up_dir * float(tr.z)
		var orig: Vector2 = tr.origin
		var dir: Vector2 = tr.dir
		var dist: float = tr.dist
		var travel: float = tr.travel
		var tail: float = tr.tail
		var head_d := minf(dist, travel)
		var tail_d := clampf(travel - tail, 0.0, dist)

		# Subtle dissipating ballistic air-wake / gunsmoke whisper behind the bullet
		var wake_a := clampf(float(tr.smoke_life) / maxf(0.01, float(tr.smoke_max)), 0.0, 1.0) * 0.14
		if wake_a > 0.01 and head_d > 4.0:
			var wake_start := orig + dir * maxf(0.0, head_d - 42.0) + z_off
			var wake_end := orig + dir * head_d + z_off
			_fx_node.draw_line(wake_start, wake_end, Color(0.84, 0.82, 0.78, wake_a), 0.9)

		# Short blazing supersonic projectile streak + white-hot tip
		if head_d > tail_d + 0.5:
			var p_tail := orig + dir * tail_d + z_off
			var p_head := orig + dir * head_d + z_off
			var p_tip := orig + dir * maxf(tail_d, head_d - 3.5) + z_off
			_fx_node.draw_line(p_tail, p_head, Color(1.0, 0.68, 0.24, 0.65), float(tr.width))
			_fx_node.draw_line(p_tip, p_head, Color(1.0, 0.97, 0.86, 0.96), float(tr.width) * 1.15)

	# 2. Realistic pixel-art directional muzzle blast (crisp stepped flame blocks + side gas jets + hot core!)
	for mf in muzzle_flashes:
		var k := clampf(float(mf.life) / maxf(0.001, float(mf.max_life)), 0.0, 1.0)
		var base: Vector2 = mf.pos + up_dir * float(mf.z)
		var d: Vector2 = mf.dir
		var ang := d.angle()
		var flen: float = float(mf.length) * (0.65 + 0.35 * k)
		var fw: float = float(mf.width) * (0.72 + 0.28 * k)

		_fx_node.draw_set_transform(base, ang, Vector2.ONE)
		# Outer jagged pixel flame blocks (stepped rectangles, authentic to 12x12 pixel world!)
		_fx_node.draw_rect(Rect2(0.0, -fw * 0.45, flen * 0.48, fw * 0.90), Color(1.0, 0.44, 0.10, 0.86 * k))
		_fx_node.draw_rect(Rect2(flen * 0.38, -fw * 0.26 + float(mf.jitter) * 0.25, flen * 0.62, fw * 0.52), Color(1.0, 0.50, 0.12, 0.80 * k))
		# Side cylinder-gap / compensator gas-port pixel flash
		_fx_node.draw_rect(Rect2(0.0, -fw * 0.92, 1.4, fw * 1.84), Color(1.0, 0.64, 0.20, 0.78 * k))
		# Mid hot amber-yellow core flame
		_fx_node.draw_rect(Rect2(0.0, -fw * 0.28, flen * 0.56, fw * 0.56), Color(1.0, 0.84, 0.38, 0.94 * k))
		# Incandescent white-hot muzzle tip pixel block
		_fx_node.draw_rect(Rect2(-0.5, -fw * 0.18, 2.6, fw * 0.36), Color(1.0, 0.98, 0.90, 0.98 * k))
		_fx_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for sl in slashes:
		_fx_node.draw_arc(sl.pos + up_dir * float(sl.z), sl.radius, sl.a0, sl.a1, 10, sl.col, sl.width)

	# 3. Darkness Auditory Sound-Wave Ripples (zero-cost subtle concentric rings when unseen zombies make noise!)
	for sr in sound_ripples:
		var k := clampf(1.0 - float(sr.life) / maxf(0.001, float(sr.max_life)), 0.0, 1.0)
		var ease_k := 1.0 - pow(1.0 - k, 2.0)
		var rad := lerpf(3.0, float(sr.max_r), ease_k)
		var fade := (1.0 - k) * (1.0 - k)
		var c: Color = sr.col
		var col_outer := Color(c.r, c.g, c.b, c.a * fade)
		var center := Vector2(sr.pos) + up_dir * float(sr.z)
		_fx_node.draw_arc(center, rad, 0.0, TAU, 16, col_outer, 1.35 if bool(sr.get("loud", false)) else 1.05)
		if bool(sr.get("loud", false)) and rad > 7.0:
			var col_inner := Color(c.r, c.g, c.b, c.a * fade * 0.52)
			_fx_node.draw_arc(center, rad * 0.56, 0.0, TAU, 14, col_inner, 0.95)


func _sort_depth(a: Dictionary, b: Dictionary) -> bool:
	return a._depth < b._depth
