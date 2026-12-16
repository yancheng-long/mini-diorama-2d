extends SceneTree

# Exercise the live streaming jobs up to the ground paint stage. No test
# placements, alternate asset tables or layout RNGs.
const City := preload("res://scripts/city_plan.gd")
const Stream := preload("res://scripts/city_stream.gd")
const Catalog := preload("res://scripts/building_catalog.gd")
const Stock := WorldPropCatalog.Stock.MODELS
var seen := {}
var fronts := {}
var details := {}
var zones := {}
var generated := 0


func _cell(store:WorldChunkStore, coord:Vector2i) -> Array:
	var d := City.cell(store,coord,true)
	d.part = WorldData.new()
	d.jobs = []
	d.streets = []
	var stream := Stream.new()
	for block in d.blocks:
		block.doors = []
		for site in block.lots:
			d.jobs.append([block,site])
		d.jobs.append([block,{}])
	while not d.jobs.is_empty():
		stream._step(store,d)
	var part:WorldData = d.part
	var snapshot := []
	zones[d.profile.zone] = true
	for block in d.blocks:
		var r:=Rect2(block.bounds)
		var front:=Rect2(r.position.x+16,r.end.y-block.front_walk,r.size.x-32,block.front_walk-16)
		for obstacle:Rect2 in part.colliders:
			assert(not obstacle.intersects(front))
			for drive:Rect2i in d.access:
				assert(not obstacle.intersects(Rect2(drive)))
	for apt:LaneResidence in part.apartments:
		for uid in apt._sill_details:
			assert(uid>=200 and apt.units.has(uid))
			for detail in apt._sill_details[uid]:
				assert(detail.z + Catalog.Finishes.FITTINGS[detail.part].size.z <= 32)
				details[detail.part] = true
				snapshot.append([uid,detail])
	for street in d.streets:
		for p in street.props:
			var delta:Vector2 = p.pos-street.edge
			var v := delta.dot(street.normal)
			var r:Rect2 = p.bounds
			assert(r.get_center().is_equal_approx(p.pos))
			var size:Vector2 = WorldPropCatalog.get_catalog()[p.art].col_size
			assert(r.size.is_equal_approx(street.axis.abs()*size.x+street.normal.abs()*size.y))
			var depth := r.size.dot(street.normal.abs())*.5
			assert(v>=depth and v+depth<=16)
			var half := r.size.dot(street.axis.abs())*.5
			for span in street.drives:
				assert(p.u-half>=span.y+6.0 or p.u+half<=span.x-6.0)
			for entry in street.entries:
				assert(absf(p.u-entry)>=14+half)
			for other in street.props:
				if p.u != other.u: assert(not r.intersects(other.bounds))
	for item in part.static_props:
		if not item.has("art_id"): continue
		var spec:Dictionary = Stock[item.art_id]
		assert(item.slices==spec.slices and item.tex==spec.tex)
		var center:Vector2 = item.anchor + Vector2(spec.get("offset",Vector2.ZERO)).rotated(item.rot)
		assert(item.pos.is_equal_approx(center))
		if spec.has("tiers"):
			assert(item.rows==spec.tiers and is_equal_approx(float(item.z_offset),item.row*spec.slices*.85))
			assert(part.colliders.count(Rect2(item.anchor-spec.col_size*.5,spec.col_size))==1)
		if spec.role=="lamp":
			assert(part.lamp_heads[item.anchor]==spec.bulb)
		seen[item.art_id] = true
		snapshot.append([item.art_id,item.anchor,item.pos,item.rot,item.row,item.z_offset])
	generated += 1
	return snapshot


func _initialize() -> void:
	for id in Stock:
		var spec:Dictionary = Stock[id]
		assert(spec.tex.get_width()%spec.slices==0 and spec.tex.get_height()>0)
		if spec.role=="lamp": assert(spec.bulb.z>0 and spec.bulb.z<spec.slices)
		if id in ["sign_quay","sign_pier","shelter","eaststop","city_lamp","city_signal"]:
			var sample:=WorldPropCatalog.make_prop_bundle(id,Vector2.ZERO,PI*.5)
			var shade:Dictionary=sample.shadow_caster
			assert(shade.canopy_from>=23 and shade.canopy_from<spec.slices)
			assert(shade.canopy.get_area()>sample.collider.get_area())
	for key in 64:
		var store:=WorldChunkStore.new(key)
		for kind in Catalog.Finishes.FRONTS:
			var spec:=Catalog.frontage(kind,store,0)
			assert(spec.door==Catalog.FRONTAGES[kind].door and spec.size==Catalog.FRONTAGES[kind].size)
			assert(spec.base.get_width()%36==0 and spec.mid.get_width()%32==0)
			assert(spec.roof.get_width()%spec.slices==0)
			assert(Catalog.frontage(kind,store,1).base!=spec.base)
			if spec.has("style"):
				assert(spec.upper.get_width()%32==0)
				assert(not Catalog.frontage(kind,store,0,1).has("upper"))
				fronts[spec.style]=spec
		assert(Catalog.frontage("lobby_glass",store,0)==Catalog.FRONTAGES.lobby_glass)
	for key in [230,231,999,WorldChunkStore.WORLD_SEED_DEFAULT]:
		var store:=WorldChunkStore.new(key)
		var first:=_cell(store,Vector2i(2,0))
		for x in range(-5,5):
			for y in range(-4,4):
				if x in [-1,0] and y in [-1,0]: continue
				_cell(store,Vector2i(x,y))
		assert(first==_cell(store,Vector2i(2,0)))
	var missing:=Stock.keys().filter(func(id):return not seen.has(id))
	assert(missing.is_empty(), "Unreachable street props "+str(missing))
	assert(zones.size()==6)
	for options in Catalog.Finishes.FRONTS.values():
		for option in options: assert(fronts.has(option.style))
	for key in Catalog.Finishes.FITTINGS: assert(details.has(key), key)
	print("PASS street stock ",seen.size(),"/",Stock.size()," from ",generated," live runs in ",zones.size(),
		" zones, ",fronts.size()," exterior finishes and ",details.size()," fittings")
	quit()
