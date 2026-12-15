extends RefCounted

## Floor coordinates run from the outer facade to the stair. A wing owns its
## windows and service stack. A household can change non-structural partitions.
const Fit := preload("res://scripts/home_furnishing.gd")
const ITEMS := Fit.ITEMS
const PARTS := preload("res://scripts/building_catalog.gd").PARTS
const CORNER := 0
const GALLERY := 3
const WALL := 3
const HALF_DOOR := 7


# Deal depths without replacement along a stack. The order has its own
# seed and never depends on the number of furnishings in a previous flat.
static func _depths(profile: int, stack_seed: int) -> Array:
	var values: Array
	match profile:
		CORNER: values = range(52, 58)
		GALLERY: values = range(62, 66)
		_: values = range(79, mini(89, PARTS[profile].size.y-41)+1)
	var order := WorldChunkStore.make_rng(stack_seed)
	for i in range(values.size()-1, 0, -1):
		var j := order.randi_range(0, i)
		var v: int = values[i]
		values[i] = values[j]
		values[j] = v
	return values


static func envelope(profile: int, bay: int, stack_seed := 0, shift := 0, inset := false) -> Dictionary:
	var w: int = PARTS[profile].size.x
	var d: int = PARTS[profile].size.y
	# Both jambs are inside the stair opening. Allow the whole
	# leaf to open past the kitchen wall, not just the centre of the player.
	var entry := 42 + bay + shift
	var outer := [
		Rect2i(1, 3, w-1, 3), Rect2i(w-3, 6, 3, entry-14), Rect2i(w-3, entry+8, 3, d-entry-8)
	]
	var windows := []
	var balcony: Rect2i
	var gap: Rect2i
	var stack: int
	if profile != CORNER and profile != GALLERY:
		# Cross hall. Opaque ends for the TV and bed, glass on the long axis.
		balcony = Rect2i(-16, 34, 17, 39)
		gap = Rect2i(1, 45, 3, 19)
		outer.append_array([
			Rect2i(1, 6, 3, 39), Rect2i(1, 64, 3, d-64), Rect2i(4, d-3, w-7, 3),
			Rect2i(-16, 34, 17, 3), Rect2i(-16, 70, 17, 3), Rect2i(-16, 37, 3, 33)
		])
		windows = [
			Rect2i(12, 3, 12, 3), Rect2i(42+bay*14, 3, 13, 3),
			Rect2i(17+bay*2, d-3, 25, 3), Rect2i(w-31, d-3, 22, 3),
			Rect2i(-16, 37, 3, 33)
		]
		stack = 35 + stack_seed % 2
	else:
		var start := 49 if profile == CORNER else 2
		var opening := 68 if profile == CORNER else 94
		balcony = Rect2i(start, d, w-start-2, 17)
		gap = Rect2i(opening, d-3, 22, 3)
		outer.append_array([
			Rect2i(1, 6, 3, d-6), Rect2i(4, d-3, opening-4, 3),
			Rect2i(opening+22, d-3, w-opening-25, 3), Rect2i(start, d, 3, 17),
			Rect2i(w-5, d, 3, 17), Rect2i(start+3, d+14, w-start-8, 3)
		])
		windows = [Rect2i(12+bay*4, 3, 22, 3), Rect2i(start+3, d+14, w-start-8, 3)]
		if profile == CORNER:
			windows.append_array([
				Rect2i(55, 3, 12, 3), Rect2i(81+bay, 3, 11, 3),
				Rect2i(1, 17, 3, 16), Rect2i(11, d-3, 24, 3)
			])
			stack = 74 + stack_seed % 3
		else:
			windows.append_array([
				Rect2i(66, 3, 12, 3), Rect2i(106+bay*3, 3, 20, 3),
				Rect2i(140+bay*14, 3, 13, 3), Rect2i(1, 75, 3, 20),
				Rect2i(16, d-3, 54, 3), Rect2i(129, d-3, 49, 3)
			])
			stack = 88 + stack_seed % 3
	# Inset frames stay inside the structural openings and clear every partition.
	if inset:
		for i in windows.size():
			var pane: Rect2i = windows[i]
			if pane.size.x >= 17:
				pane = pane.grow_side(SIDE_LEFT,-2).grow_side(SIDE_RIGHT,-2)
			elif pane.size.y >= 17:
				pane = pane.grow_side(SIDE_TOP,-2).grow_side(SIDE_BOTTOM,-2)
			windows[i] = pane
	return {
		"profile": profile, "bay": bay, "entry": entry, "stack": stack,
		"depths": _depths(profile, stack_seed),
		"outer": outer, "windows": windows, "gap": gap,
		"body": Rect2i(1, 3, w-1, d-3), "balcony": balcony,
		"frame": Rect2i(0, 0, w, d).merge(balcony)
	}


