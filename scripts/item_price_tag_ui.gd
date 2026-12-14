class_name ItemPriceTagUI
extends RefCounted

## Vintage Two-Layer Pawnshop Kraft-Paper Dossier Tag (refined):
## - Floating separated dark pill tags hovering cleanly above the top edge (Image 2 style)
## - Upper dark kraft sheet (with subtle old fold creases) + pure crisp BLACK item name
## - Lower light aged kraft sheet (with faint ruled lines) + weight/volume + auto-wrapped desc
## - Rarity-coded realistic paper fastener on the top-right corner (NO padlock silhouette!):
##     green  = coated paperclip
##     blue   = diagonal washi tape strip
##     purple = glossy enamel pushpin / thumbtack
##     gold   = flared brass foldback clip
##     red    = stamped crimson wax seal
## - Image-3-style chamfered amber-brown price tag hanging by a short cord on the TOP-LEFT corner
## - Single crisp appear wobble, then immediately settles COMPLETELY STILL (zero idle sway!)

const CARD_W := 232.0
const PAD_X := 16.0
const HEADER_H := 40.0
const TAB_GAP := 5.0
const TAB_H := 17.0
const FONT_TITLE := 14
const FONT_META := 11
const FONT_DESC := 11
const FONT_TAG := 10
const LINE_H_DESC := 15.0

var _open_t: float = 0.0
var _open_vel: float = 0.0
var _swing: float = 0.0
var _swing_vel: float = 0.0
var _shimmer_t: float = 0.0
var _tag_clock: float = 0.0

var _cur_id: String = ""
var _cur_durability: int = -1
var _anchor: Vector2 = Vector2.ZERO
var _viewport: Vector2 = Vector2(1280.0, 720.0)
var _cached_item: Dictionary = {}


func tick(delta: float, item_id: String, item_name: String, anchor_pos: Vector2, viewport: Vector2, durability: int = -1) -> void:
	var dt := minf(delta, 0.04)
	_shimmer_t = fmod(_shimmer_t + dt * 0.45, 1.0)
	_tag_clock += dt
	_viewport = viewport

	var active := not item_id.is_empty()
	if active:
		_anchor = anchor_pos
		if item_id != _cur_id or durability != _cur_durability:
			_cur_id = item_id
			_cur_durability = durability
			_cached_item = _build_view_data(item_id, item_name, durability)
			# Single crisp appear wobble -> settles dead still almost immediately!
			_open_t = minf(_open_t, 0.25)
			_open_vel = 5.6
			_swing = 0.075 if (hash(item_id) & 1) == 0 else -0.075
			_swing_vel = 0.0

	var goal := 1.0 if active else 0.0
	var k := 230.0 if active else 290.0
	var d := 17.5 if active else 25.0
	_open_vel = UiSpring.step_velocity(_open_t, _open_vel, goal, k, d, dt)
	_open_t = clampf(_open_t + _open_vel * dt, 0.0, 1.14)
	if not active and _open_t < 0.015 and absf(_open_vel) < 0.04:
		_open_t = 0.0
		_open_vel = 0.0
		_cur_id = ""
		_cur_durability = -1

	# Rapidly damped one-shot wobble settling to 0.0 (zero continuous swaying!)
	_swing_vel = UiSpring.step_velocity(_swing, _swing_vel, 0.0, 220.0, 19.0, dt)
	_swing = clampf(_swing + _swing_vel * dt, -0.20, 0.20)
	if absf(_swing) < 0.002 and absf(_swing_vel) < 0.02:
		_swing = 0.0
		_swing_vel = 0.0


