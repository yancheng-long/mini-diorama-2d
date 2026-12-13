class_name EquipmentPanelUI
extends RefCounted

## Radial 8-slot Equipment Ring popped straight OUT from the enlarged bottom-left live character!
## Uses exact Fig-1 StackedHotbar 3D metallic slot frames via UiStackDraw.draw_hotbar_slot_frame,
## per-slot hover/lock-in springs (Rule 23), and direct guide lines to exact body part positions.

const SLOT_SIZE := 44.0
const SLOT_GAP := 8.0

var equipment := EquipmentSystem.new()
var is_open: bool = false
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _slot_rects: Dictionary = {}  # slot_id -> Rect2
var _slot_sc: Dictionary = {}     # slot_id -> float spring scale
var _slot_vsc: Dictionary = {}    # slot_id -> float spring velocity
var _drag_slot: String = ""
var _drag_item: Dictionary = {}
var _drag_pos: Vector2 = Vector2.ZERO


func _init() -> void:
	equipment.load_defaults()
	for s: String in EquipmentSystem.SLOTS:
		_slot_sc[s] = 1.0
		_slot_vsc[s] = 0.0


func toggle() -> void:
	is_open = not is_open
	_open_vel += 4.6 if is_open else -3.2


func close() -> void:
	is_open = false
	_drag_slot = ""
	_drag_item = {}


func is_dragging_worn() -> bool:
	return not _drag_slot.is_empty() and not _drag_item.is_empty()


## Rule 23 tactile "lock-in" recoil: snaps slot down to 0.78 then springs crisply back to 1.0!
func trigger_lock_pulse(slot: String) -> void:
	if _slot_sc.has(slot):
		_slot_sc[slot] = 0.78
		_slot_vsc[slot] = 1.8


func get_open_progress() -> float:
	return clampf(_open_t, 0.0, 1.15)


func tick(delta: float, bag_open: bool, pointer: Vector2 = Vector2.ZERO, drag_wearable_slot: String = "") -> void:
	var dt := minf(delta, 0.04)
	var goal := 1.0 if (bag_open and is_open) else 0.0
	if goal == 0.0 and _open_t == 0.0 and _open_vel == 0.0:
		return
	_open_vel = UiSpring.step_velocity(_open_t, _open_vel, goal, 225.0, 16.0, dt)
	_open_t = clampf(_open_t + _open_vel * dt, 0.0, 1.15)
	if goal < 0.5 and _open_t < 0.015 and absf(_open_vel) < 0.04:
		_open_t = 0.0
		_open_vel = 0.0
		for slot: String in EquipmentSystem.SLOTS:
			_slot_sc[slot] = 1.0
			_slot_vsc[slot] = 0.0
		return

	# Rule 23: Smooth hover enlargement + bigger swell when dragging a matching item over slot!
	for s: String in EquipmentSystem.SLOTS:
		var r: Rect2 = _slot_rects.get(s, Rect2())
		var hov := (_open_t > 0.35 and r.size.x > 4.0 and r.grow(3.0).has_point(pointer))
		var drag_match := (not drag_wearable_slot.is_empty() and drag_wearable_slot == s and hov)
		var target_sc := 1.24 if drag_match else (1.16 if hov else 1.0)
		var v := UiSpring.step_velocity(float(_slot_sc[s]), float(_slot_vsc[s]), target_sc, 290.0, 18.0, dt)
		_slot_vsc[s] = v
		_slot_sc[s] = clampf(float(_slot_sc[s]) + v * dt, 0.72, 1.32)


func slot_at(pos: Vector2) -> String:
	if _open_t < 0.35:
		return ""
	for s: String in _slot_rects.keys():
		var r: Rect2 = _slot_rects[s]
		if r.grow(4.0).has_point(pos):
			return s
	return ""


func slot_center(slot: String) -> Vector2:
	var r: Rect2 = _slot_rects.get(slot, Rect2())
	return r.get_center() if r.size.x > 0.0 else Vector2.ZERO


