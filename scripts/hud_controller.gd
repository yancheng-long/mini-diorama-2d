class_name HudController
extends CanvasLayer

# Decoupled UI / HUD controller for Mini Diorama 2D.

signal action_key_pressed(code: int)
signal clock_pause_toggled
signal clock_step_requested(hours: float)
signal backpack_toggled

var hotbar := StackedHotbar.new()
var _hint_label := Label.new()
var _status_label := Label.new()
var _clock_label := Label.new()
var _clock_pause_btn := Button.new()
var _fps_label := Label.new()
var _perf_label := Label.new()
var _backpack_btn := Button.new()
var _inventory_label := Label.new()
var _life_meter := ProgressBar.new()
var _prompt_label := Label.new()
var _marker_label := Label.new()
var _hover_box := VBoxContainer.new()
var _hover_name := Label.new()
var _hover_action := Label.new()
var _toasts: Array[Dictionary] = []


func _ready() -> void:
	layer = 3

	_hint_label.position = Vector2(20, 16)
	_hint_label.text = "WASD 移动    1–4 / 滚轮 切换物品栏    Q / E 旋转    Ctrl+滚轮 / +- 缩放    空格 切换昼夜"
	_hint_label.add_theme_constant_override("outline_size", 6)
	add_child(_hint_label)
	add_child(hotbar)

	_status_label.position = Vector2(20, 48)
	_status_label.add_theme_constant_override("outline_size", 6)
	add_child(_status_label)

	var clock_panel := HBoxContainer.new()
	add_child(clock_panel)
	clock_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	clock_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	clock_panel.offset_right = -20
	clock_panel.offset_left = -240
	clock_panel.offset_top = 14

	_clock_label.custom_minimum_size.x = 112.0
	_clock_label.add_theme_constant_override("outline_size", 6)
	clock_panel.add_child(_clock_label)

	_clock_pause_btn.focus_mode = Control.FOCUS_NONE
	_clock_pause_btn.pressed.connect(func(): clock_pause_toggled.emit())
	clock_panel.add_child(_clock_pause_btn)

	var step_btn := Button.new()
	step_btn.text = "+2.5h"
	step_btn.focus_mode = Control.FOCUS_NONE
	step_btn.pressed.connect(func(): clock_step_requested.emit(2.5))
	clock_panel.add_child(step_btn)

	add_child(_fps_label)
	_fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_fps_label.position.y = 50.0
	_fps_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_color_override("font_color", Color("60e986"))
	_fps_label.add_theme_constant_override("outline_size", 6)
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_backpack_btn.position = Vector2(20, 82)
	_backpack_btn.focus_mode = Control.FOCUS_NONE
	_backpack_btn.pressed.connect(func(): backpack_toggled.emit())
	add_child(_backpack_btn)

	_life_meter.position = Vector2(146, 86)
	_life_meter.size = Vector2(180, 22)
	_life_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_life_meter)

	_inventory_label.position = Vector2(20, 120)
	_inventory_label.add_theme_constant_override("outline_size", 6)
	_inventory_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_inventory_label)

	_perf_label.position = Vector2(20, 154)
	_perf_label.add_theme_constant_override("outline_size", 6)
	_perf_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_label.hide()
	add_child(_perf_label)

	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt_label.offset_top = -76
	_prompt_label.add_theme_constant_override("outline_size", 6)
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_label)

	_marker_label.text = "▼"
	_marker_label.modulate = Color("e8c468")
	_marker_label.add_theme_constant_override("outline_size", 5)
	_marker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_marker_label)

	# Floating overhead 2-line interactable tooltip (Name + Action / 距离不够)
	_hover_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_box.add_theme_constant_override("separation", 0)
	_hover_box.hide()
	add_child(_hover_box)

	_hover_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_name.add_theme_font_size_override("font_size", 15)
	_hover_name.add_theme_color_override("font_color", Color("f4f6fa"))
	_hover_name.add_theme_color_override("font_outline_color", Color("10131c"))
	_hover_name.add_theme_constant_override("outline_size", 5)
	_hover_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_box.add_child(_hover_name)

	_hover_action.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_action.add_theme_font_size_override("font_size", 13)
	_hover_action.add_theme_color_override("font_outline_color", Color("10131c"))
	_hover_action.add_theme_constant_override("outline_size", 5)
	_hover_action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_box.add_child(_hover_action)

	var actions := HBoxContainer.new()
	add_child(actions)
	actions.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	actions.grow_horizontal = Control.GROW_DIRECTION_BOTH
	actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	actions.offset_bottom = -14
	actions.offset_top = -48

	var labels := {
		KEY_T: "挥手 T", KEY_V: "翻滚 V", KEY_H: "出拳 H", KEY_K: "踢腿 K",
		KEY_B: "受击 B", KEY_X: "躺下 X", KEY_M: "换装 M", KEY_I: "背包 I",
		KEY_U: "尸潮 U", KEY_N: "重置 N",
	}
	for code in labels:
		var btn := Button.new()
		btn.text = labels[code]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func(): action_key_pressed.emit(code))
		actions.add_child(btn)


