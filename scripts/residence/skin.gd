extends RefCounted
## Native voxel strips. A strip can be cut along the extrusion axis to fit
## the plan; window lites, door leaves, steps and furniture never stretch.
const Lens:=preload("res://scripts/street_lens.gd")
const Fit:=preload("res://scripts/home_furnishing.gd")
const SURFACE:=[preload("res://assets/sprites/arc_surface.png"),1,10,0.]
const CONTACT:=[preload("res://assets/sprites/arc_contact.png"),1,2,0.]
const WALL:=[preload("res://assets/sprites/arc_wall.png"),32,11,Lens.WALL]
const BALUSTER:=[preload("res://assets/sprites/arc_rail.png"),13,3,Lens.WALL]
const FRAME:=[preload("res://assets/sprites/arc_casement.png"),32,7,Lens.WALL]
const PANE:=[preload("res://assets/sprites/arc_glass.png"),32,7,Lens.CASEMENT]
const LINING:=[preload("res://assets/sprites/arc_curtain.png"),32,63,Lens.WALL]
const TRIM:=[preload("res://assets/sprites/arc_trim.png"),32,19,Lens.WALL]
const ROOF:=[preload("res://assets/sprites/arc_roof.png"),29,4,Lens.WALL]
const STEPS:=[preload("res://assets/sprites/arc_steps.png"),27,2,0.]
const ADDRESS:=[preload("res://assets/sprites/arc_address.png"),7,64,0.]
const HOME:=[preload("res://assets/sprites/arc_home.png"),32,63,0.]
const ALL:=[WALL,BALUSTER,FRAME,PANE,LINING,TRIM,ROOF,STEPS,ADDRESS,HOME,SURFACE,CONTACT]
var h
var out:Array[Dictionary]
var z:float
var alpha:float
var step:float
var rot:float
var outer:=false
var preview:=false
var down:=Vector2.ZERO
static var intervals:={}

static func _prepare_extents() -> void:
	var stock:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/arcade_stock.json"))
	for sheet in ALL:
		var key:String=sheet[0].resource_path.get_file().get_basename()
		var meta:Array=stock[key]
		assert(meta[0]==sheet[1] and meta[1]==sheet[2])
		var runs:Array[Vector2i]=[]
		for pair in meta[2]: runs.append(Vector2i(pair[0],pair[1]))
		intervals[sheet[0]]=runs


func _init(owner,items:Array[Dictionary],spacing:float,book:=false) -> void:
	if intervals.is_empty(): _prepare_extents()
	h=owner
	out=items
	step=h.slice_step(spacing)
	rot=h.axis.get_rotation()
	outer=not h.in_building
	preview=book
	down=h.inverse.basis_xform(h.wall_view)


func put(sheet:Array,row:int,pos:Vector2,size:Vector2,height:=0.,angle:=0.,fade:=1.,bias:=0.,crop:=Vector2.ZERO) -> void:
	if alpha*fade<=.008: return
	h._part(out,sheet[0],sheet[1],sheet[2],row,h.axis*pos,z+step*height,alpha*fade,bias)
	var it:Dictionary=out.back()
	it.rot=rot+angle
	it.sub_rect=Rect2(crop,size)
	if sheet[3]: it.holo=sheet[3]
	if intervals.has(sheet[0]): it.slice_extent=intervals[sheet[0]][row]


func span(sheet:Array,row:int,a:Vector2,b:Vector2,wide:=3.,level:=0.,fade:=1.) -> void:
	var d:=b-a
	var length:=d.length()
	if length<1. or alpha*fade<=.008: return
	var v:=d/length
	var left:=length
	while left>0.:
		var chunk:=minf(left,196.)
		put(sheet,row,a+v*chunk*.5,Vector2(chunk,wide),level,v.angle(),fade)
		a+=v*chunk
		left-=chunk


