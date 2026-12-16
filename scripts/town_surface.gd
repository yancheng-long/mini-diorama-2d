extends RefCounted

# One opaque ground sheet per live cell. Source swatches are read once,
# from the very same material as the permanent district.
const R := preload("res://scripts/city_rules.gd")
const S := preload("res://scripts/street_plan.gd")
static var tiles := {}
const PAINT := Color("d1cfc1")
const YELLOW := Color("bea056")
const GUTTER := Color("282c32")

static func prepare_tiles() -> void:
	if tiles: return
	var src:Image=WorldData.TEX_GROUND.get_image()
	if src.is_compressed(): src.decompress()
	src.convert(Image.FORMAT_RGB8)
	tiles.concrete=src.get_region(Rect2i(0,0,240,240))
	tiles.walk=src.get_region(Rect2i(0,396,192,24))
	tiles.vertical=tiles.walk.duplicate()
	tiles.vertical.rotate_90(CLOCKWISE)
	var asphalt:=Image.create(240,160,false,Image.FORMAT_RGB8)
	for i in 4:
		asphalt.blit_rect(src,Rect2i(24+i*91,433,240,40),Vector2i(0,i*40))
	tiles.asphalt=asphalt
	var turf:=Image.create(96,96,false,Image.FORMAT_RGB8)
	var rng:=WorldChunkStore.make_rng(8133)
	for y in 96:
		for x in 96:
			var k:=rng.randf_range(-.04,.04)+.016*sin(x*.21+sin(y*.12))+.013*cos(y*.32)
			turf.set_pixel(x,y,Color(.277+k,.332+k,.212+k*.7))
	for i in 105:
		turf.fill_rect(Rect2i(rng.randi_range(0,93),rng.randi_range(0,94),2,1),Color("8a8053"))
	tiles.grass=turf

static func _tile(im:Image,area:Rect2i,tile:Image,origin:Vector2i) -> void:
	var r:=area.intersection(Rect2i(Vector2i.ZERO,im.get_size()))
	if not r.has_area(): return
	var size:=tile.get_size()
	var at:=r.position+origin
	var start:=r.position-Vector2i(posmod(at.x,size.x),posmod(at.y,size.y))
	for y in range(start.y,r.end.y,size.y):
		for x in range(start.x,r.end.x,size.x):
			var part:=r.intersection(Rect2i(Vector2i(x,y),size))
			im.blit_rect(tile,Rect2i(part.position-Vector2i(x,y),part.size),part.position)

# Local u is east or south. Local v is always the driver's right.
static func _mark(im:Image,p:Vector2i,vertical:bool,u:int,v:int,w:int,h:int,c:Color) -> void:
	var rect:=Rect2i(p.x-v-h,p.y+u,h,w) if vertical else Rect2i(p.x+u,p.y+v,w,h)
	im.fill_rect(rect,c)

static func _road(im:Image,origin:Vector2i,r:Dictionary,lo:int,hi:int) -> void:
	var vertical:bool=r.a.x==r.b.x
	var p:Vector2i=r.a-origin
	var h:int=r.half
	var n:int=(r.b.y-r.a.y if vertical else r.b.x-r.a.x)-lo-hi
	var start:=lo
	var end:=lo+n
	if r.lanes==0:
		var area:=Rect2i(p.x-h,p.y+lo,h*2,n) if vertical else Rect2i(p.x+lo,p.y-h,n,h*2)
		_tile(im,area,tiles.grass if r.kind=="greenway" else tiles.concrete,origin)
		var path:=Rect2i(p.x-10,p.y+lo,20,n) if vertical else Rect2i(p.x+lo,p.y-10,n,20)
		_tile(im,path,tiles.vertical if vertical else tiles.walk,origin)
		for u in range(start+50,end-36,96):
			var cross:=Rect2i(p.x-h,p.y+u,h*2,18) if vertical else Rect2i(p.x+u,p.y-h,18,h*2)
			_tile(im,cross,tiles.walk if vertical else tiles.vertical,origin)
		for v in [-11,10]:
			_mark(im,p,vertical,start,v,n,1,Color("ada48a"))
		return
	for side:int in [-1,1]:
		var gutter:=2 if r.kind=="boulevard" else 3
		var edge:int=-h if side<0 else h-gutter
		_mark(im,p,vertical,start,edge,n,gutter,GUTTER)
		if r.kind!="boulevard":
			_mark(im,p,vertical,start+27,side*(h-5),n-54,1,Color("b1aca0"))
		for u in range(start+58,end-38,123):
			_mark(im,p,vertical,u,edge,10,gutter,Color("181d20"))
			for j in range(1,10,2):
				_mark(im,p,vertical,u+j,edge,1,gutter,Color("656564"))
	if r.lanes>1:
		for u in range(start+30,end-39,32):
			_mark(im,p,vertical,u,-1,14,2,YELLOW)
			_mark(im,p,vertical,u+2+posmod(u,9),-1,1,1,Color("525052"))
			if r.lanes==4:
				for v in [-R.LANE,R.LANE]:
					_mark(im,p,vertical,u,v,12,1,PAINT)
	for u in [start+5,end-23]:
		for v in range(-h+5,h-6,10):
			_mark(im,p,vertical,u,v,18,5,PAINT)
			_mark(im,p,vertical,u+posmod(u+v,13),v+1,2,1,Color("656566"))
		for v in [-h-6,h]:
			_mark(im,p,vertical,u,v,18,6,Color("aaa697"))
			for t in range(1,18,3):
				_mark(im,p,vertical,u+t,v+1,2,4,YELLOW)
	var stop_half:int=h/r.lanes-5
	for v:int in r.centers:
		var direction:int = r.direction if r.lanes==1 else signi(v)
		var stop:=end-28 if direction>0 else start+26
		_mark(im,p,vertical,stop,v-stop_half,2,stop_half*2,PAINT)
		var count:=3 if r.lanes==1 else 1
		for i in count:
			var x:=stop-direction*(39+i*(n-134)/2)
			_mark(im,p,vertical,x-10,v-1,21,3,PAINT)
			for j in 8:
				_mark(im,p,vertical,x+direction*(15-j),v-j/2,1,1+2*(j/2),PAINT)
			if r.lanes==1:
				for j in 6:
					_mark(im,p,vertical,x-direction*(14+j),v-j,1,1,PAINT)
					_mark(im,p,vertical,x-direction*(14+j),v+j,1,1,PAINT)
	# Service lids and a dark patch over a utility cut.
	var u:=start+n/2+19
	var v:=h-12
	_mark(im,p,vertical,u-6,v-5,12,10,Color("37393d"))
	_mark(im,p,vertical,u-4,v-3,8,6,GUTTER)
	_mark(im,p,vertical,u-3,v-4,6,8,GUTTER)
	for j in [-2,0,2]:
		_mark(im,p,vertical,u-2,v+j,5,1,Color("625f58"))

