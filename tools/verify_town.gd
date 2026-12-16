extends SceneTree

const City := preload("res://scripts/city_plan.gd")
const Yard := preload("res://scripts/town_yard.gd")

func _initialize() -> void:
	var zones:={}
	var links:={}
	var n:=0
	var buildings:=0
	var hubs:={}
	for seed_value in [230,231,999,WorldChunkStore.WORLD_SEED_DEFAULT]:
		var store:=WorldChunkStore.new(seed_value)
		for x in range(-12,12):
			for y in range(-12,12):
				if x in [-1,0] and y in [-1,0]: continue
				var coord:=Vector2i(x,y)
				var d:=City.cell(store,coord,true)
				assert(d==City.cell(store,coord,true))
				assert(d.roads[1]==City.cell(store,coord+Vector2i.RIGHT,true).roads[3])
				assert(d.roads[2]==City.cell(store,coord+Vector2i.DOWN,true).roads[0])
				n+=1
				zones[d.profile.zone]=true
				hubs[d.profile.hub]=true
				for r in d.roads:
					links[r.kind]=true
					assert((r.lanes==1)==(absi(r.direction)==1))
					assert(r.centers.size()==r.lanes)
					for i in r.lanes:
						assert(r.half-absi(r.centers[i])>=City.R.MIN_CLEAR*.5)
						if i>0: assert(r.centers[i]-r.centers[i-1]>=City.R.MIN_CLEAR)
				var b:Dictionary=d.blocks[0]
				assert(b.land.grow_individual(40,40,40,b.front_walk)==b.bounds)
				assert(b.front_walk==(52 if b.zone in ["central","high_street"] else 40))
				assert(b.lots.is_empty()==(b.zone=="greenbelt"))
				var parts:=[]
				for lot in b.lots:
					if lot.rect.end.y!=b.land.end.y:
						var alley:=false
						for s in b.spaces:
							if s.use=="mews" and s.rect.position.y==lot.rect.end.y and s.rect.size.y>=32:
								alley=true
						assert(alley)
					var results:=City.populate(store,lot)
					assert(not results.is_empty(),lot.id)
					for plan in results:
						buildings+=1
						if lot.use=="retail":
							parts.append(plan.lot)
						else:
							var actual:Rect2i=plan.upper.footprint if lot.use=="mixed" else plan.footprint
							Yard.sides(b,lot.rect,actual)
							parts.append(actual)
				for space in b.spaces:
					assert(space.use in ["service","mews","passage","parking","garden","bikes","planting","sport"])
					if space.use=="parking":
						assert(d.roads[1].lanes>0 and d.roads[3].lanes>0)
					parts.append(space.rect)
				var area:=0
				for i in parts.size():
					var rect:Rect2i=parts[i]
					assert(rect.has_area() and b.land.encloses(rect))
					area+=rect.get_area()
					for j in i:
						assert(not rect.intersects(parts[j]),b.id)
				assert(area==b.land.get_area(),str([b.id,parts,b.land]))
	assert(hubs.size()>=5 and zones.size()==6 and links.size()==6)
	print("PASS town cells ",n," shared links ",2*n," buildings ",buildings," zones ",zones.keys()," roads ",links.keys())
	quit()
