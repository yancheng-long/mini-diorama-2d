extends RefCounted

const V := preload("res://tools/lane_voxels.gd")
const IRON := Color("374246")
const WOOD := Color("995e37")
const PAPER := Color("dfd7b8")
static var props := {}

# Small shared stacks. Build once, keep the instance position and collisions
# in the owning neighbourhood, and let the usual lighting shade every layer.
static func _build() -> void:
	if props: return
	var seat:=V.new(26,9,13)
	for x in [3,21]:
		seat.b(x,1,2,7,0,2,IRON)
		seat.b(x,3,2,3,1,7,IRON)
		seat.b(x,0,2,2,2,13,IRON)
	for y in [1,4,7]:
		seat.b(0,y,26,2,6,7,WOOD)
		seat.b(0,y,26,1,7,8,Color("c18b55"))
	for z in [8,11]:
		seat.b(0,1,26,1,z,z+2,WOOD)
		seat.b(0,1,26,1,z+1,z+2,Color("d49959"))
	_register("seat",seat)
	var board:=V.new(30,8,27)
	for x in [2,26]:
		board.b(x,3,2,2,0,25,IRON)
	board.b(1,2,28,3,8,24,Color("2e534e"))
	board.b(2,5,26,1,9,23,Color("55736b"))
	for x in [3,11,19]:
		var z:=12 if x==11 else 10
		board.b(x,6,7,1,z,z+9,PAPER)
		board.b(x,6,7,1,z+7,z+9,Color("ad4933") if x!=19 else Color("376383"))
		for i in [2,4,5]:
			board.b(x+1,6,4,1,z+i,z+i+1,Color("928773"))
	board.b(0,0,30,8,24,26,Color("284a48"))
	board.b(0,2,30,4,26,27,Color("5d8983"))
	_register("board",board)
	var stall:=V.new(28,14,27)
	stall.b(1,2,26,11,0,8,WOOD)
	for z in [1,5,8]:
		stall.b(0,1,28,13,z,z+1,Color("ca975c"))
	for x in [2,25]:
		stall.b(x,1,1,1,8,25,IRON)
	for i in 3:
		stall.b(1+i*9,3,8,10,9,10,IRON)
		for x in 2:
			for y in 3:
				stall.b(2+i*9+x*3,4+y*3,2,2,10,12,[Color("ca4831"),Color("eaa139"),Color("85a643")][i])
	for x in range(0,28,4):
		var dye:=Color("b3382e") if x%8==0 else PAPER
		for y in range(0,14,2):
			stall.b(x,y,4,2,25-y/4,26-y/4,dye)
		stall.b(x,13,4,1,19,23,dye)
	_register("stall",stall)
	var crate:=V.new(20,12,14)
	for i in 3:
		var x:int=[0,10,4][i]
		var z:=7 if i==2 else 0
		crate.b(x,1,10,10,z,z+7,Color("b08452"))
		crate.b(x+4,1,2,10,z+6,z+7,Color("dfbf83"))
		crate.b(x+2,11,5,1,z+2,z+5,PAPER)
	_register("parcels",crate)
	var net:=V.new(3,80,23)
	for y in [0,77]:
		net.b(0,y,3,3,0,23,IRON)
	for y in range(2,78,3):
		net.b(1,y,1,1,11,21,Color("283836"))
	for z in range(12,21,3):
		net.b(1,1,1,78,z,z+1,Color("324443"))
	net.b(1,1,1,78,21,22,PAPER)
	_register("net",net)
	var sign:=V.new(15,4,34)
	sign.b(6,1,2,2,0,27,Color("757b7d"))
	sign.b(0,0,15,3,24,34,PAPER)
	sign.b(1,0,13,3,25,33,Color("26578a"))
	sign.b(2,2,10,1,28,30,PAPER)
	for j in 4:
		sign.b(12-j,2,1,1,28-j,30+j,PAPER)
	_register("arrow",sign)

static func _register(key:String,v:V) -> void:
	props[key]=[ImageTexture.create_from_image(v.img),v.levels,Vector2(v.w,v.h)]

static func place(world:WorldData,key:String,center:Vector2,doors:Array,turn:=false,reverse:=false) -> void:
	_build()
	var model:Array=props[key]
	var size:Vector2=model[2]
	if turn: size=Vector2(size.y,size.x)
	var rect:=Rect2(center-size*.5,size)
	for door:Vector2 in doors:
		if rect.grow(23).has_point(door): return
	for other in world.colliders:
		if rect.grow(5).intersects(other): return
	world.static_props.append(WorldData._make_item(model[0],model[1],1,0,center,(PI*.5 if turn else 0.)+(PI if reverse else 0.),0))
	world.colliders.append(rect)
	world.shadow_casters.append({"rect":rect,"height":float(model[1])})
