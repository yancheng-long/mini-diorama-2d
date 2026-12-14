extends SceneTree

# 2.5D sprite-stacked sticky notes (小便签) for order merchants:
# - supply (林姨): pale cream-yellow sticky note + muted terracotta masking tape at top
# - repair (老周): pale mint-sage sticky note + muted slate-teal masking tape at top
# Both feature a subtle curled-up bottom-right corner, ruled checklist lines, checkboxes & torn tape.

func _hash(x: int, y: int, s: int) -> float:
	var n := (x * 374761393 + y * 668265263 + s * 1442695041) & 0x7fffffff
	n = ((n >> 13) ^ n) * 1274126177
	n = (n >> 16) ^ n
	return float(n & 0xffff) / 65535.0


func _initialize() -> void:
	for kind in ["supply", "repair"]:
		var is_sup: bool = (kind == "supply")
		# Palette: low-saturation lived-in sticky paper + torn masking tape + ink
		var paper_base := Color("efe2a8") if is_sup else Color("cfe2d0")
		var paper_edge := Color("cdb974") if is_sup else Color("9db8a0")
		var paper_curl := Color("fbf2cb") if is_sup else Color("e5f2e6")
		var paper_glue := Color("dfd08e") if is_sup else Color("b7cfb9")
		var tape_main  := Color("b84c3e") if is_sup else Color("36786e")
		var tape_hi    := Color("d26d5f") if is_sup else Color("56998f")
		var tape_dk    := Color("873227") if is_sup else Color("23524b")
		var ink_main   := Color("543f2c") if is_sup else Color("2c423b")
		var ink_rule   := Color("d5c486") if is_sup else Color("a8c2aa")

		# ── 1. HD Backpack / UI Interactive Sticky Note: 26 x 28 per slice, 4 slices ──
		var sw := 26
		var sh := 28
		var slices := 4
		for done_variant in [false, true]:
			var sheet := Image.create(sw * slices, sh, false, Image.FORMAT_RGBA8)
			sheet.fill(Color(0, 0, 0, 0))

			var chk_c := Vector2(12.5, 14.5)
			var chk_pts := {
				Vector2i(8, 14): true, Vector2i(9, 15): true, Vector2i(10, 16): true, Vector2i(11, 17): true,
				Vector2i(12, 16): true, Vector2i(13, 15): true, Vector2i(14, 14): true, Vector2i(15, 13): true,
				Vector2i(16, 12): true, Vector2i(17, 11): true,
				Vector2i(8, 15): true, Vector2i(9, 16): true, Vector2i(10, 17): true, Vector2i(11, 18): true,
				Vector2i(12, 17): true, Vector2i(13, 16): true, Vector2i(14, 15): true, Vector2i(15, 14): true,
				Vector2i(16, 13): true, Vector2i(17, 12): true,
			}

			# Note body spans x: 2..23 (22px wide), y: 4..25 (22px tall)
			# Masking tape strip sits centered across top edge: x: 8..17, y: 1..6 (with torn edges)
			# Bottom-right corner dog-ear curl: triangle where (x - 19) + (y - 21) >= 4
			for y in sh:
				for x in sw:
					var in_note := (x >= 2 and x <= 23 and y >= 4 and y <= 25)
					var curl_dist := (x - 19) + (y - 21)
					var is_curl_cut := (curl_dist >= 5 and x >= 19 and y >= 21)   # empty space beneath lifted tip
					var is_curl_fold := (curl_dist >= 1 and curl_dist <= 4 and x >= 19 and y >= 21)
					var is_border := (x == 2 or x == 23 or y == 4 or y == 25)
					var grain := (_hash(x, y, 7 if is_sup else 13) - 0.5) * 0.055
					var p_col := Color(
						clampf(paper_base.r + grain, 0.0, 1.0),
						clampf(paper_base.g + grain, 0.0, 1.0),
						clampf(paper_base.b + grain, 0.0, 1.0),
						1.0
					)

					# Masking tape with slightly jagged torn left/right ends
					var tape_l := 8 + (1 if (y == 2 or y == 5) else 0)
					var tape_r := 17 - (1 if (y == 1 or y == 4) else 0)
					var in_tape := (y >= 1 and y <= 6 and x >= tape_l and x <= tape_r)
					var seal_d := Vector2(x, y).distance_to(chk_c)

					# Slice 0: subtle bottom shadow backing (flat pad base)
					if in_note and not is_curl_cut:
						var b_col := paper_edge.darkened(0.18)
						if is_curl_fold:
							b_col = paper_edge.darkened(0.32)
						sheet.set_pixel(x, y, b_col)

					# Slice 1: main paper thickness layer
					if in_note and not is_curl_cut:
						var m_col := paper_edge if is_border else p_col.darkened(0.05)
						if y <= 7 and not is_border:
							m_col = paper_glue
						if is_curl_fold:
							m_col = paper_edge.darkened(0.12)
						sheet.set_pixel(sw + x, y, m_col)

					# Slice 2: crisp top written sticky-note face + checkboxes + ink lines (+ baked green seal shadow when done!)
					if in_note and not is_curl_cut:
						var t_col := paper_edge if is_border else p_col
						if y <= 7 and not is_border:
							t_col = paper_glue
						if not is_border and y in [10, 15, 20]:
							t_col = ink_rule
						if curl_dist == 0 and x >= 19 and y >= 21:
							t_col = paper_edge.darkened(0.16)
						var row_ys := [10, 14, 18]
						for ri in row_ys.size():
							var ry: int = row_ys[ri]
							if x >= 5 and x <= 7 and y >= ry - 1 and y <= ry + 1:
								if x == 6 and y == ry:
									t_col = Color("288e4a") if done_variant else (tape_main if ri == 0 else p_col)
								else:
									t_col = ink_main
							var line_end := 19 if ri == 0 else (16 if ri == 1 else 14)
							if y == ry and x >= 9 and x <= line_end:
								if not (x in [12, 16] and ri == 1):
									t_col = ink_main
							if ri == 0 and y == ry - 2 and x >= 9 and x <= 14:
								t_col = ink_main.lightened(0.25)
						if x >= 5 and x <= 6 and y >= 22 and y <= 23:
							t_col = tape_main
						if in_tape:
							t_col = tape_main.darkened(0.12)
							if y == 6:
								t_col = t_col.darkened(0.18)
						if done_variant and seal_d <= 7.2:
							t_col = Color("184f2b") if seal_d > 5.8 else Color("2c9a52")
						sheet.set_pixel(sw * 2 + x, y, t_col)

					# Slice 3: raised curled bottom-right corner tip + raised torn masking tape strip (+ baked cream checkmark when done!)
					if in_tape:
						var tc := tape_main
						if y == 1 or x == tape_l:
							tc = tape_hi
						elif y == 6 or x == tape_r:
							tc = tape_dk
						elif y == 3:
							tc = tape_main.lightened(0.12)
						sheet.set_pixel(sw * 3 + x, y, tc)
					if in_note and is_curl_fold:
						var cc := paper_curl if curl_dist >= 3 else paper_base
						if curl_dist == 1:
							cc = paper_edge
						sheet.set_pixel(sw * 3 + x, y, cc)
					if done_variant and seal_d <= 6.8:
						var sc := Color("38b865") if seal_d > 5.6 else Color("2d9e54")
						if chk_pts.has(Vector2i(x, y)):
							sc = Color("f8fbf2")
						sheet.set_pixel(sw * 3 + x, y, sc)

			var suffix := "_done_scroll.res" if done_variant else "_scroll.res"
			var err := ResourceSaver.save(
				ImageTexture.create_from_image(sheet),
				"res://assets/sprites/order_" + kind + suffix,
				ResourceSaver.FLAG_COMPRESS
			)
			if err != OK:
				push_error("Failed saving HD sticky note: " + kind + suffix)
				quit(1)
				return

		# ── 2. Overhead / World Tiny Sticky Note: 6 x 7 per slice, 2 slices (passes Rule 1 <= 8x8!) ──
		var tw := 6
		var th := 7
		var tiny := Image.create(tw * 2, th, false, Image.FORMAT_RGBA8)
		tiny.fill(Color(0, 0, 0, 0))
		for y in th:
			for x in tw:
				var in_body := (x >= 0 and x <= 5 and y >= 1 and y <= 6)
				var is_cut := (x == 5 and y == 6)
				if in_body and not is_cut:
					# Slice 0: resting base edge
					tiny.set_pixel(x, y, paper_edge.darkened(0.10))
					# Slice 1: written top face + ink dashes + curled corner
					var top_c := paper_base
					if x == 4 and y == 5:
						top_c = paper_curl
					elif y == 3 and x in [1, 2, 3, 4]:
						top_c = ink_main
					elif y == 4 and x in [1, 2]:
						top_c = ink_main
					tiny.set_pixel(tw + x, y, top_c)
				# Top masking tape dab on both slices for instant readability on dark roads/floors
				if y <= 1 and x in [2, 3]:
					tiny.set_pixel(x, y, tape_dk)
					tiny.set_pixel(tw + x, y, tape_hi if y == 0 else tape_main)

		var err_w := ResourceSaver.save(
			ImageTexture.create_from_image(tiny),
			"res://assets/sprites/order_" + kind + "_scroll_world.res",
			ResourceSaver.FLAG_COMPRESS
		)
		if err_w != OK:
			push_error("Failed saving world sticky note: " + kind)
			quit(1)
			return
	print("GENERATED sticky note order sprite stacks (HD 26x28x4, World 6x7x2)")
	quit(0)
