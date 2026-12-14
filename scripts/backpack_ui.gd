class_name BackpackUI
extends Control

# FIELD GEAR Free-Form Physics Rummaging Backpack UI + Bongo-Cat Live Portrait:
# - True shaped military canvas rucksack (top carry handle, straps, brass buckles, hinging curved flap, zipper)
# - ZERO grid! Free-form open cloth pouch with 3x HD pixel-stacked items, elastic chain-reaction collisions & Q-elastic springs
# - Left Panel: Live player status (HP, state) + Bongo-Cat-style pixel character whose hands & head track your rummaging live!
# - Dynamic capacity bar appears when dragging in/out; dragging outside the backpack drops the item right onto the 2D map!

signal closed
signal item_used(item_id: String)
signal item_dropped_to_world(item_id: String, item_name: String, count: int)
signal box_tapped(opened: bool)
signal hotbar_modified
signal container_item_taken(item_id: String, count: int)
signal container_item_stored(item_id: String, count: int)
signal container_zone_revealed
signal collectible_revealed(rarity: String)
signal settled_drop_rejected(item: Dictionary, drop_pos: Vector2)
signal item_inspect_requested(item_info: Dictionary)
signal currency_collected(screen_pos: Vector2, amount: int, tex: Texture2D, slices: int)

var try_load_revolver_cb: Callable = Callable()
var try_load_battery_cb: Callable = Callable()
var try_drop_blueprint_cb: Callable = Callable()
var try_drop_lockpick_cb: Callable = Callable()
var highlight_tag_cb: Callable = Callable()
var is_sell_trade_cb: Callable = Callable()

const MAX_CAPACITY := 10
const TEX_UI_BACKPACK_CANVAS_HD := preload("res://assets/sprites/ui_backpack_canvas_hd.png")
const TEX_UI_BACKPACK_LID_HD := preload("res://assets/sprites/ui_backpack_lid_hd.png")
const SFX_ZIP_OPEN := preload("res://assets/audio/mix/zipper_open.wav")
const SFX_ZIP_CLOSE := preload("res://assets/audio/mix/zipper_close.wav")
const BELT_SLOT := 44.0
const BELT_GAP := 6.0
const SHADER_CONT_FADE := preload("res://shaders/container_viewport_fade.gdshader")

# 3x HD item specs (size cost, collision radius, HD texture, layers, usable, category, rarity, has_fake, base_value)
var cassette_deck := CassetteDeck.new()
var turntable_deck := TurntableDeck.new()
var price_tag := ItemPriceTagUI.new()
var equip_panel := EquipmentPanelUI.new()
var _dust_puffs: Array[Dictionary] = []
var _last_dropped_bag_contents: Array = []
var _zip_t: float = 0.0
var _lid_open_t: float = 0.0
var _zip_open_played: bool = false
var _zip_close_played: bool = false
var _zip_sfx := preload("res://scripts/voice_pool.gd").new()


func _play_zip_sfx(stream: AudioStream, vol_db: float) -> void:
	if _zip_sfx.voices.is_empty():
		_zip_sfx.setup(self, 3)
	_zip_sfx.play(stream, vol_db, 0.035)


var _last_char_feet: Vector2 = Vector2.ZERO
var _last_char_zoom: float = 1.0

const ITEM_SPECS := ItemCatalog.SPECS

# Outfit color palettes matching WorldData.TEX_OUTFITS[0..5] for the Bongo-Cat portrait!
const OUTFIT_COLORS := [
	{"shirt": Color("8a2b28"), "dark": Color("581b19"), "hair": Color("241c18"), "skin": Color("d6a484")},
	{"shirt": Color("3a5c7a"), "dark": Color("243b50"), "hair": Color("1e1c20"), "skin": Color("d8aa8a")},
	{"shirt": Color("4a6244"), "dark": Color("2e3f2a"), "hair": Color("3c281c"), "skin": Color("d4a282")},
	{"shirt": Color("6a5274"), "dark": Color("44324c"), "hair": Color("201818"), "skin": Color("dcb092")},
	{"shirt": Color("9a7438"), "dark": Color("644a22"), "hair": Color("2a2018"), "skin": Color("d29e7e")},
	{"shirt": Color("383c44"), "dark": Color("22262c"), "hair": Color("18181a"), "skin": Color("d6a686")},
]

var is_open: bool = false
var input_blocked: bool = false  # True when a higher modal (e.g. ItemInspectUI) is open on top!
var inventory := preload("res://scripts/player_inventory.gd").new()
var pouch_items: Array[Dictionary] = inventory.items  # {uid, id, name, tex, slices, hd_tex, hd_slices, pos, vel, rot, vrot, radius, sx, sy, vsx, vsy, lift_z}
var _motion := preload("res://scripts/pouch_motion.gd").new()
var _hotbar: StackedHotbar
var _ctx_menu: Dictionary = {}  # Right-click item interaction popup menu!
var _loot_reveals: Array[Dictionary] = []  # Escalating 5-tier extraction-shooter collectible reveal bursts!
var _fresh_gleams: Array[Dictionary] = []  # One-shot brand-new gleaming sparkle FX after Gold/Red reveal finishes!

# Live player, revolver & flashlight status fed from game_main
var player_health: int = 100
var player_outfit_idx: int = 0
var player_has_revolver: bool = false
var revolver_ammo: int = 6
var revolver_max: int = 6
var player_has_flashlight: bool = false
var fl_has_battery: bool = false
var fl_battery_pct: float = 0.0

# Seamless open/close animation state
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _cap_alpha: float = 0.0
var _font: Font

# Physics, tactile drag inertia & 0.5s blank-space swipe-scoop state
var _dragging: Dictionary = {}   # {source:"pouch"|"belt"|"container", orig_slot:int, item:Dict, prev_mouse:Vector2, start_mouse:Vector2}
var _drag_pos: Vector2 = Vector2.ZERO
const FOCUS_ITEM_SCALE := 1.5
const FOCUS_ITEM_SPEED := 17.0
const CONTAINER_ITEM_SCALE := 0.88
var _focused_pouch_index := -1
var _focused_container_hit: Dictionary = {}
var _drag_vel: Vector2 = Vector2.ZERO
var _drag_tilt: Vector2 = Vector2.ZERO
var _drag_swing: float = 0.0
var _drag_vswing: float = 0.0
var _drag_lift: float = 0.0
var _drag_sx: float = 1.0
var _drag_sy: float = 1.0
var _drag_vsx: float = 0.0
var _drag_vsy: float = 0.0

var _scoop_hold_active: bool = false
var _scoop_hold_t: float = 0.0
var _scoop_mode: bool = false
var _scoop_filter_id: String = ""
var _scoop_items: Array[Dictionary] = []  # Array of {source, orig_slot, orig_zone, orig_pos, item, trail_pos}

var _mouse_pos: Vector2 = Vector2.ZERO
var _bag_rect: Rect2 = Rect2()
var _pouch_rect: Rect2 = Rect2()
var _left_rect: Rect2 = Rect2()
var _belt_rects: Array[Rect2] = []
var _bag_sparks: Array[Dictionary] = []
var _drag_trail_acc: float = 0.0

# Silky Side-View Magnified Revolver + Left Swing-Out Cylinder loading showcase state!
var _rev_inspect_t: float = 0.0
var _rev_inspect_vel: float = 0.0
var _cyl_swing_t: float = 0.0
var _cyl_swing_vel: float = 0.0
var _cyl_rot_cur: float = 0.0
var _cyl_rot_goal: float = 0.0
var _cyl_rot_vel: float = 0.0
var _rev_hold_t: float = 0.0
var _rev_kick: float = 0.0
var _rev_vkick: float = 0.0
var _insert_bullet_t: float = 0.0
var _rev_showcase_rect: Rect2 = Rect2()

# Unified Side-View Magnified Flashlight + Unscrewing Left Tail-Cap Battery Bay showcase!
var _fl_inspect_t: float = 0.0
var _fl_inspect_vel: float = 0.0
var _fl_cap_t: float = 0.0
var _fl_cap_vel: float = 0.0
var _fl_hold_t: float = 0.0
var _fl_kick: float = 0.0
var _fl_vkick: float = 0.0
var _insert_bat_t: float = 0.0
var _fl_showcase_rect: Rect2 = Rect2()

var rummage := preload("res://scripts/rummage_pose.gd").new()
var portrait_facing := PI * 0.5
const OrderSheet = preload("res://scripts/order_sheet.gd")
var _order_follow: Array[Dictionary] = []
var _order_hand := preload("res://scripts/order_hand.gd").new()
var order_submit: Callable
var _order_menu_item: Dictionary = {}
var _order_button := Rect2()
var _order_button_state := StackedButtonHelper.make_state()
var _order_message := ""
var _order_until := 0
var _order_drag_id := ""
var _char_bounce: float = 0.0
var _char_vbounce: float = 0.0
var _char_toss_kick: float = 0.0
var _char_r_hand_pos: Vector2 = Vector2.ZERO
var _toss_fx: Array[Dictionary] = []               # Low-poly tossed items arcing out of the character's hand!
var _bag_tilt: Vector2 = Vector2.ZERO              # Smooth mouse-follow 2.5D parallax tilt!
var _anim_clock: float = 0.0

# Right-side 3x HD Searchable Container panel state (true 1:1 backpack scale + 4-way viewport fade & scroll!)
var active_container: Dictionary = {}
var _container_rect: Rect2 = Rect2()
var _container_zone_rects: Array[Rect2] = []
var _container_tilt: Vector2 = Vector2.ZERO
var _container_shake: float = 0.0
var _cont_scroll: Vector2 = Vector2.ZERO
var _cont_scroll_goal: Vector2 = Vector2.ZERO
var _cont_max_scroll: Vector2 = Vector2.ZERO
var _cont_full_size: Vector2 = Vector2.ZERO
var _cont_scale_val: float = 1.0
var _cont_nav_rects: Dictionary = {}
var _nav_btn_state: Dictionary = {
	"down":  {"press": 0.0, "vpress": 0.0, "hover": 0.0},
	"up":    {"press": 0.0, "vpress": 0.0, "hover": 0.0},
	"right": {"press": 0.0, "vpress": 0.0, "hover": 0.0},
	"left":  {"press": 0.0, "vpress": 0.0, "hover": 0.0},
}
var _cont_group: CanvasGroup
var _cont_canvas: Node2D
var _cont_fade_mat: ShaderMaterial
var _overlay_canvas: Control
var _glow_radial_tex: ImageTexture = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = GameFonts.ui()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	add_child(cassette_deck)
	add_child(turntable_deck)

	_cont_fade_mat = ShaderMaterial.new()
	_cont_fade_mat.shader = SHADER_CONT_FADE
	_cont_group = CanvasGroup.new()
	_cont_group.z_index = 1
	_cont_group.material = _cont_fade_mat
	_cont_group.fit_margin = 200.0
	_cont_group.clear_margin = 200.0
	add_child(_cont_group)

	_cont_canvas = Node2D.new()
	_cont_canvas.draw.connect(_on_cont_canvas_draw)
	_cont_group.add_child(_cont_canvas)

	_overlay_canvas = Control.new()
	_overlay_canvas.z_index = 2
	_overlay_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_canvas.draw.connect(_on_overlay_canvas_draw)
	add_child(_overlay_canvas)


func bind_hotbar(hb: StackedHotbar) -> void:
	_hotbar = hb


func set_player_state(hp: int, outfit_idx: int, has_rev: bool = false, rev_ammo: int = 6, rev_max: int = 6, has_fl: bool = false, has_bat: bool = false, bat_pct: float = 0.0) -> void:
	player_health = hp
	player_outfit_idx = outfit_idx
	player_has_revolver = has_rev
	revolver_ammo = rev_ammo
	revolver_max = maxi(1, rev_max)
	player_has_flashlight = has_fl
	fl_has_battery = has_bat
	fl_battery_pct = clampf(bat_pct, 0.0, 100.0)


func open_bag() -> void:
	if is_open:
		return
	is_open = true
	_char_toss_kick = 0.0
	rummage.start(get_player_tex(), has_backpack_equipped())
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dragging = {}
	_scoop_hold_active = false
	_scoop_hold_t = 0.0
	_scoop_mode = false
	_scoop_filter_id = ""
	_scoop_items.clear()
	_open_vel = 2.6
	_char_vbounce += 4.5
	# Give items a subtle lively jostle as the backpack flops open!
	for it in pouch_items:
		it.vel += Vector2(randf_range(-45, 45), randf_range(-35, 45))
		it.vrot += randf_range(-3.0, 3.0)
		it.vsx += 2.2
		it.vsy -= 2.2
	queue_redraw()


func open_turntable_panel() -> void:
	active_container = {}
	_container_zone_rects.clear()
	_container_rect = Rect2()
	turntable_deck.world_mode = true
	if is_open:
		_char_vbounce += 4.0
		_redraw_all()
	else:
		open_bag()


func open_with_container(container: Dictionary) -> void:
	turntable_deck.world_mode = false
	equip_panel.close()
	active_container = container
	_container_zone_rects.clear()
	_container_shake = 2.5
	_cont_scroll = Vector2.ZERO
	_cont_scroll_goal = Vector2.ZERO
	_cont_max_scroll = Vector2.ZERO
	_cont_nav_rects.clear()
	SearchableContainer.ensure_active_zone_searching(active_container)
	if is_open:
		_char_vbounce += 4.0
		_redraw_all()
	else:
		open_bag()


func restore_trade_items(snapshot: Array[Dictionary]) -> void:
	# Cancel ongoing ownership transfers before restoring either side. Closing
	# the bag afterwards must not put a held item into the pouch twice.
	_cancel_drag()
	_cancel_scoop()
	inventory.items.assign(snapshot.duplicate(true))
	_focused_pouch_index = -1


func close_bag() -> void:
	if not is_open:
		return
	_ctx_menu.clear()
	_loot_reveals.clear()
	_fresh_gleams.clear()
	_cancel_drag()
	_cancel_scoop()
	is_open = false
	_order_menu_item = {}
	_order_until = 0
	_clear_order_follow()
	rummage.start(get_player_tex(), has_backpack_equipped())
	turntable_deck.world_mode = false
	equip_panel.close()
	active_container = {}
	_container_rect = Rect2()
	_container_zone_rects.clear()
	_cont_scroll = Vector2.ZERO
	_cont_scroll_goal = Vector2.ZERO
	_cont_max_scroll = Vector2.ZERO
	_cont_nav_rects.clear()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()
	_redraw_all()


func _redraw_all() -> void:
	queue_redraw()
	if _cont_canvas != null:
		_cont_canvas.queue_redraw()
	if _overlay_canvas != null:
		_overlay_canvas.queue_redraw()


func toggle_bag() -> void:
	if is_open:
		close_bag()
	else:
		open_bag()


func get_open_progress() -> float:
	return clampf(_open_t, 0.0, 1.0)


func get_watch_dock_pos() -> Vector2:
	# Dock the smartwatch cleanly right beside the open backpack & crouching character!
	if _left_rect.size.x > 10.0:
		return Vector2(_left_rect.position.x - 42.0, _left_rect.get_center().y + 18.0)
	return Vector2.ZERO


func basket_center(fallback: Rect2) -> Vector2:
	return fallback.get_center() if _container_zone_rects.is_empty() else _container_zone_rects[0].get_center()


func get_container_rect() -> Rect2:
	return _container_rect


func get_bag_rect() -> Rect2:
	return _bag_rect


func is_dragging() -> bool:
	return not _dragging.is_empty()


func has_backpack_equipped() -> bool:
	return equip_panel != null and equip_panel.equipment.has_item("backpack")


func current_bag_id() -> String:
	if not has_backpack_equipped():
		return ""
	return String(equip_panel.equipment.get_item("backpack").get("id", "backpack"))


func current_bag_cap() -> int:
	if not has_backpack_equipped():
		return 0
	var sp := ItemCatalog.spec(current_bag_id())
	return int(sp.get("bag_cap", MAX_CAPACITY))


static func item_effective_vol(item_id: String) -> int:
	return ItemCatalog.effective_volume(item_id)


func extract_bag_contents_for_drop() -> Array:
	_last_dropped_bag_contents = pouch_items.duplicate(true)
	pouch_items.clear()
	_focused_pouch_index = -1
	return _last_dropped_bag_contents


func take_last_dropped_bag_contents() -> Array:
	var out := _last_dropped_bag_contents
	_last_dropped_bag_contents = []
	return out


func restore_bag_contents(contents: Array) -> void:
	inventory.restore_bag_contents(contents)


func used_capacity() -> int:
	return inventory.used_capacity()


func held_pouch_vol() -> int:
	if _dragging.is_empty() or String(_dragging.source) != "pouch":
		return 0
	return item_effective_vol(String(_dragging.item.id))


func total_weight_g() -> int:
	return inventory.total_weight_g(_hotbar, _dragging, equip_panel.equipment if equip_panel != null else null)


func get_weight_speed_mul() -> float:
	var kg := float(total_weight_g()) / 1000.0
	return clampf(1.0 - kg * 0.018, 0.58, 1.0)


func can_add_item(item_id: String) -> bool:
	if not has_backpack_equipped():
		return false
	return used_capacity() + item_effective_vol(item_id) <= current_bag_cap()


func _hd_tex_for(item_id: String, fallback: Texture2D) -> Texture2D:
	return ItemCatalog.hd_tex(item_id, fallback)


func _world_tex_for(item_id: String) -> Texture2D:
	return ItemCatalog.world_tex(item_id, WorldData.TEX_BOTTLE)


func _world_slices_for(item_id: String) -> int:
	return ItemCatalog.world_slices(item_id, 4)


func _is_stackable_item(item_id: String) -> bool:
	return ItemCatalog.is_stackable(item_id)


func add_pouch_item(item_id: String, item_name: String, tex: Texture2D, slices: int, drop_local: Vector2 = Vector2.INF, extra_meta: Dictionary = {}) -> bool:
	if not can_add_item(item_id):
		return false
	var spec: Dictionary = ITEM_SPECS.get(item_id, {"vol": 1, "radius": 24.0, "hd_slices": slices, "hd_scale": 2.4})
	inventory.next_uid += 1
	var spawn_p := drop_local
	if spawn_p == Vector2.INF:
		spawn_p = Vector2(randf_range(-52.0, 52.0), randf_range(-40.0, 44.0))
	var item_dict := {
		"uid": inventory.next_uid, "id": item_id, "name": item_name,
		"tex": tex, "slices": slices,
		"hd_tex": _hd_tex_for(item_id, tex), "hd_slices": int(spec.hd_slices),
		"pos": spawn_p, "vel": Vector2(randf_range(-25, 25), randf_range(-25, 25)),
		"rot": randf_range(-0.45, 0.45), "vrot": randf_range(-2.2, 2.2),
		"radius": float(spec.radius),
		"sx": 1.24, "sy": 0.78, "vsx": 0.0, "vsy": 0.0, "lift_z": 0.0,
		"clicks_left": 3 if item_id == "ammo_box" else 0,
		"is_fake": bool(extra_meta.get("is_fake", false)),
	}
	if extra_meta.has("durability"):
		item_dict["durability"] = int(extra_meta.get("durability", 0))
	elif spec.has("max_durability"):
		item_dict["durability"] = int(spec.get("max_durability", 0))
	pouch_items.append(item_dict)
	return true


# Backwards-compatible helper name for capture scripts / callers
func add_grid_item(item_id: String, item_name: String, tex: Texture2D, slices: int, count: int = 1, _stackable: bool = true) -> bool:
	var ok := false
	for _i in count:
		if add_pouch_item(item_id, item_name, tex, slices):
			ok = true
	return ok


func consume_item_anywhere(item_id: String) -> bool:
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
	for i in range(pouch_items.size() - 1, -1, -1):
		if String(pouch_items[i].id) == item_id:
			pouch_items.remove_at(i)
			return true
	# Also allow consuming directly from an open searchable container (identical interaction to backpack!)
	if not active_container.is_empty():
		var zones: Array = active_container.get("zones", [])
		for z in zones:
			if String(z.state) != "revealed":
				continue
			var z_items: Array = z.items
			for ii in range(z_items.size() - 1, -1, -1):
				var cit: Dictionary = z_items[ii]
				if String(cit.id) == item_id:
					if int(cit.get("count", 1)) > 1:
						cit.count = int(cit.count) - 1
					else:
						z_items.remove_at(ii)
					_redraw_all()
					return true
	return false


func count_item_total(item_id: String) -> int:
	return inventory.count_item_total(item_id, _hotbar)


func _cancel_drag() -> void:
	_clear_order_follow()
	if _dragging.is_empty():
		return
	var it: Dictionary = _dragging.item
	if String(_dragging.source) == "pouch":
		it.pos = it.pos.clamp(Vector2(-120, -90), Vector2(120, 90))
		pouch_items.append(it)
	elif String(_dragging.source) == "belt" and _hotbar != null:
		var idx: int = int(_dragging.orig_slot)
		if idx >= 0 and idx < _hotbar.slots.size():
			var restore_slot := {
				"id": String(it.id), "name": String(it.name),
				"tex": it.tex, "slices": int(it.slices), "count": int(_dragging.get("orig_count", 1)),
			}
			if it.has("durability"):
				restore_slot["durability"] = int(it.get("durability", 0))
			_hotbar.slots[idx] = restore_slot
			_hotbar.queue_redraw()
	elif String(_dragging.source) == "container" and not active_container.is_empty():
		var zi: int = int(_dragging.get("orig_zone", -1))
		var zones: Array = active_container.get("zones", [])
		if zi >= 0 and zi < zones.size():
			var z: Dictionary = zones[zi]
			# Container items NEVER stack — always return as an individual loose physical object (identical to backpack!)
			z.items.append({
				"id": String(it.id),
				"count": 1,
				"pos": Vector2(_dragging.get("orig_pos", Vector2.ZERO)),
				"focus_scale": float(it.get("focus_scale", 1.0)),
				"vel": Vector2.ZERO,
				"rot": float(it.get("rot", 0.0)),
				"vrot": 0.0,
				"lift": 0.0,
				"sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0,
				"z_order": int(active_container.get("next_z", 1)),
			})
			active_container.next_z = int(active_container.get("next_z", 1)) + 1
	_dragging = {}


