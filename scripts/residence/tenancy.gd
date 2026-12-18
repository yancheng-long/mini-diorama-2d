extends RefCounted
## An apartment is split from both exposed edges. The middle band stays
## walkable even at the smallest bay. All rectangles are half-open.
const Fit:=preload("res://scripts/home_furnishing.gd")
const BedNames:=["master_bed","second_bed","third_bed"]


static func _span(parts:Array,start:int,end:int,y:int,opening:Rect2i) -> void:
	if opening.position.x>start: parts.append(Rect2i(start,y,opening.position.x-start,3))
	if opening.end.x<end: parts.append(Rect2i(opening.end.x,y,end-opening.end.x,3))


static func stack(x:int,w:int,depth:int,beds:int,key:int) -> Dictionary:
	assert(beds>=1 and beds<=3 and w>=[104,132,172][beds-1] and w<=190)
	var rng:=WorldChunkStore.make_rng(key)
	var main_w:int=rng.randi_range(42,44)+clampi((w-[104,132,172][beds-1])/3,0,6)
	var extra:=rng.randi_range(32,34)
	var lounge_w:=w-6-main_w-3-(beds-1)*(extra+3)
	assert(lounge_w>=42)
	var start:=x+3
	var end:=x+w-3
	var living_x:=start+main_w+3
	var mid:=living_x+lounge_w/2
	var sizes:={"master_bed":Rect2i(start,3,main_w,0)}
	var windows:=[]
	var lights:=[]
	var outer:=[Rect2i(x,0,3,depth),Rect2i(end,0,3,depth)]
	var opening:=Rect2i(mid-10,0,20,3)
	var balcony:=Rect2i(mid-20,-18,40,21)
	_span(outer,start,end,0,opening)
	outer.append_array([Rect2i(mid-20,-18,40,2),Rect2i(mid-20,-16,2,16),Rect2i(mid+18,-16,2,16)])
	for i in range(1,beds):
		sizes[BedNames[i]]=Rect2i(living_x+lounge_w+3+(i-1)*(extra+3),3,extra,0)
	for name:String in sizes:
		var r:Rect2i=sizes[name]
		var sw:=22 if name=="master_bed" else 18
		var span:=Rect2i(r.get_center().x-sw/2,0,sw,3)
		windows.append(span)
		lights.append({"box":span,"room":name,"sill":10,"head":26,"dir":-1})
	var wet:=depth-39
	var bath_width:=rng.randi_range(27,29)
	var kitchen_width:=rng.randi_range(32,34)
	var wetrooms:={"bath":Rect2i(start,wet+3,bath_width-3,33),
		"kitchen":Rect2i(end-kitchen_width+3,wet+3,kitchen_width-3,33)}
	var dining:=Rect2i(start+bath_width,wet,w-6-bath_width-kitchen_width,36)
	var entry:=Rect2i(dining.end.x-19-rng.randi_range(0,mini(4,dining.size.x-35)),depth-3,16,3)
	_span(outer,start,end,depth-3,entry)
	for name:String in wetrooms:
		var r:Rect2i=wetrooms[name]
		var sw:=10 if name=="bath" else 14
		var span:=Rect2i(r.get_center().x-sw/2,depth-3,sw,3)
		windows.append(span)
		lights.append({"box":span,"room":name,"sill":17 if name=="bath" else 14,"head":26,"dir":1})
	# Inset the real windows into the masonry, keeping their collision intact.
	var solid:=[]
	for r:Rect2i in outer:
		var rest:Rect2i=r
		for pane:Rect2i in windows:
			if not rest.encloses(pane): continue
			if pane.position.x>rest.position.x:
				solid.append(Rect2i(rest.position.x,r.position.y,pane.position.x-rest.position.x,3))
			rest=Rect2i(pane.end.x,r.position.y,rest.end.x-pane.end.x,3)
		if rest.has_area(): solid.append(rest)
	return {"x":x,"width":w,"depth":depth,"beds":beds,"rooms":sizes,"lounge_x":living_x,"lounge_w":lounge_w,
		"wet":wet,"wetrooms":wetrooms,"dining":dining,"entry":entry,"opening":opening,"balcony":balcony,
		"outer":outer,"solid":solid,"windows":windows,"lights":lights,"rear":rng.randi_range(49,52)}


