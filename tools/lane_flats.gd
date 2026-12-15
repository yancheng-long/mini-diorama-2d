extends RefCounted

const P := preload("res://scripts/slab_plan.gd")
const V := preload("res://tools/lane_voxels.gd")
const LINEN := [Color("a5b5ac"), Color("b17961"), Color("597b83")]
const OAK := [Color("966a45"), Color("755040"), Color("8e7562")]
const WHITE := Color("ddd6bf")
const DARK := Color("354342")
const STONE := Color("a49986")
const CLAY := Color("9d5940")
const GREEN := Color("526b62")
const BLACK := Color("272e32")
const BRASS := Color("bd9353")


static func shells(modules := false) -> void:
	if modules:
		for variant in range(1,4):
			_shell_pack(variant)
	else:
		_shell_pack(0)


static func _shell_pack(variant: int) -> void:
	for profile in P.PARTS.size():
		var frame: Rect2i = P.Layout.envelope(profile,0).frame
		var v := V.new(frame.size.x,frame.size.y,32,4)
		var base := V.new(frame.size.x,frame.size.y,16,2)
		v.origin = frame.position
		base.origin = frame.position
		for side in 2:
			base.row = side
			base.mirror = side == 1
			for bay in 2:
				var inset := variant >= 2
				var shell := P.Layout.envelope(profile,bay,0,P.CORES[1].entry_shift if variant in [1,2] else 0,inset)
				v.row = bay*2+side
				v.mirror = base.mirror
				var tone: Color = [CLAY,GREEN,GREEN,WHITE][profile]
				if inset:
					tone = [Color("bba483"),Color("804c3e"),Color("935b43"),Color("637c82")][profile]
				for r: Rect2i in [shell.body,shell.balcony]:
					if bay == 0:
						base.band(r,0,16,STONE)
						base.rim(r,13,15,DARK)
					v.box(r,0,2,STONE)
					v.paving(r,1,Vector2i(23,5),OAK[profile%3],true)
				for r: Rect2i in shell.outer:
					v.brick(r,2,32,tone,tone.darkened(.19))
					v.box(r,29,31,WHITE)
					v.box(r,2,4,DARK)
					if inset:
						v.box(r,8,10,WHITE)
						v.box(r,27,29,DARK)
				for win: Rect2i in shell.windows:
					var balcony: bool = shell.balcony.encloses(win)
					_window(v,win,5 if balcony else 10,27,win.size.x == 12,inset)
					if balcony:
						v.box(win,11,12,BRASS)
				if profile == 3:
					for x in range(6,194,12):
						v.b(x,128,2,3,3,30,OAK[1])
				v.box(shell.gap,26,32,tone)
		v.save(P.Catalog.SHELL_NAMES[variant]%profile)
		if variant == 0:
			base.save("base%d"%profile)


static func bake() -> void:
	shells()
	var parts := V.new(36,36,32,P.Layout.ITEMS.size()*3)
	var strip := V.new(200,3,32,4)
	var tiles := V.new(200,140,1,5)
	for style in 3:
		for key in P.Layout.ITEMS:
			var box := Rect2i(Vector2i(3,3),P.Layout.ITEMS[key])
			_furnish(parts,{"furniture":{key:box}},style)
			parts.row += 1
		strip.row = style
		strip.b(0,0,200,3,2,32,WHITE.lerp(LINEN[style],.32))
		strip.b(0,0,200,3,2,5,OAK[style])
		strip.b(0,0,200,3,30,32,DARK)
		tiles.row = style
		tiles.paving(Rect2i(0,0,200,140),0,Vector2i(22,5),OAK[style],true)
	strip.row = 3
	strip.b(0,0,200,3,24,32,DARK)
	tiles.row = 3
	tiles.paving(Rect2i(0,0,200,140),0,Vector2i(7,7),Color("95a39c"))
	tiles.row = 4
	tiles.b(0,0,200,140,0,1,Color("61594f"))
	parts.save("furniture")
	strip.save("strip")
	tiles.save("tiles")
	_rooftops()
	_desk_objects()
	_ensembles()


