extends SceneTree

# Offline, deterministic 1:1 architectural stack bake. No runtime file writes.
const P := preload("res://scripts/slab_plan.gd")
const V := preload("res://tools/lane_voxels.gd")
const Flats := preload("res://tools/lane_flats.gd")
const TEAL := Color("3c665d")
const IRON := Color("394544")
const CLAY := Color("97563f")
const TRIM := Color("cfbf9c")
const STONE := Color("948e80")
const WHITE := Color("ddd4bc")


func _initialize() -> void:
	for i in range(1,P.CORES.size()):
		_stair(i)
	Flats.shells(true)
	if "--modules" in OS.get_cmdline_user_args():
		print("PASS residence modules")
		quit()
		return
	Flats.bake()
	_porch(false,true)
	_plinth()
	_stair()
	_landings()
	_roof()
	_court()
	_court(true)
	_garden_path()
	preload("res://tools/lane_yard.gd").bake()
	print("PASS original lane geometry baked")
	quit()


func _plinth() -> void:
	var v := V.new(112, 132, 16, 2)
	for side in 2:
		v.row = side
		v.mirror = side == 1
		v.box(Rect2i(2, 3, 110, 107), 0, 16, STONE)
		v.b(50, 110, 60, 17, 0, 16, STONE)
		for r in [Rect2i(2, 108, 48, 3), Rect2i(50, 125, 60, 3), Rect2i(1, 4, 3, 106), Rect2i(2, 2, 110, 2)]:
			v.brick(r, 0, 14, Color("767365"), Color("605d50"))
			v.box(r, 14, 16, TRIM)
		for x in [10, 62, 86]:
			var y := 111 if x == 10 else 128
			v.b(x, y, 16, 1, 6, 13, IRON)
			v.b(x - 1, y, 18, 2, 5, 6, STONE)
			for k in range(0, 16, 3):
				v.b(x + k, y, 1, 2, 6, 13, Color("807e6e"))
		v.b(44, 110, 3, 3, 0, 16, STONE)
	v.save("plinth")


func _landings() -> void:
	# Recessed enamel tile numbers on the north landing. Coordinates are in
	# the floor plane so the plaques face the ascending player.
	var v := V.new(16, 12, 1, 7)
	var numbers := [
		[4, 12, 4, 4, 4, 4, 14], [14, 17, 1, 2, 4, 8, 31],
		[30, 1, 1, 14, 1, 1, 30], [2, 6, 10, 18, 31, 2, 2],
		[31, 16, 16, 30, 1, 1, 30], [14, 16, 16, 30, 17, 17, 14],
		[31, 1, 2, 2, 4, 4, 8]]
	for i in numbers.size():
		v.row = i
		v.b(0, 0, 16, 12, 0, 1, Color("385953"))
		v.rim(Rect2i(0, 0, 16, 12), 0, 1, TRIM)
		for y in 7:
			for x in 5:
				if numbers[i][y] & (16 >> x):
					v.dot(2 + x, 2 + y, 0, WHITE)
		v.b(9, 2, 1, 7, 0, 1, WHITE)
		v.b(9, 2, 5, 1, 0, 1, WHITE)
		v.b(9, 5, 4, 1, 0, 1, WHITE)
	v.save("landing")


