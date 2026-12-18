extends SceneTree

func _initialize() -> void:
	var c:=preload("res://scripts/hand/catalog.gd").new()
	c.build()
	print("UNKNOWN ",c.unknown)
	print("ART ",c.paths.size()," sheets ",c.entries.size()," entries ",c.unknown.size()," missing ",c.aliases.size()," shared ",c.used.size()," in scene")
	assert(c.paths.size()==c.sheets.size() and c.unknown.is_empty())
	for path in c.sheets:
		assert(c.paths.has(path) and ResourceLoader.exists(path),path)
	for key in c.entries:
		var e:Dictionary=c.entries[key]
		assert(e.group in c.GROUPS and not e.sets.is_empty() and e.memory>0)
	for key in c.TOPICS:
		print(key," ",c.search(key).size())
		assert(not c.search(key).is_empty())
	for key in c.used:
		assert(c.entries.has(key),"missing placement "+key)
	assert(c.search("废弃小区")==c.search("废旧小区"))
	assert("tree_plane" in c.search("小区 梧桐 -灌木","绿植"))
	assert("tree_plane" not in c.search("树 -梧桐"))
	assert("cycle_gold" in c.search("单车|公交 +黄色"))
	assert("field/skiff" in c.search("滨水 码头|船","滨水"))
	assert("home/bed" in c.search("卧房|家具"))
	_interactions(c)
	_details(c)
	_placements(c)
	print("PASS library coverage, labels, topics and combined search")
	quit()


const Assembly:=preload("res://scripts/hand/assembly.gd")
const Plate:=preload("res://scripts/hand/plate.gd")
const Stock:=preload("res://scripts/hand/stock.gd")
var probes:=0


func _interactions(c) -> void:
	var rules:=preload("res://scripts/hand/interaction_rules.gd")
	var counts:={}
	for key in c.entries:
		var e:Dictionary=c.entries[key]
		var rule:Dictionary=e.interaction
		assert(rule.kind in rules.TITLES and rule.kind!="missing",key)
		counts[rule.kind]=counts.get(rule.kind,0)+1
		assert((rule.kind=="ambient")==("auto_collect" in rule.abilities),key)
		for action in rule.abilities: assert(action in rules.VERBS,key)
		if rule.kind=="ambient":
			assert(rule.salvage==1 and e.contacts.is_empty() and key.begins_with("room/"),key)
		if rule.kind in ["device","container"]: assert(rule.salvage==5,key)
		if rule.kind in ["visual","structure","loot"]: assert(rule.salvage==0,key)
		if rule.kind=="furniture": assert(rule.salvage in [2,5],key)
		if key.begins_with("hd/") or key.begins_with("hd_done/"):
			assert(rule==c.entries["world/"+key.get_slice("/",1)].interaction,key)
	for k in counts: assert(c.search("","全部","",k).size()==counts[k])
	assert(counts.size()==7 and c.search("","全部","缺项").is_empty())
	assert(rules.describe("room/unreviewed","detail","可摆放").kind=="missing")
	assert(rules.describe("home/unknown","home","可摆放").kind=="missing")
	assert("world/turntable" in c.search("可改装 装填 摆放","物品","","device"))
	assert("room/letter" in c.search("悬停收取","室内","","ambient"))
	assert(counts.ambient==28)
	for id in ["key_dish","pot","dress","sewing_tool","table_set","supper","parcel","machine","suitcase","lounge_rug"]:
		assert("room/"+id in c.search("auto_collect"),id)
	for id in ["fan","basket","threads","novels","key_tray","pattern"]:
		assert("room/"+id not in c.search("auto_collect"),id)
	assert("home/fridge" in c.search("存取","室内","","container"))
	print("PASS interaction coverage ",counts)


func _details(c) -> void:
	var atlas:Image=load(Stock.ROOM_ATLAS).get_image()
	var rows:={}
	for name_:String in Stock.rooms():
		var id:="room/"+name_
		var e:Dictionary=c.entries[id]
		var layer:Array=e.sets[0][0]
		var spec:Dictionary=Stock.rooms()[name_]
		assert(not rows.has(layer[3]) and layer[0]==Stock.ROOM_ATLAS,id)
		rows[layer[3]]=id
		assert(e.contacts.is_empty()==(spec.mount!="ground"),id)
		var step:=Vector2i(atlas.get_width()/layer[1],atlas.get_height()/layer[2])
		var active:Vector2i=e.active_slices[0]
		var area:=Rect2i(layer[7])
		var painted:=Rect2i()
		for i in layer[1]:
			var bounds:=atlas.get_region(Rect2i(Vector2i(i,layer[3])*step,step)).get_used_rect()
			assert(bounds.has_area()==(i<active.y),id)
			if not bounds.has_area(): continue
			assert(area.encloses(bounds),id)
			painted=painted.merge(bounds) if painted.has_area() else bounds
		if spec.mount=="ground": assert(area==painted and e.body==Vector2(area.size),id)
	print("PASS indoor atlas ",rows.size()," labelled pieces, contact crops and heights")


