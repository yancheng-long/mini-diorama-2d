class_name RvInteriorView
extends Node2D

# High-Precision 3x Elongated Cozy-Wasteland RV Interior (148x54 world units = 444x162 at 3x!):
# - Matches the iconic narrow-aisle camper layout: rear burnt-orange U-lounge, long upper sage/walnut
#   galley kitchen + mini-fridge, long lower tufted terracotta-orange leather sofa, sunlit oak corridor!
# - Identical depth-sorting & outline interaction logic to the Convenience Store:
#   back walls & kitchen sort behind player; lower sofa & front windowed wall sort cleanly in front!

var rv: RvSystem
var model_index: int = 0
var camera_rotation: float = 0.0
var hovered_kind: String = ""
var elapsed: float = 0.0


func _draw() -> void:
	if rv == null or rv.interior_t <= 0.008:
		return
	var t := clampf(rv.interior_t, 0.0, 1.06)
	var alpha := clampf(t * 1.35, 0.0, 1.0)
	var sc_pop := 0.86 + 0.14 * t
	var up_dir := Vector2.UP.rotated(camera_rotation)
	var down_dir := -up_dir
	var center := rv.pos

	# 1. Subtle peripheral dimming over the surrounding city street
	draw_rect(Rect2(center - Vector2(900.0, 600.0), Vector2(1800.0, 1200.0)), Color(0.014, 0.020, 0.034, 0.58 * alpha))

	# 2. Ground drop shadow + 3x Elongated Oak-Plank RV Floor (444x162 at 1/3 world scale = 148x54!)
	var floor_tex: Texture2D = WorldData.TEX_RV_FLOOR
	var fw := float(floor_tex.get_width()) / 3.0 * sc_pop
	var fh := float(floor_tex.get_height()) / 3.0 * sc_pop
	draw_rect(Rect2(center.x - fw * 0.5 + 3.0, center.y - fh * 0.5 + 5.0, fw, fh), Color(0.01, 0.015, 0.025, 0.65 * alpha))
	draw_texture_rect(floor_tex, Rect2(center.x - fw * 0.5, center.y - fh * 0.5, fw, fh), false, Color(1.0, 1.0, 1.0, alpha))

	# Front cab driver & passenger bucket seats + dashboard & steering wheel (far right x=+58)
	var cab_c := center + Vector2(58.0, 0.0) * sc_pop
	for sy in [-9.5, 9.5]:
		var sp := cab_c + Vector2(-2.0, sy) * sc_pop
		draw_rect(Rect2(sp - Vector2(4.2, 3.8) * sc_pop, Vector2(8.4, 7.6) * sc_pop), Color(0.24, 0.21, 0.19, alpha))
		draw_rect(Rect2(sp - Vector2(4.2, 3.8) * sc_pop, Vector2(2.4, 7.6) * sc_pop), Color(0.36, 0.30, 0.25, alpha))
	var dash_p := cab_c + Vector2(6.5, -9.5) * sc_pop
	draw_rect(Rect2(dash_p - Vector2(1.5, 4.8) * sc_pop, Vector2(3.0, 9.6) * sc_pop), Color(0.14, 0.16, 0.19, alpha))
	draw_circle(dash_p + Vector2(-2.0, 0.0) * sc_pop, 2.0 * sc_pop, Color(0.28, 0.30, 0.34, alpha))
	draw_rect(Rect2(dash_p + Vector2(0.0, -2.5) * sc_pop, Vector2(1.2, 2.0) * sc_pop), Color(0.32, 0.84, 0.56, 0.88 * alpha))

	# Interactive doorway floor markers (Exit Door & Front Cab Passage)
	var exit_p := center + rv.inner_exit_pos() * sc_pop
	var exit_col := Color(0.95, 0.80, 0.36, 0.62 * alpha) if hovered_kind == "rv_exit" else Color(0.74, 0.66, 0.44, 0.30 * alpha)
	draw_rect(Rect2(exit_p - Vector2(8.0, 2.2), Vector2(16.0, 4.4)), exit_col)

	var cab_p := center + rv.inner_cab_pos() * sc_pop
	var cab_col := Color(0.54, 0.86, 0.96, 0.68 * alpha) if hovered_kind == "rv_cab" else Color(0.46, 0.68, 0.82, 0.26 * alpha)
	draw_rect(Rect2(cab_p - Vector2(6.5, 5.5), Vector2(13.0, 11.0)), cab_col)

	# 3. Build SEGMENTED depth-sorted draw list (IDENTICAL to Convenience Store segmented walls!)
	# Splitting long walls & long furniture (kitchen/sofa) into short chunks guarantees 100% accurate
	# occlusion at ALL diagonal Q/E camera angles (0..360 deg) with ZERO popping or disappearing items!
	var wall_top_y := center.y - fh * 0.5
	var wall_bot_y := center.y + fh * 0.5
	var wall_left_x := center.x - fw * 0.5
	var cab_x0 := wall_left_x + fw * 0.835
	var cab_w := fw * 0.165
	var cab_top_y := wall_top_y + 4.6 * sc_pop
	var cab_bot_y := wall_bot_y - 4.6 * sc_pop
	var draw_list: Array[Dictionary] = []

	# Split long upper wall (0..0.84) into 4 short segments for exact diagonal depth sorting
	var top_segs := [
		{"x0": 0.00, "x1": 0.21, "wins": [Vector2(0.55, 0.96)]},
		{"x0": 0.21, "x1": 0.42, "wins": [Vector2(0.06, 0.72)]},
		{"x0": 0.42, "x1": 0.63, "wins": [Vector2(0.10, 0.78)]},
		{"x0": 0.63, "x1": 0.84, "wins": [Vector2(0.12, 0.68)]},
	]
	for seg in top_segs:
		var sx := wall_left_x + fw * float(seg.x0)
		var sw_s := fw * (float(seg.x1) - float(seg.x0))
		var mid := Vector2(sx + sw_s * 0.5, wall_top_y + 1.5 * sc_pop)
		draw_list.append({
			"kind": "wall_seg", "origin": Vector2(sx, wall_top_y), "size": Vector2(sw_s, 3.0 * sc_pop),
			"wins": seg.wins, "vert": false, "front": down_dir.dot(Vector2(0, -1)) > 0.15,
			"depth": down_dir.dot(mid),
		})

	# Split long lower wall (0..0.68 + 0.80..0.84 around side camper door) into 4 short segments
	var bot_segs := [
		{"x0": 0.00, "x1": 0.22, "wins": [Vector2(0.55, 0.95)]},
		{"x0": 0.22, "x1": 0.45, "wins": [Vector2(0.08, 0.82)]},
		{"x0": 0.45, "x1": 0.68, "wins": [Vector2(0.12, 0.82)]},
		{"x0": 0.80, "x1": 0.84, "wins": []},
	]
	for seg in bot_segs:
		var sx := wall_left_x + fw * float(seg.x0)
		var sw_s := fw * (float(seg.x1) - float(seg.x0))
		var mid := Vector2(sx + sw_s * 0.5, wall_bot_y - 1.5 * sc_pop)
		draw_list.append({
			"kind": "wall_seg", "origin": Vector2(sx, wall_bot_y - 3.0 * sc_pop), "size": Vector2(sw_s, 3.0 * sc_pop),
			"wins": seg.wins, "vert": false, "front": down_dir.dot(Vector2(0, 1)) > 0.15,
			"depth": down_dir.dot(mid),
		})

	# Split rear left wall into 2 segments + front cab walls & windshield
	for li in 2:
		var sy := wall_top_y + fh * (0.0 if li == 0 else 0.5)
		var sh_s := fh * 0.5
		var mid := Vector2(wall_left_x + 1.5 * sc_pop, sy + sh_s * 0.5)
		draw_list.append({
			"kind": "wall_seg", "origin": Vector2(wall_left_x, sy), "size": Vector2(3.0 * sc_pop, sh_s),
			"wins": [Vector2(0.36, 0.96)] if li == 0 else [Vector2(0.04, 0.64)], "vert": true,
			"front": down_dir.dot(Vector2(-1, 0)) > 0.15, "depth": down_dir.dot(mid),
		})
	draw_list.append({
		"kind": "wall_seg", "origin": Vector2(cab_x0, cab_top_y), "size": Vector2(cab_w, 2.6 * sc_pop),
		"wins": [Vector2(0.18, 0.82)], "vert": false, "front": down_dir.dot(Vector2(0, -1)) > 0.15,
		"depth": down_dir.dot(Vector2(cab_x0 + cab_w * 0.5, cab_top_y)),
	})
	draw_list.append({
		"kind": "wall_seg", "origin": Vector2(cab_x0, cab_bot_y - 2.6 * sc_pop), "size": Vector2(cab_w, 2.6 * sc_pop),
		"wins": [Vector2(0.18, 0.82)], "vert": false, "front": down_dir.dot(Vector2(0, 1)) > 0.15,
		"depth": down_dir.dot(Vector2(cab_x0 + cab_w * 0.5, cab_bot_y)),
	})
	draw_list.append({
		"kind": "wall_seg", "origin": Vector2(wall_left_x + fw - 2.8 * sc_pop, cab_top_y), "size": Vector2(2.8 * sc_pop, cab_bot_y - cab_top_y),
		"wins": [Vector2(0.12, 0.88)], "vert": true, "front": down_dir.dot(Vector2(1, 0)) > 0.15,
		"depth": down_dir.dot(Vector2(wall_left_x + fw, center.y)),
	})

	# Split long furniture (kitchen & orange sofa) into 4 X-chunks & rear lounge into 2 Y-chunks for exact diagonal sorting!
	var px_3x := (1.0 / 3.0) * sc_pop
	var max_kitchen_depth := -1e9
	for pr in rv.inner_props:
		var pname := String(pr.name)
		var ptex: Texture2D = pr.tex
		var pslices: int = int(pr.slices)
		var sw := float(ptex.get_width()) / float(pslices)
		var sh := float(ptex.get_height())
		var wp := center + Vector2(pr.pos) * sc_pop
		if pname in ["kitchen", "sofa"]:
			var chunks := 4
			var cw := sw / float(chunks)
			for ci in chunks:
				var cx_off := ((float(ci) + 0.5) / float(chunks) - 0.5) * sw * px_3x
				var cpos := wp + Vector2(cx_off, 0.0)
				var cdepth := down_dir.dot(cpos)
				if pname == "kitchen":
					max_kitchen_depth = maxf(max_kitchen_depth, cdepth)
				draw_list.append({
					"kind": "prop_chunk", "name": pname, "tex": ptex, "slices": pslices,
					"sub": Rect2(float(ci) * cw, 0.0, cw, sh), "pos": cpos, "depth": cdepth,
				})
		elif pname == "lounge":
			var chunks := 2
			var ch := sh / float(chunks)
			for ci in chunks:
				var cy_off := ((float(ci) + 0.5) / float(chunks) - 0.5) * sh * px_3x
				var cpos := wp + Vector2(0.0, cy_off)
				draw_list.append({
					"kind": "prop_chunk", "name": pname, "tex": ptex, "slices": pslices,
					"sub": Rect2(0.0, float(ci) * ch, sw, ch), "pos": cpos, "depth": down_dir.dot(cpos),
				})
		else:
			draw_list.append({
				"kind": "prop_chunk", "name": pname, "tex": ptex, "slices": pslices,
				"sub": Rect2(0.0, 0.0, sw, sh), "pos": wp, "depth": down_dir.dot(wp),
			})

	# Counter pickups ALWAYS sort strictly ABOVE the kitchen counter they rest on (NEVER disappear under it!)
	for pk in rv.inner_pickups:
		if pk.collected:
			continue
		var pwp := center + Vector2(pk.pos) * sc_pop
		var ptex: Texture2D = WorldData.TEX_BOTTLE if String(pk.kind) == "bottle" else WorldData.TEX_BATTERY
		var pslices := 5 if String(pk.kind) == "bottle" else 4
		draw_list.append({
			"kind": "pickup", "ref": pk, "tex": ptex, "slices": pslices,
			"pos": pwp, "z_off": float(pk.z_offset),
			"depth": maxf(down_dir.dot(pwp), max_kitchen_depth) + 3.0,
		})

	var pl_wp := center + rv.inner_player_pos * sc_pop
	draw_list.append({"kind": "player", "pos": pl_wp, "depth": down_dir.dot(pl_wp)})
	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.depth) < float(b.depth))

	for item in draw_list:
		var k := String(item.kind)
		if k == "wall_seg":
			_draw_camper_wall_seg(Vector2(item.origin), Vector2(item.size), item.wins, bool(item.vert), up_dir, bool(item.front), sc_pop, alpha)
		elif k == "prop_chunk":
			var ptex: Texture2D = item.tex
			var pslices: int = int(item.slices)
			var sw := float(ptex.get_width()) / float(pslices)
			var sub: Rect2 = item.sub
			var dst := Rect2(-sub.size.x * 0.5, -sub.size.y * 0.5, sub.size.x, sub.size.y)
			var step := 0.56 * sc_pop
			var is_hov := (hovered_kind == String(item.name))
			# Subtle contact shadow
			draw_set_transform(Vector2(item.pos) + Vector2(1.2, 2.0), 0.0, Vector2(px_3x, px_3x))
			draw_texture_rect_region(ptex, dst, Rect2(sub.position.x, sub.position.y, sub.size.x, sub.size.y), Color(0.01, 0.02, 0.03, 0.36 * alpha))
			if is_hov:
				for d_off in [Vector2(0.8, 0), Vector2(-0.8, 0), Vector2(0, 0.8), Vector2(0, -0.8)]:
					for s_i in [0, pslices - 1]:
						var src_o := Rect2(float(s_i) * sw + sub.position.x, sub.position.y, sub.size.x, sub.size.y)
						draw_set_transform(Vector2(item.pos) + up_dir * (float(s_i) * step) + d_off, 0.0, Vector2(px_3x, px_3x))
						draw_texture_rect_region(ptex, dst, src_o, Color(1.0, 0.92, 0.62, 0.60 * alpha))
			for s_i in pslices:
				var src := Rect2(float(s_i) * sw + sub.position.x, sub.position.y, sub.size.x, sub.size.y)
				draw_set_transform(Vector2(item.pos) + up_dir * (float(s_i) * step), 0.0, Vector2(px_3x, px_3x))
				draw_texture_rect_region(ptex, dst, src, Color(1.0, 1.0, 1.0, alpha))
		elif k == "pickup":
			var ptex: Texture2D = item.tex
			var pslices: int = int(item.slices)
			var sw := float(ptex.get_width()) / float(pslices)
			var sh := float(ptex.get_height())
			var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
			var z_base := float(item.z_off) * sc_pop
			var p_ref: Dictionary = item.ref
			var in_r := rv.inner_player_pos.distance_to(Vector2(p_ref.pos)) <= 28.0
			if in_r:
				for d_off in [Vector2(0.65, 0), Vector2(-0.65, 0), Vector2(0, 0.65), Vector2(0, -0.65)]:
					for s_i in pslices:
						var src_o := Rect2(float(s_i) * sw, 0.0, sw, sh)
						draw_set_transform(Vector2(item.pos) + up_dir * (z_base + float(s_i) * 0.85 * sc_pop) + d_off, 0.0, Vector2(sc_pop, sc_pop))
						draw_texture_rect_region(ptex, dst, src_o, Color(1.0, 0.94, 0.68, 0.72 * alpha))
			for s_i in pslices:
				var src := Rect2(float(s_i) * sw, 0.0, sw, sh)
				draw_set_transform(Vector2(item.pos) + up_dir * (z_base + float(s_i) * 0.85 * sc_pop), 0.0, Vector2(sc_pop, sc_pop))
				draw_texture_rect_region(ptex, dst, src, Color(1.0, 1.0, 1.0, alpha))
		else:
			_draw_refined_player(Vector2(item.pos), sc_pop, alpha, up_dir)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. Warm sunlit Airstream-style interior glow (warm lantern + soft golden window light!)
	var flicker := 0.94 + 0.06 * sin(elapsed * 12.0)
	var glow_tex: Texture2D = LightLayer2D.GLOW_TEX
	var lantern_p := center + Vector2(8.0, -18.0) * sc_pop + up_dir * (7.0 * sc_pop)
	var lr1 := 44.0 * sc_pop
	var cr := 72.0 * sc_pop
	draw_texture_rect(glow_tex, Rect2(lantern_p - Vector2(lr1, lr1), Vector2(lr1 * 2.0, lr1 * 2.0)), false, Color(1.0, 0.82, 0.44, 0.24 * flicker * alpha))
	draw_texture_rect(glow_tex, Rect2(center - Vector2(cr, cr * 0.65), Vector2(cr * 2.0, cr * 1.3)), false, Color(1.0, 0.86, 0.56, 0.14 * alpha))


