extends RefCounted
## Spatial tags for art live here. ItemCatalog tags continue to describe gameplay.
const Rules := preload("res://scripts/hand/interaction_rules.gd")
const Stock := preload("res://scripts/hand/stock.gd")
const Buildings := preload("res://scripts/building_catalog.gd")
const ROOT := "res://assets/sprites/"
const GROUPS := ["全部","建筑","商铺","街具","交通","滨水","绿植","室内","人物","物品","地表","图纸"]
const TITLES := {"blue":"蓝瓦里弄","lane":"弄堂公寓","red":"红瓦公寓","terrace":"退台住宅","ware":"仓库",
	"post":"邮局","cafe":"面包店","records":"唱片行","studio":"工作室","closed":"歇业店铺",
	"cooler":"空调外机","porch0":"凸窗","porch1":"花窗","ivy":"窗边爬藤",
	"villa":"里弄住宅","shophouse":"沿街商住","lobby_glass":"玻璃大厅"}
const MOUNT := {"ground":"地面","wall":"外墙","frontage":"沿街","district":"场地","fixture":"附着","wire":"架空","river":"水岸"}
const HOME := ["双人床","床头柜","衣柜","写字台","单人床","书柜","矮凳","洗手台","马桶","橱台","冰箱",
	"玄关柜","沙发","茶几","电视柜","洗衣机","盆栽","餐椅","备餐台","餐边柜","长凳"]
const CONTEXT := {
	"tree":"树木 树荫 行道树 住宅 小区 滨水 公园", "plant":"灌木 花园 小区 滨水 装饰",
	"lamp":"照明 夜间 道路 小区 滨水","cycle":"骑行 自行车 住宅 小区 通勤","stop":"公交 公共交通 通勤",
	"seat":"座椅 公园 小区 滨水 休息","utility":"设施 市政 小区","guard":"围挡 道路 边界 防护 滨水",
	"junction":"路口 导向 交通","power":"电缆 架空 附着","trade":"商店 店外 装饰",
	"stall":"商店 摊贩 市集","square":"广场 地标 公园","car":"停车 道路 轿车","bus":"公交 道路",
	"housing":"住宅 居民楼 小区 公寓","retail":"商铺 商店 沿街 商业","shopfront":"商店 商业 商铺 店面",
	"warehouse":"仓库 工业","boat":"船 水面 河湖","waterfront":"河岸 河边 码头","works":"施工 道路",
	"camp":"据点 幸存者 物资 住宿 小区","play":"儿童 小区 娱乐","sign":"导向 小区","home":"家具 家居 住宅 小区","shell":"小区 住宅 楼栋 组件","shop":"商业 商铺 商店",
}
# A topic is a query and a preview treatment. It never owns a duplicate mesh.
const TOPICS := {
	"废旧小区":["小区 -玻璃大厅 +住宅 +里弄 +公寓",.82,.36],
	"河岸":["滨水 +码头 +船",.14,0.],
	"商业街":["商店|沿街|公交 +沿街",.1,0.],
	"新社区":["小区 +住宅",0.,0.]
}
var sheets := {}
var entries := {}
var used := {}
var paths := {}
var unknown := []
var aliases := {}
var _same := {}


func _layer(texture, n: int, rows := 1, row := 0, offset := Vector2.ZERO, z := 0.) -> Array:
	return [texture if texture is String else texture.resource_path,n,rows,row,offset,z]


func _finish(group:String, role:String, label:String) -> String:
	if role in ["tree","plant"] or group=="绿植": return "叶片"
	if role in ["seat","boat","home"] or "木" in label or "栈" in label: return "木作"
	if group=="地表": return "地表"
	if group in ["交通","街具","滨水"]: return "金属"
	if group in ["建筑","商铺"]: return "砖石"
	return "原色"