func rect(sheet:Array,row:int,r:Rect2,level:=0.,fade:=1.,bias:=0.) -> void:
	var vertical:=r.size.y>r.size.x
	put(sheet,row,r.get_center(),Vector2(r.size.y,r.size.x) if vertical else r.size,level,PI*.5 if vertical else 0.,fade,bias)


func floor_patch(r:Rect2,row:int,height:float,fade:=1.) -> void:
	if alpha*fade<=.008: return
	var x:=r.position.x
	while x<r.end.x:
		var w:=minf(198. if row==6 else 208.,r.end.x-x)
		var y:=r.position.y
		while y<r.end.y:
			var size:=Vector2(w,minf(160.,r.end.y-y))
			put(SURFACE,row,Vector2(x,y)+size*.5,size,height,0.,fade,-1.)
			y+=size.y
		x+=w


func _glass(panel:int,r:Rect2,front:int,shut:bool,tone:int,lit:=false) -> void:
	var at:=r.get_center()
	var angle:=PI if front<0 else 0.
	var length:=r.size.x
	put(FRAME,panel,at,Vector2(length,6),0.,angle)
	put(PANE,panel,at,Vector2(length,2),0.,angle,1.,2.)
	if shut or panel in [0,1,4]:
		var row:=3*panel+tone+(42 if not shut else (21 if lit else 0))
		put(LINING,row,at-Vector2(0,front*1.8),Vector2(length,2),0.,angle,1.,-1.)
		if shut and lit: out.back().holo=Lens.FACADE


# Low-detail doors use the same pivot and target swing as their active leaf.
# Only settled poses enter the exterior cache, never the animation mid-swing.
func _outer_leaf(owner:Dictionary,center:Vector2,hinge:Vector2,base:float,lift:float) -> void:
	if owner.broken: return
	var swing:float=owner.get("swing",-PI*.5) if owner.door_open else 0.
	put(TRIM,6,center-hinge+hinge.rotated(swing),Vector2(16,3),lift,base+swing)


func _bay(u:Dictionary,active:bool) -> void:
	var s:Dictionary=h.plan.bays[u.bay]
	var front:float=s.depth
	var x:float=s.x
	var width:float=s.width
	var top:float=u.floor
	var center:Vector2=Rect2(s.balcony).get_center()
	var style:int=(u.family+u.floor+u.bay)%3
	var face:int=(1 if int(top)==1 or (u.bay+h.plan.grade)%3==1 else 0)
	for box:Rect2i in s.solid:
		if box.position.y<0: continue
		var r:=Rect2(box)
		# The room-side coating faces inwards even on the rear facade.
		if r.size.x==3 and r.size.y==front:
			var right:bool=r.position.x!=s.x
			var start:=Vector2(r.get_center().x,0)
			var end:=Vector2(r.get_center().x,front)
			span(WALL,face,end if right else start,start if right else end)
			if (not right and x==0) or (right and x+width==h.plan.width):
				var sign_:=1. if right else -1.
				var a:=-PI*.5*sign_
				for field in [15.,front-16.]:
					put(TRIM,15,Vector2(start.x+2.*sign_,field),Vector2(10,2),0.,a)
				put(TRIM,12,Vector2(start.x+2.*sign_,front*.56),Vector2(16,3),13.,a)
				put(TRIM,0,Vector2(start.x+3.*sign_,front*.56-12.),Vector2(4,4))
		else:
			put(WALL,face,r.get_center(),r.size,0.,PI if r.position.y==0 else 0.)
	for light:Dictionary in s.lights:
		var pane:=Rect2(light.box)
		var tone:=posmod(u.family+int(pane.position.x),3)
		var panel:int={22:0,18:1,10:2,14:3}[light.box.size.x]
		_glass(panel,pane,light.dir,not active,tone,u.powered and light.room=="kitchen")
		if not active and panel<2 and ((u.id+panel)%3==0 or panel==0):
			put(TRIM,1,Vector2(pane.end.x+2.,-3.),Vector2(14,7),3.,PI)
	_glass(4,Rect2(s.opening),-1,not active,style,u.powered)
	# Real balcony floor, grilles, flower boxes and independent fitted glazing.
	floor_patch(Rect2(s.balcony),5,1.)
	span(WALL,9,Vector2(center.x-20,-17),Vector2(center.x+20,-17),3.,-1.)
	for dx in [-19.,19.]:
		span(BALUSTER,1,Vector2(center.x+dx,-17),Vector2(center.x+dx,0))
	var enclosed:bool=posmod(u.family*3+u.bay+u.floor,5)<2
	if enclosed:
		_glass(5,Rect2(center.x-20,-18,40,3),-1,false,0)
	else:
		span(BALUSTER,style,Vector2(center.x-20,-17),Vector2(center.x+20,-17))
		if style==0: put(TRIM,7,Vector2(center.x-6,-19),Vector2(14,4),10.,PI)
		if u.floor%2==0: put(TRIM,2+(u.style%2),Vector2(center.x,-8),Vector2(32,10),22.,PI)
	if not active:
		put(TRIM,0,Vector2(x+4,-2),Vector2(4,4))
		put(TRIM,0,Vector2(x+width-4,front+2),Vector2(4,4))
	var entry:=Rect2(s.entry)
	rect(WALL,5,entry)
	put(TRIM,11,entry.get_center(),Vector2(16,5))
	if not h.in_building or h.on_roof or u.floor!=h.current_floor:
		var axis:=Vector2.LEFT if s.mirrored else Vector2.RIGHT
		_outer_leaf(u,entry.get_center(),axis*7.5,PI if s.mirrored else 0.,1.)
	if not active:
		put(ADDRESS,(u.floor-1)*8+u.bay,entry.get_center()+Vector2(12 if s.mirrored else -12,2),Vector2(14,2),16.)
		if u.floor==1:
			for dx in [1.5,width-1.5]:
				put(TRIM,5,Vector2(x+dx,front+19),Vector2(5,5))
	if not active and h.in_building and not h.on_roof and u.floor==h.current_floor:
		floor_patch(Rect2(x,0,width,front),8,31.)