static func _walk(im:Image,r:Rect2i,origin:Vector2i,front:int) -> void:
	for side:int in [-1,1]:
		var width:=R.WALK_DEPTH if side<0 else front
		var y:int=r.position.y if side<0 else r.end.y-width
		var x:int=r.position.x if side<0 else r.end.x-R.WALK_DEPTH
		_tile(im,Rect2i(r.position.x,y,r.size.x,width),tiles.walk,origin)
		_tile(im,Rect2i(x,r.position.y,R.WALK_DEPTH,r.size.y),tiles.vertical,origin)
	for side:int in [-1,1]:
		var y:int=r.position.y if side<0 else r.end.y-3
		var x:int=r.position.x if side<0 else r.end.x-3
		for u in range(r.position.x,r.end.x-14,15):
			im.fill_rect(Rect2i(u,y,14,3),Color("b0aca0"))
		for u in range(r.position.y,r.end.y-14,15):
			im.fill_rect(Rect2i(x,u,3,14),Color("b0aca0"))
		var ty:=y-side*18
		var tx:=x-side*18
		for u in range(r.position.x+19,r.end.x-19,4):
			im.fill_rect(Rect2i(u,ty,3,3),YELLOW)
		for u in range(r.position.y+19,r.end.y-19,4):
			im.fill_rect(Rect2i(tx,u,3,3),YELLOW)

