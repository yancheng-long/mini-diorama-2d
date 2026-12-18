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
	print("PASS library coverage, labels, topics and combined search")
	quit()
