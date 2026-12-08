class_name RvInteriorView
extends Node2D

# High-Precision 3x Wasteland RV Interior Renderer (Convenience-Store-Sized 116x72 world units = 348x216 at 3x!):
# - Renders smoothly centered over the RV with ZERO scene reload & ZERO stutter!
# - Subtly dims the surrounding wasteland street while lighting the cozy cluttered RV cabin
# - Depth-sorts 3x HD sprite-stacked furniture & a 3x-refined dense-slice player character!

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
	var sc_pop := 0.84 + 0.16 * t
	var up_dir := Vector2.UP.rotated(camera_rotation)
	var center := rv.pos

	# 1. Subtle peripheral dimming over the surrounding city street (keeps wasteland context softly visible!)
	draw_rect(Rect2(center - Vector2(900.0, 600.0), Vector2(1800.0, 1200.0)), Color(0.014, 0.020, 0.034, 0.58 * alpha))

	# 2. Ground drop shadow + 3x Precision RV Floor (348x216 rendered at 1/3 world scale = 116x72!)
	var floor_tex: Texture2D = WorldData.TEX_RV_FLOOR
	var fw := float(floor_tex.get_width()) / 3.0 * sc_pop
	var fh := float(floor_tex.get_height()) / 3.0 * sc_pop
	draw_rect(Rect2(center.x - fw * 0.5 + 3.0, center.y - fh * 0.5 + 5.0, fw, fh), Color(0.01, 0.015, 0.025, 0.65 * alpha))
	draw_texture_rect(floor_tex, Rect2(center.x - fw * 0.5, center.y - fh * 0.5, fw, fh), false, Color(1.0, 1.0, 1.0, alpha))

	# 2b. Extruded 3D camper back/side cutaway walls (6 stacked layers) + cab driver seats & steering wheel!
	var wall_top_y := center.y - fh * 0.5
	var wall_left_x := center.x - fw * 0.5
	for wl in 6:
		var wy := wall_top_y - float(wl) * 1.15 * sc_pop
		var f := float(wl) / 5.0
		var wcol := Color(0.18, 0.20, 0.24).lerp(Color(0.36, 0.39, 0.44), f)
		wcol.a = alpha
		# Back camper wall (left-to-cab)
		draw_rect(Rect2(wall_left_x, wy, fw * 0.79, 3.2 * sc_pop), wcol)
		# Left rear wall
		draw_rect(Rect2(wall_left_x, wy, 3.2 * sc_pop, fh), wcol)
		# Window cutouts on top wall (slices 2..4)
		if wl >= 2 and wl <= 4:
			draw_rect(Rect2(wall_left_x + fw * 0.14, wy, fw * 0.18, 2.8 * sc_pop), Color(0.24, 0.38, 0.48, alpha))
			draw_rect(Rect2(wall_left_x + fw * 0.44, wy, fw * 0.19, 2.8 * sc_pop), Color(0.24, 0.38, 0.48, alpha))

	# Front cab driver & passenger seats + steering wheel + cluttered floor details!
	var cab_c := center + Vector2(45.0, 0.0) * sc_pop
	for sy in [-11.0, 11.0]:
		var sp := cab_c + Vector2(-2.0, sy) * sc_pop
		draw_rect(Rect2(sp - Vector2(4.5, 4.0) * sc_pop, Vector2(9.0, 8.0) * sc_pop), Color(0.22, 0.20, 0.19, alpha))
		draw_rect(Rect2(sp - Vector2(4.5, 4.0) * sc_pop, Vector2(2.6, 8.0) * sc_pop), Color(0.32, 0.28, 0.25, alpha))
	# Steering wheel & glowing dash gauges in front of driver seat (top seat)
	var dash_p := cab_c + Vector2(6.0, -11.0) * sc_pop
	draw_rect(Rect2(dash_p - Vector2(1.5, 5.0) * sc_pop, Vector2(3.0, 10.0) * sc_pop), Color(0.14, 0.16, 0.19, alpha))
	draw_circle(dash_p + Vector2(-2.0, 0.0) * sc_pop, 2.2 * sc_pop, Color(0.26, 0.28, 0.32, alpha))
	draw_rect(Rect2(dash_p + Vector2(0.0, -3.0) * sc_pop, Vector2(1.2, 2.2) * sc_pop), Color(0.32, 0.84, 0.56, 0.85 * alpha))

	# Interactive doorway floor accents (Exit Door & Front Cab Passage)
	var exit_p := center + rv.inner_exit_pos() * sc_pop
	var exit_col := Color(0.95, 0.80, 0.36, 0.55 * alpha) if hovered_kind == "rv_exit" else Color(0.74, 0.66, 0.44, 0.28 * alpha)
	draw_rect(Rect2(exit_p - Vector2(9.0, 2.5), Vector2(18.0, 5.0)), exit_col)

	var cab_p := center + rv.inner_cab_pos() * sc_pop
	var cab_col := Color(0.54, 0.86, 0.96, 0.52 * alpha) if hovered_kind == "rv_cab" else Color(0.46, 0.62, 0.74, 0.24 * alpha)
	draw_rect(Rect2(cab_p - Vector2(4.0, 8.0), Vector2(8.0, 16.0)), cab_col)

	# 3. Collect & depth-sort all 3x HD sprite-stacked interior furniture + 3x-refined player!
	var draw_list: Array[Dictionary] = []
	for pr in rv.inner_props:
		var wp := center + Vector2(pr.pos) * sc_pop
		draw_list.append({
			"kind": "prop", "name": String(pr.name), "tex": pr.tex, "slices": int(pr.slices),
			"pos": wp, "depth": wp.y,
		})
	var pl_wp := center + rv.inner_player_pos * sc_pop
	draw_list.append({"kind": "player", "pos": pl_wp, "depth": pl_wp.y})
	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.depth) < float(b.depth))

	var px_3x := (1.0 / 3.0) * sc_pop
	for item in draw_list:
		if String(item.kind) == "prop":
			var ptex: Texture2D = item.tex
			var pslices: int = int(item.slices)
			var sw := float(ptex.get_width()) / float(pslices)
			var sh := float(ptex.get_height())
			var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
			var step := 0.58 * sc_pop
			# Subtle contact shadow
			draw_set_transform(Vector2(item.pos) + Vector2(1.4, 2.2), 0.0, Vector2(px_3x, px_3x))
			draw_texture_rect_region(ptex, dst, Rect2(0.0, 0.0, sw, sh), Color(0.01, 0.02, 0.03, 0.42 * alpha))
			# Full 3x HD sprite-stack!
			var hl := 1.15 if (hovered_kind == String(item.name)) else 1.0
			for s_i in pslices:
				var src := Rect2(float(s_i) * sw, 0.0, sw, sh)
				draw_set_transform(Vector2(item.pos) + up_dir * (float(s_i) * step), 0.0, Vector2(px_3x, px_3x))
				draw_texture_rect_region(ptex, dst, src, Color(hl, hl, hl, alpha))
		else:
			_draw_refined_player(Vector2(item.pos), sc_pop, alpha, up_dir)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. Silky feathered warm wasteland interior lighting (using soft radial glow texture — zero banding!)
	var flicker := 0.92 + 0.08 * sin(elapsed * 14.0)
	var glow_tex: Texture2D = LightLayer2D.GLOW_TEX
	var lantern_p := center + Vector2(10.0, -21.0) * sc_pop + up_dir * (8.0 * sc_pop)
	var lr1 := 48.0 * sc_pop
	var lr2 := 20.0 * sc_pop
	var cr := 78.0 * sc_pop
	draw_texture_rect(glow_tex, Rect2(lantern_p - Vector2(lr1, lr1), Vector2(lr1 * 2.0, lr1 * 2.0)), false, Color(1.0, 0.78, 0.36, 0.28 * flicker * alpha))
	draw_texture_rect(glow_tex, Rect2(lantern_p - Vector2(lr2, lr2), Vector2(lr2 * 2.0, lr2 * 2.0)), false, Color(1.0, 0.90, 0.60, 0.34 * flicker * alpha))
	draw_texture_rect(glow_tex, Rect2(center - Vector2(cr, cr), Vector2(cr * 2.0, cr * 2.0)), false, Color(1.0, 0.84, 0.52, 0.16 * alpha))


