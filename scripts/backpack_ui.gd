class_name BackpackUI
extends Control

# FIELD GEAR Pixel-Stacked Spatial Grid Backpack UI (RE4 Attaché Case x Tarkov/Zero Sievert):
# - 3-phase montage open/close animation: rucksack swing-in -> metal zipper unzip -> canvas flap unfold
# - Left: 4-slot Quick Belt (live-synced with bottom StackedHotbar) + yellowed paper field tag
# - Right: 6x5 Spatial Tetris Canvas Grid with drag-and-drop, R-key 90-degree rotation, Ctrl+Click transfer
# - Pure pixel-stacked aesthetic, zero bright white flash, physical spring weight & overshoot.

signal closed
signal item_used(item_id: String, source: String, slot_or_uid: int)
signal hotbar_modified

const GRID_COLS := 6
const GRID_ROWS := 5
const CELL := 44.0
const BELT_SLOT := 48.0
const BELT_GAP := 8.0
const MAX_WEIGHT := 12.0

# Item metadata catalog (footprint w x h, weight kg, usable, field note)
const ITEM_META := {
	"revolver": {"w": 2, "h": 1, "weight": 1.1, "usable": false, "note": ".38 口径旧式左轮\n拖入快拔带可装备射击"},
	"water":    {"w": 1, "h": 2, "weight": 0.5, "usable": true,  "note": "瓶装饮用水\n右键或快取盘饮用 +25 体力"},
	"medkit":   {"w": 2, "h": 2, "weight": 1.4, "usable": true,  "note": "战地急救包\n右键使用恢复大量体力"},
	"ammo":     {"w": 1, "h": 1, "weight": 0.4, "usable": false, "note": ".38 备弹盒\n用于左轮手枪装填"},
}

var is_open: bool = false
var grid_items: Array[Dictionary] = []  # {uid, id, name, tex, slices, x, y, w, h, rotated, count, settle}
var _next_uid: int = 1
var _hotbar: StackedHotbar

# Montage animation state (0.0 = closed, 1.0 = fully open)
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _font: Font

