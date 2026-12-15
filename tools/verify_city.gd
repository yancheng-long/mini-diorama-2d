extends SceneTree

const City := preload("res://scripts/city_plan.gd")
const Rules := preload("res://scripts/city_rules.gd")


func _initialize() -> void:
	var types := {}
	var shapes := {}
	var lots := 0
	for seed_value in [230,231,999,WorldChunkStore.WORLD_SEED_DEFAULT]:
		var store := WorldChunkStore.new(seed_value)
		var ids := {}
		for x in range(-5,5):
			for y in range(-5,5):
				var coord := Vector2i(x,y)
				var c := City.cell(store,coord)
				var east := City.cell(store,coord+Vector2i.RIGHT)
				var south := City.cell(store,coord+Vector2i.DOWN)
				assert(c.roads[1]==east.roads[3] and c.roads[2]==south.roads[0])
				assert(c==City.cell(store,coord))
				assert(c.blocks.size() in [1,2])
				for block in c.blocks:
					assert(not block.lots.is_empty())
					for r in c.roads:
						assert(not block.bounds.intersects(r.bounds))
					for site in block.lots:
						assert(not ids.has(site.id))
						ids[site.id]=true
						assert(block.land.encloses(site.rect))
						assert(site.rect.end.y+City.Street.DEPTH==block.bounds.end.y)
						for other in block.lots:
							assert(other==site or not site.rect.intersects(other.rect))
						lots+=1
						types[site.use]=types.get(site.use,0)+1
						if types[site.use]<=25:
							var built := City.populate(store,site)
							assert(not built.is_empty())
							for unit in built:
								assert(site.rect.encloses(unit.lot))
								if unit.has("upper"):
									assert(site.rect.encloses(unit.upper.footprint))
								elif unit.has("footprint"):
									assert(site.rect.encloses(unit.footprint))
	assert(types.size()==3)
	for n in range(230,600):
		var store := WorldChunkStore.new(n)
		var b := City.south(store)
		assert(b==City.south(store))
		assert(b.lots.size()==1)
		assert(Rules.SOUTH_SITE.encloses(b.roads[2].bounds))
		assert(b.roads[2].bounds.end.y+City.Street.DEPTH<=Rules.SOUTH_SITE.end.y)
		assert(b.roads[0].bounds.intersects(b.roads[1].bounds))
		assert(b.roads[0].bounds.intersects(b.roads[3].bounds))
		var shops := City.populate(store,b.lots.front())
		assert(not shops.is_empty())
		for p in shops:
			assert(b.land.encloses(p.lot))
			for r in b.roads:
				assert(not p.lot.intersects(r.bounds))
		shapes[b.land]=true
	assert(shapes.size()>250)
	print("PASS city 400 cells, 800 seams, lots ",lots," ",types," southwest sites ",shapes.size())
	quit()
