class_name StackRenderer2D
extends Node2D

# High-performance batched 2.5D Sprite Stacking renderer with:
# - True per-pixel 3D normal-mapped sunlight & dynamic multi-source point/spot lights
# - Crisp outer-edge pixel outline for interactables
# - Continuous, gap-free, uniform-alpha CanvasGroup projected sun & point-light shadows
# - Frustum culling & adaptive horde LOD

const SHADER_STACK := preload("res://shaders/stack_lighting.gdshader")
const MAX_LIGHTS := 16

var items: Array[Dictionary] = []
var tracers: Array[Dictionary] = []
var muzzle_flashes: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var leaves: Array[Dictionary] = []
var blood_pools: Array[Dictionary] = []
var active_lights: Array[Dictionary] = []

var camera_rotation: float = 0.0
var layer_spacing: float = 0.85
var sun_dir: Vector3 = Vector3(0.55, 0.35, 0.75)
var sun_color: Color = Color(1.05, 0.88, 0.70)
var ambient_color: Color = Color(0.36, 0.38, 0.44)
var night_mix: float = 0.0
var view_center: Vector2 = Vector2.ZERO
var view_half_extents: Vector2 = Vector2(360.0, 220.0)

var _stack_mat := ShaderMaterial.new()
var _visible_cache: Array[Dictionary] = []
var _blood_node := Node2D.new()
var _shadow_group := CanvasGroup.new()
var _shadow_node := Node2D.new()
var _fx_node := Node2D.new()

var _u_pos: Array[Vector4] = []
var _u_col: Array[Vector4] = []
var _u_dir: Array[Vector2] = []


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

	_blood_node.z_index = -8
	_blood_node.use_parent_material = false
	_blood_node.draw.connect(_draw_blood_pools)
	add_child(_blood_node)

	# CanvasGroup flattens all dense opaque shadow slices into ONE clean, uniform-alpha silhouette!
	_shadow_group.z_index = -5
	_shadow_group.use_parent_material = false
	_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, 0.34)
	add_child(_shadow_group)

	_shadow_node.use_parent_material = false
	_shadow_node.draw.connect(_draw_shadows)
	_shadow_group.add_child(_shadow_node)

	_fx_node.z_index = 10
	_fx_node.use_parent_material = false
	_fx_node.draw.connect(_draw_fx)
	add_child(_fx_node)


func sync_and_redraw(ground_mat: ShaderMaterial) -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	var down_dir := -up_dir
	var max_dx := view_half_extents.x + 110.0
	var max_dy := view_half_extents.y + 110.0

	_visible_cache.clear()
	for item in items:
		var op: float = item.get("opacity", 1.0)
		if op <= 0.02:
			continue
		var p: Vector2 = item.pos
		if absf(p.x - view_center.x) > max_dx or absf(p.y - view_center.y) > max_dy:
			continue
		item._depth = down_dir.dot(p) + float(item.get("depth_bias", 0.0)) + float(item.get("z_offset", 0.0)) * 0.65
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
	_stack_mat.set_shader_parameter("u_light_count", count)
	_stack_mat.set_shader_parameter("u_light_pos", _u_pos)
	_stack_mat.set_shader_parameter("u_light_col", _u_col)
	_stack_mat.set_shader_parameter("u_light_dir", _u_dir)

	if ground_mat != null:
		ground_mat.set_shader_parameter("u_sun_dir", sun_dir)
		ground_mat.set_shader_parameter("u_sun_color", sun_v3)
		ground_mat.set_shader_parameter("u_ambient_color", amb_v3)
		ground_mat.set_shader_parameter("u_light_count", count)
		ground_mat.set_shader_parameter("u_light_pos", _u_pos)
		ground_mat.set_shader_parameter("u_light_col", _u_col)
		ground_mat.set_shader_parameter("u_light_dir", _u_dir)

	# Uniform shadow opacity for CanvasGroup (slightly softer at deep night)
	_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, lerpf(0.36, 0.28, night_mix))
	_blood_node.queue_redraw()
	_shadow_node.queue_redraw()
	queue_redraw()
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