func hovered_item_info(pointer: Vector2) -> Dictionary:
	var s := slot_at(pointer)
	if s.is_empty():
		return {}
	var it := equipment.get_item(s)
	if it.is_empty():
		return {}
	return {"id": String(it.id), "name": String(it.name), "pos": _slot_rects[s].get_center()}


func begin_drag_from_slot(pos: Vector2) -> bool:
	var s := slot_at(pos)
	if s.is_empty() or not equipment.has_item(s):
		return false
	_drag_slot = s
	_drag_item = equipment.get_item(s)
	_drag_pos = pos
	return true


func update_drag(pos: Vector2) -> void:
	_drag_pos = pos


func finish_drag(pos: Vector2, pouch_rect: Rect2, safe_rects: Array[Rect2], backpack: BackpackUI) -> bool:
	if not is_dragging_worn():
		return false
	var s := _drag_slot
	var it := _drag_item
	_drag_slot = ""
	_drag_item = {}
	# 1. Dropped inside backpack pouch -> unequip into pouch (only when a bag is worn and item fits!)
	if pouch_rect.grow(28.0).has_point(pos):
		if s == "backpack" or not backpack.has_backpack_equipped():
			return false
		var ok := backpack.add_pouch_item(String(it.id), String(it.name), ItemCatalog.world_tex(String(it.id)), ItemCatalog.world_slices(String(it.id)), pos - pouch_rect.get_center())
		if ok:
			equipment.unequip(s)
			trigger_lock_pulse(s)
			return true
		return false
	# 2. Dropped back onto equipment slots / character portrait / hotbar / container -> keep worn
	if panel_contains(pos):
		return false
	for sr in safe_rects:
		if sr.grow(10.0).has_point(pos):
			return false
	# 3. Dropped into open world area -> unequip and drop straight onto the ground!
	if s == "backpack":
		backpack.extract_bag_contents_for_drop()
	equipment.unequip(s)
	trigger_lock_pulse(s)
	backpack.item_dropped_to_world.emit(String(it.id), String(it.name), 1)
	return true


func hit_close(_pos: Vector2) -> bool:
	return false


func panel_contains(pos: Vector2) -> bool:
	return not slot_at(pos).is_empty()


## Clean 2-column slot layout fanned around the enlarged bottom-left character!
static func _target_offset_for(slot: String) -> Vector2:
	var col0_x := 82.0
	var col1_x := 82.0 + SLOT_SIZE + SLOT_GAP + 8.0
	match slot:
		"hat":       return Vector2(col0_x, -124.0)
		"head_acc":  return Vector2(col1_x, -124.0)
		"top":       return Vector2(col0_x, -68.0)
		"gloves":    return Vector2(col1_x, -68.0)
		"pants":     return Vector2(col0_x, -12.0)
		"backpack":  return Vector2(col1_x, -12.0)
		"shoes":     return Vector2(col0_x, 44.0)
		"underwear": return Vector2(col1_x, 44.0)
	return Vector2(col0_x, 0.0)


## Exact anchor offset on the enlarged full-body character sprite stack for each wearable slot!
static func _body_anchor_offset(slot: String, char_scale: float) -> Vector2:
	var k := char_scale
	match slot:
		"hat":       return Vector2(0.0, -96.0 * k)
		"head_acc":  return Vector2(4.0, -78.0 * k)
		"top":       return Vector2(6.0, -48.0 * k)
		"gloves":    return Vector2(18.0, -34.0 * k)
		"backpack":  return Vector2(-8.0, -44.0 * k)
		"underwear": return Vector2(2.0, -20.0 * k)
		"pants":     return Vector2(4.0, -6.0 * k)
		"shoes":     return Vector2(4.0, 26.0 * k)
	return Vector2.ZERO