func _room_cap(u:Dictionary,key:String) -> float:
	if preview: return 0.
	return h.room_cap_alpha.get("living" if key in ["hall","dining"] else key,1.)


func flat(u:Dictionary) -> void:
	var l:Dictionary=u.layout
	var t:Transform2D=h.inverse
	for key:String in l.floorplan:
		if key=="balcony": continue
		var r:=Rect2(l.floorplan[key])
		var tile:int=3 if key=="bath" else (4 if key=="kitchen" else u.story.floor)
		var cap:=_room_cap(u,key)
		if tile<3:
			# One continuous staggered board run across the hall, table and sitting area.
			var start:=Vector2(h.plan.bays[u.bay].x,0)
			put(SURFACE,tile,r.get_center(),r.size,1.1,0.,1.,-1.,r.position-start)
		else:
			floor_patch(r,tile,1.1)
		if cap>.008:
			# A closed room reads as a recessed, unlit cell inside a cut shell.
			floor_patch(r,8,2.,cap)
		if key not in ["living","hall","dining"]:
			var edges:=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]
			for v:Vector2 in edges:
				var wide:=absf(v.dot(r.size))
				var deep:=absf(v.orthogonal().dot(r.size))
				put(CONTACT,1,r.get_center()+v.orthogonal()*(deep*.5-3),Vector2(wide,6),1.3,v.angle(),1.-cap)
	var flip:float=-1. if l.mirrored else 1.
	var bath:=Rect2(l.floorplan.bath)
	var edge:float=bath.get_center().x+flip*(bath.size.x*.5-3.)
	var shower:=Vector2(edge,bath.position.y+10.)
	put(TRIM,17,shower,Vector2(13,6),2.,flip*PI*.5,1.-_room_cap(u,"bath"))
	put(TRIM,18,shower-Vector2(3.*flip,0),Vector2(13,11),1.45,flip*PI*.5,1.-_room_cap(u,"bath"))
	var kitchen:=Rect2(l.floorplan.kitchen)
	var hood:=Vector2(kitchen.get_center().x+flip*(kitchen.size.x*.5-3.),kitchen.position.y+10.)
	put(TRIM,16,hood,Vector2(16,6),19.,flip*PI*.5,1.-_room_cap(u,"kitchen"))
	for box:Rect2i in l.inner:
		var r:Rect2=t*Rect2(box)
		rect(WALL,4 if r.position.y>=l.floorplan.hall.end.y else 2+u.style%2,r)
	for box:Rect2i in l.doors.values():
		var hole:=t*Rect2(box)
		rect(WALL,5,hole)
		put(TRIM,11,hole.get_center(),Vector2(16,5))
	if u.powered:
		put(TRIM,10,u.lamp,Vector2(8,3),19.,-PI*.5*u.lamp_dir)
		out.back().holo=Lens.LAMP
	for part:Dictionary in u.parts:
		var key:String=l.owners[part.id]
		var amount:=1.-_room_cap(u,key)
		if amount<=.008: continue
		var size:Vector2=Fit.ITEMS[part.kind]
		var r:Rect2=t*Rect2(part.box)
		var angle:float=part.turn*PI*.5-rot
		var row:int=part.row
		put(CONTACT,0,r.get_center(),size+Vector2(2,2),1.65,angle,amount,1.)
		put(HOME,row,r.get_center(),size,0.,angle,amount,2.,Vector2(3,3))
	for d:Dictionary in u.get("details",[]):
		if not preview and not h.room_loot_visible(d.room): continue
		var item:Dictionary=h.detail_stack(u,d,z,step,alpha)
		if not item.is_empty(): out.append(item)

