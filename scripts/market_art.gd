extends RefCounted

const V := preload("res://tools/lane_voxels.gd")
const M := preload("res://scripts/market_plan.gd")
const Finishes := preload("res://scripts/street_finishes.gd")
# Reuse the archived small-shop joinery and awning colours. The trade and
# the door are owned by MarketPlan, regardless of the finish that is picked.
const SHOPFRONTS := [
	[Color("34765e"),Color("74ac51")], [Color("704735"),Color("bd874d")],
	[Color("99462e"),Color("e29b43")], [Color("344a61"),Color("8c3940")],
	[Color("53665a"),Color("96aa91")],
]
const SHOP_TYPES := [[1,3,4],[0,4],[2,3],[0,3],[1,2],[0,3],[1,4],[0,4]]
const STYLES := [["studio","records"],["cafe","studio"],["closed","ware"],
	["records","studio"],["cafe","studio"],["records","closed"],["studio","cafe"],["records","ware"]]
const INK := Color("242b2e")
const IVORY := Color("ffe8b4")
const BRASS := Color("ce9651")
const FRAME := [Color("59342b"), Color("255454"), Color("394759"),Color("126c68"),Color("612f29"),Color("186659"),Color("503347"),Color("294d44")]
const FACE := [Color("77392b"), Color("dfd3ae"), Color("cd582b"),Color("ed9b39"),Color("b8412e"),Color("e1f0df"),Color("c69292"),Color("7b9a47")]
const STOCK := [Color("87453a"),Color("c39b58"),Color("4a736f"),Color("657488"),Color("e0ce9e")]
const BLOOM := [Color("ff9b79"),Color("edc054"),Color("eecec2"),Color("ce5260")]

static func _flowers(v:V,x:int,y:int,z:int) -> void:
	v.b(x-2,y-2,4,4,z,z+4,Color("aa593e"))
	v.b(x-2,y-2,4,4,z+3,z+4,BRASS)
	v.foliage(x,y,z+5,3,Color("66853e"))
	for i in 3:
		v.b(x-2+i*2,y+v.rng.randi_range(-2,1),2,2,z+7,z+9,BLOOM[v.rng.randi_range(0,3)])

# Retail fixtures are built wholly inside their planned collision rectangles.
const GOODS := [Color("d85839"),Color("eba93b"),Color("9aac47"),Color("488eac"),Color("e9d6a0")]
const STEEL := Color("91a4a1")
const PORCELAIN := Color("e6eee2")
const SEAT := Color("a54231")