func draw_panel(canvas: CanvasItem, alpha: float, char_feet: Vector2, char_zoom: float, pointer: Vector2) -> void:
	if _open_t <= 0.02:
		return
	var a := clampf(_open_t * 1.35, 0.0, 1.0) * alpha
	var pop := clampf(_open_t, 0.0, 1.12)
	var base_sc := lerpf(0.35, 1.0, minf(1.0, pop))
	var panel_origin := char_feet + Vector2(0.0, -56.0)

	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_slot_rects.clear()

	# 1. Exact guide lines pointing from each equipment slot straight to its matching body part!
	for s: String in EquipmentSystem.SLOTS:
		var slot_c := panel_origin + _target_offset_for(s) * pop
		var body_pt := char_feet + _body_anchor_offset(s, char_zoom)
		var is_hov := Rect2(slot_c - Vector2(SLOT_SIZE, SLOT_SIZE) * 0.5, Vector2(SLOT_SIZE, SLOT_SIZE)).grow(3.0).has_point(pointer)
		var line_col := Color(0.92, 0.78, 0.42, 0.65 * a) if is_hov else Color(0.72, 0.78, 0.88, 0.28 * a)
		canvas.draw_line(body_pt, slot_c + Vector2(-SLOT_SIZE * 0.5 * base_sc, 0.0), line_col, 1.4 if is_hov else 1.0)
		canvas.draw_circle(body_pt, 3.0 if is_hov else 2.2, line_col)

	# 2. Fig-1 StackedHotbar-style beveled metallic slots with smooth hover & lock-in springs!
	for s: String in EquipmentSystem.SLOTS:
		var slot_c := panel_origin + _target_offset_for(s) * pop
		var s_sc := base_sc * float(_slot_sc.get(s, 1.0))
		var sr_hit := Rect2(slot_c - Vector2(SLOT_SIZE, SLOT_SIZE) * 0.5 * s_sc, Vector2(SLOT_SIZE, SLOT_SIZE) * s_sc)
		_slot_rects[s] = sr_hit
		var hov := sr_hit.grow(3.0).has_point(pointer)
		var top_r := UiStackDraw.draw_hotbar_slot_frame(canvas, slot_c, SLOT_SIZE, s_sc, hov, a)
		var it := equipment.get_item(s)
		if it.is_empty():
			var lbl: String = String(EquipmentSystem.SLOT_LABELS.get(s, s))
			canvas.draw_string(GameFonts.ui(), Vector2(top_r.position.x, top_r.get_center().y + 4.0 * s_sc), lbl, HORIZONTAL_ALIGNMENT_CENTER, top_r.size.x, int(round(11.0 * s_sc)), Color(0.68, 0.73, 0.82, 0.85 * a))
		elif _drag_slot != s:
			var tex: Texture2D = it.get("hd_tex", null)
			var sl: int = int(it.get("hd_slices", 9))
			if tex != null:
				var is_big_bag := (sl >= 12 and tex.get_height() >= 60)
				var ic_sc := (0.48 if is_big_bag else 0.92) * s_sc
				var ic_step := (0.26 if is_big_bag else 0.52) * s_sc
				UiStackDraw.draw_icon(canvas, tex, sl, top_r.get_center() + Vector2(0.0, 2.0 * s_sc), ic_sc, 0.0, ic_step, Color(1, 1, 1, a))

	# Dragged folded garment under pointer
	if is_dragging_worn():
		var tex: Texture2D = _drag_item.get("hd_tex", null)
		var sl: int = int(_drag_item.get("hd_slices", 9))
		if tex != null:
			var is_big_bag := (sl >= 12 and tex.get_height() >= 60)
			var dg_sc := 1.65 if is_big_bag else 1.85
			var dg_step := 0.78 if is_big_bag else 1.15
			UiStackDraw.draw_icon(canvas, tex, sl, _drag_pos, dg_sc, 0.0, dg_step, Color(1, 1, 1, a))
