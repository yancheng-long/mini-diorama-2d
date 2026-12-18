extends LaneResidence

## A section is a LaneResidence with a data-driven floor directory and a
## gallery instead of the two hard-wired wing coordinates. Inventory,
## doors, world deltas, layer spacing and interaction APIs stay shared.
const Stairs:=preload("res://scripts/residence/stair_course.gd")
const Flat:=preload("res://scripts/hand/flat.gd")
const Scheme:=preload("res://scripts/residence/blueprint.gd")
var plan:Dictionary
var course:Dictionary
var axis:Transform2D
var inverse:Transform2D
var gallery:Rect2
var shell_boxes:Array[Rect2]=[]
var facades:={}
var facade_spacing:=-1.
var _core_view:=0.
var _level_z:=0.
var _active_previous:=0
var _deck_obstacles:Array[Rect2]=[]


func world(p:Vector2) -> Vector2:
	return origin+axis*p


func local_at(p:Vector2) -> Vector2:
	return inverse*(p-origin)


func area_at(area:Rect2) -> Rect2:
	var r:=axis*area
	return Rect2(origin+r.position,r.size)


func _world_rect(_east:bool,area:Rect2i) -> Rect2:
	return Rect2(origin+Vector2(area.position),Vector2(area.size))


func _wing_local_to_world(_east:bool,lx:float,ly:float) -> Vector2:
	return origin+Vector2(lx,ly)


func _world_to_wing_local(_east:bool,wp:Vector2) -> Vector2:
	return wp-origin


func units_on_floor(f:int) -> Array:
	return plan.floor_units.get(f,[])


func build(drawing:Dictionary) -> void:
	plan=drawing
	facades.clear()
	origin=plan.center
	axis=plan.frame
	inverse=axis.affine_inverse()
	building_id=plan.id
	building_name=plan.name
	course=plan.stair
	gallery=Rect2(0,plan.depth,plan.width,Scheme.GALLERY)
	pitch=P.PITCH
	floor_count=plan.floors
	street_entry=plan.entry
	modular=true
	north_roof_landing=true
	bounds=plan.bounds
	render_bounds=bounds.grow(12.)
	_reset_state()
	# Off-screen buildings may be drawn before any visitor ever updates them.
	_core_view=1.
	_level_z=0.
	_active_previous=0
	_occ.clear()
	room_cap_alpha.third_bed=1.
	roof_door=world(course.roof)
	terrace=_solid(roof_door,axis.basis_xform(Vector2(8,3)).abs(),"露台门",110)
	terrace.merge({"door_pos":roof_door,"door_open":false,"door_angle":0.,"locked":false,
		"floor":floor_count+1,"is_east":false})
	_deck_obstacles=[Rect2(16,19,32,25),Rect2(plan.width-57,23,36,20),Rect2(plan.width-49,70,25,10)]
	shell_boxes.assign(plan.pieces)
	_exterior_colliders.clear()
	for r in shell_boxes: _exterior_colliders.append(r)
	_populate_units(plan)
	for u:Dictionary in units.values():
		var wide:bool=plan.homes[u.id].wide
		u.dining_table.tex=preload("res://assets/sprites/arc_table.png") if wide else preload("res://assets/sprites/lane_dining_bare.png")
		u.dining_table.half=(axis*Vector2(13. if wide else 6.,8.)).abs()
		u.powered=plan.homes[u.id].powered
		var sofa:Rect2=inverse*Rect2(u.layout.furniture.sofa)
		var lounge:Rect2=Rect2(u.layout.floorplan.living)
		u.lamp_dir=1. if sofa.get_center().x<lounge.get_center().x else -1.
		u.lamp=Vector2(lounge.position.x+2. if u.lamp_dir>0. else lounge.end.x-2.,sofa.get_center().y)
		u.detached_seats=true
		u.bare_desk=true
		for d:Dictionary in u.room_doors: d.unit_id=u.id
		for c:Dictionary in u.containers:
			var row:int=plan.homes[u.id].fits[c.fixture_id].row
			var layer:Array=Flat.Stock.pieces("arc/"+c.fixture_id,row).layers[0]
			var source:=Flat.Stock._home_proxy({"tex":Flat.Stock.ARCADE,"slices":layer[1],"rows":layer[2],
				"row":layer[3],"sub_rect":layer[7]})
			c.merge({"hover_tex":source.tex,"hover_slices":source.slices,"world_slices":source.slices,
				"tex_closed":source.tex,"tex_opened":source.tex},true)


func install(w:WorldData) -> void:
	Flat.install(self,plan,w)
	w._add_apartment(self,roof_deck_z()/.85)


