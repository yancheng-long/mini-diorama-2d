class_name GoldHudUI
extends Control

## Compact bottom-bar gold nugget currency HUD badge with flying bezier arc collect animation,
## Q-elastic impact punch, golden sparks, and smooth rolling numeric counter.

signal gold_changed(new_total: int)

var gold: int = 0
var _display_gold: float = 0.0
var _hotbar: StackedHotbar = null
var _flying: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _scale_t: float = 1.0
var _scale_vel: float = 0.0
var _flash: float = 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = GameFonts.ui()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func bind_hotbar(hb: StackedHotbar) -> void:
	_hotbar = hb


func can_spend(amount: int) -> bool:
	return gold >= maxi(0, amount)


func add_gold_instant(amount: int) -> void:
	gold = maxi(0, gold + amount)
	_display_gold = float(gold)
	gold_changed.emit(gold)
	queue_redraw()


func spend_to(target_screen_pos: Vector2, amount: int, tex: Texture2D = null, slices: int = 8) -> void:
	var amt := maxi(0, amount)
	if amt <= 0:
		return
	gold = maxi(0, gold - amt)
	gold_changed.emit(gold)
	_scale_t = 0.84
	_scale_vel = 1.6
	var icon_tex := tex if tex != null else ItemCatalog.hd_tex("gold_nugget_3")
	var icon_sl := slices if tex != null else ItemCatalog.hd_slices("gold_nugget_3", 8)
	var start := _badge_center()
	var ctrl := (start + target_screen_pos) * 0.5 + Vector2(randf_range(-34.0, 34.0), -randf_range(64.0, 108.0))
	_flying.append({
		"start": start,
		"end": target_screen_pos,
		"ctrl": ctrl,
		"amount": amt,
		"no_credit": true,
		"tex": icon_tex,
		"slices": icon_sl,
		"t": 0.0,
		"dur": randf_range(0.36, 0.48),
		"rot": randf_range(-0.6, 0.6),
		"spin": randf_range(-7.5, 7.5),
	})
	queue_redraw()


func _badge_center() -> Vector2:
	var vp := get_viewport_rect().size
	if _hotbar != null:
		var slot0 := _hotbar._get_slot_center(0, 0.0)
		var ui_sc := _hotbar._cur_scale()
		# Dock cleanly right beside Slot 1 (matching the user's blue-box position!)
		return Vector2(slot0.x - 68.0 * ui_sc, vp.y - 34.0)
	return Vector2(vp.x * 0.275, vp.y - 34.0)


func collect_from(screen_pos: Vector2, amount: int, tex: Texture2D = null, slices: int = 10, credit_now: bool = false) -> void:
	if credit_now:
		gold += maxi(1, amount)
		gold_changed.emit(gold)
	var icon_tex := tex if tex != null else ItemCatalog.hd_tex("gold_nugget_5")
	var icon_sl := slices if tex != null else ItemCatalog.hd_slices("gold_nugget_5", 10)
	var ctrl := (screen_pos + _badge_center()) * 0.5 + Vector2(randf_range(-38.0, 38.0), -randf_range(68.0, 118.0))
	_flying.append({
		"start": screen_pos,
		"ctrl": ctrl,
		"amount": maxi(1, amount),
		"credited": credit_now,
		"tex": icon_tex,
		"slices": icon_sl,
		"t": 0.0,
		"dur": randf_range(0.36, 0.48),
		"rot": randf_range(-0.6, 0.6),
		"spin": randf_range(-7.5, 7.5),
	})
	queue_redraw()


# The wallet commits synchronously. This self-contained cutout never retains
# the apartment or the pickup, and cannot grant a second payout on arrival.
func collect_detail(stack: Dictionary, height: int, camera: Transform2D, layer_step: float) -> void:
	var base: Vector2 = camera * stack.pos
	var rise := layer_step * camera.y.length()
	var center := base + Vector2.UP * rise * (float(stack.z_offset) / layer_step + float(height - 1) * 0.5)
	collect_from(center, 1, ItemCatalog.hd_tex("gold_nugget_1"), ItemCatalog.hd_slices("gold_nugget_1"), true)
	_flying.back().paper = {
		"tex": stack.tex, "cut": stack.sub_rect, "row": stack.row, "height": height,
		"cell": Vector2(stack.tex.get_width() / stack.slices, stack.tex.get_height() / stack.rows),
		"angle": float(stack.rot) + camera.get_rotation(), "zoom": camera.x.length(), "rise": rise
	}


