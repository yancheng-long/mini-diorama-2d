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