func uses_window_heights() -> bool:
	return true


func static_floor_limit(spacing:float) -> float:
	return (roof_deck_z(spacing) if on_roof else floor_z_height(current_floor,spacing))-8.


func footprint_parts() -> Array:
	return shell_boxes


func is_point_in_building_footprint(p:Vector2) -> bool:
	for box in shell_boxes:
		if box.has_point(p): return true
	return false


func is_point_in_ground_shelter(pos:Vector2) -> bool:
	return course.bottom[0].has_point(local_at(pos))


func get_ground_shelter_waypoints() -> Dictionary:
	return {"approach":world(course.entry+Vector2.DOWN*13.),"door":street_entry,
		"inside":world(course.entry-Vector2.DOWN*11.)}


func get_darkest_stairwell_spot(stage:int,_uid:int) -> Vector2:
	return world((course.upper[0] if stage%2 else course.bottom[0]).get_center())


func restore_visitor(pos:Vector2,view:Dictionary,spacing:float) -> Vector2:
	in_building=true
	stair_stage=clampi(view.stage,0,top_stage)
	on_roof=stair_stage==top_stage and view.roof
	active_unit_id=view.unit if view.unit in units_on_floor((stair_stage+1)/2) else 0
	if collides(pos,4.5) or (active_unit_id>0 and units[active_unit_id].locked):
		active_unit_id=0
		on_roof=false
		pos=get_darkest_stairwell_spot(stair_stage,0)
	update(pos,1.,spacing)
	return pos


func _access(p:Vector2,floor_no:int) -> int:
	for uid:int in units_on_floor(floor_no):
		var v:Dictionary=units[uid]
		if v.door_open or v.broken:
			var box:Rect2i=plan.bays[v.bay].entry
			if p.x>=box.position.x+3.2 and p.x<=box.end.x-3.2: return uid
	return 0


func update(player_pos:Vector2,dt:float,spacing:=.85) -> void:
	var p:=local_at(player_pos)
	if not in_building and course.street.has_point(p) and p.y<=course.entry.y:
		in_building=true
		stair_stage=0
	if in_building and stair_stage==0 and p.y>course.entry.y:
		in_building=false
	if in_building:
		stair_stage=Stairs.next_stage(course,p,stair_stage,top_stage)
		_level_z=Stairs.elevation(course,p,stair_stage,top_stage)
		current_floor=clampi(floori((_level_z+1.)*.5+.0001),1,floor_count)
		# A visited floor may have opened or broken doors. Let it settle
		# into a fresh exterior pose once, keeping untouched floors intact.
		_cached_spacing=-1.
		if stair_stage!=top_stage: facades.erase(current_floor)
		if stair_stage==top_stage:
			on_roof=p.y<plan.front
		if not on_roof and stair_stage%2 and stair_stage<top_stage:
			if active_unit_id and p.y>plan.depth-1: active_unit_id=0
			elif not active_unit_id and p.y<plan.depth-2:
				active_unit_id=_access(p,(stair_stage+1)/2)
	else:
		_level_z=0.
		active_unit_id=0
		current_floor=0
	var z:=(_level_z*HALF_SLICES+2.*smoothstep(top_stage-1.,top_stage,_level_z))*slice_step(spacing)
	player_z=lerpf(player_z,z,1.-exp(-dt*21.))
	_animate_doors(dt)
	var rate:=1.-exp(-dt*13.)
	terrace.door_angle=lerpf(terrace.door_angle,-PI*.5 if terrace.door_open else 0.,rate)
	var outside:=not in_building or on_roof
	roof_alpha=lerpf(roof_alpha,float(outside),rate)
	_core_view=lerpf(_core_view,1. if not in_building else (smoothstep(15.,43.,player_pos.distance_to(roof_door)) if on_roof else 0.),rate)
	for h in top_stage+1:
		var show:=outside or h<=floori(_level_z+.28)
		stair_half_alpha[h]=lerpf(stair_half_alpha[h],float(show),rate)
	for f in floor_count:
		floor_alpha[f]=lerpf(floor_alpha[f],float(outside or f<current_floor),rate)
	if _active_previous!=active_unit_id:
		for k in room_cap_alpha: room_cap_alpha[k]=1.
		_active_previous=active_unit_id
	active_room=_room_at_world(false,player_pos) if active_unit_id else ""
	var rooms:={"living":true} if active_unit_id else {}
	if active_unit_id:
		rooms[active_room]=true
		for door:Dictionary in units[active_unit_id].room_doors:
			if door.broken or door.door_open: rooms[door.room]=true
	for k in room_cap_alpha:
		room_cap_alpha[k]=lerpf(room_cap_alpha[k],0. if rooms.has(k) else 1.,rate)