static func _fixture(v:V,r:Rect2i,kind:String,t:int) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var right := r.end.x
	var end := r.end.y
	match kind:
		"kitchen":
			v.band(r,0,12,STEEL)
			v.b(x+1,y+1,10,6,12,13,INK)
			v.b(x+2,y+2,8,4,12,13,Color("668b98"))
			v.b(x+5,y+1,2,3,13,16,PORCELAIN)
			for i in range(right-9,right-26,-8):
				v.b(i,y+1,7,7,12,13,INK)
				v.b(i+1,y+2,5,5,13,14,STEEL)
				v.b(i+2,y+3,3,3,14,15,Color("54443a"))
			v.b(x+13,y+2,6,5,12,13,BRASS)
			v.b(x+15,y+3,3,2,13,14,Color("7b9a47"))
		"booth","table":
			var along := w>h
			var length := w if along else h
			v.band(r,0,4,FRAME[t])
			var seats := maxi(1,length/14)
			for i in seats:
				var lo := i*length/seats
				var hi := (i+1)*length/seats
				var bay := Rect2i(x+lo,y,hi-lo,h) if along else Rect2i(x,y+lo,w,hi-lo)
				var mid := bay.get_center()
				v.box(bay.grow(-1),4,7,SEAT)
				if along:
					v.b(bay.position.x,y,2,h,4,12,SEAT)
				else:
					v.b(x,bay.position.y,w,2,4,12,SEAT)
				v.band(Rect2i(mid.x-3,mid.y-3,7,7),7,11,Color("ce9361"))
				v.b(mid.x-2,mid.y-1,3,3,11,12,PORCELAIN)
				v.b(mid.x+2,mid.y-2,1,3,11,12,INK)
		"cooler":
			v.band(r,0,17,FRAME[t])
			for j in range(y,end-7,9):
				v.b(x+1,j+1,7,7,17,18,Color("a7d9da"))
				for k in [2,5]:
					v.b(x+k,j+2,2,4,18,19,GOODS[v.rng.randi_range(0,4)])
					v.b(x+k,j+3,2,2,19,20,PORCELAIN)
				v.b(x+1,j+1,7,7,20,21,Color("bee6ec88"))
				v.b(x+1,j+1,1,7,21,22,IVORY)
			v.b(x,end-1,w,1,7,16,STEEL)
		"rail":
			v.band(r,0,3,FRAME[t])
			v.b(x+4,y,1,h,20,21,BRASS)
			for j in [y,end-1]:
				v.b(x+4,j,1,1,3,21,BRASS)
			for j in range(y+1,end-2,3):
				var cloth:Color = STOCK[v.rng.randi_range(0,4)]
				v.b(x+1,j,7,2,v.rng.randi_range(5,10),17,cloth)
				v.b(x,j,9,2,16,18,cloth.lightened(.12))
				v.b(x+4,j,1,1,18,20,IVORY)
		"dispensary","medicine","care":
			var high := 11 if kind=="care" else 16
			v.band(r,0,high,PORCELAIN)
			for i in range(x+1,right-3,4):
				for j in range(y+1,end-3,4):
					var c:Color = [Color("428d85"),Color("8faac8"),Color("db9162")][v.rng.randi_range(0,2)]
					v.b(i,j,3,3,high,high+3,c)
					v.b(i,j,3,2,high+3,high+4,PORCELAIN)
			v.b(x,end-1,w,1,6,8,FRAME[t])
		"snacks","folded","produce":
			v.band(r,0,9,FRAME[t])
			for i in range(x+1,right-6,8):
				for j in range(y+1,end-6,8):
					if kind=="folded":
						for k in 3:
							v.b(i,j,7,6,9+k*2,11+k*2,STOCK[v.rng.randi_range(0,4)])
						v.b(i+2,j,3,1,15,16,IVORY)
					elif kind=="produce":
						v.b(i,j,7,7,9,11,BRASS)
						var c:Color = GOODS[v.rng.randi_range(0,2)]
						for a in [1,4]:
							for b in [1,4]:
								v.b(i+a,j+b,2,2,11,13,c)
								v.b(i+a,j+b,1,1,13,14,Color("687d37"))
					else:
						for a in [0,4]:
							v.b(i+a,j,3,6,9,15,GOODS[v.rng.randi_range(0,4)])
							v.b(i+a,j+1,3,2,15,16,IVORY)


static func _window(v:V,t:int,a:int,b:int) -> void:
	match t:
		M.Shop.CORNER:
			v.b(a,102,b-a,1,14,16,FACE[t])
			v.b(a,102,b-a,1,16,17,IVORY)
			for x in range(a+1,b-3,4):
				v.b(x,102,3,2,6,11,GOODS[v.rng.randi_range(0,4)])
		M.Shop.DINER:
			for x in range(a+4,b-3,12):
				v.b(x,104,1,1,21,25,INK)
				v.b(x-2,104,5,3,15,21,Color("d45831"))
				v.b(x-1,106,3,1,16,20,IVORY)
				v.b(x-1,104,3,3,14,15,INK)
			v.b(a,102,b-a,2,6,9,FRAME[t])
		M.Shop.CHEMIST:
			v.b(a,102,b-a,1,8,11,FRAME[t])
			for x in range(a+3,b-3,16):
				v.b(x-1,103,3,1,12,19,PORCELAIN)
				v.b(x-3,103,7,1,14,17,PORCELAIN)
		M.Shop.FASHION:
			for x in range(a+5,b-4,12):
				v.b(x,102,1,2,6,18,BRASS)
				v.b(x-1,102,3,2,18,21,IVORY)
				var cloth:Color = STOCK[v.rng.randi_range(0,4)]
				v.b(x-2,102,5,2,10,18,cloth)
				v.b(x-4,102,9,2,15,18,cloth)
				v.b(x-2,103,5,1,12,13,BRASS)
		M.Shop.GROCERY:
			for x in range(a+1,b-6,7):
				v.b(x,102,6,3,6,9,BRASS)
				for i in 3:
					v.b(x+i*2,102,2,3,9,12,GOODS[v.rng.randi_range(0,2)])
			v.b(a,103,b-a,1,20,22,IVORY)