static func _box(t:Transform2D,r:Rect2i) -> Rect2i:
	return Rect2i(t*Rect2(r))


# Mirror the entire vertical bay around its own axis. Positions, door
# hinges, moving tables and furniture fronts must travel together.
static func reflection(s:Dictionary) -> Transform2D:
	return Transform2D(Vector2.LEFT,Vector2.DOWN,Vector2(s.x*2+s.width,0))


static func finish_shell(s:Dictionary) -> void:
	if not s.mirrored: return
	var m:=reflection(s)
	for key in ["opening","balcony","dining","entry"]: s[key]=_box(m,s[key])
	for key in ["solid","windows","outer"]:
		for i in s[key].size(): s[key][i]=_box(m,s[key][i])
	for key in ["rooms","wetrooms"]:
		for room in s[key]: s[key][room]=_box(m,s[key][room])
	for pane:Dictionary in s.lights: pane.box=_box(m,pane.box)
	s.lounge_x=2*s.x+s.width-s.lounge_x-s.lounge_w


static func _place(l:Dictionary,key:String,kind:String,room:String,x:int,y:int,angle:int=0) -> void:
	var area:Rect2i=l.floorplan[room]
	var size:Vector2i=Fit.ITEMS[kind]
	if angle%2: size=Vector2i(size.y,size.x)
	var pos:=area.position+Vector2i(x if x>=0 else area.size.x-size.x+x+1,y if y>=0 else area.size.y-size.y+y+1)
	var rect:=Rect2i(pos,size)
	assert(area.encloses(rect),str(key," ",rect," ",area))
	l.furniture[key]=_box(l.frame_basis,rect)
	l.turns[key]=posmod(Fit.sprite_turn(kind,angle,l.mirrored)+l.quarter,4)
	l.fits[key]={"kind":kind,"row":-1,"spin":0.}
	l.owners[key]=room if room in l.interiors else "living"


static func _furnish(l:Dictionary,rng:RandomNumberGenerator,family:int) -> void:
	var bed_y:=rng.randi_range(2,5)
	_place(l,"bed","bed","master_bed",0,bed_y,3)
	_place(l,"nightstand","nightstand","master_bed",0,bed_y+23,3)
	_place(l,"wardrobe","wardrobe","master_bed",0,-1,2)
	for room:String in ["second_bed","third_bed"]:
		if not l.interiors.has(room): continue
		var extra:=room=="third_bed"
		var other:=bool(rng.randi()%2)
		_place(l,"spare" if extra else "cot","cot",room,-1 if other else 0,rng.randi_range(0,3),1 if other else 3)
		_place(l,"books" if extra else "desk","books" if extra else "desk",room,0,21,3)
	var size:Vector2i=l.floorplan.living.size
	var flip:=bool(rng.randi()%2)
	var y:=rng.randi_range(8,size.y-29)
	_place(l,"sofa","sofa","living",0 if flip else -1,y,2 if flip else 0)
	_place(l,"media","media","living",-1 if flip else 0,y+4,2 if flip else 0)
	_place(l,"tea","tea","living",14 if flip else size.x-23,y+5,1)
	_place(l,"vanity","vanity","bath",0,-1,2)
	_place(l,"wc","wc","bath",-2,-1,2)
	_place(l,"fridge","fridge","kitchen",-1,-1,1)
	_place(l,"counter","counter","kitchen",-1,0,1)
	_place(l,"cabinet","cabinet","dining",0,-1,2)
	if l.floorplan.dining.size.x>=69:
		_place(l,"sideboard","sideboard","dining",17,-1,2)
	var dining_size:Vector2i=l.floorplan.dining.size
	if dining_size.x>=98 and family!=5:
		# One full-height back-wall section is reserved for a family-specific
		# use. It ends before the entry swing and never narrows the cross-hall.
		_place(l,"niche",["bench","prep","books","bench","books"][family],"dining",46,-1,2)
	if family!=5:
		_place(l,"plant","plant","balcony",-1,0)
	_place(l,"washer","washer","balcony",0,0,3)