func _process(delta: float) -> void:
	var cassette_drag := String(_dragging.item.id) if not _dragging.is_empty() else ""
	cassette_deck.tick_inventory(delta, is_open, count_item_total(CassetteDeck.PLAYER) > 0,
		cassette_drag, _mouse_pos, get_viewport_rect().size, not active_container.is_empty())
	var vinyl_drag := String(_dragging.item.id) if not _dragging.is_empty() and TurntableDeck.is_vinyl(String(_dragging.item.id)) else ""
	turntable_deck.tick_inventory(delta, is_open, count_item_total(TurntableDeck.PLAYER) > 0,
		vinyl_drag, _mouse_pos, get_viewport_rect().size, not active_container.is_empty())
	turntable_deck.mix_with_tape(delta, cassette_deck.playing and cassette_deck.score.presence > .1)

	var dt := minf(delta, 0.05)
	_anim_clock += dt
	var drag_wear_slot := EquipmentSystem.slot_for_item(String(_dragging.item.id)) if not _dragging.is_empty() else ""
	equip_panel.tick(dt, is_open, _mouse_pos, drag_wear_slot)
	if _hotbar != null:
		_hotbar.has_bag = has_backpack_equipped()
		_hotbar.bag_id = current_bag_id()
		_hotbar.set_bag_count(used_capacity() + held_pouch_vol(), current_bag_cap())
		_hotbar.set_drag_hover_slot(_find_belt_slot_at(_mouse_pos) if (is_open and not _dragging.is_empty()) else -1)
	UiStackDraw.tick_dust(_dust_puffs, dt)
	if equip_panel.is_dragging_worn():
		equip_panel.update_drag(_mouse_pos)

	# 3-beat procedural twin-zipper + curved flap open/close animation with synchronized SFX!
	# When closing, dismiss UI once zipper reaches halfway (`_zip_t <= 0.50`) while SFX plays to completion!
	var has_bag := has_backpack_equipped()
	var hold_for_close := (not is_open) and has_bag and _zip_t > 0.50
	var goal := 1.0 if (is_open or hold_for_close) else 0.0
	var k := 260.0 if is_open else 220.0
	var d := 21.0 if is_open else 22.0
	_open_vel = UiSpring.step_velocity(_open_t, _open_vel, goal, k, d, dt)
	_open_t += _open_vel * dt

	if is_open:
		_zip_close_played = false
		if not has_bag:
			_zip_t = 1.0
			_lid_open_t = 1.0
		elif _open_t > 0.65:
			if not _zip_open_played:
				_zip_open_played = true
				_play_zip_sfx(SFX_ZIP_OPEN, -9.5)
			_zip_t = move_toward(_zip_t, 1.0, dt * 2.55)
			# Coupled pull-and-peel: the lid flips downward simultaneously as the twin zippers travel!
			_lid_open_t = _zip_t
	else:
		_zip_open_played = false
		if not has_bag:
			_zip_t = 0.0
			_lid_open_t = 0.0
		else:
			if _zip_t > 0.05 and not _zip_close_played:
				_zip_close_played = true
				_play_zip_sfx(SFX_ZIP_CLOSE, -10.0)
			_zip_t = move_toward(_zip_t, 0.0, dt * 2.95)
			# Reverse coupled pull: zippers lift the lid straight back up as they close!
			_lid_open_t = _zip_t

	if not is_open and not hold_for_close and _open_t <= 0.01 and absf(_open_vel) < 0.05:
		_open_t = 0.0
		_open_vel = 0.0
		visible = false
		return

	# Dynamic capacity bar visibility (pops in crisply when dragging in/out!)
	var show_cap := (not _dragging.is_empty()) or (used_capacity() >= MAX_CAPACITY)
	_cap_alpha = lerpf(_cap_alpha, 1.0 if show_cap else 0.38, minf(1.0, dt * 10.0))

	# Bongo-Cat portrait spring physics!
	_char_vbounce = UiSpring.step_velocity(_char_bounce, _char_vbounce, 0.0, 210.0, 14.0, dt)
	_char_bounce += _char_vbounce * dt
	_char_toss_kick = maxf(0.0, _char_toss_kick - dt * 3.8)
	for i in range(_toss_fx.size() - 1, -1, -1):
		var tf: Dictionary = _toss_fx[i]
		tf.life = float(tf.life) - dt
		if float(tf.life) <= 0.0:
			_toss_fx.remove_at(i)
		else:
			tf.pos = Vector2(tf.pos) + Vector2(tf.vel) * dt
			tf.vel = Vector2(tf.vel) + Vector2(0.0, 520.0) * dt
			tf.rot = float(tf.rot) + float(tf.vrot) * dt

	# Smooth mouse-follow 3D tilt for the 18-layer sprite-stacked open backpack!
	var bag_c := _bag_rect.get_center()
	var raw_tilt := Vector2.ZERO
	if _bag_rect.size.x > 10.0:
		raw_tilt = ((_mouse_pos - bag_c) / Vector2(360.0, 280.0)).clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
	_bag_tilt = _bag_tilt.lerp(raw_tilt, minf(1.0, dt * 10.0))

	# Independent mouse-follow 3D tilt, smooth 4-way viewport scroll & zone search for the right-side 3x HD container!
	if not active_container.is_empty():
		var cont_c := _container_rect.get_center()
		var raw_ctilt := Vector2.ZERO
		if _container_rect.size.x > 10.0:
			raw_ctilt = ((_mouse_pos - cont_c) / Vector2(340.0, 280.0)).clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
		_container_tilt = _container_tilt.lerp(raw_ctilt, minf(1.0, dt * 10.0))
		_container_shake = maxf(0.0, _container_shake - dt * 16.0)
		_cont_scroll_goal = _cont_scroll_goal.clamp(Vector2.ZERO, _cont_max_scroll)
		_cont_scroll = _cont_scroll.lerp(_cont_scroll_goal, minf(1.0, dt * 11.5))
		for nav_k in _nav_btn_state:
			var st: Dictionary = _nav_btn_state[nav_k]
			var hov_goal := 1.0 if (_cont_nav_rects.has(nav_k) and (_cont_nav_rects[nav_k] as Rect2).has_point(_mouse_pos)) else 0.0
			st.hover = lerpf(float(st.hover), hov_goal, minf(1.0, dt * 16.0))
			st.vpress = UiSpring.step_velocity(float(st.press), float(st.vpress), 0.0, 340.0, 14.5, dt)
			st.press = clampf(float(st.press) + float(st.vpress) * dt, -0.35, 1.25)
		if is_open:
			_tick_container_search_and_physics(dt)
	else:
		_container_tilt = _container_tilt.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
		_container_shake = 0.0
		_cont_scroll = Vector2.ZERO
		_cont_scroll_goal = Vector2.ZERO
		_cont_max_scroll = Vector2.ZERO
	_tick_loot_reveals(dt)

	# Silky Side-View Magnified Revolver + Left Swing-Out Cylinder springs!
	_rev_hold_t = maxf(0.0, _rev_hold_t - dt)
	_insert_bullet_t = maxf(0.0, _insert_bullet_t - dt * 5.2)
	var dragging_ammo := (not _dragging.is_empty()) and (String(_dragging.item.id) == "ammo")
	var show_rev := is_open and player_has_revolver and (dragging_ammo or _rev_hold_t > 0.0)
	var rev_goal := 1.0 if show_rev else 0.0
	_rev_inspect_vel = UiSpring.step_velocity(_rev_inspect_t, _rev_inspect_vel, rev_goal, 195.0, 18.0, dt)
	_rev_inspect_t = clampf(_rev_inspect_t + _rev_inspect_vel * dt, 0.0, 1.25)

	var cyl_goal := 1.0 if (show_rev and _rev_inspect_t > 0.28) else 0.0
	_cyl_swing_vel = UiSpring.step_velocity(_cyl_swing_t, _cyl_swing_vel, cyl_goal, 210.0, 16.5, dt)
	_cyl_swing_t = clampf(_cyl_swing_t + _cyl_swing_vel * dt, 0.0, 1.28)

	_cyl_rot_vel = UiSpring.step_velocity(_cyl_rot_cur, _cyl_rot_vel, _cyl_rot_goal, 260.0, 17.5, dt)
	_cyl_rot_cur += _cyl_rot_vel * dt

	_rev_vkick = UiSpring.step_velocity(_rev_kick, _rev_vkick, 0.0, 260.0, 15.0, dt)
	_rev_kick += _rev_vkick * dt

	# Unified Side-View Magnified Flashlight + Unscrewing Tail-Cap springs (identical feel to Revolver!)
	_fl_hold_t = maxf(0.0, _fl_hold_t - dt)
	_insert_bat_t = maxf(0.0, _insert_bat_t - dt * 4.8)
	var dragging_bat := (not _dragging.is_empty()) and (String(_dragging.item.id) == "battery")
	var show_fl := is_open and player_has_flashlight and (dragging_bat or _fl_hold_t > 0.0)
	var fl_goal := 1.0 if show_fl else 0.0
	_fl_inspect_vel = UiSpring.step_velocity(_fl_inspect_t, _fl_inspect_vel, fl_goal, 195.0, 18.0, dt)
	_fl_inspect_t = clampf(_fl_inspect_t + _fl_inspect_vel * dt, 0.0, 1.25)

	var cap_goal := 1.0 if (show_fl and _fl_inspect_t > 0.28 and _insert_bat_t <= 0.15) else 0.0
	_fl_cap_vel = UiSpring.step_velocity(_fl_cap_t, _fl_cap_vel, cap_goal, 210.0, 16.5, dt)
	_fl_cap_t = clampf(_fl_cap_t + _fl_cap_vel * dt, 0.0, 1.28)

	_fl_vkick = UiSpring.step_velocity(_fl_kick, _fl_vkick, 0.0, 260.0, 15.0, dt)
	_fl_kick += _fl_vkick * dt

	# Tick backpack confetti / brass sparks!
	for i in range(_bag_sparks.size() - 1, -1, -1):
		var sk := _bag_sparks[i]
		sk.life = float(sk.life) - dt
		if float(sk.life) <= 0.0:
			_bag_sparks.remove_at(i)
		else:
			sk.pos = Vector2(sk.pos) + Vector2(sk.vel) * dt
			sk.vel = Vector2(sk.vel) * exp(-dt * 6.0)
			sk.col.a = clampf(float(sk.life) / float(sk.max_life), 0.0, 1.0)

	if is_open:
		if _order_hand.drag.is_empty():
			_update_order_follow(0.0)
		if _order_hand.drag.is_empty():
			_tick_drag_and_scoop(dt)
		else:
			_mouse_pos = get_local_mouse_position()
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				_release_order_hand(_mouse_pos)
			else:
				_order_hand.tick(dt, _mouse_pos, get_viewport_rect().size)
		var motion_drag := _dragging if _order_hand.drag.is_empty() else _order_hand.drag
		_motion.tick(dt, pouch_items, _pouch_rect, motion_drag, _mouse_pos, _anim_clock)
		_char_vbounce += _motion.bounce
		var dragging_out := (not _dragging.is_empty()) and (not _bag_rect.grow(16.0).has_point(_mouse_pos)) and (_find_belt_slot_at(_mouse_pos) < 0) and (active_container.is_empty() or not _container_rect.grow(10.0).has_point(_mouse_pos))
		var dragged := "" if _dragging.is_empty() else String(_dragging.item.id)
		rummage.update(get_player_tex(), has_backpack_equipped(), _motion.hand, dragged, float(dragging_out), _char_toss_kick, _char_bounce, dt)

	_tick_item_focus(dt)
	if visible:
		_redraw_all()


func _sync_order_item_textures() -> void:
	for it in pouch_items:
		var sp := ItemCatalog.spec(String(it.get("id", "")))
		if not sp.has("order_needs"):
			continue
		var ok := not OrderSheet.select_goods(sp.order_needs, pouch_items).is_empty()
		var want_tex: Texture2D = sp.hd_done_tex if (ok and sp.has("hd_done_tex")) else sp.hd_tex
		if it.get("hd_tex") != want_tex:
			it["hd_tex"] = want_tex
			it.sx = 1.18
			it.sy = 0.84


func _tick_item_focus(dt: float) -> void:
	_sync_order_item_textures()
	_focused_pouch_index = -1
	_focused_container_hit = {}
	if is_open and not input_blocked and _order_hand.drag.is_empty() and _ctx_menu.is_empty() and _dragging.is_empty() and not _scoop_hold_active and _scoop_items.is_empty():
		_focused_pouch_index = _find_pouch_item_at(_mouse_pos)
		if _focused_pouch_index < 0 and not active_container.is_empty():
			_focused_container_hit = _find_container_item_at(_mouse_pos)
	var blend := 1.0 - exp(-FOCUS_ITEM_SPEED * dt)
	_tick_focus_items(pouch_items, _focused_pouch_index, blend)
	var zones: Array = active_container.get("zones", [])
	for index in zones.size():
		var zone: Dictionary = zones[index]
		if String(zone.state) == "revealed":
			_tick_focus_items(zone.items, _focused_container_item(index), blend)
	if not _dragging.is_empty():
		_tick_focus_scale(_dragging.item, FOCUS_ITEM_SCALE, blend)

	# Drive Vintage Pawnshop Price Tag hover card for whichever item is under the smaller hand cursor!
	# Magnetic hover-collect for currency items (e.g. gold_nugget_1 / 3 / 5): flies straight to GoldHudUI!
	var hov_id := ""
	var hov_name := ""
	var hov_anchor := _mouse_pos
	var hov_dur := -1
	if _focused_pouch_index >= 0 and _focused_pouch_index < pouch_items.size():
		var pit: Dictionary = pouch_items[_focused_pouch_index]
		hov_id = String(pit.id)
		var p_sp := ItemCatalog.spec(hov_id)
		var p_cur := int(p_sp.get("currency_value", 0))
		if p_cur > 0:
			var p_pos := _pouch_rect.get_center() + Vector2(pit.pos)
			currency_collected.emit(p_pos, p_cur, ItemCatalog.hd_tex(hov_id), ItemCatalog.hd_slices(hov_id))
			pouch_items.remove_at(_focused_pouch_index)
			_focused_pouch_index = -1
			hov_id = ""
		else:
			hov_name = String(pit.get("name", hov_id))
			hov_anchor = _pouch_rect.get_center() + Vector2(pit.pos)
			hov_dur = int(pit.get("durability", -1))
	elif not _focused_container_hit.is_empty():
		var cz_idx := int(_focused_container_hit.get("zone_idx", -1))
		var ci_idx := int(_focused_container_hit.get("item_idx", -1))
		if cz_idx >= 0 and cz_idx < zones.size():
			var z_items: Array = zones[cz_idx].items
			if ci_idx >= 0 and ci_idx < z_items.size():
				var cit: Dictionary = z_items[ci_idx]
				hov_id = String(cit.id)
				var c_sp := ItemCatalog.spec(hov_id)
				var c_cur := int(c_sp.get("currency_value", 0))
				if c_cur > 0:
					currency_collected.emit(_mouse_pos, c_cur, ItemCatalog.hd_tex(hov_id), ItemCatalog.hd_slices(hov_id))
					z_items.remove_at(ci_idx)
					_focused_container_hit = {}
					hov_id = ""
				else:
					hov_name = String(cit.get("name", hov_id))
					hov_anchor = _mouse_pos
					hov_dur = int(cit.get("durability", -1))
	else:
		# Rule 23: Also show ItemPriceTagUI when hovering equipment slots OR bottom hotbar slots!
		var eq_hov := equip_panel.hovered_item_info(_mouse_pos)
		if not eq_hov.is_empty():
			hov_id = String(eq_hov.id)
			hov_name = String(eq_hov.name)
			hov_anchor = Vector2(eq_hov.pos)
		elif is_open and _hotbar != null:
			var bi := _find_belt_slot_at(_mouse_pos)
			if bi >= 0 and bi < _hotbar.slots.size():
				var bs: Dictionary = _hotbar.slots[bi]
				if not String(bs.get("id", "")).is_empty():
					hov_id = String(bs.id)
					hov_name = String(bs.get("name", hov_id))
					hov_anchor = _belt_rects[bi].get_center() if bi < _belt_rects.size() else _mouse_pos
					hov_dur = int(bs.get("durability", -1))
	if not hov_id.is_empty() and bool(ItemCatalog.spec(hov_id).get("no_detail_tag", false)):
		hov_id = ""
	price_tag.tick(dt, hov_id, hov_name, hov_anchor, get_viewport_rect().size, hov_dur)


func _tick_focus_items(items: Array, focused: int, blend: float) -> void:
	var hl_tag := String(highlight_tag_cb.call()) if highlight_tag_cb.is_valid() else ""
	var order_needs: Dictionary = {}
	if focused >= 0 and focused < items.size():
		var f_id := String(items[focused].get("id", ""))
		var f_sp := ItemCatalog.spec(f_id)
		if f_sp.has("order_needs"):
			order_needs = f_sp.order_needs
	for index in items.size():
		var target := FOCUS_ITEM_SCALE if index == focused else 1.0
		if target <= 1.0 and not order_needs.is_empty():
			var o_iid := String(items[index].get("id", ""))
			if order_needs.has(o_iid):
				target = 1.34 + sin(_anim_clock * 7.0) * 0.06
		if target <= 1.0 and not hl_tag.is_empty():
			var iid := String(items[index].get("id", ""))
			var tgs: Array = ItemCatalog.spec(iid).get("tags", [])
			for tg in tgs:
				if String(tg) == hl_tag:
					target = 1.34 + sin(_anim_clock * 7.0) * 0.06
					break
		_tick_focus_scale(items[index], target, blend)


func _tick_focus_scale(item: Dictionary, target: float, blend: float) -> void:
	item.focus_scale = lerpf(float(item.get("focus_scale", 1.0)), target, blend)


func _focused_container_item(zone_index: int) -> int:
	if int(_focused_container_hit.get("zone_idx", -1)) == zone_index:
		return int(_focused_container_hit.item_idx)
	return -1


func _focus_draw_index(draw_index: int, focused: int, count: int) -> int:
	if focused >= 0 and focused < count and draw_index >= focused:
		return focused if draw_index == count - 1 else draw_index + 1
	return draw_index


func _tick_drag_and_scoop(dt: float) -> void:
	# 1. 0.5s Blank-Space Long-Press -> Vertical Scoop Palm + Identical-Item Swipe Scoop!
	if _scoop_hold_active:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if _scoop_mode or not _scoop_items.is_empty():
				_try_release_scoop()
			else:
				_scoop_hold_active = false
				_scoop_hold_t = 0.0
		else:
			var prev_t := _scoop_hold_t
			_scoop_hold_t = minf(0.50, _scoop_hold_t + dt)
			if _scoop_hold_t >= 0.50:
				if not _scoop_mode:
					_scoop_mode = true
					_drag_pos = _mouse_pos
					_drag_vel = Vector2.ZERO
					_drag_lift = 0.65
					_drag_vsx -= 4.0
					_drag_vsy += 4.5
					if prev_t < 0.50:
						box_tapped.emit(false)
				_try_scoop_under_mouse()

	# 2. Tactile 2nd-order Drag Physics: weighted inertia, 3D perspective tilt, pendulum swing & Q-elastic bounce!
	var has_held := (not _dragging.is_empty()) or (not _scoop_items.is_empty())
	if has_held:
		var prev_p := _drag_pos
		_drag_pos = _drag_pos.lerp(_mouse_pos, minf(1.0, dt * 26.0))
		var inst_v := (_drag_pos - prev_p) / maxf(0.004, dt)
		_drag_vel = _drag_vel.lerp(inst_v, minf(1.0, dt * 16.0))
		# 3D perspective shift: top slices trail slightly behind movement direction!
		var target_tilt := Vector2(clampf(-_drag_vel.x * 0.0032, -2.4, 2.4), clampf(-_drag_vel.y * 0.0022, -1.6, 1.6))
		_drag_tilt = _drag_tilt.lerp(target_tilt, minf(1.0, dt * 14.0))
		# Pendulum rotational inertia: flicking right swings item smoothly and settles with spring damping!
		var target_swing := clampf(_drag_vel.x * 0.00052, -0.44, 0.44)
		var sf := (target_swing - _drag_swing) * 185.0 - _drag_vswing * 12.5
		_drag_vswing += sf * dt
		_drag_swing = clampf(_drag_swing + _drag_vswing * dt, -0.62, 0.62)
		_drag_lift = lerpf(_drag_lift, 1.0, minf(1.0, dt * 16.0))
		var fx := (1.0 - _drag_sx) * 280.0 - _drag_vsx * 14.0
		var fy := (1.0 - _drag_sy) * 280.0 - _drag_vsy * 14.0
		_drag_vsx += fx * dt
		_drag_vsy += fy * dt
		_drag_sx = clampf(_drag_sx + _drag_vsx * dt, 0.76, 1.30)
		_drag_sy = clampf(_drag_sy + _drag_vsy * dt, 0.76, 1.30)

		# Lightweight rarity drag-trail pixel sparks (reuses capped _bag_sparks pool, zero overhead!)
		var trail_id := ""
		if not _dragging.is_empty():
			trail_id = String(_dragging.item.id)
		elif not _scoop_items.is_empty():
			trail_id = String(_scoop_items[0].item.id)
		var trail_rar := String(ITEM_SPECS.get(trail_id, {}).get("rarity", ""))
		if trail_rar != "" and WorldData.RARITY_DEFS.has(trail_rar) and _drag_vel.length() > 28.0:
			var rcol: Color = WorldData.RARITY_DEFS[trail_rar].col
			_drag_trail_acc += dt * 54.0
			while _drag_trail_acc >= 1.0:
				_drag_trail_acc -= 1.0
				if _bag_sparks.size() < 76:
					var back_v := (-_drag_vel.normalized() * randf_range(24.0, 62.0)) + Vector2(randf_range(-32.0, 32.0), randf_range(-32.0, 32.0))
					var pcol := rcol.lightened(0.18) if (randf() < 0.65) else rcol.lightened(0.55)
					_bag_sparks.append({
						"pos": _drag_pos + Vector2(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0)),
						"vel": back_v,
						"size": randf_range(3.2, 5.8),
						"col": pcol,
						"life": randf_range(0.30, 0.48),
						"max_life": 0.48,
					})
		else:
			_drag_trail_acc = 0.0

		# Position all scooped items snugly on the LEFT side of the vertical cupped palm!
		for si in _scoop_items.size():
			var entry := _scoop_items[si]
			var fan_off := Vector2(-14.0 - float(si) * 9.5, float(si) * 2.5 - 3.0)
			var target_p := _drag_pos + fan_off - _drag_vel.limit_length(220.0) * (0.008 * float(si + 1))
			entry.trail_pos = Vector2(entry.trail_pos).lerp(target_p, minf(1.0, dt * maxf(10.0, 24.0 - float(si) * 2.2)))
	else:
		_drag_pos = _mouse_pos
		_drag_vel = _drag_vel.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
		_drag_tilt = _drag_tilt.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
		_drag_swing = lerpf(_drag_swing, 0.0, minf(1.0, dt * 14.0))
		_drag_vswing = 0.0
		_drag_lift = lerpf(_drag_lift, 0.0, minf(1.0, dt * 14.0))
		_drag_sx = 1.0
		_drag_sy = 1.0
		_drag_vsx = 0.0
		_drag_vsy = 0.0


func _gui_input(event: InputEvent) -> void:
	if is_open and not input_blocked and active_container.get("settled", false) and event is InputEventMouseButton:
		# After settlement, allow dragging inside the player's own backpack and pulling merchant rewards out,
		# while preventing dropping anything back into the settled merchant container.
		_mouse_pos = event.position
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not _dragging.is_empty():
			if _bag_rect.grow(10.0).has_point(_mouse_pos):
				_try_release()
			elif _container_rect.grow(10.0).has_point(_mouse_pos):
				if String(_dragging.get("source", "")) == "container":
					_try_release()
				elif settled_drop_rejected.get_connections().size() > 0:
					var rej_it: Dictionary = _dragging.item
					_dragging = {}
					settled_drop_rejected.emit(rej_it, _mouse_pos)
				else:
					_cancel_drag()
			else:
				_cancel_drag()
			_redraw_all()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_drag()
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _dragging.is_empty():
			var hit := _find_container_item_at(_mouse_pos)
			if not hit.is_empty():
				var it: Dictionary = active_container.zones[hit.zone_idx].items[hit.item_idx]
				if not ItemCatalog.spec(it.id).has("currency_value"):
					_try_grab()
					_drag_pos = _mouse_pos
					_drag_vel = Vector2.ZERO
			elif _bag_rect.grow(10.0).has_point(_mouse_pos):
				_try_grab()
				_drag_pos = _mouse_pos
				_drag_vel = Vector2.ZERO
			elif not _container_rect.grow(24).has_point(_mouse_pos) and not _bag_rect.grow(18).has_point(_mouse_pos):
				close_bag()
		accept_event()
		return
	if is_open and event is InputEventMouseButton and event.pressed and _order_hand.drag.is_empty() and _dragging.is_empty():
		if _order_menu_click(event):
			accept_event()
			return
	if is_open and not _order_hand.drag.is_empty():
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
				_release_order_hand(event.position)
			elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
				_cancel_drag()
		accept_event()
		return
	if not is_open or input_blocked:
		return

	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		queue_redraw()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE and not _ctx_menu.is_empty():
			_ctx_menu.clear()
			accept_event()
			_redraw_all()
			return
		if event.physical_keycode == KEY_I or event.physical_keycode == KEY_B or event.physical_keycode == KEY_ESCAPE:
			_ctx_menu.clear()
			close_bag()
			accept_event()
			return

	if event is InputEventMouseButton:
		_mouse_pos = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _scoop_hold_active or not _scoop_items.is_empty():
				_cancel_scoop()
				accept_event()
				return
			if not _dragging.is_empty():
				_cancel_drag()
				accept_event()
				return
			# Right-click item in pouch, revealed container zone, or hotbar -> pop up interactive context menu!
			var hit_i := _find_pouch_item_at(_mouse_pos)
			if hit_i >= 0:
				_open_item_context_menu(pouch_items[hit_i], _mouse_pos)
				accept_event()
				_redraw_all()
				return
			var hit_c := _find_container_item_at(_mouse_pos)
			if not hit_c.is_empty():
				var z_items: Array = active_container.zones[int(hit_c.zone_idx)].items
				_open_item_context_menu(z_items[int(hit_c.item_idx)], _mouse_pos)
				accept_event()
				_redraw_all()
				return
			var bi := _find_belt_slot_at(_mouse_pos)
			if bi >= 0 and _hotbar != null and String(_hotbar.slots[bi].id) != "":
				_open_item_context_menu(_hotbar.slots[bi], _mouse_pos)
				accept_event()
				_redraw_all()
				return
			if not _ctx_menu.is_empty():
				_ctx_menu.clear()
				accept_event()
				_redraw_all()
				return

		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if not active_container.is_empty() and _cont_max_scroll.y > 2.0 and _container_rect.grow(36.0).has_point(_mouse_pos):
				_cont_scroll_goal.y = maxf(0.0, _cont_scroll_goal.y - 120.0)
				accept_event()
				_redraw_all()
				return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if not active_container.is_empty() and _cont_max_scroll.y > 2.0 and _container_rect.grow(36.0).has_point(_mouse_pos):
				_cont_scroll_goal.y = minf(_cont_max_scroll.y, _cont_scroll_goal.y + 120.0)
				accept_event()
				_redraw_all()
				return

		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if not _ctx_menu.is_empty():
					if _try_click_context_menu(_mouse_pos):
						accept_event()
						_redraw_all()
						return
					_ctx_menu.clear()
					_redraw_all()
				var deck_button := cassette_deck.button_at(_mouse_pos)
				if not deck_button.is_empty():
					if deck_button == "play":
						cassette_deck.toggle_play()
					elif _return_loaded_cassette():
						cassette_deck.eject()
					accept_event()
					_redraw_all()
					return
				var tt_btn := turntable_deck.handle_click(_mouse_pos)
				if not tt_btn.is_empty():
					if tt_btn == "eject":
						var vid := turntable_deck.loaded_id
						if vid.is_empty() or add_pouch_item(vid, TurntableDeck.name_for(vid), ItemCatalog.world_tex(vid), ItemCatalog.world_slices(vid)):
							turntable_deck.eject()
					accept_event()
					_redraw_all()
					return
				if equip_panel.is_open:
					if equip_panel.hit_close(_mouse_pos):
						equip_panel.close()
						accept_event()
						_redraw_all()
						return
					if equip_panel.begin_drag_from_slot(_mouse_pos):
						accept_event()
						_redraw_all()
						return
					if equip_panel.panel_contains(_mouse_pos):
						accept_event()
						_redraw_all()
						return
				if _left_rect.has_point(_mouse_pos) and _dragging.is_empty():
					equip_panel.toggle()
					accept_event()
					_redraw_all()
					return
				if _try_click_cont_nav(_mouse_pos):
					accept_event()
					_redraw_all()
					return
				var on_hotbar := (_find_belt_slot_at(_mouse_pos) >= 0)
				var on_cont := (not active_container.is_empty()) and _container_rect.grow(24.0).has_point(_mouse_pos)
				if not on_hotbar and not on_cont and not _bag_rect.grow(18.0).has_point(_mouse_pos) and not _left_rect.grow(14.0).has_point(_mouse_pos):
					close_bag()
					accept_event()
					return
				if _try_click_container_door(_mouse_pos):
					accept_event()
					_redraw_all()
					return
				_try_grab()
				if _dragging.is_empty():
					# Pressed on blank space inside backpack/container UI -> begin 0.5s vertical palm scoop charge!
					_scoop_hold_active = true
					_scoop_hold_t = 0.0
					_scoop_mode = false
					_scoop_filter_id = ""
					_scoop_items.clear()
				else:
					_drag_pos = _mouse_pos
					_drag_vel = Vector2.ZERO
					_drag_swing = 0.0
					_drag_vswing = randf_range(-2.2, 2.2)
					_drag_lift = 0.25
					_drag_sx = 1.18
					_drag_sy = 0.84
					_drag_vsx = -3.2
					_drag_vsy = 3.2
			else:
				if equip_panel.is_dragging_worn():
					var safe_rects: Array[Rect2] = [_left_rect, _bag_rect]
					if _hotbar != null:
						for bi in _hotbar.max_slots:
							safe_rects.append(_hotbar.get_slot_rect(bi))
					if not active_container.is_empty():
						safe_rects.append(_container_rect)
					if equip_panel.finish_drag(_mouse_pos, _pouch_rect, safe_rects, self):
						UiStackDraw.spawn_dust(_dust_puffs, _mouse_pos, 10)
				elif _scoop_hold_active or not _scoop_items.is_empty():
					_try_release_scoop()
					UiStackDraw.spawn_dust(_dust_puffs, _mouse_pos, 9)
				elif not _dragging.is_empty():
					var drop_pos := _mouse_pos
					_try_release()
					UiStackDraw.spawn_dust(_dust_puffs, drop_pos, 9)
			accept_event()
			queue_redraw()


func _find_pouch_item_at(screen_pos: Vector2) -> int:
	var pouch_c := _pouch_rect.get_center()
	# Search top-to-bottom (reverse draw order!) so top stacked items grab first!
	for i in range(pouch_items.size() - 1, -1, -1):
		var it := pouch_items[i]
		var ipos: Vector2 = pouch_c + Vector2(it.pos)
		if ipos.distance_to(screen_pos) <= float(it.radius) * 1.15:
			return i
	return -1