static func _back_panel(v:V,x:int,t:int) -> void:
	v.b(x,5,27,1,10,28,FRAME[t])
	match t:
		M.Shop.DINER:
			v.b(x,5,27,2,20,23,STEEL)
			v.b(x+7,5,13,2,23,31,STEEL.darkened(.14))
			for i in range(2,25,3):
				v.b(x+i,6,1,1,20,22,INK)
			for i in [4,13,22]:
				v.b(x+i,6,1,1,14,20,BRASS)
				v.b(x+i-2,6,5,1,11,16,INK)
		M.Shop.FASHION:
			v.b(x,6,27,1,25,26,BRASS)
			for i in range(4,26,6):
				var color:Color = STOCK[v.rng.randi_range(0,4)]
				v.b(x+i,6,1,1,22,25,IVORY)
				v.b(x+i-2,6,5,1,18,22,color)
				v.b(x+i-1,6,3,1,12,22,color)
		M.Shop.CHEMIST:
			for i in range(1,26,5):
				for z in [11,16,21]:
					v.b(x+i,6,4,1,z,z+4,PORCELAIN)
					v.b(x+i+1,6,2,1,z+2,z+3,FRAME[t])
		_:
			for z in [11,18,25]:
				v.b(x,5,27,3,z,z+1,BRASS)
				for i in range(2,24,4):
					v.b(x+i,6,3,1,z+1,z+v.rng.randi_range(3,6),STOCK[v.rng.randi_range(0,4)])


static func _interior(v:V,p:Dictionary,t:int) -> void:
	var material:int = p.get("appearance",{}).get("finish",0)
	var base:Color = [Color("b1926e"),Color("c3c6a1"),Color("969b96"),Color("c9dabf"),Color("d29968"),Color("bedfdc"),Color("d8bdb1"),Color("aec0a0")][t]
	for w:Rect2i in p.walls:
		if material==1 and w not in p.front and w.size.y>2:
			v.brick(w,0,35,base.darkened(.08),base.darkened(.32))
		else:
			v.box(w,0,35,base)
			if material==2:
				for z in range(9,32,5):
					v.box(w,z,z+1,base.darkened(.18))
		v.box(w,0,7,FRAME[t])
		v.box(w,32,35,INK)
	var back:int = p.get("back",32 if p.form==M.Form.ELBOW else 0)
	for x in range(back+8,v.w-31,37):
		_back_panel(v,x,t)
	for r:Rect2i in p.shelves:
		var against := r.position.x==4 or r.end.x==v.w-4
		var h := 19 if against and r.size.y>30 else 9
		var role:String = p.get("roles",{}).get(r,"shelf")
		if role not in ["storage","shelf"]:
			_fixture(v,r,role,t)
			continue
		if role=="storage":
			v.band(r,0,7,FRAME[t])
			for x in range(r.position.x,r.end.x-6,8):
				var height := v.rng.randi_range(12,17)
				v.band(Rect2i(x,r.position.y,7,8),7,height,Color("bd905f"))
				v.b(x+3,r.position.y,1,8,height-1,height,IVORY)
				v.b(x+1,r.position.y+7,3,1,9,11,IVORY)
			continue
		v.band(r,0,h,FRAME[t])
		v.rim(r,h-1,h,BRASS)
		for y in range(r.position.y+4,r.end.y-3,8):
			for x in range(r.position.x+4,r.end.x-3,8):
				if t==0:
					for i in range(-3,4,2):
						var top := h+v.rng.randi_range(4,9)
						v.b(x+i,y-3,2,6,h,top,STOCK[v.rng.randi_range(0,4)])
						v.b(x+i,y-2,1,4,top-1,top,IVORY)
				elif t==1:
					_flowers(v,x,y,h)
				else:
					v.b(x-3,y-3,6,6,h,h+4,FACE[t] if y%3 else BRASS)
					v.b(x-2,y-2,4,4,h+3,h+4,INK)
					v.b(x-1,y-1,2,2,h+3,h+5,Color("a8ada9"))
	var shift:int = 41-p.cash.position.x
	v.origin.y = 13-p.cash.position.y
	v.band(Rect2i(p.cash.position.x,13,30,10),0,14,FRAME[t])
	v.box(Rect2i(p.cash.position.x,13,30,10),12,14,BRASS)
	v.b(44-shift,14,9,7,14,18,INK)
	v.b(45-shift,19,7,1,16,18,Color("96c5ae"))
	v.b(56-shift,15,8,6,14,15,IVORY)
	v.b(57-shift,16,5,1,14,15,FRAME[t])
	match t:
		M.Shop.FLOWERS:
			_flowers(v,67-shift,18,14)
		M.Shop.GROCERY:
			v.b(54-shift,14,16,8,13,15,INK)
			for i in range(55,69,3):
				v.b(i-shift,14,1,8,14,15,STEEL.darkened(.32))
		M.Shop.CHEMIST:
			v.b(41-shift,13,30,10,12,14,PORCELAIN)
			for i in [56,61,66]:
				v.b(i-shift,16,3,4,14,18,FRAME[t])
				v.b(i-shift,17,3,2,18,19,IVORY)
		M.Shop.DINER:
			for i in [56,64]:
				v.b(i-shift,15,6,6,14,16,PORCELAIN)
				v.b(i+1-shift,16,4,4,16,17,SEAT)
	v.origin.y=0

