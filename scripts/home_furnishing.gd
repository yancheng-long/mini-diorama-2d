extends RefCounted

## Furniture is planned in groups. A wall is the side the BACK of an object
## touches. The same convention applies to doors, clearance tests and sprites.
const N := 0
const E := 1
const S := 2
const W := 3
const RUGS := [Vector2i(24, 26), Vector2i(30, 22), Vector2i(34, 24)]
# The residential atlas is packed from the top-left, not the cell centre.
# The first two transparent slices leave room for the apartment floor.
const SPRITE_MARGIN := 3
const FLOOR_SLICES := 2
const ITEMS := {
	"bed": Vector2i(22, 28), "nightstand": Vector2i(7, 7), "wardrobe": Vector2i(25, 9),
	"desk": Vector2i(18, 9), "cot": Vector2i(15, 27), "books": Vector2i(20, 6),
	"stool": Vector2i(8, 6), "vanity": Vector2i(13, 8), "wc": Vector2i(7, 10),
	"counter": Vector2i(18, 8), "fridge": Vector2i(11, 12), "cabinet": Vector2i(15, 7),
	"sofa": Vector2i(12, 26), "tea": Vector2i(14, 9), "media": Vector2i(7, 17),
	"washer": Vector2i(11, 11), "plant": Vector2i(7, 8), "chair": Vector2i(9, 10),
	"prep": Vector2i(14, 7), "sideboard": Vector2i(26, 7), "bench": Vector2i(26, 10)
}
# The sofa sprite has its back on +X, the television on -X. Mirroring a
# room reverses these too. Negating the angle alone turns the seats away.
const NATIVE := {"sofa": E, "media": W, "chair": E}


static func sprite_turn(item: String, turn: int, east: bool) -> int:
	return posmod(-turn - 2*int(NATIVE.get(item, N)), 4) if east else turn


var rng: RandomNumberGenerator
var f := {}
var turns := {}
var rugs := {}
var layout: Dictionary
var style: int


func _put(key: String, at: Vector2i, back := N) -> void:
	var turn := posmod(back - int(NATIVE.get(key, N)), 4)
	var size: Vector2i = ITEMS[key]
	f[key] = Rect2i(at, Vector2i(size.y, size.x) if turn%2 else size)
	turns[key] = turn


# Offset is measured from the low end of the wall, not a world-space
# coordinate. A new room proportion moves its whole wall run together.
func _mount(key: String, r: Rect2i, wall: int, offset: int) -> void:
	var size: Vector2i = ITEMS[key]
	var depth := size.x if NATIVE.has(key) else size.y
	var p := r.position
	match wall:
		N: p.x += offset
		E: p += Vector2i(r.size.x-depth, offset)
		S: p += Vector2i(offset, r.size.y-depth)
		W: p.y += offset
	_put(key, p, wall)
	assert(r.encloses(f[key]), "%s %s outside %s" % [key, f[key], r])


func _bed(r: Rect2i, wall: int, start: int, after: bool) -> void:
	_mount("bed", r, wall, start)
	_mount("nightstand", r, wall, start+23 if after else start-8)


func _master() -> void:
	var r: Rect2i = layout.interiors.master_bed
	var w := r.size.x
	var h := r.size.y
	var alternate: bool = layout.alt_bed
	match layout.profile:
		0:
			# Either storage occupies the short wall behind the door, or
			# it faces the foot of the bed across the south window.
			if alternate:
				_mount("wardrobe", r, E, h-25-rng.randi_range(0, 1))
				_bed(r, N, rng.randi_range(0, w-41), true)
			else:
				_mount("wardrobe", r, N, rng.randi_range(0, w-39))
				_bed(r, W, rng.randi_range(19, h-26), false)
		3:
			if alternate:
				_mount("wardrobe", r, E, rng.randi_range(0, 2))
				_bed(r, S, rng.randi_range(1, w-44), true)
			else:
				_mount("wardrobe", r, S, rng.randi_range(2, w-39))
				_bed(r, W, rng.randi_range(9, h-41), false)
		_:
			if alternate and h >= 44:
				_mount("wardrobe", r, W, rng.randi_range(2, h-27))
				_bed(r, E, rng.randi_range(14, h-30), true)
			else:
				_mount("wardrobe", r, E, rng.randi_range(13, h-25))
				_bed(r, W, rng.randi_range(10, h-24), false)