func _find_belt_slot_at(pos: Vector2) -> int:
	if _hotbar == null:
		return -1
	for i in _hotbar.max_slots:
		if _hotbar.get_slot_rect(i).grow(4.0).has_point(pos):
			return i
	return -1


func _try_grab() -> void:
	# 1. Grab from free-form pouch pile
	var pi := _find_pouch_item_at(_mouse_pos)
	if pi >= 0:
		var it := pouch_items[pi]
		pouch_items.remove_at(pi)
		it.vsx = 4.2
		it.vsy = -4.2
		_char_vbounce += 4.0
		_dragging = {"source": "pouch", "orig_slot": -1, "orig_count": 1, "item": it, "prev_mouse": _mouse_pos, "start_mouse": _mouse_pos}
		return

	# 2. Grab from Quick Belt slot
	var bi := _find_belt_slot_at(_mouse_pos)
	if bi >= 0 and _hotbar != null and String(_hotbar.slots[bi].id) != "":
		var sl: Dictionary = _hotbar.slots[bi]
		var iid := String(sl.id)
		var spec: Dictionary = ITEM_SPECS.get(iid, {"vol": 1, "radius": 24.0, "hd_slices": int(sl.slices)})
		inventory.next_uid += 1
		var orig_cnt: int = int(sl.count)
		# Pull 1 physical unit out of the belt slot
		sl.count = orig_cnt - 1
		if int(sl.count) <= 0:
			_hotbar.slots[bi] = {"id": "", "name": "", "tex": null, "slices": 1, "count": 0}
		_hotbar.queue_redraw()
		hotbar_modified.emit()
		var it := {
			"uid": inventory.next_uid, "id": iid, "name": String(sl.name),
			"tex": sl.tex, "slices": int(sl.slices),
			"hd_tex": _hd_tex_for(iid, sl.tex), "hd_slices": int(spec.hd_slices),
			"pos": _mouse_pos - _pouch_rect.get_center(), "vel": Vector2.ZERO,
			"rot": 0.0, "vrot": 0.0, "radius": float(spec.radius),
			"sx": 1.15, "sy": 0.88, "vsx": 3.0, "vsy": -3.0, "lift_z": 12.0,
			"clicks_left": 3 if iid == "ammo_box" else 0,
		}
		if sl.has("durability"):
			it["durability"] = int(sl.get("durability", 0))
		_char_vbounce += 4.0
		_dragging = {"source": "belt", "orig_slot": bi, "orig_count": orig_cnt, "item": it, "prev_mouse": _mouse_pos, "start_mouse": _mouse_pos}
		return

	# 3. Grab from revealed right-side Searchable Container zone!
	if not active_container.is_empty():
		var hit := _find_container_item_at(_mouse_pos)
		if not hit.is_empty():
			var zi: int = int(hit.zone_idx)
			var ii: int = int(hit.item_idx)
			var zones: Array = active_container.get("zones", [])
			var z: Dictionary = zones[zi]
			var cit: Dictionary = z.items[ii]
			var iid := String(cit.id)
			var orig_pos: Vector2 = Vector2(cit.pos)
			var cur_cnt := int(cit.get("count", 1))
			if cur_cnt > 1:
				cit.count = cur_cnt - 1
				cit.sx = 1.24
				cit.sy = 0.80
			else:
				z.items.remove_at(ii)
			var spec: Dictionary = ITEM_SPECS.get(iid, {"vol": 1, "radius": 24.0, "hd_slices": 10, "name": iid})
			var wtex := _world_tex_for(iid)
			var wslices := _world_slices_for(iid)
			inventory.next_uid += 1
			var it := {
				"uid": inventory.next_uid, "id": iid, "name": String(spec.get("name", iid)),
				"tex": wtex, "slices": wslices,
				"hd_tex": _hd_tex_for(iid, wtex), "hd_slices": int(spec.hd_slices),
				"pos": _mouse_pos - _pouch_rect.get_center(), "vel": Vector2.ZERO,
				"rot": float(cit.get("rot", 0.0)), "vrot": 0.0, "radius": float(spec.radius),
				"sx": 1.15, "sy": 0.88, "vsx": 3.0, "vsy": -3.0, "lift_z": 12.0,
				"clicks_left": 3 if iid == "ammo_box" else 0,
				"is_fake": bool(cit.get("is_fake", false)),
				"focus_scale": float(cit.get("focus_scale", 1.0)),
			}
			_char_vbounce += 4.0
			_dragging = {
				"source": "container", "orig_slot": -1, "orig_zone": zi, "orig_pos": orig_pos,
				"orig_count": 1, "item": it, "prev_mouse": _mouse_pos, "start_mouse": _mouse_pos,
			}


func _try_scoop_under_mouse() -> void:
	# 1. Swipe over backpack pouch items
	var pi := _find_pouch_item_at(_mouse_pos)
	if pi >= 0:
		var it := pouch_items[pi]
		var iid := String(it.id)
		if _scoop_filter_id.is_empty():
			_scoop_filter_id = iid
		if iid == _scoop_filter_id:
			pouch_items.remove_at(pi)
			_scoop_items.append({
				"source": "pouch", "orig_slot": -1, "orig_zone": -1,
				"orig_pos": Vector2(it.pos), "item": it, "trail_pos": _mouse_pos,
			})
			_on_scoop_item_added()
			return
		else:
			# Non-matching item: gentle tactile shove without picking up!
			var dir := (Vector2(it.pos) - (_mouse_pos - _pouch_rect.get_center())).normalized()
			if dir.length_squared() < 0.01:
				dir = Vector2.RIGHT
			it.vel = Vector2(it.vel) + dir * 22.0
			return

	# 2. Swipe over revealed right-side container items
	if not active_container.is_empty():
		var hit := _find_container_item_at(_mouse_pos)
		if not hit.is_empty():
			var zi: int = int(hit.zone_idx)
			var ii: int = int(hit.item_idx)
			var zones: Array = active_container.get("zones", [])
			var z: Dictionary = zones[zi]
			var cit: Dictionary = z.items[ii]
			var iid := String(cit.id)
			if _scoop_filter_id.is_empty():
				_scoop_filter_id = iid
			if iid == _scoop_filter_id:
				var orig_pos := Vector2(cit.pos)
				var cur_cnt := int(cit.get("count", 1))
				if cur_cnt > 1:
					cit.count = cur_cnt - 1
				else:
					z.items.remove_at(ii)
				var spec: Dictionary = ITEM_SPECS.get(iid, {"vol": 1, "radius": 24.0, "hd_slices": 10, "name": iid})
				var wtex := _world_tex_for(iid)
				var wslices := _world_slices_for(iid)
				inventory.next_uid += 1
				var it := {
					"uid": inventory.next_uid, "id": iid, "name": String(spec.get("name", iid)),
					"tex": wtex, "slices": wslices,
					"hd_tex": _hd_tex_for(iid, wtex), "hd_slices": int(spec.hd_slices),
					"pos": _mouse_pos - _pouch_rect.get_center(), "vel": Vector2.ZERO,
					"rot": float(cit.get("rot", 0.0)), "vrot": 0.0, "radius": float(spec.radius),
					"sx": 1.15, "sy": 0.88, "vsx": 3.0, "vsy": -3.0, "lift_z": 12.0,
					"clicks_left": 3 if iid == "ammo_box" else 0,
				}
				_scoop_items.append({
					"source": "container", "orig_slot": -1, "orig_zone": zi,
					"orig_pos": orig_pos, "item": it, "trail_pos": _mouse_pos,
				})
				_on_scoop_item_added()
				return


func _on_scoop_item_added() -> void:
	_drag_vsx += 4.6
	_drag_vsy -= 4.2
	_drag_vswing += randf_range(-3.0, 3.0)
	_char_vbounce += 3.0
	_spawn_bag_sparks(_mouse_pos, 6, Color("f6d468"), 125.0)
	box_tapped.emit(false)


func _return_scoop_entry(entry: Dictionary) -> void:
	var src := String(entry.source)
	var it: Dictionary = entry.item
	if src == "pouch":
		it.pos = Vector2(entry.orig_pos)
		it.vel = Vector2(randf_range(-24, 24), randf_range(-24, 24))
		pouch_items.append(it)
	elif src == "container" and not active_container.is_empty():
		var zi: int = int(entry.orig_zone)
		var zones: Array = active_container.get("zones", [])
		if zi >= 0 and zi < zones.size():
			zones[zi].items.append({
				"id": String(it.id), "count": 1, "pos": Vector2(entry.orig_pos),
				"vel": Vector2.ZERO, "rot": float(it.get("rot", 0.0)), "vrot": 0.0,
				"lift": 0.0, "sx": 1.15, "sy": 0.85, "vsx": 0.0, "vsy": 0.0,
				"z_order": int(active_container.get("next_z", 1)),
			})
			active_container.next_z = int(active_container.get("next_z", 1)) + 1


func _cancel_scoop() -> void:
	for entry in _scoop_items:
		_return_scoop_entry(entry)
	_scoop_items.clear()
	_scoop_hold_active = false
	_scoop_hold_t = 0.0
	_scoop_mode = false
	_scoop_filter_id = ""


func _try_release_scoop() -> void:
	var items_to_move := _scoop_items.duplicate()
	_scoop_items.clear()
	_scoop_hold_active = false
	_scoop_hold_t = 0.0
	_scoop_mode = false
	_scoop_filter_id = ""
	if items_to_move.is_empty():
		return

	var release_vel := _drag_vel.limit_length(320.0) * 0.45
	# 0. Batch-drop all scooped items directly into open Blueprint Build UI!
	if try_drop_blueprint_cb.is_valid():
		var fed_any := false
		for idx in items_to_move.size():
			var entry: Dictionary = items_to_move[idx]
			var it: Dictionary = entry.item
			if bool(try_drop_blueprint_cb.call(String(it.id), _mouse_pos)):
				fed_any = true
			elif fed_any:
				_return_scoop_entry(entry)
		if fed_any:
			_char_vbounce += 5.0
			_spawn_bag_sparks(_mouse_pos, 12, Color("f6d468"), 160.0)
			return

	var in_cont := (not active_container.is_empty()) and _container_rect.grow(10.0).has_point(_mouse_pos)
	var in_bag := _bag_rect.grow(10.0).has_point(_mouse_pos)
	var bi := _find_belt_slot_at(_mouse_pos)

	# 1. Release all scooped items into revealed Right-Side Container zone!
	if in_cont:
		var zi := _find_container_zone_at(_mouse_pos)
		var zones: Array = active_container.get("zones", [])
		if zi >= 0 and zi < zones.size() and String(zones[zi].state) == "revealed":
			var z: Dictionary = zones[zi]
			var zrect: Rect2 = _container_zone_rects[zi]
			var lim_x := maxf(10.0, zrect.size.x * 0.5 - 18.0)
			var lim_y := maxf(10.0, zrect.size.y * 0.5 - 18.0)
			var stored_cnt := 0
			var stored_id := ""
			for idx in items_to_move.size():
				var entry: Dictionary = items_to_move[idx]
				var it: Dictionary = entry.item
				var spread := Vector2(cos(float(idx) * 2.1), sin(float(idx) * 2.1)) * (6.0 * minf(3.0, float(idx)))
				var lp := (_mouse_pos - zrect.get_center() + spread).clamp(Vector2(-lim_x, -lim_y), Vector2(lim_x, lim_y))
				z.items.append({
					"id": String(it.id), "count": 1,
					"uid": int(it.get("uid", -1)),
					"_owner_player": bool(it.get("_owner_player", false)),
					"from_player": (String(entry.source) != "container"),
					"pos": lp,
					"vel": release_vel + spread * 4.0, "rot": randf_range(-0.35, 0.35),
					"vrot": randf_range(-4.0, 4.0), "lift": 0.0,
					"sx": 1.24, "sy": 0.78, "vsx": 0.0, "vsy": 0.0,
					"z_order": int(active_container.get("next_z", 1)),
				})
				active_container.next_z = int(active_container.get("next_z", 1)) + 1
				if String(entry.source) != "container":
					stored_cnt += 1
					stored_id = String(it.id)
			if stored_cnt > 0:
				container_item_stored.emit(stored_id, stored_cnt)
			_char_vbounce += 5.0
			_spawn_bag_sparks(_mouse_pos, 10, Color("76c8ee"), 150.0)
			return
		for entry in items_to_move:
			_return_scoop_entry(entry)
		return

	# 2. Release all scooped items into Hotbar slot (stackable items stack cleanly!)
	if bi >= 0 and _hotbar != null:
		var taken_cnt := 0
		var taken_id := ""
		for entry in items_to_move:
			var it: Dictionary = entry.item
			var dst: Dictionary = _hotbar.slots[bi]
			if String(dst.id) == "":
				_hotbar.slots[bi] = {"id": String(it.id), "name": String(it.name), "tex": it.tex, "slices": int(it.slices), "count": 1}
				if String(entry.source) == "container":
					taken_cnt += 1
					taken_id = String(it.id)
			elif String(dst.id) == String(it.id) and ItemCatalog.is_stackable(String(it.id)):
				dst.count = int(dst.count) + 1
				if String(entry.source) == "container":
					taken_cnt += 1
					taken_id = String(it.id)
			else:
				_return_scoop_entry(entry)
		_hotbar.trigger_slot_lock(bi)
		hotbar_modified.emit()
		if taken_cnt > 0:
			container_item_taken.emit(taken_id, taken_cnt)
		_char_vbounce += 4.5
		return

	# 3. Release all scooped items into Backpack Pouch (respecting capacity!)
	if in_bag:
		var pouch_c := _pouch_rect.get_center()
		var taken_cnt := 0
		var taken_id := ""
		for idx in items_to_move.size():
			var entry: Dictionary = items_to_move[idx]
			var it: Dictionary = entry.item
			var from_outside := (String(entry.source) != "pouch")
			if from_outside and not can_add_item(String(it.id)):
				_return_scoop_entry(entry)
				continue
			var ang := float(idx) * 2.39996
			var spread := Vector2(cos(ang), sin(ang)) * (8.0 * minf(3.0, float(idx)))
			it.pos = (_mouse_pos - pouch_c) + spread
			it.vel = release_vel + spread * 5.5
			it.vrot = randf_range(-5.0, 5.0)
			it.sx = 1.24
			it.sy = 0.78
			it.lift_z = 6.0
			pouch_items.append(it)
			if String(entry.source) == "container":
				taken_cnt += 1
				taken_id = String(it.id)
		if taken_cnt > 0:
			container_item_taken.emit(taken_id, taken_cnt)
		_char_vbounce += 5.0
		_spawn_bag_sparks(_mouse_pos, 10, Color("f6d468"), 150.0)
		return

	# 4. Released outside bag/container/hotbar -> drop player items onto the 2D ground!
	for entry in items_to_move:
		var it: Dictionary = entry.item
		if String(entry.source) == "container":
			_return_scoop_entry(entry)
		else:
			item_dropped_to_world.emit(String(it.id), String(it.name), 1)
	_char_toss_kick = 1.0
	_char_vbounce += 5.0


func _spawn_bag_sparks(screen_pos: Vector2, count: int, col: Color, spd_max: float = 160.0) -> void:
	for _i in count:
		var ang := randf_range(-PI, PI)
		var spd := randf_range(35.0, spd_max)
		_bag_sparks.append({
			"pos": screen_pos + Vector2(randf_range(-6, 6), randf_range(-6, 6)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"size": randf_range(2.5, 5.0),
			"life": randf_range(0.22, 0.45), "max_life": 0.45,
			"col": col,
		})


func _tap_ammo_box(it: Dictionary) -> void:
	var pouch_c := _pouch_rect.get_center()
	var screen_p := pouch_c + Vector2(it.pos)
	var rem: int = int(it.get("clicks_left", 3)) - 1
	it.clicks_left = rem
	if rem > 0:
		# Juicy Q-elastic squash-stretch + tear rattle + cardboard confetti!
		it.vsx = 9.5
		it.vsy = -9.5
		it.vrot = randf_range(-9.5, 9.5)
		it.lift_z = 9.0
		pouch_items.append(it)
		_spawn_bag_sparks(screen_p, 7, Color("c8a668"), 130.0)
		_char_vbounce += 5.0
		box_tapped.emit(false)
	else:
		# 3rd click -> Box bursts open & vanishes, 6 Q-elastic loose .38 bullets explode radially into the bag!
		_spawn_bag_sparks(screen_p, 16, Color("d4aa62"), 200.0)
		_spawn_bag_sparks(screen_p, 8, Color("a62c26"), 165.0)
		var base_p: Vector2 = it.pos
		for k in 6:
			var ang := float(k) * (TAU / 6.0) + randf_range(-0.28, 0.28)
			var dir := Vector2(cos(ang), sin(ang))
			inventory.next_uid += 1
			pouch_items.append({
				"uid": inventory.next_uid, "id": "ammo", "name": ".38 子弹",
				"tex": WorldData.TEX_UI_AMMO_HD, "slices": 10,
				"hd_tex": WorldData.TEX_UI_AMMO_HD, "hd_slices": 10,
				"pos": base_p + dir * 10.0,
				"vel": dir * randf_range(110.0, 175.0),
				"rot": randf_range(-PI, PI), "vrot": randf_range(-12.0, 12.0),
				"radius": 15.0,
				"sx": 1.48, "sy": 0.58, "vsx": -5.0, "vsy": 5.0, "lift_z": 12.0,
				"clicks_left": 0,
			})
		_char_vbounce += 7.5
		box_tapped.emit(true)


func _find_flashlight_under(screen_pos: Vector2) -> Dictionary:
	# 0. Magnified Side-View Flashlight + Open Tail-Cap Battery Bay showcase!
	if _fl_inspect_t > 0.35 and _fl_showcase_rect.grow(16.0).has_point(screen_pos):
		return {"where": "showcase", "idx": 0}
	var pouch_c := _pouch_rect.get_center()
	for i in range(pouch_items.size() - 1, -1, -1):
		var it := pouch_items[i]
		if String(it.id) == "flashlight" and (pouch_c + Vector2(it.pos)).distance_to(screen_pos) <= float(it.radius) * 1.3:
			return {"where": "pouch", "idx": i}
	var bi := _find_belt_slot_at(screen_pos)
	if bi >= 0 and _hotbar != null and String(_hotbar.slots[bi].id) == "flashlight":
		return {"where": "belt", "idx": bi}
	return {}


func _find_revolver_under(screen_pos: Vector2, ammo_caliber: String = ".38") -> Dictionary:
	# Caliber-matched loading: only accepts bullets matching the firearm's caliber!
	var rev_spec: Dictionary = ITEM_SPECS.get("revolver", {"caliber": ".38"})
	if String(rev_spec.get("caliber", "")) != ammo_caliber:
		return {}
	# 0. Magnified Side-View Revolver + Swung-Out Left Cylinder showcase!
	if _rev_inspect_t > 0.35 and _rev_showcase_rect.grow(16.0).has_point(screen_pos):
		return {"where": "showcase", "idx": 0}
	# 1. Check pouch items
	var pouch_c := _pouch_rect.get_center()
	for i in range(pouch_items.size() - 1, -1, -1):
		var it := pouch_items[i]
		if String(it.id) == "revolver" and (pouch_c + Vector2(it.pos)).distance_to(screen_pos) <= float(it.radius) * 1.25:
			return {"where": "pouch", "idx": i}
	# 2. Check bottom hotbar slots!
	var bi := _find_belt_slot_at(screen_pos)
	if bi >= 0 and _hotbar != null and String(_hotbar.slots[bi].id) == "revolver":
		return {"where": "belt", "idx": bi}
	return {}


func _return_loaded_cassette() -> bool:
	var id := cassette_deck.loaded_id
	return id.is_empty() or add_pouch_item(id, CassetteDeck.name_for(id), CassetteDeck.world_icon(id), CassetteDeck.world_slices(id))


func _try_release() -> void:
	var it: Dictionary = _dragging.item
	var moved_dist := _mouse_pos.distance_to(Vector2(_dragging.get("start_mouse", _mouse_pos)))
	var release_vel := ((_mouse_pos - Vector2(_dragging.prev_mouse)) * 42.0).limit_length(360.0)

	# One-step wearable equip / exact original-position swap onto left character OR dress-up panel!
	var eq_slot := EquipmentSystem.slot_for_item(String(it.id))
	if not eq_slot.is_empty():
		var over_char := _left_rect.grow(10.0).has_point(_mouse_pos)
		var over_slot := equip_panel.slot_at(_mouse_pos)
		if over_char or over_slot == eq_slot:
			var displaced := equip_panel.equipment.equip(eq_slot, it)
			if not displaced.is_empty():
				var did := String(displaced.id)
				var placed := add_pouch_item(did, String(displaced.name), ItemCatalog.world_tex(did), ItemCatalog.world_slices(did))
				if not placed:
					# Backpack full -> swap displaced garment straight back into dragged item's EXACT origin!
					var src_kind := String(_dragging.get("source", "pouch"))
					if src_kind == "container" and not active_container.is_empty():
						var zi := int(_dragging.get("orig_zone", 0))
						var z_items: Array = active_container.zones[zi].items
						z_items.append({
							"id": did, "count": 1, "pos": Vector2(_dragging.get("orig_pos", Vector2.ZERO)),
							"vel": Vector2.ZERO, "rot": float(displaced.get("rot", 0.0)), "vrot": 0.0,
							"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": int(active_container.get("next_z", 1)),
						})
						active_container.next_z = int(active_container.get("next_z", 1)) + 1
						container_item_stored.emit(did, 1)
					else:
						# Force-place into pouch at original position (1-for-1 volume swap!)
						var orig_p := Vector2(_dragging.get("orig_pos", Vector2.ZERO))
						displaced["pos"] = orig_p
						displaced["vel"] = release_vel * 0.15
						pouch_items.append(displaced)
			if String(_dragging.source) == "container":
				container_item_taken.emit(String(it.id), 1)
			equip_panel.trigger_lock_pulse(eq_slot)
			var lock_pt := equip_panel.slot_center(eq_slot)
			UiStackDraw.spawn_dust(_dust_puffs, lock_pt if lock_pt != Vector2.ZERO else _mouse_pos, 11)
			_dragging = {}
			_char_vbounce += 4.2
			return

	if TurntableDeck.is_vinyl(String(it.id)) and (turntable_deck.world_mode or count_item_total(TurntableDeck.PLAYER) > 0) and turntable_deck.accepts_vinyl(_mouse_pos):
		var old_v := turntable_deck.loaded_id
		if old_v.is_empty() or add_pouch_item(old_v, TurntableDeck.name_for(old_v), ItemCatalog.world_tex(old_v), ItemCatalog.world_slices(old_v)):
			if String(_dragging.source) == "container":
				container_item_taken.emit(String(it.id), 1)
			turntable_deck.load_vinyl(String(it.id), _mouse_pos)
			_dragging = {}
			_char_vbounce += 3.5
		else:
			_cancel_drag()
		return

	if CassetteDeck.is_tape(String(it.id)) and count_item_total(CassetteDeck.PLAYER) > 0 and cassette_deck.accepts_tape(_mouse_pos):
		if _return_loaded_cassette():
			if String(_dragging.source) == "container":
				container_item_taken.emit(String(it.id), 1)
			cassette_deck.load_tape(String(it.id), _mouse_pos)
			_dragging = {}
			_char_vbounce += 3.5
		else:
			_cancel_drag()
		return

	# Click (not drag) on a sealed ammo_box -> tear it open progressively (3 clicks -> 6 Q-elastic loose bullets!)
	if String(it.id) == "ammo_box" and String(_dragging.source) == "pouch" and moved_dist < 10.0:
		_dragging = {}
		_tap_ammo_box(it)
		return

	# 0a. Battery -> Flashlight installation (in pouch OR bottom hotbar!)
	if String(it.id) == "battery":
		var fl_hit := _find_flashlight_under(_mouse_pos)
		if not fl_hit.is_empty() and try_load_battery_cb.is_valid():
			if bool(try_load_battery_cb.call()):
				if String(fl_hit.where) == "pouch":
					var fl_it := pouch_items[int(fl_hit.idx)]
					fl_it.vsx = 6.5
					fl_it.vsy = -6.5
				elif _hotbar != null:
					var sp: Dictionary = _hotbar._slot_springs[int(fl_hit.idx)]
					sp.vsx += 4.5
					sp.vsy -= 4.5
					sp.vdy += 42.0
				_fl_hold_t = 0.72
				_insert_bat_t = 1.0
				_fl_vkick += 9.5
				_spawn_bag_sparks(_mouse_pos, 10, Color("68e692"), 140.0)
				_dragging = {}
				_char_vbounce += 5.0
				return

	# 0b. Manual caliber-matched bullet loading: drop a loose ".38 ammo" onto magnified Side-View Revolver / Cylinder / Hotbar!
	if String(it.id) == "ammo":
		var a_spec: Dictionary = ITEM_SPECS.get(String(it.id), {"caliber": ".38"})
		var rev_hit := _find_revolver_under(_mouse_pos, String(a_spec.get("caliber", ".38")))
		if not rev_hit.is_empty() and try_load_revolver_cb.is_valid():
			if bool(try_load_revolver_cb.call()):
				if String(rev_hit.where) == "pouch":
					var rev_it := pouch_items[int(rev_hit.idx)]
					rev_it.vsx = 6.5
					rev_it.vsy = -6.5
				elif String(rev_hit.where) == "belt" and _hotbar != null:
					var sp: Dictionary = _hotbar._slot_springs[int(rev_hit.idx)]
					sp.vsx += 4.5
					sp.vsy -= 4.5
					sp.vdy += 42.0
				# Silky insertion & cylinder-spin feedback animation!
				_rev_hold_t = 0.72
				_insert_bullet_t = 1.0
				_cyl_rot_goal += PI / 3.0
				_rev_vkick += 9.5
				_spawn_bag_sparks(_mouse_pos, 10, Color("f6d468"), 140.0)
				_dragging = {}
				_char_vbounce += 5.5
				return

	# 0c. Drop crafting materials directly onto open Blueprint Build UI!
	if try_drop_blueprint_cb.is_valid() and bool(try_drop_blueprint_cb.call(String(it.id), _mouse_pos)):
		_dragging = {}
		_char_vbounce += 4.5
		return

	# 0d. Drop lockpick directly onto open 3x Keyhole UI!
	if try_drop_lockpick_cb.is_valid() and bool(try_drop_lockpick_cb.call(String(it.id), _mouse_pos)):
		_dragging = {}
		_char_vbounce += 4.5
		return

	# 1. Dropped into Quick Belt slot?
	var bi := _find_belt_slot_at(_mouse_pos)
	if bi >= 0 and _hotbar != null:
		var dst: Dictionary = _hotbar.slots[bi]
		var from_cont := (String(_dragging.source) == "container")
		if String(dst.id) == "":
			var new_slot := {
				"id": String(it.id), "name": String(it.name),
				"tex": it.tex, "slices": int(it.slices), "count": 1,
			}
			if it.has("durability"):
				new_slot["durability"] = int(it.get("durability", 0))
			_hotbar.slots[bi] = new_slot
			_dragging = {}
			_hotbar.trigger_slot_lock(bi)
			hotbar_modified.emit()
			if from_cont:
				container_item_taken.emit(String(it.id), 1)
			_char_vbounce += 3.5
			return
		elif String(dst.id) == String(it.id) and ItemCatalog.is_stackable(String(it.id)):
			dst.count = int(dst.count) + 1
			_dragging = {}
			_hotbar.trigger_slot_lock(bi)
			hotbar_modified.emit()
			if from_cont:
				container_item_taken.emit(String(it.id), 1)
			_char_vbounce += 3.5
			return

	# 1b. Dropped into Right-Side Searchable Container? (Bidirectional storage + item stacking!)
	if not active_container.is_empty() and _container_rect.grow(10.0).has_point(_mouse_pos):
		var zi := _find_container_zone_at(_mouse_pos)
		var zones: Array = active_container.get("zones", [])
		if zi >= 0 and zi < zones.size():
			var z: Dictionary = zones[zi]
			if String(z.state) == "revealed":
				var zrect: Rect2 = _container_zone_rects[zi]
				var local_p := _mouse_pos - zrect.get_center()
				var lim_x := maxf(10.0, zrect.size.x * 0.5 - 18.0)
				var lim_y := maxf(10.0, zrect.size.y * 0.5 - 18.0)
				local_p = local_p.clamp(Vector2(-lim_x, -lim_y), Vector2(lim_x, lim_y))
				var from_player := (String(_dragging.source) != "container")
				# Container items NEVER stack — each item rests as its own loose physical object (identical to backpack!)
				z.items.append({
					"id": String(it.id),
					"count": 1,
					"uid": int(it.get("uid", -1)),
					"_owner_player": bool(it.get("_owner_player", false)),
					"from_player": from_player,
					"pos": local_p,
					"focus_scale": float(it.get("focus_scale", 1.0)),
					"vel": release_vel * 0.45,
					"rot": randf_range(-0.28, 0.28),
					"vrot": randf_range(-3.0, 3.0),
					"lift": 0.0,
					"sx": 1.24, "sy": 0.78, "vsx": 0.0, "vsy": 0.0,
					"z_order": int(active_container.get("next_z", 1)),
				})
				active_container.next_z = int(active_container.get("next_z", 1)) + 1
				_dragging = {}
				if from_player:
					container_item_stored.emit(String(it.id), 1)
				_char_vbounce += 4.5
				return
			else:
				# Locked / still searching zone -> tactile shake & bounce back!
				z.shake = 6.0
				_container_shake = 3.5
				_cancel_drag()
				return
		_cancel_drag()
		return

	# 2. Dropped inside the backpack pouch? (Checks capacity if coming from belt or container!)
	if _bag_rect.grow(10.0).has_point(_mouse_pos):
		var from_cont := (String(_dragging.source) == "container")
		var needs_cap := (String(_dragging.source) == "belt" or from_cont)
		if needs_cap and not can_add_item(String(it.id)):
			# Full! Bounce back cleanly
			_cancel_drag()
			return
		it.pos = _mouse_pos - _pouch_rect.get_center()
		it.vel = release_vel
		it.vrot = randf_range(-4.5, 4.5)
		it.vsx = 6.2
		it.vsy = -6.2
		pouch_items.append(it)
		_dragging = {}
		if from_cont:
			container_item_taken.emit(String(it.id), 1)
		_char_vbounce += 5.0
		return

	# 3. Dropped OUTSIDE the backpack -> if from container or undroppable (unique Survival Notebook), bounce back safely!
	if String(_dragging.source) == "container" or bool(ITEM_SPECS.get(String(it.id), {}).get("undroppable", false)):
		_cancel_drag()
		return
	var drop_id := String(it.id)
	var drop_name := String(it.name)
	# Spawn low-poly tossed item visibly flying out of the character's outstretched hand!
	var wtex := _world_tex_for(drop_id)
	var wslices := _world_slices_for(drop_id)
	if wtex != null and _char_r_hand_pos != Vector2.ZERO:
		_toss_fx.append({
			"tex": wtex, "slices": wslices,
			"pos": _char_r_hand_pos,
			"vel": Vector2(-155.0, -175.0),
			"rot": 0.0, "vrot": -9.5,
			"life": 0.52, "max_life": 0.52,
		})
	_char_toss_kick = 1.0
	_dragging = {}
	_char_vbounce += 6.0
	item_dropped_to_world.emit(drop_id, drop_name, 1)


func _draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.35)
	if prog <= 0.01:
		return
	var alpha := clampf(prog * 1.45, 0.0, 1.0)
	var vp := get_viewport_rect().size

	# Subtle dark tactical vignette over the blurred slow-mo world
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.04, 0.42 * alpha))

	# Balanced adaptive centered composition:
	# - Normal backpack: backpack centered horizontally on screen (Box 1)
	# - Searching container (fridge or any future container): backpack + container jointly centered adaptively!
	# - Character: fixed cleanly in bottom-left corner (Box 2) so it NEVER collides with centered backpack/container!
	var has_cont := not active_container.is_empty()
	var swing_y := (1.0 - prog) * 280.0
	_left_rect = Rect2(32.0, vp.y - 296.0 + swing_y, 176.0, 260.0)
	if has_cont:
		var bag_w := 356.0
		var bag_h := 356.0
		var b_sc := bag_w / 384.0
		var bag_px_sc := 6.0 * b_sc
		var ctex: Texture2D = active_container.ui_tex
		var total_sl: int = int(active_container.ui_slices)
		var csw := float(ctex.get_width()) / float(total_sl)
		var csh := float(ctex.get_height())
		var cont_w := float(active_container.get("ui_w", 304.0))
		var cont_h := float(active_container.get("ui_h", 368.0))
		if bool(active_container.get("use_bag_scale", false)):
			# Exact 1:1 physical pixel scale matched to the open backpack!
			_cont_scale_val = bag_px_sc
			_cont_full_size = Vector2(csw * _cont_scale_val, csh * _cont_scale_val)
			cont_w = minf(_cont_full_size.x, 420.0)
			cont_h = minf(_cont_full_size.y, bag_h)
		else:
			_cont_scale_val = minf(cont_w / csw, cont_h / csh)
			_cont_full_size = Vector2(csw * _cont_scale_val, csh * _cont_scale_val)
		_cont_max_scroll = Vector2(maxf(0.0, _cont_full_size.x - cont_w), maxf(0.0, _cont_full_size.y - cont_h))
		_cont_scroll_goal = _cont_scroll_goal.clamp(Vector2.ZERO, _cont_max_scroll)
		_cont_scroll = _cont_scroll.clamp(Vector2.ZERO, _cont_max_scroll)

		var gap_c := 36.0
		var pair_w := bag_w + gap_c + cont_w
		var pair_x := (vp.x - pair_w) * 0.5
		var base_y := (vp.y - bag_h) * 0.5 - 30.0 + swing_y

		_bag_rect = Rect2(pair_x, base_y, bag_w, bag_h)
		_pouch_rect = Rect2(_bag_rect.position.x + 80.0 * b_sc, _bag_rect.position.y + 114.0 * b_sc, 224.0 * b_sc, 182.0 * b_sc)
		_container_rect = Rect2(_bag_rect.end.x + gap_c, (vp.y - cont_h) * 0.5 - 30.0 + swing_y, cont_w, cont_h)

		# Feed main viewport rect to the 4-way gradient fade shader on _cont_group!
		if _cont_fade_mat != null:
			var vr := _container_rect
			var pad_x := 28.0 if _cont_max_scroll.x <= 1.0 else 4.0
			var pad_y := 28.0 if _cont_max_scroll.y <= 1.0 else 4.0
			_cont_fade_mat.set_shader_parameter("u_view_rect", Vector4(vr.position.x - pad_x, vr.position.y - pad_y, vr.end.x + pad_x, vr.end.y + pad_y))
			_cont_fade_mat.set_shader_parameter("u_vp_size", vp)
			_cont_fade_mat.set_shader_parameter("u_fade_px", 136.0)
	else:
		var bag_w := 384.0
		var bag_h := 384.0
		var base_x := (vp.x - bag_w) * 0.5
		if get_parent() != null and get_parent().get("blueprint_build") != null and bool(get_parent().get("blueprint_build").is_open):
			base_x = vp.x * 0.5 - bag_w - 20.0
		var base_y := (vp.y - bag_h) * 0.5 - 32.0 + swing_y

		_bag_rect = Rect2(base_x, base_y, bag_w, bag_h)
		# Full warm-khaki interior cavity (entire light area is usable for free-form item placement!)
		_pouch_rect = Rect2(_bag_rect.position.x + 80.0, _bag_rect.position.y + 114.0, 224.0, 182.0)
		_container_rect = Rect2()
		_cont_max_scroll = Vector2.ZERO
		_cont_nav_rects.clear()

	# === LEFT: FIXED 24-LAYER SPRITE-STACKED CHARACTER (ALWAYS visible — never covered by loading showcases!) ===
	_draw_left_portrait_panel(alpha)

	# === CENTER: 18-LAYER ORGANIC OPEN BACKPACK SPRITE-STACK MODEL (hidden when no backpack is equipped!) ===
	if has_backpack_equipped():
		_draw_shaped_rucksack(prog, alpha)
	else:
		_bag_rect = Rect2()
		_pouch_rect = Rect2()

	# === UNIFIED SILKY LOADING SHOWCASES (Side-View Revolver OR Side-View Flashlight!) ===
	if _rev_inspect_t > 0.02:
		_draw_revolver_loading_showcase(alpha)
	if _fl_inspect_t > 0.02:
		_draw_flashlight_loading_showcase(alpha)

	cassette_deck.draw_showcase(self, alpha)
	turntable_deck.draw_showcase(self, alpha)

	# Note: Right-side 3x HD container is rendered inside `_cont_group` (z=1) with 4-way fade shader,
	# and navigation arrows + sparks + dragged/scooped items are rendered on `_overlay_canvas` (z=2) strictly above!


