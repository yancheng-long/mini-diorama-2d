extends Control
## A separate tool scene. It never instantiates a running world or writes saves.
const Catalog:=preload("res://scripts/hand/catalog.gd")
const Plate:=preload("res://scripts/hand/plate.gd")
const FONT:=preload("res://assets/fonts/lxgw_wenkai_screen.ttf")
const TINY:=preload("res://assets/fonts/fusion_pixel_12.ttf")
const VELLUM:=Color("e3d8b9")
const PAPER:=Color("f1e9d0")
const INK:=Color("293832")
const SUB:=Color("62705e")
const RUST:=Color("9d4529")
const LAKE:=Color("2b5954")
const GOLD:=Color("ebbc69")
const N:=12
const FILE:="res://levels/courtyard.json"
var survey:=preload("res://scripts/hand/survey.gd").new()
var chart_at:=Vector2.ZERO
const STAGE:=Rect2(661,119,569,306)
const STATUS:=["全部","可放","在用","未放","同图","缺项"]
const WEATHER:=["白昼","夜晚","雨天","积雪"]
var catalog:=Catalog.new()
var query:=LineEdit.new()
var board:=Control.new()
var top:=Control.new()
var view:=Plate.new()
var lines:=Control.new()
var cards:=[]
var keys:=[]
var page:=0
var selected:=""
var group:="全部"
var filter:=""
var category:=""
var show_rules:=false
var hints:=[]
var values:=[0.,0.,.50]
var comparison:=false
var divider:=.50
var drag:=""
var original_at:=Vector2.ZERO
var original_angle:=0.
var current:=Vector2.ZERO
var spin:=false
var angle:=.36
var zoom:=1.
var mode:=0
var row:=0
var apartment:=0
var plan_view:=Plate.new()
var room:=""
const ROOMS:={"living":"客厅","master_bed":"主卧","second_bed":"次卧","third_bed":"小卧室","hall":"过道","kitchen":"厨房","bath":"卫生间",
	"balcony":"阳台","private_hall":"过厅","dining":"餐厅","foyer":"玄关"}
var status_msg:=""
var until:=0
var theme_tag:=""
var scale_ui:=1.


func _ready() -> void:
	get_window().title="街景图录  ·  微缩城市"
	catalog.build(FILE)
	survey.position=Vector2(46,132)
	survey.size=Vector2(560,438)
	board.add_child(survey)
	plan_view.position=survey.position
	plan_view.size=survey.size
	plan_view.rotation_angle=0.
	plan_view.pitch=0.
	plan_view.growth=1.02
	plan_view.hide()
	board.add_child(plan_view)
	board.size=Vector2(1280,720)
	board.mouse_filter=MOUSE_FILTER_IGNORE
	board.draw.connect(_paper)
	add_child(board)
	query.position=Vector2(54,91)
	query.size=Vector2(487,36)
	query.placeholder_text="查找名称、编号或标签    例如  小区  -灌木  +住宅"
	query.add_theme_font_override("font",FONT)
	query.add_theme_font_size_override("font_size",17)
	query.add_theme_color_override("font_color",INK)
	query.add_theme_color_override("font_placeholder_color",SUB)
	query.add_theme_color_override("caret_color",RUST)
	query.add_theme_color_override("selection_color",LAKE)
	for key in ["normal","focus","read_only"]: query.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	query.text_changed.connect(_query_edited)
	query.text_submitted.connect(func(_s):query.release_focus())
	board.add_child(query)
	for i in N:
		var plate:=Plate.new()
		plate.position=_card(i).position+Vector2(6,5)
		plate.size=Vector2(124,86)
		cards.append(plate)
		board.add_child(plate)
	view.detail=true
	view.position=STAGE.position
	view.size=STAGE.size
	board.add_child(view)
	# Keep outlines in the plate's coordinate system and clip to its edges
	# after projection, without clamping or moving any corner on zoom.
	lines.mouse_filter=MOUSE_FILTER_IGNORE
	lines.draw.connect(_contacts)
	view.add_child(lines)
	top.size=board.size
	top.mouse_filter=MOUSE_FILTER_IGNORE
	top.draw.connect(_marks)
	board.add_child(top)
	resized.connect(_fit)
	_fit()
	_reload()