static func _rooftops() -> void:
	for loft in [false,true]:
		var v := V.new(256 if loft else 292,144,29)
		v.origin = Vector2i(-28 if loft else -146,-70)
		var deck := Rect2i(24,-64,200 if loft else 106,129 if loft else 120)
		if loft:
			# The full east run extends to x=224.
			v.origin.x = -28
		else:
			v.band(Rect2i(-128,-65,104,138),0,3,STONE)
			for x in range(-128,-24):
				var h := 24-absi(x+76)*2/5
				v.b(x,-65,1,138,3,h,DARK)
				v.b(x,-65,1,138,h,h+2,GREEN.lightened(.14 if x%5==0 else .03))
				for y in range(-64,73,8):
					v.b(x,y,1,1,h+1,h+2,DARK)
			for x in [-142,130]:
				v.band(Rect2i(x,-32,16,39),0,4,STONE)
		v.band(deck,0,2,STONE)
		v.paving(deck,1,Vector2i(13,13),STONE)
		v.rim(deck,2,10,WHITE)
		v.b(24,-60,3,114,2,10,Color.TRANSPARENT)
		v.b(22,-31,10,16,0,2,GREEN)
		v.band(Rect2i(P.SHED),2,10,GREEN)
		if loft:
			v.band(Rect2i(P.TANK),2,17,STONE)
			for x in range(76,108,5):
				v.b(x,-51,2,31,17,19,DARK)
			for x in range(145,215,6):
				v.b(x,-56,3,42,21,23,OAK[0])
			for x in [145,209]:
				for y in [-56,-17]:
					v.b(x,y,3,3,2,22,OAK[1])
					v.b(x,-56,3,42,20,21,OAK[1])
		for bed: Rect2 in P.BEDS:
			v.band(Rect2i(bed),2,7,CLAY)
			for x in range(int(bed.position.x)+4,int(bed.end.x)-3,5):
				v.foliage(x,int(bed.get_center().y),10,5,GREEN)
		v.save("loft_roof" if loft else "garden_roof")


static func _window(v: V, win: Rect2i, low: int, high: int, frosted: bool, inset := false) -> void:
	var horizontal := win.size.x > win.size.y
	var length := maxi(win.size.x, win.size.y)
	v.box(win, low, high, Color.TRANSPARENT)
	v.box(win, low, low + 1, Color("aaa594"))
	v.box(win, high - 1, high, GREEN)
	for k in length:
		var q := win.position + (Vector2i(k, 1) if horizontal else Vector2i(1, k))
		var post := k == 0 or k == length - 1 or k % (6 if inset else 9) == 0
		for z in range(low + 1, high - 1):
			var c := Color("7a9ea8c9") if not frosted else Color("92aeace0")
			if (k + z) % 17 < 2:
				c = Color("b4ccd0cc")
			if post or z == high - (7 if inset else 5):
				c = Color("425653") if k % 18 else Color("d4cbbb")
			v.dot(q.x, q.y, z, c)


