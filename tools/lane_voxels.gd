extends RefCounted

# Integer, half-open voxel boxes. X and Y are plan coordinates in world
# units and Z is a slice index. Only used offline, never loaded by the game.
var img: Image
var w: int
var h: int
var levels: int
var row := 0
var mirror := false
var origin := Vector2i.ZERO
var rng := RandomNumberGenerator.new()


func _init(width: int, depth: int, slices: int, variants := 1) -> void:
	w = width
	h = depth
	levels = slices
	img = Image.create(w * slices, h * variants, false, Image.FORMAT_RGBA8)
	rng.seed = 690219


func save(part: String) -> void:
	var path := "res://assets/sprites/lane_" + part + ".png"
	var result := img.save_png(path)
	assert(result == OK, path)
	print(part, " ", img.get_size())


func box(r: Rect2i, start: int, end: int, c: Color) -> void:
	if not r.has_area():
		return
	r.position -= origin
	if mirror:
		r.position.x = w - r.end.x
	assert(r.position.x >= 0 and r.position.y >= 0 and r.end.x <= w and r.end.y <= h and start >= 0 and end <= levels,
		"Invalid stack %s / %s, z %d..%d" % [r, Vector2i(w, h), start, end])
	r.position += Vector2i(w * start, h * row)
	for z in range(start, end):
		img.fill_rect(r, c)
		r.position.x += w


func b(x: int, y: int, width: int, depth: int, start: int, end: int, c: Color) -> void:
	box(Rect2i(x, y, width, depth), start, end, c)


func dot(x: int, y: int, z: int, c: Color) -> void:
	x -= origin.x
	y -= origin.y
	if mirror:
		x = w - x - 1
	assert(x >= 0 and y >= 0 and x < w and y < h and z >= 0 and z < levels)
	img.set_pixel(z * w + x, row * h + y, c)


func band(r: Rect2i, lo: int, hi: int, c: Color) -> void:
	box(r, lo, hi, c.darkened(.13))
	box(r, hi - 1, hi, c)
	b(r.position.x, r.end.y - 1, r.size.x, 1, hi - 1, hi, c.darkened(.2))


func rim(r: Rect2i, lo: int, hi: int, c: Color, t := 1) -> void:
	b(r.position.x, r.position.y, r.size.x, t, lo, hi, c)
	b(r.position.x, r.end.y - t, r.size.x, t, lo, hi, c.darkened(.12))
	b(r.position.x, r.position.y, t, r.size.y, lo, hi, c.lightened(.07))
	b(r.end.x - t, r.position.y, t, r.size.y, lo, hi, c.darkened(.16))


func brick(r: Rect2i, lo: int, hi: int, tone: Color, joint: Color) -> void:
	box(r, lo, hi, joint)
	var across := r.size.x >= r.size.y
	var length := r.size.x if across else r.size.y
	for z in range(lo, hi, 3):
		for k in range(-((z / 3) % 2) * 3, length, 7):
			var from := maxi(0, k)
			var size := mini(length, k + 6) - from
			var c := tone * rng.randf_range(.83, 1.12)
			c.a = 1
			if across:
				b(r.position.x + from, r.position.y, size, r.size.y, z, mini(z + 2, hi), c)
			else:
				b(r.position.x, r.position.y + from, r.size.x, size, z, mini(z + 2, hi), c)


func paving(area: Rect2i, z: int, tile: Vector2i, c: Color, stagger := false) -> void:
	box(area, z, z + 1, c.darkened(.12 if tile.y == 4 else .25))
	for y in range(area.position.y, area.end.y, tile.y):
		var shift := (y / tile.y % 2) * (tile.x / 2) if stagger else 0
		for x in range(area.position.x - absi(shift), area.end.x, tile.x):
			var r := Rect2i(x, y, tile.x - 1, tile.y - 1).intersection(area)
			var tint := c * rng.randf_range(.93, 1.04)
			tint.a = 1
			box(r, z, z + 1, tint)


func foliage(x: int, y: int, z: int, radius: int, color: Color) -> void:
	for dz in range(-radius, radius + 1):
		var norm := float(dz) / radius
		var ring := radius * sqrt(1.0 - norm * norm)
		for dy in range(-int(ring), int(ring) + 1):
			var half := int(sqrt(maxf(0.0, ring * ring - dy * dy)))
			for dx in range(-half, half + 1):
				var shade := .79 + norm * .18 + rng.randf_range(-.14, .14)
				if rng.randf() < .18:
					continue
				var c := color * shade
				c.a = 1
				dot(x + dx, y + dy, z + dz, c)