func _check_shape(chunks:WorldChunkManager,frame:Transform2D,rect:Rect2,id:String) -> void:
	# Both sides of a long rotated edge, including the empty corners of its AABB.
	assert(chunks.hits_wall(frame*rect.get_center(),.2),id)
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		var side:Vector2=axis*rect.size*.5
		var tangent:Vector2=axis.orthogonal()*rect.size*.38
		for sign_ in [-1,1]:
			var edge:Vector2=rect.get_center()+side*sign_+tangent
			assert(chunks.hits_wall(frame*(edge-axis*sign_*.25),.1),id)
			assert(not chunks.hits_wall(frame*(edge+axis*sign_*.25),.1),id)
			probes+=2


func _furniture(entry:Dictionary,plate:Control,item:Dictionary,sheet:Image,container:Dictionary) -> void:
	var cell:Array=plate.cells[0]
	var rect:Rect2=entry.contacts[0]
	assert(is_zero_approx(cell[0]) and cell[2]==Vector2.ZERO and cell[4]==rect,entry.id)
	assert(item.sub_rect.size==rect.size and item.row==entry.sets[plate.variant][0][3])
	assert(is_zero_approx(item.z_offset+.85*Stock.Home.FLOOR_SLICES))
	var stride:=sheet.get_size()/Vector2i(item.slices,item.rows)
	var origin:=Vector2i(Stock.Home.FLOOR_SLICES,item.row)*stride
	var foot:=sheet.get_region(Rect2i(origin,stride)).get_used_rect()
	# Measure the authored pixels independently of the crop, so a common
	# error in both the plate and the runtime cannot pass this check.
	var delta:Vector2=Rect2(foot).get_center()-item.sub_rect.get_center()
	assert(delta.abs().x<=.5 and delta.abs().y<=.5 and Rect2i(item.sub_rect).encloses(foot),entry.id)
	assert(container.tex_closed.get_size()==rect.size*Vector2(plate.cells.size(),1))
	assert(container.world_slices==plate.cells.size())
	var proxy:Image=container.tex_closed.get_image()
	for i in plate.cells.size():
		var src:=sheet.get_region(Rect2i(plate.cells[i][5]))
		var dest:=proxy.get_region(Rect2i(Vector2i(i*int(rect.size.x),0),Vector2i(rect.size)))
		assert(src.get_data()==dest.get_data(),entry.id)


func _placements(c) -> void:
	var sheet:=LaneResidence.FURNITURE.get_image()
	var arcade:=Stock.ARCADE.get_image()
	var plate:=Plate.new()
	var stream:=WorldChunkManager.new()
	var variants:=0
	var furniture:=0
	var keys:Array=c.search("","全部","可放")
	for key:String in keys:
		var e:Dictionary=c.entries[key]
		for row in e.sets.size():
			variants+=1
			if e.mode=="建筑方案":
				assert(e.floor_contacts.size()==e.sets.size() and not e.floor_contacts[row].is_empty())
				continue
			if e.mode=="商铺方案":
				assert(e.contacts.size()>1)
				continue
			var home:=key.begins_with("home/") or key.begins_with("arc/")
			for angle in [0.,47.,90.]:
				var p:={"id":"sample","asset":key,"pos":[-63,64],"angle":angle,"row":row}
				var spec:={"objects":[p]}
				if key.begins_with("front/"):
					p.style=key.trim_prefix("front/")
					spec={"fronts":[p]}
				if home and angle==0.: p.supply=["water"]
				var d:={"part":WorldData.new(),"spec":spec}
				d.part.authored=true
				Assembly.objects(d)
				var frame:Transform2D=d.frames.sample
				assert(d.part.colliders.size()==e.contacts.size(),key)
				stream.attach_stream(d.part,0)
				for rect:Rect2 in e.contacts:
					_check_shape(stream,frame,rect,key)
				if e.contacts.is_empty() or key=="field/flysheet":
					assert(not stream.hits_wall(frame.origin,.5),key)
				if home and angle==0.:
					plate.bind(e,row)
					_furniture(e,plate,d.part.static_props[0],arcade if key.begins_with("arc/") else sheet,d.part.searchable_containers[0])
					furniture+=1
				stream.reset_stream()
				for rect:Rect2 in e.contacts:
					assert(not stream.hits_wall(frame*rect.get_center(),.2),key)
	plate.free()
	for key:String in Stock.archive():
		var desc:Dictionary=Stock.archive()[key]
		if desc.mount=="frontage":
			var delta:Vector2=c.entries["field/"+key].sets[0][0][4]-Vector2(desc.parts[0][2],desc.parts[0][3])
			assert(delta==Vector2(0,5),key)
	assert(furniture==2*3*Stock.Home.ITEMS.size())
	print("PASS footprints ",keys.size()," entries ",variants," variants ",furniture," furniture ",probes," edge probes")
