class_name StaminaRingUI
extends Control

## Zelda BOTW-style right-side radial stamina ring gauge:
## - Tracks to the RIGHT of the player in screen space
## - Auto-fades in when stamina < 100% or draining, smoothly fades out ~0.6s after reaching full
## - Color shifts cleanly: emerald green -> amber yellow -> warning red (brief flash when exhausted)

var _ratio: float = 1.0
var _display_ratio: float = 1.0
var _active: bool = false
var _anchor: Vector2 = Vector2(640.0, 360.0)
var _alpha: float = 0.0
var _full_hold: float = 0.0
var _exhaust_flash: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func set_state(ratio: float, screen_pos: Vector2, is_draining: bool, suppressed: bool = false) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	if clamped <= 0.001 and _ratio > 0.001:
		_exhaust_flash = 1.0
	_ratio = clamped
	_anchor = screen_pos + Vector2(24.0, -28.0)
	_active = (not suppressed) and (is_draining or clamped < 0.999)
	if suppressed:
		_alpha = 0.0
		visible = false


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_clock += dt
	_display_ratio = lerpf(_display_ratio, _ratio, minf(1.0, dt * 16.0))
	_exhaust_flash = maxf(0.0, _exhaust_flash - dt * 2.8)

	if _active:
		_full_hold = 0.0
		_alpha = lerpf(_alpha, 1.0, minf(1.0, dt * 14.0))
	else:
		_full_hold += dt
		if _full_hold >= 0.60:
			_alpha = lerpf(_alpha, 0.0, minf(1.0, dt * 6.5))
		else:
			_alpha = lerpf(_alpha, 0.95, minf(1.0, dt * 10.0))

	var show_now := _alpha > 0.015
	if visible != show_now:
		visible = show_now
	if visible:
		queue_redraw()


func _draw() -> void:
	if _alpha <= 0.015:
		return
	var a := _alpha
	var r := 7.6
	var w := 2.8
	var c := _anchor

	# Subtle dark drop shadow behind the wheel for clean outdoor readability
	draw_arc(c + Vector2(0.8, 1.3), r, 0.0, TAU, 24, Color(0.02, 0.02, 0.03, 0.42 * a), w + 1.6, true)
	# Recessed dark slate backing ring (FIELD GEAR palette)
	draw_arc(c, r, 0.0, TAU, 24, Color(0.11, 0.13, 0.16, 0.84 * a), w + 1.2, true)
	draw_arc(c, r, 0.0, TAU, 24, Color(0.24, 0.27, 0.30, 0.72 * a), w - 0.2, true)

	# Color ramp: emerald green -> amber yellow -> warning red
	var col_green := Color("3cd070")
	var col_amber := Color("f0b932")
	var col_red := Color("e0463c")
	var fill_col := col_green
	if _display_ratio < 0.30:
		fill_col = col_red.lerp(col_amber, clampf(_display_ratio / 0.30, 0.0, 1.0))
	elif _display_ratio < 0.62:
		fill_col = col_amber.lerp(col_green, clampf((_display_ratio - 0.30) / 0.32, 0.0, 1.0))
	if _exhaust_flash > 0.0:
		var pulse := 0.5 + 0.5 * sin(_clock * 28.0)
		fill_col = col_red.lerp(Color(1.0, 0.88, 0.82), pulse * 0.45 * _exhaust_flash)
		draw_arc(c, r, 0.0, TAU, 28, Color(col_red.r, col_red.g, col_red.b, 0.45 * pulse * _exhaust_flash * a), w + 1.2, true)

	# Clockwise fill starting from 12 o'clock (-PI/2)
	if _display_ratio > 0.005:
		var start_a := -PI * 0.5
		var end_a := start_a + TAU * _display_ratio
		draw_arc(c, r, start_a, end_a, 28, Color(fill_col.r, fill_col.g, fill_col.b, 0.96 * a), w, true)
		# Crisp bright specular inner rim on filled segment
		draw_arc(c, r + 1.0, start_a, end_a, 24, Color(1.0, 1.0, 1.0, 0.24 * a), 1.0, true)

	# Thin outer bezel hairline for grounded physical ring feel
	draw_arc(c, r + w * 0.5 + 0.6, 0.0, TAU, 28, Color(0.05, 0.06, 0.08, 0.65 * a), 1.0, true)
	draw_arc(c, r - w * 0.5 - 0.6, 0.0, TAU, 28, Color(0.05, 0.06, 0.08, 0.55 * a), 1.0, true)