func _draw_camper_wall_seg(origin: Vector2, size: Vector2, win_spans: Array, is_vertical: bool, up_dir: Vector2, is_front_facing: bool, sc_pop: float, alpha: float) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 20-layer true 2.5D sprite-stacked camper walls extruding strictly along up_dir (works at ALL camera angles!)
	# Includes solid lower wainscot (0..6), real translucent panoramic glass windows (7..16), and upper valance/roof trim (17..19)!
	var layers := 20
	var step := 0.82 * sc_pop
	var wall_a := (0.62 if is_front_facing else 1.0) * alpha
	for wl in layers:
		var off := up_dir * (float(wl) * step)
		var f := float(wl) / float(layers - 1)
		var wcol := Color(0.58, 0.55, 0.49).lerp(Color(0.88, 0.85, 0.78), f)
		wcol.a = wall_a
		var in_win_h := (wl >= 7 and wl <= 16)
		if not in_win_h or win_spans.is_empty():
			draw_rect(Rect2(origin + off, size), wcol)
			# Wooden Venetian blind valence strip right above glass windows (wl == 17)
			if wl == 17 and not win_spans.is_empty():
				for sp in win_spans:
					var w0 := float(sp.x)
					var w1 := float(sp.y)
					var r_val := Rect2(origin + off + Vector2(0.0, size.y * w0), Vector2(size.x, size.y * (w1 - w0))) if is_vertical else Rect2(origin + off + Vector2(size.x * w0, 0.0), Vector2(size.x * (w1 - w0), size.y))
					draw_rect(r_val, Color(0.46, 0.28, 0.16, wall_a))
		else:
			# Split wall around translucent glass window panes!
			var cur := 0.0
			for sp in win_spans:
				var w0 := float(sp.x)
				var w1 := float(sp.y)
				if w0 > cur:
					var r_sol := Rect2(origin + off + Vector2(0.0, size.y * cur), Vector2(size.x, size.y * (w0 - cur))) if is_vertical else Rect2(origin + off + Vector2(size.x * cur, 0.0), Vector2(size.x * (w0 - cur), size.y))
					draw_rect(r_sol, wcol)
				# Translucent tinted panoramic RV glass pane + crisp dark aluminum frame!
				var r_gl := Rect2(origin + off + Vector2(0.0, size.y * w0), Vector2(size.x, size.y * (w1 - w0))) if is_vertical else Rect2(origin + off + Vector2(size.x * w0, 0.0), Vector2(size.x * (w1 - w0), size.y))
				var gl_col := Color(0.52, 0.74, 0.86, 0.42 * wall_a) if (wl == 12 or wl == 13) else Color(0.32, 0.52, 0.64, 0.34 * wall_a)
				if wl == 7 or wl == 16:
					gl_col = Color(0.20, 0.24, 0.28, 0.92 * wall_a)
				draw_rect(r_gl, gl_col)
				cur = w1
			if cur < 1.0:
				var r_end := Rect2(origin + off + Vector2(0.0, size.y * cur), Vector2(size.x, size.y * (1.0 - cur))) if is_vertical else Rect2(origin + off + Vector2(size.x * cur, 0.0), Vector2(size.x * (1.0 - cur), size.y))
				draw_rect(r_end, wcol)