# Loose goods, details and inspection all follow the occupied room. Opening
# the next door can uncover furniture, without lighting up loot behind a wall.
func room_loot_visible(room:String) -> bool:
	return room.is_empty() or room==active_room and float(room_cap_alpha.get(room,1.))<.65


func _terrace_leaf() -> Vector2:
	var hinge:=Vector2.RIGHT*7.5
	return world(course.roof-hinge+hinge.rotated(terrace.door_angle))


func get_interactable_candidates(player_pos:Vector2,spacing:=.85) -> Array[Dictionary]:
	if stair_stage==top_stage and terrace.broken: return []
	var choices:=super.get_interactable_candidates(player_pos,spacing)
	if stair_stage==top_stage and not choices.is_empty():
		choices[0].rot+=axis.get_rotation()-PI*.5
	if active_unit_id==0 and stair_stage!=top_stage and in_building:
		var p:=local_at(player_pos)
		if p.y>plan.front+2. or absf(_level_z-stair_stage)>.1: return []
	return choices


func _blocked(pos:Vector2,radius:float,stage:int,uid:int,ignore_table:bool) -> bool:
	var p:=local_at(pos)
	var r:=minf(radius,3.2)
	if stage<0:
		if course.street.has_point(p) and absf(p.x-course.entry.x)<9.-r: return false
		for box in shell_boxes:
			if box.grow(r).has_point(pos): return true
		return false
	if stage==top_stage:
		var passable:bool=terrace.door_open or terrace.broken
		if absf(p.x-course.roof.x)<8.-r and absf(p.y-plan.front)<6. and passable: return false
		if p.y<plan.front:
			if not passable and not on_roof: return true
			if not plan.body.grow(-2.-r).has_point(p): return true
			for ob in _deck_obstacles:
				if ob.grow(r).has_point(p): return true
			return false
		if p.y<plan.front+2. and not passable: return true
	if stage%2 and stage<top_stage:
		if absf(p.y-plan.depth+1.5)<5. and _access(p,(stage+1)/2): return false
		if gallery.has_point(p):
			if p.y<plan.depth+r or p.x<2.+r or p.x>plan.width-2.-r: return true
			var pad:Rect2=course.upper[0]
			return p.y>plan.front-r-1. and (p.x<pad.position.x+1. or p.x>pad.end.x-1.)
		if uid>0 and units.has(uid) and units[uid].floor==(stage+1)/2:
			if not Rect2(units[uid].layout.frame).has_point(pos-origin): return true
			for rect:Rect2 in _unit_colliders_cache[uid]:
				if rect.grow(r).has_point(pos): return true
			for rd:Dictionary in units[uid].room_doors:
				if not rd.door_open and not rd.broken and Rect2(rd.pos-rd.half,rd.half*2.).grow(r).has_point(pos): return true
			var t:Dictionary=units[uid].dining_table
			return not ignore_table and not t.broken and Rect2(t.pos-t.half,t.half*2.).grow(r).has_point(pos)
	var destination:=Stairs.next_stage(course,p,stage,top_stage)
	return not Stairs.walkable(course,p,destination,top_stage)


func collides(pos:Vector2,radius:float,ignore_dining_table:=false) -> bool:
	return _blocked(pos,radius,stair_stage if in_building else -1,active_unit_id,ignore_dining_table)


func collides_dining_table(cand_pos:Vector2,uid:int) -> bool:
	if not units.has(uid): return true
	var u:Dictionary=units[uid]
	var half:Vector2=u.dining_table.half
	var rect:=Rect2(cand_pos-half,half*2.)
	var area:=0.
	for part:Rect2i in [u.layout.interiors.living]+u.layout.extensions.values():
		area+=_world_rect(false,part).intersection(rect).get_area()
	if not is_equal_approx(area,rect.get_area()): return true
	for fixed:Rect2 in _unit_colliders_cache[uid]:
		if fixed.intersects(rect): return true
	for door:Dictionary in u.room_doors+[u]:
		if Rect2(door.pos-door.half,door.half*2.).grow(3.2).intersects(rect): return true
	return false


## R classifies blockers and portals. G is cached hemispheric skylight.
## B/A are the physical sill and lintel fractions used by both sun samplers.
func _light_box(img:Image,rect:Rect2,col:Color) -> void:
	img.fill_rect(Rect2i(rect.position-bounds.position,rect.size),col)