func _stair(core := 0) -> void:
	var spec: Dictionary = P.CORES[core]
	var suffix: String = spec.suffix
	var run: int = spec.run
	var shift: int = spec.entry_shift
	# Two slices per riser. At character scale this is a 17 cm rise and
	# 34 cm going, with eight risers per flight and a final roof landing.
	var v := V.new(48, 132, 28, 4)
	var opening := Rect2i(P.terrace().aperture)
	opening.position -= P.LANDING.position
	var north_edge := P.H / 2 + int(spec.north)
	var south_edge := north_edge + run
	for part in 4:
		v.row = part
		var last := part == 3
		var north := part == 1 or last
		var base := part == 0
		var y := 6 if north else south_edge
		var depth := north_edge - 6 if north else 124 - south_edge
		v.band(Rect2i(1, y, 46, depth), 0, 2, STONE)
		v.paving(Rect2i(2, y, 44, depth), 1, Vector2i(8, 8), Color("b6aa91"))
		if north and not last:
			v.b(2, 8, 44, 1, 1, 2, TEAL)
			v.b(2, 49+shift, 44, 1, 1, 2, TEAL)
			for x in [3, 39]:
				v.b(x, 33+shift, 6, 15, 1, 2, Color("8e6146") if x == 3 else Color("637670"))
				v.rim(Rect2i(x, 33+shift, 6, 15), 1, 2, Color("6a5945"))
		for x in [0, 45]:
			v.b(x, 4, 3, 120, 0, 16, Color("b4a98e"))
			if last:
				if x == 45:
					v.b(x, opening.position.y, 3, opening.size.y, 0, 16, Color.TRANSPARENT)
			elif north:
				v.b(x, 31+shift, 3, 20, 0, 16, Color.TRANSPARENT)
			elif not base:
				v.b(x, 31+shift, 3, 20, 0, 10, Color.TRANSPARENT)
			v.b(x, 73, 3, 52, 0, 16, TEAL)
		if last:
			v.b(3 if spec.sign < 0 else 24, north_edge - 1, 21, 1, 2, 12, TEAL)
			v.b(3 if spec.sign < 0 else 24, north_edge - 1, 21, 1, 11, 12, TRIM)
			var cy := opening.get_center().y
			v.b(29, opening.position.y + 1, 16, opening.size.y - 2, 1, 2, TEAL)
			for i in 6:
				v.dot(37 + i, cy - 5 + i, 1, WHITE)
				v.dot(37 + i, cy + 5 - i, 1, WHITE)
			v.b(31, cy, 10, 1, 1, 2, WHITE)
		else:
			v.mirror = spec.sign < 0
			for i in P.RISERS:
				# Round cumulative distances, never the individual tread widths.
				var index := i if north else P.RISERS - 1 - i
				var y0 := north_edge + index * run / P.RISERS
				var tread := north_edge + (index + 1) * run / P.RISERS - y0
				var x := 25 if north else 3
				var top := i * 2 + 4
				v.b(x, y0, 20, tread, maxi(top - 5, 0), top, STONE)
				v.b(x, y0 if north else y0 + tread - 1, 20, 1, top - 1, top, WHITE)
				var rail := 24 if north else 22
				v.b(rail, y0, 1, 1, top - 1, top + 9, IRON)
				v.b(rail, y0, 2, tread, top + 8, top + 10, Color("6b4934"))
			v.mirror = false
		# Back landing windows and the double-height green glazed stair tower.
		v.b(0, 4, 48, 3, 0, 16, TRIM)
		v.b(10, 4, 28, 3, 4, 15, Color.TRANSPARENT)
		v.b(10, 5, 28, 1, 4, 15, Color("7094a5ac"))
		for x in range(10, 39, 7):
			v.b(x, 4, 1, 3, 4, 15, IRON)
		for x in [0, 41]:
			v.b(x, 121, 7, 6, 0, 16, TEAL)
			v.b(x + 1, 127, 1, 1, 0, 16, Color("85a29a"))
		if base:
			v.b(3, 121, 22, 6, 0, 16, Color.TRANSPARENT)
			v.b(25, 121, 20, 5, 0, 16, TEAL)
			v.b(0, 124, 48, 8, 0, 1, STONE)
			v.b(3, 120, 22, 9, 1, 2, Color("524e3e"))
			for x in range(4, 25, 3):
				v.b(x, 121, 1, 7, 1, 2, Color("706d51"))
			v.b(2, 130, 24, 1, 0, 1, TRIM)
			for i in 3:
				for j in 2:
					v.b(27 + i * 5, 126, 4, 2, 4 + j * 4, 8 + j * 4, Color("929788"))
					v.b(27 + i * 5, 128, 4, 1, 6 + j * 4, 7 + j * 4, IRON)
		else:
			v.b(6, 123, 36, 1, 0, 16, Color("517987e6"))
			for k in range(6, 43, [6,9,12][core]):
				v.b(k, 122, 2, 5, 0, 16, [TEAL,IRON,CLAY][core])
			if core == 2:
				v.b(6,124,36,3,0,5,CLAY)
				v.b(6,124,36,4,5,6,WHITE)
			elif core == 1:
				v.b(6,124,36,3,4,5,IRON)
			v.b(5, 126, 38, 1, 10, 11, TRIM)
			if not north:
				v.b(0, 124, 48, 5, 0, 4, TRIM)
	v.save("stair"+suffix)
	# The landing at the end of an exposed flight must still exist when the
	# next set of walls has receded. Copy its actual first two slices.
	var lip := V.new(48, P.H, 2, 2)
	for r in 2:
		var y0 := 6 if r == 0 else south_edge
		var height := north_edge - y0 if r == 0 else 124 - y0
		for z in 2:
			lip.img.blit_rect(v.img, Rect2i(48 * z + 2, P.H * (r + 1) + y0, 44, height),
				Vector2i(48 * z + 2, P.H * r + y0))
	lip.save("turn"+suffix)
	# The first half of 1F above the entrance leaves 25 slices of headroom.
	var first := V.new(48, 132, 28)
	first.img.blit_rect(v.img, Rect2i(0,132,48 * 28,132),Vector2i.ZERO)
	first.b(3, 120, 22, 11, 0, 9, Color.TRANSPARENT)
	first.save("lintel"+suffix)
	if core == 0:
		_porch(false)
		_porch(true)


