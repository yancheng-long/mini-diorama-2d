class_name FlashlightBatteryUI
extends Control

# FIELD GEAR Phone-Style Pixel-Stacked Battery Charge Indicator:
# - ONLY visible after a battery has been installed in the flashlight!
# - Dynamically hovers directly above whichever hotbar slot holds the flashlight!
# - Displays crisp horizontal phone-style battery capsule (emerald -> amber -> flashing crimson) + % + active beam dot.

var shown: bool = false
var battery_pct: float = 0.0
var is_on: bool = false
var anchor_pos: Vector2 = Vector2.ZERO

var _cur_anchor: Vector2 = Vector2.ZERO
var _anchor_ready: bool = false
var _vis_t: float = 0.0
var _vis_vel: float = 0.0
var _blink_t: float = 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_state(is_shown: bool, pct: float, beam_on: bool, slot_anchor: Vector2) -> void:
	shown = is_shown
	battery_pct = clampf(pct, 0.0, 100.0)
	is_on = beam_on
	if slot_anchor != Vector2.ZERO:
		anchor_pos = slot_anchor


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_blink_t += dt
	# Crisp spring pop-up from behind the selected hotbar slot!
	var goal := 1.0 if shown else 0.0
	_vis_vel = UiSpring.step_velocity(_vis_t, _vis_vel, goal, 280.0, 20.0, dt)
	_vis_t = clampf(_vis_t + _vis_vel * dt, 0.0, 1.15)
	if not shown and _vis_t < 0.01 and absf(_vis_vel) < 0.05:
		_vis_t = 0.0
		_vis_vel = 0.0
	if not _anchor_ready and anchor_pos != Vector2.ZERO:
		_cur_anchor = anchor_pos
		_anchor_ready = true
	else:
		_cur_anchor = _cur_anchor.lerp(anchor_pos, minf(1.0, dt * 18.0))
	if _vis_t > 0.005 or absf(_vis_vel) > 0.01:
		queue_redraw()


func _draw() -> void:
	if _vis_t <= 0.005:
		return
	var alpha := clampf(_vis_t * 1.15, 0.0, 1.0)
	var center := _cur_anchor + Vector2(0.0, (1.0 - _vis_t) * 34.0)

	# Phone-style horizontal pixel-stacked battery capsule (38 x 18 px + right terminal nub!)
	var bw := 38.0
	var bh := 18.0
	var bx := center.x - bw * 0.5 - 2.0
	var by := center.y - bh * 0.5

	# Drop shadow + 3-layer pixel-stacked metallic shell
	draw_rect(Rect2(bx + 2.0, by + 4.0, bw, bh), Color(0.01, 0.02, 0.03, 0.44 * alpha))
	for l in 3:
		var ly := by - float(l) * 1.5
		var f := float(l) / 2.0
		var shell_c := Color(0.14, 0.16, 0.20).lerp(Color(0.36, 0.40, 0.48), f)
		shell_c.a = (0.88 + 0.10 * f) * alpha
		draw_rect(Rect2(bx, ly, bw, bh), shell_c)
		# Positive terminal nub on right end (phone battery signature!)
		draw_rect(Rect2(bx + bw, ly + 5.0, 4.0, bh - 10.0), shell_c)

	var top_y := by - 3.0
	# Dark recessed inner battery cavity
	var inner := Rect2(bx + 3.0, top_y + 3.0, bw - 6.0, bh - 6.0)
	draw_rect(inner, Color(0.06, 0.08, 0.10, 0.96 * alpha))

	# Dynamic phone-style charge fill color (Green >40%, Amber 15-40%, Flashing Crimson <15%)
	var ratio := battery_pct / 100.0
	var fill_c: Color
	if battery_pct > 40.0:
		fill_c = Color(0.30, 0.84, 0.46, alpha)
	elif battery_pct > 15.0:
		fill_c = Color(0.94, 0.70, 0.24, alpha)
	else:
		var flash := 0.45 + 0.55 * absf(sin(_blink_t * 7.5))
		fill_c = Color(0.88, 0.18, 0.20, flash * alpha)

	var fw := (inner.size.x - 2.0) * ratio
	if fw >= 1.0:
		draw_rect(Rect2(inner.position.x + 1.0, inner.position.y + 1.0, fw, inner.size.y - 2.0), fill_c)
		# Subtle top gloss line inside the charge bar
		draw_rect(Rect2(inner.position.x + 1.0, inner.position.y + 1.0, fw, 2.0), fill_c.lightened(0.25))

	# Percentage readout cleanly above the battery icon (+ glowing beam indicator when ON!)
	var pct_txt := "%d%%" % int(ceil(battery_pct))
	var psz := _font.get_string_size(pct_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
	draw_string(_font, Vector2(center.x - psz.x * 0.5, top_y - 4.0), pct_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.94, 0.96, alpha))
	if is_on and battery_pct > 0.0:
		draw_circle(Vector2(center.x + psz.x * 0.5 + 6.0, top_y - 8.0), 2.5, Color(1.0, 0.92, 0.56, alpha))