var rng: RandomNumberGenerator
var rooms := {}
var walls := []
var doors := {}
var axes := {}
var swings := {}
var extensions := {}
var width: int
var south: int
var alt_bed: bool
var depth: int


# The axis runs from hinge to latch. One wall produces two jambs and one
# real opening. Its normal also tells the renderer which way the leaf swings.
func _room(key: String, r: Rect2i, outward: Vector2i, mid: int, reverse := false) -> void:
	rooms[key] = r
	var horizontal := outward.x == 0
	var tangent := Vector2i(outward.y, -outward.x)
	axes[key] = -tangent if reverse else tangent
	swings[key] = 1.53 if reverse else -1.53
	var lo := r.position.x if horizontal else r.position.y
	var hi := r.end.x if horizontal else r.end.y
	var cut := mid - HALF_DOOR
	var after := mid + HALF_DOOR
	assert(cut > lo and after < hi)
	if horizontal:
		var y := r.end.y if outward.y > 0 else r.position.y - WALL
		walls.append(Rect2i(lo, y, cut-lo, WALL))
		doors[key] = Rect2i(cut, y, HALF_DOOR*2, WALL)
		walls.append(Rect2i(after, y, hi-after, WALL))
	else:
		var x := r.end.x if outward.x > 0 else r.position.x - WALL
		walls.append(Rect2i(x, lo, WALL, cut-lo))
		doors[key] = Rect2i(x, cut, WALL, HALF_DOOR*2)
		walls.append(Rect2i(x, after, WALL, hi-after))


func _corner(s: Dictionary) -> void:
	# Compact two-bedroom. A clear spine beside the bedrooms leads from
	# the wet rooms to the loggia. The master door stops before the TV wall.
	var split := rng.randi_range(45, 48)
	var cross := depth
	alt_bed = alt_bed and south-cross-3 >= 50
	var wet: int = s.stack + rng.randi_range(-1, 1)
	var cut := rng.randi_range(29, 29+s.bay)
	walls.append_array([Rect2i(4, cross, split-1, 3), Rect2i(wet, 6, 3, cut-3)])
	_room("second_bed", Rect2i(4, 6, split-4, cross-6), Vector2i.RIGHT, cross-rng.randi_range(10, 11))
	_room("master_bed", Rect2i(4, cross+3, split-4, south-cross-3),
		Vector2i.RIGHT, cross+19 if alt_bed else cross+rng.randi_range(13, 15), true)
	_room("bath", Rect2i(split+3, 6, wet-split-3, cut-6), Vector2i.DOWN, split+rng.randi_range(12, 13))
	_room("kitchen", Rect2i(wet+3, 6, width-wet-3, cut-6),
		Vector2i.DOWN, wet+rng.randi_range(13, 15))
	rooms.living = Rect2i(split+3, cut+3, width-split-3, south-cut-3)


