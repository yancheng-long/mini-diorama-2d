class_name MerchantTradeUI
extends Control

## Theme-matched Kraft-paper trade header & universal 3D mechanical footer docked directly
## above and below BackpackUI's NATIVE SearchableContainer (`merchant_suitcase`)!
## Reuses 100% of BackpackUI's container physics, bidirectional drag-and-drop, hand cursor,
## dust puffs, hover enlargement, rarity glows, and vintage price tag hover cards!

signal trade_confirmed(deal_btn_pos: Vector2, payout: int)
signal trade_cancelled
signal celebration_finished
signal cancel_animation_finished

const GOLD_ICON_ID := "gold_nugget_3"

var is_open: bool = false
var merchant: MerchantNpc = null
var trade_container: Dictionary = {}
var _backpack: BackpackUI = null
var _gold_hud: GoldHudUI = null
var _player_orig_uids: Dictionary = {}

var _open_t: float = 0.0
var _open_vel: float = 0.0
var _tilt_x: float = 0.0
var _nod_t: float = 0.0
var _last_staged_count: int = 0
var _clock: float = 0.0
var _gaze_ang: float = PI * 0.5
var _strike_t: float = 0.0
var _strike_vel: float = 0.0
var _bubble_w: float = 176.0
var _bubble_sb := StyleBoxFlat.new()
var _bubble_sh_sb := StyleBoxFlat.new()
var _last_port_c: Vector2 = Vector2.ZERO
var _bubble_open_t: float = 0.0
var _bubble_open_vel: float = 0.0
var _celebrating: bool = false
var _celebrate_t: float = 0.0
var _celebrate_dur: float = 0.90
var _cancelling: bool = false
var _cancel_t: float = 0.0
var _cancel_dur: float = 0.40
var _port_pop: float = 0.0
var _head_shake_t: float = 0.0
var _fly_items: Array[Dictionary] = []
var _dust_pool: Array[Dictionary] = []
var _tag_pill_rect: Rect2 = Rect2()
var _hovering_want_tag: bool = false
var _player_snapshot: Array[Dictionary] = []
var _merchant_snapshot: Array[Dictionary] = []
var _mouse_pos: Vector2 = Vector2.ZERO
var _deal_rect: Rect2 = Rect2()
var _cancel_rect: Rect2 = Rect2()
var _deal_btn_st := StackedButtonHelper.make_state()
var _cancel_btn_st := StackedButtonHelper.make_state()
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = GameFonts.ui()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_bubble_sb.bg_color = Color(0.96, 0.94, 0.89, 1.0)
	_bubble_sb.border_color = Color(0.22, 0.18, 0.14, 0.94)
	_bubble_sb.set_border_width_all(2)
	_bubble_sb.set_corner_radius_all(12)
	_bubble_sh_sb.bg_color = Color(0.02, 0.02, 0.03, 0.36)
	_bubble_sh_sb.set_corner_radius_all(12)


func bind_backpack(bp: BackpackUI) -> void:
	_backpack = bp


func bind_gold_hud(gh: GoldHudUI) -> void:
	_gold_hud = gh


func is_sell_mode() -> bool:
	return merchant != null and merchant.mode == MerchantNpc.TradeMode.SELL


func _taken_items_in_sell() -> Array:
	var out: Array = []
	if _backpack == null:
		return out
	for it in _backpack.pouch_items:
		if bool(it.get("_owner_player", false)):
			continue
		var uid := int(it.get("uid", -1))
		if uid >= 0 and not _player_orig_uids.has(uid):
			out.append(it)
	return out


func _evaluate_active_offer() -> Dictionary:
	if merchant == null:
		return {"payout": 0, "cost": 0, "rule_met": false, "bonus_delta": 0, "rule_text": ""}
	if is_sell_mode():
		return merchant.evaluate_cart(_taken_items_in_sell(), get_staged_items().size())
	return merchant.evaluate_offer(get_staged_items())


func open_trade(m: MerchantNpc, cont: Dictionary) -> void:
	merchant = m
	trade_container = cont
	is_open = true
	visible = true
	# Transactional ownership snapshots: cancel ALWAYS restores BOTH containers bidirectionally!
	_player_snapshot.clear()
	_player_orig_uids.clear()
	if _backpack != null:
		for it in _backpack.pouch_items:
			_player_snapshot.append(it.duplicate(true))
			var uid := int(it.get("uid", -1))
			if uid >= 0:
				_player_orig_uids[uid] = true
	_merchant_snapshot.clear()
	if not trade_container.is_empty():
		var zones: Array = trade_container.get("zones", [])
		if not zones.is_empty():
			for it in zones[0].get("items", []):
				_merchant_snapshot.append(it.duplicate(true))
	_open_t = 0.0
	_open_vel = 5.4
	_bubble_open_t = 0.0
	_bubble_open_vel = 0.0
	_celebrating = false
	_celebrate_t = 0.0
	_cancelling = false
	_cancel_t = 0.0
	_port_pop = 0.0
	_head_shake_t = 0.0
	_fly_items.clear()
	_dust_pool.clear()
	_strike_t = 0.0
	_strike_vel = 0.0
	_last_staged_count = 0
	_deal_btn_st = StackedButtonHelper.make_state()
	_cancel_btn_st = StackedButtonHelper.make_state()
	queue_redraw()


