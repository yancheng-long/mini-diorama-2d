class_name StackRenderer2D
extends Node2D

# High-performance batched 2D Sprite Stacking renderer.
# Features: frustum culling, directional sun shadows, adaptive horde LOD,
# hit flash, interactable ring, squash/stretch, lean, tracers, slashes & particles.

var items: Array[Dictionary] = []
var tracers: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var leaves: Array[Dictionary] = []

var camera_rotation: float = 0.0
var layer_spacing: float = 0.85
var sun_shadow_dir: Vector2 = Vector2(0.65, 0.45)
var shadow_alpha: float = 0.34
var view_center: Vector2 = Vector2.ZERO
var view_half_extents: Vector2 = Vector2(360.0, 220.0)

var _visible_cache: Array[Dictionary] = []


func _draw() -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	var down_dir := -up_dir
	var max_dx := view_half_extents.x + 88.0
	var max_dy := view_half_extents.y + 88.0

	_visible_cache.clear()
	for item in items:
		var p: Vector2 = item.pos
		if absf(p.x - view_center.x) > max_dx or absf(p.y - view_center.y) > max_dy:
			continue
		item._depth = down_dir.dot(p)
		_visible_cache.append(item)

	_visible_cache.sort_custom(_sort_depth)

	# Pass 1: Ground directional cast shadows (single tinted base slice per object)
	if shadow_alpha > 0.02:
		var sh_col := Color(0.03, 0.04, 0.06, shadow_alpha)
		for item in _visible_cache:
			var tex: Texture2D = item.tex
			var slices: int = item.slices
			var rows: int = item.rows
			var row: int = item.row
			var sw := float(tex.get_width()) / float(slices)
			var sh := float(tex.get_height()) / float(rows)
			var sc: Vector2 = item.scale
			var sh_idx: int = clampi(item.shadow_slice, 0, slices - 1)
			var src := Rect2(sh_idx * sw, row * sh, sw, sh)
			var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
			var sh_off := sun_shadow_dir * (float(slices) * 0.14 * sc.y)
			draw_set_transform(item.pos + sh_off, item.rot, Vector2(sc.x * 1.06, sc.y * 1.06))
			draw_texture_rect_region(tex, dst, src, sh_col)

	# Pass 2: Ground-level particles (blood, shells, dust)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for pt in particles:
		if pt.z <= 1.0:
			var s: float = pt.size
			draw_rect(Rect2(pt.pos - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), pt.col)

	# Pass 3: Depth-sorted 2D Sprite Stacks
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
		var outline: float = item.outline
		var lean_vec: Vector2 = item.lean_vec
		var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)

		var draw_col := Color.WHITE.lerp(Color(2.4, 2.35, 2.2, 1.0), flash) if flash > 0.01 else Color.WHITE
		var step := layer_spacing * sp_mul * sc.y

		if outline > 0.01:
			draw_set_transform(item.pos, 0.0, Vector2.ONE)
			var ring_r := maxf(sw, sh) * 0.55 * sc.x
			draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 18, Color(0.95, 0.82, 0.44, 0.78 * outline), 1.4)

		var lod_step: int = item.lod_step
		var inv_max := 1.0 / float(maxi(1, slices - 1))
		var i := 0
		while i < slices:
			var frac := float(i) * inv_max
			var layer_pos: Vector2 = item.pos + up_dir * (float(i) * step) + lean_vec * (frac * 5.0)
			var src := Rect2(i * sw, row * sh, sw, sh)
			draw_set_transform(layer_pos, item.rot, sc)
			draw_texture_rect_region(tex, dst, src, draw_col)
			i += lod_step

	# Pass 4: Airborne particles, leaves, tracers & melee slash arcs
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for pt in particles:
		if pt.z > 1.0:
			var p2: Vector2 = pt.pos + up_dir * pt.z
			var s: float = pt.size
			draw_rect(Rect2(p2 - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), pt.col)

	for lf in leaves:
		var lp: Vector2 = lf.pos
		if absf(lp.x - view_center.x) > max_dx or absf(lp.y - view_center.y) > max_dy:
			continue
		var p2 := lp + up_dir * float(lf.z)
		draw_line(p2, p2 + Vector2(2.2, 1.0), lf.col, 1.4)

	for tr in tracers:
		draw_line(tr.a + up_dir * tr.z, tr.b + up_dir * tr.z, tr.col, tr.width)

	for sl in slashes:
		draw_arc(sl.pos + up_dir * sl.z, sl.radius, sl.a0, sl.a1, 10, sl.col, sl.width)


func _sort_depth(a: Dictionary, b: Dictionary) -> bool:
	return a._depth < b._depth