func _add(id:String, label:String, group:String, role:String, layer_sets:Array,
		body:=Vector2.ZERO, mode:="可摆放", mount:="地面", tags:="", code:=0, preview:=false) -> Dictionary:
	assert(preview or not entries.has(id), "资源标识冲突 "+id)
	var slices := 0
	var bytes := 0
	var memory := 0
	var size := Vector3.ZERO
	var materials := _finish(group,role,label)
	var known := {}
	for layers in layer_sets:
		var count := 0
		for layer in layers:
			var source:Variant = layer[0]
			var path:String
			var info:Array
			if source is Texture2D:
				path = "preview/"+id+"/"+str(source.get_instance_id())
				info = [source.get_width(),source.get_height(),1,1,0,path]
			else:
				path = source
				paths[path] = true
				if not sheets.has(path):
					var tex:Texture2D = load(path)
					sheets[path] = [tex.get_width(),tex.get_height(),1,1,0,path]
					unknown.append(path)
				info = sheets[path]
			assert(int(info[0]) % int(layer[1])==0 and int(info[1]) % int(layer[2])==0, path)
			assert(layer[3]>=0 and layer[3]<layer[2], id)
			if not known.has(path):
				known[path]=true
				bytes += int(info[4])
				memory += int(info[0])*int(info[1])*4
				if _same.has(info[5]) and _same[info[5]]!=path: aliases[path]=_same[info[5]]
				else: _same[info[5]]=path
			count += int(layer[1])
			var off: Vector2 = layer[4]
			var cell:=Vector2(float(info[0])/layer[1],float(info[1])/layer[2])
			var rise:=.85
			if layer.size()>6:
				if layer[7].has_area(): cell=layer[7].size
				cell=Stock.span(cell,layer[6])
				rise=layer[8]
			size.x=maxf(size.x,cell.x+2*absf(off.x))
			size.y=maxf(size.y,cell.y+2*absf(off.y))
			size.z=maxf(size.z,layer[5]+float(layer[1]-1)*rise)
		slices=maxi(slices,count)
	var tokens := " ".join([id,label,group,role,materials,mode,mount,CONTEXT.get(role,""),tags])
	if id=="tree_plane": tokens += " 梧桐 法桐"
	var model:={"id":id,"label":label,"group":group,"role":role,"material":materials,"tags":tokens.to_lower(),
		"sets":layer_sets,"body":body,"contacts":[Rect2(-body*.5,body)] if body.x>0 else [],"mode":mode,"mount":mount,"slices":slices,"size":size,
		"bytes":bytes,"memory":memory,"code":code,"paths":known.keys()}
	if not preview:
		model.interaction=Rules.describe(id,role,mode)
		model.tags+=" "+Rules.words(model.interaction)
		entries[id]=model
	return model


func _props() -> void:
	for id:String in WorldPropCatalog.get_catalog():
		var s:Dictionary = WorldPropCatalog.get_catalog()[id]
		var role:String = s.get("role",s.category)
		var group:String = {"vegetation":"绿植","vehicles":"交通"}.get(s.category,"街具")
		if role in ["stop","cycle","junction","car","bus"]: group="交通"
		if role in ["stall","trade"]: group="商铺"
		var variants := []
		var tiers:int = s.get("tiers",1)
		if id=="tree_real":
			for tex in WorldData.TEX_TREE_REAL: variants.append([_layer(tex,s.slices)])
			role="tree"
		else:
			for row in int(s.get("rows",1)):
				var pieces := []
				for i in tiers:
					pieces.append(_layer(s.tex,s.slices,maxi(s.get("rows",1),tiers),i+row,s.get("offset",Vector2.ZERO),i*s.slices*.85))
				variants.append(pieces)
		var model:=_add(id, str(s.name).get_slice(" (",0),group,role,variants,s.col_size,"可摆放","地面",s.zone,int(s.has("role")))
		model.contacts=[Stock.prop_contact(s)]
	for k:String in Stock.archive():
		var key := "field/"+k
		var s:Dictionary = Stock.archive()[k]
		var group:String = {"建筑外观":"建筑","商铺与摊位":"商铺","街道设施":"街具"}.get(s.group,s.group)
		var parts := Stock.pieces(key,0)
		var mode := "可附着" if s.mount=="wall" else ("外观摆件" if group in ["建筑","商铺"] else "可摆放")
		var options:=[parts.layers]
		for row in range(1,int(s.get("rows",1))): options.append(Stock.pieces(key,row).layers)
		var model:=_add(key,s.name,group,s.role,options,parts.body,mode,MOUNT.get(s.mount,s.mount),s.get("finish","")+" "+s.get("tags",""),1)
		model.contacts=Stock.contacts(parts)
		if s.has("material"):
			entries[key].tags=entries[key].tags.replace(entries[key].material,s.material)
			entries[key].material=s.material
	for k:String in Stock.Fixtures.FITTINGS:
		var key:="trim/"+k
		_add(key,TITLES[k],"建筑","shell",[Stock.pieces(key,0).layers],Vector2.ZERO,"可附着","外墙","窗边 装饰",2)
	# Measure the packed rows once while opening the library. Transparent
	# headroom above a stool must not push its preview to the bottom edge.
	for source in [["home/",LaneResidence.FURNITURE,""],["arc/",Stock.ARCADE,"连廊 · "]]:
		var atlas:Image=source[1].get_image()
		var i:=0
		for k:String in Stock.Home.ITEMS:
			var key:String=source[0]+k
			var pack:=Stock.pieces(key,0)
			var layers:=[pack.layers,Stock.pieces(key,1).layers,Stock.pieces(key,2).layers]
			var model:=_add(key,source[2]+HOME[i],"室内","home",layers,pack.body,"可摆放","地板")
			model.active_slices=[]
			for variant in layers:
				model.active_slices.append(Stock.home_range(atlas,variant[0][3]))
			i+=1
	for k:String in Stock.rooms():
		var key:="room/"+k
		var part:Dictionary=Stock.rooms()[k]
		var pack:=Stock.pieces(key,0)
		var mode:="可附着" if part.mount in ["fixture","wall"] else "可摆放"
		var mount:String={"fixture":"家具","wall":"内墙","floor":"地板","ground":"地板"}[part.mount]
		var model:=_add(key,part.name,"室内","detail",[pack.layers],pack.body,mode,mount,"住宅 小区 "+part.tags,1)
		model.tags=model.tags.replace(model.material,part.material)
		model.material=part.material
		model.active_slices=[Vector2i(0,int(part.size[2]))]


