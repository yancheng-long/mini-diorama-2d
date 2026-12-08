class_name SearchRingUI
extends Control

# World-anchored circular search progress ring (matches AmmoCylinderUI's reload ring aesthetic).
# Appears at the interactable container's screen position during the first-time search.

var _active: bool = false
var _screen_pos: Vector2 = Vector2.ZERO
var _progress: float = 0.0
var _label: String = ""
var _pulse: float = 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_search_state(active: bool, screen_pos: Vector2, progress: float, label: String = "搜索中") -> void:
	_active = active
	_screen_pos = screen_pos
	_progress = clampf(progress, 0.0, 1.0)
	_label = label
	visible = active
	if active:
		queue_redraw()


func _process(delta: float) -> void:
	if not _active:
		return
	_pulse += delta * 5.2
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var c := _screen_pos
	var ring_r := 21.0
	# Soft dark circular backdrop disc
	draw_circle(c, ring_r + 3.0, Color(0.06, 0.08, 0.12, 0.62))
	# Outer dark track ring (identical palette to AmmoCylinderUI reload ring!)
	draw_arc(c, ring_r, 0.0, TAU, 36, Color(0.10, 0.12, 0.16, 0.82), 4.0)
	# Golden progress arc sweeping clockwise from 12 o'clock
	if _progress > 0.005:
		draw_arc(c, ring_r, -PI * 0.5, -PI * 0.5 + TAU * _progress, 36, Color(0.95, 0.78, 0.32, 0.96), 3.4)
		# Crisp bright leading tip dot
		var tip_ang := -PI * 0.5 + TAU * _progress
		var tip_p := c + Vector2(cos(tip_ang), sin(tip_ang)) * ring_r
		draw_circle(tip_p, 2.4, Color(1.0, 0.94, 0.72, 0.98))

	# Diegetic pixel magnifying-glass icon gently orbiting inside the ring
	var orb := Vector2(cos(_pulse) * 2.2, sin(_pulse) * 2.2)
	var mc := c + orb + Vector2(-2.0, -2.0)
	draw_arc(mc, 6.2, 0.0, TAU, 20, Color(0.92, 0.95, 0.98, 0.92), 2.0)
	draw_circle(mc, 4.4, Color(0.55, 0.80, 0.95, 0.22))
	draw_line(mc + Vector2(4.4, 4.4), mc + Vector2(9.2, 9.2), Color(0.92, 0.84, 0.54, 0.95), 2.4)

	# Compact label below the ring
	if _label != "":
		var sz := _font.get_string_size(_label, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
		var tp := Vector2(c.x - sz.x * 0.5, c.y + ring_r + 17.0)
		draw_string(_font, tp + Vector2(1.0, 1.0), _label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.05, 0.06, 0.09, 0.9))
		draw_string(_font, tp, _label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.86, 0.56, 0.96))
