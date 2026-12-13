class_name GameFonts
extends RefCounted

## Global SIL OFL 1.1 Typography Specification (Rule 28):
##   - ui()        : LXGW WenKai Screen — clean, readable UI, buttons, tags, HUD numbers, captions
##   - title()     : ZCOOL KuaiLe       — stylized item names & display titles
##   - narrative() : LXGW WenKai Screen — readable narrative descriptions, dialogues & notes
##
## ALL fonts are strictly licensed under SIL Open Font License 1.1 (free commercial use & embedding).

static var _pixel_font: Font = null
static var _title_font: Font = null
static var _narrative_font: Font = null


static func ui() -> Font:
	return narrative()


static func pixel() -> Font:
	if _pixel_font == null:
		var f := load("res://assets/fonts/fusion_pixel_12.ttf") as FontFile
		if f != null:
			f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			f.hinting = TextServer.HINTING_NONE
			_pixel_font = f
		else:
			_pixel_font = ui()
	return _pixel_font


static func title() -> Font:
	if _title_font == null:
		var f := load("res://assets/fonts/zcool_kuaile.ttf") as FontFile
		if f != null:
			f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			f.hinting = TextServer.HINTING_LIGHT
			_title_font = f
		else:
			_title_font = ui()
	return _title_font


static func narrative() -> Font:
	if _narrative_font == null:
		var f := load("res://assets/fonts/lxgw_wenkai_screen.ttf") as FontFile
		if f != null:
			f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			f.hinting = TextServer.HINTING_LIGHT
			_narrative_font = f
		else:
			_narrative_font = ThemeDB.fallback_font
	return _narrative_font


static func draw_outlined(
	cv: CanvasItem,
	font: Font,
	pos: Vector2,
	text: String,
	font_size: int,
	col: Color,
	outline_col: Color = Color(0.05, 0.04, 0.03, 0.92),
	outline_px: int = 1,
	shadow_off: Vector2 = Vector2(1.0, 1.0)
) -> void:
	if shadow_off.length_squared() > 0.01:
		cv.draw_string(font, pos + shadow_off, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.02, 0.02, 0.03, 0.55 * col.a))
	if outline_px > 0:
		var ox := float(outline_px)
		cv.draw_string(font, pos + Vector2(-ox, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_col)
		cv.draw_string(font, pos + Vector2(ox, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_col)
		cv.draw_string(font, pos + Vector2(0.0, -ox), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_col)
		cv.draw_string(font, pos + Vector2(0.0, ox), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_col)
	cv.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