func _porch(garden: bool, loft := false) -> void:
	var canopy := V.new(52, 22, 12)
	var digit := ["11110","00001","00001","01110","00001","00001","11110"] if garden else ["01110","10001","10001","11110","10000","10000","01111"]
	if loft:
		digit = ["00010","00010","11111","10010","01010","00110","00010"]
	for z in range(7):
		canopy.b(32, 19, 11, 2, z, z + 1, Color("244a5b"))
		for k in 5:
			if digit[z][k] == "1":
				canopy.dot(35 + k, 21, z, WHITE)
	canopy.b(32,19,11,2,7,9,Color("244a5b"))
	for y0 in 21:
		var z := 11 - y0 / 8
		canopy.b(0, y0, 52, 1, z - 1, z + 1, TEAL)
		for x in range(1, 52, 4):
			canopy.dot(x, y0, z, Color("739284"))
	canopy.b(0, 21, 52, 1, 8, 10, Color("acaa87"))
	canopy.save("loft_porch" if loft else "garden_porch" if garden else "porch")


func _roof() -> void:
	var v := V.new(280, 140, 29)
	v.origin = Vector2i(-140,-70)
	# Flat service terrace; tile ridge over the older west wing.
	v.band(Rect2i(-136,-64,272,112), 0, 2, STONE)
	v.band(Rect2i(-88,48,64,16), 0, 2, STONE)
	v.band(Rect2i(24,48,64,16), 0, 2, STONE)
	v.paving(Rect2i(24,-62,109,106), 1, Vector2i(13,13), Color("a09c8e"))
	v.paving(Rect2i(25,44,62,17), 1, Vector2i(13,13), Color("a09c8e"))
	for r in [Rect2i(24,-64,112,3), Rect2i(133,-64,3,112), Rect2i(87,45,49,3),
			Rect2i(85,45,3,18), Rect2i(24,61,64,3), Rect2i(24,46,2,15)]:
		v.band(r, 2, 11, TRIM)
		v.box(r, 2, 4, Color("645e56"))
	# Opposed pitches with real tile courses. End caps step with the slope.
	v.band(Rect2i(-139,-67,119,133), 2, 5, Color("604332"))
	for y in range(-66, 65):
		var d := 65 - absi(y + 1)
		var z := 5 + int(d * .30)
		v.b(-138, y, 117, 1, z - 1, z + 1, Color("713d30"))
		for x in [-137, -24]:
			v.b(x, y, 3, 1, 4, z, Color("b6a68b"))
		for x in range(-137, -22, 4):
			var color := Color("b96343") if y >= -1 else Color("8d4b39")
			color *= v.rng.randf_range(.92, 1.03)
			color.a = 1
			if d % 7 == 0:
				color = color.darkened(.13)
			v.b(x, y, 3, 1, z, z + 1, color)
			v.b(x, y, 1, 1, z + 1, z + 2, color.lightened(.11))
	v.b(-139,-3,119,5,24,27, Color("793d2c"))
	for x in range(-138, -22, 6):
		v.b(x,-2,5,3,26,28, Color("bb6948"))
	for x in [-123, -55]:
		v.brick(Rect2i(x,18,10,9), 15,26, CLAY, Color("9d7e6e"))
		v.band(Rect2i(x - 1,17,12,11), 26,28, STONE)
		v.b(x + 2,20,6,5,27,28, IRON)
	# The deck is part of the top landing. Only the stair enclosure lifts away.
	var aperture := Rect2i(P.terrace().aperture)
	var cy := aperture.get_center().y
	var cap := V.new(56, 126, 25)
	cap.origin = Vector2i(-28, -63)
	v.b(-24, -61, 48, 119, 0, 2, Color.TRANSPARENT)
	cap.band(Rect2i(-23,-61,47,118), 2, 21, Color("b8a487"))
	cap.box(aperture, 2, 20, Color.TRANSPARENT)
	cap.b(23, aperture.position.y - 1, 2, aperture.size.y + 2, 20, 21, IRON)
	v.b(22, aperture.position.y, 14, aperture.size.y, 0, 2, TEAL)
	v.b(26, cy, 9, 1, 1, 2, WHITE)
	for i in 5:
		v.dot(26 + i, cy + i, 1, WHITE)
		v.dot(26 + i, cy - i, 1, WHITE)
	cap.b(-16,57,31,1,6,18,Color("62868b"))
	for x in range(-16,16,6):
		cap.b(x,57,2,2,6,18,TEAL)
	cap.band(Rect2i(-25,-63,52,123),21,24,TEAL)
	for x in range(-24,27,5):
		cap.b(x,-63,1,123,24,25,Color("709183"))
	cap.save("bulkhead")
	v.band(P.SHED, 2,10,Color("7a817c"))
	for y in range(-57, -34, 3):
		v.b(30,y,27,1,10,11,Color("384340"))
	# Ribbed galvanized roof tank, conduit and a short safety ladder.
	var center := P.TANK.get_center()
	for x in [80,100]:
		for y in [-47,-27]:
			v.b(x,y,3,3,2,9,IRON)
	for dy in range(-14,15):
		var radius := int(sqrt(211 - dy * dy))
		for dx in range(-radius,radius + 1):
			var col := Color("94a29f").darkened(.24 * absf(dx + 4.0) / 18.0)
			var at := Vector2i(center) + Vector2i(dx,dy)
			v.b(at.x,at.y,1,1,8,25,col)
			for z in [8,13,20,24]:
				v.dot(at.x,at.y,z,Color("667674"))
			v.dot(at.x,at.y,25,Color("bac4bd") if dx * dx + dy * dy < 180 else IRON)
	v.band(Rect2i(86,-41,9,9),26,28,STONE)
	v.b(49,-39,35,2,6,8,Color("817963"))
	v.b(79,-39,2,2,6,17,STONE)
	for x in [87, 95]:
		v.b(x, -21, 1, 1, 2, 26, IRON)
	for z in range(4, 26, 4):
		v.b(87, -21, 9, 1, z, z + 1, Color("79776a"))
	# A narrow drainage channel against the coping, laid around the beds.
	for x in range(33, 84, 4):
		v.b(x, 57, 3, 2, 1, 2, Color("645f51"))
	for y in range(-55, 37, 4):
		v.b(130, y, 2, 3, 1, 2, Color("645f51"))
	for r: Rect2 in P.BEDS:
		v.band(Rect2i(r), 2,6, CLAY)
		v.box(Rect2i(r).grow(-1),6,7,Color("504337"))
		for i in 6:
			v.foliage(v.rng.randi_range(r.position.x + 2,r.end.x - 2),v.rng.randi_range(r.position.y + 2,r.end.y - 2),10,4,Color("7a934b"))
	v.save("roof")