func _study() -> void:
	var r: Rect2i = layout.interiors.second_bed
	var w := r.size.x
	var h := r.size.y
	var north: bool = layout.profile in [0, 3]
	# A desk faces daylight, with a seat tucked under the working edge.
	# A day bed keeps the second room usable regardless of household.
	var desk: int
	match layout.profile:
		0:
			desk = rng.randi_range(8, w-25)
			if rng.randi_range(0, 1):
				_mount("cot", r, S, rng.randi_range(0, 2))
			else:
				_mount("cot", r, W, h-15)
			_mount("books", r, E, rng.randi_range(0, 1))
		3:
			desk = rng.randi_range(8, w-22)
			_mount("cot", r, S, w-15)
			_mount("books", r, W, rng.randi_range(2, 10))
		_:
			desk = rng.randi_range(16, w-18)
			_mount("cot", r, N, rng.randi_range(0, mini(2, desk-15)))
			if h >= 48:
				_mount("books", r, W, h-20)
	_mount("desk", r, N if north else S, desk)
	var x: int = f.desk.position.x + 5 + rng.randi_range(-1, 1)
	_put("stool", Vector2i(x, f.desk.end.y if north else f.desk.position.y-6), S if north else N)


func _services() -> void:
	# The wet wall, window and tall appliance bay stay vertically aligned.
	# Leave the low counter below the window and turn the leaf away from the fridge.
	var kitchen: Rect2i = layout.interiors.kitchen
	var spare := kitchen.size.x - ITEMS.counter.x - ITEMS.fridge.x
	var inset := rng.randi_range(0, mini(2, spare))
	var pad := 0 if kitchen.size.y >= 34 else rng.randi_range(0, spare-inset)
	var left: bool = layout.bay == 1 and layout.profile != 0
	_mount("fridge", kitchen, N, inset if left else kitchen.size.x-11-inset)
	_mount("counter", kitchen, N, kitchen.size.x-18-pad if left else pad)
	if kitchen.size.y >= 34:
		_mount("prep", kitchen, E if left else W, 8)
	var bath: Rect2i = layout.interiors.bath
	var margin := bath.size.x-20
	var wc_pad := rng.randi_range(1, mini(margin-1, 4))
	_mount("wc", bath, N, bath.size.x-7-wc_pad)
	_mount("vanity", bath, N, rng.randi_range(0, mini(4, margin-wc_pad-1)))