func _on_cont_canvas_draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.35)
	if prog <= 0.01 or active_container.is_empty() or _container_rect.size.x < 10.0:
		return
	var alpha := clampf(prog * 1.45, 0.0, 1.0)
	_draw_container_panel_on(_cont_canvas, prog, alpha)


func _on_overlay_canvas_draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.35)
	if prog <= 0.01:
		return
	var alpha := clampf(prog * 1.45, 0.0, 1.0)
	var cv := _overlay_canvas
	UiStackDraw.draw_dust(cv, _dust_puffs, alpha)
	equip_panel.draw_panel(cv, alpha, _last_char_feet, _last_char_zoom, _mouse_pos)
	if not _order_hand.drag.is_empty():
		_order_hand.draw(cv, alpha)
	elif not _draw_order_menu(cv, alpha):
		price_tag.draw_tag(cv, alpha, pouch_items, _container_rect if active_container.get("type", "") == "merchant_suitcase" else Rect2())

	# === 4-WAY DIRECTIONAL VIEWPORT NAVIGATION ARROWS + CONTAINER TITLE (always crisp above fade!) ===
	if not active_container.is_empty() and _container_rect.size.x > 10.0:
		_draw_container_nav_and_title(cv, prog, alpha)

	# === BAG CONFETTI / BRASS SPARKS ===
	for sk in _bag_sparks:
		var s: float = sk.size
		cv.draw_rect(Rect2(Vector2(sk.pos) - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), sk.col)

	# === FLOATING DRAGGED ITEM (WITH 3D PERSPECTIVE TILT, PENDULUM INERTIA & SOFT FLAT SHADOW!) ===
	if not _dragging.is_empty():
		var dit: Dictionary = _dragging.item
		if CassetteDeck.is_tape(String(dit.id)) and cassette_deck.accepts_tape(_mouse_pos):
			return
		var in_cont := (not active_container.is_empty()) and _container_rect.grow(10.0).has_point(_mouse_pos)
		var outside := (not _bag_rect.grow(10.0).has_point(_mouse_pos)) and (_find_belt_slot_at(_mouse_pos) < 0) and (not in_cont)
		var spec: Dictionary = ITEM_SPECS.get(String(dit.id), {"hd_scale": 2.4})
		var sc_base := float(spec.hd_scale) * float(dit.get("focus_scale", 1.0))
		if String(_dragging.source) == "container":
			sc_base *= CONTAINER_ITEM_SCALE
		var sc_vec := Vector2(sc_base * _drag_sx, sc_base * _drag_sy)
		var slice_step := Vector2(_drag_tilt.x, -1.18 * (sc_base / 2.4) + _drag_tilt.y * 0.55)
		var stack_half_h := float(int(dit.hd_slices) - 1) * absf(slice_step.y) * 0.5
		var draw_c := _drag_pos + Vector2(0.0, stack_half_h - _drag_lift * 6.0)
		var sh_off := Vector2(7.0 - _drag_tilt.x * 1.5, 13.0 + _drag_lift * 5.0)
		var item_rot := float(dit.rot) + _drag_swing
		var sh_mid: int = int(dit.hd_slices) / 2
		_draw_stack_slice_range_on(cv, dit.hd_tex, int(dit.hd_slices), 1, 0, sh_mid, sh_mid, draw_c + sh_off, sc_vec * 0.94, item_rot, Vector2.ZERO, Color(0.02, 0.03, 0.05, 0.20))
		var drag_rar := String(spec.get("rarity", ""))
		if drag_rar != "":
			_draw_rarity_outer_glow_on(cv, dit.hd_tex, int(dit.hd_slices), draw_c, sc_vec, item_rot, drag_rar, 1.0)
		if String(dit.id) == "water":
			var slosh_d := clampf(-_drag_vel.x * 0.0018 + _drag_swing * 0.8, -0.65, 0.65)
			_draw_sloshing_water_bottle_on(cv, dit.hd_tex, int(dit.hd_slices), draw_c, sc_vec, item_rot, slice_step, slosh_d, 1.0)
		else:
			_draw_stack_slice_range_on(cv, dit.hd_tex, int(dit.hd_slices), 1, 0, 0, int(dit.hd_slices) - 1, draw_c, sc_vec, item_rot, slice_step, Color(1.0, 1.0, 1.0, 1.0))

		var over_rev := (String(dit.id) == "ammo") and (not _find_revolver_under(_mouse_pos, ".38").is_empty())
		var over_fl := (String(dit.id) == "battery") and (not _find_flashlight_under(_mouse_pos).is_empty())
		if over_rev:
			var tip := "松手压入 .38 左轮 (+1)"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 26.0, sz.x + 20.0, 22.0)
			cv.draw_rect(pr, Color(0.28, 0.22, 0.08, 0.94))
			cv.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.92, 0.76, 0.34, 0.96))
			cv.draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.92, 0.72))
		elif over_fl:
			var tip := "松手装入电池 (100%)"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 26.0, sz.x + 20.0, 22.0)
			cv.draw_rect(pr, Color(0.10, 0.24, 0.16, 0.94))
			cv.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.38, 0.84, 0.52, 0.96))
			cv.draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.88, 0.98, 0.90))
		elif in_cont and String(_dragging.source) != "container":
			var zi_hov := _find_container_zone_at(_mouse_pos)
			var zones_hov: Array = active_container.get("zones", [])
			var can_store := (zi_hov >= 0 and zi_hov < zones_hov.size() and String(zones_hov[zi_hov].state) == "revealed")
			var tip := "松手存入 %s" % String(active_container.name) if can_store else "该区域尚未搜索完毕"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 28.0, sz.x + 20.0, 22.0)
			cv.draw_rect(pr, Color(0.10, 0.22, 0.28, 0.94) if can_store else Color(0.32, 0.14, 0.12, 0.94))
			cv.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.46, 0.80, 0.94, 0.96) if can_store else Color(0.88, 0.36, 0.28, 0.96))
			cv.draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.90, 0.96, 1.0))
		elif not active_container.is_empty() and String(active_container.get("type", "")) == "merchant_suitcase" and _container_rect.has_point(_mouse_pos):
			var tip := "放回" if (is_sell_trade_cb.is_valid() and bool(is_sell_trade_cb.call())) else "售出"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 28.0, sz.x + 20.0, 22.0)
			cv.draw_rect(pr, Color(0.46, 0.34, 0.08, 0.94))
			cv.draw_rect(pr, Color(0.95, 0.80, 0.38, 0.92), false, 1.5)
			cv.draw_string(_font, pr.position + Vector2(10.0, 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.96, 0.82, 0.98))
		elif is_sell_trade_cb.is_valid() and bool(is_sell_trade_cb.call()) and String(_dragging.get("source", "")) == "container" and _bag_rect.has_point(_mouse_pos):
			var tip := "购买"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 28.0, sz.x + 20.0, 22.0)
			cv.draw_rect(pr, Color(0.10, 0.34, 0.16, 0.94))
			cv.draw_rect(pr, Color(0.48, 0.90, 0.54, 0.92), false, 1.5)
			cv.draw_string(_font, pr.position + Vector2(10.0, 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.90, 1.0, 0.92, 0.98))
		elif EquipmentSystem.slot_for_item(String(dit.id)) != "" and (_left_rect.grow(14.0).has_point(_mouse_pos) or equip_panel.panel_contains(_mouse_pos)):
			var tip := "穿着"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 28.0, sz.x + 20.0, 22.0)
			cv.draw_rect(pr, Color(0.10, 0.34, 0.16, 0.94))
			cv.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.36, 0.86, 0.46, 0.96))
			cv.draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.90, 0.99, 0.92))
		elif outside and String(_dragging.source) != "container":
			var is_undrop := bool(ITEM_SPECS.get(String(dit.id), {}).get("undroppable", false))
			var tip := "不可丢弃" if is_undrop else "丢弃"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 28.0, sz.x + 20.0, 22.0)
			cv.draw_rect(pr, Color(0.32, 0.24, 0.08, 0.92) if is_undrop else Color(0.48, 0.08, 0.09, 0.94))
			cv.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.92, 0.78, 0.36, 0.95) if is_undrop else Color(0.90, 0.26, 0.24, 0.96))
			cv.draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.92, 0.90))

	if equip_panel.is_dragging_worn():
		var over_safe := _left_rect.grow(10.0).has_point(_mouse_pos) or _bag_rect.grow(10.0).has_point(_mouse_pos) or equip_panel.panel_contains(_mouse_pos) or (_find_belt_slot_at(_mouse_pos) >= 0) or ((not active_container.is_empty()) and _container_rect.grow(10.0).has_point(_mouse_pos))
		if not over_safe:
			var tip := "丢弃"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 28.0, sz.x + 20.0, 22.0)
			cv.draw_rect(pr, Color(0.48, 0.08, 0.09, 0.94))
			cv.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.90, 0.26, 0.24, 0.96))
			cv.draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.92, 0.90))

	# === SWIPE-SCOOPED HANDFUL OF IDENTICAL ITEMS (SOFT UNIFIED SHADOW PASS FIRST, THEN LIT ITEMS!) ===
	if not _scoop_items.is_empty():
		var sh_a := clampf(0.20 / maxf(1.0, sqrt(float(_scoop_items.size()))), 0.08, 0.18)
		for si in _scoop_items.size():
			var entry: Dictionary = _scoop_items[si]
			var sit: Dictionary = entry.item
			var spec: Dictionary = ITEM_SPECS.get(String(sit.id), {"hd_scale": 2.4})
			var sc_base: float = float(spec.hd_scale) * (1.02 + 0.08 * _drag_lift)
			var sc_vec := Vector2(sc_base * _drag_sx, sc_base * _drag_sy)
			var slice_step := Vector2(_drag_tilt.x, -1.15 * (sc_base / 2.4) + _drag_tilt.y * 0.5)
			var stack_half_h := float(int(sit.hd_slices) - 1) * absf(slice_step.y) * 0.5
			var draw_c := Vector2(entry.trail_pos) + Vector2(0.0, stack_half_h - _drag_lift * 6.0)
			var sh_off := Vector2(6.0 - _drag_tilt.x * 1.4, 12.0 + _drag_lift * 4.5)
			var item_rot := float(sit.rot) * 0.35 + _drag_swing + float(si) * 0.08
			var sh_mid: int = int(sit.hd_slices) / 2
			_draw_stack_slice_range_on(cv, sit.hd_tex, int(sit.hd_slices), 1, 0, sh_mid, sh_mid, draw_c + sh_off, sc_vec * 0.94, item_rot, Vector2.ZERO, Color(0.02, 0.03, 0.05, sh_a))
		for si in _scoop_items.size():
			var entry: Dictionary = _scoop_items[si]
			var sit: Dictionary = entry.item
			var spec: Dictionary = ITEM_SPECS.get(String(sit.id), {"hd_scale": 2.4})
			var sc_base: float = float(spec.hd_scale) * (1.02 + 0.08 * _drag_lift)
			var sc_vec := Vector2(sc_base * _drag_sx, sc_base * _drag_sy)
			var slice_step := Vector2(_drag_tilt.x, -1.15 * (sc_base / 2.4) + _drag_tilt.y * 0.5)
			var stack_half_h := float(int(sit.hd_slices) - 1) * absf(slice_step.y) * 0.5
			var draw_c := Vector2(entry.trail_pos) + Vector2(0.0, stack_half_h - _drag_lift * 6.0)
			var item_rot := float(sit.rot) * 0.35 + _drag_swing + float(si) * 0.08
			_draw_stack_slice_range_on(cv, sit.hd_tex, int(sit.hd_slices), 1, 0, 0, int(sit.hd_slices) - 1, draw_c, sc_vec, item_rot, slice_step, Color(1.0, 1.0, 1.0, 1.0))
		var lead_name := String(_scoop_items[0].item.name)
		var badge_txt := "%s ×%d · 松手批量移动" % [lead_name, _scoop_items.size()]
		var bsz := _font.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
		var br := Rect2(_drag_pos.x - bsz.x * 0.5 - 10.0, _drag_pos.y + 28.0, bsz.x + 20.0, 22.0)
		cv.draw_rect(br, Color(0.22, 0.18, 0.08, 0.94))
		cv.draw_rect(Rect2(br.position.x, br.position.y, br.size.x, 2.0), Color(0.96, 0.80, 0.34, 0.96))
		cv.draw_string(_font, Vector2(br.position.x + 10.0, br.position.y + 15.0), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.94, 0.78))

	# === RIGHT-CLICK ITEM CONTEXT INTERACTION MENU (on top of everything in Backpack!) ===
	if not _ctx_menu.is_empty():
		_draw_context_menu_on(cv)

	# === ESCALATING 5-TIER COLLECTIBLE LOOT REVEAL CELEBRATIONS (Pops right out of searched cabinets!) ===
	if not _loot_reveals.is_empty():
		_draw_loot_reveals_on(cv)
	if not _fresh_gleams.is_empty():
		_draw_fresh_gleams_on(cv)


func get_hand_cursor_info() -> Dictionary:
	var scoop_p := clampf(_scoop_hold_t / 0.50, 0.0, 1.0) if (_scoop_hold_active or _scoop_mode) else 0.0
	if _scoop_hold_active or _scoop_mode:
		return {"pose": 2 if not _scoop_items.is_empty() else 0, "snap_pos": Vector2.ZERO, "has_snap": false, "scoop_prog": scoop_p}
	# 2 = Tight clenched grip (dragging item or pressing LMB to tear/load/grab)
	if not _dragging.is_empty() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return {"pose": 2, "snap_pos": Vector2.ZERO, "has_snap": false, "scoop_prog": 0.0}
	# 1 = Soft ready-grip + subtle magnetic fingertip snap onto hovered item!
	var pidx := _find_pouch_item_at(_mouse_pos)
	if pidx >= 0 and pidx < pouch_items.size():
		var bag_c := _bag_rect.get_center()
		var slice_step := Vector2(_bag_tilt.x * 1.15, -2.3 + _bag_tilt.y * 0.85)
		var pouch_c := _pouch_rect.get_center() + slice_step * 4.0
		var bag_rot := _bag_tilt.x * 0.065
		var ipos := pouch_c + Vector2(pouch_items[pidx].pos).rotated(bag_rot)
		return {"pose": 1, "snap_pos": ipos, "has_snap": true}
	if not active_container.is_empty():
		for nav_k in _cont_nav_rects:
			var nr: Rect2 = _cont_nav_rects[nav_k]
			if nr.has_point(_mouse_pos):
				return {"pose": 1, "snap_pos": nr.get_center(), "has_snap": true}
		var hit_c := _find_container_item_at(_mouse_pos)
		if not hit_c.is_empty():
			var zi := int(hit_c.get("zone_idx", -1))
			var ii := int(hit_c.get("item_idx", -1))
			var zones: Array = active_container.get("zones", [])
			if zi >= 0 and zi < zones.size() and zi < _container_zone_rects.size():
				var z_items: Array = zones[zi].get("items", [])
				if ii >= 0 and ii < z_items.size():
					var cit: Dictionary = z_items[ii]
					var cont_rot := _container_tilt.x * 0.055
					var zc := _container_zone_rects[zi].get_center()
					return {"pose": 1, "snap_pos": zc + Vector2(cit.pos).rotated(cont_rot), "has_snap": true}
		var hov_cz := _find_container_zone_at(_mouse_pos)
		if hov_cz >= 0:
			var czones: Array = active_container.get("zones", [])
			if hov_cz < czones.size() and String(czones[hov_cz].state) == "covered":
				var hzr: Rect2 = _container_zone_rects[hov_cz]
				return {"pose": 1, "snap_pos": Vector2(hzr.position.x + 12.0, hzr.get_center().y), "has_snap": true}
	var bslot := _find_belt_slot_at(_mouse_pos)
	if bslot >= 0 and _hotbar != null and String(_hotbar.slots[bslot].id) != "":
		return {"pose": 1, "snap_pos": _hotbar.get_slot_rect(bslot).get_center(), "has_snap": true}
	if _rev_inspect_t > 0.3 and _rev_showcase_rect.has_point(_mouse_pos):
		return {"pose": 1, "snap_pos": _rev_showcase_rect.get_center(), "has_snap": true}
	if _fl_inspect_t > 0.3 and _fl_showcase_rect.has_point(_mouse_pos):
		return {"pose": 1, "snap_pos": _fl_showcase_rect.get_center(), "has_snap": true}
	return {"pose": 0, "snap_pos": Vector2.ZERO, "has_snap": false}