func _fit() -> void:
	scale_ui=minf(size.x/1280.,size.y/720.)
	board.scale=Vector2.ONE*scale_ui
	board.position=((size-board.size*scale_ui)*.5).round()
	_refresh()


func _card(i:int) -> Rect2:
	return Rect2(45+(i%4)*143,251+(i/4)*125,136,117)


func _swatch(rect:Rect2,tone:Color,border:=Color.TRANSPARENT) -> void:
	board.draw_rect(rect,tone)
	if border.a>0.: board.draw_rect(rect,border,false,1.)


func _txt(s:String,x:float,y:float,sz:=16,c:=INK,w:=550.,align:=HORIZONTAL_ALIGNMENT_LEFT,face:=FONT) -> void:
	board.draw_string(face,Vector2(x,y),s,align,w,sz,c)


func _bar(s:String,x:int,y:int,w:int,action:String,on:=false,h:=26) -> void:
	var rect:=Rect2(x,y,w,h)
	var hover:=rect.has_point(current)
	_swatch(rect,LAKE if on else (PAPER if hover else Color("dbcfac")),INK if on else Color("b6a985"))
	board.draw_line(rect.position+Vector2(0,h),rect.end,Color("ac9f82"))
	_txt(s,x,y+h*.5+5.4,15,PAPER if on else INK,w,HORIZONTAL_ALIGNMENT_CENTER)
	hints.append([rect,action])