# Drag & hover state
var _dragging: Dictionary = {}   # {source:"grid"|"belt", orig_x, orig_y, orig_w, orig_h, orig_rot, orig_slot, item:Dict, rot_kick:float}
var _hover_item: Dictionary = {}
var _mouse_pos: Vector2 = Vector2.ZERO
var _panel_rect: Rect2 = Rect2()
var _grid_origin: Vector2 = Vector2.ZERO
var _belt_rects: Array[Rect2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func bind_hotbar(hb: StackedHotbar) -> void:
	_hotbar = hb


func open_bag() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dragging = {}
	_hover_item = {}
	_open_vel = 2.4
	queue_redraw()


func close_bag() -> void:
	if not is_open:
		return
	_cancel_drag()
	is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()
	queue_redraw()


func toggle_bag() -> void:
	if is_open:
		close_bag()
	else:
		open_bag()


func get_open_progress() -> float:
	return clampf(_open_t, 0.0, 1.0)


func add_grid_item(item_id: String, item_name: String, tex: Texture2D, slices: int, count: int = 1, stackable: bool = true) -> bool:
	if stackable:
		for it in grid_items:
			if String(it.id) == item_id:
				it.count = int(it.count) + count
				it.settle = 1.0
				return true
	var meta: Dictionary = ITEM_META.get(item_id, {"w": 1, "h": 1, "weight": 0.5, "usable": false, "note": ""})
	var iw: int = int(meta.w)
	var ih: int = int(meta.h)
	var spot := _find_free_cell(iw, ih)
	var rotated := false
	if spot.x < 0 and iw != ih:
		spot = _find_free_cell(ih, iw)
		if spot.x >= 0:
			rotated = true
			var tmp := iw
			iw = ih
			ih = tmp
	if spot.x < 0:
		return false
	_next_uid += 1
	grid_items.append({
		"uid": _next_uid, "id": item_id, "name": item_name, "tex": tex, "slices": slices,
		"x": spot.x, "y": spot.y, "w": iw, "h": ih, "rotated": rotated,
		"count": count, "settle": 1.0,
	})
	return true


func consume_item_anywhere(item_id: String) -> bool:
	# First try consuming from hotbar belt, then from backpack grid
	if _hotbar != null:
		for i in _hotbar.slots.size():
			var sl: Dictionary = _hotbar.slots[i]
			if String(sl.id) == item_id and int(sl.count) > 0:
				sl.count = int(sl.count) - 1
				if int(sl.count) <= 0:
					sl.id = ""
					sl.name = ""
					sl.tex = null
					sl.slices = 1
					sl.count = 0
				_hotbar.queue_redraw()
				hotbar_modified.emit()
				return true
	for i in range(grid_items.size() - 1, -1, -1):
		var it := grid_items[i]
		if String(it.id) == item_id and int(it.count) > 0:
			it.count = int(it.count) - 1
			if int(it.count) <= 0:
				grid_items.remove_at(i)
			return true
	return false


func count_item_total(item_id: String) -> int:
	var total := 0
	if _hotbar != null:
		for sl in _hotbar.slots:
			if String(sl.id) == item_id:
				total += int(sl.count)
	for it in grid_items:
		if String(it.id) == item_id:
			total += int(it.count)
	return total


func compute_total_weight() -> float:
	var w := 0.0
	if _hotbar != null:
		for sl in _hotbar.slots:
			if String(sl.id) != "":
				var m: Dictionary = ITEM_META.get(String(sl.id), {"weight": 0.4})
				w += float(m.weight) * float(sl.count)
	for it in grid_items:
		var m: Dictionary = ITEM_META.get(String(it.id), {"weight": 0.4})
		w += float(m.weight) * float(it.count)
	return w


func _find_free_cell(w: int, h: int, ignore_uid: int = -1) -> Vector2i:
	for y in range(0, GRID_ROWS - h + 1):
		for x in range(0, GRID_COLS - w + 1):
			if _can_place(x, y, w, h, ignore_uid):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _can_place(gx: int, gy: int, w: int, h: int, ignore_uid: int = -1) -> bool:
	if gx < 0 or gy < 0 or gx + w > GRID_COLS or gy + h > GRID_ROWS:
		return false
	for it in grid_items:
		if int(it.uid) == ignore_uid:
			continue
		var ix: int = int(it.x)
		var iy: int = int(it.y)
		var iw: int = int(it.w)
		var ih: int = int(it.h)
		if gx < ix + iw and gx + w > ix and gy < iy + ih and gy + h > iy:
			return false
	return true


func _cancel_drag() -> void:
	if _dragging.is_empty():
		return
	var it: Dictionary = _dragging.item
	if String(_dragging.source) == "grid":
		it.x = int(_dragging.orig_x)
		it.y = int(_dragging.orig_y)
		it.w = int(_dragging.orig_w)
		it.h = int(_dragging.orig_h)
		it.rotated = bool(_dragging.orig_rot)
		grid_items.append(it)
	elif String(_dragging.source) == "belt" and _hotbar != null:
		var idx: int = int(_dragging.orig_slot)
		if idx >= 0 and idx < _hotbar.slots.size():
			_hotbar.slots[idx] = {
				"id": String(it.id), "name": String(it.name),
				"tex": it.tex, "slices": int(it.slices), "count": int(it.count),
			}
			_hotbar.queue_redraw()
	_dragging = {}


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var goal := 1.0 if is_open else 0.0
	var k := 165.0 if is_open else 210.0
	var d := 17.5 if is_open else 22.0
	var f := (goal - _open_t) * k - _open_vel * d
	_open_vel += f * dt
	_open_t += _open_vel * dt

	if not is_open and _open_t <= 0.01 and absf(_open_vel) < 0.05:
		_open_t = 0.0
		_open_vel = 0.0
		visible = false
		return

	for it in grid_items:
		it.settle = maxf(0.0, float(it.settle) - dt * 5.2)
	if not _dragging.is_empty():
		_dragging.rot_kick = lerpf(float(_dragging.rot_kick), 0.0, minf(1.0, dt * 16.0))

	if visible:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return

	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		_update_hover()
		queue_redraw()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R and not _dragging.is_empty():
			var it: Dictionary = _dragging.item
			var tmp: int = int(it.w)
			it.w = int(it.h)
			it.h = tmp
			it.rotated = not bool(it.rotated)
			_dragging.rot_kick = 0.35
			accept_event()
			queue_redraw()
			return
		if event.physical_keycode == KEY_I or event.physical_keycode == KEY_B or event.physical_keycode == KEY_ESCAPE:
			close_bag()
			accept_event()
			return

	if event is InputEventMouseButton:
		_mouse_pos = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not _dragging.is_empty():
				_cancel_drag()
				accept_event()
				queue_redraw()
				return
			# Right-click to use consumable directly!
			var hit_g := _find_grid_item_at(_mouse_pos)
			if hit_g >= 0:
				var it := grid_items[hit_g]
				var meta: Dictionary = ITEM_META.get(String(it.id), {})
				if bool(meta.get("usable", false)):
					item_used.emit(String(it.id), "grid", int(it.uid))
					accept_event()
					queue_redraw()
					return
			var hit_b := _find_belt_slot_at(_mouse_pos)
			if hit_b >= 0 and _hotbar != null and String(_hotbar.slots[hit_b].id) != "":
				var bid := String(_hotbar.slots[hit_b].id)
				var meta: Dictionary = ITEM_META.get(bid, {})
				if bool(meta.get("usable", false)):
					item_used.emit(bid, "belt", hit_b)
					accept_event()
					queue_redraw()
					return

		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if _dragging.is_empty():
				# Click outside the rucksack closes it smoothly
				if not _panel_rect.grow(18.0).has_point(_mouse_pos):
					close_bag()
					accept_event()
					return
				_try_pick_up(event.ctrl_pressed)
			else:
				_try_drop()
			accept_event()
			queue_redraw()


func _update_hover() -> void:
	_hover_item = {}
	if not _dragging.is_empty():
		_hover_item = _dragging.item
		return
	var gi := _find_grid_item_at(_mouse_pos)
	if gi >= 0:
		_hover_item = grid_items[gi]
		return
	var bi := _find_belt_slot_at(_mouse_pos)
	if bi >= 0 and _hotbar != null and String(_hotbar.slots[bi].id) != "":
		var sl: Dictionary = _hotbar.slots[bi]
		var meta: Dictionary = ITEM_META.get(String(sl.id), {"w": 1, "h": 1})
		_hover_item = {
			"id": String(sl.id), "name": String(sl.name),
			"w": int(meta.w), "h": int(meta.h), "count": int(sl.count),
		}


func _find_grid_item_at(pos: Vector2) -> int:
	for i in grid_items.size():
		var it := grid_items[i]
		var r := Rect2(
			_grid_origin.x + float(it.x) * CELL,
			_grid_origin.y + float(it.y) * CELL,
			float(it.w) * CELL, float(it.h) * CELL
		)
		if r.has_point(pos):
			return i
	return -1


func _find_belt_slot_at(pos: Vector2) -> int:
	for i in _belt_rects.size():
		if _belt_rects[i].has_point(pos):
			return i
	return -1


func _try_pick_up(ctrl_quick_move: bool) -> void:
	var gi := _find_grid_item_at(_mouse_pos)
	if gi >= 0:
		var it := grid_items[gi]
		if ctrl_quick_move and _hotbar != null:
			# Quick transfer grid -> first empty belt slot!
			for bi in _hotbar.slots.size():
				if String(_hotbar.slots[bi].id) == "":
					_hotbar.slots[bi] = {
						"id": String(it.id), "name": String(it.name),
						"tex": it.tex, "slices": int(it.slices), "count": int(it.count),
					}
					grid_items.remove_at(gi)
					_hotbar.queue_redraw()
					hotbar_modified.emit()
					return
		grid_items.remove_at(gi)
		_dragging = {
			"source": "grid", "orig_x": int(it.x), "orig_y": int(it.y),
			"orig_w": int(it.w), "orig_h": int(it.h), "orig_rot": bool(it.rotated),
			"orig_slot": -1, "item": it, "rot_kick": 0.0,
		}
		return

	var bi := _find_belt_slot_at(_mouse_pos)
	if bi >= 0 and _hotbar != null and String(_hotbar.slots[bi].id) != "":
		var sl: Dictionary = _hotbar.slots[bi]
		var meta: Dictionary = ITEM_META.get(String(sl.id), {"w": 1, "h": 1})
		if ctrl_quick_move:
			if add_grid_item(String(sl.id), String(sl.name), sl.tex, int(sl.slices), int(sl.count), String(sl.id) != "revolver"):
				_hotbar.slots[bi] = {"id": "", "name": "", "tex": null, "slices": 1, "count": 0}
				_hotbar.queue_redraw()
				hotbar_modified.emit()
			return
		_next_uid += 1
		var it := {
			"uid": _next_uid, "id": String(sl.id), "name": String(sl.name),
			"tex": sl.tex, "slices": int(sl.slices),
			"x": 0, "y": 0, "w": int(meta.w), "h": int(meta.h),
			"rotated": false, "count": int(sl.count), "settle": 0.0,
		}
		_hotbar.slots[bi] = {"id": "", "name": "", "tex": null, "slices": 1, "count": 0}
		_hotbar.queue_redraw()
		hotbar_modified.emit()
		_dragging = {
			"source": "belt", "orig_x": 0, "orig_y": 0,
			"orig_w": int(it.w), "orig_h": int(it.h), "orig_rot": false,
			"orig_slot": bi, "item": it, "rot_kick": 0.0,
		}


func _try_drop() -> void:
	var it: Dictionary = _dragging.item
	# 1. Drop onto Quick Belt slot?
	var bi := _find_belt_slot_at(_mouse_pos)
	if bi >= 0 and _hotbar != null:
		var dst: Dictionary = _hotbar.slots[bi]
		if String(dst.id) == "":
			_hotbar.slots[bi] = {
				"id": String(it.id), "name": String(it.name),
				"tex": it.tex, "slices": int(it.slices), "count": int(it.count),
			}
			_dragging = {}
			_hotbar.queue_redraw()
			hotbar_modified.emit()
			return
		elif String(dst.id) == String(it.id) and String(it.id) != "revolver":
			dst.count = int(dst.count) + int(it.count)
			_dragging = {}
			_hotbar.queue_redraw()
			hotbar_modified.emit()
			return

	# 2. Drop onto 6x5 Spatial Canvas Grid?
	var gx := int(floor((_mouse_pos.x - _grid_origin.x - float(it.w) * CELL * 0.5) / CELL + 0.5))
	var gy := int(floor((_mouse_pos.y - _grid_origin.y - float(it.h) * CELL * 0.5) / CELL + 0.5))
	if _can_place(gx, gy, int(it.w), int(it.h)):
		it.x = gx
		it.y = gy
		it.settle = 1.0
		grid_items.append(it)
		_dragging = {}
		hotbar_modified.emit()
		return

	# Invalid drop -> smoothly snap back to original slot!
	_cancel_drag()


func _draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.35)
	if prog <= 0.01:
		return
	var alpha := clampf(prog * 1.4, 0.0, 1.0)
	var vp := get_viewport_rect().size

	# Subtle dark tactical vignette around the blurred live slow-mo world
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.04, 0.05, 0.44 * alpha))

	# Layout dimensions
	var left_w := 236.0
	var grid_w := float(GRID_COLS) * CELL
	var grid_h := float(GRID_ROWS) * CELL
	var bag_w := left_w + grid_w + 52.0
	var bag_h := grid_h + 76.0

	# Phase 1: Heavy rucksack swings up from bottom with EaseOutBack spring!
	var swing_y := (1.0 - prog) * 260.0
	var bag_pos := Vector2((vp.x - bag_w) * 0.5, (vp.y - bag_h) * 0.5 - 12.0 + swing_y)
	_panel_rect = Rect2(bag_pos, Vector2(bag_w, bag_h))

	# Deep soft drop shadow under rucksack
	draw_rect(Rect2(bag_pos + Vector2(8.0, 14.0), Vector2(bag_w, bag_h)), Color(0.01, 0.02, 0.03, 0.56 * alpha))

	# 5-layer pixel-stacked weathered olive canvas rucksack body!
	for layer in 5:
		var ly := bag_pos.y - float(layer) * 2.0
		var r := Rect2(bag_pos.x, ly, bag_w, bag_h)
		var f := float(layer) / 4.0
		var body_c := Color(0.11, 0.13, 0.11).lerp(Color(0.20, 0.24, 0.20), f)
		body_c.a = (0.86 + 0.10 * f) * alpha
		draw_rect(r, body_c)

	var top_r := Rect2(bag_pos.x, bag_pos.y - 8.0, bag_w, bag_h)
	# Recessed dark canvas inner liner + stitched border dots
	var liner := top_r.grow(-8.0)
	draw_rect(liner, Color(0.11, 0.13, 0.12, 0.94 * alpha))
	var stitch_c := Color(0.38, 0.43, 0.36, 0.72 * alpha)
	var sx := liner.position.x + 4.0
	while sx < liner.end.x - 6.0:
		draw_rect(Rect2(sx, liner.position.y + 2.0, 4.0, 1.0), stitch_c)
		draw_rect(Rect2(sx, liner.end.y - 3.0, 4.0, 1.0), stitch_c)
		sx += 8.0

	# Phase 2 & 3: Animated metallic zipper track along top edge + hinged canvas flap folding back!
	var zip_prog := clampf((prog - 0.18) / 0.52, 0.0, 1.0)
	var flap_prog := clampf((prog - 0.42) / 0.52, 0.0, 1.0)
	var zip_x := lerpf(top_r.position.x + 14.0, top_r.end.x - 22.0, zip_prog)

	# Zipper teeth along top seam
	var zx := top_r.position.x + 12.0
	while zx < top_r.end.x - 14.0:
		var parted := (zx < zip_x)
		var tooth_c := Color(0.56, 0.52, 0.40, 0.85 * alpha) if parted else Color(0.32, 0.34, 0.30, 0.90 * alpha)
		draw_rect(Rect2(zx, top_r.position.y + 1.0, 3.0, 3.0), tooth_c)
		zx += 6.0
	# Brass metal zipper pull tab
	draw_rect(Rect2(zip_x - 3.0, top_r.position.y - 3.0, 9.0, 10.0), Color(0.74, 0.60, 0.32, alpha))
	draw_rect(Rect2(zip_x - 1.0, top_r.position.y - 1.0, 5.0, 4.0), Color(0.92, 0.82, 0.54, alpha))

	# Hinged top canvas flap flipping upward as the bag opens!
	var flap_h := lerpf(bag_h * 0.42, 24.0, flap_prog)
	var flap_y := top_r.position.y - lerpf(0.0, 26.0, flap_prog)
	var flap_r := Rect2(top_r.position.x + 6.0, flap_y, bag_w - 12.0, flap_h)
	draw_rect(flap_r, Color(0.18, 0.22, 0.18, (0.94 - 0.12 * flap_prog) * alpha))
	draw_rect(Rect2(flap_r.position.x, flap_r.end.y - 3.0, flap_r.size.x, 3.0), Color(0.10, 0.12, 0.10, 0.90 * alpha))
	# Two brass tactical snap-buckles on the lifted flap
	for bx in [flap_r.position.x + 48.0, flap_r.end.x - 64.0]:
		draw_rect(Rect2(bx, flap_r.end.y - 10.0, 16.0, 12.0), Color(0.24, 0.26, 0.28, alpha))
		draw_rect(Rect2(bx + 4.0, flap_r.end.y - 7.0, 8.0, 6.0), Color(0.74, 0.62, 0.34, alpha))

	# Interior content fades/pops cleanly once flap starts opening
	var content_a := clampf((prog - 0.35) / 0.45, 0.0, 1.0)
	if content_a <= 0.02:
		return

	# Section headers
	var left_x := liner.position.x + 14.0
	var top_y := liner.position.y + 14.0
	draw_string(_font, Vector2(left_x, top_y + 11.0), "贴身快拔带", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.84, 0.82, 0.74, content_a))
	_grid_origin = Vector2(left_x + left_w + 14.0, top_y + 22.0)
	draw_string(_font, Vector2(_grid_origin.x, top_y + 11.0), "主帆布背囊  %d×%d" % [GRID_COLS, GRID_ROWS], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.84, 0.82, 0.74, content_a))

	# LEFT PANEL: 4-slot Quick Belt (live-synced with bottom hotbar!)
	_belt_rects.clear()
	var belt_count := _hotbar.max_slots if _hotbar != null else 4
	var cols_b := mini(4, belt_count)
	for bi in belt_count:
		var col_i := bi % cols_b
		var row_i := bi / cols_b
		var br := Rect2(left_x + float(col_i) * (BELT_SLOT + BELT_GAP), top_y + 22.0 + float(row_i) * (BELT_SLOT + BELT_GAP), BELT_SLOT, BELT_SLOT)
		_belt_rects.append(br)
		var is_hov := br.has_point(_mouse_pos)
		draw_rect(br, Color(0.18, 0.21, 0.24, 0.92 * content_a))
		draw_rect(br.grow(-3.0), Color(0.09, 0.11, 0.14, 0.94 * content_a))
		if is_hov:
			draw_rect(br, Color(0.86, 0.82, 0.68, 0.18 * content_a))
		# Key number
		draw_string(_font, br.position + Vector2(5.0, 14.0), str(bi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.64, 0.68, 0.72, content_a))
		if _hotbar != null and bi < _hotbar.slots.size():
			var sl: Dictionary = _hotbar.slots[bi]
			if String(sl.id) != "" and sl.tex != null:
				_draw_stacked_icon(sl.tex, int(sl.slices), br.get_center() + Vector2(0.0, 4.0), 3.0, 0.35 if String(sl.id) == "revolver" else 0.0, content_a)
				if int(sl.count) > 1:
					draw_string(_font, br.end - Vector2(20.0, 5.0), "×%d" % int(sl.count), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.94, 0.90, content_a))

	# LEFT BOTTOM: Yellowed handwritten paper field tag!
	var tag_y := top_y + 92.0
	var tag_r := Rect2(left_x, tag_y, left_w - 14.0, grid_h - 70.0)
	draw_rect(Rect2(tag_r.position + Vector2(3.0, 4.0), tag_r.size), Color(0.03, 0.04, 0.03, 0.45 * content_a))
	draw_rect(tag_r, Color(0.84, 0.80, 0.70, 0.94 * content_a))
	draw_rect(Rect2(tag_r.position.x, tag_r.position.y, tag_r.size.x, 22.0), Color(0.76, 0.72, 0.60, 0.95 * content_a))
	# Brass pin at top center of paper tag
	draw_rect(Rect2(tag_r.position.x + tag_r.size.x * 0.5 - 3.0, tag_r.position.y + 4.0, 6.0, 6.0), Color(0.62, 0.48, 0.24, content_a))
	draw_rect(Rect2(tag_r.position.x + tag_r.size.x * 0.5 - 2.0, tag_r.position.y + 5.0, 2.0, 2.0), Color(0.92, 0.84, 0.58, content_a))

	var ink := Color(0.14, 0.13, 0.11, content_a)
	var ink_sub := Color(0.32, 0.29, 0.24, content_a)
	if not _hover_item.is_empty():
		var hid := String(_hover_item.id)
		var meta: Dictionary = ITEM_META.get(hid, {"w": 1, "h": 1, "weight": 0.4, "note": ""})
		draw_string(_font, tag_r.position + Vector2(10.0, 40.0), String(_hover_item.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
		draw_string(_font, tag_r.position + Vector2(10.0, 60.0), "占用 %d×%d 格   ·   %.1f kg" % [int(_hover_item.w), int(_hover_item.h), float(meta.weight) * float(_hover_item.count)], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_sub)
		draw_rect(Rect2(tag_r.position.x + 10.0, tag_r.position.y + 68.0, tag_r.size.x - 20.0, 1.0), Color(0.56, 0.52, 0.42, 0.7 * content_a))
		var lines := String(meta.get("note", "")).split("\n")
		for li in lines.size():
			draw_string(_font, tag_r.position + Vector2(10.0, 88.0 + float(li) * 18.0), lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
	else:
		draw_string(_font, tag_r.position + Vector2(10.0, 44.0), "物资清点签", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
		draw_string(_font, tag_r.position + Vector2(10.0, 68.0), "左键拖拽整理格位", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_sub)
		draw_string(_font, tag_r.position + Vector2(10.0, 86.0), "拖拽时按 R 旋转 90°", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_sub)
		draw_string(_font, tag_r.position + Vector2(10.0, 104.0), "Ctrl+左键 快速转移", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_sub)
		draw_string(_font, tag_r.position + Vector2(10.0, 122.0), "右键直接使用消耗品", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_sub)

	# RIGHT PANEL: 6x5 Spatial Canvas Grid
	for gy in GRID_ROWS:
		for gx in GRID_COLS:
			var cr := Rect2(_grid_origin.x + float(gx) * CELL, _grid_origin.y + float(gy) * CELL, CELL, CELL)
			draw_rect(cr, Color(0.15, 0.18, 0.15, 0.92 * content_a))
			draw_rect(cr.grow(-1.5), Color(0.09, 0.11, 0.10, 0.94 * content_a))

	# Drag placement preview footprint (warm ivory valid / dark crimson conflict!)
	if not _dragging.is_empty():
		var dit: Dictionary = _dragging.item
		var pgx := int(floor((_mouse_pos.x - _grid_origin.x - float(dit.w) * CELL * 0.5) / CELL + 0.5))
		var pgy := int(floor((_mouse_pos.y - _grid_origin.y - float(dit.h) * CELL * 0.5) / CELL + 0.5))
		if pgx >= -1 and pgy >= -1 and pgx <= GRID_COLS and pgy <= GRID_ROWS:
			var valid := _can_place(pgx, pgy, int(dit.w), int(dit.h))
			var pr := Rect2(_grid_origin.x + float(pgx) * CELL, _grid_origin.y + float(pgy) * CELL, float(dit.w) * CELL, float(dit.h) * CELL)
			var fill_c := Color(0.84, 0.80, 0.64, 0.20 * content_a) if valid else Color(0.56, 0.08, 0.09, 0.34 * content_a)
			var edge_c := Color(0.90, 0.86, 0.72, 0.85 * content_a) if valid else Color(0.76, 0.14, 0.16, 0.92 * content_a)
			draw_rect(pr.grow(-1.0), fill_c)
			draw_rect(pr.grow(-1.0), edge_c, false, 2.0)

	# Draw placed grid items
	for it in grid_items:
		var r := Rect2(
			_grid_origin.x + float(it.x) * CELL + 2.0,
			_grid_origin.y + float(it.y) * CELL + 2.0,
			float(it.w) * CELL - 4.0, float(it.h) * CELL - 4.0
		)
		var is_hov := (not _hover_item.is_empty() and _hover_item == it)
		var lift := (-3.0 if is_hov else 0.0) + sin(float(it.settle) * PI) * 4.0
		var ir := Rect2(r.position + Vector2(0.0, lift), r.size)
		draw_rect(Rect2(r.position + Vector2(2.0, 3.0), r.size), Color(0.02, 0.03, 0.02, 0.45 * content_a))
		draw_rect(ir, Color(0.20, 0.24, 0.21, 0.95 * content_a))
		draw_rect(ir.grow(-2.0), Color(0.14, 0.17, 0.15, 0.96 * content_a))
		var icon_rot := (PI * 0.5 if bool(it.rotated) else 0.0) + (0.25 if String(it.id) == "revolver" else 0.0)
		var icon_sc := (3.6 if is_hov else 3.2) * (1.0 + 0.08 * sin(float(it.settle) * PI))
		if it.tex != null:
			_draw_stacked_icon(it.tex, int(it.slices), ir.get_center() + Vector2(0.0, 4.0), icon_sc, icon_rot, content_a)
		if int(it.count) > 1:
			draw_string(_font, ir.end - Vector2(20.0, 5.0), "×%d" % int(it.count), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.94, 0.92, 0.86, content_a))

	# Bottom stitched weight bar
	var wt := compute_total_weight()
	var wt_ratio := clampf(wt / MAX_WEIGHT, 0.0, 1.0)
	var bar_y := _grid_origin.y + grid_h + 14.0
	draw_string(_font, Vector2(_grid_origin.x, bar_y + 11.0), "负重 %.1f / %.1f kg" % [wt, MAX_WEIGHT], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.76, 0.74, 0.66, content_a))
	var bar_r := Rect2(_grid_origin.x + 114.0, bar_y + 3.0, grid_w - 114.0, 10.0)
	draw_rect(bar_r, Color(0.07, 0.09, 0.08, 0.95 * content_a))
	var bar_c := Color(0.68, 0.12, 0.14, content_a) if wt_ratio > 0.82 else Color(0.76, 0.64, 0.34, content_a)
	draw_rect(Rect2(bar_r.position + Vector2(1.0, 1.0), Vector2((bar_r.size.x - 2.0) * wt_ratio, bar_r.size.y - 2.0)), bar_c)

	# Draw currently dragged item floating cleanly under the mouse cursor with lifted shadow!
	if not _dragging.is_empty():
		var dit: Dictionary = _dragging.item
		var dw := float(dit.w) * CELL - 4.0
		var dh := float(dit.h) * CELL - 4.0
		var dr := Rect2(_mouse_pos - Vector2(dw * 0.5, dh * 0.5) - Vector2(0.0, 6.0), Vector2(dw, dh))
		draw_rect(Rect2(dr.position + Vector2(6.0, 10.0), dr.size), Color(0.02, 0.03, 0.02, 0.50))
		draw_rect(dr, Color(0.24, 0.28, 0.25, 0.94))
		draw_rect(dr.grow(-2.0), Color(0.16, 0.20, 0.18, 0.96))
		var rot_d := (PI * 0.5 if bool(dit.rotated) else 0.0) + float(_dragging.rot_kick)
		if dit.tex != null:
			_draw_stacked_icon(dit.tex, int(dit.slices), dr.get_center() + Vector2(0.0, 4.0), 3.7, rot_d, 1.0)


func _draw_stacked_icon(tex: Texture2D, slices: int, pos: Vector2, px_scale: float, rot: float, alpha: float) -> void:
	var sw := float(tex.get_width()) / float(slices)
	var sh := float(tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var step := 1.45 * (px_scale / 3.4)
	var mod := Color(1.0, 1.0, 1.0, alpha)
	for s_i in slices:
		var src := Rect2(s_i * sw, 0.0, sw, sh)
		var lp := Vector2(pos.x, pos.y - float(s_i) * step)
		draw_set_transform(lp, rot, Vector2(px_scale, px_scale))
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