func _clear_order_follow() -> void:
	if not _order_hand.drag.is_empty():
		_dragging = _order_hand.drag
	# An uncommitted group still belongs to the player. Preserve each UID and
	# all item-specific state, including the remainder of a split stack.
	for part in _order_follow:
		var source: Dictionary = part.item
		if part.split:
			source["count"] = int(source.get("count", 0)) + int(part.amount)
		else:
			pouch_items.insert(mini(int(part.index), pouch_items.size()), source)
	_reset_order_drag()


func _reset_order_drag() -> void:
	_order_follow.clear()
	_order_hand.clear()
	_order_drag_id = ""


func _update_order_follow(_dt: float) -> void:
	if not _order_hand.drag.is_empty():
		return
	if _dragging.is_empty() or _dragging.get("source", "") != "pouch":
		if not _order_drag_id.is_empty():
			_clear_order_follow()
		return
	var id := String(_dragging.item.id)
	if id != _order_drag_id:
		_clear_order_follow()
		_order_drag_id = id
		var spec := ItemCatalog.spec(id)
		if spec.has("order_needs") and active_container.get("delivery_ticket", "") == id:
			var remaining: Dictionary = spec.order_needs.duplicate()
			var zones: Array = active_container.get("zones", [])
			if zones.is_empty():
				return
			for entry in zones[0].get("items", []):
				var staged_id := String(entry.get("id", ""))
				if not remaining.has(staged_id):
					return
				var missing := int(remaining[staged_id]) - int(entry.get("count", 1))
				if missing < 0:
					return
				if missing == 0:
					remaining.erase(staged_id)
				else:
					remaining[staged_id] = missing
			var selected := OrderSheet.select_goods(remaining, pouch_items)
			for part in selected:
				var source: Dictionary = part.item
				part["split"] = int(source.get("count", 1)) > int(part.amount)
				part["origin"] = _pouch_rect.get_center() + Vector2(source.get("pos", Vector2.ZERO))
			# Remove from the end so that insertion in original order restores the pouch.
			for i in range(selected.size() - 1, -1, -1):
				var part: Dictionary = selected[i]
				var source: Dictionary = part.item
				if part.split:
					source["count"] = int(source.count) - int(part.amount)
					var split_item := source.duplicate(true)
					split_item.erase("uid")
					split_item["count"] = int(part.amount)
					part["held"] = split_item
				else:
					part["held"] = source
					pouch_items.remove_at(int(part.index))
			_order_follow = selected
			if not selected.is_empty() or remaining.is_empty():
				_order_hand.begin(_dragging, selected, _mouse_pos)
				_dragging = {}
				_scoop_hold_active = false
				_scoop_hold_t = 0.0


func _order_menu_click(event: InputEventMouseButton) -> bool:
	if not _order_menu_item.is_empty():
		var slip := _order_menu_item
		_order_menu_item = {}
		if event.button_index == MOUSE_BUTTON_LEFT and _order_button.has_point(event.position):
			_try_order(slip, false)
			return true
	if event.button_index != MOUSE_BUTTON_RIGHT or not _pouch_rect.grow(24).has_point(event.position):
		return false
	for it in pouch_items:
		var spec := ItemCatalog.spec(String(it.id))
		if not spec.has("order_needs"):
			continue
		var at := _pouch_rect.get_center() + Vector2(it.pos)
		if at.distance_to(event.position) > maxf(26, float(it.get("radius", 20))):
			continue
		_ctx_menu.clear()
		_order_menu_item = it
		_order_until = 0
		var pos := event.position + Vector2(8, 5)
		_order_button = Rect2(pos.min(get_viewport_rect().size - Vector2(104, 46)), Vector2(94, 34))
		_redraw_all()
		return true
	return false


func _draw_order_menu(cv: CanvasItem, alpha: float) -> bool:
	if not _order_menu_item.is_empty():
		StackedButtonHelper.draw_button(cv, GameFonts.ui(), _order_button, "交付", _order_button_state,
			true, Color(0.98, 0.86, 0.46), alpha, 0.0, 13)
		return true
	if Time.get_ticks_msec() < _order_until:
		var pos := _pouch_rect.get_center() - Vector2(125, 20)
		cv.draw_rect(Rect2(pos, Vector2(250, 40)), Color(0.16, 0.12, 0.09, 0.94))
		cv.draw_string(GameFonts.ui(), pos + Vector2(0, 26), _order_message, HORIZONTAL_ALIGNMENT_CENTER,
			250, 14, Color(1, 0.85, 0.55))
		return true
	return false


func _try_order(slip: Dictionary, in_hand: bool) -> void:
	_order_message = "请找到签发订单的商人"
	if order_submit.is_valid():
		_order_message = String(order_submit.call(slip, in_hand))
	elif OrderSheet.select_goods(ItemCatalog.spec(String(slip.id)).order_needs, pouch_items).is_empty():
		_order_message = "物品不足"
	if not _order_message.is_empty():
		_order_until = Time.get_ticks_msec() + 1600
		if in_hand:
			_cancel_drag()
	else:
		_order_until = 0
	_redraw_all()


func _release_order_hand(pointer: Vector2, target_rect: Rect2 = Rect2()) -> bool:
	if _order_hand.drag.is_empty():
		return false
	var zones: Array = active_container.get("zones", [])
	var rect := get_container_rect() if target_rect.size == Vector2.ZERO else target_rect
	if zones.is_empty() or not rect.grow(8.0).has_point(pointer):
		_cancel_drag()
		_redraw_all()
		return true
	_try_order(_order_hand.drag.item, true)
	return true




func get_player_tex() -> Texture2D:
	var base_tex: Texture2D = WorldData.TEX_OUTFITS[player_outfit_idx % WorldData.TEX_OUTFITS.size()]
	return equip_panel.equipment.get_composite_tex(base_tex)


func _draw_left_portrait_panel(alpha: float) -> void:
	var eq := equip_panel.get_open_progress()
	var zoom := lerpf(1.0, 1.38, eq)
	var feet := Vector2(_left_rect.get_center().x + 28.0 * eq, _left_rect.end.y - 78.0 - 54.0 * eq)
	_last_char_feet = feet
	_last_char_zoom = zoom
	var sc := Vector2.ONE * 7.8 * zoom
	var step := Vector2.UP * sc.y * 0.85
	var tint := Color(1, 1, 1, alpha)
	var facing := portrait_facing
	var forward := Vector2.RIGHT.rotated(facing)
	var cut := 5
	draw_circle(feet + forward * 17.0 * zoom, 48.0 * zoom, Color(0.02, 0.03, 0.04, 0.38 * alpha))
	_draw_stack_slice_range(rummage.texture, rummage.LAYERS, 1, 0, 0, cut, feet, sc, facing, step * rummage.spacing, tint)
	if has_backpack_equipped():
		var bag := ItemCatalog.world_tex(current_bag_id(), WorldData.TEX_WEAR_BACKPACK)
		var count := ItemCatalog.world_slices(current_bag_id(), 6)
		_draw_stack_slice_range(bag, count, 1, 0, 0, count - 1, feet + forward * rummage.BAG_X * sc.x, sc, facing, step, tint)
	_draw_stack_slice_range(rummage.texture, rummage.LAYERS, 1, 0, cut + 1, rummage.LAYERS - 1, feet, sc, facing, step * rummage.spacing, tint)
	var wrist := rummage.hand
	_char_r_hand_pos = feet + Vector2(wrist.x, wrist.y).rotated(facing) * sc.x + step * wrist.z * rummage.spacing
	if not rummage.item_id.is_empty():
		var count := _world_slices_for(rummage.item_id)
		_draw_stack_slice_range(_world_tex_for(rummage.item_id), count, 1, 0, 0, count - 1, _char_r_hand_pos, sc * 0.65, facing, step * 0.65, tint)

	# Active low-poly thrown item arcs flying out of the character's outstretched sprite-stacked hand!
	for tf in _toss_fx:
		var fa := clampf(float(tf.life) / maxf(0.01, float(tf.max_life)), 0.0, 1.0) * alpha
		var tslices: int = int(tf.slices)
		_draw_stack_slice_range(tf.tex, tslices, 1, 0, 0, tslices - 1, Vector2(tf.pos), Vector2(5.2, 5.2), float(tf.rot), Vector2(0.0, -2.4), Color(1.0, 1.0, 1.0, fa))