func restore_snapshots() -> void:
	# Restores BOTH player's backpack & merchant's suitcase to their exact pre-trade ownership state.
	if _backpack != null:
		_backpack.restore_trade_items(_player_snapshot)
	if not trade_container.is_empty():
		var zones: Array = trade_container.get("zones", [])
		if not zones.is_empty():
			var z_items: Array = zones[0].get("items", [])
			z_items.clear()
			for it in _merchant_snapshot:
				z_items.append(it.duplicate(true))


func close_trade() -> void:
	is_open = false
	visible = false
	_open_t = 0.0
	_open_vel = 0.0
	_bubble_open_t = 0.0
	_bubble_open_vel = 0.0
	_celebrating = false
	_celebrate_t = 0.0
	_cancelling = false
	_cancel_t = 0.0
	_fly_items.clear()
	_dust_pool.clear()
	_player_snapshot.clear()
	_merchant_snapshot.clear()
	merchant = null
	trade_container = {}
	queue_redraw()


func is_celebrating() -> bool:
	return _celebrating


func is_cancelling() -> bool:
	return _cancelling


func start_cancel_rollback() -> bool:
	if _cancelling or _celebrating or not is_open:
		return false
	var ar := _anchor_rect()
	var ac := ar.get_center()
	var bag_c := _backpack.get_bag_rect().get_center() if _backpack != null else (ac + Vector2(-280.0, 20.0))
	var spawned := 0
	if is_sell_mode():
		var taken := _taken_items_in_sell()
		for it in taken:
			var iid := String(it.get("id", ""))
			var lp := Vector2(it.get("pos", Vector2.ZERO))
			var sp := bag_c + lp
			_fly_items.append({
				"id": iid,
				"mode": "return_to_seller",
				"item_raw": it.duplicate(true),
				"start": sp,
				"end": ac + Vector2(randf_range(-28.0, 28.0), randf_range(-14.0, 14.0)),
				"ctrl": (sp + ac) * 0.5 + Vector2(0.0, -82.0),
				"delay": float(spawned) * 0.04,
				"t": 0.0,
				"dur": 0.32,
				"rot": float(it.get("rot", 0.0)),
				"landed": false,
			})
			if _backpack != null:
				_backpack.pouch_items.erase(it)
			spawned += 1
	else:
		var z_items := get_staged_items()
		var ri := z_items.size() - 1
		while ri >= 0:
			var it: Dictionary = z_items[ri]
			var iid := String(it.get("id", ""))
			var lp := Vector2(it.get("pos", Vector2.ZERO))
			var sp := ac + lp
			_fly_items.append({
				"id": iid,
				"mode": "reject",
				"item_raw": it.duplicate(true),
				"start": sp,
				"end": bag_c + Vector2(randf_range(-26.0, 26.0), randf_range(-16.0, 16.0)),
				"ctrl": (sp + bag_c) * 0.5 + Vector2(0.0, -82.0),
				"delay": float(spawned) * 0.04,
				"t": 0.0,
				"dur": 0.32,
				"rot": float(it.get("rot", 0.0)),
				"landed": false,
			})
			z_items.remove_at(ri)
			spawned += 1
			ri -= 1
	if spawned == 0:
		return false
	_cancelling = true
	_cancel_t = 0.0
	_cancel_dur = 0.36 + float(maxi(0, spawned - 1)) * 0.04
	return true


func get_highlight_tag() -> String:
	if is_open and (not _celebrating) and _hovering_want_tag and merchant != null:
		return merchant.want_tag
	return ""


func get_staged_items() -> Array:
	if trade_container.is_empty():
		return []
	var zones: Array = trade_container.get("zones", [])
	if zones.is_empty():
		return []
	return zones[0].get("items", [])


func _anchor_rect() -> Rect2:
	if _backpack != null:
		var cr := _backpack.get_container_rect()
		if cr.size.x > 40.0 and cr.size.y > 40.0:
			return cr
	var vp := get_viewport_rect().size
	return Rect2(vp.x * 0.72 - 130.0, vp.y * 0.48 - 98.0, 260.0, 195.0)