func _cross(s: Dictionary) -> void:
	# Two sunny bedrooms share a southern partition. The uninterrupted wall
	# between the two wet-room doors faces the long back of the sofa.
	var split := rng.randi_range(56, mini(60, width-41))
	var bedrooms := depth
	var wet: int = s.stack + rng.randi_range(-1, 1)
	var kitchen := maxi(width-rng.randi_range(25, 27), 2*wet-1)
	var cut := rng.randi_range(29, 29+s.bay)
	walls.append_array([Rect2i(wet, 6, 3, cut-3), Rect2i(kitchen, 6, 3, cut-3),
		Rect2i(split, bedrooms-3, 3, south-bedrooms+3)])
	_room("bath", Rect2i(4, 6, wet-4, cut-6), Vector2i.DOWN, rng.randi_range(13, 14))
	_room("kitchen", Rect2i(wet+3, 6, kitchen-wet-3, cut-6),
		Vector2i.DOWN, kitchen-rng.randi_range(10, 12) if s.bay == 1 else wet+rng.randi_range(14, 15), s.bay == 1)
	_room("master_bed", Rect2i(4, bedrooms, split-4, south-bedrooms),
		Vector2i.UP, split-rng.randi_range(9, 11))
	_room("second_bed", Rect2i(split+3, bedrooms, width-split-3, south-bedrooms),
		Vector2i.UP, width-rng.randi_range(10, 13))
	rooms.living = Rect2i(4, cut+3, width-4, bedrooms-cut-6)
	extensions.foyer = Rect2i(kitchen+3, 6, width-kitchen-3, cut-3)


func _gallery(s: Dictionary) -> void:
	# The bedroom doors open off a recessed private hall with the bath at
	# its head. From the front door only the dining room is on axis.
	var a := rng.randi_range(53, 58)
	var b: int = s.stack + rng.randi_range(-1, 1)
	var c := rng.randi_range(132, 135)
	var e := rng.randi_range(169, 172)
	var bath := rng.randi_range(29, 31)
	var end := depth
	var cook := rng.randi_range(42, 47)
	walls.append_array([
		Rect2i(c, 6, 3, end-6), Rect2i(e, 6, 3, cook-3),
		Rect2i(4, end, a-1, 3), Rect2i(b, end, c-b+3, 3)
	])
	# Leave the doors staggered: neither sight line targets the other bed.
	var landing := bath + 3
	var first := mini(landing+rng.randi_range(9, 11), end-19)
	var second := maxi(end-rng.randi_range(9, 11), first+10)
	_room("master_bed", Rect2i(4, 6, a-4, end-6),
		Vector2i.RIGHT, first, not alt_bed)
	_room("second_bed", Rect2i(b+3, 6, c-b-3, end-6),
		Vector2i.LEFT, second, true)
	_room("bath", Rect2i(a+3, 6, b-a-3, bath-6), Vector2i.DOWN, a+rng.randi_range(12, 13))
	_room("kitchen", Rect2i(c+3, 6, e-c-3, cook-6), Vector2i.DOWN, e-rng.randi_range(12, 18), s.bay == 1)
	rooms.living = Rect2i(4, end+3, width-4, south-end-3)
	extensions.private_hall = Rect2i(a+3, landing, b-a-3, end+3-landing)
	extensions.dining = Rect2i(c+3, cook+3, width-c-3, end-cook)
	extensions.foyer = Rect2i(e+3, 6, width-e-3, cook-3)


func make(shell: Dictionary, seed_value: int, style: int, storey := 0) -> Dictionary:
	rng = WorldChunkStore.make_rng(seed_value)
	depth = shell.depths[storey % shell.depths.size()]
	width = shell.body.end.x - WALL
	south = shell.body.end.y - WALL
	alt_bed = (WorldChunkStore.hash_int(seed_value ^ 0x4021) % 2) == 1
	match shell.profile:
		CORNER: _corner(shell)
		GALLERY: _gallery(shell)
		_: _cross(shell)
	var result := shell.duplicate()
	result.merge({
		"walls": shell.outer + walls, "inner": walls, "doors": doors, "axes": axes, "swings": swings, "alt_bed": alt_bed,
		"interiors": rooms, "extensions": extensions
	})
	Fit.new().furnish(result, seed_value, style)
	return result