func _aperture(img:Image,rect:Rect2,sill:int,head:int,divide:bool) -> void:
	_light_box(img,rect,Color(.53,1.,sill/32.,head/32.))
	if divide:
		var bar:=Vector2(1,rect.size.y) if rect.size.x>rect.size.y else Vector2(rect.size.x,1)
		_light_box(img,Rect2(rect.position.x,rect.get_center().y,bar.x,1) if bar.y==1 else Rect2(rect.get_center().x,rect.position.y,1,bar.y),Color(.53,.8,1.,1.))


func _mask(level:int) -> Dictionary:
	var flags:=0
	for uid:int in units_on_floor(level):
		var u:Dictionary=units[uid]
		flags=flags*2+int(u.door_open or u.broken)
		for rd in u.room_doors: flags=flags*2+int(rd.door_open or rd.broken)
	if _occ.has(level) and _occ[level].flags==flags: return _occ[level]
	var img:=Image.create(int(bounds.size.x),int(bounds.size.y),false,Image.FORMAT_RGBA8)
	var solid:=Color(1.,.4,0.)
	var passage:=Color(.25,.64,0.)
	_light_box(img,area_at(gallery),Color(.25,.91,0.))
	_light_box(img,area_at(course.box),Color(.25,.7,0.))
	for uid:int in units_on_floor(level):
		var u:Dictionary=units[uid]
		var s:Dictionary=plan.bays[u.bay]
		_light_box(img,area_at(Rect2(s.x,0,s.width,s.depth)),Color(.25,.55,0.))
		_light_box(img,area_at(s.balcony),Color(.25,.97,0.))
		var panes:Array=s.lights.duplicate()
		panes.append({"room":"living","box":s.opening,"sill":2,"head":26})
		for pane:Dictionary in panes:
			var room:=Rect2(u.layout.floorplan[pane.room])
			for distance in range(40,0,-2):
				var band:=room.intersection(Rect2(pane.box).grow(distance))
				if band.has_area(): _light_box(img,area_at(band),Color(.25,1.-.011*distance,0.))
		for wall:Rect2 in _unit_wall_colliders_cache[uid]: _light_box(img,wall,solid)
		for pane:Dictionary in panes:
			_aperture(img,area_at(pane.box),pane.sill,pane.head,pane.room!="living")
		for rd:Dictionary in u.room_doors:
			_light_box(img,Rect2(rd.pos-rd.half,rd.half*2.),passage if rd.door_open or rd.broken else solid)
		_light_box(img,area_at(s.entry),passage if u.door_open or u.broken else solid)
	_occ[level]={"flags":flags,"image":img,"tex":ImageTexture.create_from_image(img)}
	return _occ[level]


func get_occ_lighting_params(spacing:=.85) -> Dictionary:
	if not in_building or on_roof: return {"active":0.}
	var plate:=_mask(current_floor)
	var lift:=floor_z_height(current_floor,spacing)
	var room:Rect2
	var annex:=PackedVector4Array()
	var reveal:=1.
	if active_unit_id:
		var u:Dictionary=units[active_unit_id]
		room=_world_rect(false,u.layout.interiors[active_room])
		if active_room=="living": annex=u.zones
		reveal=1.-float(room_cap_alpha[active_room])
	else:
		room=area_at(gallery)
		var c:=area_at(course.box)
		annex.append(Vector4(c.get_center().x,c.get_center().y,c.size.x*.5,c.size.y*.5))
		lift=player_z
	var mid:=room.get_center()
	return {"active":3.,"tex":plate.tex,"image":plate.image,
		"rect":Vector4(bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y),
		"room":Vector4(mid.x,mid.y,room.size.x*.5,room.size.y*.5),
		"reveal":reveal,"annexes":annex,"floor_z":lift,"ceil_z":lift+slice_step(spacing)*31.}


const FacadeKit:=preload("res://scripts/residence/skin.gd")


func prepare_textures(atlas:StackTextureAtlas,_spacing:float) -> void:
	for sheet in FacadeKit.ALL: atlas.prepare(sheet[0],sheet[1],sheet[2])


func _append_structure(items:Array[Dictionary],spacing:float,hovered:Dictionary,search:Dictionary) -> void:
	if facade_spacing!=spacing:
		facade_spacing=spacing
		facades.clear()
	FacadeKit.new(self,items,spacing).structure(spacing,hovered,search)


func _interior(items:Array[Dictionary],u:Dictionary,z:float,step:float,opacity:float) -> void:
	var painter:=FacadeKit.new(self,items,step/pitch,true)
	painter.z=z
	painter.alpha=opacity
	painter._bay(u,true)
	painter.flat(u)