func _draw_shadows() -> void:
	# All shadows are drawn as 100% opaque dark silhouettes inside _shadow_group (CanvasGroup),
	# which composites them cleanly into ONE uniform-alpha shadow with ZERO band overlaps and ZERO gaps!
	var sh_col := Color(0.02, 0.03, 0.05, 1.0)
	var sun_strength := clampf(1.0 - night_mix * 1.15, 0.0, 1.0)

	# 1. Daytime / Dusk Directional Sun Shadows (continuous dense slice projection!)
	if sun_strength > 0.05:
		var proj := Vector2(-sun_dir.x, -sun_dir.y) / maxf(sun_dir.z, 0.52)
		if proj.length() > 1.15:
			proj = proj.normalized() * 1.15

		for item in _visible_cache:
			if item.get("no_shadow", false) or item.get("z_offset", 0.0) > 4.0:
				continue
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
			var stride := 2 if (slices >= 36 and item.lod_step > 1) else 1
			var i := 0
			while i < slices:
				var is_up := (split_l >= 0 and i >= split_l)
				var r_use := u_row if is_up else row
				var ang_use := u_rot if is_up else float(item.rot)
				var src := Rect2(i * sw + sub.position.x, r_use * sh + sub.position.y, sub.size.x, sub.size.y)
				var off := proj * (float(i) * step_h)
				_shadow_node.draw_set_transform(item.pos + off, ang_use, sc)
				_shadow_node.draw_texture_rect_region(tex, dst, src, sh_col)
				i += stride

	# 2. Night / Point-Light & Directional Spotlight Swinging Shadows (flashlight & car headlights ALWAYS cast crisp shadows!)
	_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, lerpf(0.34, 0.50, night_mix))
	if active_lights.size() > 0:
		for item in _visible_cache:
			var slices: int = item.slices
			if slices >= 30 or item.get("no_shadow", false) or item.get("z_offset", 0.0) > 4.0:
				continue
			var best_w := 0.0
			var best_dir := Vector2.ZERO
			var best_ratio := 0.85
			var p: Vector2 = item.pos
			for l in active_lights:
				var is_spot: bool = float(l.get("cone_cos", -1.0)) > -0.5
				# During daytime/dusk only strong directional spotlights (flashlight/headlights) add extra shadows
				if sun_strength > 0.05 and not is_spot:
					continue
				var lp: Vector2 = l.pos
				var rad: float = l.radius
				var d := p.distance_to(lp)
				if d < 5.0 or d >= rad * 0.92:
					continue
				if is_spot:
					var to_p := (p - lp) / d
					var cone: float = l.get("cone_cos", -1.0)
					if to_p.dot(l.get("dir", Vector2.RIGHT)) < cone - 0.04:
						continue
				var att := 1.0 - (d / rad)
				var col: Color = l.color
				var w := att * att * maxf(col.r, maxf(col.g, col.b))
				if is_spot:
					w *= 1.45
				if w > best_w:
					best_w = w
					best_dir = (p - lp) / d
					best_ratio = clampf(d / maxf(9.0, float(l.z)), 0.55, 1.85) if is_spot else clampf(d / maxf(14.0, float(l.z)), 0.35, 1.35)

			if best_w > 0.14:
				var tex: Texture2D = item.tex
				var rows: int = item.rows
				var row: int = item.row
				var sw := float(tex.get_width()) / float(slices)
				var sh := float(tex.get_height()) / float(rows)
				var sc: Vector2 = item.scale
				var sp_mul: float = item.spacing_mul
				var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
				var step_h := layer_spacing * sp_mul * sc.y
				var split_l: int = item.get("split_layer", -1)
				var u_rot: float = item.get("upper_rot", item.rot)
				var u_row: int = item.get("upper_row", row)
				var i := 0
				while i < slices:
					var is_up := (split_l >= 0 and i >= split_l)
					var r_use := u_row if is_up else row
					var ang_use := u_rot if is_up else float(item.rot)
					var src := Rect2(i * sw, r_use * sh, sw, sh)
					var off := best_dir * (float(i) * step_h * best_ratio)
					_shadow_node.draw_set_transform(p + off, ang_use, sc)
					_shadow_node.draw_texture_rect_region(tex, dst, src, sh_col)
					i += 1


func _draw() -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	for item in _visible_cache:
		var tex: Texture2D = item.tex
		var slices: int = item.slices
		var rows: int = item.rows
		var row: int = item.row
		var sw := float(tex.get_width()) / float(slices)
		var sh := float(tex.get_height()) / float(rows)
		var sub: Rect2 = item.get("sub_rect", Rect2(0, 0, sw, sh))
		var sc: Vector2 = item.scale
		var sp_mul: float = item.spacing_mul
		var flash: float = item.flash
		var outline: float = item.outline
		var lean_vec: Vector2 = item.lean_vec
		var dst := Rect2(-sub.size.x * 0.5, -sub.size.y * 0.5, sub.size.x, sub.size.y)

		var step := layer_spacing * sp_mul * sc.y
		var base_z: float = item.get("z_offset", 0.0)
		var opacity: float = item.get("opacity", 1.0)
		var lod_step: int = item.lod_step
		var inv_max := 1.0 / float(maxi(1, slices - 1))

		# External silhouette outline pass (drawn strictly BEHIND the untouched item!)
		if outline > 0.01:
			var out_enc := Color(0.0, 0.0, 1.0, opacity * outline)
			var dirs: Array[Vector2] = [Vector2(0.55, 0.0), Vector2(-0.55, 0.0), Vector2(0.0, 0.55), Vector2(0.0, -0.55)]
			var oi := 0
			while oi < slices:
				var ofrac := float(oi) * inv_max
				var oz_h := base_z + float(oi) * step
				var obase: Vector2 = item.pos + up_dir * oz_h + lean_vec * (ofrac * 5.0)
				var osrc := Rect2(oi * sw + sub.position.x, row * sh + sub.position.y, sub.size.x, sub.size.y)
				for d_off in dirs:
					draw_set_transform(obase + d_off, item.rot, sc)
					draw_texture_rect_region(tex, dst, osrc, out_enc)
				oi += lod_step

		# Normal lit pass (supports split upper/lower body rotation & animation row!)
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
			var enc := Color(clampf(z_h / 64.0, 0.0, 1.0), flash, 0.0, opacity)
			draw_set_transform(layer_pos, ang_use, sc)
			draw_texture_rect_region(tex, dst, src, enc)
			i += lod_step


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


func _sort_depth(a: Dictionary, b: Dictionary) -> bool:
	return a._depth < b._depth