func _lounge() -> void:
	var hall: Rect2i = layout.interiors.living
	var kitchen: Vector2i = layout.doors.kitchen.get_center()
	var cabinet: Rect2i = layout.extensions.get("foyer", hall)
	var table: Vector2i
	var reverse := rng.randi_range(0, 1) == 1
	# Seat, low table and screen share one axis. The path to the balcony
	# runs alongside the group. The dining table stays on the kitchen side.
	match layout.profile:
		0:
			_mount("cabinet", cabinet, E, layout.entry+10+rng.randi_range(0, 3)-hall.position.y)
			table = Vector2i(clampi(kitchen.x-rng.randi_range(7, 11), 76, 82), hall.position.y+rng.randi_range(22, 25))
			# Either wall can take the long seat only if the entire back
			# clears the master jamb. Leave a lane past the coffee table.
			var limit: int = layout.doors.master_bed.end.y + 1
			if reverse and hall.end.y-limit >= 26:
				var y := rng.randi_range(limit+13, hall.end.y-13)
				_mount("sofa", hall, W, y-hall.position.y-13)
				_mount("media", hall, E, y-hall.position.y-8)
				_put("tea", Vector2i(f.sofa.end.x+rng.randi_range(5, 7), y-7), W)
				rugs.lounge = Rect2i(f.sofa.end.x-4, y-13, 24, 26)
			else:
				var y := hall.end.y-rng.randi_range(14, 17)
				_mount("sofa", hall, E, y-hall.position.y-13)
				_mount("media", hall, W, y-hall.position.y-8)
				_put("tea", Vector2i(f.sofa.position.x-rng.randi_range(15, 17), y-7), E)
				rugs.lounge = Rect2i(f.tea.position.x-4, y-13, 24, 26)
		3:
			_mount("cabinet", cabinet, N, rng.randi_range(0, cabinet.size.x-15))
			table = Vector2i(kitchen.x+rng.randi_range(-5, 7), kitchen.y+rng.randi_range(24, 32))
			var x := rng.randi_range(26, 36)
			_mount("media", hall, N, x-8-hall.position.x)
			_mount("sofa", hall, S, x-13-hall.position.x)
			_put("tea", Vector2i(x-7, f.sofa.position.y-rng.randi_range(14, 16)))
			if style == 1:
				# Reader's corner beneath the south window, beside the book console.
				_put("chair", Vector2i(119, hall.end.y-14), S)
			else:
				_put("chair", Vector2i(x+18, f.tea.position.y-1), E)
			rugs.lounge = Rect2i(x-17, f.tea.position.y-5, 34, 24)
			# Console on the study return, a window seat next to dining.
			_mount("sideboard", hall, N, layout.interiors.second_bed.position.x-hall.position.x+rng.randi_range(4, 12))
			_mount("bench", hall, S, rng.randi_range(134, 150))
		_:
			_mount("cabinet", cabinet, N, rng.randi_range(0, cabinet.size.x-15))
			table = Vector2i(maxi(hall.end.x-39, kitchen.x)+rng.randi_range(0, 5), rng.randi_range(hall.position.y+20, hall.end.y-20))
			var upper: int = layout.doors.bath.end.x+1
			var lower: int = layout.doors.master_bed.position.x-1
			if reverse and layout.doors.kitchen.position.x-upper >= 28:
				var x := upper+rng.randi_range(0, 2)
				_mount("sofa", hall, N, x-hall.position.x)
				_mount("media", hall, S, mini(x+4, lower-17)-hall.position.x)
				_put("tea", Vector2i(x+4, mini(f.media.position.y-19, f.sofa.end.y+6)))
				rugs.lounge = Rect2i(x-2, hall.position.y+6, 30, 22)
			else:
				var x := rng.randi_range(11, mini(15, lower-26))
				_mount("sofa", hall, S, x-hall.position.x)
				_mount("media", hall, N, upper-hall.position.x)
				var center := (x+13+upper+8)/2
				_put("tea", Vector2i(center-7, maxi(f.media.end.y+10, f.sofa.position.y-rng.randi_range(14, 15))))
				rugs.lounge = Rect2i(x-2, f.tea.position.y-3, 30, 22)

	layout.table = Vector2(table)


func _loggia() -> void:
	var r: Rect2i = layout.balcony
	var flip: bool = layout.bay == 1
	if r.size.x == 17:
		_put("washer", Vector2i(-13, r.position.y+3 if flip else r.end.y-14), N if flip else S)
		_put("plant", Vector2i(rng.randi_range(-12, -8), r.end.y-12 if flip else r.position.y+4))
	else:
		_put("washer", Vector2i(r.position.x+3 if flip else r.end.x-14, r.position.y+rng.randi_range(0, 2)), W if flip else E)
		var x := r.end.x-rng.randi_range(11, 15) if flip else r.position.x+rng.randi_range(4, 8)
		_put("plant", Vector2i(x, r.position.y+rng.randi_range(1, 5)))


func furnish(plan: Dictionary, household: int, palette: int) -> void:
	layout = plan
	style = palette
	f = {}
	# Keep the structure, bedrooms and shared rooms independent. Adding a
	# variation to one arrangement must not perturb the floor-plan seed.
	rng = WorldChunkStore.make_rng(household ^ 0x4021)
	_master()
	rng = WorldChunkStore.make_rng(household ^ 0x51ac)
	_study()
	rng = WorldChunkStore.make_rng(household ^ 0x8912)
	_services()
	rng = WorldChunkStore.make_rng(household ^ 0x170d)
	_lounge()
	_loggia()
	layout.merge({"furniture": f, "turns": turns, "rugs": rugs})
