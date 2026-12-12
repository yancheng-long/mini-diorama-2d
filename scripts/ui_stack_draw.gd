class_name UiStackDraw
extends RefCounted

## Shared 2.5D sprite-stacking slice draw helper for UI controls.
## World rendering continues to use StackRenderer2D's Z-bucket batcher.

static func draw_slices(
	canvas: CanvasItem,
	tex: Texture2D,
	total_slices: int,
	rows: int,
	row: int,
	s_from: int,
	s_to: int,
	pos: Vector2,
	sc: Vector2,
	rot: float,
	step_vec: Vector2,
	mod: Color
) -> void:
	if tex == null or total_slices <= 0 or rows <= 0:
		return
	var sw := float(tex.get_width()) / float(total_slices)
	var sh := float(tex.get_height()) / float(rows)
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var end_i := mini(s_to + 1, total_slices)
	for s_i in range(s_from, end_i):
		var src := Rect2(float(s_i) * sw, float(row) * sh, sw, sh)
		var lp := pos + step_vec * float(s_i)
		canvas.draw_set_transform(lp, rot, sc)
		canvas.draw_texture_rect_region(tex, dst, src, mod)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_icon(
	canvas: CanvasItem,
	tex: Texture2D,
	slices: int,
	pos: Vector2,
	px_scale: float,
	rot: float,
	step_y: float,
	mod: Color = Color.WHITE
) -> void:
	draw_slices(canvas, tex, slices, 1, 0, 0, slices - 1, pos, Vector2(px_scale, px_scale), rot, Vector2(0.0, -step_y), mod)


## Global Rule 26: draw an item's interactive HD sprite stack auto-fitted inside a UI slot!
## Ensures slots (Hotbar 1-4, [B] bag button, Equipment slots) ALWAYS render the exact same HD
## sprite stack as the interactive view, cleanly scaled down for large items (turntable, rucksacks).
static func draw_icon_fitted(
	canvas: CanvasItem,
	tex: Texture2D,
	slices: int,
	center: Vector2,
	max_dim: float,
	rot: float = 0.0,
	mod: Color = Color.WHITE
) -> void:
	if tex == null or slices <= 0:
		return
	var sw := float(tex.get_width()) / float(slices)
	var sh := float(tex.get_height())
	var fit_sc := minf(max_dim / maxf(1.0, sw), max_dim / maxf(1.0, sh))
	var step_y := clampf(fit_sc * (0.42 if slices >= 12 else 0.65), 0.20, 0.78)
	var half_stack_h := float(maxi(0, slices - 1)) * step_y * 0.5
	draw_icon(canvas, tex, slices, center + Vector2(0.0, half_stack_h), fit_sc, rot, step_y, mod)


## Radial outward tilt for interactive UI props relative to viewport center.
## Items farther from the screen center tilt gently outward (never excessively):
## - right of center -> positive yaw (+UP), revealing the inner/left wall
## - left of center  -> negative yaw (-UP), revealing the inner/right wall
## - above/below     -> subtle pitch bias so the top leans radially outward
static func radial_tilt_angles(
	item_center: Vector2,
	viewport_size: Vector2,
	max_yaw: float = 0.34,
	max_pitch_bias: float = 0.08
) -> Vector2:
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return Vector2.ZERO
	var half := viewport_size * 0.5
	var norm := ((item_center - half) / half).clamp(Vector2(-1.0, -1.0), Vector2.ONE)
	return Vector2(norm.x * max_yaw, -norm.y * max_pitch_bias)


## Shared Fig-1 StackedHotbar beveled 3D metallic slot frame (with side metal ear lugs).
## Returns the top face Rect2 for placing icons/labels inside.
static func draw_hotbar_slot_frame(
	canvas: CanvasItem,
	center: Vector2,
	slot_size: float,
	sc: float,
	hovered: bool,
	a: float,
	accent: Color = Color(0.86, 0.72, 0.36)
) -> Rect2:
	var w := slot_size * sc
	var h := slot_size * sc
	var layers := 4
	var step_y := 1.8 * sc
	# Drop shadow beneath stacked housing
	canvas.draw_rect(Rect2(center.x - w * 0.5 + 2.0 * sc, center.y - h * 0.5 + 4.5 * sc, w, h), Color(0.02, 0.03, 0.05, 0.36 * a))
	for l in layers:
		var ly := center.y - float(l) * step_y
		var lr := Rect2(center.x - w * 0.5, ly - h * 0.5, w, h)
		var t := float(l) / float(layers - 1)
		var base_c := Color(0.14, 0.17, 0.22).lerp(Color(0.32, 0.38, 0.46), t)
		if hovered:
			base_c = base_c.lightened(0.08)
		base_c.a = (0.72 + 0.24 * t) * a
		canvas.draw_rect(lr, base_c)
	var top_cy := center.y - float(layers - 1) * step_y
	var top_r := Rect2(center.x - w * 0.5, top_cy - h * 0.5, w, h)
	# Recessed dark slate interior well
	canvas.draw_rect(top_r.grow(-3.5 * sc), Color(0.13, 0.16, 0.21, 0.94 * a))
	# Crisp top highlight bevel + optional hover gold rim
	canvas.draw_rect(Rect2(top_r.position.x + 2.0 * sc, top_r.position.y, top_r.size.x - 4.0 * sc, 2.0 * sc), (accent if hovered else Color(0.62, 0.69, 0.80)) * Color(1, 1, 1, (0.92 if hovered else 0.65) * a))
	# Iconic left & right brushed metal ear lugs (matching Fig-1 StackedHotbar!)
	var ear_w := 3.0 * sc
	var ear_h := 12.0 * sc
	var ear_col := Color(0.58, 0.64, 0.72, 0.90 * a)
	canvas.draw_rect(Rect2(top_r.position.x - ear_w * 0.55, top_cy - ear_h * 0.5, ear_w, ear_h), ear_col)
	canvas.draw_rect(Rect2(top_r.end.x - ear_w * 0.45, top_cy - ear_h * 0.5, ear_w, ear_h), ear_col)
	return top_r


## Zero-texture procedural silky dust puff burst emitted at item drop/lock-in spots.
static func spawn_dust(pool: Array[Dictionary], pos: Vector2, count: int = 9) -> void:
	for i in count:
		var ang := (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.32, 0.32)
		var spd := randf_range(24.0, 68.0)
		var life := randf_range(0.32, 0.52)
		pool.append({
			"pos": pos + Vector2(cos(ang), sin(ang)) * randf_range(2.0, 6.0),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.72 - randf_range(4.0, 16.0)),
			"r": randf_range(3.2, 6.2),
			"life": life,
			"max_life": life,
		})


static func tick_dust(pool: Array[Dictionary], dt: float) -> void:
	for i in range(pool.size() - 1, -1, -1):
		var p: Dictionary = pool[i]
		var drag := exp(-4.8 * dt)
		p.pos = Vector2(p.pos) + Vector2(p.vel) * dt
		p.vel = Vector2(p.vel) * drag
		p.r = float(p.r) + 9.0 * dt
		p.life = float(p.life) - dt
		if float(p.life) <= 0.0:
			pool.remove_at(i)


static func draw_dust(canvas: CanvasItem, pool: Array[Dictionary], alpha: float) -> void:
	for p in pool:
		var t := clampf(float(p.life) / maxf(0.01, float(p.max_life)), 0.0, 1.0)
		var a := t * t * 0.34 * alpha
		canvas.draw_circle(Vector2(p.pos), float(p.r), Color(0.84, 0.80, 0.72, a))