func _draw_shaped_rucksack(prog: float, alpha: float) -> void:
	# 18-Layer Slate-Blue Canvas & Warm-Khaki Interior Backpack (matching reference photo!)
	# with 2-stage procedural twin brass zipper open/close animation + mouse-follow 2.5D tilt!
	var bag_c := _bag_rect.get_center()
	var bag_spec := ItemCatalog.spec(current_bag_id())
	var bag_tex: Texture2D = bag_spec.get("ui_open_tex", TEX_UI_BACKPACK_CANVAS_HD)
	var lid_tex: Texture2D = bag_spec.get("ui_lid_tex", TEX_UI_BACKPACK_LID_HD)
	var fit_sc := _bag_rect.size.x / 384.0
	var open_e := clampf(_lid_open_t, 0.0, 1.0)
	var zip_e := clampf(_zip_t, 0.0, 1.0)
	# Crisp TOP-DOWN pseudo-3D perspective (looking straight down into the open soft backpack!)
	var mouth_sy := 1.0
	var bag_sc := Vector2(6.0, 6.0) * fit_sc * (0.86 + 0.14 * clampf(prog, 0.0, 1.12))
	var bag_rot := _bag_tilt.x * 0.045
	var slice_step := Vector2(_bag_tilt.x * 0.72, -0.52 + _bag_tilt.y * 0.55)
	var content_a := clampf((open_e - 0.12) / 0.55, 0.0, 1.0) * alpha

	# Soft single-slice ground shadow beneath the canvas backpack
	_draw_stack_slice_range(bag_tex, 18, 1, 0, 0, 0, bag_c + Vector2(10.0, 16.0), bag_sc, bag_rot, Vector2.ZERO, Color(0.02, 0.03, 0.05, 0.24 * alpha))

	# PASS 1: Beige base, top handle, shoulder strap, warm khaki floor, 3-slot organizer pocket & red tag (layers 0..10)
	_draw_stack_slice_range(bag_tex, 18, 1, 0, 0, 10, bag_c, bag_sc, bag_rot, slice_step, Color(1, 1, 1, alpha))

	# PASS 2: Free-Form 3x HD Pixel-Stacked Physics Items nested INSIDE the warm khaki 3D cavity!
	if content_a > 0.02:
		var pouch_c := _pouch_rect.get_center() + slice_step * 4.0
		var focus := _focused_pouch_index
		for draw_index in pouch_items.size():
			# Draw the focused item last while keeping the pouch physics order intact.
			var it := pouch_items[_focus_draw_index(draw_index, focus, pouch_items.size())]
			var spec: Dictionary = ITEM_SPECS.get(String(it.id), {"hd_scale": 2.4})
			var base_sc := float(spec.hd_scale) * float(it.get("focus_scale", 1.0))
			var sc_vec := Vector2(base_sc * float(it.sx), base_sc * float(it.sy))
			var wp := pouch_c + Vector2(it.pos).rotated(bag_rot)
			# Soft single-slice shadow on the warm khaki cloth floor
			var sh_mid: int = int(it.hd_slices) / 2
			_draw_stack_slice_range(it.hd_tex, int(it.hd_slices), 1, 0, sh_mid, sh_mid, wp + Vector2(3.0, 5.0), sc_vec, float(it.rot) + bag_rot, Vector2.ZERO, Color(0.02, 0.03, 0.05, 0.22 * content_a))
			# Collectible rarity outer glow
			var rar_p := String(spec.get("rarity", ""))
			if rar_p != "":
				_draw_rarity_outer_glow_on(self, it.hd_tex, int(it.hd_slices), wp - Vector2(0.0, float(it.lift_z)), sc_vec, float(it.rot) + bag_rot, rar_p, content_a)
			# Crisp 3x HD pixel-stacked item
			var top_p := wp - Vector2(0.0, float(it.lift_z))
			if String(it.id) == "water":
				var slosh_p := clampf(-Vector2(it.vel).x * 0.004 + float(it.vrot) * 0.08 + sin(_anim_clock * 3.2 + float(it.uid)) * 0.07, -0.60, 0.60)
				_draw_sloshing_water_bottle_on(self, it.hd_tex, int(it.hd_slices), top_p, sc_vec, float(it.rot) + bag_rot, Vector2(0.0, -1.15 * (sc_vec.y / 2.4)), slosh_p, content_a)
			else:
				var it_tint := StackedButtonHelper.consumable_tint(String(it.id), float(it.get("durability", 100.0)))
				it_tint.a = content_a
				_draw_hd_stacked_item_vec(it.hd_tex, int(it.hd_slices), top_p, sc_vec, float(it.rot) + bag_rot, it_tint)
			# Progressive paper-tear visual on partially opened sealed ammo box
			if String(it.id) == "ammo_box" and int(it.get("clicks_left", 3)) < 3:
				var tear_stage := 3 - int(it.clicks_left)
				var lid_p := top_p + Vector2(0.0, -float(int(it.hd_slices) - 1) * 1.15)
				draw_set_transform(lid_p, float(it.rot) + bag_rot, Vector2.ONE)
				var gap_w := 18.0 if tear_stage == 1 else 36.0
				draw_rect(Rect2(-18.0, -14.0, gap_w, 6.0), Color(0.07, 0.06, 0.05, 0.92 * content_a))
				draw_rect(Rect2(-18.0 + gap_w - 4.0, -21.0 - float(tear_stage) * 3.0, 14.0, 9.0), Color(0.86, 0.78, 0.58, content_a))
				draw_rect(Rect2(-16.0 + gap_w - 2.0, -19.0 - float(tear_stage) * 3.0, 10.0, 4.0), Color(0.68, 0.22, 0.18, content_a))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if pouch_items.is_empty():
			var empty_txt := "背囊空空如也 · 可将物品拖入"
			var esz := _font.get_string_size(empty_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			draw_string(_font, pouch_c - Vector2(esz.x * 0.5, -4.0), empty_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.32, 0.28, 0.23, content_a))

	# PASS 3: Outer front canvas lip & warm beige inner piping framing loot in 2.5D (layers 11..17)
	_draw_stack_slice_range(bag_tex, 18, 1, 0, 11, 17, bag_c, bag_sc, bag_rot, slice_step, Color(1, 1, 1, alpha))

	# PASS 4a: Twin brass zipper pulls DRAWN UNDERNEATH the soft canvas lid rim!
	var rim_c := bag_c + slice_step * 17.0
	var base_sc := 6.0 * fit_sc
	var rx := 118.0 * fit_sc
	var ry := 92.0 * fit_sc
	var hinge_y := 18.5 * base_sc
	var a_left := PI * 1.03
	var a_right := -PI * 0.03
	var a_mid := PI * 0.5
	var pull_l_ang := lerpf(a_mid, a_left, zip_e)
	var pull_r_ang := lerpf(a_mid, a_right, zip_e)
	for pang in [pull_l_ang, pull_r_ang]:
		var pu := clampf(absf(cos(pang)), 0.0, 1.0)
		var p_open := clampf(zip_e * (1.0 - 0.62 * pu + 0.62 * zip_e * pu), 0.0, 1.0)
		var p_cos := cos(p_open * PI)
		var p_span := (ry * 1.94) * (p_cos if p_cos >= 0.0 else p_cos * 0.46)
		var pp := rim_c + Vector2(cos(pang) * rx, hinge_y - sin(pang) * p_span).rotated(bag_rot)
		draw_rect(Rect2(pp - Vector2(3.5, 3.5) * fit_sc, Vector2(7.0, 7.0) * fit_sc), Color(0.24, 0.19, 0.10, alpha))
		draw_rect(Rect2(pp - Vector2(2.5, 2.5) * fit_sc, Vector2(5.0, 5.0) * fit_sc), Color(0.92, 0.78, 0.44, alpha))
		draw_rect(Rect2(pp + Vector2(-1.8, 2.2) * fit_sc, Vector2(3.6, 9.0) * fit_sc), Color(0.82, 0.68, 0.34, alpha))

	# PASS 4b: Silky smooth segmented 2.5D Pixel-Stacked Hinged Lid (32 fine 2px strips -> curved U-smile peel!)
	var lsw := 64.0
	var lsh := 64.0
	var strip_w := 2.0
	var num_strips := 32
	var pivot_from_c := 18.5 * base_sc
	for st in num_strips:
		var sx := float(st) * strip_w
		var local_cx := sx + strip_w * 0.5 - 32.0
		var u := clampf(absf((sx + strip_w * 0.5 - 31.5) / 20.5), 0.0, 1.0)
		# Segmented wave peel: center leads cleanly at mid-zip (zero bottom tongue), all strips finish together at 1.0!
		var s_open := clampf(zip_e * (1.0 - 0.62 * u + 0.62 * zip_e * u), 0.0, 1.0)
		var s_cos := cos(s_open * PI)
		if absf(s_cos) <= 0.04:
			continue
		var s_inner := (s_cos < 0.0)
		var lid_row := 1 if s_inner else 0
		var sy_k := absf(s_cos) * (0.46 if s_inner else 1.0)
		var l_sc := Vector2(base_sc, base_sc * sy_k)
		var c_y := (hinge_y - pivot_from_c * sy_k) if not s_inner else (hinge_y + (pivot_from_c * 0.55) * sy_k)
		var l_rot := bag_rot + (PI if s_inner else 0.0)
		var l_pos := rim_c + Vector2(local_cx * base_sc, c_y).rotated(bag_rot)
		var dst := Rect2(-strip_w * 0.5, -lsh * 0.5, strip_w, lsh)
		var step_s := Vector2(_bag_tilt.x * 0.35, -0.45 if not s_inner else 0.35)
		for z in 4:
			var src_x := float(z) * lsw + (lsw - sx - strip_w if s_inner else sx)
			var src := Rect2(src_x, float(lid_row) * lsh, strip_w, lsh)
			draw_set_transform(l_pos + step_s * float(z), l_rot, l_sc)
			draw_texture_rect_region(lid_tex, dst, src, Color(1.0, 1.0, 1.0, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Minimalist Vertical Capacity Bar cleanly docked on the LEFT side of the backpack!
	# Shows live blinking delta segment whenever dragging an item into (+gain) or out of (-loss) the bag.
	if _cap_alpha > 0.05:
		var used := used_capacity() + held_pouch_vol()
		var cap := maxi(1, current_bag_cap())
		var preview_used := used
		var delta_kind := 0  # +1 adding, -1 removing, 0 none
		if not _dragging.is_empty():
			var d_vol := item_effective_vol(String(_dragging.item.id))
			var over_pouch := _pouch_rect.grow(28.0).has_point(_mouse_pos)
			if String(_dragging.source) == "pouch" and not over_pouch:
				preview_used = maxi(0, used - d_vol)
				delta_kind = -1
			elif String(_dragging.source) != "pouch" and over_pouch:
				preview_used = used + d_vol
				delta_kind = 1
		var is_over := (preview_used > cap)
		var is_full := (used >= cap)
		var bar_w := 8.0
		var bar_h := 196.0 * fit_sc
		var bx := _bag_rect.position.x - 16.0
		var by := bag_c.y - bar_h * 0.5 + 8.0 * fit_sc
		var bar_a := (1.0 if delta_kind != 0 else _cap_alpha) * alpha
		var track_r := Rect2(bx, by, bar_w, bar_h)
		draw_rect(track_r, Color(0.06, 0.07, 0.09, 0.78 * bar_a))
		draw_rect(Rect2(bx, by, bar_w, 1.5), Color(0.50, 0.56, 0.62, 0.48 * bar_a))
		draw_rect(Rect2(bx, by + bar_h - 1.5, bar_w, 1.5), Color(0.50, 0.56, 0.62, 0.48 * bar_a))

		var base_val := mini(used, preview_used) if delta_kind == -1 else used
		var base_ratio := clampf(float(base_val) / float(cap), 0.0, 1.0)
		var inner_h := bar_h - 4.0
		var base_fill_h := inner_h * base_ratio
		var base_col := Color(0.78, 0.24, 0.22, 0.90 * bar_a) if is_full else Color(0.76, 0.66, 0.36, 0.92 * bar_a)
		if base_fill_h > 0.5:
			draw_rect(Rect2(bx + 2.0, by + bar_h - 2.0 - base_fill_h, bar_w - 4.0, base_fill_h), base_col)

		# Blinking delta segment (added or removed capacity preview!)
		if delta_kind != 0 and preview_used != used:
			var blink := 0.35 + 0.65 * (0.5 + 0.5 * sin(_anim_clock * 11.0))
			var hi_ratio := clampf(float(maxi(used, preview_used)) / float(cap), 0.0, 1.0)
			var lo_ratio := clampf(float(mini(used, preview_used)) / float(cap), 0.0, 1.0)
			var seg_y := by + bar_h - 2.0 - inner_h * hi_ratio
			var seg_h := maxf(3.0, inner_h * (hi_ratio - lo_ratio))
			var seg_col := Color(0.92, 0.26, 0.24, blink * bar_a) if (is_over or delta_kind == -1) else Color(0.98, 0.86, 0.42, blink * bar_a)
			draw_rect(Rect2(bx + 2.0, seg_y, bar_w - 4.0, seg_h), seg_col)

		var num_txt := ("%d/%d" % [used, cap]) if delta_kind == 0 else ("%d→%d" % [used, preview_used])
		var nsz := _font.get_string_size(num_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
		var num_col := Color(0.95, 0.36, 0.32, bar_a) if (is_over or is_full) else Color(0.86, 0.84, 0.78, bar_a)
		draw_string(_font, Vector2(bx + bar_w * 0.5 - nsz.x * 0.5, by + bar_h + 14.0), num_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, num_col)

		# Minimalist Horizontal Weight Bar directly BELOW the open backpack (NO hard cap!).
		# Smooth asymptotic fill: green -> yellow -> red as total carried weight climbs.
		var kg := float(total_weight_g()) / 1000.0
		var w_ratio := clampf(1.0 - exp(-kg / 12.0), 0.0, 1.0)
		var heat := clampf(kg / 18.0, 0.0, 1.0)
		var w_col := Color(0.30, 0.68, 0.36).lerp(Color(0.88, 0.72, 0.26), clampf(heat * 2.0, 0.0, 1.0)) if heat < 0.5 else Color(0.88, 0.72, 0.26).lerp(Color(0.85, 0.24, 0.22), clampf((heat - 0.5) * 2.0, 0.0, 1.0))
		var wb_w := clampf(_bag_rect.size.x * 0.72, 120.0, 210.0)
		var wb_h := 8.0
		var wb_x := bag_c.x - wb_w * 0.5
		var wb_y := _bag_rect.end.y + 8.0
		var wb_a := _cap_alpha * alpha
		draw_rect(Rect2(wb_x, wb_y, wb_w, wb_h), Color(0.06, 0.07, 0.09, 0.78 * wb_a))
		draw_rect(Rect2(wb_x, wb_y, 1.5, wb_h), Color(0.50, 0.56, 0.62, 0.48 * wb_a))
		draw_rect(Rect2(wb_x + wb_w - 1.5, wb_y, 1.5, wb_h), Color(0.50, 0.56, 0.62, 0.48 * wb_a))
		var wf := (wb_w - 4.0) * w_ratio
		if wf > 0.5:
			draw_rect(Rect2(wb_x + 2.0, wb_y + 2.0, wf, wb_h - 4.0), Color(w_col.r, w_col.g, w_col.b, 0.92 * wb_a))
		var w_txt := "%.1f kg" % kg
		var wsz := _font.get_string_size(w_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
		var w_txt_col := w_col.lightened(0.28)
		w_txt_col.a = wb_a
		draw_string(_font, Vector2(bag_c.x - wsz.x * 0.5, wb_y + wb_h + 13.0), w_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, w_txt_col)


func _draw_revolver_loading_showcase(alpha: float) -> void:
	# CS:GO-style cohesive 3/4 R8 Revolver reload showcase (CassetteDeck-class 84x52 resolution!):
	# - The fluted 6-chamber cylinder stays physically HINGED right beside the open frame window
	#   (never detached across the screen!), unfolding along a short machined steel yoke arc.
	# - Perspective tilt shifts the gun & cylinder smoothly into rear 3/4 reload view.
	# - Larger rounded copper-jacketed / 3-tone brass .38 rounds press straight into the bores.
	var it := clampf(_rev_inspect_t, 0.0, 1.18)
	var ct := clampf(_cyl_swing_t, 0.0, 1.22)
	var c_norm := clampf(ct, 0.0, 1.0)
	var c_ease := c_norm * c_norm * (3.0 - 2.0 * c_norm)
	var show_a := clampf(it * 1.35, 0.0, 1.0) * alpha

	# Dock on the left side matching CassetteDeck's clean showcase footprint!
	var vp := get_viewport_rect().size
	var rev_base := Vector2(vp.x * (0.205 if not active_container.is_empty() else 0.315), vp.y * 0.62 + (1.0 - minf(1.0, it)) * 38.0)
	var tilt := _bag_tilt
	var kick_off := Vector2(_rev_kick * 5.0, -absf(_rev_kick) * 2.5)
	var rev_pos := rev_base + kick_off + Vector2(tilt.x * 5.0, tilt.y * 3.0)

	# Cohesive 1-piece frame scale & subtle CS:GO inspect roll/perspective turn
	var frame_sc := (2.45 + _rev_kick * 0.06) * clampf(0.65 + 0.35 * minf(1.0, it), 0.0, 1.15)
	var frame_rot := -0.05 - 0.14 * c_ease + _rev_kick * 0.028 + tilt.x * 0.032
	var frame_step := Vector2(tilt.x * 0.65 - 0.42 * c_ease, -0.58 - tilt.y * 0.22) * (frame_sc / 2.4)

	# Hinged yoke/crane sits right beneath the front edge of the cylinder window!
	var yoke_pt := rev_pos + Vector2(18.0, 22.0).rotated(frame_rot)
	var cyl_closed := rev_pos + Vector2(1.0, -18.0).rotated(frame_rot)
	# Short hinged swing — keeps cylinder snug against the LEFT side of the frame recoil shield!
	var cyl_open := rev_pos + Vector2(-48.0, -4.0).rotated(frame_rot) + Vector2(tilt.x * 4.0, tilt.y * 2.5)
	var arc_pop := Vector2(-sin(c_norm * PI) * 8.0, sin(c_norm * PI) * 12.0)
	var cyl_pos := cyl_closed.lerp(cyl_open, c_ease) + arc_pop

	var cyl_base_sc := (1.88 + _rev_kick * 0.05) * clampf(0.76 + 0.24 * c_norm, 0.0, 1.15)
	# Smooth pseudo-3D unfolding from edge-on inside the window (0.34) to full rear 3/4 view (1.0)
	var cyl_sc := Vector2(cyl_base_sc * lerpf(0.34, 1.0, c_ease), cyl_base_sc)
	var cyl_step := Vector2(tilt.x * 0.42 - (1.0 - c_ease) * 1.1, -0.72 - tilt.y * 0.18) * (cyl_base_sc / 1.9)
	_rev_showcase_rect = Rect2(cyl_pos.x - 56.0, rev_pos.y - 82.0, 250.0, 168.0)

	# Soft grounded shadow under the unified revolver assembly
	draw_circle(rev_pos + Vector2(-10.0, 42.0), 82.0, Color(0.01, 0.02, 0.03, 0.28 * show_a))

	# 1. Magnified brushed-stainless R8 frame (84x52, 12 slices, hollow cylinder window!)
	var frame_tex: Texture2D = ItemCatalog.TEX_UI_R8_FRAME_HD
	_draw_stack_slice_range(frame_tex, 12, 1, 0, 0, 11, rev_pos + Vector2(6.0, 12.0), Vector2(frame_sc, frame_sc), frame_rot, frame_step, Color(0.01, 0.02, 0.03, 0.36 * show_a))
	_draw_stack_slice_range(frame_tex, 12, 1, 0, 0, 11, rev_pos, Vector2(frame_sc, frame_sc), frame_rot, frame_step, Color(1.0, 1.0, 1.0, show_a))

	# Subtle brushed stainless sheen sweeping along the barrel during inspect swing
	if c_norm > 0.05 and c_norm < 0.95:
		var sheen_x := lerpf(-68.0, 82.0, c_ease)
		draw_line(rev_pos + Vector2(sheen_x - 14.0, -48.0), rev_pos + Vector2(sheen_x + 14.0, 18.0), Color(1.0, 1.0, 1.0, sin(c_norm * PI) * 0.24 * show_a), 5.0)

	# 2. Thick machined stainless yoke/crane arm joining cylinder RIGHT TO the frame hinge!
	if c_norm > 0.03:
		var crane_a := show_a * clampf(c_norm * 2.0, 0.0, 1.0)
		var elbow := yoke_pt.lerp(cyl_pos, 0.45) + Vector2(0.0, 14.0 * c_ease)
		draw_line(yoke_pt, elbow, Color(0.18, 0.20, 0.24, crane_a), 14.0)
		draw_line(elbow, cyl_pos, Color(0.18, 0.20, 0.24, crane_a), 12.0)
		draw_line(yoke_pt, elbow, Color(0.68, 0.72, 0.76, crane_a), 8.0)
		draw_line(elbow, cyl_pos, Color(0.72, 0.76, 0.80, crane_a), 6.5)
		draw_line(yoke_pt, elbow, Color(0.92, 0.94, 0.97, crane_a * 0.8), 2.2)

	# 3. Fluted stainless 6-chamber cylinder (48x48, 10 slices) snugly swung out to the LEFT!
	if c_norm > 0.02:
		var c_tex: Texture2D = ItemCatalog.TEX_UI_R8_CYLINDER_HD
		_draw_stack_slice_range(c_tex, 10, 1, 0, 0, 9, cyl_pos + Vector2(4.0, 8.0), cyl_sc, _cyl_rot_cur, cyl_step, Color(0.01, 0.02, 0.03, 0.36 * show_a))
		_draw_stack_slice_range(c_tex, 10, 1, 0, 0, 9, cyl_pos, cyl_sc, _cyl_rot_cur, cyl_step, Color(1.0, 1.0, 1.0, show_a))

		var top_c := cyl_pos + cyl_step * 9.0
		var ch_orbit := 12.8 * cyl_base_sc
		var ch_r := 4.9 * cyl_base_sc
		var hovering_drop := (not _dragging.is_empty()) and (String(_dragging.item.id) == "ammo") and _rev_showcase_rect.grow(16.0).has_point(_mouse_pos)
		var next_bore_pos := top_c + Vector2(0.0, -ch_orbit)
		for i in 6:
			var ang := _cyl_rot_cur - PI * 0.5 + float(i) * (TAU / 6.0)
			var cp := top_c + Vector2(cos(ang) * ch_orbit * lerpf(0.34, 1.0, c_ease), sin(ang) * ch_orbit)
			var bore_sc := Vector2(lerpf(0.34, 1.0, c_ease), 1.0)
			draw_set_transform(cp, 0.0, bore_sc)
			draw_circle(Vector2.ZERO, ch_r, Color(0.06, 0.07, 0.09, show_a))
			if i < revolver_ammo:
				# Realistic brass cartridge rim + shiny silver primer (Photo 1!)
				draw_circle(Vector2.ZERO, ch_r * 0.90, Color(0.60, 0.46, 0.14, show_a))
				draw_circle(Vector2.ZERO, ch_r * 0.80, Color(0.90, 0.76, 0.28, show_a))
				draw_arc(Vector2.ZERO, ch_r * 0.64, -2.4, -0.4, 10, Color(1.0, 0.94, 0.68, show_a * 0.9), 1.3)
				draw_circle(Vector2.ZERO, ch_r * 0.36, Color(0.56, 0.60, 0.66, show_a))
				draw_circle(Vector2(-ch_r * 0.08, -ch_r * 0.08), ch_r * 0.23, Color(0.92, 0.95, 0.98, show_a))
			else:
				var is_next := (i == revolver_ammo)
				if is_next:
					next_bore_pos = cp
				var ring_c := Color(0.98, 0.82, 0.34, show_a) if (is_next and hovering_drop) else Color(0.28, 0.32, 0.38, show_a)
				draw_arc(Vector2.ZERO, ch_r * 0.78, 0.0, TAU, 16, ring_c, 2.2 if (is_next and hovering_drop) else 1.2)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Forward-extending stainless ejector rod emerging from the cylinder star hub (Photo 2!)
		var rod_tip := top_c + Vector2(-24.0, -28.0) * c_ease
		draw_line(top_c, rod_tip, Color(0.22, 0.24, 0.28, show_a * c_ease), 5.0)
		draw_line(top_c, rod_tip, Color(0.86, 0.90, 0.93, show_a * c_ease), 2.4)
		draw_circle(rod_tip, 2.8, Color(0.95, 0.97, 0.99, show_a * c_ease))

		# Large, unmistakable rounded metallic .38 bullet guide & axial press-in animation!
		var ammo_tex: Texture2D = ItemCatalog.hd_tex("ammo")
		var ammo_slices: int = ItemCatalog.hd_slices("ammo", 10)
		if hovering_drop and revolver_ammo < revolver_max and _insert_bullet_t <= 0.01:
			var bob := sin(_anim_clock * 7.0) * 3.0
			_draw_hd_stacked_item(ammo_tex, ammo_slices, next_bore_pos + Vector2(-10.0, -28.0 + bob), 2.85, -0.22, Color(1.0, 0.98, 0.88, 0.72 * show_a))

		if _insert_bullet_t > 0.01:
			var press_p := 1.0 - clampf(_insert_bullet_t, 0.0, 1.0)
			if press_p < 0.78:
				var slide_t := press_p / 0.78
				var ease_in := slide_t * slide_t * (3.0 - 2.0 * slide_t)
				var start_off := Vector2(-14.0, -40.0)
				var b_pos := next_bore_pos + start_off.lerp(Vector2.ZERO, ease_in)
				var b_sc := lerpf(3.25, 1.45, ease_in)
				var b_rot := lerpf(-0.26, 0.0, ease_in)
				var b_alpha := show_a * (1.0 - maxf(0.0, (ease_in - 0.72) / 0.28))
				_draw_hd_stacked_item(ammo_tex, ammo_slices, b_pos, b_sc, b_rot, Color(1.0, 1.0, 1.0, b_alpha))
			else:
				var flash_t := (press_p - 0.78) / 0.22
				draw_arc(next_bore_pos, ch_r * (0.9 + flash_t * 0.95), 0.0, TAU, 18, Color(0.98, 0.88, 0.48, (1.0 - flash_t) * show_a), 2.4)

		# Live chamber count readout beneath the unified cylinder
		var cnt_txt := "%d / %d" % [revolver_ammo, revolver_max] if revolver_ammo < revolver_max else "已满 6 / 6"
		var csz := _font.get_string_size(cnt_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
		var cnt_col := Color(0.94, 0.82, 0.46, show_a) if revolver_ammo < revolver_max else Color(0.46, 0.84, 0.56, show_a)
		draw_string(_font, Vector2(cyl_pos.x - csz.x * 0.5 - 6.0, cyl_pos.y + 82.0), cnt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, cnt_col)


func _draw_flashlight_loading_showcase(alpha: float) -> void:
	# Unified Side-View Magnified 3x HD Flashlight + Unscrewing Left Tail-Cap Battery Bay!
	var it := clampf(_fl_inspect_t, 0.0, 1.18)
	var ct := clampf(_fl_cap_t, 0.0, 1.22)
	var show_a := clampf(it * 1.35, 0.0, 1.0) * alpha
	# Dock snugly at the lower-left edge of the open backpack (close to bag cavity, never covering bottom-left character!)
	var fl_c := Vector2(_bag_rect.position.x + 68.0, _bag_rect.end.y - 82.0 + (1.0 - minf(1.0, it)) * 32.0)
	var kick_off := Vector2(_fl_kick * 5.0, -absf(_fl_kick) * 2.5)
	var fl_pos := fl_c + kick_off
	var fl_sc := (4.20 + _fl_kick * 0.10) * clampf(0.55 + 0.45 * it, 0.0, 1.2)
	var cap_pos := fl_pos + Vector2(-82.0 * ct, 4.0 * ct)
	_fl_showcase_rect = Rect2(cap_pos.x - 38.0, fl_pos.y - 68.0, 232.0, 142.0)

	# 1. Dark recessed cylindrical battery bay exposed at the left tail of the flashlight!
	var hovering_drop := (not _dragging.is_empty()) and (String(_dragging.item.id) == "battery") and _fl_showcase_rect.grow(16.0).has_point(_mouse_pos)
	if ct > 0.05:
		var bay_r := Rect2(fl_pos.x - 86.0, fl_pos.y - 26.0, 56.0, 34.0)
		draw_rect(bay_r, Color(0.08, 0.10, 0.12, 0.94 * show_a))
		draw_rect(bay_r, Color(0.42, 0.86, 0.56, show_a) if hovering_drop else Color(0.32, 0.36, 0.44, show_a), false, 2.0)
		# Brass contact spring inside the battery tube
		draw_line(Vector2(bay_r.end.x - 6.0, bay_r.get_center().y - 6.0), Vector2(bay_r.end.x - 16.0, bay_r.get_center().y + 6.0), Color(0.84, 0.68, 0.30, show_a), 2.0)

	# 2. Silky battery slide-in animation!
	if _insert_bat_t > 0.01:
		var bat_p := fl_pos + Vector2(-74.0 - _insert_bat_t * 36.0, -6.0)
		_draw_hd_stacked_item(WorldData.TEX_UI_BATTERY_HD, 10, bat_p, 2.2, PI * 0.5, Color(1.0, 1.0, 1.0, show_a))

	# 3. Magnified 3x HD Side-View Tactical Flashlight (10-layer pixel-stacked!)
	_draw_hd_stacked_item(WorldData.TEX_UI_FLASHLIGHT_HD, 10, fl_pos + Vector2(8.0, 14.0), fl_sc, 0.0, Color(0.01, 0.02, 0.03, 0.44 * show_a))
	_draw_hd_stacked_item(WorldData.TEX_UI_FLASHLIGHT_HD, 10, fl_pos, fl_sc, _fl_kick * 0.025, Color(1.0, 1.0, 1.0, show_a))

	# 4. Unscrewed knurled aluminum tail-cap floating cleanly to the LEFT!
	if ct > 0.05:
		var cap_r := Rect2(cap_pos.x - 14.0, cap_pos.y - 28.0, 22.0, 38.0)
		draw_rect(Rect2(cap_r.position + Vector2(4, 6), cap_r.size), Color(0.01, 0.02, 0.03, 0.42 * show_a))
		draw_rect(cap_r, Color(0.24, 0.28, 0.34, show_a))
		draw_rect(Rect2(cap_r.end.x - 6.0, cap_r.position.y + 4.0, 6.0, cap_r.size.y - 8.0), Color(0.56, 0.62, 0.70, show_a))

	# 5. Phone-style battery charge readout beneath the flashlight showcase!
	var bw := 68.0
	var bh := 22.0
	var bx := fl_pos.x - bw * 0.5
	var by := fl_pos.y + 42.0
	draw_rect(Rect2(bx, by, bw, bh), Color(0.18, 0.21, 0.26, 0.94 * show_a))
	draw_rect(Rect2(bx + bw, by + 6.0, 5.0, bh - 12.0), Color(0.36, 0.40, 0.48, show_a))
	draw_rect(Rect2(bx + 3.0, by + 3.0, bw - 6.0, bh - 6.0), Color(0.06, 0.08, 0.10, 0.96 * show_a))
	if fl_has_battery and fl_battery_pct > 0.0:
		var fc := Color(0.30, 0.84, 0.46, show_a) if fl_battery_pct > 40.0 else (Color(0.94, 0.70, 0.24, show_a) if fl_battery_pct > 15.0 else Color(0.88, 0.18, 0.20, show_a))
		draw_rect(Rect2(bx + 4.0, by + 4.0, (bw - 8.0) * (fl_battery_pct / 100.0), bh - 8.0), fc)
	var btxt := "%d%%" % int(ceil(fl_battery_pct)) if fl_has_battery else "未装电池"
	var bsz := _font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	draw_string(_font, Vector2(fl_pos.x - bsz.x * 0.5, by + bh + 16.0), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.90, 0.92, 0.94, show_a))


func _draw_stack_slice_range(tex: Texture2D, total_slices: int, rows: int, row: int, s_from: int, s_to: int, pos: Vector2, sc: Vector2, rot: float, step_vec: Vector2, mod: Color) -> void:
	_draw_stack_slice_range_on(self, tex, total_slices, rows, row, s_from, s_to, pos, sc, rot, step_vec, mod)


func _draw_stack_slice_range_on(cv: CanvasItem, tex: Texture2D, total_slices: int, rows: int, row: int, s_from: int, s_to: int, pos: Vector2, sc: Vector2, rot: float, step_vec: Vector2, mod: Color) -> void:
	UiStackDraw.draw_slices(cv, tex, total_slices, rows, row, s_from, s_to, pos, sc, rot, step_vec, mod)


func _draw_hd_stacked_item(tex: Texture2D, slices: int, pos: Vector2, px_scale: float, rot: float, mod: Color) -> void:
	_draw_hd_stacked_item_vec_on(self, tex, slices, pos, Vector2(px_scale, px_scale), rot, mod)


func _draw_hd_stacked_item_vec(tex: Texture2D, slices: int, pos: Vector2, sc: Vector2, rot: float, mod: Color) -> void:
	_draw_hd_stacked_item_vec_on(self, tex, slices, pos, sc, rot, mod)


func _draw_hd_stacked_item_vec_on(cv: CanvasItem, tex: Texture2D, slices: int, pos: Vector2, sc: Vector2, rot: float, mod: Color) -> void:
	var step := 1.15 * (sc.y / 2.4)
	UiStackDraw.draw_slices(cv, tex, slices, 1, 0, 0, slices - 1, pos, sc, rot, Vector2(0.0, -step), mod)


func _draw_sloshing_water_bottle_on(cv: CanvasItem, tex: Texture2D, slices: int, pos: Vector2, sc: Vector2, rot: float, step_vec: Vector2, slosh: float, alpha: float) -> void:
	# High-performance 3-pass translucent PET bottle with LIVE sloshing water inside!
	var mid := slices / 2
	_draw_stack_slice_range_on(cv, tex, slices, 1, 0, 0, mid - 1, pos, sc, rot, step_vec, Color(1.0, 1.0, 1.0, alpha))

	# Middle pass: Lightweight 5-point translucent sloshing liquid polygon inside the bottle cavity
	var mid_p := pos + step_vec * float(mid)
	cv.draw_set_transform(mid_p, rot, sc)
	var x0 := -4.2
	var x1 := 4.2
	var y_bot := 8.6
	var y_top := -3.6
	var base_y := 0.2  # ~70% full translucent water
	var tilt := sin(slosh - rot * 0.45) * 2.8
	var wave := sin(_anim_clock * 5.2 + pos.x * 0.08) * 0.45
	var y_l := clampf(base_y - tilt + wave, y_top, y_bot - 1.0)
	var y_m := clampf(base_y - wave * 0.6, y_top, y_bot - 1.0)
	var y_r := clampf(base_y + tilt + wave, y_top, y_bot - 1.0)
	var liq := PackedVector2Array([
		Vector2(x0, y_l), Vector2(0.0, y_m), Vector2(x1, y_r),
		Vector2(x1, y_bot), Vector2(x0, y_bot),
	])
	cv.draw_colored_polygon(liq, Color(0.18, 0.66, 0.92, 0.56 * alpha))
	cv.draw_polyline(PackedVector2Array([Vector2(x0, y_l), Vector2(0.0, y_m), Vector2(x1, y_r)]), Color(0.76, 0.95, 1.0, 0.82 * alpha), 0.75)
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Front translucent specular PET wall & label
	_draw_stack_slice_range_on(cv, tex, slices, 1, 0, mid, slices - 1, pos, sc, rot, step_vec, Color(1.0, 1.0, 1.0, alpha))


func _tick_container_search_and_physics(dt: float) -> void:
	var zones: Array = active_container.get("zones", [])
	for zi in zones.size():
		var z: Dictionary = zones[zi]
		var st := String(z.state)
		if st == "searching":
			z.search_t = float(z.search_t) + dt
			z.shake = maxf(float(z.get("shake", 0.0)) - dt * 8.0, 1.35)
			if float(z.search_t) >= float(z.search_dur):
				z.state = "revealed"
				z.reveal_anim = 1.0
				z.shake = 6.5
				_container_shake = 4.2
				# Pop newly revealed items with crisp Q-elastic bounce!
				for cit in z.items:
					cit.sx = 1.32
					cit.sy = 0.72
					cit.vsx = -2.8
					cit.vsy = 2.8
					cit.vel = Vector2(randf_range(-28.0, 28.0), randf_range(-22.0, 22.0))
				if zi < _container_zone_rects.size():
					var zc := _container_zone_rects[zi].get_center()
					_spawn_bag_sparks(zc, 12, Color("8ed2f2"), 145.0)
					_spawn_bag_sparks(zc, 6, Color("f6d468"), 110.0)
					var is_sc_r := (_cont_max_scroll.length_squared() > 4.0)
					var cont_rot := _container_tilt.x * (0.022 if is_sc_r else 0.055)
					for cit in z.items:
						var iid_r := String(cit.id)
						var rar_r := String(cit.get("rarity_override", ITEM_SPECS.get(iid_r, {}).get("rarity", "")))
						if rar_r != "" and WorldData.RARITY_DEFS.has(rar_r):
							# Keep collectible anchored cleanly at its exact reveal spot (no random slide drift!)
							cit.vel = Vector2.ZERO
							var wp_r := zc + Vector2(cit.pos).rotated(cont_rot)
							_spawn_loot_reveal(cit, wp_r, rar_r, zi)
				_char_vbounce += 4.2
				container_zone_revealed.emit()
				SearchableContainer.ensure_active_zone_searching(active_container)
		else:
			z.shake = maxf(0.0, float(z.get("shake", 0.0)) - dt * 18.0)
			if st == "revealed":
				z.reveal_anim = maxf(0.0, float(z.get("reveal_anim", 0.0)) - dt * 3.8)

		# Full Backpack-parity free-form physics inside revealed container zones:
		# - Dragging an item over a revealed shelf shoves neighbors with velocity impulses, spin & Q-elastic squash!
		# - 3-pass elastic chain-reaction domino collisions + elastic shelf wall bounce!
		if String(z.state) == "revealed":
			var z_items: Array = z.items
			var lim_x := 36.0
			var lim_y := 38.0
			var z_rect := Rect2()
			var z_center := Vector2.ZERO
			if zi < _container_zone_rects.size():
				z_rect = _container_zone_rects[zi]
				z_center = z_rect.get_center()
				lim_x = maxf(14.0, z_rect.size.x * 0.5 - 20.0)
				lim_y = maxf(14.0, z_rect.size.y * 0.5 - 20.0)

			# 1. Dragging shove / rummaging impulse inside this revealed compartment!
			if not _dragging.is_empty() and z_rect.size.x > 1.0 and z_rect.grow(20.0).has_point(_mouse_pos):
				var dit: Dictionary = _dragging.item
				var is_sc_p := (_cont_max_scroll.length_squared() > 4.0)
				var c_rot := _container_tilt.x * (0.022 if is_sc_p else 0.055)
				var drag_local := (_mouse_pos - z_center).rotated(-c_rot)
				var dr: float = float(dit.get("radius", 22.0)) * 0.88
				for other in z_items:
					if _is_item_revealing(other):
						continue
					var o_spec: Dictionary = ITEM_SPECS.get(String(other.id), {"radius": 22.0})
					var o_rad: float = float(o_spec.get("radius", 22.0)) * 0.85
					var diff: Vector2 = Vector2(other.pos) - drag_local
					var min_d := dr + o_rad
					var d2 := diff.length_squared()
					if d2 < min_d * min_d:
						var dist := sqrt(maxf(0.01, d2))
						var n := diff / dist if dist > 0.1 else Vector2.RIGHT.rotated(randf_range(-PI, PI))
						var pen := min_d - dist
						other.pos = Vector2(other.pos) + n * (pen * 0.55)
						var kick := n * (pen * 7.5) + _drag_vel * 0.28
						other.vel = Vector2(other.get("vel", Vector2.ZERO)) + kick.limit_length(340.0) * dt * 14.0
						other.vrot = clampf(float(other.get("vrot", 0.0)) + (n.x * _drag_vel.y - n.y * _drag_vel.x) * 0.008, -10.0, 10.0)
						if pen > 4.0:
							other.vsx = float(other.get("vsx", 0.0)) + 3.2
							other.vsy = float(other.get("vsy", 0.0)) - 3.2
							_char_vbounce += 1.4

			# 2. Integrate item motion + Q-elastic squash-stretch springs
			for cit in z_items:
				if _is_item_revealing(cit):
					continue
				cit.pos = Vector2(cit.pos) + Vector2(cit.get("vel", Vector2.ZERO)) * dt
				cit.vel = Vector2(cit.get("vel", Vector2.ZERO)) * exp(-dt * 5.8)
				cit.rot = wrapf(float(cit.get("rot", 0.0)) + float(cit.get("vrot", 0.0)) * dt, -PI, PI)
				cit.vrot = float(cit.get("vrot", 0.0)) * exp(-dt * 5.2)
				var sx := float(cit.get("sx", 1.0))
				var sy := float(cit.get("sy", 1.0))
				var vsx := float(cit.get("vsx", 0.0)) + ((1.0 - sx) * 280.0 - float(cit.get("vsx", 0.0)) * 12.5) * dt
				var vsy := float(cit.get("vsy", 0.0)) + ((1.0 - sy) * 280.0 - float(cit.get("vsy", 0.0)) * 12.5) * dt
				cit.vsx = vsx
				cit.vsy = vsy
				cit.sx = clampf(sx + vsx * dt, 0.70, 1.38)
				cit.sy = clampf(sy + vsy * dt, 0.70, 1.38)

			# 3. 3-pass pair-wise elastic chain-reaction domino collisions (identical to backpack!)
			var nz := z_items.size()
			for _pass in 3:
				for a_i in nz:
					var a: Dictionary = z_items[a_i]
					if _is_item_revealing(a):
						continue
					var ra := float(ITEM_SPECS.get(String(a.id), {}).get("radius", 22.0))
					for b_i in range(a_i + 1, nz):
						var b: Dictionary = z_items[b_i]
						if _is_item_revealing(b):
							continue
						var rb := float(ITEM_SPECS.get(String(b.id), {}).get("radius", 22.0))
						var diff: Vector2 = Vector2(b.pos) - Vector2(a.pos)
						var min_d := (ra + rb) * 0.78
						var d2 := diff.length_squared()
						if d2 < min_d * min_d:
							var dist := sqrt(maxf(0.01, d2))
							var n := diff / dist if dist > 0.1 else Vector2(cos(float(a_i * 3 + b_i)), sin(float(a_i * 3 + b_i)))
							var overlap := min_d - dist
							a.pos = Vector2(a.pos) - n * (overlap * 0.5)
							b.pos = Vector2(b.pos) + n * (overlap * 0.5)
							var rel_v := Vector2(b.get("vel", Vector2.ZERO)) - Vector2(a.get("vel", Vector2.ZERO))
							var vn := rel_v.dot(n)
							if vn < 0.0:
								var imp := -(1.0 + 0.68) * vn * 0.52
								a.vel = Vector2(a.get("vel", Vector2.ZERO)) - n * imp
								b.vel = Vector2(b.get("vel", Vector2.ZERO)) + n * imp
								if absf(vn) > 32.0:
									var sq := clampf(absf(vn) * 0.025, 1.2, 4.8)
									a.vsx = float(a.get("vsx", 0.0)) + sq
									a.vsy = float(a.get("vsy", 0.0)) - sq
									b.vsx = float(b.get("vsx", 0.0)) + sq
									b.vsy = float(b.get("vsy", 0.0)) - sq
									a.vrot = float(a.get("vrot", 0.0)) + randf_range(-2.2, 2.2)
									b.vrot = float(b.get("vrot", 0.0)) + randf_range(-2.2, 2.2)

				# 4. Elastic rectangular shelf wall bounce (identical feel to backpack walls!)
				for cit in z_items:
					if _is_item_revealing(cit):
						continue
					var cp: Vector2 = cit.pos
					var cv: Vector2 = Vector2(cit.get("vel", Vector2.ZERO))
					if cp.x < -lim_x:
						cp.x = -lim_x
						if cv.x < 0.0:
							if absf(cv.x) > 32.0:
								cit.vsx = float(cit.get("vsx", 0.0)) - 2.4
								cit.vsy = float(cit.get("vsy", 0.0)) + 2.4
							cv.x = -cv.x * 0.55
					elif cp.x > lim_x:
						cp.x = lim_x
						if cv.x > 0.0:
							if absf(cv.x) > 32.0:
								cit.vsx = float(cit.get("vsx", 0.0)) - 2.4
								cit.vsy = float(cit.get("vsy", 0.0)) + 2.4
							cv.x = -cv.x * 0.55
					if cp.y < -lim_y:
						cp.y = -lim_y
						if cv.y < 0.0:
							if absf(cv.y) > 32.0:
								cit.vsx = float(cit.get("vsx", 0.0)) + 2.4
								cit.vsy = float(cit.get("vsy", 0.0)) - 2.4
							cv.y = -cv.y * 0.55
					elif cp.y > lim_y:
						cp.y = lim_y
						if cv.y > 0.0:
							if absf(cv.y) > 32.0:
								cit.vsx = float(cit.get("vsx", 0.0)) + 2.4
								cit.vsy = float(cit.get("vsy", 0.0)) - 2.4
							cv.y = -cv.y * 0.55
					cit.pos = cp
					cit.vel = cv


func _trigger_nav_btn_juice(dir_key: String, btn_center: Vector2) -> void:
	if _nav_btn_state.has(dir_key):
		var st: Dictionary = _nav_btn_state[dir_key]
		st.press = 1.0
		st.vpress = -4.5
	_container_shake = maxf(_container_shake, 2.4)
	_char_vbounce += 2.8
	_spawn_bag_sparks(btn_center, 10, Color("f6d468"), 145.0)
	_spawn_bag_sparks(btn_center, 5, Color("98d8f6"), 115.0)
	box_tapped.emit(true)


func _try_click_cont_nav(screen_pos: Vector2) -> bool:
	if active_container.is_empty() or _cont_nav_rects.is_empty():
		return false
	var step_y := maxf(180.0, _container_rect.size.y * 0.85)
	var step_x := maxf(180.0, _container_rect.size.x * 0.85)
	if _cont_nav_rects.has("down") and (_cont_nav_rects["down"] as Rect2).has_point(screen_pos):
		_cont_scroll_goal.y = minf(_cont_max_scroll.y, _cont_scroll_goal.y + step_y)
		if _cont_max_scroll.y - _cont_scroll_goal.y < 60.0:
			_cont_scroll_goal.y = _cont_max_scroll.y
		_trigger_nav_btn_juice("down", (_cont_nav_rects["down"] as Rect2).get_center())
		return true
	if _cont_nav_rects.has("up") and (_cont_nav_rects["up"] as Rect2).has_point(screen_pos):
		_cont_scroll_goal.y = maxf(0.0, _cont_scroll_goal.y - step_y)
		if _cont_scroll_goal.y < 60.0:
			_cont_scroll_goal.y = 0.0
		_trigger_nav_btn_juice("up", (_cont_nav_rects["up"] as Rect2).get_center())
		return true
	if _cont_nav_rects.has("right") and (_cont_nav_rects["right"] as Rect2).has_point(screen_pos):
		_cont_scroll_goal.x = minf(_cont_max_scroll.x, _cont_scroll_goal.x + step_x)
		if _cont_max_scroll.x - _cont_scroll_goal.x < 60.0:
			_cont_scroll_goal.x = _cont_max_scroll.x
		_trigger_nav_btn_juice("right", (_cont_nav_rects["right"] as Rect2).get_center())
		return true
	if _cont_nav_rects.has("left") and (_cont_nav_rects["left"] as Rect2).has_point(screen_pos):
		_cont_scroll_goal.x = maxf(0.0, _cont_scroll_goal.x - step_x)
		if _cont_scroll_goal.x < 60.0:
			_cont_scroll_goal.x = 0.0
		_trigger_nav_btn_juice("left", (_cont_nav_rects["left"] as Rect2).get_center())
		return true
	return false


func _find_container_zone_at(screen_pos: Vector2) -> int:
	if not _container_rect.grow(10.0).has_point(screen_pos):
		return -1
	for zi in _container_zone_rects.size():
		if _container_zone_rects[zi].grow(4.0).has_point(screen_pos):
			return zi
	return -1


func _try_click_container_door(screen_pos: Vector2) -> bool:
	if active_container.is_empty():
		return false
	var zi := _find_container_zone_at(screen_pos)
	if zi < 0:
		return false
	var zones: Array = active_container.get("zones", [])
	if zi >= zones.size():
		return false
	var z: Dictionary = zones[zi]
	if String(z.state) == "covered":
		z.state = "searching"
		z.search_t = 0.0
		z.shake = 5.0
		_container_shake = 2.8
		_char_vbounce += 3.2
		box_tapped.emit(true)
		return true
	return false


func _find_container_item_at(screen_pos: Vector2) -> Dictionary:
	if not _container_rect.grow(10.0).has_point(screen_pos):
		return {}
	var zones: Array = active_container.get("zones", [])
	for zi in range(zones.size()):
		if zi >= _container_zone_rects.size():
			continue
		var z: Dictionary = zones[zi]
		if String(z.state) != "revealed":
			continue
		var zc := _container_zone_rects[zi].get_center()
		var z_items: Array = z.items
		for ii in range(z_items.size() - 1, -1, -1):
			var cit: Dictionary = z_items[ii]
			if _is_item_revealing(cit):
				continue
			var spec: Dictionary = ITEM_SPECS.get(String(cit.id), {"radius": 24.0})
			var ipos := zc + Vector2(cit.pos)
			if ipos.distance_to(screen_pos) <= float(spec.radius) * 1.15:
				return {"zone_idx": zi, "item_idx": ii}
	return {}


func _draw_container_panel_on(cv: CanvasItem, prog: float, alpha: float) -> void:
	var ctex: Texture2D = active_container.ui_tex
	var total_slices: int = int(active_container.ui_slices)
	var back_end: int = int(active_container.ui_back_end)
	var front_start: int = int(active_container.ui_front_start)
	var sw := float(ctex.get_width()) / float(total_slices)
	var sh := float(ctex.get_height())
	var open_sc := 0.86 + 0.14 * clampf(prog, 0.0, 1.12)
	var sc_val := _cont_scale_val * open_sc
	var cont_sc := Vector2(sc_val, sc_val)
	var is_scroll_cont := (_cont_max_scroll.length_squared() > 4.0)
	var cont_rot := _container_tilt.x * (0.022 if is_scroll_cont else 0.055)
	var slice_step := Vector2(_container_tilt.x * 1.05, -1.9 + _container_tilt.y * 0.72)
	var shake_off := Vector2(sin(_anim_clock * 46.0), cos(_anim_clock * 38.0)) * (_container_shake * 0.65)
	var cont_c := _container_rect.position - _cont_scroll + _cont_full_size * 0.5 + shake_off
	var content_a := clampf((prog - 0.25) / 0.45, 0.0, 1.0) * alpha

	# Compute live zone screen rects aligned to the recessed interior shelf plane (slice ~5)
	var zones: Array = active_container.get("zones", [])
	_container_zone_rects.clear()
	var shelf_origin := cont_c + slice_step * 5.0 - Vector2(sw * sc_val * 0.5, sh * sc_val * 0.5)
	for zi in zones.size():
		var nr: Rect2 = zones[zi].norm_rect
		var zr := Rect2(
			shelf_origin.x + nr.position.x * sw * sc_val,
			shelf_origin.y + nr.position.y * sh * sc_val,
			nr.size.x * sw * sc_val,
			nr.size.y * sh * sc_val
		)
		_container_zone_rects.append(zr)

	# PASS 0: Soft single-slice ground drop shadow beneath the 3x HD container
	_draw_stack_slice_range_on(cv, ctex, total_slices, 1, 0, 0, 0, cont_c + Vector2(10.0, 16.0), cont_sc, cont_rot, Vector2.ZERO, Color(0.02, 0.03, 0.05, 0.24 * alpha))

	# PASS 1: Deep cold backplate, cabinet sides & internal shelves (slices 0..back_end)
	_draw_stack_slice_range_on(cv, ctex, total_slices, 1, 0, 0, back_end, cont_c, cont_sc, cont_rot, slice_step, Color(1, 1, 1, alpha))

	# PASS 2: 3x HD Sprite-Stacked items nested INSIDE each REVEALED compartment!
	if content_a > 0.02:
		var hov_zone := _find_container_zone_at(_mouse_pos)
		for zi in zones.size():
			var z: Dictionary = zones[zi]
			if String(z.state) != "revealed":
				continue
			var zr: Rect2 = _container_zone_rects[zi]
			var zc := zr.get_center()
			if not _dragging.is_empty() and hov_zone == zi:
				cv.draw_rect(zr.grow(-2.0), Color(0.42, 0.78, 0.94, 0.14 * content_a))
				cv.draw_rect(zr.grow(-2.0), Color(0.56, 0.86, 0.98, 0.48 * content_a), false, 2.0)

			var z_items: Array = z.items
			var focus := _focused_container_item(zi)
			for draw_index in z_items.size():
				var cit: Dictionary = z_items[_focus_draw_index(draw_index, focus, z_items.size())]
				if _is_item_revealing(cit):
					continue
				var iid := String(cit.id)
				var spec: Dictionary = ITEM_SPECS.get(iid, {"hd_scale": 2.2, "hd_slices": 10})
				var base_sc := float(spec.hd_scale) * CONTAINER_ITEM_SCALE * float(cit.get("focus_scale", 1.0))
				var sc_vec := Vector2(base_sc * float(cit.get("sx", 1.0)), base_sc * float(cit.get("sy", 1.0)))
				var htex := _hd_tex_for(iid, _world_tex_for(iid))
				var hslices := int(spec.hd_slices)
				var wp := zc + Vector2(cit.pos).rotated(cont_rot)
				var sh_mid: int = hslices / 2
				_draw_stack_slice_range_on(cv, htex, hslices, 1, 0, sh_mid, sh_mid, wp + Vector2(3.0, 5.0), sc_vec, float(cit.get("rot", 0.0)) + cont_rot, Vector2.ZERO, Color(0.02, 0.03, 0.05, 0.22 * content_a))
				var rar_c := String(spec.get("rarity", ""))
				if rar_c != "":
					_draw_rarity_outer_glow_on(cv, htex, hslices, wp, sc_vec, float(cit.get("rot", 0.0)) + cont_rot, rar_c, content_a)
				if iid == "water":
					var slosh_c := clampf(-Vector2(cit.get("vel", Vector2.ZERO)).x * 0.004 + _container_tilt.x * 0.25 + sin(_anim_clock * 3.0 + wp.x * 0.05) * 0.06, -0.55, 0.55)
					_draw_sloshing_water_bottle_on(cv, htex, hslices, wp, sc_vec, float(cit.get("rot", 0.0)) + cont_rot, Vector2(0.0, -1.15 * (sc_vec.y / 2.4)), slosh_c, content_a)
				else:
					var cit_tint := StackedButtonHelper.consumable_tint(iid, float(cit.get("durability", 100.0)))
					cit_tint.a = content_a
					_draw_hd_stacked_item_vec_on(cv, htex, hslices, wp, sc_vec, float(cit.get("rot", 0.0)) + cont_rot, cit_tint)
				var cnt := int(cit.get("count", 1))
				if cnt > 1:
					var btxt := "×%d" % cnt
					var bsz := _font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
					var br := Rect2(wp.x + 8.0, wp.y + 4.0, bsz.x + 6.0, 14.0)
					cv.draw_rect(br, Color(0.06, 0.08, 0.12, 0.86 * content_a))
					cv.draw_rect(Rect2(br.position.x, br.position.y, br.size.x, 1.5), Color(0.62, 0.84, 0.96, 0.85 * content_a))
					cv.draw_string(_font, br.position + Vector2(3.0, 11.0), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.97, 1.0, content_a))

	# PASS 3: Front beveled rim, rubber gasket, hinges & top header fascia (slices front_start..end)
	_draw_stack_slice_range_on(cv, ctex, total_slices, 1, 0, front_start, total_slices - 1, cont_c, cont_sc, cont_rot, slice_step, Color(1, 1, 1, alpha))

	# PASS 4: Diegetic Door Covers matching the exact container material on "covered", "searching", and popping-open zones!
	if content_a > 0.02:
		var cover_style := String(active_container.get("cover_style", "frosted_glass"))
		if cover_style == "none":
			return
		var front_off := slice_step * float(total_slices - 6)
		for zi in zones.size():
			var z: Dictionary = zones[zi]
			var st := String(z.state)
			var rev_anim := float(z.get("reveal_anim", 0.0))
			if st == "revealed" and rev_anim <= 0.01:
				continue
			var base_zr: Rect2 = _container_zone_rects[zi]
			var z_shake := Vector2(sin(_anim_clock * 34.0 + float(zi)), cos(_anim_clock * 29.0 + float(zi))) * float(z.get("shake", 0.0))
			var zr := Rect2(base_zr.position + front_off + z_shake, base_zr.size)
			var cover_a := content_a if st != "revealed" else content_a * rev_anim
			if st == "revealed":
				zr.position.y -= (1.0 - rev_anim) * 14.0
				zr = zr.grow((1.0 - rev_anim) * 5.0)

			if cover_style == "rv_cream_door":
				cv.draw_rect(zr, Color(0.73, 0.71, 0.65, 0.98 * cover_a))
				cv.draw_rect(zr.grow(-3.0), Color(0.88, 0.85, 0.79, 0.98 * cover_a))
				cv.draw_rect(Rect2(zr.position.x, zr.position.y, zr.size.x, 3.0), Color(0.95, 0.93, 0.88, 0.92 * cover_a))
				cv.draw_rect(Rect2(zr.position.x, zr.position.y, 3.0, zr.size.y), Color(0.92, 0.90, 0.84, 0.86 * cover_a))
				cv.draw_rect(Rect2(zr.position.x, zr.end.y - 3.0, zr.size.x, 3.0), Color(0.56, 0.54, 0.49, 0.92 * cover_a))
				var hx := zr.position.x + 8.0
				var hh := minf(34.0, zr.size.y * 0.44)
				cv.draw_rect(Rect2(hx, zr.get_center().y - hh * 0.5, 4.0, hh), Color(0.45, 0.47, 0.50, 0.92 * cover_a))
				cv.draw_rect(Rect2(hx, zr.get_center().y - hh * 0.5, 2.5, hh), Color(0.78, 0.81, 0.85, 0.95 * cover_a))
			elif cover_style == "rv_wood_door":
				cv.draw_rect(zr, Color(0.37, 0.27, 0.17, 0.98 * cover_a))
				cv.draw_rect(zr.grow(-3.0), Color(0.58, 0.44, 0.29, 0.98 * cover_a))
				cv.draw_rect(zr.grow(-8.0), Color(0.50, 0.37, 0.24, 0.95 * cover_a))
				cv.draw_rect(Rect2(zr.position.x, zr.position.y, zr.size.x, 3.0), Color(0.69, 0.54, 0.37, 0.86 * cover_a))
				cv.draw_rect(Rect2(zr.position.x, zr.end.y - 3.0, zr.size.x, 3.0), Color(0.28, 0.20, 0.12, 0.92 * cover_a))
				var hx := (zr.end.x - 11.0) if (zi % 2 == 0) else (zr.position.x + 7.0)
				cv.draw_rect(Rect2(hx, zr.get_center().y - 10.0, 4.0, 20.0), Color(0.83, 0.71, 0.38, 0.95 * cover_a))
			else:
				cv.draw_rect(zr, Color(0.14, 0.19, 0.25, 0.96 * cover_a))
				cv.draw_rect(zr.grow(-3.0), Color(0.20, 0.28, 0.36, 0.95 * cover_a))
				cv.draw_rect(Rect2(zr.position.x, zr.position.y, zr.size.x, 3.0), Color(0.46, 0.58, 0.68, 0.85 * cover_a))
				cv.draw_rect(Rect2(zr.position.x, zr.position.y, 3.0, zr.size.y), Color(0.38, 0.48, 0.58, 0.78 * cover_a))
				cv.draw_rect(Rect2(zr.position.x, zr.end.y - 3.0, zr.size.x, 3.0), Color(0.08, 0.11, 0.15, 0.90 * cover_a))
				for k in 3:
					var sx0 := zr.position.x + 12.0 + float(k) * 26.0
					var sy0 := zr.position.y + 10.0
					cv.draw_line(Vector2(sx0, sy0), Vector2(sx0 - 8.0, sy0 + 22.0), Color(0.56, 0.74, 0.86, 0.24 * cover_a), 3.0)
				var hx := (zr.end.x - 10.0) if (zi % 2 == 0) else (zr.position.x + 7.0)
				cv.draw_rect(Rect2(hx, zr.get_center().y - 14.0, 3.0, 28.0), Color(0.68, 0.76, 0.84, 0.85 * cover_a))

			var zc := zr.get_center()
			if st == "searching":
				var prog_z := clampf(float(z.search_t) / maxf(0.1, float(z.search_dur)), 0.0, 1.0)
				var scan_y := zr.position.y + 6.0 + fmod(_anim_clock * 64.0, maxf(10.0, zr.size.y - 12.0))
				cv.draw_rect(Rect2(zr.position.x + 4.0, scan_y, zr.size.x - 8.0, 3.0), Color(0.95, 0.80, 0.36, 0.36 * cover_a))
				var rr := 20.0
				cv.draw_circle(zc, rr + 3.0, Color(0.06, 0.08, 0.12, 0.72 * cover_a))
				cv.draw_arc(zc, rr, 0.0, TAU, 32, Color(0.12, 0.15, 0.20, 0.88 * cover_a), 3.8)
				cv.draw_arc(zc, rr, -PI * 0.5, -PI * 0.5 + TAU * prog_z, 32, Color(0.95, 0.78, 0.32, 0.96 * cover_a), 3.2)
				var orb := Vector2(cos(_anim_clock * 5.6) * 2.4, sin(_anim_clock * 5.6) * 2.4)
				var mc := zc + orb + Vector2(-2.0, -2.0)
				cv.draw_arc(mc, 6.0, 0.0, TAU, 18, Color(0.94, 0.96, 1.0, 0.94 * cover_a), 2.0)
				cv.draw_line(mc + Vector2(4.2, 4.2), mc + Vector2(9.0, 9.0), Color(0.94, 0.82, 0.44, 0.96 * cover_a), 2.4)
				cv.draw_rect(zr.grow(-1.0), Color(0.95, 0.78, 0.32, (0.45 + 0.30 * sin(_anim_clock * 9.0)) * cover_a), false, 2.0)
			elif st == "covered":
				var is_hov_door := (zi == _find_container_zone_at(_mouse_pos))
				if bool(active_container.get("click_to_open", false)):
					if is_hov_door:
						cv.draw_rect(zr.grow(-1.0), Color(0.96, 0.82, 0.42, 0.88 * cover_a), false, 2.0)
				else:
					cv.draw_arc(zc, 11.0, 0.0, TAU, 18, Color(0.46, 0.58, 0.68, 0.42 * cover_a), 1.8)
					cv.draw_circle(zc, 3.0, Color(0.56, 0.68, 0.78, 0.50 * cover_a))


func _draw_container_nav_and_title(cv: CanvasItem, _prog: float, alpha: float) -> void:
	_cont_nav_rects.clear()
	if String(active_container.get("type", "")) == "merchant_suitcase":
		return
	var vr := _container_rect
	# Container name & progress readout positioned cleanly above/below the viewport
	var zones: Array = active_container.get("zones", [])
	var rev_cnt := 0
	for z in zones:
		if String(z.state) == "revealed":
			rev_cnt += 1
	var status_str := "已搜完" if rev_cnt >= zones.size() else "已打开 %d/%d" % [rev_cnt, zones.size()]
	var title_txt := "%s · %s" % [String(active_container.name), status_str]
	var tsz := _font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	var tx := vr.get_center().x - tsz.x * 0.5
	var ty := (vr.position.y - 12.0) if _cont_max_scroll.y > 4.0 else (vr.end.y + 14.0)
	cv.draw_string(_font, Vector2(tx + 1.0, ty + 1.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.04, 0.05, 0.07, 0.9 * alpha))
	cv.draw_string(_font, Vector2(tx, ty), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.88, 0.92, 0.96, alpha))


func _draw_stacked_nav_btn(cv: CanvasItem, r: Rect2, dir_key: String, row_idx: int, alpha: float, pulse: float) -> void:
	var st: Dictionary = _nav_btn_state.get(dir_key, {"press": 0.0, "hover": 0.0})
	var press := float(st.press)
	var hov := float(st.hover)
	var btn_tex: Texture2D = WorldData.TEX_UI_NAV_BTN
	var c := r.get_center() + Vector2(0.0, 5.0)
	var base_sc := Vector2(3.15, 3.15)
	var cap_sc := base_sc * Vector2(1.0 + hov * 0.06 + press * 0.12, 1.0 + hov * 0.05 - press * 0.14)
	var tilt_x := _container_tilt.x * 0.55

	# Soft single-slice shadow under the mechanical switch base
	_draw_stack_slice_range_on(cv, btn_tex, 8, 4, row_idx, 0, 0, c + Vector2(3.0, 6.0), base_sc, 0.0, Vector2.ZERO, Color(0.02, 0.03, 0.05, 0.24 * alpha))

	# Fixed mechanical switch collar (slices 0..2)
	var base_step := Vector2(tilt_x, -2.0)
	_draw_stack_slice_range_on(cv, btn_tex, 8, 4, row_idx, 0, 2, c, base_sc, 0.0, base_step, Color(1.0, 1.0, 1.0, alpha))

	# Tactile spring-loaded keycap (slices 3..7): lifts subtly on hover, plunges physically into collar on click!
	var travel := clampf(1.0 + hov * 0.32 - press * 0.78, 0.18, 1.45)
	var cap_base_pos := c + base_step * (2.2 + (1.0 - press) * 0.8 + hov * 1.1)
	var cap_step := Vector2(tilt_x, -2.1 * travel)
	var glow := 1.0 + hov * 0.16 + maxf(0.0, press) * 0.25 + pulse * 0.04
	var cap_mod := Color(glow, glow * (1.0 + hov * 0.02), glow * (1.0 - hov * 0.03), alpha)
	_draw_stack_slice_range_on(cv, btn_tex, 8, 4, row_idx, 3, 7, cap_base_pos - cap_step * 3.0, cap_sc, 0.0, cap_step, cap_mod)


func _open_item_context_menu(it: Dictionary, click_pos: Vector2) -> void:
	var iid := String(it.get("id", ""))
	if iid == "":
		_ctx_menu.clear()
		return
	var spec: Dictionary = ITEM_SPECS.get(iid, {})
	var actions: Array[Dictionary] = []
	if bool(spec.get("usable", false)):
		actions.append({"id": "use", "label": String(spec.get("use_label", "使用")), "rect": Rect2()})
	if bool(spec.get("inspectable", spec.get("has_fake", false))):
		actions.append({"id": "inspect", "label": "鉴定", "rect": Rect2()})
	if actions.is_empty():
		_ctx_menu.clear()
		return

	var vp := get_viewport_rect().size
	var menu_w := 146.0
	var header_h := 28.0
	var btn_h := 44.0
	var menu_h := header_h + float(actions.size()) * (btn_h + 6.0) + 10.0
	var mx := clampf(click_pos.x + 12.0, 12.0, vp.x - menu_w - 12.0)
	var my := clampf(click_pos.y - 10.0, 12.0, vp.y - menu_h - 12.0)
	for i in actions.size():
		var bx := mx + 9.0
		var by := my + header_h + 4.0 + float(i) * (btn_h + 6.0)
		actions[i].rect = Rect2(bx, by, menu_w - 18.0, btn_h)

	_ctx_menu = {
		"rect": Rect2(mx, my, menu_w, menu_h),
		"item_id": iid,
		"item_name": String(spec.get("name", it.get("name", iid))),
		"rarity": String(spec.get("rarity", "")),
		"is_fake": bool(it.get("is_fake", false)),
		"base_value": int(spec.get("base_value", 0)),
		"actions": actions,
	}


func _try_click_context_menu(pos: Vector2) -> bool:
	if _ctx_menu.is_empty():
		return false
	var actions: Array = _ctx_menu.get("actions", [])
	for act in actions:
		var r: Rect2 = act.rect
		if r.has_point(pos):
			var act_id := String(act.id)
			var iid := String(_ctx_menu.item_id)
			var info := _ctx_menu.duplicate(true)
			_ctx_menu.clear()
			if act_id == "use":
				item_used.emit(iid)
			elif act_id == "inspect":
				item_inspect_requested.emit(info)
			return true
	return false


func _ensure_glow_radial_tex() -> ImageTexture:
	if _glow_radial_tex != null:
		return _glow_radial_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in sz:
		var dy := (float(y) - half) / half
		for x in sz:
			var dx := (float(x) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := 0.0
			if d < 1.0:
				var u := 1.0 - d
				# Smooth cubic-Gaussian falloff -> silky gradient with zero hard rings
				a = u * u * (3.0 - 2.0 * u) * exp(-d * d * 2.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_glow_radial_tex = ImageTexture.create_from_image(img)
	return _glow_radial_tex


func _draw_rarity_outer_glow_on(cv: CanvasItem, tex: Texture2D, slices: int, pos: Vector2, sc_vec: Vector2, rot: float, rarity: String, alpha: float) -> void:
	if not WorldData.RARITY_DEFS.has(rarity):
		return
	var rdef: Dictionary = WorldData.RARITY_DEFS[rarity]
	var gcol: Color = rdef.col
	var step := Vector2(0.0, -1.15 * (sc_vec.y / 2.4))

	# 1. Soft background radial gradient outer glow + subtle flowing-light shimmer (3 lightweight quads!)
	var gtex := _ensure_glow_radial_tex()
	var center := pos + step * float(slices) * 0.45
	var fw := float(tex.get_width()) / float(max(1, slices))
	var fh := float(tex.get_height())
	var base_r := maxf(fw * sc_vec.x, fh * sc_vec.y) * 0.94
	var phase := (pos.x * 0.021 + pos.y * 0.017) + rot * 1.7
	var t := _anim_clock
	var breath := 0.94 + 0.06 * sin(t * 2.0 + phase)

	var glow_r := base_r * 1.22 * breath
	var bg_col := Color(gcol.r * 1.08, gcol.g * 1.08, gcol.b * 1.08, 0.48 * alpha)
	cv.draw_texture_rect(gtex, Rect2(center - Vector2(glow_r, glow_r), Vector2(glow_r * 2.0, glow_r * 2.0)), false, bg_col)

	# Subtle orbiting flowing-light wisps (轻微流光)
	var a1 := t * 1.35 + phase
	var w1_pos := center + Vector2(cos(a1) * base_r * 0.34, sin(a1) * base_r * 0.24)
	var w1_rx := base_r * 0.72
	var w1_ry := base_r * 0.32
	var w1_col := gcol.lightened(0.42)
	w1_col.a = (0.24 + 0.08 * sin(t * 2.8 + phase)) * alpha
	cv.draw_set_transform(w1_pos, a1 + PI * 0.5, Vector2.ONE)
	cv.draw_texture_rect(gtex, Rect2(-w1_rx, -w1_ry, w1_rx * 2.0, w1_ry * 2.0), false, w1_col)

	var a2 := -t * 0.95 + phase + 2.1
	var w2_pos := center + Vector2(cos(a2) * base_r * 0.28, sin(a2) * base_r * 0.20)
	var w2_rx := base_r * 0.54
	var w2_ry := base_r * 0.24
	var w2_col := gcol.lightened(0.62)
	w2_col.a = (0.17 + 0.06 * cos(t * 2.3 + phase)) * alpha
	cv.draw_set_transform(w2_pos, a2 + PI * 0.5, Vector2.ONE)
	cv.draw_texture_rect(gtex, Rect2(-w2_rx, -w2_ry, w2_rx * 2.0, w2_ry * 2.0), false, w2_col)
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. Constant screen-pixel silhouette outer outline (fixed ~3px thickness regardless of item size!)
	var rim_col := Color(gcol.r * 1.15, gcol.g * 1.15, gcol.b * 1.15, 0.76 * alpha)
	const OUTLINE_PAD_PX := 6.0  # 3px on each side
	var out_sc := Vector2(
		sc_vec.x * (1.0 + OUTLINE_PAD_PX / maxf(16.0, fw * sc_vec.x)),
		sc_vec.y * (1.0 + OUTLINE_PAD_PX / maxf(16.0, fh * sc_vec.y))
	)
	_draw_stack_slice_range_on(cv, tex, slices, 1, 0, 0, slices - 1, pos, out_sc, rot, step, rim_col)


func _draw_context_menu_on(cv: CanvasItem) -> void:
	if _ctx_menu.is_empty():
		return
	var mr: Rect2 = _ctx_menu.rect
	var rar := String(_ctx_menu.get("rarity", ""))
	var accent := Color(0.76, 0.66, 0.36, 0.95)
	var title_txt := String(_ctx_menu.item_name)
	if rar != "" and WorldData.RARITY_DEFS.has(rar):
		var rdef: Dictionary = WorldData.RARITY_DEFS[rar]
		accent = Color(rdef.col.r, rdef.col.g, rdef.col.b, 0.98)
		title_txt = "[%s] %s" % [String(rdef.label), title_txt]

	# Soft drop shadow + 3-layer dark-steel pixel menu chassis
	cv.draw_rect(Rect2(mr.position + Vector2(4.0, 6.0), mr.size), Color(0.01, 0.02, 0.03, 0.48))
	for l in 3:
		var lr := Rect2(mr.position + Vector2(0.0, -float(l) * 1.8), mr.size)
		var f := float(l) / 2.0
		var bg := Color(0.09, 0.11, 0.15).lerp(Color(0.16, 0.19, 0.24), f)
		bg.a = 0.95
		cv.draw_rect(lr, bg)
	var top_r := Rect2(mr.position + Vector2(0.0, -3.6), mr.size)
	cv.draw_rect(top_r, Color(0.42, 0.48, 0.56, 0.78), false, 1.5)
	cv.draw_rect(Rect2(top_r.position.x, top_r.position.y, top_r.size.x, 3.0), accent)

	var tsz := _font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
	cv.draw_string(_font, Vector2(top_r.get_center().x - tsz.x * 0.5, top_r.position.y + 18.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, accent if rar != "" else Color(0.94, 0.95, 0.97))

	var actions: Array = _ctx_menu.get("actions", [])
	for act in actions:
		var ar: Rect2 = act.rect
		var hov := ar.has_point(_mouse_pos)
		StackedButtonHelper.draw_button(cv, _font, ar, String(act.label), {"hover": 1.0 if hov else 0.0, "press": 0.0}, true, accent, 1.0)


func _is_item_revealing(cit: Dictionary) -> bool:
	for rev in _loot_reveals:
		if rev.get("cit") == cit:
			return true
	return false


func _spawn_loot_reveal(cit: Dictionary, screen_pos: Vector2, rarity: String, zone_idx: int = -1) -> void:
	var iid := String(cit.get("id", "moutai"))
	var spec: Dictionary = ITEM_SPECS.get(iid, {"hd_scale": 2.4, "hd_slices": 15, "name": iid})
	var rdef: Dictionary = WorldData.RARITY_DEFS.get(rarity, WorldData.RARITY_DEFS["green"])
	var col: Color = rdef.col

	# Progressive 5-tier dopamine specs: green/blue (clean & snappy) < purple < gold < RED (ultimate spectacle!)
	var dur := 0.62
	var peak_sc := 1.48
	var spins := 1.0
	var rays := 0
	var rings := 1
	var spark_n := 12
	var shake := 2.0
	var spotlight := 0.0
	match rarity:
		"green", "blue":
			dur = 0.62; peak_sc = 1.48; spins = 1.0; rays = 0; rings = 1; spark_n = 12; shake = 2.0; spotlight = 0.0
		"purple":
			dur = 0.94; peak_sc = 1.78; spins = 1.5; rays = 6; rings = 2; spark_n = 22; shake = 4.5; spotlight = 0.18
		"gold":
			dur = 1.32; peak_sc = 2.15; spins = 2.0; rays = 10; rings = 3; spark_n = 36; shake = 7.5; spotlight = 0.34
		"red":
			dur = 1.78; peak_sc = 2.58; spins = 2.5; rays = 14; rings = 4; spark_n = 54; shake = 11.5; spotlight = 0.56

	_container_shake = maxf(_container_shake, shake)
	_char_vbounce += shake * 0.75

	var burst_pts: Array[Dictionary] = []
	for i in spark_n:
		var ang := (float(i) / float(maxi(1, spark_n))) * TAU + randf_range(-0.18, 0.18)
		var spd := randf_range(95.0, 220.0 + shake * 18.0)
		var scol := col
		if rarity == "red":
			if i % 3 == 0:
				scol = Color(1.0, 0.84, 0.30)
			elif i % 5 == 0:
				scol = Color(1.0, 0.96, 0.92)
		elif rarity == "gold" and i % 3 == 0:
			scol = Color(1.0, 0.96, 0.80)
		elif rarity == "purple" and i % 3 == 0:
			scol = Color(0.95, 0.78, 1.0)
		burst_pts.append({
			"pos": screen_pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"size": randf_range(2.6, 5.4 if rarity in ["gold", "red"] else 3.8),
			"col": scol,
			"diamond": (rarity in ["gold", "red"] and i % 2 == 0),
			"life": randf_range(dur * 0.52, dur * 0.96),
			"max_life": dur * 0.96,
		})

	_loot_reveals.append({
		"cit": cit,
		"zone_idx": zone_idx,
		"pos": screen_pos,
		"tex": _hd_tex_for(iid, _world_tex_for(iid)),
		"slices": int(spec.get("hd_slices", 15)),
		"base_sc": float(spec.get("hd_scale", 2.4)) * CONTAINER_ITEM_SCALE,
		"rarity": rarity,
		"col": col,
		"glow": rdef.glow,
		"t": 0.0,
		"dur": dur,
		"peak_sc": peak_sc,
		"spins": spins,
		"rays": rays,
		"rings": rings,
		"spotlight": spotlight,
		"sparks": burst_pts,
	})
	collectible_revealed.emit(rarity)


func _tick_loot_reveals(dt: float) -> void:
	for i in range(_loot_reveals.size() - 1, -1, -1):
		var rev: Dictionary = _loot_reveals[i]
		rev.t = float(rev.t) + dt
		var spks: Array = rev.sparks
		for j in range(spks.size() - 1, -1, -1):
			var sk: Dictionary = spks[j]
			sk.life = float(sk.life) - dt
			if float(sk.life) <= 0.0:
				spks.remove_at(j)
			else:
				sk.pos = Vector2(sk.pos) + Vector2(sk.vel) * dt
				sk.vel = Vector2(sk.vel) * exp(-dt * 3.4) + Vector2(0.0, 48.0 * dt)
		# Trigger ONE-SHOT brand-new gleam seamlessly as the item settles (u >= 0.80, zero dead pause!)
		var rev_u := float(rev.t) / maxf(0.05, float(rev.dur))
		if rev_u >= 0.80 and not bool(rev.get("gleam_triggered", false)):
			rev["gleam_triggered"] = true
			var rar := String(rev.get("rarity", ""))
			if WorldData.RARITY_DEFS.has(rar):
				_spawn_fresh_gleam(rev)
		if float(rev.t) >= float(rev.dur):
			_loot_reveals.remove_at(i)

	# Tick one-shot brand-new gleam effects
	for i in range(_fresh_gleams.size() - 1, -1, -1):
		var gl: Dictionary = _fresh_gleams[i]
		gl.t = float(gl.t) + dt
		var alive := float(gl.t) < float(gl.dur)
		# Stop cleanly if the player already picked up the item from the shelf
		var zi: int = int(gl.get("zone_idx", -1))
		var cit_ref = gl.get("cit", null)
		if alive and not active_container.is_empty() and zi >= 0 and cit_ref is Dictionary:
			var zones: Array = active_container.get("zones", [])
			if zi < zones.size() and not zones[zi].items.has(cit_ref):
				alive = false
		if not alive:
			_fresh_gleams.remove_at(i)


func _spawn_fresh_gleam(rev: Dictionary) -> void:
	var rar := String(rev.get("rarity", "green"))
	# Snappy, clean 5-tier progression (refined & uncluttered, vivid rarity-colored stars!)
	var dur := 0.42
	var star_n := 1
	var mote_n := 0
	var sweep_n := 0
	var ring_n := 0
	var bloom_r := 26.0
	var bloom_a := 0.22
	var star_min := 8.0
	var star_max := 10.0
	var star_step := 0.08
	var hero_cross := false
	match rar:
		"green":
			dur = 0.42; star_n = 1; mote_n = 0; sweep_n = 0; ring_n = 0
			bloom_r = 26.0; bloom_a = 0.22; star_min = 8.0; star_max = 10.0; star_step = 0.08
		"blue":
			dur = 0.54; star_n = 1; mote_n = 1; sweep_n = 1; ring_n = 0
			bloom_r = 32.0; bloom_a = 0.30; star_min = 10.0; star_max = 12.5; star_step = 0.08
		"purple":
			dur = 0.66; star_n = 2; mote_n = 2; sweep_n = 1; ring_n = 0
			bloom_r = 38.0; bloom_a = 0.38; star_min = 11.0; star_max = 14.5; star_step = 0.09
		"gold":
			dur = 0.80; star_n = 3; mote_n = 3; sweep_n = 1; ring_n = 1
			bloom_r = 48.0; bloom_a = 0.50; star_min = 12.5; star_max = 18.0; star_step = 0.08
		"red":
			dur = 0.98; star_n = 4; mote_n = 5; sweep_n = 2; ring_n = 1
			bloom_r = 58.0; bloom_a = 0.62; star_min = 14.0; star_max = 21.5; star_step = 0.075
			hero_cross = true

	var stars: Array[Dictionary] = []
	var offsets := [
		Vector2(-19.0, -21.0), Vector2(21.0, -13.0), Vector2(-15.0, 14.0),
		Vector2(18.0, 15.0),
	]
	for k in star_n:
		var base_off: Vector2 = offsets[k % offsets.size()] + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0))
		var is_lead := (k == 0 and star_n >= 2)
		stars.append({
			"off": base_off,
			"delay": float(k) * star_step,
			"dur": 0.42 if is_lead else 0.36,
			"size": randf_range(lerpf(star_min, star_max, 0.55), star_max) if is_lead else randf_range(star_min, lerpf(star_min, star_max, 0.72)),
			"rot0": randf_range(-0.30, 0.30),
		})
	var motes: Array[Dictionary] = []
	for m in mote_n:
		motes.append({
			"off": Vector2(randf_range(-22.0, 22.0), randf_range(-16.0, 14.0)),
			"rise": randf_range(14.0, 26.0),
			"drift": randf_range(-10.0, 10.0),
			"delay": randf_range(0.02, dur * 0.32),
			"size": randf_range(2.2, 3.5 if rar == "red" else 2.9),
		})
	_fresh_gleams.append({
		"cit": rev.get("cit", null),
		"zone_idx": int(rev.get("zone_idx", -1)),
		"pos": Vector2(rev.get("pos", Vector2.ZERO)),
		"rarity": rar,
		"col": Color(rev.get("col", Color(1.0, 0.85, 0.30))),
		"t": 0.0,
		"dur": dur,
		"bloom_r": bloom_r,
		"bloom_a": bloom_a,
		"sweep_n": sweep_n,
		"ring_n": ring_n,
		"hero_cross": hero_cross,
		"stars": stars,
		"motes": motes,
	})


func _draw_star4_glint(cv: CanvasItem, center: Vector2, rad: float, rot: float, outer_col: Color, core_col: Color) -> void:
	if rad <= 0.5:
		return
	var pts := PackedVector2Array()
	var inner := rad * 0.22
	for i in 8:
		var ang := rot + float(i) * (PI * 0.25)
		var r := rad if (i % 2 == 0) else inner
		pts.append(center + Vector2(cos(ang), sin(ang)) * r)
	cv.draw_colored_polygon(pts, outer_col)
	# Compact bright pinpoint core so the star's rarity hue stays super vivid & recognizable!
	var cpts := PackedVector2Array()
	var cr := rad * 0.36
	var ci := cr * 0.26
	for i in 8:
		var ang := rot + float(i) * (PI * 0.25)
		var r := cr if (i % 2 == 0) else ci
		cpts.append(center + Vector2(cos(ang), sin(ang)) * r)
	cv.draw_colored_polygon(cpts, core_col)


func _draw_fresh_gleams_on(cv: CanvasItem) -> void:
	var is_sc := (_cont_max_scroll.length_squared() > 4.0)
	var cont_rot := _container_tilt.x * (0.022 if is_sc else 0.055)
	var gtex := _ensure_glow_radial_tex()

	for gl in _fresh_gleams:
		var t := float(gl.t)
		var dur := maxf(0.1, float(gl.dur))
		var u := clampf(t / dur, 0.0, 1.0)
		var c: Vector2 = Vector2(gl.pos)
		var zi: int = int(gl.get("zone_idx", -1))
		var cit_ref = gl.get("cit", null)
		if zi >= 0 and zi < _container_zone_rects.size() and cit_ref is Dictionary:
			c = _container_zone_rects[zi].get_center() + Vector2(cit_ref.pos).rotated(cont_rot)
		var center := c + Vector2(0.0, -8.0)
		var rar := String(gl.rarity)
		# True saturated rarity colors so Green=绿星, Blue=蓝星, Purple=紫星, Gold=金星, Red=红星!
		var star_col := Color(gl.col)
		var core_col := star_col.lightened(0.72)

		# 1. Soft radiant rarity bloom (u = 0..0.44)
		if u < 0.44:
			var bu := u / 0.44
			var ba := sin(bu * PI) * float(gl.bloom_a)
			var br := lerpf(float(gl.bloom_r) * 0.55, float(gl.bloom_r), 1.0 - pow(1.0 - bu, 2.0))
			cv.draw_texture_rect(gtex, Rect2(center - Vector2(br, br), Vector2(br * 2.0, br * 2.0)), false, Color(star_col.r, star_col.g, star_col.b, ba))

		# 2. Single crisp expanding rarity ring (Gold / RED only)
		var ring_n: int = int(gl.ring_n)
		for rk in ring_n:
			var ru := clampf(u / 0.54, 0.0, 1.0)
			if ru <= 0.0 or ru >= 1.0:
				continue
			var ease_r := 1.0 - pow(1.0 - ru, 2.5)
			var rad := lerpf(12.0, 52.0 if rar == "red" else 42.0, ease_r)
			cv.draw_arc(center, rad, 0.0, TAU, 32, Color(star_col.r, star_col.g, star_col.b, (1.0 - ru) * 0.78), lerpf(2.5 if rar == "red" else 2.0, 0.8, ru))

		# 3. Immediate diagonal metallic sheen sweep (0 Green, 1 Blue/Purple/Gold, 2 crossing RED!)
		var sweep_n: int = int(gl.sweep_n)
		for sw in sweep_n:
			var s_start := 0.0 if sw == 0 else 0.22
			var s_len := 0.46
			if u < s_start or u > s_start + s_len:
				continue
			var su := (u - s_start) / s_len
			var sa := sin(su * PI)
			var sweep_d := lerpf(-32.0, 32.0, su)
			var sweep_ang := -0.58 if sw == 0 else 0.58
			var dir := Vector2(cos(sweep_ang), sin(sweep_ang))
			var sp := center + dir * sweep_d
			var sw_strength := 0.55 if rar == "blue" else (0.74 if rar == "purple" else (0.88 if rar == "gold" else 1.0))
			var half_l := 25.0 if rar == "blue" else (29.0 if rar == "purple" else (33.0 if rar == "gold" else 38.0))
			var half_w := 7.0 if rar == "blue" else (8.5 if rar == "purple" else (10.5 if rar == "gold" else 12.5))
			cv.draw_set_transform(sp, sweep_ang + PI * 0.5, Vector2.ONE)
			cv.draw_texture_rect(gtex, Rect2(-half_l, -half_w, half_l * 2.0, half_w * 2.0), false, Color(star_col.r, star_col.g, star_col.b, sa * 0.68 * sw_strength))
			cv.draw_texture_rect(gtex, Rect2(-half_l * 0.78, -half_w * 0.38, half_l * 1.56, half_w * 0.76), false, Color(core_col.r, core_col.g, core_col.b, sa * 0.94 * sw_strength))
			cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 4. Hero center crimson star-flare for RED only (u = 0.02..0.54)
		if bool(gl.hero_cross) and u >= 0.02 and u <= 0.54:
			var hu := (u - 0.02) / 0.52
			var henv := sin(pow(hu, 0.70) * PI)
			_draw_star4_glint(
				cv, center, 28.0 * henv, 0.18 + hu * 0.42,
				Color(star_col.r, star_col.g, star_col.b, henv * 0.92),
				Color(1.0, 0.94, 0.90, henv * 0.98)
			)

		# 5. Staggered vivid rarity-colored 4-point stars (绿星 / 蓝星 / 紫星 / 金星 / 红星)
		for st in gl.stars:
			var st_u := (t - float(st.delay)) / maxf(0.05, float(st.dur))
			if st_u <= 0.0 or st_u >= 1.0:
				continue
			var env := sin(pow(st_u, 0.72) * PI)
			var rad := float(st.size) * env
			var sp: Vector2 = center + Vector2(st.off)
			var srot := float(st.rot0) + st_u * 0.60
			var hr := rad * 1.25
			cv.draw_texture_rect(gtex, Rect2(sp - Vector2(hr, hr), Vector2(hr * 2.0, hr * 2.0)), false, Color(star_col.r, star_col.g, star_col.b, env * 0.48))
			_draw_star4_glint(
				cv, sp, rad, srot,
				Color(star_col.r, star_col.g, star_col.b, env * 0.98),
				Color(core_col.r, core_col.g, core_col.b, env * 0.98)
			)

		# 6. Rising rarity-tinted sparkle motes
		for m in gl.motes:
			var mu := (t - float(m.delay)) / maxf(0.1, dur - float(m.delay))
			if mu <= 0.0 or mu >= 1.0:
				continue
			var ma := sin(mu * PI) * 0.92
			var mp: Vector2 = center + Vector2(m.off) + Vector2(float(m.drift) * mu, -float(m.rise) * (1.0 - pow(1.0 - mu, 2.0)))
			var msz := float(m.size) * (0.5 + 0.5 * ma)
			cv.draw_rect(Rect2(mp - Vector2(msz * 0.5, msz * 0.5), Vector2(msz, msz)), Color(star_col.r, star_col.g, star_col.b, ma))


func _draw_loot_reveals_on(cv: CanvasItem) -> void:
	var vp := get_viewport_rect().size
	var is_sc := (_cont_max_scroll.length_squared() > 4.0)
	var cont_rot := _container_tilt.x * (0.022 if is_sc else 0.055)
	for rev in _loot_reveals:
		var u := clampf(float(rev.t) / maxf(0.05, float(rev.dur)), 0.0, 1.0)
		# Track the item's EXACT live screen position in its container shelf so it pops from and settles onto the exact spot!
		var c: Vector2 = Vector2(rev.pos)
		var rest_rot := 0.0
		var zi: int = int(rev.get("zone_idx", -1))
		var cit_ref = rev.get("cit", null)
		if zi >= 0 and zi < _container_zone_rects.size() and cit_ref is Dictionary:
			c = _container_zone_rects[zi].get_center() + Vector2(cit_ref.pos).rotated(cont_rot)
			rest_rot = float(cit_ref.get("rot", 0.0)) + cont_rot
		var col: Color = rev.col
		var gcol: Color = rev.glow
		var rar := String(rev.rarity)
		var spot: float = float(rev.spotlight)

		# 1. Dramatic spotlight focus veil for Purple / Gold / RED!
		if spot > 0.01:
			var spot_a := spot * sin(minf(1.0, u * 1.15) * PI)
			cv.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.015, 0.025, spot_a * 0.65))
			# Bright radial focus glow behind the exploding collectible
			var aura_r := (120.0 + (70.0 if rar == "red" else 30.0)) * sin(minf(1.0, u * 1.2) * PI)
			cv.draw_circle(c, aura_r, Color(gcol.r, gcol.g, gcol.b, 0.24 * sin(u * PI)))
			if rar == "red":
				cv.draw_circle(c, aura_r * 0.58, Color(1.0, 0.80, 0.28, 0.26 * sin(u * PI)))

		# 2. Rotating volumetric god-rays (Purple: 6, Gold: 10, RED: 14 dual-tone crimson/gold rays!)
		var ray_n: int = int(rev.rays)
		if ray_n > 0:
			var ray_a := sin(minf(1.0, u * 1.12) * PI)
			var ray_len := (92.0 + (78.0 if rar == "red" else (42.0 if rar == "gold" else 16.0))) * (0.45 + 0.55 * sin(minf(1.0, u * 1.35) * PI * 0.5))
			var ray_w := 0.13 if rar == "red" else 0.15
			var base_rot := float(rev.t) * (1.55 if rar == "red" else 1.05)
			for ri in ray_n:
				var a0 := base_rot + (float(ri) / float(ray_n)) * TAU
				var a1 := a0 + ray_w
				var r_pts := PackedVector2Array([
					c,
					c + Vector2(cos(a0), sin(a0)) * ray_len,
					c + Vector2(cos(a1), sin(a1)) * ray_len,
				])
				var r_col := col
				if rar == "red" and (ri % 2 == 1):
					r_col = Color(1.0, 0.82, 0.28)
				elif rar == "gold" and (ri % 2 == 1):
					r_col = Color(1.0, 0.95, 0.72)
				r_col.a = (0.34 if rar == "red" else 0.24) * ray_a
				cv.draw_colored_polygon(r_pts, r_col)

		# 3. Staggered expanding shockwave rings (1 for G/B, 2 for Purple, 3 for Gold, 4 crimson/gold for RED!)
		var ring_n: int = int(rev.rings)
		for k in ring_n:
			var ku := clampf((u - float(k) * 0.085) / 0.58, 0.0, 1.0)
			if ku <= 0.0 or ku >= 1.0:
				continue
			var ease_k := 1.0 - pow(1.0 - ku, 3.0)
			var rad := 16.0 + ease_k * (96.0 + float(k) * 28.0 + (36.0 if rar == "red" else 0.0))
			var ring_col := col
			if rar == "red" and (k % 2 == 1):
				ring_col = Color(1.0, 0.84, 0.30)
			ring_col.a = (1.0 - ku) * (0.95 if k == 0 else 0.72)
			cv.draw_arc(c, rad, 0.0, TAU, 36, ring_col, lerpf(4.8 if rar == "red" else 3.2, 1.0, ku))

		# 4. Initial white-hot flash bloom at impact moment (u < 0.22)
		if u < 0.22 and rar in ["purple", "gold", "red"]:
			var fa := (1.0 - u / 0.22)
			var fr := (46.0 if rar == "red" else 30.0) * (0.6 + 0.8 * (u / 0.22))
			cv.draw_circle(c, fr, Color(1.0, 0.96, 0.86, fa * (0.72 if rar == "red" else 0.45)))

		# 5. Exploding pixel embers & diamond stars!
		for sk in rev.sparks:
			var sa := clampf(float(sk.life) / maxf(0.05, float(sk.max_life)), 0.0, 1.0)
			var sp_col := Color(sk.col)
			sp_col.a = sa
			var p: Vector2 = Vector2(sk.pos)
			var sz: float = float(sk.size) * (0.45 + 0.55 * sa)
			if bool(sk.get("diamond", false)):
				var dpts := PackedVector2Array([
					p + Vector2(0.0, -sz * 1.35),
					p + Vector2(sz * 0.9, 0.0),
					p + Vector2(0.0, sz * 1.35),
					p + Vector2(-sz * 0.9, 0.0),
				])
				cv.draw_colored_polygon(dpts, sp_col)
			else:
				cv.draw_rect(Rect2(p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), sp_col)

		# 6. Hero 3D Sprite-Stacked Item Pop-Out + Explosive Scale + Silky Spin + Hang-Time!
		var pop_sc := 1.0
		var hang_end := 0.64 if rar == "red" else (0.56 if rar == "gold" else 0.42)
		if u < 0.18:
			# Explosive elastic launch up to peak scale!
			var k1 := u / 0.18
			var overshoot := 1.0 + sin(k1 * PI) * 0.18
			pop_sc = lerpf(0.75, float(rev.peak_sc), 1.0 - pow(1.0 - k1, 3.0)) * overshoot
		elif u < hang_end:
			# Dramatic hang-time hover pulsing subtly at peak scale!
			var k2 := (u - 0.18) / maxf(0.05, hang_end - 0.18)
			pop_sc = float(rev.peak_sc) * (1.0 + sin(k2 * PI * 2.0) * 0.04)
		else:
			# Smooth settle back onto the shelf!
			var k3 := (u - hang_end) / maxf(0.05, 1.0 - hang_end)
			var s3 := k3 * k3 * (3.0 - 2.0 * k3)
			pop_sc = lerpf(float(rev.peak_sc), 1.0, s3)

		var spin_u := clampf(u / maxf(0.1, hang_end + 0.14), 0.0, 1.0)
		var spin_ease := 1.0 - pow(1.0 - spin_u, 2.8)
		var rot := rest_rot + spin_ease * float(rev.spins) * TAU
		var lift_y := -sin(minf(1.0, u * 1.05) * PI) * (32.0 if rar == "red" else (22.0 if rar == "gold" else 12.0))
		var item_sc := float(rev.base_sc) * pop_sc
		var draw_p := c + Vector2(0.0, lift_y)

		# Bright rarity outer aura rim behind spinning 3D item (settles right onto exact resting spot!)
		_draw_rarity_outer_glow_on(cv, rev.tex, int(rev.slices), draw_p, Vector2(item_sc, item_sc), rot, rar, 1.0)
		_draw_hd_stacked_item_vec_on(cv, rev.tex, int(rev.slices), draw_p, Vector2(item_sc, item_sc), rot, Color(1.0, 1.0, 1.0, 1.0))