static func _canopy(v:V,a:int,b:int,kind:int,frame:Color,tint:Color,edge:Color) -> void:
	var length := b-a
	if length<5:
		return
	match kind:
		0: # Timber fascia and brass drip edge
			for x in range(a,b-1,3):
				v.b(x,105,2,2,25,34,tint.lightened(.12))
			v.b(a,104,length,6,23,25,frame)
			v.b(a,109,length,1,24,25,edge)
		1: # Folded canvas with a scalloped hem
			for x in range(a,b,5):
				var panel := mini(5,b-x)
				var fabric := IVORY if ((x-a)/5)%2 == 0 else tint
				for i in 5:
					v.b(x,104+i,panel,2,23-i/2,25-i/2,fabric)
				v.b(x,109,panel,1,20,22,fabric.darkened(.12))
				v.b(x,109,panel,1,20,21,frame)
		2: # Glazed cantilever on thin metal brackets
			v.b(a,104,length,6,25,26,Color("9abec6b9"))
			v.b(a,109,length,1,24,26,frame)
			for x in range(a,b,12):
				v.b(x,105,1,5,24,26,edge)
				v.b(x,105,1,2,21,25,frame)
		3: # Recessed sign band and ribbed lintel
			v.b(a,105,length,1,26,33,frame)
			for x in range(a,b,5):
				v.b(x,106,1,1,26,33,tint)
			v.b(a,104,length,4,24,26,edge)


static func _badge(v:V,x:int,style:int,face:Color,edge:Color,icon:Image) -> void:
	if style==1:
		for i in 16:
			var inset := maxi(0,absi(i*2-15)/2-4)
			v.b(x-2+inset,104,16-2*inset,4,19+i,20+i,edge)
			v.b(x-1+inset,107,14-2*inset,1,19+i,20+i,face)
	else:
		v.b(x-2,104,16,4,19,35,INK if style==0 else edge)
		v.b(x-1,107,14,1,20,34,face)
		if style==2:
			for dx in [-4,14]:
				v.b(x+dx,105,2,2,21,33,INK)
				v.b(x+dx,107,2,1,23,31,IVORY)
	for y in 12:
		for dx in 12:
			if icon.get_pixel(dx,y).a>.32:
				v.dot(x+dx,108,32-y,IVORY)


