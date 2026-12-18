extends SceneTree
## Blueprint invariants are independent of camera, render and controls.
const House:=preload("res://scripts/residence/blueprint.gd")

func _initialize() -> void:
	var site:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://levels/qinghe/east.json")).homes[0]
	var plans:=House.make(site)
	assert(plans.size()==2)
	assert(plans[0].floors==6 and plans[1].floors==4)
	assert(not plans[0].body_world.intersects(plans[1].body_world))
	var ids:={}
	var kinds:={}
	for section:Dictionary in plans:
		for uid in section.homes:
			var u:Dictionary=section.homes[uid]
			var key:=str(section.id,"/",uid)
			assert(not ids.has(key))
			ids[key]=true
			kinds[u.beds]=true
			var l:Dictionary=u.layout
			assert(l.interiors.size()==u.beds+3)
			assert(l.doors.size()==u.beds+2)
			assert(section.bounds.encloses(Rect2(Vector2(l.frame.position)+section.center,l.frame.size)))
			if uid>200:
				var under:Dictionary=section.homes[uid-100].layout
				assert(l.windows==under.windows and l.interiors.bath==under.interiors.bath)
	assert(ids.size()==24 and kinds.size()==3)
	print("PASS two wings, 24 door addresses, continuous windows and risers")
	_seeded_parcels()
	quit()

const City:=preload("res://scripts/city_plan.gd")
const Stream:=preload("res://scripts/city_stream.gd")
const Section:=preload("res://scripts/residence/section.gd")

func _seeded_parcels() -> void:
	var flats:=0
	var samples:=0
	var variants:={}
	var cores:={}
	var sizes:=[Vector2i(232,246),Vector2i(336,267),Vector2i(388,298),Vector2i(706,310)]
	var elapsed:=0
	assert(House.from_lot(Rect2i(0,0,231,270),"x",15).is_empty())
	assert(House.from_lot(Rect2i(0,0,300,245),"x",15).is_empty())
	for seed_ in 64:
		var store:=WorldChunkStore.new(15138+seed_)
		var q:=seed_%4
		var dim:Vector2i=sizes[seed_/4%4]
		var lot:=Rect2i(-1200,301,dim.y if q%2 else dim.x,dim.x if q%2 else dim.y)
		var site:={"use":"residential","id":"sector","rect":lot,
			"options":{"form":"arcade","floors":(seed_%7)+1,"turn":q}}
		var start:=Time.get_ticks_usec()
		var plans:=City.populate(store,site)
		elapsed+=Time.get_ticks_usec()-start
		assert(not plans.is_empty())
		if seed_%8==0:
			assert(plans==City.populate(store,site),"Same seed, different plans")
		for drawing:Dictionary in plans:
			assert(lot.encloses(drawing.footprint))
			var h:=Section.new()
			h.build(drawing)
			assert(h.axis.y==House.basis(q).y and not h.collides(h.street_entry+10.*h.axis.y,4.5))
			samples+=1
			cores[drawing.stair.corner]=true
			for uid:int in h.units:
				flats+=1
				var u:Dictionary=h.units[uid]
				var l:Dictionary=u.layout
				var boxes:Array=l.furniture.values()
				var doors:Array=l.doors.values()+[drawing.homes[uid].threshold]
				var label:=str([seed_,uid,drawing.id])
				for i in boxes.size():
					for j in i: assert(not boxes[i].intersects(boxes[j]),label+" fixtures")
					for door:Rect2i in doors: assert(not door.intersects(boxes[i]),label+" door")
				assert(not h.collides_dining_table(u.dining_table.pos,uid),label+" table")
				for c:Dictionary in u.containers:
					var area:Rect2i=l.furniture[c.fixture_id]
					assert(c.pos==h.origin+Rect2(area).get_center() and c.half_ext*2.==Vector2(area.size))
				variants[hash([l.floorplan,l.furniture])]=true
		if seed_ in [3,14,31,61]:
			var block:={"doors":[],"spaces":[]}
			var d:={"jobs":[[block,site]],"part":WorldData.new()}
			assert(not Stream.new()._step(store,d))
			assert(d.part.apartments.size()==plans.size() and block.doors.size()==plans.size())
			for unused:Dictionary in block.spaces:
				for drawing:Dictionary in plans: assert(not drawing.footprint.intersects(unused.rect))
	assert(cores.size()==2 and variants.size()>flats*.92)
	print("PASS seeded parcels 64, sections ",samples,", flats ",flats,", variants ",variants.size(),", mean plan ",elapsed/64000.," ms")