func _draw_source(paper: Dictionary, pos: Vector2, k: float, turn: float) -> void:
	var cut: Rect2 = paper.cut
	var shrink := 1.0 - smoothstep(0.0, 0.48, k) * 0.82
	var alpha := 1.0 - smoothstep(0.17, 0.44, k)
	var cell: Vector2 = paper.cell
	var dst := Rect2(-cut.size * 0.5, cut.size)
	for i in int(paper.height):
		var off := Vector2.UP * (float(i) - float(paper.height - 1) * 0.5) * float(paper.rise) * shrink
		var src := Rect2(cut.position + Vector2(i, paper.row) * cell, cut.size)
		draw_set_transform(pos + off, float(paper.angle) + turn * k, Vector2.ONE * float(paper.zoom) * shrink)
		draw_texture_rect_region(paper.tex, dst, src, Color(1.0, 1.0, 1.0, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _spawn_sparks(center: Vector2, count: int = 9) -> void:
	for i in count:
		var ang := (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.3, 0.3)
		var spd := randf_range(38.0, 96.0)
		var life := randf_range(0.28, 0.46)
		_sparks.append({
			"pos": center + Vector2(cos(ang), sin(ang)) * randf_range(2.0, 5.0),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 16.0),
			"size": randf_range(2.5, 4.2),
			"life": life,
			"max_life": life,
			"col": Color("ffe98a") if i % 2 == 0 else Color("fff8d4"),
		})


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var bc := _badge_center()

	# Step flying nuggets along quadratic bezier arc toward the HUD gold badge
	var changed := false
	for i in range(_flying.size() - 1, -1, -1):
		var fl: Dictionary = _flying[i]
		fl.t = float(fl.t) + dt
		fl.rot = float(fl.rot) + float(fl.spin) * dt
		if float(fl.t) >= float(fl.dur):
			if not bool(fl.get("no_credit", false)):
				if not fl.get("credited", false):
					gold += int(fl.amount)
					gold_changed.emit(gold)
				_scale_t = 1.42
				_scale_vel = -2.4
				_flash = 1.0
				_spawn_sparks(bc, 10)
			else:
				_spawn_sparks(Vector2(fl.get("end", bc)), 8)
			_flying.remove_at(i)
		changed = true

	# Spring collect punch
	if absf(_scale_t - 1.0) > 0.002 or absf(_scale_vel) > 0.01:
		_scale_vel = UiSpring.step_velocity(_scale_t, _scale_vel, 1.0, 320.0, 16.0, dt)
		_scale_t = clampf(_scale_t + _scale_vel * dt, 0.85, 1.65)
		changed = true
	else:
		_scale_t = 1.0
		_scale_vel = 0.0

	if _flash > 0.005:
		_flash = maxf(0.0, _flash - dt * 3.8)
		changed = true

	# Smooth rolling numeric counter
	if absf(_display_gold - float(gold)) > 0.05:
		var spd := maxf(10.0, absf(float(gold) - _display_gold) * 9.5)
		_display_gold = move_toward(_display_gold, float(gold), spd * dt)
		changed = true
	else:
		_display_gold = float(gold)

	for i in range(_sparks.size() - 1, -1, -1):
		var sk: Dictionary = _sparks[i]
		sk.life = float(sk.life) - dt
		if float(sk.life) <= 0.0:
			_sparks.remove_at(i)
		else:
			sk.pos = Vector2(sk.pos) + Vector2(sk.vel) * dt
			sk.vel = Vector2(sk.vel) * exp(-dt * 6.0)
		changed = true

	if changed:
		queue_redraw()


func _draw() -> void:
	var bc := _badge_center()
	var sc := _scale_t

	# Clean floating 3x HD hammered gold nugget icon (NO dark box/UI background!)
	var icon_tex := ItemCatalog.hd_tex("gold_nugget_5")
	var icon_sl := ItemCatalog.hd_slices("gold_nugget_5", 10)
	var icon_c := Vector2(bc.x - 14.0 * sc, bc.y - 1.0 * sc)
	UiStackDraw.draw_icon_fitted(self, icon_tex, icon_sl, icon_c, 26.0 * sc, 0.0, Color(1.0 + _flash * 0.35, 1.0 + _flash * 0.28, 1.0, 1.0))

	# Crisp outlined rolling gold counter right beside the nugget
	var txt := str(int(round(_display_gold)))
	var fsz := int(round(15.0 * sc))
	var num_col := Color(0.98, 0.88, 0.48, 0.98).lerp(Color(1.0, 1.0, 0.90, 1.0), _flash)
	var num_pos := Vector2(bc.x + 2.0 * sc, bc.y + 5.0 * sc)
	for off in [Vector2(-1.2, 0), Vector2(1.2, 0), Vector2(0, -1.2), Vector2(0, 1.2)]:
		draw_string(_font, num_pos + off, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.04, 0.03, 0.02, 0.88))
	draw_string(_font, num_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, num_col)

	# Flying nuggets arcing across the screen
	for fl in _flying:
		var k := clampf(float(fl.t) / float(fl.dur), 0.0, 1.0)
		var ease_k := 1.0 - pow(1.0 - k, 2.4)
		var p0: Vector2 = fl.start
		var p1: Vector2 = fl.ctrl
		var p2: Vector2 = Vector2(fl.get("end", bc))
		var inv := 1.0 - ease_k
		var pos := p0 * (inv * inv) + p1 * (2.0 * inv * ease_k) + p2 * (ease_k * ease_k)
		var fly_dim := lerpf(24.0, 18.0, ease_k) + sin(k * PI) * 8.0
		var nugget := 1.0
		if fl.has("paper"):
			if k < 0.44: _draw_source(fl.paper, pos, k, float(fl.spin) * 0.35)
			nugget = smoothstep(0.12, 0.4, k)
		if nugget > 0.01:
			UiStackDraw.draw_icon_fitted(self, fl.tex, int(fl.slices), pos, fly_dim, float(fl.rot), Color(1.,1.,1.,nugget))

	# Golden impact sparks
	for sk in _sparks:
		var sa := clampf(float(sk.life) / maxf(0.01, float(sk.max_life)), 0.0, 1.0)
		var c: Color = sk.col
		var s: float = sk.size
		draw_rect(Rect2(Vector2(sk.pos) - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), Color(c.r, c.g, c.b, sa))