static func make(s:Dictionary,axis:Transform2D,q:int,key:int,family:int,story:Dictionary,style:int,opts:Dictionary) -> Dictionary:
	var rng:=WorldChunkStore.make_rng(key)
	var t:=axis*reflection(s) if s.mirrored else axis
	var rear:int=s.rear+rng.randi_range(-1,1)
	var wet:int=s.wet
	var x:int=s.x+3
	var end:int=s.x+s.width-3
	var rooms:Dictionary=s.wetrooms.duplicate()
	rooms.living=Rect2i(s.lounge_x,3,s.lounge_w,rear)
	var hall:=Rect2i(x,rear+3,end-x,wet-rear-3)
	var inner:=[]
	var doors:={}
	var axes:={}
	var swings:={}
	for k:String in s.rooms:
		var r:Rect2i=s.rooms[k]
		r.size.y=rear-3
		rooms[k]=r
		var wall_x:=r.end.x if k=="master_bed" else r.position.x-3
		inner.append(Rect2i(wall_x,3,3,rear))
		var door:=Rect2i(r.end.x-16-rng.randi_range(0,1),rear,14,3)
		_span(inner,r.position.x,r.end.x,rear,door)
		doors[k]=door
	for k:String in s.wetrooms:
		var r:Rect2i=s.wetrooms[k]
		inner.append(Rect2i(r.end.x if k=="bath" else r.position.x-3,wet,3,36))
		var door:=Rect2i(r.position.x+3,wet,14,3)
		_span(inner,r.position.x,r.end.x,wet,door)
		doors[k]=door
	for k:String in doors:
		axes[k]=t.x
		swings[k]=(PI*.5 if s.wetrooms.has(k) else -PI*.5)*t.determinant()
		doors[k]=_box(t,doors[k])
	var wall_rects:=[]
	for r:Rect2i in s.outer+inner: wall_rects.append(_box(t,r))
	var windows:=[]
	for r:Rect2i in s.windows: windows.append(_box(t,r))
	var l:={"floorplan":rooms.duplicate(),"interiors":{},"extensions":{},"balcony":_box(t,s.balcony),
		"walls":wall_rects,"windows":windows,"inner":[],"axes":axes,"doors":doors,"swings":swings,
		"frame_basis":t,"quarter":q,"mirrored":s.mirrored,"frame":_box(t,Rect2i(s.x,-18,s.width,s.depth+18)),
		"furniture":{},"turns":{},"fits":{},"owners":{}}
	for k:String in rooms: l.interiors[k]=_box(t,rooms[k])
	for r:Rect2i in inner: l.inner.append(_box(t,r))
	l.extensions={"hall":_box(t,hall),"dining":_box(t,s.dining)}
	l.floorplan.dining=s.dining
	l.floorplan.hall=hall
	l.floorplan.balcony=s.balcony.grow(-3)
	_furnish(l,rng,family)
	if s.mirrored:
		for room in l.floorplan: l.floorplan[room]=_box(reflection(s),l.floorplan[room])
		l.frame_basis=axis
	var wide:bool=s.dining.size.x>=56
	var at_x:=rng.randi_range(18,mini(56,s.dining.size.x-34)) if wide else 10+rng.randi_range(0,mini(9,s.dining.size.x-35))
	var table:=Vector2(s.dining.position)+Vector2(at_x,11)
	var details:={"keys":{"asset":"room/key_dish","on":"cabinet","at":[1,1],"z":15},
		"meal":{"asset":"room/supper","on":"table","at":[3,0],"z":9},
		"slip":{"asset":"room/receipt","on":"counter","at":[1,1],"z":12}}
	details.merge(opts.get("details",{}),true)
	for k:String in l.fits:
		var part:Dictionary=l.fits[k]
		part.row=story.trim if part.kind in ["sofa","chair","nightstand","books","sideboard"] else style
	var u:={"furniture_source":"arc/","threshold":_box(t,s.entry),"angle0":Vector2.DOWN.angle_to(t.x),
		"swing":-PI*.5*t.determinant(),"wide":wide,
		"seed":key,"layout":l,"story":story,"style":style,"family":family,"beds":s.beds,"row":0,
		"fits":l.fits,"table":t*table,"table_angle":q*PI*.5,"interior":{"details":details}}
	if opts.has("supply"): u.supply=opts.supply
	return u