func gallery(f:int,occupied:bool) -> void:
	var r:Rect2=h.gallery
	var a:=r.position
	var length:=r.size.x
	var y:=r.end.y-1.5
	var pad:Rect2=h.course.upper[0]
	floor_patch(r,5,1.)
	span(WALL,10,a+Vector2(0,22),a+Vector2(length,22),3.,-1.)
	span(BALUSTER,0,Vector2(1,y),Vector2(pad.position.x,y))
	span(BALUSTER,0,Vector2(pad.end.x,y),Vector2(length-1,y))
	for dx in [1.5,length-1.5]:
		span(BALUSTER,1,Vector2(dx,y),Vector2(dx,a.y))
	var x:=5.
	while x<length:
		if absf(x-h.course.base.x)>h.course.box.size.x*.5+3.:
			put(TRIM,5,Vector2(x,y-1),Vector2(5,5),1.)
		x+=42.
	if occupied or preview:
		put([h.LANDING_NUMBER,1,7,0.],f-1,Vector2(pad.get_center().x,a.y+12),
			Vector2(h.LANDING_NUMBER.get_width(),h.LANDING_NUMBER.get_height()/7.),1.5)
	else:
		span(WALL,9,Vector2(0,y),Vector2(length,y),3.,28.)


func _foundation() -> void:
	z=0.
	alpha=1.
	var y:float=h.plan.front
	var w:float=h.plan.width
	for x in [1.5,w-1.5]: span(WALL,7,Vector2(x,0),Vector2(x,y))
	for fy in [1.5,y-1.5]: span(WALL,7,Vector2(0,fy),Vector2(w,fy))
	for s:Dictionary in h.plan.bays:
		var pos:=Rect2(s.balcony).get_center()
		for dx in [-18.,18.]:
			span(WALL,7,Vector2(pos.x+dx,-18),Vector2(pos.x+dx,0))
		span(WALL,7,Vector2(pos.x-20,-17),Vector2(pos.x+20,-17))
	# Contact is fitted to each actual solid. Keep the elbow of the court free.
	for r:Rect2 in [h.plan.body,h.course.box]:
		for x in [r.position.x,r.end.x]:
			span(CONTACT,0,Vector2(x,r.position.y),Vector2(x,r.end.y),5.,.1)
		for fy in [r.position.y,r.end.y]:
			span(CONTACT,0,Vector2(r.position.x,fy),Vector2(r.end.x,fy),5.,.1)


