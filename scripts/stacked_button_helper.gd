class_name StackedButtonHelper
extends RefCounted

# Universal Reusable 8-Layer 3D Sprite-Stacked Mechanical Switch Button!
# - Fixed gunmetal rivet collar (slices 0..2) + spring-loaded chamfered keycap (slices 3..7)
# - Hover lifts keycap; click plunges physically into collar with 2nd-order Q-elastic rebound!

static func make_state() -> Dictionary:
	return {"press": 0.0, "vpress": 0.0, "hover": 0.0}


static func tick(st: Dictionary, hovered: bool, dt: float) -> void:
	st.hover = lerpf(float(st.hover), 1.0 if hovered else 0.0, minf(1.0, dt * 16.0))
	var pf := -float(st.press) * 340.0 - float(st.vpress) * 14.5
	st.vpress = float(st.vpress) + pf * dt
	st.press = clampf(float(st.press) + float(st.vpress) * dt, -0.35, 1.30)


static func trigger(st: Dictionary, boost: float = 1.0) -> void:
	st.press = clampf(0.95 * boost, 0.7, 1.25)
	st.vpress = -4.6 * boost


static func draw_button(
	cv: CanvasItem,
	font: Font,
	r: Rect2,
	label: String,
	st: Dictionary,
	enabled: bool = true,
	accent: Color = Color(0.98, 0.88, 0.54),
	alpha: float = 1.0,
	tilt_x: float = 0.0,
	font_size: int = 12,
	suffix_tex: Texture2D = null,
	suffix_slices: int = 8
) -> void:
	var tex: Texture2D = WorldData.TEX_UI_MECH_BTN
	var sw := float(tex.get_width()) / 8.0
	var sh := float(tex.get_height())
	var press := float(st.get("press", 0.0)) if enabled else 0.0
	var hov := float(st.get("hover", 0.0)) if enabled else 0.0
	var c := r.get_center() + Vector2(0.0, 4.0)
	var sx := r.size.x / sw
	var sy := maxf(2.4, r.size.y / sh)
	var base_sc := Vector2(sx, sy)
	var cap_sc := base_sc * Vector2(1.0 + hov * 0.045 + press * 0.08, 1.0 + hov * 0.05 - press * 0.14)

	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	# Soft single-slice shadow
	cv.draw_set_transform(c + Vector2(3.0, 6.0), 0.0, base_sc)
	cv.draw_texture_rect_region(tex, dst, Rect2(0.0, 0.0, sw, sh), Color(0.02, 0.03, 0.05, 0.24 * alpha))

	# Fixed mechanical switch collar (slices 0..2)
	var base_step := Vector2(tilt_x * 0.45, -1.9)
	var base_mod := Color(1.0, 1.0, 1.0, alpha) if enabled else Color(0.62, 0.65, 0.70, 0.75 * alpha)
	for s_i in 3:
		cv.draw_set_transform(c + base_step * float(s_i), 0.0, base_sc)
		cv.draw_texture_rect_region(tex, dst, Rect2(float(s_i) * sw, 0.0, sw, sh), base_mod)

	# Spring-loaded keycap (slices 3..7)
	var travel := clampf(1.0 + hov * 0.32 - press * 0.78, 0.16, 1.45) if enabled else 0.55
	var cap_step := Vector2(tilt_x * 0.45, -2.0 * travel)
	var cap_origin := c + base_step * (2.2 + (1.0 - press) * 0.75 + hov * 1.05) - cap_step * 3.0
	var glow := (1.0 + hov * 0.18 + maxf(0.0, press) * 0.28) if enabled else 0.60
	var cap_mod := Color(glow * lerpf(1.0, accent.r, hov * 0.22), glow * lerpf(1.0, accent.g, hov * 0.22), glow * lerpf(1.0, accent.b, hov * 0.22), alpha if enabled else 0.72 * alpha)
	for s_i in range(3, 8):
		cv.draw_set_transform(cap_origin + cap_step * float(s_i), 0.0, cap_sc)
		cv.draw_texture_rect_region(tex, dst, Rect2(float(s_i) * sw, 0.0, sw, sh), cap_mod)
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Crisp engraved label (and optional trailing icon) riding directly on top face of slice 7!
	var top_c := cap_origin + cap_step * 7.0
	var sz := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var icon_w := 17.0 if suffix_tex != null else 0.0
	var tx := top_c.x - (sz.x + icon_w) * 0.5
	var ty := top_c.y + float(font_size) * 0.36
	var txt_col := (accent.lerp(Color.WHITE, 0.35 + hov * 0.35) if enabled else Color(0.54, 0.58, 0.62, 0.75))
	txt_col.a = alpha if enabled else 0.72 * alpha
	cv.draw_string(font, Vector2(tx + 1.0, ty + 1.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.04, 0.05, 0.08, 0.9 * txt_col.a))
	cv.draw_string(font, Vector2(tx, ty), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, txt_col)
	if suffix_tex != null:
		UiStackDraw.draw_icon_fitted(cv, suffix_tex, suffix_slices, Vector2(tx + sz.x + 10.0, top_c.y), 12.5, 0.0, Color(1.0, 1.0, 1.0, txt_col.a))


# Visual durability/charge tint for consumables (Sponge turns yellow->brown->black; Battery darkens & dims!)
static func consumable_tint(item_id: String, pct: float) -> Color:
	var t := clampf(pct / 100.0, 0.0, 1.0)
	if item_id == "sponge":
		if t > 0.5:
			return Color(0.84, 0.72, 0.34).lerp(Color(1.0, 1.0, 1.0), (t - 0.5) * 2.0)
		return Color(0.24, 0.20, 0.16).lerp(Color(0.84, 0.72, 0.34), t * 2.0)
	if item_id == "battery":
		return Color(0.36, 0.38, 0.42).lerp(Color(1.0, 1.0, 1.0), t)
	return Color.WHITE
