class_name StackRenderer2D
extends Node2D

# High-performance batched 2.5D Sprite Stacking renderer with:
# - True per-pixel 3D normal-mapped sunlight & dynamic multi-source point/spot lights
# - Multi-slice directional projected sun shadows + night point-light swinging shadows
# - Frustum culling & adaptive horde LOD

const SHADER_STACK := preload("res://shaders/stack_lighting.gdshader")
const MAX_LIGHTS := 16

var items: Array[Dictionary] = []
var tracers: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var leaves: Array[Dictionary] = []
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
var _shadow_node := Node2D.new()
var _fx_node := Node2D.new()

# Pre-allocated uniform arrays (zero per-frame GC allocation)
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

	_shadow_node.z_index = -5
	_shadow_node.use_parent_material = false
	_shadow_node.draw.connect(_draw_shadows)
	add_child(_shadow_node)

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
		item._depth = down_dir.dot(p) + float(item.get("depth_bias", 0.0))
		_visible_cache.append(item)
	_visible_cache.sort_custom(_sort_depth)

	# Pack up to 16 nearest/brightest active lights for BOTH stack shader and ground shader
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

	_shadow_node.queue_redraw()
	queue_redraw()
	_fx_node.queue_redraw()


func _draw_shadows() -> void:
	# 1. Directional Sun Projected Shadows (multi-slice height projection!)
	var sun_strength := clampf(1.0 - night_mix * 1.15, 0.0, 1.0)
	if sun_strength > 0.04:
		var proj := Vector2(-sun_dir.x, -sun_dir.y) / maxf(sun_dir.z, 0.42)
		# Clamp max shadow stretch so sunset shadows are dramatic but clean
		if proj.length() > 1.75:
			proj = proj.normalized() * 1.75
		var base_alpha := 0.22 * sun_strength
		var sh_col := Color(0.02, 0.03, 0.05, base_alpha)

		for item in _visible_cache:
			var tex: Texture2D = item.tex
			var slices: int = item.slices
			var rows: int = item.rows
			var row: int = item.row
			var sw := float(tex.get_width()) / float(slices)
			var sh := float(tex.get_height()) / float(rows)
			var sc: Vector2 = item.scale
			var sp_mul: float = item.spacing_mul
			var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
			var total_h := float(slices) * layer_spacing * sp_mul * sc.y

			# Sample 4 height slices (or 2 for small objects) to form a true projected 3D shadow
			var samples := 4 if slices >= 18 else 2
			for k in samples:
				var frac := float(k) / float(maxi(1, samples - 1))
				var s_idx := clampi(int(round(frac * float(slices - 1))), 0, slices - 1)
				var src := Rect2(s_idx * sw, row * sh, sw, sh)
				var off := proj * (frac * total_h)
				_shadow_node.draw_set_transform(item.pos + off, item.rot, sc)
				_shadow_node.draw_texture_rect_region(tex, dst, src, sh_col)

	# 2. Dynamic Night / Point-Light Swinging Shadows (away from nearest strong light!)
	if active_lights.size() > 0:
		for item in _visible_cache:
			var slices: int = item.slices
			if slices >= 32:
				continue  # Tall buildings stay anchored to sun/ambient; dynamic lights cast shadows from characters, cars & trees
			var best_w := 0.0
			var best_dir := Vector2.ZERO
			var best_h_ratio := 1.0
			var p: Vector2 = item.pos
			for l in active_lights:
				var lp: Vector2 = l.pos
				var rad: float = l.radius
				var d := p.distance_to(lp)
				if d < 3.0 or d >= rad * 0.92:
					continue
				var att := 1.0 - (d / rad)
				var col: Color = l.color
				var w := att * att * maxf(col.r, maxf(col.g, col.b))
				if w > best_w:
					best_w = w
					best_dir = (p - lp) / d
					best_h_ratio = clampf(d / maxf(10.0, float(l.z)), 0.35, 1.8)

			if best_w > 0.14:
				var tex: Texture2D = item.tex
				var rows: int = item.rows
				var row: int = item.row
				var sw := float(tex.get_width()) / float(slices)
				var sh := float(tex.get_height()) / float(rows)
				var sc: Vector2 = item.scale
				var sp_mul: float = item.spacing_mul
				var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
				var total_h := float(slices) * layer_spacing * sp_mul * sc.y
				var p_alpha := clampf(best_w * 0.18, 0.0, 0.24)
				var p_col := Color(0.01, 0.02, 0.04, p_alpha)
				for k in 3:
					var frac := float(k) / 2.0
					var s_idx := clampi(int(round(frac * float(slices - 1))), 0, slices - 1)
					var src := Rect2(s_idx * sw, row * sh, sw, sh)
					var off := best_dir * (frac * total_h * best_h_ratio)
					_shadow_node.draw_set_transform(p + off, item.rot, sc)
					_shadow_node.draw_texture_rect_region(tex, dst, src, p_col)