func _draw_refined_player(wp: Vector2, sc_pop: float, alpha: float, up_dir: Vector2) -> void:
	# 3x-Refined Dense-Slice Sprite-Stacked Player inside the RV (48 interpolated sub-layers + snug backpack!)
	var ptex: Texture2D = WorldData.TEX_OUTFITS[model_index % WorldData.TEX_OUTFITS.size()]
	var sw := float(ptex.get_width()) / 24.0
	var sh := float(ptex.get_height()) / 15.0
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var psc := Vector2(1.06, 1.06) * sc_pop
	var sub_step := 0.42 * sc_pop

	# Soft elliptical floor contact shadow
	draw_circle(wp + Vector2(0.8, 1.4), 5.2 * sc_pop, Color(0.01, 0.02, 0.03, 0.38 * alpha))

	# Render 48 dense sub-slices (2x per layer with warm cabin bounce lighting!) for ultra-refined interior look!
	for sub in 48:
		var s_i := sub / 2
		var is_upper := s_i >= 12
		var row_use := rv.inner_row
		var rot_use := rv.inner_player_angle if is_upper else rv.inner_lower_angle
		var src := Rect2(float(s_i) * sw, float(row_use) * sh, sw, sh)
		var shade := 0.86 + 0.16 * (float(sub) / 47.0)
		var mod := Color(shade * 1.03, shade * 1.0, shade * 0.94, alpha)
		draw_set_transform(wp + up_dir * (float(sub) * sub_step), rot_use, psc)
		draw_texture_rect_region(ptex, dst, src, mod)

	# Snug worn backpack on the player's back inside the RV too!
	var facing := Vector2.RIGHT.rotated(rv.inner_player_angle)
	var btex: Texture2D = WorldData.TEX_WEAR_BACKPACK
	var bsw := float(btex.get_width()) / 6.0
	var bsh := float(btex.get_height())
	var bdst := Rect2(-bsw * 0.5, -bsh * 0.5, bsw, bsh)
	var bpos := wp - facing * (2.0 * sc_pop)
	for bs in 12:
		var bi := bs / 2
		var bsrc := Rect2(float(bi) * bsw, 0.0, bsw, bsh)
		draw_set_transform(bpos + up_dir * ((10.5 + float(bs) * 0.42) * sc_pop), rv.inner_player_angle, psc)
		draw_texture_rect_region(btex, bdst, bsrc, Color(0.95, 0.94, 0.92, alpha))