func _fronts() -> void:
	for k:String in Buildings.FRONTAGES:
		var base:Dictionary = Buildings.FRONTAGES[k]
		for opt in [{"style":k}] + Buildings.Finishes.FRONTS.get(k,[]):
			var s:=base.duplicate()
			s.merge(opt,true)
			var layers := [_layer(s.base,36),_layer(s.mid,32,1,0,Vector2.ZERO,36*.85),
				_layer(s.get("upper",s.mid),32,1,0,Vector2.ZERO,68*.85),_layer(s.roof,s.slices,1,0,Vector2.ZERO,100*.85)]
			var style:String = s.style
			var group:="商铺" if k=="shophouse" else "建筑"
			var model:=_add("front/"+style,TITLES.get(style,style),group,"retail" if group=="商铺" else "housing",
				[layers],s.size,"分层外观","地面","可调楼层 "+k,2 if style!=k else 0)
			model.contacts=[Rect2(s.offset-s.size*.5,s.size)]


func _items() -> void:
	for id:String in ItemCatalog.SPECS:
		var s:Dictionary=ItemCatalog.SPECS[id]
		for kind in ["world","hd","hd_done"]:
			var tex:Texture2D=s.get(kind+"_tex")
			if tex==null: continue
			var n:int=s.get("hd_slices" if kind=="hd_done" else kind+"_slices",4)
			var label:String=s.get("name",id)
			_add(kind+"/"+id,label+{"hd":" · 近看","hd_done":" · 已完成"}.get(kind,""),"物品","item",
				[[_layer(tex,n)]],Vector2.ZERO,"背包" if kind!="world" else "拾取物","物品",s.get("rarity","")+" "+" ".join(s.get("tags",[])))


func _discover(dir:String) -> void:
	for file in DirAccess.get_files_at(dir):
		var key:=dir.path_join(file.trim_suffix(".remap").trim_suffix(".import"))
		if key.get_extension() in ["png","res","tres","svg"] and not sheets.has(key) and ResourceLoader.exists(key):
			var tex:Texture2D=load(key)
			var f := FileAccess.open(key,FileAccess.READ) if FileAccess.file_exists(key) else null
			sheets[key]=[tex.get_width(),tex.get_height(),1,1,f.get_length() if f else 0,key]
			if key.ends_with(".png"): unknown.append(key)
	for child in DirAccess.get_directories_at(dir): _discover(dir.path_join(child))