static func _space(im:Image,origin:Vector2i,space:Dictionary) -> void:
	var r:Rect2i=space.rect
	r.position-=origin
	match space.use:
		"sport":
			var c:=r.get_center()
			var court:=Rect2i(c-Vector2i(80,36),Vector2i(161,73))
			im.fill_rect(court.grow(14),Color("955e4d"))
			im.fill_rect(court,Color("44766d"))
			for dy in [-36,-30,30,36]:
				im.fill_rect(Rect2i(c.x-80,c.y+dy,161,1),PAINT)
			for dx in [-80,-71,-24,24,71,80]:
				im.fill_rect(Rect2i(c.x+dx,c.y-36,1,73),PAINT)
			for dx in [-80,24]:
				im.fill_rect(Rect2i(c.x+dx,c.y,57,1),PAINT)
		"parking":
			_tile(im,r,tiles.asphalt,origin)
			var count:=(r.size.x-56)/31
			var two:=r.size.y>=208
			var aisle:=r.get_center().y if two else (r.position.y+65+r.end.y)/2
			for row in (2 if two else 1):
				var y:=r.position.y+6 if row==0 else r.end.y-65
				var stop:=y+7 if row==0 else y+49
				var bus:int=space.get("bus_bays",0) if row==0 else 0
				if bus>0:
					var pad:=Rect2i(r.position.x+24,y,bus*31,59)
					im.fill_rect(Rect2i(pad.position,Vector2i(pad.size.x,1)),YELLOW)
					im.fill_rect(Rect2i(pad.position.x,pad.end.y-1,pad.size.x,1),YELLOW)
					im.fill_rect(Rect2i(pad.position,Vector2i(1,pad.size.y)),YELLOW)
				for i in range(bus,count):
					var x:=r.position.x+24+i*31
					im.fill_rect(Rect2i(x,y,1,59),PAINT)
					im.fill_rect(Rect2i(x+5,stop,21,3),GUTTER)
					for dx in [6,17]:
						im.fill_rect(Rect2i(x+dx,stop,6,2),YELLOW)
				im.fill_rect(Rect2i(r.position.x+24+count*31,y,1,59),PAINT)
			# A single RV-width aisle, with no misleading centre divider.
			for x in range(r.position.x+40,r.end.x-20,112):
				_mark(im,Vector2i(x,aisle),false,-11,-1,21,3,PAINT)
				for j in 8:
					_mark(im,Vector2i(x,aisle),false,14-j,-j/2,1,1+2*(j/2),PAINT)
		"garden":
			var garden:=r.grow(-5)
			im.fill_rect(garden,Color("a49f88"))
			_tile(im,garden.grow(-2),tiles.grass,origin)
			if space.has("feature"):
				var pad:Rect2i=space.feature
				pad.position-=origin
				_tile(im,pad,tiles.walk,origin)
				_tile(im,Rect2i(pad.get_center().x-7,pad.end.y,14,maxi(0,r.get_center().y-pad.end.y)),tiles.walk,origin)
			var c:=r.get_center()
			_tile(im,Rect2i(c.x-10,r.position.y,20,r.size.y),tiles.walk,origin)
			if r.size.y>=84:
				_tile(im,Rect2i(r.position.x,c.y-10,r.size.x,20),tiles.walk,origin)
		"mews","passage","service","bikes":
			_tile(im,r,tiles.vertical if space.use in ["passage","bikes"] else tiles.walk,origin)
			if space.use=="bikes":
				im.fill_rect(Rect2i(r.position+Vector2i(2,8),Vector2i(26,64)),Color("595d58"))
		"planting":
			if r.size.x>5: _tile(im,r.grow(-2),tiles.grass,origin)

static func paint(d:Dictionary) -> ImageTexture:
	prepare_tiles()
	var box:=Rect2i(d.area)
	var im:=Image.create(box.size.x,box.size.y,false,Image.FORMAT_RGB8)
	_tile(im,Rect2i(Vector2i.ZERO,box.size),tiles.asphalt,box.position)
	var block:Dictionary=d.blocks.front()
	var r:Rect2i=block.bounds
	r.position-=box.position
	_tile(im,r,tiles.concrete,box.position)
	_walk(im,r,box.position,block.front_walk)
	for space in block.spaces:
		_space(im,box.position,space)
	# Scuffed concrete, swept leaves at the gutter and a few scraps of paper.
	var rng:=WorldChunkStore.make_rng(d.profile.key ^ hash(d.coord))
	for i in 26:
		var x:=rng.randi_range(r.position.x+32,r.end.x-32)
		var y:=r.position.y+4 if i%2 else r.end.y-7
		for j in rng.randi_range(2,6):
			var colour:Color=[Color("956637"),Color("665e3c"),Color("b2934e"),Color("656448")][rng.randi()%4]
			im.fill_rect(Rect2i(x+rng.randi_range(-9,9),y+rng.randi_range(-2,2),2,1),colour)
		if i%9==0:
			im.fill_rect(Rect2i(x+2,y+2,4,3),Color("c6c0aa"))
			im.fill_rect(Rect2i(x+2,y+3,3,1),Color("857e73"))
	for i in 4:
		var a:int=3 if i%2==0 else 0
		_road(im,box.position,d.roads[i],d.roads[a].half,d.roads[(a+2)%4].half)
	# When two pedestrian streets intersect, continue the paving across
	# the junction. Interior links never change use within an estate.
	for i in [0,2]:
		for j in [1,3]:
			var a:Dictionary=d.roads[i]
			var b:Dictionary=d.roads[j]
			if a.lanes==0 and b.lanes==0:
				var corner:=Vector2i(b.a.x,a.a.y)-box.position
				var ext:=Vector2i(b.half,a.half)
				_tile(im,Rect2i(corner-ext,ext*2),tiles.walk,box.position)
	for drive:Rect2i in d.access:
		var apron:=Rect2i(drive.position-box.position,drive.size)
		_tile(im,apron,tiles.asphalt,box.position)
		for y in [apron.position.y+1,apron.end.y-3]:
			im.fill_rect(Rect2i(apron.position.x,y,apron.size.x,2),PAINT)
	for s in d.streets:
		for prop in s.props:
			var pos:=Vector2i(prop.pos)-box.position
			if prop.id==S.TREE:
				im.fill_rect(Rect2i(pos-Vector2i(6,6),Vector2i(12,12)),Color("373e38"))
				for j in range(-5,6,2):
					im.fill_rect(Rect2i(pos.x+j,pos.y-5,1,10),Color("737568"))
			elif prop.id==S.LAMP:
				im.fill_rect(Rect2i(pos-Vector2i(4,4),Vector2i(8,8)),Color("575955"))
	return ImageTexture.create_from_image(im)