func stair_pads(stage:int) -> void:
	var c:Dictionary=h.course
	var pads:Array=c.upper if stage%2 else (c.bottom if stage==0 else c.lower)
	for pad:Rect2 in pads: floor_patch(pad,5,1.)
	if stage==0:
		floor_patch(Rect2(c.entry.x-14,c.entry.y-3,28,16),9,.1)
	if stage!=0 and c.corner and not stage%2:
		span(BALUSTER,0,c.base+Vector2(-15,52),c.base+Vector2(17,52))
		span(BALUSTER,0,c.base+Vector2(17,22),c.base+Vector2(17,52))
	if stage<h.top_stage:
		var edge:Dictionary=c.edges[stage%2]
		var a:float=Vector2.UP.angle_to(edge.axis)
		put(STEPS,0,edge.area.get_center(),Vector2(18,32),0.,a)


func _tower() -> void:
	var c:Dictionary=h.course
	var r:Rect2=c.box
	var front:=r.end.y-1.5
	var door:Vector2=c.entry
	var outside:bool=not h.in_building
	for stage in h.top_stage+1:
		z=step*stage*16
		alpha=h.stair_half_alpha[stage]
		if alpha<=.008 or (outside and stage!=0): continue
		if h.on_roof and stage>0 and (stage<h.top_stage-1 or h._core_view>=.9999): continue
		stair_pads(stage)
		if stage<h.top_stage and not outside:
			alpha=maxf(0.,alpha-h.stair_half_alpha[stage+1])
			var pads:Array=c.lower if stage%2 else c.upper
			for pad:Rect2 in pads: floor_patch(pad,5,17.)
	for i in h.floor_count+1:
		z=i*32*step
		alpha=1. if outside else (h.stair_half_alpha[i*2] if i*2<=h.top_stage else 0.)
		if alpha<=.008: continue
		var expose:bool=h.in_building and not h.on_roof and (h.active_unit_id==0 or i==h.current_floor-1) and i*2+2>=h.stair_stage
		for sign_ in [-1.,1.]:
			var x:float=r.get_center().x+(r.size.x*.5-1.5)*sign_
			var side_cut:bool=expose and down.x*sign_>.05
			span(WALL,9 if side_cut else 6,Vector2(x,r.position.y),Vector2(x,front))
			if not side_cut:
				put(TRIM,0,Vector2(x+sign_*2.,front-6),Vector2(4,4))
		if not expose or down.y<=0.:
			if not i:
				span(WALL,6,Vector2(r.position.x,front),Vector2(door.x-9,front))
				span(WALL,6,Vector2(door.x+9,front),Vector2(r.end.x,front))
				span(WALL,5,Vector2(door.x-9,front),Vector2(door.x+9,front))
				put(TRIM,4,Vector2(door.x,front+7),Vector2(38,18),23.)
				put(TRIM,8,Vector2(door.x+14,front+2),Vector2(8,2),12.)
				put(ADDRESS,56+posmod(int(h.plan.unit)-1,8),Vector2(door.x,front+16),Vector2(14,2),23.)
				put(TRIM,10,Vector2(door.x,front+3),Vector2(8,3),17.)
				out.back().holo=Lens.LAMP
				put(TRIM,9,Vector2(r.end.x-13,front-4),Vector2(21,2),3.,PI)
			else:
				var middle:float=c.base.x
				span(WALL,6,Vector2(r.position.x,front),Vector2(middle-16,front))
				span(WALL,6,Vector2(middle+16,front),Vector2(r.end.x,front))
				_glass(6,Rect2(middle-16,front-1.5,32,3),1,outside,0)
		elif i:
			span(BALUSTER,2,Vector2(r.position.x,front),Vector2(r.end.x,front))
	z=h.top_stage*16*step
	alpha=h._core_view
	if alpha<=.008: return
	# Continue the enclosure above the roof exit. The highest landing is
	# half a storey above the last intermediate platform.
	var door_x:float=c.roof.x
	var back:=r.position.y+1.5
	for x in [r.position.x+1.5,r.end.x-1.5]:
		span(WALL,6,Vector2(x,back),Vector2(x,front))
	span(WALL,6,Vector2(r.position.x,front),Vector2(r.end.x,front))
	span(WALL,6,Vector2(r.position.x,back),Vector2(door_x-8,back))
	span(WALL,6,Vector2(door_x+8,back),Vector2(r.end.x,back))
	span(WALL,5,Vector2(door_x-8,back),Vector2(door_x+8,back))
	if outside: _outer_leaf(h.terrace,c.roof,Vector2.RIGHT*7.5,PI,2.)
	floor_patch(r.grow(2.),7,32.)
	for y in [back-2.,front+2.]:
		span(WALL,9,Vector2(r.position.x-2.,y),Vector2(r.end.x+2.,y),3.,31.)
	for x in [r.position.x-.5,r.end.x+.5]:
		span(WALL,9,Vector2(x,back),Vector2(x,front),3.,31.)
	put(TRIM,13,r.get_center()+Vector2(7,-15),Vector2(16,12),33.)
	put(TRIM,14,r.get_center()+Vector2(-7,13),Vector2(24,10),33.)


