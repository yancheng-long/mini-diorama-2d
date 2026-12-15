extends SceneTree

const C := preload("res://scripts/residential_court.gd")
const V := preload("res://tools/lane_voxels.gd")
const IRON := Color("394340")
const TEAL := Color("43645e")
const BONE := Color("d2c6a8")
const RUST := Color("874a38")
const GOLD := Color("dda648")
const GLASS := Color("75949ab8")
const DARK := Color("282e2e")


func _initialize() -> void:
	_drive()
	_booth()
	_bins()
	_green()
	_fence()
	print("PASS courtyard kit")
	quit()


func _drive() -> void:
	var v := V.new(C.SIZE.x,C.SIZE.y,1,2)
	for row in 2:
		v.row = row
		v.paving(Rect2i(7,216,72,132),0,Vector2i(12,8),Color("98917e"),true)
		v.paving(Rect2i(10,155,69,36),0,Vector2i(10,7),Color("908a76"),true)
		var road := Rect2i(78,7,68,C.SIZE.y-7)
		if row:
			v.paving(Rect2i(7,7,71,150),0,Vector2i(23,21),Color("696969"))
		v.paving(road,0,Vector2i(23,21),Color("696969"))
		for x in [78,144]:
			v.b(x,7,2,C.SIZE.y-7,0,1,BONE)
		if row:
			v.b(78,8,2,99,0,1,Color("696969"))
		for i in (4 if row else 2):
			var r: Rect2i = C.BAYS[i]
			v.rim(r,0,1,BONE)
			for x in [5,20]:
				v.b(r.position.x+x,17,7,3,0,1,DARK)
				v.b(r.position.x+x+2,17,3,2,0,1,GOLD)
			for x in [8,23]:
				v.b(r.position.x+x,30,2,27,0,1,Color("545456"))
		for y in range(100,316,24):
			v.b(110,y,2,11,0,1,GOLD)
		v.paving(Rect2i(0,190,79,24),0,Vector2i(13,8),Color("a19c8b"),true)
		for x in range(82,144,8):
			v.b(x,192,4,20,0,1,BONE)
		for i in 700:
			var x := v.rng.randi_range(80,143)
			var y := v.rng.randi_range(10,350)
			v.dot(x,y,0,Color("585751") if i%7 else Color("92723e"))
		for x in [92,128]:
			var d := 1 if x==128 else -1
			var y := 295 if d==1 else 315
			for i in 10:
				v.b(x-i/2,y+i*d,1+i,1,0,1,BONE)
			v.b(x-1,mini(y,y+20*d),3,21,0,1,BONE)
		v.b(81,332,26,2,0,1,BONE)
		for y in [116,246,324]:
			v.b(138,y,5,10,0,1,IRON)
			for i in 4:
				v.b(138,y+1+i*2,5,1,0,1,DARK)
	v.save("court_drive")


func _booth() -> void:
	var v := V.new(46,38,32)
	v.paving(Rect2i(0,0,46,38),0,Vector2i(6,6),Color("a39a84"))
	for r: Rect2i in C.BOOTH_SOLIDS.slice(0,5):
		v.brick(r,0,11,RUST,Color("a68b70"))
		v.box(r,10,12,BONE)
		v.box(r,12,27,GLASS)
		v.box(r,26,30,TEAL)
		v.box(r,20,21,IRON)
	for x in [0,43]:
		for y in [0,11,24,35]:
			v.b(x,y,3,3,11,30,TEAL)
	for x in [10,29]:
		v.b(x,35,3,3,0,30,TEAL)
	v.b(12,35,18,3,0,1,BONE)
	for x in [10,29]:
		v.b(x,37,2,1,16,23,GOLD)
	v.band(C.BOOTH_SOLIDS[5],1,11,Color("845f41"))
	v.band(C.BOOTH_SOLIDS[6],1,21,TEAL)
	v.b(33,15,7,10,11,12,BONE)
	v.b(36,16,1,8,12,13,RUST)
	v.b(34,6,6,7,11,17,IRON)
	v.b(33,7,1,5,12,16,GLASS)
	v.band(Rect2i(35,27,3,3),11,15,GOLD)
	v.save("court_guard")
	var roof := V.new(52,44,7)
	roof.band(Rect2i(0,0,52,44),0,2,BONE)
	roof.band(Rect2i(1,1,50,42),2,4,TEAL)
	for x in range(2,51,4):
		roof.b(x,1,1,42,4,5,Color("69817a"))
	roof.band(Rect2i(5,5,14,10),4,7,IRON)
	for y in range(6,14,2):
		roof.b(6,y,12,1,6,7,Color("86918b"))
	roof.save("court_guard_roof")


func _bins() -> void:
	var v := V.new(48,24,22,2)
	for row in 2:
		v.row = row
		v.band(Rect2i(0,0,48,24),0,2,Color("918d82"))
		v.brick(Rect2i(0,0,48,3),2,18,RUST,BONE)
		for x in [0,45]:
			v.brick(Rect2i(x,3,3,19),2,12,RUST,BONE)
		for i in 3:
			var x := 5+i*13
			var c: Color = [TEAL,Color("495f78"),IRON][i]
			v.band(Rect2i(x,6,11,13),2,16,c)
			v.band(Rect2i(x-1,5,13,15),16,18,c.lightened(.17))
			v.b(x+3,18,5,1,18,19,DARK)
			v.b(x+3,18,5,1,9,14,BONE)
			if row and i==2:
				v.b(x,7,11,10,17,18,DARK)
				v.b(x,5,11,2,17,22,c)
				v.b(x+1,8,5,4,18,20,Color("9b7855"))
	v.save("court_bins")


func _green() -> void:
	var v := V.new(52,16,19,2)
	for row in 2:
		v.row = row
		v.brick(Rect2i(0,0,52,16),0,5,RUST,BONE)
		v.box(Rect2i(2,2,48,12),4,5,Color("544537"))
		for x in range(5,48,4):
			v.foliage(x,7,8,4,Color("567049"))
			v.foliage(x,10,8,3,Color("809054"))
			if row and x%3:
				v.foliage(x,7,12,5,Color("536346"))
			else:
				v.b(x,9,2,2,11,12,GOLD)
	v.save("court_bed")


func _fence() -> void:
	for size: Vector2i in [C.BACK.size,C.WEST.size,C.EAST.size,Vector2i(8,5)]:
		var v := V.new(size.x,size.y,20)
		var r := Rect2i(Vector2i.ZERO,size)
		v.brick(r,0,6,RUST,Color("907766"))
		v.box(r,6,7,BONE)
		var vertical := size.y > size.x
		var length := maxi(size.x,size.y)
		for i in length:
			var band := Rect2i(1,i,3,1) if vertical else Rect2i(i,1,1,3)
			if i%4==0:
				v.box(band,7,16,IRON)
			v.box(band,14,15,TEAL)
			if i%36<5 or i>=length-5:
				var pier := Rect2i(0,i,5,1) if vertical else Rect2i(i,0,1,5)
				v.box(pier,7,18,RUST)
				v.box(pier,18,20,BONE)
		v.save("court_fence%d"%length)