static func _furnish(v: V, plan: Dictionary, style: int) -> void:
	var wood: Color = OAK[style]
	var fabric: Color = LINEN[style]
	for key in plan.furniture:
		var r: Rect2i = plan.furniture[key]
		var x := r.position.x
		var y := r.position.y
		var w := r.size.x
		var h := r.size.y
		var top := 2 + int(P.CONTAINERS[key][3]) if P.CONTAINERS.has(key) else 12
		match key:
			"bed", "cot":
				v.band(r, 2, 6, wood.darkened(.22))
				v.band(r.grow(-1), 6, 9, WHITE)
				v.b(x, y, w, 2, 2, 15, wood)
				for j in (2 if key == "bed" else 1):
					v.band(Rect2i(x + 2 + 9 * j, y + 3, 8, 5), 9, 11, Color("e8dfcf"))
				v.b(x + 1, y + 10, w - 2, h - 11, 9, 11, fabric)
				v.b(x + 1, y + 10, w - 2, 3, 11, 12, fabric.lightened(.24))
				for k in range(y + 15, r.end.y - 1, 4):
					v.b(x + 1, k, w - 2, 1, 10, 11, fabric.darkened(.13))
			"wardrobe", "cabinet", "nightstand", "books", "sideboard":
				v.band(r, 2, top, wood)
				for col in range(1, w - 1, 6):
					v.b(x + col, r.end.y - 1, 1, 1, 3, top - 1, wood.darkened(.33))
					v.b(x + col + 2, r.end.y - 1, 1, 1, 7, 9, BRASS)
				if key == "nightstand":
					v.b(x + 3, y + 2, 1, 1, top, top + 5, BRASS)
					v.b(x + 1, y + 1, 5, 4, top + 4, top + 7, WHITE)
				elif key == "books":
					for k in range(0, w - 2, 2):
						var tint: Color = [CLAY, GREEN, WHITE, BRASS, DARK][k % 5]
						v.b(x + k + 1, y + 1, 2, h-2, top, top + 4 + k % 5, tint)
				elif key == "sideboard":
					v.band(Rect2i(x+3, y+1, 7, 5), top, top+3, GREEN)
					v.b(x+10, y+1, 2, 5, top, top+4, CLAY)
					v.b(x+w-6, y+1, 4, 4, top, top+4, WHITE)
					v.b(x+w-5, y+2, 2, 2, top+4, top+6, WHITE)
				elif key == "wardrobe":
					v.band(Rect2i(x + 3, y + 1, 11, 7), top, top + 4, Color("a78660"))
					v.b(x + 8, y + 1, 2, 7, top + 3, top + 4, WHITE)
			"stool", "bench":
				for col in [x+1, r.end.x-2]:
					for line in [y+1, r.end.y-2]:
						v.b(col, line, 1, 1, 2, 7, wood)
				v.band(r, 6, 8, fabric)
				v.b(x, y, w, 1, 7, 10, wood)
				if key == "bench":
					v.band(Rect2i(x+2, y+1, 6, 5), 8, 11, WHITE)
			"tea", "desk":
				if key == "tea":
					top = 8
				for col in [x + 1, r.end.x - 3]:
					for line in [y + 1, r.end.y - 3]:
						v.b(col, line, 2, 2, 2, top - 2, wood)
				v.band(r, top - 2, top, wood.lightened(.08))
				if key == "desk":
					continue
				v.b(x + 2, y + 2, 6, 5, top, top + 1, WHITE)
				v.b(x + 3, y + 3, 3, 1, top + 1, top + 2, DARK)
				v.b(x + w - 5, y + 2, 3, 3, top, top + 3, Color("7d4331"))
				v.dot(x + w - 4, y + 3, top + 2, DARK)
			"sofa", "chair":
				v.band(r, 2, 7, fabric.darkened(.3))
				for k in range(1, h - 2, 8):
					v.band(Rect2i(x, y + k, w - 2, 7), 7, 9, fabric)
				v.b(r.end.x - 3, y, 3, h, 5, 15, fabric.darkened(.12))
				v.b(x, y, w, 2, 5, 11, fabric.darkened(.07))
				v.b(x, r.end.y - 2, w, 2, 5, 11, fabric.darkened(.07))
				v.b(x + 2, y + 2, 4, 5, 9, 13, Color("c9ad79"))
			"media":
				v.band(r, 2, 8, wood)
				v.b(x + 2, y + 2, 3, h - 4, 8, 19, BLACK)
				v.b(x + 5, y + 3, 1, h - 6, 10, 18, Color("455258"))
			"fridge", "washer":
				v.band(r, 2, top, Color("cdcbb9"))
				v.rim(r, top - 6, top - 5, Color("798684"))
				if key == "washer":
					v.box(r.grow(-2), top, top + 1, Color("546c72"))
				else:
					v.b(x, y + 1, 1, 2, 9, top - 2, DARK)
			"wc":
				v.band(Rect2i(x + 1, y + 2, 5, 7), 2, 6, Color("aeaf9f"))
				v.band(Rect2i(x, y, 7, 3), 2, 11, WHITE)
				v.band(Rect2i(x, y + 3, 7, 6), 6, 8, WHITE)
				v.b(x + 1, y + 4, 5, 4, 7, 8, Color("82908b"))
				v.dot(x + 3, y + 1, 10, BRASS)
			"counter", "vanity", "prep":
				v.band(r, 2, top - 1, GREEN)
				v.box(r, top - 1, top, WHITE)
				if key == "prep":
					v.b(x+2, y+1, 6, h-2, top, top+1, wood)
					v.b(x+10, y+1, 2, 2, top, top+4, GREEN)
					continue
				v.b(x + 1, y + 1, 6 if key == "counter" else 9, h - 2, top, top + 1, Color("839596"))
				v.b(x + 3, y, 2, 2, top, top + 4, STONE)
				if key == "counter":
					v.b(r.end.x-10, y+1, 9, 6, top, top+1, DARK)
					for j in [w-9, w-5]:
						v.b(x + j, y + 2, 3, 3, top + 1, top + 2, BLACK)
			"plant":
				v.band(r.grow(-1), 2, 6, CLAY)
				v.foliage(x + 3, y + 3, 9, 4, Color("678349"))