func _paper() -> void:
	hints.clear()
	_swatch(Rect2(0,0,1280,720),Color("1e302f"))
	for i in 43:
		board.draw_line(Vector2(i*31,0),Vector2(i*31,720),Color("263937"))
	for i in 24:
		board.draw_line(Vector2(0,i*31),Vector2(1280,i*31),Color("263937"))
	_swatch(Rect2(19,22,1247,688),Color("142221"))
	_swatch(Rect2(15,13,1248,690),Color("794933"),Color("af7950"))
	_swatch(Rect2(21,19,1236,678),Color("c4ac83"),Color("513d30"))
	_swatch(Rect2(26,23,602,666),VELLUM)
	_swatch(Rect2(643,23,609,666),PAPER)
	for x in [624,646]:
		for i in 11:
			var k:float=1.-float(i)/11.
			board.draw_line(Vector2(x+i*(-1 if x<636 else 1),24),Vector2(x+i*(-1 if x<636 else 1),688),Color(.26,.19,.12,.14*k))
	_swatch(Rect2(627,23,17,666),Color("655342"))
	for j in 10:
		var y:=60+j*66
		for x in [620,651]:
			board.draw_circle(Vector2(x,y),5.,Color("856b4b"))
			board.draw_circle(Vector2(x,y),3.3,INK)
		_swatch(Rect2(619,y-3,34,6),Color("907447"))
		_swatch(Rect2(620,y-2,32,2),Color("eed299"))
	_txt("街景图录",44,67,30)
	_bar("素材册",195,40,80,"index",not survey.visible,31)
	_bar("场地图",279,40,80,"map",survey.visible,31)
	_txt("%d  项    %d  份原图"%[catalog.entries.size(),catalog.paths.size()],409,64,16,RUST,195,HORIZONTAL_ALIGNMENT_RIGHT)
	if survey.visible:
		_plan_page()
		return
	_swatch(Rect2(45,88,500,42),PAPER,Color("b4a584"))
	_bar("清除",552,89,57,"clear",false,39)
	for i in Catalog.GROUPS.size():
		var name_:String=Catalog.GROUPS[i]
		_bar(name_,45+47*i,141,44,"group/"+name_,group==name_)
	_bar("主题",45,174,53,"topics",not show_rules)
	_bar("交互",101,174,53,"rules",show_rules)
	var x:=159
	if show_rules:
		for k in Catalog.Rules.TITLES:
			var title:String=Catalog.Rules.TITLES[k]
			var wide:=54 if title.length()>2 else 48
			_bar({"loot":"物资","device":"功能","structure":"结构","ambient":"氛围"}.get(k,title),
				x,174,wide,"class/"+k,category==k)
			x+=wide+3
	else:
		for topic in Catalog.TOPICS:
			_bar(topic,x,174,90,"topic/"+topic,theme_tag==topic)
			x+=95
	_txt("筛选",46,228,15,SUB)
	for i in STATUS.size():
		_bar(STATUS[i],93+i*59,209,54,"filter/"+STATUS[i],(filter=="" and not i) or filter==STATUS[i])
	_txt("%d  个匹配"%keys.size(),451,229,15,RUST,152,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in N:
		var r:=_card(i)
		var idx:=page*N+i
		if idx>=keys.size():
			_swatch(r,Color("d8ccac"),Color("c8bb98"))
			continue
		var e:Dictionary=catalog.entries[keys[idx]]
		var on:bool=e.id==selected
		_swatch(r,Color("f5efd9") if on or r.has_point(current) else Color("ece2c5"),RUST if on else Color("bcaf8e"))
		_swatch(Rect2(r.position+Vector2(1,93),Vector2(134,23)),RUST if on else Color("dcd1b1"))
		if on: board.draw_rect(r.grow(1),RUST,false,2.)
		if e.id in catalog.used:
			board.draw_circle(r.position+Vector2(10,10),3.,LAKE)
		if e.sets.size()>1: _txt("×%d"%e.sets.size(),r.position.x+84,r.position.y+15,12,SUB,45,HORIZONTAL_ALIGNMENT_RIGHT,TINY)
		var label:String=e.label
		if FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>126: label=label.left(12)+"…"
		_txt(label,r.position.x+4,r.position.y+110,14,PAPER if on else INK,127,HORIZONTAL_ALIGNMENT_CENTER)
		hints.append([r,"select/"+str(i)])
	if keys.is_empty():
		_swatch(Rect2(84,390,478,79),PAPER)
		_txt("这个条件下没有素材",85,422,22,INK,475,HORIZONTAL_ALIGNMENT_CENTER)
		_txt("清除检索条件，或切换到全部分类",85,450,15,SUB,475,HORIZONTAL_ALIGNMENT_CENTER)
	_bar("上一页",45,639,81,"prev")
	_txt("%02d   /   %02d"%[page+1,maxi(1,ceili(keys.size()/float(N)))],130,659,17,INK,111,HORIZONTAL_ALIGNMENT_CENTER)
	_bar("下一页",243,639,81,"next")
	_txt("滚轮翻页   ·   /  搜索",344,658,15,SUB,260,HORIZONTAL_ALIGNMENT_RIGHT)
	_stage()


func _plan_page() -> void:
	_txt("青禾里   /   留灯的人",45,112,20,INK,207)
	if not survey.featured.is_empty():
		_bar(str(survey.featured.unit)+" 室",254,91,74,"featured",apartment==survey.featured.unit and survey.chosen==survey.featured.house)
	for i in 4:
		_bar(["全图","院落","据点","桥面"][i],335+i*55,91,50,"jump/"+str(i))
	if survey.places.has("house/arcade"):
		_bar("4号楼",555,91,54,"arcade",survey.chosen.get("id")=="house/arcade")
	_swatch(Rect2(survey.position,survey.size).grow(3),PAPER,INK)
	var p:Dictionary=survey.chosen
	if p.is_empty():
		_txt("点击场地中的物件，右页查看素材",45,601,16,RUST)
	else:
		_txt(p.token+("/"+str(apartment) if apartment else ""),45,601,16,RUST,362)
		_txt("坐标   %d, %d"%[p.pos.x,p.pos.y],408,601,16,INK,200,HORIZONTAL_ALIGNMENT_RIGHT)
		_bar("定位",45,621,61,"focus/0")
		_bar("上一个",111,621,80,"focus/-1")
		_bar("下一个",195,621,80,"focus/1")
		_bar("复制位置",283,621,88,"location")
		if p.has("house"):
			_bar("查看 "+str(p.unit)+" 室",381,621,105,"owner")
		_txt("%d  处同款"%survey.places[p.id].size(),490,640,15,SUB,112,HORIZONTAL_ALIGNMENT_RIGHT)
	if apartment:
		_txt("点选房间放大   ·   再次点击查看整户",45,673,15,SUB)
		_txt("Esc   返回上一级",381,673,14,SUB,226,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_txt("单击查看    ·    拖动平移    ·    滚轮缩放",45,673,15,SUB)
		_txt("左页按实际占地制图",381,673,14,SUB,226,HORIZONTAL_ALIGNMENT_RIGHT)
	_stage()


func _unit(uid:int) -> void:
	var home:Dictionary=survey.chosen.entry
	apartment=uid
	room=""
	zoom=1.
	if uid==0: view.bind(home,row)
	else:
		row=uid/100
		var single:Dictionary=home.flats[uid]
		plan_view.bind(single)
		plan_view.layout()
		plan_view.refresh()
		view.bind(single)


func _room_at(cursor:Vector2) -> String:
	var at:=(cursor-plan_view.position-plan_view.pivot)/plan_view.factor
	for key:String in plan_view.model.rooms:
		if plan_view.model.rooms[key].has_point(at): return key
	return ""


func _room(key:String) -> void:
	room=key
	zoom=1.
	view.flat=false
	angle=-.15
	var unit:=plan_view.model
	if room=="":
		view.bind(unit)
		return
	var e:=preload("res://scripts/hand/gallery_plans.gd").section(unit,room)
	e.label="%d 室   ·   %s"%[apartment,ROOMS.get(room,room)]
	angle={"bath":-.39,"master_bed":-1.26,"balcony":-.36}.get(room,-.2)
	view.bind(e)


func _inspect(ref:Dictionary) -> void:
	_locate(ref.house)
	survey.center=ref.house.pos
	survey.magnify=1.52
	zoom=1.
	angle=-.15
	view.flat=false
	_unit(ref.unit)
	if ref.has("room"): _room(ref.room)


func _locate(chosen:Dictionary) -> void:
	apartment=0
	survey.chosen=chosen
	survey.queue_redraw()
	if not chosen.is_empty():
		selected=chosen.id
		row=chosen.row
		status_msg=""
		view.visible=true
		view.bind(chosen.entry,row)
	_refresh()


func _turn_page(to_plan:bool) -> void:
	if survey.visible==to_plan: return
	query.release_focus()
	drag=""
	query.visible=not to_plan
	survey.visible=to_plan
	if to_plan:
		for card in cards: card.hide()
		if not survey.limits.has_area():
			survey.build(catalog,FILE)
		_locate(survey.focus(selected,false))
	else:
		var target:=keys.find(selected)
		if target<0:
			group="全部"
			filter=""
			category=""
			query.text=""
			theme_tag=""
			keys=catalog.search("")
			target=keys.find(selected)
		page=maxi(0,target/N)
		_page(0)
		if target>=0: _select(target)


func _stage() -> void:
	_txt("展台",662,54,15,SUB)
	if selected.is_empty():
		_txt("等待选择",665,93,24)
		return
	var e:Dictionary=view.model
	_txt(e.group+"    /    "+e.mode,717,54,15,RUST)
	_txt("编号   "+e.id,851,55,15,SUB,300,HORIZONTAL_ALIGNMENT_RIGHT)
	_bar("复制",1165,35,65,"copy")
	_txt(e.label,662,96,25,INK,393)
	_bar("还原",1067,71,75,"reset")
	_bar("对照",1151,71,79,"compare",comparison)
	var surface:Color=[Color("344e4c"),Color("172635"),Color("2a4247"),Color("536970")][mode]
	_swatch(STAGE.grow(3.),Color("a89b78"),INK)
	_swatch(STAGE,surface)
	var grid:=Color(1,1,1,.053)
	for i in 19:
		board.draw_line(Vector2(675+30*i,120),Vector2(675+30*i,424),grid)
	for i in 10:
		board.draw_line(Vector2(662,136+30*i),Vector2(1229,136+30*i),grid)
	var center:=STAGE.position+view.pivot
	# A scale shadow and crosshair on the work surface. The model retains
	# calendar, angle and zoom when selecting another plate.
	if not view.flat:
		var ext:Vector3=e.size
		var sh:=Vector2(minf(210.,ext.x*.31*view.factor),minf(70.,ext.y*.28*view.factor))
		if sh.y>1. and sh.x>1. and STAGE.grow(-sh.y*1.1).has_point(center):
			board.draw_set_transform(center,0.,sh)
			board.draw_circle(Vector2.ZERO,1.,Color(0.,0.,0.,.19))
			board.draw_set_transform(Vector2.ZERO)
	for i in 4: _bar(WEATHER[i],661+i*67,442,62,"weather/"+str(i),mode==i)
	_bar("自转",938,442,64,"spin",spin)
	_bar("人物",1008,442,64,"ruler",view.ruler)
	_bar("碰撞",1078,442,64,"collision",view.collision)
	_bar("原图",1148,442,82,"flat",view.flat)
	for i in 3:
		var x:=662+i*193
		_txt(["旧化","破损","冷暖"][i],x,496,16)
		_txt("%d"%roundi((values[i]-.5 if i==2 else values[i])*100),x+122,495,15,RUST,45,HORIZONTAL_ALIGNMENT_RIGHT)
		_swatch(Rect2(x,508,165,4),Color("b3a88b"))
		_swatch(Rect2(x,508,values[i]*165,4),LAKE)
		_swatch(Rect2(x+values[i]*165-4,502,9,16),RUST,Color("723520"))
		hints.append([Rect2(x-5,500,175,20),"slide/"+str(i)])
	var book:Dictionary=survey.chosen.entry if apartment else e
	var paired:bool=book.mode in ["建筑方案","商铺方案"]
	var style:="外观" if row==0 else ("室内" if book.mode=="商铺方案" else "%d 楼"%row)
	_txt(style if paired else "式样",662,551,15,SUB)
	_bar("‹",708,531,35,"row_prev")
	_txt("%d / %d"%[row+1,book.sets.size()],745,550,15,INK,70,HORIZONTAL_ALIGNMENT_CENTER)
	_bar("›",816,531,35,"row_next")
	_bar("分层",868,531,67,"explode",view.pitch>.85)
	if book.has("flats") and row>0:
		_bar("整层",954,531,75,"unit/0",not apartment)
		var n:=3 if book.flats.has(row*100+3) else 2
		var dx:=66 if n==3 else 99
		for i in n:
			var uid:=row*100+i+1
			if book.flats.has(uid):
				_bar("%d 室"%uid,1037+dx*i,531,dx-6,"unit/"+str(uid),apartment==uid)
	else:
		_txt("拖动旋转   ·   滚轮缩放",943,551,15,SUB,284,HORIZONTAL_ALIGNMENT_RIGHT)
	board.draw_line(Vector2(661,570),Vector2(1230,570),Color("b9ad8f"))
	_txt("%s   /   %s     %d 片     %d × %d     贴图估算 %.2f MB"%[e.material,e.mount,view.cells.size(),e.size.x,e.size.y,e.memory/1048576.],663,596,16)
	var size_:String="%.1f × %.1f"%[e.body.x,e.body.y]
	if view.contacts.is_empty(): size_="无独立碰撞"
	elif not e.body.x: size_="%d 处支撑"%view.contacts.size()
	elif view.contacts.size()>1: size_+="   ·   %d 处碰撞"%view.contacts.size()
	_txt("占地   "+size_+"     关卡直接引用   "+str(catalog.used.get(e.id,0)),663,624,15,SUB)
	if show_rules and not survey.visible and status_msg.is_empty():
		var rule:Dictionary=e.interaction
		_swatch(Rect2(662,636,84,30),LAKE if rule.kind!="missing" else RUST)
		_txt(Catalog.Rules.TITLES[rule.kind],662,657,16,PAPER,84,HORIZONTAL_ALIGNMENT_CENTER)
		var label:=Catalog.Rules.summary(rule)
		if label.is_empty(): label="无独立操作" if rule.kind!="missing" else "请补充分类"
		elif rule.kind=="loot" and e.id.begins_with("room/"): label="预留拾取   ·   尚未绑定物资"
		elif rule.kind!="ambient": label="预设   "+label
		_txt(label,757,657,14 if FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x>466 else 15,RUST,472)
	else:
		_txt(status_msg if status_msg else str(e.tags).trim_prefix(str(e.id).to_lower()).strip_edges(),663,657,15,RUST,563)


func _contacts() -> void:
	if selected.is_empty() or not view.collision or view.flat: return
	var width:=1.25 if view.contacts.size()>8 else 2.
	lines.draw_set_transform(view.pivot,view.rotation_angle,Vector2.ONE*view.factor)
	for i in view.contacts.size():
		var rect:Rect2=view.contacts[i]
		if view.contact_angles.has(i):
			var at:Vector2=view.pivot+rect.get_center().rotated(view.rotation_angle)*view.factor
			lines.draw_set_transform(at,view.rotation_angle+view.contact_angles[i],Vector2.ONE*view.factor)
			lines.draw_rect(Rect2(-rect.size*.5,rect.size),GOLD,false,width/view.factor)
			lines.draw_set_transform(view.pivot,view.rotation_angle,Vector2.ONE*view.factor)
		else:
			lines.draw_rect(rect,GOLD,false,width/view.factor)


func _floor_marks() -> void:
	var pointed:=_room_at(current)
	var corner:=plan_view.position+plan_view.pivot
	top.draw_string(FONT,Vector2(61,161),"%d 室"%apartment,HORIZONTAL_ALIGNMENT_LEFT,-1,19,PAPER)
	for key:String in plan_view.model.rooms:
		var r:Rect2=plan_view.model.rooms[key]
		var box:=Rect2(corner+r.position*plan_view.factor,r.size*plan_view.factor)
		var highlight:=key==room or key==pointed
		if highlight:
			top.draw_rect(box,Color(GOLD,.12))
			top.draw_rect(box,GOLD if room==key else PAPER,false,2.)
		var title:String=ROOMS.get(key,key)
		var width:=FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+12
		var pos:=(box.get_center()-Vector2(width*.5,11)).round()
		top.draw_rect(Rect2(pos,Vector2(width,22)),GOLD if highlight else Color("172721d9"))
		top.draw_string(FONT,pos+Vector2(0,16),title,HORIZONTAL_ALIGNMENT_CENTER,width,15,INK if highlight else PAPER)


func _marks() -> void:
	if selected.is_empty(): return
	if plan_view.visible: _floor_marks()
	if comparison and not view.flat:
		var x:=STAGE.position.x+STAGE.size.x*divider
		top.draw_line(Vector2(x,120),Vector2(x,425),Color("ffedb7"),2.)
		top.draw_circle(Vector2(x,272),6.,GOLD)
		top.draw_string(FONT,Vector2(x-50,145),"原色",HORIZONTAL_ALIGNMENT_LEFT,-1,14,PAPER)
		top.draw_string(FONT,Vector2(x+12,145),"效果",HORIZONTAL_ALIGNMENT_LEFT,-1,14,GOLD)
	if not view.flat:
		top.draw_string(TINY,Vector2(672,413),"%03d°   ×%.2f"%[posmod(roundi(rad_to_deg(angle)),360),zoom],HORIZONTAL_ALIGNMENT_LEFT,-1,12,PAPER)


func _reload() -> void:
	page=0
	keys=catalog.search(query.text,group,filter,category)
	_page(0)


func _page(delta:int) -> void:
	page=clampi(page+delta,0,maxi(0,(keys.size()-1)/N))
	for i in N:
		var plate:Control=cards[i]
		var index:=page*N+i
		plate.visible=index<keys.size()
		if plate.visible:
			plate.bind(catalog.entries[keys[index]])
			plate.refresh()
		else:
			plate.textures.clear()
			plate.cells.clear()
	_select(page*N)


func _select(i:int) -> void:
	apartment=0
	view.visible=i<keys.size()
	selected=keys[i] if view.visible else ""
	row=0
	status_msg=""
	if view.visible: view.bind(catalog.entries[selected])
	_refresh()


func _refresh() -> void:
	var show_plan:=apartment!=0 and survey.visible
	plan_view.visible=show_plan
	if not show_plan: room=""
	if survey.indoor!=show_plan:
		survey.indoor=show_plan
		survey.queue_redraw()
	if selected!="":
		view.rotation_angle=angle
		view.growth=zoom
		view.weather=mode
		view.panel=Vector4(values[0],values[1],float(mode==3)*.92,(values[2]-.5)*2.)
		view.mark_split=(board.position.x+(STAGE.position.x+divider*STAGE.size.x)*scale_ui)/maxf(size.x,1.) if comparison else -1.
		view.layout()
		view.refresh()
	lines.queue_redraw()
	board.queue_redraw()
	top.queue_redraw()


func _query_edited(s:String) -> void:
	theme_tag=""
	for key in Catalog.TOPICS:
		if key in s.replace("废弃小区","废旧小区"):
			theme_tag=key
			values=[float(Catalog.TOPICS[key][1]),float(Catalog.TOPICS[key][2]),.5]
			break
	_reload()


func _act(key:String) -> void:
	var cmd:=key.get_slice("/",0)
	var arg:=key.get_slice("/",1) if "/" in key else ""
	query.release_focus()
	match cmd:
		"index","map": _turn_page(cmd=="map")
		"featured": _inspect(survey.featured)
		"owner": _inspect(survey.chosen)
		"unit": _unit(int(arg))
		"jump":
			if apartment: _unit(0)
			survey.center=[survey.limits.get_center(),Vector2(-70,-65),Vector2(136,16),Vector2(599,458)][int(arg)]
			survey.magnify=[.19,.52,1.47,.89][int(arg)]
			survey.queue_redraw()
		"location":
			var path:String=survey.chosen.token+("/"+str(apartment) if apartment else "")
			DisplayServer.clipboard_set(path)
			status_msg="已复制位置    "+path
			until=Time.get_ticks_msec()+2200
		"arcade":
			_locate(survey.focus_site("house/arcade"))
			zoom=1.
			angle=-.22
			view.flat=false
		"focus": _locate(survey.focus(selected,true,int(arg)))
		"select": _select(page*N+int(arg))
		"prev": _page(-1)
		"next": _page(1)
		"topics","rules":
			show_rules=cmd=="rules"
			if not show_rules: category=""
			_reload()
		"class":
			category="" if category==arg else arg
			_reload()
		"clear","topic":
			category=""
			filter=""
			group="全部"
			query.text=arg
			values=[0.,0.,.5]
			_query_edited(arg)
		"filter":
			filter="" if arg=="全部" else arg
			_reload()
		"group":
			group=arg
			_reload()
		"reset":
			if room!="": _room("")
			zoom=1.
			angle=.36
			values=[0.,0.,.50]
			mode=0
			spin=false
			divider=.5
			view.ruler=false
			view.collision=false
			view.flat=false
			view.pitch=.85
			comparison=false
		"row_next","row_prev":
			if selected.is_empty(): return
			var e:Dictionary=survey.chosen.entry if apartment else view.model
			row=posmod(row+(1 if cmd=="row_next" else -1),e.sets.size())
			var uid:=row*100+apartment%100
			if apartment and e.flats.has(uid): _unit(uid)
			else:
				apartment=0
				view.bind(e,row)
		"weather": mode=int(arg)
		"compare":
			comparison=not comparison
			view.flat=false
		"spin":
			spin=not spin
			view.flat=false
		"flat":
			view.flat=not view.flat
			spin=false
			comparison=false
		"ruler":view.ruler=not view.ruler
		"collision":view.collision=not view.collision
		"explode":
			view.flat=false
			view.pitch=.85 if view.pitch>.85 else 1.92
		"slide":
			drag=key
			_drag()
		"copy":
			DisplayServer.clipboard_set(selected)
			status_msg="已复制编号    "+selected
			until=Time.get_ticks_msec()+2200
	_refresh()


func _drag() -> void:
	if drag=="pan":
		survey.center=(chart_at-(current-original_at)/survey.magnify).clamp(survey.limits.position,survey.limits.end)
		survey.queue_redraw()
		return
	if drag=="rotate":
		angle=original_angle+(current.x-original_at.x)*.012
	elif drag=="divider":
		divider=clampf((current.x-STAGE.position.x)/STAGE.size.x,.12,.88)
	elif drag.begins_with("slide"):
		var i:=int(drag.get_slice("/",1))
		values[i]=clampf((current.x-662-i*193)/165.,0.,1.)
	else: return
	_refresh()


func _input(event:InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if survey.visible:
			if event.keycode==KEY_ESCAPE:
				if room!="": _room("")
				elif apartment: _unit(0)
				else: _turn_page(false)
				_refresh()
			elif event.keycode in [KEY_LEFT,KEY_RIGHT] and not survey.chosen.is_empty():
				_act("focus/1" if event.keycode==KEY_RIGHT else "focus/-1")
			return
		if event.keycode==KEY_ESCAPE:
			query.release_focus()
			_act("clear")
		elif not query.has_focus():
			if event.keycode in [KEY_PAGEUP,KEY_LEFT]: _page(-1)
			if event.keycode in [KEY_PAGEDOWN,KEY_RIGHT]: _page(1)
			if event.keycode==KEY_SLASH:
				query.grab_focus()
				get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouse: return
	current=(event.position-board.position)/scale_ui
	if event is InputEventMouseMotion:
		if drag!="": _drag()
		else:
			board.queue_redraw()
			if apartment: top.queue_redraw()
		return
	if not event is InputEventMouseButton: return
	if not event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if drag=="pan" and current.distance_to(original_at)<4.:
				var found:=survey.pick(current-survey.position)
				if not found.is_empty(): _locate(found)
			drag=""
		return
	if survey.visible and Rect2(survey.position,survey.size).has_point(current):
		if apartment:
			if event.button_index==MOUSE_BUTTON_LEFT:
				var target:=_room_at(current)
				_room("" if target==room else target)
				_refresh()
			return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				survey.zoom_at(current-survey.position,1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
			MOUSE_BUTTON_LEFT:
				original_at=current
				chart_at=survey.center
				drag="pan"
		return
	var inside:=STAGE.has_point(current) and selected!=""
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var delta:=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
		if inside:
			zoom=clampf(zoom*pow(1.12,-delta),.35,5.)
			_refresh()
		elif not survey.visible: _page(delta)
	elif event.button_index==MOUSE_BUTTON_LEFT:
		if inside:
			spin=false
			original_at=current
			original_angle=angle
			drag="divider" if comparison and absf(current.x-STAGE.position.x-divider*STAGE.size.x)<15. else "rotate"
			query.release_focus()
		else:
			for item in hints:
				if item[0].has_point(current):
					_act(item[1])
					break


func _process(dt:float) -> void:
	if spin:
		angle=fposmod(angle+dt*.52,TAU)
		_refresh()
	if not status_msg.is_empty() and Time.get_ticks_msec()>until:
		status_msg=""
		board.queue_redraw()