func _raw() -> void:
	for path:String in sheets:
		if paths.has(path) and path.get_file().get_slice("_",0) not in ["lane","arc"]: continue
		var id:=path.trim_prefix(ROOT).trim_suffix(".png")
		var group:="图纸"
		var role:="sheet"
		var label:=id
		if id.begins_with("outfit_") or id.begins_with("zombie_"):
			group="人物"
			label=("幸存者 " if id.begins_with("outfit") else "感染者 ")+id.right(1)
		elif id.begins_with("traffic_") or id.begins_with("rv_"): group="交通"
		elif id.begins_with("lane_market") or id.get_slice("_",0) in ["shop","barber","clinic","pharmacy","noodle"]:
			group="商铺"
			role="shop"
		elif id.begins_with("arc_") or id.begins_with("apt_") or id.begins_with("lane_") or id.begins_with("bldg_"):
			group="建筑"
			role="shell"
		elif id.begins_with("ground") or id.begins_with("terrain/"):
			group="地表"
			label={"concrete":"水泥地","slab":"旧人行道","asphalt":"沥青","grass":"草地","soil":"泥土","water":"水面",
				"flag":"石板路","pier":"木栈道","gravel":"碎石","sand":"河沙","granite":"花岗岩","brick":"砖路"}.get(id.get_file(),id)
		elif id.get_slice("_",0) in ["cassette","vinyl","turntable","prop"]: group="物品"
		if "occ" in id or "hover" in id: group="图纸"
		if id in ["lane_furniture","arc_home"]: continue
		var info:Array=sheets[path]
		var variants:=[]
		for row in int(info[3]): variants.append([_layer(path,int(info[2]),int(info[3]),row)])
		_add("raw/"+id,label,group,role,variants,Vector2.ZERO,"待标注" if path in unknown else "源图","切片",id.replace("_"," "))


func build(level_path:="res://levels/courtyard.json") -> void:
	var info:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprite_index.json"))
	for key:String in info: sheets[ROOT+key]=info[key]
	_discover(ROOT)
	var plans:=preload("res://scripts/hand/gallery_plans.gd")
	plans.homes(self)
	plans.shops(self)
	_fronts()
	_props()
	_items()
	_raw()
	if FileAccess.file_exists(level_path):
		var level:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(level_path))
		for slot in level.regions:
			var r:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(level_path.get_base_dir().path_join(slot.file))) if slot.has("file") else slot
			for obj in r.get("objects",[]):
				if obj.has("asset"): _reference(obj.asset)
			for building in r.get("homes",[]):
				for section in building.get("sections",[{}]):
					_reference("house/"+section.get("form",building.form))
					for p in section.get("overlays",building.get("overlays",[])): _reference(p.asset)
					for flat in section.get("flats",building.get("flats",{})).values():
						var plan:Dictionary=flat if building.form=="arcade" else flat.get("interior",{})
						for piece:String in plan.get("furniture",{}):
							var item:Dictionary=plan.furniture[piece]
							if piece!="table" and not item.get("remove",false): _reference(item.get("asset","home/"+piece))
						for obj in plan.get("details",{}).values(): _reference(obj.asset)
			for sh in r.get("shops",[]): _reference("shop/"+sh.trade)
			for facade in r.get("fronts",[]): _reference("front/"+facade.style)
		if level.has("terrain"):
			var terrain:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(level_path.get_base_dir().path_join(level.terrain)))
			_reference("raw/terrain/"+terrain.base)
			for task in terrain.layers:
				if task.has("mat"): _reference("raw/terrain/"+task.mat)
				elif task.has("lanes"): _reference("raw/terrain/asphalt")


func _reference(key:String) -> void:
	used[key]=int(used.get(key,0))+1


func search(query:String, group:="全部", status:="", category:="") -> Array:
	var words:=query.to_lower().replace("，"," ").replace(","," ").replace("废弃小区","废旧小区").strip_edges()
	for k:String in TOPICS: words=words.replace(k,TOPICS[k][0])
	var tokens:=words.split(" ",false)
	var found:=[]
	var scores:={}
	for id:String in entries:
		var e:Dictionary=entries[id]
		if group!="全部" and group!=e.group: continue
		if category!="" and category!=e.interaction.kind: continue
		if status=="可放" and e.mode not in ["可摆放","可附着","外观摆件","分层外观","建筑方案","商铺方案","拾取物"]: continue
		if status=="未放" and (used.has(id) or e.mode in ["待标注","源图","背包"]): continue
		if status=="在用" and not used.has(id): continue
		if status=="同图" and not e.paths.any(func(p):return aliases.has(p) or p in aliases.values()): continue
		if status=="缺项" and e.mode!="待标注" and e.interaction.kind!="missing": continue
		var score:=0
		for word:String in tokens:
			var matches:=false
			for term in word.trim_prefix("-").trim_prefix("+").split("|",false):
				if term in e.tags:
					matches=true
					break
			if word.begins_with("+"):
				if matches: score+=1
			elif word.begins_with("-")==matches:
				score=-1
				break
		if score>=0:
			scores[id]=score
			found.append(id)
	if "+" in words: found.sort_custom(func(a,b):return scores[a]>scores[b] if scores[a]!=scores[b] else a<b)
	return found