func _garden_path() -> void:
	var path := V.new(P.GARDEN_PATH.size.x, P.GARDEN_PATH.size.y, 1)
	path.origin = P.GARDEN_PATH.position
	path.paving(Rect2i(-90,102,P.GARDEN_PATH.end.x + 90,22), 0, Vector2i(10,6), Color("aaa593"), true)
	path.paving(Rect2i(-31,66,44,58), 0, Vector2i(11,8), STONE, true)
	path.paving(Rect2i(35,102,42,38), 0, Vector2i(10,6), STONE, true)
	var lead := Vector2i(P.LOFT_CENTER-P.GARDEN_CENTER)
	path.paving(Rect2i(lead.x-28,66,39,36),0,Vector2i(11,8),STONE,true)
	path.save("garden_path")


func _court(garden := false) -> void:
	var v := V.new(P.COURT.size.x, P.COURT.size.y, 18)
	v.origin = P.COURT.position
	# Shallow patterned path and broken edging. Everything above it has a
	# matching footprint in the same lot description as the runtime.
	for r: Rect2i in (P.GARDEN_BEDS if garden else P.PLANTERS):
		v.paving(r.grow(4), 0, Vector2i(12,8), STONE)
		v.band(r, 0,5, CLAY)
		v.box(r.grow(-2),4,5,Color("564935"))
		for j in 50:
			var x := v.rng.randi_range(r.position.x + 4, r.end.x - 4)
			var y := v.rng.randi_range(r.position.y + 4, r.end.y - 4)
			v.foliage(x, y, 7, v.rng.randi_range(2, 5), Color("879452") if j % 3 else Color("567549"))
			if j % 4 == 0:
				v.b(x, y, 2, 2, 11, 12, Color("ca8850"))
	for r: Rect2i in (P.GARDEN_SEATS if garden else P.SEATS):
		for x in [r.position.x + 3, r.end.x - 5]:
			v.b(x, r.position.y, 2, 7, 0, 6, IRON)
		for y in range(r.position.y, r.end.y, 2):
			v.b(r.position.x,y,r.size.x,2,5,6,Color("895537") if y % 3 else Color("9c643e"))
		v.b(r.position.x,r.position.y,r.size.x,1,6,11, Color("875538"))
	for r: Rect2i in (P.GARDEN_RAILS if garden else P.GARDEN_WALLS):
		v.brick(r, 0,5, CLAY, Color("8d745b"))
		v.box(r, 5,6, TRIM)
		for x in range(r.position.x, r.end.x, 5):
			v.b(x,132,1,1,6,14,IRON)
		v.b(r.position.x,132,r.size.x,1,12,14,TEAL)
		for x in [r.position.x, r.end.x - 7]:
			v.brick(Rect2i(x,129,7,7),0,16,CLAY,Color("a58668"))
			v.band(Rect2i(x - 1,128,9,9),16,18,TRIM)
	v.save("garden_court" if garden else "court")
