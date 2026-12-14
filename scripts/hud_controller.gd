class_name HudController
extends CanvasLayer

# Decoupled UI / HUD controller for Mini Diorama 2D.

signal action_key_pressed(code: int)
signal clock_pause_toggled
signal clock_step_requested(hours: float)
signal backpack_toggled

var hotbar := StackedHotbar.new()
var gold_hud := GoldHudUI.new()
var day_night_dial := DayNightDialUI.new()
var ammo_cylinder := AmmoCylinderUI.new()
var flashlight_battery := FlashlightBatteryUI.new()
var backpack := BackpackUI.new()
var quick_wheel := QuickWheelUI.new()
var smartwatch := SmartwatchUI.new()
var radio_menu := RadioMenuUI.new()
var search_ring := SearchRingUI.new()
var stamina_ring := StaminaRingUI.new()
var water_tank := WaterTankUI.new()
var blueprint_build := BlueprintBuildUI.new()
var lockpick_ui := LockpickUI.new()
var merchant_trade := MerchantTradeUI.new()
var manual_paper := ManualPaperUI.new()
var item_inspect := ItemInspectUI.new()
var hand_cursor := HandCursorUI.new()
var _fps_label := Label.new()
var _perf_label := Label.new()
var _prompt_label := Label.new()
var _marker_label := Label.new()
var _hover_box := VBoxContainer.new()
var _hover_name := Label.new()
var _hover_action := Label.new()
var _world_price_tag := ItemPriceTagUI.new()
var _world_tag_canvas := Control.new()
var _world_hov_id := ""
var _world_hov_name := ""
var _world_hov_pos := Vector2.ZERO
var _toasts: Array[Dictionary] = []


func _ready() -> void:
	layer = 3

	# Add slot-popup indicators BEFORE hotbar so they physically pop UP out from behind the selected slot!
	add_child(ammo_cylinder)
	add_child(flashlight_battery)
	# Backpack BEFORE hotbar so Backpack's dim veil NEVER dims the interactive hotbar,
	# while Backpack's _overlay_canvas (z_index = 2) still floats dragged items cleanly ON TOP of hotbar!
	add_child(backpack)
	add_child(hotbar)
	add_child(gold_hud)
	gold_hud.z_index = 5
	gold_hud.bind_hotbar(hotbar)
	backpack.currency_collected.connect(gold_hud.collect_from)
	add_child(quick_wheel)
	add_child(day_night_dial)
	add_child(smartwatch)
	add_child(radio_menu)
	add_child(search_ring)
	add_child(stamina_ring)
	add_child(water_tank)
	add_child(blueprint_build)
	blueprint_build.z_index = 1
	add_child(lockpick_ui)
	lockpick_ui.z_index = 1
	add_child(merchant_trade)
	merchant_trade.z_index = 2
	merchant_trade.bind_backpack(backpack)
	merchant_trade.bind_gold_hud(gold_hud)
	backpack.highlight_tag_cb = func(): return merchant_trade.get_highlight_tag()
	backpack.is_sell_trade_cb = func(): return merchant_trade.is_sell_mode()
	add_child(manual_paper)
	add_child(item_inspect)
	item_inspect.z_index = 6
	add_child(_world_tag_canvas)
	_world_tag_canvas.z_index = 4
	_world_tag_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_tag_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_tag_canvas.draw.connect(func(): _world_price_tag.draw_tag(_world_tag_canvas, 1.0))
	add_child(hand_cursor)
	hand_cursor.z_index = 10
	backpack.bind_hotbar(hotbar)
	quick_wheel.configure_icons(WorldData.TEX_UI_WATER_HD, WorldData.TEX_UI_REVOLVER_HD)
	smartwatch.clock_pause_toggled.connect(func(): clock_pause_toggled.emit())
	smartwatch.clock_step_requested.connect(func(h: float): clock_step_requested.emit(h))
	day_night_dial.clock_pause_toggled.connect(func(): clock_pause_toggled.emit())
	day_night_dial.clock_step_requested.connect(func(h: float): clock_step_requested.emit(h))

	add_child(_fps_label)
	_fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_fps_label.position.y = 114.0
	_fps_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_color_override("font_color", Color("60e986"))
	_fps_label.add_theme_constant_override("outline_size", 6)
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_perf_label.position = Vector2(20, 48)
	_perf_label.add_theme_constant_override("outline_size", 6)
	_perf_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_label.hide()
	add_child(_perf_label)

	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt_label.offset_top = -112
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
	_hover_name.add_theme_font_override("font", GameFonts.pixel())
	_hover_name.add_theme_font_size_override("font_size", 14)
	_hover_name.add_theme_color_override("font_color", Color("f4f6fa"))
	_hover_name.add_theme_color_override("font_outline_color", Color("10131c"))
	_hover_name.add_theme_constant_override("outline_size", 5)
	_hover_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_box.add_child(_hover_name)

	_hover_action.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_action.add_theme_font_override("font", GameFonts.pixel())
	_hover_action.add_theme_font_size_override("font_size", 12)
	_prompt_label.add_theme_font_override("font", GameFonts.pixel())
	_marker_label.add_theme_font_override("font", GameFonts.pixel())
	_hover_action.add_theme_color_override("font_outline_color", Color("10131c"))
	_hover_action.add_theme_constant_override("outline_size", 5)
	_hover_action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_box.add_child(_hover_action)


