class_name StackTextureAtlas
extends RefCounted

## Lossless shelf packing for StackRenderer2D. The street and residential
## floors interleave at every height. One wide Windows page costs as much
## as the two 4096 pages it replaces. Seal it on upload so an unfamiliar
## item or outfit never triggers another 128 MiB transfer.

const ATLAS_SIZE := 4096
const LATE_SIZE := 2048
const PAD := 2

var pages: Array[ImageTexture] = []
var _page_imgs: Array[Image] = []
var _cur_x: int = PAD
var _cur_y: int = PAD
var _shelf_h: int = 0
var _entries: Dictionary = {}   # Texture2D -> {page_tex, sw, sh, slices, rows, regions: Array[Rect2]}
var _failed: Dictionary = {}    # Texture2D -> true (textures too large or unreadable)
var _dirty_pages: Array[bool] = []
var _uploaded := false
var _width := ATLAS_SIZE
var _height := ATLAS_SIZE


func _init() -> void:
	# The Windows art set already requires 10080-wide vehicle sheets.
	# Keep smaller pages on non-desktop or dummy rendering backends.
	var wide := OS.get_name() == "Windows" and DisplayServer.get_name() != "headless"
	_new_page(ATLAS_SIZE * 2 if wide else ATLAS_SIZE, ATLAS_SIZE)


func _new_page(width: int, height: int) -> void:
	_width = width
	_height = height
	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_page_imgs.append(img)
	pages.append(ImageTexture.create_from_image(img))
	_dirty_pages.append(false)
	_cur_x = PAD
	_cur_y = PAD
	_shelf_h = 0


# Only a first encounter can change the atlas. Never read back a known texture.
func prepare(tex: Texture2D, slices: int, rows: int) -> void:
	if tex != null and not _entries.has(tex) and not _failed.has(tex):
		lookup(tex, slices, rows)


func lookup(tex: Texture2D, slices: int, rows: int) -> Dictionary:
	if tex == null or slices <= 0 or rows <= 0:
		return {}
	# Skip dynamic runtime ImageTextures (e.g. swapped player outfit) so they NEVER trigger a 64MB GPU atlas re-upload!
	if tex is ImageTexture and tex.resource_path.is_empty():
		return {}
	if _entries.has(tex):
		var e: Dictionary = _entries[tex]
		if int(e.slices) == slices and int(e.rows) == rows:
			return e
		return {}
	if _failed.has(tex):
		return {}
	# An unseen residential facade can occupy most of a late page.
	# Sample its existing sheet directly instead of reading it back from
	# the GPU and uploading another full page during a camera turn.
	if _uploaded and slices == 32 and rows == 4 and tex.resource_path.begins_with("res://assets/sprites/lane_"):
		return {}
	return _pack_texture(tex, slices, rows)


func flush() -> void:
	for i in _dirty_pages.size():
		if _dirty_pages[i]:
			pages[i].update(_page_imgs[i])
			_uploaded = true
			_dirty_pages[i] = false
			if i < pages.size() - 1 or _width > ATLAS_SIZE:
				_page_imgs[i] = null


func _pack_texture(tex: Texture2D, slices: int, rows: int) -> Dictionary:
	var tw := tex.get_width()
	var th := tex.get_height()
	if tw <= 0 or th <= 0:
		_failed[tex] = true
		return {}
	var sw := int(tw / slices)
	var sh := int(th / rows)
	if sw <= 0 or sh <= 0 or sw * slices != tw or sh * rows != th:
		_failed[tex] = true
		return {}
	if sw + PAD * 2 > ATLAS_SIZE or sh + PAD * 2 > ATLAS_SIZE:
		_failed[tex] = true
		return {}
	# A new page cannot fix a stack larger than a complete empty shelf grid.
	var cols := int((ATLAS_SIZE - PAD) / (sw + PAD))
	var lines := int((ATLAS_SIZE - PAD) / (sh + PAD))
	if slices * rows > cols * lines:
		_failed[tex] = true
		return {}
	var src_img := tex.get_image()
	if src_img == null or src_img.is_empty():
		_failed[tex] = true
		return {}
	if src_img.get_format() != Image.FORMAT_RGBA8:
		src_img = src_img.duplicate()
		src_img.convert(Image.FORMAT_RGBA8)

	# Keep all slices of the same texture on the same atlas page for simplest fast lookup.
	var page_idx := _page_imgs.size() - 1
	var sim_x := _cur_x
	var sim_y := _cur_y
	var sim_h := _shelf_h
	var total := slices * rows
	var fits := _page_imgs[page_idx] != null
	for _k in (total if fits else 0):
		if sim_x + sw + PAD > _width:
			sim_x = PAD
			sim_y += sim_h + PAD
			sim_h = 0
		if sim_y + sh + PAD > _height:
			fits = false
			break
		sim_x += sw + PAD
		if sh > sim_h:
			sim_h = sh
	if not fits:
		if not _dirty_pages[page_idx]:
			_page_imgs[page_idx] = null
		var small_grid := int((LATE_SIZE - PAD) / (sw + PAD)) * int((LATE_SIZE - PAD) / (sh + PAD))
		var side := LATE_SIZE if total <= small_grid else ATLAS_SIZE
		_new_page(side, side)
		page_idx = _page_imgs.size() - 1

	var dst_img := _page_imgs[page_idx]
	var regions: Array[Rect2] = []
	regions.resize(total)
	for r in rows:
		for s in slices:
			if _cur_x + sw + PAD > _width:
				_cur_x = PAD
				_cur_y += _shelf_h + PAD
				_shelf_h = 0
			var ox := _cur_x
			var oy := _cur_y
			dst_img.blit_rect(src_img, Rect2i(s * sw, r * sh, sw, sh), Vector2i(ox, oy))
			regions[r * slices + s] = Rect2(ox, oy, sw, sh)
			_cur_x += sw + PAD
			if sh > _shelf_h:
				_shelf_h = sh

	_dirty_pages[page_idx] = true
	var entry := {
		"tex": pages[page_idx],
		"sw": float(sw),
		"sh": float(sh),
		"slices": slices,
		"rows": rows,
		"regions": regions,
	}
	_entries[tex] = entry
	return entry