func _build_view_data(item_id: String, fallback_name: String, inst_durability: int = -1) -> Dictionary:
	var sp := ItemCatalog.spec(item_id)
	var rarity := String(sp.get("rarity", "green"))
	var rdef: Dictionary = WorldData.RARITY_DEFS.get(rarity, WorldData.RARITY_DEFS["green"])
	var val := int(sp.get("base_value", 0))
	var w_g := int(sp.get("weight_g", 0))
	var w_txt := ("%.2f kg" % (float(w_g) / 1000.0)) if w_g >= 1000 else ("%dg" % w_g)
	var vol_txt := String(sp.get("vol_label", "%d格" % int(sp.get("vol", 1))))
	var tags: Array = sp.get("tags", [])
	var desc := String(sp.get("desc", "旧城中寻得的物品。"))
	var dur_txt := ""
	var dur_broken := false
	if sp.has("max_durability"):
		var max_d := int(sp.get("max_durability", 0))
		if max_d <= 0:
			dur_txt = "损坏"
			dur_broken = true
		else:
			var cur_d := inst_durability if inst_durability >= 0 else max_d
			dur_txt = "%d/%d" % [clampi(cur_d, 0, max_d), max_d]
	return {
		"name": String(sp.get("name", fallback_name)),
		"rarity": rarity,
		"r_col": rdef.col,
		"val_num": ("—" if val <= 0 else str(val)),
		"high_tier": rarity in ["purple", "gold", "red"],
		"dur_txt": dur_txt,
		"dur_broken": dur_broken,
		"weight_txt": w_txt,
		"vol_txt": vol_txt,
		"tags": tags,
		"desc": desc,
	}


func _wrap_text(font: Font, text: String, font_size: int, max_w: float) -> Array[String]:
	var lines: Array[String] = []
	if text.is_empty():
		return lines
	var cur := ""
	for i in text.length():
		var ch := text[i]
		if ch == "\n":
			lines.append(cur)
			cur = ""
			continue
		var cand := cur + ch
		if not cur.is_empty() and font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_w:
			lines.append(cur)
			cur = ch
		else:
			cur = cand
	if not cur.is_empty():
		lines.append(cur)
	return lines


func _draw_rarity_fastener(canvas: CanvasItem, pos: Vector2, rarity: String, r_col: Color, a: float) -> void:
	"""Realistic physical paper fastener matched to item rarity — zero padlock look!"""
	var col := Color(r_col.r, r_col.g, r_col.b, a)
	var hi := col.lightened(0.32)
	var dk := col.darkened(0.45)

	match rarity:
		"green":
			# Coated wire paperclip (double nested oval loops straddling the top edge!)
			var pts_s := PackedVector2Array([
				pos + Vector2(-4, -9), pos + Vector2(5, -9), pos + Vector2(7, 13),
				pos + Vector2(-3, 15), pos + Vector2(-5, 1), pos + Vector2(2, -1), pos + Vector2(2, 10),
			])
			var sh_pts := PackedVector2Array()
			for pt in pts_s:
				sh_pts.append(pt + Vector2(1.5, 2.0))
			canvas.draw_polyline(sh_pts, Color(0.08, 0.06, 0.04, 0.30 * a), 2.4)
			canvas.draw_polyline(pts_s, col, 2.3)
			canvas.draw_polyline(pts_s, hi, 0.9)
		"blue":
			# Translucent diagonal washi tape strip taped cleanly across the top-right corner!
			var tx := Transform2D(0.42, pos + Vector2(4.0, 2.0))
			var poly := PackedVector2Array([
				tx * Vector2(-18, -6), tx * Vector2(18, -6),
				tx * Vector2(16, 6), tx * Vector2(-16, 6),
			])
			canvas.draw_colored_polygon(poly, Color(r_col.r, r_col.g, r_col.b, 0.72 * a))
			canvas.draw_line(tx * Vector2(-17, -4), tx * Vector2(17, -4), Color(hi.r, hi.g, hi.b, 0.45 * a), 1.5)
		"purple":
			# Glossy enamel pushpin / thumbtack pinned right into the paper corner!
			canvas.draw_circle(pos + Vector2(2.5, 6.0), 7.5, Color(0.08, 0.06, 0.04, 0.32 * a))
			canvas.draw_circle(pos + Vector2(0.0, 4.0), 7.8, dk)
			canvas.draw_circle(pos + Vector2(0.0, 3.0), 6.8, col)
			canvas.draw_circle(pos + Vector2(-1.8, 1.0), 2.4, hi)
			canvas.draw_circle(pos + Vector2(0.0, 3.0), 2.0, dk * Color(1, 1, 1, 0.45))
		"gold":
			# Classic flared-jaw brass foldback clip (trapezoid clamping body + twin angled ears!)
			canvas.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-10, -1), pos + Vector2(12, -1),
				pos + Vector2(14, 13), pos + Vector2(-8, 13),
			]), Color(0.08, 0.06, 0.04, 0.30 * a))
			# Flared angled metal wings
			canvas.draw_line(pos + Vector2(-5, -1), pos + Vector2(-9, -11), hi, 1.8)
			canvas.draw_line(pos + Vector2(5, -1), pos + Vector2(9, -11), hi, 1.8)
			canvas.draw_line(pos + Vector2(-9, -11), pos + Vector2(9, -11), dk, 1.4)
			# Trapezoid clamping jaws (distinctly clip-shaped, NOT a flat box/lock!)
			var jaw := PackedVector2Array([
				pos + Vector2(-9, -2), pos + Vector2(9, -2),
				pos + Vector2(12, 11), pos + Vector2(-12, 11),
			])
			canvas.draw_colored_polygon(jaw, col)
			canvas.draw_rect(Rect2(pos + Vector2(-11.5, 8.5), Vector2(23.0, 3.2)), dk)
			canvas.draw_line(pos + Vector2(-8, 0), pos + Vector2(8, 0), hi, 1.4)
			jaw.append(jaw[0])
			canvas.draw_polyline(jaw, dk, 1.2)
		_:
			# Red / Secret: Stamped crimson wax seal puddle with embossed inner crest ring!
			var sp := pos + Vector2(0.0, 6.0)
			var wax := PackedVector2Array()
			for k in 14:
				var ang := float(k) / 14.0 * TAU
				var rad := 10.2 + sin(ang * 3.0 + 0.6) * 1.4 + cos(ang * 5.0) * 0.9
				wax.append(sp + Vector2(cos(ang) * rad, sin(ang) * rad * 0.94))
			var wax_sh := PackedVector2Array()
			for pt in wax:
				wax_sh.append(pt + Vector2(2.0, 2.5))
			canvas.draw_colored_polygon(wax_sh, Color(0.08, 0.05, 0.04, 0.36 * a))
			canvas.draw_colored_polygon(wax, dk)
			canvas.draw_circle(sp, 8.2, col)
			canvas.draw_arc(sp, 6.0, 0.0, TAU, 18, hi * Color(1, 1, 1, 0.72), 1.3)
			canvas.draw_arc(sp, 3.2, 0.0, TAU, 12, dk * Color(1, 1, 1, 0.65), 1.2)


