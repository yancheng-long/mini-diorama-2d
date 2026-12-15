extends RefCounted

## Reusable street pieces for the lane. The flat paving is drawn by the wet
## ground shader underneath the sun, canopies and streetlight, like the street.
const P := preload("res://scripts/slab_plan.gd")
const V := preload("res://tools/lane_voxels.gd")
const DARK := Color("37413d")
const BRIGHT := Color("c5bd9b")
const BLUE := Color("31596c")
const GREEN := Color("507164")
const STRIPE := Color("c8ad72")
const BOARD := [
	["00100000100", "00100000100", "11111011111", "00100000100", "01110000100", "10101111111",
	 "10100000100", "00100011111", "00100000100", "00100000100", "00100111111"],
	["00010001000", "11111111111", "00010001000", "00000000000", "00010010000", "00100010001",
	 "01100010010", "10100011100", "00100010000", "00100010001", "00100001111"],
	["01111111110", "01000100010", "01111111110", "01000100010", "01000100010", "01111111110",
	 "00000100000", "01111111110", "00000100000", "00000100000", "11111111111"],
]


static func bake() -> void:
	_paving()
	_rack()
	_plaque()


static func _paving() -> void:
	var v := V.new(P.PAVING.size.x, P.PAVING.size.y, 1)
	v.origin = P.PAVING.position
	# A dogleg around the existing clinic joins the shared walkway and then
	# the front gate. Stay one kerb-width clear of the corner and shop backs.
	var granite := Color("989281")
	v.paving(Rect2i(-306, 42, 136, 24), 0, Vector2i(13, 8), granite, true)
	v.paving(Rect2i(-194, 42, 24, 85), 0, Vector2i(8, 13), granite, true)
	v.paving(Rect2i(-194, 103, 351, 24), 0, Vector2i(13, 8), granite, true)
	v.paving(Rect2i(-32, 66, 46, 74), 0, Vector2i(12, 8), Color("b3ac92"), true)
	for x in [-41, 20]:
		for y in range(69, 129, 6):
			v.b(x, y, 4, 5, 0, 1, DARK)
			v.b(x + 1, y, 1, 5, 0, 1, granite)
	for pos in [Vector2i(-249, 54), Vector2i(-52, 115), Vector2i(128, 115)]:
		for j in range(-6, 7):
			for i in range(-6, 7):
				var r := i * i + j * j
				if r <= 36:
					var cover := DARK if r > 26 else (Color("787a68") if (i + j) % 3 else Color("5e6256"))
					v.dot(pos.x + i, pos.y + j, 0, cover)
	for i in 160:
		var x := v.rng.randi_range(-178, 150)
		var y := v.rng.randi_range(98, 128)
		if x > -38 and x < 20:
			continue
		var c := Color("907744") if i % 3 else Color("758047")
		c.a = v.rng.randf_range(.44, .76)
		v.dot(x, y, 0, c)
		v.dot(x + 1, y + i % 2, 0, c)
	v.save("paving")


static func _plaque() -> void:
	var v := V.new(P.PLAQUE.size.x, P.PLAQUE.size.y, 22)
	for x in [3, 41]:
		v.b(x, 0, 2, 3, 0, 19, DARK)
		v.b(x - 1, 0, 4, 3, 0, 2, BRIGHT)
	v.b(0, 0, 46, 2, 7, 22, DARK)
	v.b(0, 2, 46, 1, 7, 22, BRIGHT)
	v.b(1, 2, 44, 1, 8, 21, BLUE)
	for i in BOARD.size():
		for y in 11:
			for x in 11:
				if BOARD[i][y][x] == "1":
					v.dot(2 + i * 12 + x, 2, 19 - y, Color("f1e9ce"))
	for j in 4:
		v.dot(40 + j, 2, 17 - j, STRIPE)
		v.dot(40 + j, 2, 11 + j, STRIPE)
	v.b(37, 2, 6, 1, 14, 15, STRIPE)
	v.save("plaque")


static func _line(v: V, y: int, a: Vector2, b: Vector2, tint: Color) -> void:
	var length := ceili(a.distance_to(b))
	for i in length + 1:
		var p := a.lerp(b, float(i) / length).round()
		v.dot(p.x, y, p.y, tint)


static func _bike(v: V, y: int, frame: Color, basket: bool) -> void:
	for x in [5, 18]:
		for i in 32:
			var dir := Vector2.RIGHT.rotated(i * TAU / 32)
			var rim := Vector2(x, 4) + (dir * 4.0).round()
			if i % 8 == 0:
				_line(v, y, Vector2(x, 4), rim, Color("909188"))
			v.dot(rim.x, y, rim.y, Color("343837"))
		v.dot(x, y + 1, 4, BRIGHT)
	for span in [[Vector2(5, 4), Vector2(9, 10)], [Vector2(5, 4), Vector2(12, 4)],
			[Vector2(9, 10), Vector2(12, 4)], [Vector2(12, 4), Vector2(16, 10)],
			[Vector2(16, 11), Vector2(18, 4)]]:
		_line(v, y, span[0], span[1], frame)
	v.b(7, y - 1, 4, 3, 10, 11, Color("493328"))
	v.b(15, y, 2, 1, 10, 13, BRIGHT)
	v.b(15, y - 3, 1, 7, 12, 13, DARK)
	v.b(1, y - 1, 6, 3, 9, 10, DARK)
	v.b(11, y + 1, 3, 1, 3, 6, DARK)
	v.b(2, y - 1, 1, 3, 8, 9, Color("a64739"))
	if basket:
		v.b(17, y - 2, 5, 5, 9, 10, DARK)
		v.rim(Rect2i(17, y - 2, 5, 5), 11, 12, DARK)
		for x in [17, 19, 21]:
			for j in [-2, 2]:
				v.b(x, y + j, 1, 1, 10, 11, DARK)


static func _rack() -> void:
	var v := V.new(P.RACK.size.x, P.RACK.size.y, 14, 2)
	for j in 2:
		v.row = j
		v.b(22, 0, 2, 60, 0, 2, Color("83867a"))
		for y in range(2, 60, 11):
			v.b(18, y, 5, 1, 5, 6, GREEN)
			for x in [18, 22]:
				v.b(x, y, 1, 1, 0, 6, GREEN)
		_bike(v, 6, GREEN, true)
		_bike(v, 17 if j == 0 else 28, Color("b08a44"), false)
		_bike(v, 39, Color("9b5140") if j == 1 else BLUE, true)
		if j == 0:
			_bike(v, 50, Color("854437"), false)
	v.save("bikes")