func _roof() -> void:
	z=(h.top_stage*16+2)*step
	alpha=h.roof_alpha
	if alpha<=.008: return
	var w:float=h.plan.width
	var d:float=h.plan.front
	floor_patch(h.plan.body,6,0.)
	for x in [1.5,w-1.5]:
		span(WALL,8,Vector2(x,0),Vector2(x,d))
	span(WALL,8,Vector2(0,1.5),Vector2(w,1.5))
	var door_x:float=h.course.roof.x
	span(WALL,8,Vector2(0,d-1.5),Vector2(door_x-8,d-1.5))
	span(WALL,8,Vector2(door_x+8,d-1.5),Vector2(w,d-1.5))
	for i in h._deck_obstacles.size():
		var box:Rect2=h._deck_obstacles[i]
		put(ROOF,i,box.get_center(),box.size,1.)
	for bay:Dictionary in h.plan.bays:
		var mid:=Rect2(bay.balcony).get_center()
		floor_patch(Rect2(bay.balcony),6,-1.)
		span(WALL,9,mid+Vector2(-20,-9),mid+Vector2(20,-9),3.,-1.)


func _storey(f:int,here:bool,hovered:Dictionary,search:Dictionary) -> void:
	for uid:int in h.units_on_floor(f):
		var u:Dictionary=h.units[uid]
		var active:bool=here and h.active_unit_id==uid
		_bay(u,active)
		if active:
			flat(u)
			h._append_furnishings(out,hovered,search,u,z,step)
	gallery(f,here)
	if here: h._append_entry_doors(out,hovered,f,z,step)


func structure(spacing:float,hovered:Dictionary,search:Dictionary) -> void:
	_foundation()
	for f in range(1,h.floor_count+1):
		alpha=h.floor_alpha[f-1]
		if alpha<=.008: continue
		z=h.floor_z_height(f,spacing)
		var here:bool=h.in_building and f==h.current_floor and not h.on_roof
		if here or preview or alpha<.9999:
			_storey(f,here,hovered,search)
		elif h.facades.has(f):
			out.append_array(h.facades[f])
		else:
			var first:=out.size()
			_storey(f,false,{}, {})
			var cached:=out.slice(first)
			for piece in cached: piece.static_slab=true
			h.facades[f]=cached
	_tower()
	_roof()
	if h.in_building and h.stair_stage==h.top_stage and not h.terrace.broken and h.stair_half_alpha[h.top_stage]>.008:
		h._append_roof_door(out,hovered,spacing)
		out.back().rot=h.terrace.door_angle+rot-PI*.5