func toggle_perf() -> void:
	_perf_label.visible = not _perf_label.visible


func show_perf() -> void:
	_perf_label.show()


func update_clock(hour: float, paused: bool) -> void:
	day_night_dial.set_time(hour, paused)


func spawn_float_toast(screen_pos: Vector2, text: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", GameFonts.pixel())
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
	var dt := minf(delta, 0.05)
	for i in range(_toasts.size() - 1, -1, -1):
		var t := _toasts[i]
		t.life -= dt
		if t.life <= 0.0:
			t.node.queue_free()
			_toasts.remove_at(i)
		else:
			t.node.position.y -= 36.0 * dt
			t.node.modulate.a = clampf(t.life / 0.35, 0.0, 1.0)
	var tag_id := _world_hov_id if (not backpack.is_open and not _world_hov_id.is_empty() and not bool(ItemCatalog.spec(_world_hov_id).get("no_detail_tag", false))) else ""
	_world_price_tag.tick(dt, tag_id, _world_hov_name, _world_hov_pos, get_viewport().get_visible_rect().size)
	_world_tag_canvas.queue_redraw()


func update_hover_tooltip(visible_flag: bool, screen_pos: Vector2, item_name: String, action_txt: String, in_range: bool, name_outline_col: Color = Color("10131c"), item_id: String = "") -> void:
	_world_hov_id = item_id if visible_flag else ""
	_world_hov_name = item_name if visible_flag else ""
	_world_hov_pos = screen_pos + Vector2(0.0, -14.0)
	var show_detail_card := visible_flag and not item_id.is_empty() and not bool(ItemCatalog.spec(item_id).get("no_detail_tag", false))
	_hover_box.visible = visible_flag and not show_detail_card
	if not _hover_box.visible:
		return
	_hover_name.text = item_name
	_hover_name.add_theme_color_override("font_outline_color", name_outline_col)
	_hover_action.text = action_txt if in_range else "距离不够"
	_hover_action.add_theme_color_override("font_color", Color("f6d878") if in_range else Color("e87a6e"))
	var sz := _hover_box.get_combined_minimum_size()
	_hover_box.size = sz
	_hover_box.position = screen_pos - Vector2(sz.x * 0.5, sz.y + 8.0)


func update_hud(_status_txt: String, _bag: int, _inv_open: bool, _health: int, prompt_txt: String, marker_screen_pos: Vector2, alive_z: int, pending_z: int, active_chunks: int = 0, delta_entries: int = 0) -> void:
	var fps := Engine.get_frames_per_second()
	var frame_ms := (1000.0 / float(maxi(1, fps))) if fps > 0 else 0.0
	_fps_label.text = "FPS：%d" % fps
	_prompt_label.text = prompt_txt
	_marker_label.visible = not (backpack.is_open or quick_wheel.is_open or radio_menu.is_open or smartwatch.expanded)
	_marker_label.position = marker_screen_pos - Vector2(7, 20)

	# Strict modal input gating: higher full-screen overlays block interaction with Backpack & Hotbar underneath.
	# NOTE: blueprint_build and lockpick_ui are right-docked companion panels that REQUIRE dragging items from Backpack!
	var upper_modal := item_inspect.is_open or manual_paper.is_open or water_tank.is_open or radio_menu.is_open or smartwatch.expanded
	backpack.input_blocked = upper_modal
	hotbar.input_blocked = upper_modal

	# Hotbar enlarges & brightens (undimmed) when Backpack is open so player can directly interact with it!
	hotbar.set_backpack_mode(backpack.is_open and not upper_modal)

	# Time dial is locked permanently in the exact center of the Tab Circular Wheel!
	var tab_prog := quick_wheel.get_open_progress()
	day_night_dial.set_reveal(tab_prog)

	# Smartwatch is permanently docked on the RIGHT side of the Tab Circular Wheel!
	smartwatch.set_dock_state(tab_prog > 0.05 and not radio_menu.is_open, false, quick_wheel.get_watch_dock_pos())

	if _perf_label.visible:
		var budget_tag := "✓120Hz" if frame_ms <= WorldChunkStore.TARGET_FRAME_MS_120HZ else "超8.3ms"
		_perf_label.text = "帧耗 %.1fms(%s)    丧尸 %d    待加入 %d    绘制 %d    区块 %d    差量 %d" % [
			frame_ms, budget_tag, alive_z, pending_z,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			active_chunks, delta_entries
		]