func _draw_hanging_price_tag(canvas: CanvasItem, hole_anchor: Vector2, val_num: String, high_tier: bool, a: float, font: Font) -> void:
	"""Image-3-style chamfered amber-brown price tag hanging directly BELOW the bottom-left eyelet!
	Main card stays completely still; ONLY this hanging tag sways gently like a pendant."""
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# One-shot wobble on appear ONLY -> settles completely still (zero continuous swaying!)
	var sway := _swing * 0.95
	var cord_len := 13.0
	var tag_hole := hole_anchor + Vector2(sin(sway) * cord_len, cos(sway) * cord_len)

	# Punched brass-rimmed eyelet at the bottom-left corner of the light kraft sheet
	canvas.draw_circle(hole_anchor, 4.2, Color(0.68, 0.56, 0.34, a))
	canvas.draw_circle(hole_anchor, 2.3, Color(0.14, 0.11, 0.08, a))

	# Soft curved cord looping from the card's bottom-left eyelet to the tag's hole
	var mid_c := hole_anchor.lerp(tag_hole, 0.5) + Vector2(sin(sway) * 2.5 - 2.2, 1.2)
	var cord_pts := PackedVector2Array([hole_anchor, mid_c, tag_hole])
	canvas.draw_polyline(cord_pts, Color(0.12, 0.09, 0.07, 0.90 * a), 2.4)
	canvas.draw_polyline(cord_pts, Color(0.36, 0.28, 0.22, 0.55 * a), 0.9)

	var tw := maxf(54.0, font.get_string_size(val_num, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 34.0)
	var th := 24.0
	var hw := tw * 0.5
	var hh := th * 0.5
	var ch_l := 8.5
	var ch_r := 5.0

	# Align tag neatly BELOW the bottom-left edge (zero horizontal overflow past left card border!)
	var ang := sway * 1.15
	var tag_center := tag_hole + Vector2(hw - 8.0, 2.0)
	var xform := Transform2D(ang, tag_center)
	var make_poly := func(dx: float, dy: float, grow: float) -> PackedVector2Array:
		var g := grow
		return PackedVector2Array([
			xform * Vector2(-hw - g + ch_l + dx, -hh - g + dy),
			xform * Vector2(hw + g - ch_r + dx, -hh - g + dy),
			xform * Vector2(hw + g + dx, -hh - g + ch_r + dy),
			xform * Vector2(hw + g + dx, hh + g - ch_r + dy),
			xform * Vector2(hw + g - ch_r + dx, hh + g + dy),
			xform * Vector2(-hw - g + ch_l + dx, hh + g + dy),
			xform * Vector2(-hw - g + dx, hh + g - ch_l + dy),
			xform * Vector2(-hw - g + dx, -hh - g + ch_l + dy),
		])

	canvas.draw_colored_polygon(make_poly.call(2.0, 3.0, 0.0), Color(0.02, 0.02, 0.03, 0.40 * a))
	canvas.draw_colored_polygon(make_poly.call(0.0, 0.0, 0.0), Color(0.95, 0.90, 0.78, a))
	var fill_col := Color(0.76, 0.47, 0.14, a) if high_tier else Color(0.71, 0.42, 0.12, a)
	canvas.draw_colored_polygon(make_poly.call(0.0, 0.0, -2.2), fill_col)
	var inner_p: PackedVector2Array = make_poly.call(0.0, 0.0, -3.2)
	inner_p.append(inner_p[0])
	canvas.draw_polyline(inner_p, Color(0.38, 0.21, 0.07, 0.65 * a), 1.0)

	var hole_p := xform * Vector2(-hw + 8.0, 0.0)
	canvas.draw_circle(hole_p, 3.0, Color(0.11, 0.08, 0.06, a))

	canvas.draw_set_transform(xform.origin, ang, Vector2.ONE)
	if high_tier:
		var sx := lerpf(-hw + 14.0, hw - 14.0, _shimmer_t)
		canvas.draw_rect(Rect2(sx, -hh + 3.0, 7.0, th - 6.0), Color(1.0, 0.94, 0.68, 0.14 * a))
	# Tiny hammered gold nugget icon right before the price value (except for "—")
	if val_num != "—":
		var n_tex := ItemCatalog.hd_tex("gold_nugget_3")
		var n_sl := ItemCatalog.hd_slices("gold_nugget_3", 8)
		var nug_p := xform * Vector2(-hw + 16.0, 0.5)
		UiStackDraw.draw_icon_fitted(canvas, n_tex, n_sl, nug_p, 11.0, ang, Color(1.0, 1.0, 1.0, a))
		canvas.draw_set_transform(xform.origin, ang, Vector2.ONE)
		canvas.draw_string(font, Vector2(-hw + 24.0, 5.2), val_num, HORIZONTAL_ALIGNMENT_LEFT, tw - 28.0, 14, Color(0.99, 0.97, 0.93, a))
	else:
		canvas.draw_string(font, Vector2(-hw + 13.0, 5.2), val_num, HORIZONTAL_ALIGNMENT_CENTER, tw - 18.0, 14, Color(0.99, 0.97, 0.93, a))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_tag_pill(canvas: CanvasItem, font: Font, pos: Vector2, t_str: String, a: float) -> float:
	var tw := font.get_string_size(t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_TAG).x + 14.0
	var pr := Rect2(pos.x, pos.y, tw, TAB_H)
	canvas.draw_rect(Rect2(pr.position + Vector2(1.5, 2.0), pr.size), Color(0.02, 0.02, 0.04, 0.34 * a))
	canvas.draw_rect(pr, Color(0.16, 0.18, 0.26, 0.94 * a))
	canvas.draw_rect(pr, Color(0.38, 0.42, 0.56, 0.85 * a), false, 1.0)
	canvas.draw_string(font, Vector2(pos.x + 7.0, pos.y + 12.5), t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_TAG, Color(0.92, 0.94, 0.98, a))
	return tw


func _draw_order_rows(cv: CanvasItem, xf: Transform2D, spec: Dictionary, pouch: Array, a: float) -> void:
	var needs: Dictionary = spec.order_needs
	var rows := needs.keys()
	var gold := int(spec.get("order_gold", 0))
	rows.append("gold_nugget_3" if gold > 0 else spec.order_reward)
	var x := -CARD_W * 0.5 + PAD_X
	var ink := Color(0.24, 0.17, 0.11, a)
	var green := Color(0.08, 0.39, 0.25, a)
	for i in rows.size():
		var id := String(rows[i])
		var reward := i == needs.size()
		var y := HEADER_H + 39.0 + 28.0 * i
		var have := 0
		if not reward:
			for it in pouch:
				if it.id == id:
					have += int(it.get("count", 1))
		var need := maxi(1, gold) if reward else int(needs[id])
		var done := not reward and have >= need
		var color := green if done or reward else ink
		var name := String(ItemCatalog.spec(id).name)
		var qty := "×%d" % need if reward else "(%d/%d)" % [have, need]
		UiStackDraw.draw_icon_fitted(cv, ItemCatalog.hd_tex(id), ItemCatalog.hd_slices(id, 1),
			xf * Vector2(x + 11, y), 22.0 * xf.x.length(), 0.0, Color(1, 1, 1, a))
		cv.draw_set_transform_matrix(xf)
		if reward:
			cv.draw_line(Vector2(x, y - 14), Vector2(-x, y - 14), ink, 1.0)
			name = "报酬  " + name
		cv.draw_string(GameFonts.ui(), Vector2(x + 29, y + 5), name, HORIZONTAL_ALIGNMENT_LEFT, 102, 13, color)
		cv.draw_string(GameFonts.ui(), Vector2(-x - 69, y + 5), qty, HORIZONTAL_ALIGNMENT_RIGHT, 50, 13, color)
		if done:
			cv.draw_line(Vector2(-x - 14, y), Vector2(-x - 10, y + 4), green, 2)
			cv.draw_line(Vector2(-x - 10, y + 4), Vector2(-x - 2, y - 5), green, 2)


func draw_tag(canvas: CanvasItem, global_alpha: float, pouch: Array = [], basket: Rect2 = Rect2()) -> void:
	if _open_t <= 0.015 or _cached_item.is_empty():
		return
	var a := clampf(_open_t * 1.25, 0.0, 1.0) * global_alpha
	if a <= 0.01:
		return

	var font := GameFonts.ui()
	var title_font := GameFonts.title()
	var desc_font := GameFonts.narrative()
	var inner_w := CARD_W - PAD_X * 2.0
	var spec := ItemCatalog.spec(_cur_id)
	var order := spec.has("order_needs")
	var desc_lines: Array = [] if order else _wrap_text(desc_font, String(_cached_item.desc), FONT_DESC, inner_w)
	var tags: Array = _cached_item.tags
	var desc_h := maxf(LINE_H_DESC, float(desc_lines.size()) * LINE_H_DESC)
	var body_h := 28.0 + desc_h + 12.0
	if order:
		body_h = 35.0 + 28.0 * (1 + spec.order_needs.size())
	var total_h := HEADER_H + body_h

	# Position directly ABOVE the hovered item, clamped cleanly inside viewport!
	var lift := lerpf(24.0, 62.0, clampf(_open_t, 0.0, 1.10))
	var top_center := _anchor + Vector2(0.0, -lift - total_h)
	top_center.x = clampf(top_center.x, CARD_W * 0.5 + 48.0, _viewport.x - CARD_W * 0.5 - 24.0)
	# Keep the trading portrait and its speech bubble clear of the item details.
	if basket.has_area() and top_center.x + CARD_W * 0.5 > basket.position.x - 22.0:
		top_center.x = maxf(CARD_W * 0.5 + 16.0, basket.position.x - CARD_W * 0.5 - 24.0)
	if top_center.y < TAB_H + TAB_GAP + 18.0:
		top_center.y = TAB_H + TAB_GAP + 18.0

	var sc := lerpf(0.78, 1.0, clampf(_open_t, 0.0, 1.08))
	var base_xf := Transform2D(_swing, top_center).scaled_local(Vector2(sc, sc))
	canvas.draw_set_transform_matrix(base_xf)

	var left := -CARD_W * 0.5
	var right := CARD_W * 0.5
	var border_dark := Color(0.22, 0.16, 0.11, 0.96 * a)
	var ink := Color(0.18, 0.14, 0.10, a)
	var ink_soft := Color(0.38, 0.30, 0.22, a)
	var rarity := String(_cached_item.rarity)
	var r_col: Color = _cached_item.r_col
	var high_tier: bool = bool(_cached_item.high_tier)

	# ── 1. SEPARATED FLOATING DARK PILL TAGS ABOVE TOP BORDER (Image 2 style!) ──
	var tab_x := left + 2.0
	var tab_y := -TAB_GAP - TAB_H
	for t_i in tags.size():
		var t_str := String(tags[t_i])
		var tw := font.get_string_size(t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_TAG).x + 14.0
		if tab_x + tw > right - 26.0:
			break
		tab_x += draw_tag_pill(canvas, font, Vector2(tab_x, tab_y), t_str, a) + 5.0

	# ── 2. LOWER SHEET: LIGHT AGED KRAFT PAPER ──
	var lower_rect := Rect2(left, HEADER_H - 4.0, CARD_W, body_h + 4.0)
	canvas.draw_rect(Rect2(lower_rect.position + Vector2(4.0, 6.0), lower_rect.size), Color(0.02, 0.02, 0.03, 0.36 * a))
	canvas.draw_rect(lower_rect, Color(0.92, 0.88, 0.78, a))
	var ry := HEADER_H + 26.0
	while ry < total_h - 6.0:
		canvas.draw_line(Vector2(left + 8.0, ry), Vector2(right - 8.0, ry), Color(0.76, 0.69, 0.56, 0.36 * a), 1.0)
		ry += LINE_H_DESC
	var br := lower_rect.end
	canvas.draw_colored_polygon(PackedVector2Array([br + Vector2(-10, 0), br, br + Vector2(0, -10)]), Color(0.74, 0.67, 0.54, 0.62 * a))
	canvas.draw_line(br + Vector2(-10, 0), br + Vector2(0, -10), border_dark * Color(1, 1, 1, 0.55), 1.0)
	canvas.draw_rect(lower_rect, border_dark, false, 1.6)

	# Crisp inline icons: [Durability] (when applicable) BEFORE [Weight] (砝码) + [Volume] (背包)
	var mx := left + PAD_X
	var my := HEADER_H + 13.0
	var dur_str := String(_cached_item.get("dur_txt", ""))
	if not dur_str.is_empty():
		var d_col := Color(0.68, 0.22, 0.20, a) if bool(_cached_item.get("dur_broken", false)) else ink_soft
		# Mini shield/wrench durability badge icon
		var sh_pts := PackedVector2Array([
			Vector2(mx + 1.5, my - 4.0), Vector2(mx + 9.5, my - 4.0),
			Vector2(mx + 9.5, my + 0.5), Vector2(mx + 5.5, my + 4.8),
			Vector2(mx + 1.5, my + 0.5),
		])
		canvas.draw_colored_polygon(sh_pts, d_col)
		canvas.draw_line(Vector2(mx + 3.2, my - 1.5), Vector2(mx + 7.8, my - 1.5), Color(0.92, 0.88, 0.78, 0.45 * a), 1.0)
		mx += 13.0
		canvas.draw_string(font, Vector2(mx, HEADER_H + 17.0), dur_str, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_META, d_col)
		mx += font.get_string_size(dur_str, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_META).x + 14.0
	# 1) Mini iron calibration weight / kettlebell icon (砝码)
	canvas.draw_arc(Vector2(mx + 5.5, my - 3.5), 2.5, PI, TAU, 10, ink_soft, 1.3)
	var w_body := PackedVector2Array([
		Vector2(mx + 2.0, my - 2.2), Vector2(mx + 9.0, my - 2.2),
		Vector2(mx + 10.5, my + 4.5), Vector2(mx + 0.5, my + 4.5),
	])
	canvas.draw_colored_polygon(w_body, ink_soft)
	canvas.draw_line(Vector2(mx + 2.5, my - 0.5), Vector2(mx + 8.5, my - 0.5), Color(0.92, 0.88, 0.78, 0.45 * a), 1.0)
	mx += 14.0
	var w_str := String(_cached_item.weight_txt)
	canvas.draw_string(font, Vector2(mx, HEADER_H + 17.0), w_str, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_META, ink_soft)
	mx += font.get_string_size(w_str, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_META).x + 18.0
	# 2) Mini rucksack / backpack icon (背包)
	canvas.draw_arc(Vector2(mx + 5.5, my - 4.0), 2.4, PI, TAU, 10, ink_soft, 1.3)
	canvas.draw_rect(Rect2(mx + 0.8, my - 3.2, 9.4, 8.0), ink_soft)
	canvas.draw_rect(Rect2(mx + 0.8, my - 3.2, 9.4, 3.2), Color(0.28, 0.22, 0.16, 0.90 * a))
	canvas.draw_rect(Rect2(mx + 2.8, my + 1.2, 5.4, 2.8), Color(0.92, 0.88, 0.78, 0.40 * a))
	mx += 14.0
	canvas.draw_string(font, Vector2(mx, HEADER_H + 17.0), String(_cached_item.vol_txt), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_META, ink_soft)
	if order:
		_draw_order_rows(canvas, base_xf, spec, pouch, a)
	for li in desc_lines.size():
		canvas.draw_string(
			desc_font,
			Vector2(left + PAD_X, HEADER_H + 38.0 + float(li) * LINE_H_DESC),
			desc_lines[li],
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_DESC, ink
		)

	# ── 3. UPPER SHEET: DARK KRAFT PAPER WITH OLD FOLD CREASES ──
	var upper_rect := Rect2(left - 1.5, 0.0, CARD_W + 3.0, HEADER_H)
	canvas.draw_rect(Rect2(upper_rect.position.x + 2.0, upper_rect.end.y, upper_rect.size.x - 2.0, 4.5), Color(0.18, 0.12, 0.07, 0.28 * a))
	canvas.draw_rect(upper_rect, Color(0.73, 0.62, 0.45, a))
	canvas.draw_rect(Rect2(upper_rect.position, Vector2(upper_rect.size.x, 3.0)), Color(0.84, 0.74, 0.57, 0.65 * a))
	canvas.draw_line(Vector2(left + 12.0, 3.0), Vector2(left + 26.0, HEADER_H - 3.0), Color(0.56, 0.46, 0.31, 0.32 * a), 1.0)
	canvas.draw_line(Vector2(right - 44.0, 2.0), Vector2(right - 22.0, HEADER_H - 2.0), Color(0.56, 0.46, 0.31, 0.26 * a), 1.0)
	canvas.draw_line(Vector2(right - 24.0, 2.0), Vector2(right - 6.0, 18.0), Color(0.88, 0.79, 0.63, 0.35 * a), 1.0)
	canvas.draw_rect(upper_rect, border_dark, false, 1.8)

	# Item Name: stylized ZCOOL KuaiLe with crisp subtle cream highlight shadow for punchy hierarchy!
	var title_pos := Vector2(left + PAD_X, 27.0)
	canvas.draw_string(title_font, title_pos + Vector2(1.0, 1.0), String(_cached_item.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.95, 0.90, 0.78, 0.55 * a))
	canvas.draw_string(title_font, title_pos, String(_cached_item.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.08, 0.07, 0.06, a))

	# ── 4. RARITY-CODED REALISTIC PAPER FASTENER ON TOP-RIGHT CORNER ──
	_draw_rarity_fastener(canvas, Vector2(right - 22.0, 2.0), rarity, r_col, a)

	# ── 5. IMAGE-3-STYLE AMBER PRICE TAG HANGING DIRECTLY BELOW BOTTOM-LEFT EYELET ──
	if not order:
		var tag_hole_local := Vector2(left + 12.0, total_h - 6.0)
		_draw_hanging_price_tag(canvas, base_xf * tag_hole_local, String(_cached_item.val_num), high_tier, a, font)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