func _update_buttons(ar: Rect2) -> void:
	var selling := is_sell_mode()
	var active_items := _taken_items_in_sell() if selling else get_staged_items()
	var has_items := not active_items.is_empty() and not _celebrating
	var btn_y := ar.end.y + 18.0
	if has_items:
		var offer := _evaluate_active_offer()
		var main_txt := ("支付 %d" % int(offer.get("cost", 0))) if selling else ("成交 %d" % int(offer.get("payout", 0)))
		var ms := _font.get_string_size(main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var gap := 12.0
		var cw := 78.0
		var dw := maxf(88.0, ms.x + 42.0)
		var sx := ar.get_center().x - (cw + gap + dw) * 0.5
		_cancel_rect = Rect2(sx, btn_y, cw, 34.0)
		_deal_rect = Rect2(sx + cw + gap, btn_y, dw, 34.0)
	else:
		_cancel_rect = Rect2(ar.get_center().x - 42.0, btn_y, 84.0, 34.0)
		_deal_rect = Rect2()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _cancelling or _celebrating:
			return
		var ar := _anchor_rect()
		_update_buttons(ar)
		if _cancel_rect.has_point(event.position):
			StackedButtonHelper.trigger(_cancel_btn_st, 1.0)
			get_viewport().set_input_as_handled()
			if not start_cancel_rollback():
				trade_cancelled.emit()
		elif not ( _taken_items_in_sell() if is_sell_mode() else get_staged_items() ).is_empty() and _deal_rect.has_point(event.position):
			var offer := _evaluate_active_offer()
			var selling := is_sell_mode()
			if selling:
				var cost := int(offer.get("cost", 0))
				if _gold_hud != null and not _gold_hud.can_spend(cost):
					# Insufficient gold: shake head & bounce all taken items right back to seller's suitcase!
					_head_shake_t = 1.0
					StackedButtonHelper.trigger(_deal_btn_st, 0.5)
					var ac_s := ar.get_center()
					var bag_s := _backpack.get_bag_rect().get_center() if _backpack != null else (ac_s + Vector2(-280.0, 20.0))
					var taken_s := _taken_items_in_sell()
					for ti in taken_s.size():
						var t_it: Dictionary = taken_s[ti]
						var t_iid := String(t_it.get("id", ""))
						var t_sp := bag_s + Vector2(t_it.get("pos", Vector2.ZERO))
						_fly_items.append({
							"id": t_iid,
							"mode": "return_to_seller",
							"item_raw": t_it.duplicate(true),
							"start": t_sp,
							"end": ac_s + Vector2(randf_range(-34.0, 34.0), randf_range(-16.0, 16.0)),
							"ctrl": (t_sp + ac_s) * 0.5 + Vector2(0.0, -86.0),
							"delay": float(ti) * 0.04,
							"t": 0.0,
							"dur": 0.34,
							"rot": float(t_it.get("rot", 0.0)),
							"landed": false,
						})
						if _backpack != null:
							_backpack.pouch_items.erase(t_it)
					get_viewport().set_input_as_handled()
					return
				StackedButtonHelper.trigger(_deal_btn_st, 1.15)
				get_viewport().set_input_as_handled()
				# Persist remaining stock in seller's suitcase!
				if merchant != null:
					var rem_stock: Array[String] = []
					for rem_it in get_staged_items():
						rem_stock.append(String(rem_it.get("id", "")))
					merchant.stock_items = rem_stock
					if rem_stock.is_empty():
						merchant.has_traded = true
				_fly_items.clear()
				_celebrating = true
				_celebrate_t = 0.0
				_celebrate_dur = 0.65
				_nod_t = 1.0
				trade_confirmed.emit(_deal_rect.get_center(), -cost)
				return
			StackedButtonHelper.trigger(_deal_btn_st, 1.15)
			get_viewport().set_input_as_handled()
			var staged := get_staged_items()
			var payout := int(offer.get("payout", 0))
			var btn_c := _deal_rect.get_center()
			# Snapshot items for celebratory arc flight into the merchant portrait!
			_fly_items.clear()
			var ac := ar.get_center()
			for i in staged.size():
				var it: Dictionary = staged[i]
				var iid := String(it.get("id", ""))
				var lp := Vector2(it.get("pos", Vector2.ZERO))
				_fly_items.append({
					"id": iid,
					"start": ac + lp,
					"ctrl": (ac + lp + _last_port_c) * 0.5 + Vector2(randf_range(-40.0, 40.0), -64.0),
					"delay": float(i) * 0.06,
					"t": 0.0,
					"dur": 0.34,
					"rot": float(it.get("rot", 0.0)),
					"landed": false,
				})
			_celebrating = true
			_celebrate_t = 0.0
			_celebrate_dur = 0.42 + 0.34 + maxf(0.0, float(staged.size() - 1) * 0.06)
			_nod_t = 1.0
			if merchant != null:
				merchant.has_traded = true
			trade_confirmed.emit(btn_c, payout)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if not is_open and _open_t <= 0.01:
		if visible:
			visible = false
		return
	var goal := 1.0 if is_open else 0.0
	_open_vel = UiSpring.step_velocity(_open_t, _open_vel, goal, 210.0, 17.5, dt)
	_open_t = clampf(_open_t + _open_vel * dt, 0.0, 1.22)
	var b_goal := 1.0 if (is_open and _open_t > 0.14) else (0.0 if not is_open else 0.0)
	_bubble_open_vel = UiSpring.step_velocity(_bubble_open_t, _bubble_open_vel, b_goal, 230.0, 16.5, dt)
	_bubble_open_t = clampf(_bubble_open_t + _bubble_open_vel * dt, 0.0, 1.20)
	var ar := _anchor_rect()
	_update_buttons(ar)
	_tilt_x = lerpf(_tilt_x, clampf((_mouse_pos.x - ar.get_center().x) / 260.0, -1.0, 1.0), minf(1.0, dt * 8.0))
	_clock += dt
	_nod_t = maxf(0.0, _nod_t - dt * 3.6)
	_port_pop = maxf(0.0, _port_pop - dt * 4.5)
	_head_shake_t = maxf(0.0, _head_shake_t - dt * 2.2)
	UiStackDraw.tick_dust(_dust_pool, dt)
	# Reject unwanted items:
	# - BUY mode : missing merchant.want_tag -> shake head & throw back to player's bag!
	# - SELL mode: player's own item tossed into seller's box -> shake head & throw back!
	if is_open and (not _celebrating) and merchant != null and (is_sell_mode() or not merchant.want_tag.is_empty()):
		var selling_now := is_sell_mode()
		var z_items: Array = get_staged_items()
		var ri := z_items.size() - 1
		while ri >= 0:
			var it: Dictionary = z_items[ri]
			var iid := String(it.get("id", ""))
			var rejected := false
			if selling_now:
				rejected = bool(it.get("from_player", false))
			else:
				var tgs: Array = ItemCatalog.spec(iid).get("tags", [])
				rejected = true
				for tg in tgs:
					if String(tg) == merchant.want_tag:
						rejected = false
						break
			if rejected:
				var ac := ar.get_center()
				var lp := Vector2(it.get("pos", Vector2.ZERO))
				var dest := _backpack.get_bag_rect().get_center() if _backpack != null else (ac + Vector2(-280.0, 20.0))
				_fly_items.append({
					"id": iid,
					"mode": "reject",
					"item_raw": it.duplicate(true),
					"start": ac + lp,
					"end": dest,
					"ctrl": (ac + lp + dest) * 0.5 + Vector2(0.0, -90.0),
					"delay": 0.0,
					"t": 0.0,
					"dur": 0.36,
					"rot": float(it.get("rot", 0.0)),
					"landed": false,
				})
				z_items.remove_at(ri)
				_head_shake_t = 1.0
			ri -= 1
	# Advance ALL flying items (celebrate arcs into portrait + reject/return arcs back to original owner!)
	var fi_i := _fly_items.size() - 1
	while fi_i >= 0:
		var fi: Dictionary = _fly_items[fi_i]
		if bool(fi.landed):
			fi_i -= 1
			continue
		var f_mode := String(fi.get("mode", "accept"))
		if f_mode == "accept" and _celebrating and _celebrate_t < float(fi.delay):
			fi_i -= 1
			continue
		if f_mode != "accept" and _cancelling and _cancel_t < float(fi.delay):
			fi_i -= 1
			continue
		fi.t = float(fi.t) + dt
		if float(fi.t) >= float(fi.dur):
			fi.landed = true
			if f_mode == "reject":
				var dest_p: Vector2 = fi.get("end", Vector2.ZERO)
				UiStackDraw.spawn_dust(_dust_pool, dest_p, 6)
				if _backpack != null and not _cancelling:
					var iid_r := String(fi.id)
					var added := _backpack.add_pouch_item(iid_r, String(ItemCatalog.spec(iid_r).get("name", iid_r)), ItemCatalog.world_tex(iid_r), ItemCatalog.world_slices(iid_r))
					if not added:
						var raw_r: Dictionary = fi.get("item_raw", {})
						if not raw_r.is_empty():
							var cp := raw_r.duplicate(true)
							cp["_owner_player"] = true
							_backpack.pouch_items.append(cp)
					# Mathematical ownership invariant: keep rejected player item's UID in _player_orig_uids
					# so Cancel NEVER mistakes it for a seller item!
					if not _backpack.pouch_items.is_empty():
						var ret_uid := int(_backpack.pouch_items[_backpack.pouch_items.size() - 1].get("uid", -1))
						if ret_uid >= 0:
							_player_orig_uids[ret_uid] = true
				_fly_items.remove_at(fi_i)
			elif f_mode == "return_to_seller":
				var dest_s: Vector2 = fi.get("end", Vector2.ZERO)
				UiStackDraw.spawn_dust(_dust_pool, dest_s, 6)
				if not _cancelling and not trade_container.is_empty():
					var z_ret: Array = get_staged_items()
					var raw_s: Dictionary = fi.get("item_raw", {})
					z_ret.append({
						"id": String(fi.id), "count": 1,
						"pos": dest_s - ar.get_center(),
						"vel": Vector2.ZERO, "rot": float(raw_s.get("rot", 0.0)),
						"vrot": 0.0, "lift": 0.0, "z_order": z_ret.size() + 1,
					})
				_fly_items.remove_at(fi_i)
			else:
				_port_pop = 1.0
				_nod_t = 1.0
				UiStackDraw.spawn_dust(_dust_pool, _last_port_c, 7)
		fi_i -= 1
	if _cancelling:
		_cancel_t += dt
		if _cancel_t >= _cancel_dur:
			_cancelling = false
			_fly_items.clear()
			restore_snapshots()
			cancel_animation_finished.emit()
	if _celebrating:
		_celebrate_t += dt
		if _celebrate_t >= _celebrate_dur:
			_celebrating = false
			_fly_items.clear()
			celebration_finished.emit()
	var selling := is_sell_mode()
	var active_items := _taken_items_in_sell() if selling else get_staged_items()
	var cur_cnt := active_items.size()
	if cur_cnt != _last_staged_count and not _celebrating:
		_last_staged_count = cur_cnt
		_nod_t = 1.0
	var offer := _evaluate_active_offer()
	var strike_goal := 1.0 if (bool(offer.get("rule_met", false)) and cur_cnt > 0) or _celebrating else 0.0
	_strike_vel = UiSpring.step_velocity(_strike_t, _strike_vel, strike_goal, 260.0, 20.0, dt)
	_strike_t = clampf(_strike_t + _strike_vel * dt, 0.0, 1.15)
	if not bool(strike_goal) and _strike_t < 0.01 and absf(_strike_vel) < 0.05:
		_strike_t = 0.0
		_strike_vel = 0.0
	var gaze_goal := PI * 0.5
	if _backpack != null and _backpack.is_dragging() and _last_port_c != Vector2.ZERO:
		gaze_goal = (_mouse_pos - _last_port_c).angle()
	_gaze_ang = lerp_angle(_gaze_ang, gaze_goal, minf(1.0, dt * 14.0))
	_hovering_want_tag = is_open and (not _celebrating) and _tag_pill_rect.grow(4.0).has_point(_mouse_pos)
	StackedButtonHelper.tick(_cancel_btn_st, is_open and (not _celebrating) and _cancel_rect.has_point(_mouse_pos), dt)
	StackedButtonHelper.tick(_deal_btn_st, is_open and (not _celebrating) and (not active_items.is_empty()) and _deal_rect.has_point(_mouse_pos), dt)
	queue_redraw()


func _draw() -> void:
	var a := clampf(_open_t, 0.0, 1.0)
	if a <= 0.01 or merchant == null:
		return
	var ar := _anchor_rect()
	_update_buttons(ar)
	var selling := is_sell_mode()
	var active_items := _taken_items_in_sell() if selling else get_staged_items()
	var offer := _evaluate_active_offer()
	var rule_met_now := bool(offer.rule_met) and not active_items.is_empty()

	_draw_portrait_bubble_header(ar, offer, rule_met_now, a)

	# ── 2. BOTH Universal 3D Mechanical Switch Buttons placed neatly BELOW the suitcase! ──
	if not _celebrating:
		StackedButtonHelper.draw_button(
			self, _font, _cancel_rect, "取消",
			_cancel_btn_st, true, Color(0.92, 0.46, 0.42), a, _tilt_x, 12
		)

		if not active_items.is_empty():
			if selling:
				var cost := int(offer.get("cost", 0))
				var can_pay := (_gold_hud == null or _gold_hud.can_spend(cost))
				StackedButtonHelper.draw_button(
					self, _font, _deal_rect, "支付 %d" % cost,
					_deal_btn_st, can_pay, Color(0.98, 0.86, 0.46) if can_pay else Color(0.92, 0.40, 0.36), a, _tilt_x, 12,
					ItemCatalog.hd_tex(GOLD_ICON_ID), ItemCatalog.hd_slices(GOLD_ICON_ID, 8)
				)
			else:
				var payout := int(offer.payout)
				StackedButtonHelper.draw_button(
					self, _font, _deal_rect, "成交 %d" % payout,
					_deal_btn_st, true, Color(0.98, 0.86, 0.46), a, _tilt_x, 12,
					ItemCatalog.hd_tex(GOLD_ICON_ID), ItemCatalog.hd_slices(GOLD_ICON_ID, 8)
				)

	# ── 3. Flying items (accepted into portrait + rejected/returned back to original owner!) ──
	for fi in _fly_items:
		var f_mode := String(fi.get("mode", "accept"))
		var is_ret := (f_mode == "reject" or f_mode == "return_to_seller")
		if bool(fi.landed) or (not is_ret and _celebrate_t < float(fi.delay)):
			continue
		var u := clampf(float(fi.t) / maxf(0.01, float(fi.dur)), 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		var p0: Vector2 = fi.start
		var p1: Vector2 = fi.ctrl
		var p2: Vector2 = fi.get("end", _last_port_c) if is_ret else _last_port_c
		var pos := p0.lerp(p1, e).lerp(p1.lerp(p2, e), e)
		var iid := String(fi.id)
		var sz := lerpf(36.0, 26.0, e) if is_ret else lerpf(34.0, 16.0, e)
		var rot := float(fi.rot) + e * (-3.2 if is_ret else 1.8)
		var fa := a if is_ret else a * (1.0 - maxf(0.0, e - 0.78) * 3.0)
		UiStackDraw.draw_icon_fitted(self, ItemCatalog.hd_tex(iid), ItemCatalog.hd_slices(iid, 8), pos, sz, rot, Color(1.0, 1.0, 1.0, fa))
	UiStackDraw.draw_dust(self, _dust_pool, a)


func _draw_portrait_bubble_header(ar: Rect2, offer: Dictionary, rule_met_now: bool, a: float) -> void:
	# Measure exact content widths so the speech bubble fits snugly for ANY future rule/tag text!
	var port_sz := 62.0
	var gap := 14.0
	var bh := 56.0
	var pad_x := 14.0
	var selling := is_sell_mode()
	var l1_pre := "要买点" if selling else "需要"
	var l1_post := "不？" if selling else "物品"
	var tag_str := merchant.want_tag if not merchant.want_tag.is_empty() else "任意"
	var nar_f := GameFonts.narrative()
	var w_need := nar_f.get_string_size(l1_pre, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var w_tag := _font.get_string_size(tag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, ItemPriceTagUI.FONT_TAG).x + 14.0
	var w_item := nar_f.get_string_size(l1_post, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var line1_w := w_need + 5.0 + w_tag + 5.0 + w_item

	var rule_txt := String(offer.rule_text)
	var w_rule := nar_f.get_string_size(rule_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var bonus_d := int(offer.bonus_delta)
	var show_bonus := _strike_t > 0.05 and bonus_d != 0
	var bonus_txt := ("-%d" % absi(bonus_d)) if selling else ("+%d" % bonus_d)
	var w_bonus := (_font.get_string_size(bonus_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.0) if show_bonus else 0.0
	var line2_w := w_rule + ((9.0 + w_bonus) if show_bonus else 0.0)

	var target_bw := maxf(138.0, maxf(line1_w, line2_w) + pad_x * 2.0)
	_bubble_w = lerpf(_bubble_w, target_bw, 0.25)
	var bw := maxf(_bubble_w, target_bw - 2.0)

	var total_w := port_sz + gap + bw
	var base_y := ar.position.y - port_sz - 34.0
	var start_x := ar.get_center().x - total_w * 0.5
	var nod_y := sin(_nod_t * PI) * 4.5

	# ── Left: Slightly tilted vintage portrait frame with live gaze-tracking + celebration hands-up! ──
	var pr := Rect2(start_x, base_y + nod_y * 0.4, port_sz, port_sz)
	var pc := pr.get_center()
	_last_port_c = pc
	var port_sc := lerpf(0.45, 1.0, clampf(_open_t, 0.0, 1.15)) + _port_pop * 0.14
	var frame_col := Color(1.0, 0.88, 0.42, a) if (rule_met_now or _celebrating or _port_pop > 0.1) else Color(0.42, 0.33, 0.22, 0.95 * a)
	draw_set_transform(pc, -0.05 + sin(_clock * 1.8) * 0.008 + (1.0 - minf(1.0, _open_t)) * -0.22, Vector2(port_sc, port_sc))
	var lp := Rect2(-port_sz * 0.5, -port_sz * 0.5, port_sz, port_sz)
	draw_rect(Rect2(lp.position + Vector2(3, 5), lp.size), Color(0.02, 0.02, 0.03, 0.44 * a))
	draw_rect(lp, Color(0.92, 0.87, 0.76, 0.98 * a))
	draw_rect(lp.grow(-4.0), Color(0.18 + _port_pop * 0.22, 0.15 + _port_pop * 0.18, 0.12, 0.96 * a))
	draw_rect(lp, frame_col, false, 1.8 + _port_pop * 1.4)
	draw_rect(Rect2(lp.position.x + 4.0, lp.end.y - 20.0, lp.size.x - 8.0, 16.0), Color(0.32, 0.24, 0.16, 0.55 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# REAL sprite-stacked merchant upper body & head (slices 10..23):
	# Row 13 = happy hands raised high during celebration montage; Row 0 = normal idle gaze / head shake!
	var m_tex: Texture2D = merchant.tex if merchant.tex != null else WorldData.TEX_OUTFITS[merchant.outfit_idx]
	var pose_row := 13 if _celebrating else 0
	var happy_hop := -absf(sin(_celebrate_t * 14.0)) * 5.0 if _celebrating else 0.0
	var shake_x := sin(_head_shake_t * 28.0) * 6.5 * _head_shake_t
	var shake_rot := sin(_head_shake_t * 28.0) * 0.28 * _head_shake_t
	var bust_pos := pc + Vector2(shake_x, 46.0 + nod_y * 0.7 + happy_hop)
	var bust_ang := (PI * 0.5 + sin(_celebrate_t * 12.0) * 0.10) if _celebrating else (_gaze_ang + shake_rot)
	UiStackDraw.draw_slices(self, m_tex, 24, 15, pose_row, 10, 23, bust_pos, Vector2(4.8 * port_sc, 4.8 * port_sc), bust_ang, Vector2(0.0, -2.7 * port_sc), Color(1.0, 1.0, 1.0, a))
	draw_circle(Vector2(pc.x, pr.position.y + 1.0), 3.0, Color(0.84, 0.68, 0.30, a))

	# Below portrait: BUY shows merchant max_budget; SELL shows remaining stock count!
	var by_t := pr.end.y + 17.0
	if selling:
		var stk_txt := "剩余 %d 件" % get_staged_items().size()
		var ssz := _font.get_string_size(stk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		var sx_s := pc.x - ssz.x * 0.5
		draw_string(_font, Vector2(sx_s + 1.0, by_t + 1.0), stk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.04, 0.03, 0.02, 0.85 * a))
		draw_string(_font, Vector2(sx_s, by_t), stk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.90, 0.78, a))
	else:
		var max_txt := "%d" % merchant.max_budget
		var msz := _font.get_string_size(max_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var b_tot_w := 16.0 + msz.x
		var bx_s := pc.x - b_tot_w * 0.5
		UiStackDraw.draw_icon_fitted(self, ItemCatalog.hd_tex(GOLD_ICON_ID), ItemCatalog.hd_slices(GOLD_ICON_ID, 8), Vector2(bx_s + 6.0, by_t - 4.5), 13.0, 0.0, Color(1, 1, 1, a))
		draw_string(_font, Vector2(bx_s + 17.0, by_t + 1.0), max_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.04, 0.03, 0.02, 0.85 * a))
		draw_string(_font, Vector2(bx_s + 16.0, by_t), max_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.90, 0.46, a))

	# ── Right: True rounded comic/dialogue speech bubble with staggered pop-in from tail! ──
	var b_a := a * clampf(_bubble_open_t * 1.4, 0.0, 1.0)
	if b_a <= 0.01:
		return
	var br := Rect2(start_x + port_sz + gap, base_y + (port_sz - bh) * 0.5, bw, bh)
	var b_sc := lerpf(0.55, 1.0, clampf(_bubble_open_t, 0.0, 1.15))
	var b_pivot := Vector2(br.position.x - 8.0, br.get_center().y)
	draw_set_transform(b_pivot, (1.0 - minf(1.0, _bubble_open_t)) * 0.12, Vector2(b_sc, b_sc))
	var lr := Rect2(br.position - b_pivot, br.size)
	_bubble_sb.bg_color.a = 0.98 * b_a
	_bubble_sb.border_color = Color(0.18, 0.52, 0.22, 0.95 * b_a) if rule_met_now else Color(0.22, 0.18, 0.14, 0.94 * b_a)
	_bubble_sh_sb.bg_color.a = 0.36 * b_a

	var tail_y := lr.get_center().y + 1.0
	var tail_tip := Vector2(lr.position.x - 11.0, tail_y + 2.0)
	var tail_top := Vector2(lr.position.x + 2.0, tail_y - 7.0)
	var tail_bot := Vector2(lr.position.x + 2.0, tail_y + 7.0)

	# Bubble drop shadow + tail shadow
	draw_style_box(_bubble_sh_sb, Rect2(lr.position + Vector2(3, 5), lr.size))
	draw_colored_polygon(PackedVector2Array([tail_tip + Vector2(3, 5), tail_top + Vector2(3, 5), tail_bot + Vector2(3, 5)]), Color(0.02, 0.02, 0.03, 0.32 * b_a))

	# Main rounded bubble + tail + seamless inner seam overpaint
	draw_style_box(_bubble_sb, lr)
	draw_colored_polygon(PackedVector2Array([tail_tip, tail_top, tail_bot]), Color(0.96, 0.94, 0.89, 0.98 * b_a))
	draw_line(Vector2(lr.position.x + 1.0, tail_y - 6.0), Vector2(lr.position.x + 1.0, tail_y + 6.0), Color(0.96, 0.94, 0.89, 0.98 * b_a), 4.0)
	var t_bcol := _bubble_sb.border_color
	draw_line(tail_top + Vector2(-1.0, 0.0), tail_tip, t_bcol, 2.0)
	draw_line(tail_tip, tail_bot + Vector2(-1.0, 0.0), t_bcol, 2.0)

	# Line 1: 需要 [标签] 物品  /  要买点 [标签] 不？
	var l1_y := lr.position.y + 22.0
	var lx := lr.position.x + pad_x
	draw_string(nar_f, Vector2(lx, l1_y), l1_pre, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.16, 0.13, 0.10, b_a))
	lx += w_need + 5.0
	var pill_local := Vector2(lx, lr.position.y + 9.0)
	var pill_w := ItemPriceTagUI.draw_tag_pill(self, _font, pill_local, tag_str, b_a)
	_tag_pill_rect = Rect2(b_pivot + pill_local * b_sc, Vector2(pill_w, ItemPriceTagUI.TAB_H) * b_sc)
	if _hovering_want_tag:
		draw_rect(Rect2(pill_local, Vector2(pill_w, ItemPriceTagUI.TAB_H)).grow(1.5), Color(0.98, 0.82, 0.32, 0.96 * b_a), false, 1.8)
	lx += pill_w + 5.0
	draw_string(nar_f, Vector2(lx, l1_y), l1_post, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.16, 0.13, 0.10, b_a))

	# Line 2: 最好是 5 件以上 -> snappy left-to-right strikethrough + popped "+xx [碎金]" when met!
	var l2_x := lr.position.x + pad_x
	var l2_y := lr.position.y + 43.0
	var strike_p := clampf(_strike_t, 0.0, 1.0)
	var r_col := Color(0.28, 0.23, 0.18, b_a).lerp(Color(0.54, 0.50, 0.45, 0.72 * b_a), strike_p)
	draw_string(nar_f, Vector2(l2_x, l2_y), rule_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, r_col)
	if strike_p > 0.01:
		var line_y := l2_y - 4.0
		var end_x := l2_x + (w_rule + 2.0) * strike_p
		draw_line(Vector2(l2_x - 2.0, line_y + 1.0), Vector2(end_x, line_y - 1.0), Color(0.16, 0.58, 0.22, 0.96 * b_a), 2.4)
	if show_bonus:
		var pop := clampf((_strike_t - 0.15) * 1.45, 0.0, 1.25)
		var b_sc_p := lerpf(0.5, 1.0, minf(1.0, pop)) + maxf(0.0, pop - 1.0) * 0.25
		var b_x := l2_x + w_rule + 9.0
		draw_string(_font, Vector2(b_x, l2_y), bonus_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.10, 0.54, 0.16, b_a * clampf(pop, 0.0, 1.0)))
		var bw_t := _font.get_string_size(bonus_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var icon_scr := b_pivot + Vector2(b_x + bw_t + 10.0, l2_y - 4.5) * b_sc
		UiStackDraw.draw_icon_fitted(self, ItemCatalog.hd_tex("gold_nugget_3"), ItemCatalog.hd_slices("gold_nugget_3", 8), icon_scr, 12.0 * b_sc_p, 0.0, Color(1, 1, 1, b_a * clampf(pop, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