# Keep the full icon on wide shops. On narrow lots a single lintel spans
# the door and display, always above the opening and before the corner cut.
static func _fascia(v:V,p:Dictionary,limit:int,frame:Color,edge:Color,icon:Image) -> void:
	var t:int = p.trade
	var width:int = Finishes.LETTER_WIDTHS[t]
	var hinge:int = p.hinge.x
	var left := 4
	var right := hinge-2
	if limit-hinge-24 > right-left:
		left = hinge+20
		right = limit-4
	if right-left >= width+4:
		_badge(v,hinge+2,p.appearance.sign,frame,edge,icon)
	else:
		left = 3
		right = limit-3
	var x := (left+right-width)/2
	var powered := M.has_power(p.get("id",""))
	var ink := Color("efffec80") if t in [3,5,7] else Color("ffe4a880")
	if not powered:
		ink = Color("e1cda5")
	v.b(left,105,right-left,3,25,35,INK)
	v.b(left+1,107,right-left-2,1,25,34,frame.darkened(.32))
	v.b(left,108,right-left,1,34,35,edge)
	for j in 9:
		for i in width:
			if lettering.get_pixel(i,t*9+j).a > .5:
				v.dot(x+i,108,33-j,ink)
	if powered:
		# Small, downward-facing lamps under the two ends of the return.
		for dx in [left+1,right-3]:
			v.b(dx,106,2,2,24,25,Color("ffebbaa0"))


static func _front(v:V,p:Dictionary,t:int,icon:Image) -> void:
	var style:Dictionary = p.get("appearance",{"trim":0,"canopy":t,"glazing":t,"sign":0})
	var frame:Color = [FRAME[t],INK,FRAME[t].lightened(.13)][style.trim]
	var tint:Color = [FACE[t],FACE[t].darkened(.18),FACE[t].lerp(BRASS,.22)][style.trim]
	var edge:Color = [BRASS,IVORY,Color("abc3bb")][style.trim]
	var key := WorldChunkStore.hash_int(style.stock_seed)
	var scheme:Array = SHOPFRONTS[SHOP_TYPES[t][key%SHOP_TYPES[t].size()]]
	var options:Array = Finishes.FINISHES[STYLES[t][(key>>3)%2]]
	var finish:Array = options[(key>>5)%options.size()]
	frame = frame.lerp(scheme[0],.47)
	edge = edge.lerp(scheme[1],.58)
	tint = tint.lerp(finish[0],.20).lerp(finish[1],.12)
	v.origin.y = 110-v.h
	var limit:int = p.get("limit",80 if p.form==M.Form.BEVEL else v.w)
	v.b(0,100,limit,5,25,35,tint)
	v.b(0,100,limit,6,34,35,INK)
	for wall:Rect2i in p.front:
		var a := wall.position.x+2
		var b := wall.end.x-2
		v.b(wall.position.x,100,wall.size.x,4,0,25,frame)
		v.b(a,100,b-a,4,5,24,Color.TRANSPARENT)
		v.b(a,101,b-a,1,5,24,Color("638d9b95"))
		v.b(a,103,b-a,3,4,6,BRASS if t==0 else IVORY)
		if style.glazing==0:
			v.b(a,102,b-a,2,17,18,frame)
		elif style.glazing==2:
			v.b(a,102,b-a,2,19,20,edge)
			for x in range(a,b,6):
				v.b(x,102,1,2,20,24,frame)
		for x in range(a,b,[12,24,18][style.glazing]):
			v.b(x,100,1,4,5,24,frame)
			if x+5<b:
				for i in 4:
					v.dot(x+1+i,102,15+i,Color("e6f5e695"))
		if t==0:
			for x in range(a+1,b-2,3):
				v.b(x,102,2,2,6,v.rng.randi_range(9,14),STOCK[v.rng.randi_range(0,4)])
				v.b(x,103,2,1,7,8,IVORY)
		elif t==1 and b-a>30:
			for x in range(a+5,b-4,8):
				_flowers(v,x,104,5)
		elif t==2:
			for z in range(17 if b-a>30 else 6,25,2):
				v.b(a,103,b-a,2,z,z+2,Color("697378"))
				v.b(a,104,b-a,1,z,z+1,Color("adb3ad"))
			for x in range(a+2,b-8,10):
				v.b(x,102,8,3,6,11,tint)
				v.b(x+2,103,4,2,11,12,INK)
		_window(v,t,a,b)
		_canopy(v,wall.position.x,wall.end.x,style.canopy,frame,tint,edge)
	for x in [1,limit-4]:
		v.b(x,103,3,3,0,34,frame)
		v.b(x,105,2,1,7,29,edge)
		if t==1:
			for z in range(14,32,4):
				v.foliage(clampi(x+1,4,limit-5),105,z,3,Color("688540"))
	_fascia(v,p,limit,frame,edge,icon)
	v.origin.y=0

