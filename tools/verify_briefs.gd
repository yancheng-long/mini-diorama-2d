extends SceneTree
const Kit:=preload("res://scripts/hand/buildings.gd")
const P:=preload("res://scripts/slab_plan.gd")
const M:=preload("res://scripts/market_plan.gd")

func _initialize() -> void:
	var n:=0
	for k in Kit.drawings():
		for floors in [3,5,6,7]:
			var plan:=Kit.residence(k,"unit","Demo",Vector2(3,-106),{"floors":floors,"west":floors-1,"sills":[["cooler"],["porch0","ivy"]]})
			var h:=LaneResidence.new()
			h.build(plan)
			assert(h.floor_count==floors)
			assert(not plan.has("seed") and not h.units.is_empty())
			for u in h.units.values():
				assert(not plan.homes[u.id].has("seed") and u.room_doors.size()==4 and u.containers.size()==5)
				for c in u.containers:
					for z in c.zones: assert(z.items.is_empty())
				n+=1
			if floors==6:
				print(k, " bounds ",h.bounds, " lot ",plan.footprint," entry ",plan.entry," roof ",h.roof_deck_z())
				var parts:Array[Dictionary]=[]
				h.append_draw_items(parts,.85,{},{})
				print("parts ",parts.size()," ",parts.front().keys())
	var d:={"part":WorldData.new(),"spec":{"homes":[{"pos":[0,0],"id":"row","name":"Row","form":"walk","floors":4,
		"sections":[{"unit":"a"},{"unit":"b","form":"court"}]}]}}
	var parents:={}
	Kit.place(d,parents)
	assert(d.part.apartments.size()==2 and parents.has("row_b.entry"))
	assert(d.drawings.row.footprint.end.x==d.drawings.row_b.footprint.position.x)
	for i in 2:
		var x=d.part.apartments[i]
		var u:Dictionary=x.units[101]
		assert(u.layout.furniture.bed.size in [Vector2i(22,28),Vector2i(28,22)])
	var shops:=0
	for i in Kit.TRADES.size():
		for shape in ["full","bevel","elbow"]:
			if i in [M.Shop.DINER,M.Shop.GROCERY] and shape!="full": continue
			var p:=Kit.shop({"id":"a","trade":Kit.TRADES[i],"corner":[0,0],"size":[112,118],"shape":shape,"supply":["water"]})
			var w:=WorldData.new()
			w._add_market(p)
			assert(w.enterable_shops.size()==1 and w.searchable_containers.size()==1)
			assert(w.searchable_containers[0].zones[0].items[0].id=="water")
			assert(p.form==Kit.FORMS.find(shape) and not p.has("seed"))
			shops+=1
	print("PASS authored dwellings ",n,", layouts ",shops,", unscaled sections and fixed contents")
	quit()