func _draw() -> void:
	# Lit Pass: Depth-sorted 2D Sprite Stacks rendered through stack_lighting.gdshader
	var up_dir := Vector2.UP.rotated(camera_rotation)
	for item in _visible_cache:
		var tex: Texture2D = item.tex
		var slices: int = item.slices
		var rows: int = item.rows
		var row: int = item.row
		var sw := float(tex.get_width()) / float(slices)
		var sh := float(tex.get_height()) / float(rows)
		var sc: Vector2 = item.scale
		var sp_mul: float = item.spacing_mul
		var flash: float = item.flash
		var lean_vec: Vector2 = item.lean_vec
		var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)

		var step := layer_spacing * sp_mul * sc.y
		var base_z: float = item.get("z_offset", 0.0)
		var opacity: float = item.get("opacity", 1.0)
		var lod_step: int = item.lod_step
		var inv_max := 1.0 / float(maxi(1, slices - 1))
		var i := 0
		while i < slices:
			var frac := float(i) * inv_max
			var z_h := base_z + float(i) * step
			var layer_pos: Vector2 = item.pos + up_dir * z_h + lean_vec * (frac * 5.0)
			var src := Rect2(i * sw, row * sh, sw, sh)
			# Pack (height_z / 64.0, hit_flash, 0.0, opacity) into vertex COLOR for stack_lighting.gdshader
			var enc := Color(clampf(z_h / 64.0, 0.0, 1.0), flash, 0.0, opacity)
			draw_set_transform(layer_pos, item.rot, sc)
			draw_texture_rect_region(tex, dst, src, enc)
			i += lod_step


func _draw_fx() -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	var max_dx := view_half_extents.x + 88.0
	var max_dy := view_half_extents.y + 88.0

	# Interactable golden rings
	for item in _visible_cache:
		var outline: float = item.outline
		if outline > 0.01:
			var tex: Texture2D = item.tex
			var sw := float(tex.get_width()) / float(item.slices)
			var sh := float(tex.get_height()) / float(item.rows)
			var ring_r := maxf(sw, sh) * 0.55 * float(item.scale.x)
			_fx_node.draw_arc(item.pos, ring_r, 0.0, TAU, 18, Color(0.95, 0.82, 0.44, 0.82 * outline), 1.4)

	# Particles
	for pt in particles:
		var p2: Vector2 = pt.pos + up_dir * float(pt.z)
		var s: float = pt.size
		_fx_node.draw_rect(Rect2(p2 - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), pt.col)

	# Autumn leaves
	for lf in leaves:
		var lp: Vector2 = lf.pos
		if absf(lp.x - view_center.x) > max_dx or absf(lp.y - view_center.y) > max_dy:
			continue
		var p2 := lp + up_dir * float(lf.z)
		_fx_node.draw_line(p2, p2 + Vector2(2.2, 1.0), lf.col, 1.4)

	# Bullet tracers & melee slash arcs
	for tr in tracers:
		_fx_node.draw_line(tr.a + up_dir * float(tr.z), tr.b + up_dir * float(tr.z), tr.col, tr.width)

	for sl in slashes:
		_fx_node.draw_arc(sl.pos + up_dir * float(sl.z), sl.radius, sl.a0, sl.a1, 10, sl.col, sl.width)


func _sort_depth(a: Dictionary, b: Dictionary) -> bool:
	return a._depth < b._depth