func _draw_refined_player(wp: Vector2, sc_pop: float, alpha: float, up_dir: Vector2) -> void:
	# 3x-Refined Dense-Slice Sprite-Stacked Player inside the RV (48 interpolated sub-layers + snug backpack!)
	var ptex: Texture2D = WorldData.TEX_OUTFITS[model_index % WorldData.TEX_OUTFITS.size()]
	var sw := float(ptex.get_width()) / 24.0
	var sh := float(ptex.get_height()) / 15.0
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var psc := Vector2(1.04, 1.04) * sc_pop
	var sub_step := 0.41 * sc_pop

	draw_circle(wp + Vector2(0.8, 1.4), 5.0 * sc_pop, Color(0.01, 0.02, 0.03, 0.36 * alpha))

	for sub in 48:
		var s_i := sub / 2
		var is_upper := s_i >= 12
		var row_use := rv.inner_row
		var rot_use := rv.inner_player_angle if is_upper else rv.inner_lower_angle
		var src := Rect2(float(s_i) * sw, float(row_use) * sh, sw, sh)
		var shade := 0.86 + 0.16 * (float(sub) / 47.0)
		var mod := Color(shade * 1.04, shade * 1.0, shade * 0.94, alpha)
		draw_set_transform(wp + up_dir * (float(sub) * sub_step), rot_use, psc)
		draw_texture_rect_region(ptex, dst, src, mod)

	var facing := Vector2.RIGHT.rotated(rv.inner_player_angle)
	var btex: Texture2D = WorldData.TEX_WEAR_BACKPACK
	var bsw := float(btex.get_width()) / 6.0
	var bsh := float(btex.get_height())
	var bdst := Rect2(-bsw * 0.5, -bsh * 0.5, bsw, bsh)
	var bpos := wp - facing * (2.0 * sc_pop)
	for bs in 12:
		var bi := bs / 2
		var bsrc := Rect2(float(bi) * bsw, 0.0, bsw, bsh)
		draw_set_transform(bpos + up_dir * ((10.2 + float(bs) * 0.41) * sc_pop), rv.inner_player_angle, psc)
		draw_texture_rect_region(btex, bdst, bsrc, Color(0.95, 0.94, 0.92, alpha))