static func _ensembles() -> void:
	# A pair of tucked-in chairs moves with the table. The complete dining
	# set fits the existing interaction and push footprint.
	var table := V.new(20, 20, 9)
	for x in [2, 14]:
		table.band(Rect2i(x, 6, 4, 8), 4, 6, LINEN[0])
		for y in [6, 12]:
			table.b(x, y, 2, 2, 0, 5, OAK[1])
		table.b(1 if x == 2 else 17, 6, 2, 8, 1, 9, OAK[0])
	for x in [5, 13]:
		for y in [3, 15]:
			table.b(x, y, 2, 2, 0, 7, OAK[1])
	table.band(Rect2i(4, 2, 12, 16), 6, 9, OAK[0])
	table.rim(Rect2i(4, 2, 12, 16), 8, 9, OAK[1])
	table.b(8, 2, 4, 16, 8, 9, Color("c2b392"))
	for x in [5, 12]:
		table.b(x, 8, 3, 4, 8, 9, WHITE)
		table.b(x+1, 9, 1, 2, 8, 9, Color("b5c7be"))
	table.save("dining")

	var rug := V.new(34, 26, 1, 9)
	for style in 3:
		var c: Color = [Color("8a6954"), Color("68797a"), Color("996f5a")][style]
		for size in P.Layout.Fit.RUGS:
			var r := Rect2i(Vector2i.ZERO, size)
			rug.box(r, 0, 1, c)
			rug.rim(r, 0, 1, c.darkened(.24))
			rug.rim(r.grow(-2), 0, 1, c.lightened(.23))
			for i in range(4, size.x-3, 3):
				for j in range(4, size.y-3, 3):
					rug.dot(i, j, 0, c.lightened(.08 if (i+j)%2 else .14))
			rug.row += 1
	rug.save("rug")

	for key in P.CONTAINERS:
		var size: Vector2i = P.Layout.ITEMS[key]
		var slices: int = P.CONTAINERS[key][3]
		var mask := V.new(size.x+2, size.y+2, slices)
		mask.b(1, 1, size.x, size.y, 0, slices, Color.WHITE)
		mask.save("hover_" + key)


static func _desk_objects() -> void:
	var v := V.new(P.Layout.ITEMS.desk.x, P.Layout.ITEMS.desk.y, 12, P.FAMILIES.size())
	# Seedlings, vintage machine, watercolour, toy truck, book piles, parcel.
	# All six stay inside the desk footprint. No new interaction targets.
	for x in [3, 9, 14]:
		v.band(Rect2i(x - 2, 2, 4, 4), 0, 4, CLAY)
		v.foliage(x, 4, 6 + (x % 2), 3, Color("688451"))
	v.row = 1
	v.band(Rect2i(1, 1, 15, 7), 0, 2, GREEN)
	v.b(10, 2, 3, 4, 2, 8, BLACK)
	v.b(3, 2, 10, 3, 6, 8, BLACK)
	v.b(3, 3, 1, 1, 2, 7, STONE)
	v.b(13, 1, 2, 5, 4, 9, DARK)
	v.b(7, 2, 2, 2, 8, 10, CLAY)
	v.b(1, 5, 8, 4, 2, 3, WHITE)
	v.row = 2
	v.b(1, 1, 10, 7, 0, 1, WHITE)
	v.b(2, 3, 7, 4, 1, 2, GREEN)
	v.b(4, 3, 3, 2, 2, 3, BRASS)
	v.band(Rect2i(13, 1, 4, 4), 0, 5, CLAY)
	for x in [13, 15, 16]:
		v.b(x, 3, 1, 1, 5, 8 + x % 3, OAK[0])
	v.row = 3
	v.b(3, 1, 12, 6, 1, 3, CLAY)
	for x in [4, 12]:
		for y in [0, 6]:
			v.b(x, y, 3, 2, 0, 3, BLACK)
	v.b(3, 1, 4, 6, 3, 6, Color("bc4c3c"))
	v.b(3, 1, 4, 6, 4, 5, Color("739396"))
	v.row = 4
	for j in 5:
		var x := 1 + (j % 2)
		v.b(x, 1, 8, 7, j * 2, 2 * j + 1, WHITE)
		v.b(x, 1, 8, 7, 2 * j + 1, 2 * j + 2, LINEN[j % 3])
	v.b(12, 2, 4, 4, 0, 4, GREEN)
	v.b(13, 3, 2, 2, 3, 4, DARK)
	v.row = 5
	v.band(Rect2i(3, 1, 12, 7), 0, 6, Color("ba9161"))
	v.b(8, 1, 2, 7, 0, 6, Color("e2cb91"))
	v.b(10, 2, 4, 3, 5, 6, WHITE)
	v.save("desk")