# Build local stacks once at world creation. No per-frame voxel work.
static var badges:Image
static var lettering:Image

static func build(p:Dictionary) -> Array:
	var t:int = p.trade
	var w:int = p.size.x
	var h:int = p.size.y
	var shell := V.new(w,h,35)
	shell.rng.seed = p.appearance.stock_seed
	var roof:int = p.appearance.roof
	var floorboard := V.new(w,h,1)
	var cover := V.new(w,h,22 if p.mixed else 6)
	if badges==null:
		badges = preload("res://assets/sprites/lane_market_badges.png").get_image()
		lettering = preload("res://assets/sprites/street/lettering.png").get_image()
	_interior(shell,p,t)
	_front(shell,p,t,badges.get_region(Rect2i(0,t*12,12,12)))
	for panel:Rect2i in p.partitions:
		shell.band(panel,0,17,FRAME[t])
		shell.box(panel,16,17,BRASS)
	for segment:Rect2i in p.glass:
		shell.box(segment,6,23,Color("55839399") if segment.position.y%10>1 else FRAME[t])
		shell.box(segment,25,34,FACE[t])
	for part:Rect2i in p.outline:
		floorboard.box(part,0,1,[Color("976944"),Color("c3b998"),Color("8c9090"),Color("cccbb9"),Color("a76d4c"),Color("c4d9cf"),Color("bc9581"),Color("a3aa9c")][t])
		cover.band(part,0,3,INK)
		cover.box(part,3,5,[Color("97553d"),Color("709692"),Color("73777b")][roof])
	var spacing := [5,10,20,8,13,9,6,14]
	for part:Rect2i in p.outline:
		var step:int = spacing[t]
		var joint:Color = [Color("775339"),Color("aca687"),Color("767c7c"),Color("a8ae9f"),Color("804b39"),Color("91bcae"),Color("a47a67"),Color("798a7b")][t]
		for y in range(part.position.y+(step-part.position.y%step)%step,part.end.y,step):
			floorboard.b(part.position.x,y,part.size.x,1,0,1,joint)
		if t!=0:
			for x in range(part.position.x+(step-part.position.x%step)%step,part.end.x,step):
				floorboard.b(x,part.position.y,1,part.size.y,0,1,joint)
		for x in range(part.position.x,part.end.x,[4,23,6][roof]):
			cover.b(x,part.position.y,2 if x+1<part.end.x else 1,part.size.y,5,6,
				[Color("bc754d"),IVORY,Color("555e66")][roof])
	if p.mixed:
		cover.b(0,1,w,h-7,0,22,FRAME[t])
		cover.b(0,h-9,w,4,1,21,FACE[t])
		for x in range(3,w-16,18):
			cover.b(x,h-6,16,1,3,18,INK)
			cover.b(x+1,h-6,14,1,4,17,Color("57777b"))
			for z in range(5,17,3 if t==2 else 9):
				cover.b(x,h-6,16,1,z,z+1,BRASS if t==0 else Color("99aaa5"))
		cover.b(0,h-9,w,6,19,22,IVORY)
	else:
		for edge:Rect2i in p.walls:
			cover.box(edge,4,6,FRAME[t])
		cover.b(p.hinge.x,h-10,18,4,4,6,FRAME[t])
		if roof==1:
			var pane := Rect2i(p.back+9,9,w-p.back-18,mini(21,h/3))
			cover.box(pane,4,6,Color("6d9198"))
			cover.rim(pane,5,6,IVORY)
			for x in range(pane.position.x+7,pane.end.x-1,11):
				cover.b(x,10,1,pane.size.y-2,5,6,INK)
		elif roof==2:
			cover.band(Rect2i(w-34,10,26,19),3,6,Color("b9afa0"))
			for y in range(12,28,2):
				cover.b(w-32,y,22,1,5,6,INK)
	return [ImageTexture.create_from_image(shell.img),ImageTexture.create_from_image(floorboard.img),
		ImageTexture.create_from_image(cover.img)]
