extends RefCounted
## One record per design. Multiple illustrations may point at the same item.
## 'abilities' describe design intent. Only live objects can enable actions.
## None of these labels are economic tags or instructions to award salvage.
const TITLES := {
	"ambient":"氛围物品", "loot":"独立物资", "device":"功能物品", "container":"容器",
	"furniture":"家具", "structure":"建筑结构", "visual":"仅展示", "missing":"未配置"
}
const VERBS := {
	"auto_collect":"悬停收取", "pickup":"拾取", "place":"摆放", "use":"使用", "toggle":"开关",
	"load":"装填", "search":"搜索", "storage":"存取", "push":"推动", "carry":"搬运",
	"breakable":"破坏", "noise":"发声", "light":"照明", "surface":"承托"
}
const DEVICE := {
	"turntable":["pickup","place","use","toggle","load","noise","breakable"],
	"cassette_player":["pickup","use","toggle","load","breakable"],
	"flashlight":["pickup","toggle","load","light","breakable"],
}
const ROOM := {
	# Only detachable decor becomes gold. Inventory items use item(), even when they look similar.
	"letter":"ambient", "booklet":"ambient", "receipt":"ambient", "tickets":"ambient",
	"paper_pattern":"ambient", "dried_stems":"ambient", "pattern":"visual", "sewing_tool":"ambient",
	"fan":"device", "basket":"furniture", "threads":"furniture",
	"pot":"ambient", "dress":"ambient", "key_dish":"ambient",
	"kilim":"ambient", "throw":"ambient", "novels":"visual", "reading":"ambient",
	"supper":"ambient", "key_tray":"visual", "portraits":"ambient", "pantry":"ambient",
	"basin_set":"ambient", "mirror":"ambient", "towels":"ambient", "bath_mat":"ambient",
	"open_rail":"ambient", "quilt":"ambient", "curtain":"ambient",
	"parcel":"ambient", "suitcase":"ambient", "machine":"ambient",
	"table_set":"ambient", "lounge_rug":"ambient"
}
const SMALL := ["plant","chair","stool","nightstand","basket","threads","tea"]
const TOPS := ["nightstand","media","counter","prep","tea","sideboard","table"]
const HOME := ["bed","nightstand","cot","books","stool","wc","counter","sofa","tea","media",
	"plant","chair","prep","sideboard","bench","table"]
const BUILD := ["housing","retail","shopfront","warehouse","shell","buildings","infrastructure",
	"guard","waterfront","pavilion","power"]
const SCENERY := ["tree","plant","boat","car","bus","stop","stall","square","cycle","street_furniture",
	"trade","utility","junction","sign","play","works","camp","home"]


static func _rule(kind:String, verbs:Array=[], reward:=0) -> Dictionary:
	return {"kind":kind,"abilities":verbs,"salvage":reward}


static func item(id:String) -> Dictionary:
	if not ItemCatalog.SPECS.has(id): return _rule("missing")
	var spec:Dictionary=ItemCatalog.SPECS[id]
	if DEVICE.has(id): return _rule("device",DEVICE[id],5)
	var verbs:=["pickup"]
	if spec.get("usable",false): verbs.append("use")
	if spec.has("accepted_ids"): verbs.append("load")
	return _rule("loot",verbs)


static func furniture(id:String) -> Dictionary:
	if id=="washer": return _rule("device",["toggle","use","noise","breakable"],5)
	if preload("res://scripts/slab_plan.gd").CONTAINERS.has(id):
		var actions:=["search","storage","breakable"]
		if id in ["desk","cabinet","vanity","fridge"]: actions.append("surface")
		return _rule("container",actions,5)
	if id not in HOME and id not in ["basket","threads"]: return _rule("missing")
	var verbs:=["carry","breakable"]
	if id=="table": verbs.append("push")
	if id in TOPS: verbs.append("surface")
	return _rule("furniture",verbs,2 if id in SMALL else 5)


static func detail(id:String) -> Dictionary:
	match ROOM.get(id,"missing"):
		"ambient": return _rule("ambient",["auto_collect"],1)
		"device": return _rule("device",["toggle","noise","breakable"],5)
		"furniture": return furniture(id)
		"loot": return _rule("loot",["pickup"])
		"visual": return _rule("visual")
	return _rule("missing")


static func describe(id:String,role:String,mode:String) -> Dictionary:
	var key:=id.get_slice("/",1)
	match id.get_slice("/",0):
		"raw": return _rule("visual" if mode=="源图" else "missing")
		"world","hd","hd_done": return item(key)
		"room": return detail(key)
		"home","arc": return furniture(key)
		"house","shop","trim","front": return _rule("structure")
	if role in BUILD: return _rule("structure")
	if role=="seat": return furniture("bench")
	if role=="lamp" or id in ["street_lamp","field/festoon"]:
		return _rule("device",["light","breakable"],5)
	if id in ["field/case","field/crate","letterbox","city_bin"]:
		return _rule("container",["search","storage","breakable"],5)
	if id in ["field/power","field/stove","field/pump"]:
		return _rule("device",["use","toggle","noise","breakable"],5)
	if role in SCENERY: return _rule("visual")
	return _rule("missing")


static func words(rule:Dictionary) -> String:
	var parts:PackedStringArray=[TITLES[rule.kind],rule.kind]
	for action in rule.abilities:
		parts.append(action)
		parts.append(VERBS[action])
	return " ".join(parts)


static func summary(rule:Dictionary) -> String:
	var actions:=PackedStringArray()
	for key in rule.abilities: actions.append(VERBS[key])
	if rule.kind=="ambient": return "悬停即收取    ·    1 碎金"
	var text:=" ".join(actions)
	if rule.salvage>0: text+="    ·    破坏预设 %d 碎金"%rule.salvage
	return text