func toggle_perf() -> void:
	_perf_label.visible = not _perf_label.visible


func show_perf() -> void:
	_perf_label.show()


func update_clock(hour: float, paused: bool) -> void:
	var hh := int(floor(hour))
	var mm := int(floor((hour - float(hh)) * 60.0))
	var phase := "深夜" if (hour < 5.0 or hour >= 20.0) else ("清晨" if hour < 8.5 else ("白昼" if hour < 16.0 else "黄昏"))
	_clock_label.text = "%02d:%02d · %s" % [hh, mm, phase]
	_clock_pause_btn.text = "▶" if paused else "⏸"


func spawn_float_toast(screen_pos: Vector2, text: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color("0e1118"))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)
	var sz := lbl.get_combined_minimum_size()
	lbl.size = sz
	lbl.position = screen_pos - Vector2(sz.x * 0.5, sz.y)
	_toasts.append({"node": lbl, "life": 0.95, "max_life": 0.95})


func _process(delta: float) -> void:
	for i in range(_toasts.size() - 1, -1, -1):
		var t := _toasts[i]
		t.life -= delta
		if t.life <= 0.0:
			t.node.queue_free()
			_toasts.remove_at(i)
		else:
			t.node.position.y -= 36.0 * delta
			t.node.modulate.a = clampf(t.life / 0.35, 0.0, 1.0)


func update_hover_tooltip(visible_flag: bool, screen_pos: Vector2, item_name: String, action_txt: String, in_range: bool) -> void:
	_hover_box.visible = visible_flag
	if not visible_flag:
		return
	_hover_name.text = item_name
	_hover_action.text = action_txt if in_range else "距离不够"
	_hover_action.add_theme_color_override("font_color", Color("f6d878") if in_range else Color("e87a6e"))
	var sz := _hover_box.get_combined_minimum_size()
	_hover_box.size = sz
	_hover_box.position = screen_pos - Vector2(sz.x * 0.5, sz.y + 8.0)


func update_hud(status_txt: String, bag: int, inv_open: bool, health: int, prompt_txt: String, marker_screen_pos: Vector2, alive_z: int, pending_z: int) -> void:
	_fps_label.text = "FPS：%d" % Engine.get_frames_per_second()
	_status_label.text = status_txt
	_backpack_btn.text = "背包 · %d    %s" % [bag, "▴" if inv_open else "▾"]
	_inventory_label.visible = inv_open
	_inventory_label.text = "背包为空" if bag == 0 else "矿泉水 × %d" % bag
	_life_meter.visible = health < 100
	_life_meter.value = health
	_prompt_label.text = prompt_txt
	_marker_label.position = marker_screen_pos - Vector2(7, 20)

	if _perf_label.visible:
		_perf_label.text = "丧尸 %d    待加入 %d    绘制调用 %d" % [
			alive_z, pending_z, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		]
