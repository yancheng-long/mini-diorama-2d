extends SceneTree
## Native-size details, including removable layers from the household sheets.
const V:=preload("res://tools/lane_voxels.gd")
const WIDTH:=34
const DEPTH:=24
const N:=24
const INK:=Color("272934")
const DARK:=Color("403637")
const OAK:=Color("935835")
const GOLD:=Color("da9b4c")
const PAPER:=Color("efdfba")
const IVORY:=Color("fff0cf")
const RUST:=Color("be4931")
const WINE:=Color("78363a")
const NAVY:=Color("36485c")
const TEAL:=Color("388184")
const MINT:=Color("81b4a0")
const BLUE:=Color("577d9a")
const SAGE:=Color("667754")
const TIN:=Color("8a9086")
var stock:={}
var strips:Array[Image]=[]
var v:V

func _piece(key:String,title:String,w:int,d:int,n:int,mount:String,material:String,tags:String) -> void:
	assert(w<=WIDTH and d<=DEPTH and n<=N and not stock.has(key))
	v=V.new(w,d,n)
	stock[key]={"name":title,"row":strips.size(),"size":[w,d,n],"mount":mount,"material":material,"tags":tags}
	strips.append(v.img)


func _living() -> void:
	_piece("kilim","菱纹门垫",15,10,1,"floor","织物","玄关 脚垫 地毯")
	v.b(0,0,15,10,0,1,WINE)
	v.rim(Rect2i(1,1,13,8),0,1,GOLD)
	for x in range(2,13):
		var r:=absi((x+1)%6-3)
		for y in range(2,8):
			v.dot(x,y,0,TEAL if r+absi(2*y-9)/2==2 else RUST)
	for x in [0,14]:
		for y in range(1,10,2): v.dot(x,y,0,PAPER)

	_piece("throw","条纹披毯与靠垫",11,13,6,"fixture","织物","沙发 客厅 搬家 抱枕 毛毯")
	for y in 12:
		var n:=1+int(y in [1,5,6,10])
		var c:Color=[RUST,WINE,RUST,GOLD,PAPER,RUST,WINE][y%7]
		v.b(0,y,7+y%2,1,0,n,c)
		if y%2: v.dot(0,y,0,PAPER)
	v.band(Rect2i(5,2,4,9),0,5,TEAL)
	v.band(Rect2i(6,3,3,7),4,6,MINT)
	for y in [4,8]: v.dot(7,y,5,TEAL)
	v.b(8,1,3,1,0,3,WINE)
	v.b(8,11,2,1,0,3,RUST)

	_piece("novels","散开的书与眼镜",12,8,3,"floor","纸张","客厅 书本 裁缝 纸页")
	v.b(0,0,5,7,0,1,NAVY)
	v.b(1,1,4,5,1,2,PAPER)
	v.b(0,1,4,6,2,3,BLUE)
	v.b(1,2,2,1,2,3,GOLD)
	v.b(4,2,8,6,0,1,WINE)
	v.b(4,2,7,5,1,2,IVORY)
	v.b(7,2,1,5,1,2,Color("ba946a"))
	for y in [3,5]: v.b(5,y,2,1,1,2,TIN)
	v.b(8,4,4,1,2,3,DARK)
	for x in [8,10]: v.dot(x,3,2,BLUE)

	_piece("supper","两席未收的晚饭",12,16,4,"fixture","陶瓷","餐桌 餐具 饭碗 碟子 茶缸 客厅")
	for p in [Vector2i(2,4),Vector2i(9,11),Vector2i(6,7)]:
		var x:int=p.x
		var y:int=p.y
		v.b(x-1,y-1,3,3,0,2,BLUE)
		v.b(x-2,y-1,5,3,2,3,IVORY)
		v.b(x-1,y-2,3,5,2,3,IVORY)
		v.b(x-1,y-1,3,3,2,3,SAGE if x==6 else Color("ccb785"))
		v.dot(x,y,2,RUST if x==6 else DARK)
	for x in [0,11]:
		v.b(x,8 if x==0 else 2,1,6,0,1,DARK)
	v.band(Rect2i(3,12,3,3),0,4,TEAL)
	v.dot(4,13,3,INK)
	v.dot(2,13,2,MINT)
	v.b(7,0,4,3,0,1,PAPER)
	v.b(8,1,2,1,1,2,RUST)

	_piece("key_tray","钥匙碟与留言",12,5,3,"fixture","陶瓷","玄关 柜子 信封 字条 钥匙")
	v.band(Rect2i(0,0,5,5),0,2,TEAL)
	v.b(1,1,3,3,1,2,INK)
	v.rim(Rect2i(1,1,2,2),2,3,GOLD)
	v.b(2,3,3,1,2,3,PAPER)
	v.b(6,0,6,4,0,1,IVORY)
	v.b(7,1,4,1,1,2,TIN)
	v.dot(10,2,1,RUST)

	_piece("portraits","一家人的旧相框",18,2,10,"wall","木作","客厅 墙面 合影 风景 挂画 相片")
	for p in [Rect2i(0,0,7,8),Rect2i(8,3,6,7),Rect2i(15,0,3,5)]:
		var x:int=p.position.x
		var z:int=p.position.y
		v.b(x,0,p.size.x,2,z,p.end.y,DARK)
		v.b(x+1,1,p.size.x-2,1,z+1,p.end.y-1,PAPER)
	v.b(1,1,5,1,2,6,BLUE)
	v.b(1,1,3,1,2,4,SAGE)
	v.dot(4,1,5,GOLD)
	for x in [9,11]:
		v.b(x,1,2,1,4,6,RUST if x==9 else NAVY)
		v.dot(x,1,6,GOLD)
		v.dot(x,1,7,INK)

	_piece("fan","老式落地扇",10,7,19,"ground","金属","电扇 家电 客厅 旧式")
	v.band(Rect2i(1,0,8,7),0,2,TEAL)
	v.b(3,4,4,1,2,3,PAPER)
	v.b(4,2,2,2,2,11,TIN)
	v.b(4,2,2,2,2,6,TEAL)
	v.band(Rect2i(3,0,4,4),12,16,TEAL)
	for x in 10:
		for z in 10:
			var dx:=float(x)-4.5
			var dy:=float(z)-4.5
			var r:=Vector2(dx,dy).length()
			if r<5.1 and r>4.15: v.b(x,3,1,3,z+9,z+10,NAVY)
			elif r<4.1 and sin(atan2(dy,dx)*3.+r*.36)>.05: v.dot(x,4,z+9,MINT)
			if r<=4.8 and (x%3==0 or z==5): v.dot(x,5,z+9,TIN)
	v.b(4,5,2,2,13,15,GOLD)

func _service() -> void:
	_piece("pot","红搪瓷汤锅",8,5,5,"fixture","金属","厨房 炉灶 锅具 餐具")
	v.band(Rect2i(1,0,6,5),0,4,RUST)
	v.rim(Rect2i(1,0,6,5),3,4,PAPER)
	v.b(0,2,8,1,2,3,INK)
	v.b(3,2,2,1,4,5,DARK)
	v.b(2,1,3,1,3,4,Color("ed8353"))

	_piece("pantry","调料架和碗碟",10,4,5,"fixture","陶瓷","厨房 餐具 罐子 瓶")
	for x in [0,3,6]:
		var top:=5 if x==0 else 4 if x==3 else 3
		v.band(Rect2i(x,0,3,4),0,top-1,[SAGE,OAK,PAPER][x/3])
		v.b(x,3,3,1,1,2,IVORY)
		v.b(x+1,1,2,2,top-1,top,[GOLD,RUST,BLUE][x/3])
	v.b(9,0,1,4,0,3,PAPER)

	_piece("basin_set","牙杯与香皂",3,6,5,"fixture","陶瓷","卫生间 洗手台 洗漱 洗浴")
	v.band(Rect2i(0,0,3,3),0,3,MINT)
	v.dot(1,1,2,NAVY)
	v.b(0,1,1,1,2,5,RUST)
	v.b(2,1,1,1,2,5,BLUE)
	v.band(Rect2i(0,4,3,2),0,2,IVORY)

	_piece("mirror","圆角浴室镜",11,2,13,"wall","玻璃","卫生间 家居 梳妆 镜子")
	v.band(Rect2i(1,0,9,2),0,13,TEAL)
	v.b(0,0,11,2,1,12,TEAL)
	v.b(1,1,9,1,1,12,Color("88a6ab"))
	v.b(2,1,7,1,2,11,Color("aec7c2"))
	for i in 7:
		v.dot(2+i,1,4+i,IVORY)
		if i<5: v.dot(3+i,1,3+i,Color("d3e4dd"))
	v.b(1,1,9,1,0,1,TIN)

	_piece("towels","铜杆与两条毛巾",13,3,12,"wall","织物","卫生间 毛巾 浴巾 挂钩")
	v.b(0,1,13,1,10,11,GOLD)
	for x in [0,12]: v.b(x,0,1,2,10,12,DARK)
	for x in [1,7]:
		var lo:=0 if x==1 else 3
		var col:=TEAL if x==1 else RUST
		v.b(x,1,5,2,lo,12,col)
		v.b(x+1,2,1,1,lo,12,col.lightened(.26))
		v.b(x,2,5,1,lo+1,lo+2,PAPER)
		v.b(x,1,5,2,11,12,col.lightened(.18))

	_piece("bath_mat","棉织脚垫",12,7,1,"floor","织物","浴室 卫生间 防滑垫")
	v.b(0,0,12,7,0,1,TEAL)
	for i in range(1,6,2): v.b(0,i,12,1,0,1,MINT)
	for i in [1,10]: v.b(i,0,1,7,0,1,PAPER)

func _sewing() -> void:
	_piece("open_rail","敞开的衣柜滑门",23,2,21,"fixture","木作","衣柜 卧室 挂衣 敞开 收纳")
	# Replace only the front plane. The original cabinet, trim and box remain.
	v.b(0,0,23,1,0,21,DARK)
	v.b(1,0,14,1,1,20,INK)
	v.b(0,0,23,2,0,1,OAK)
	v.b(0,0,23,2,20,21,OAK)
	v.b(1,1,14,1,17,18,GOLD)
	for i in 4:
		var x:int=1+3*i
		var c:Color=[BLUE,PAPER,RUST,MINT][i]
		v.b(x+1,1,1,1,15,18,TIN)
		v.b(x,1,3,1,6+i%2,16,c)
		v.b(x,1,1,1,6+i%2,15,c.darkened(.32))
		v.dot(x+1,1,14,IVORY)
	v.b(1,1,14,1,4,5,OAK)
	v.b(3,1,5,1,1,4,TEAL)
	v.b(9,1,5,1,1,3,GOLD)
	v.b(14,0,9,2,1,20,OAK)
	v.b(15,1,7,1,2,19,Color("b37249"))
	v.b(15,1,1,1,9,13,GOLD)
	v.b(21,1,1,1,2,19,Color("995d3c"))

	_piece("quilt","掀开的拼布被",19,8,3,"fixture","织物","主卧 卧室 床品 被子 格纹")
	for x in 19:
		var offset:=clampi(3-x/3,0,3)
		for j in 5:
			var y:int=j+offset
			var band:=1+int(j==0)+int(x%6 in [3,4])
			var tint:Color=[RUST,BLUE,MINT,GOLD,WINE][(x/3+j/3)%5]
			v.b(x,y,1,1,0,band,PAPER if j==0 else tint)
			if j==3: v.dot(x,y,band,IVORY if x%3==0 else tint.lightened(.18))

	_piece("threads","针线筐",9,7,7,"ground","藤编","次卧 裁缝 手作 缝纫 工具 收纳")
	v.band(Rect2i(0,0,9,7),0,4,OAK)
	for x in range(1,9,2): v.b(x,6,1,1,1,4,GOLD)
	v.rim(Rect2i(0,0,9,7),4,5,Color("d59a5e"))
	for x in [1,3,5]:
		for y in [1,3]:
			var h:int=6+(x+y/2)%2
			v.b(x,y,2,2,4,h,[RUST,TEAL,BLUE,PAPER,SAGE][(x+y)%5])
			v.dot(x,y,h-1,IVORY)

	_piece("pattern","散落的裁衣纸样",15,11,2,"floor","纸张","次卧 裁缝 布料 纸样 剪刀")
	v.b(0,3,9,7,0,1,Color("d9bc96"))
	v.b(4,0,8,9,0,1,IVORY)
	for i in 7: v.dot(5+i/2,1+i,0,RUST)
	v.b(5,6,6,1,0,1,NAVY)
	v.b(8,2,7,4,1,2,BLUE)
	v.b(10,2,1,4,1,2,TEAL)
	v.b(2,8,6,1,1,2,GOLD)
	v.b(7,8,1,3,1,2,GOLD)
	v.dot(3,8,1,INK)

	_piece("dress","挂着的枣红大衣",10,3,19,"wall","织物","玄关 裁缝 衣架 外套 大衣")
	v.band(Rect2i(0,0,10,1),16,18,OAK)
	v.b(4,0,2,3,16,19,GOLD)
	v.b(1,0,8,2,1,15,WINE)
	v.b(2,1,6,2,1,16,RUST)
	for x in [0,8]: v.b(x,1,2,2,5,15,WINE.lightened(.1))
	for i in 3:
		v.dot(2+i,2,15-i,PAPER)
		v.dot(7-i,2,15-i,PAPER)
		v.dot(5,2,11-3*i,GOLD)
	v.b(2,2,6,1,7,8,DARK)
	v.b(4,2,1,1,0,12,WINE)

	_piece("basket","脏衣篮与换洗衣物",9,8,11,"ground","藤编","洗衣 洗衣机 布料 卫生间 阳台")
	v.band(Rect2i(0,0,9,8),0,8,OAK)
	for z in [1,3,5]:
		v.rim(Rect2i(0,0,9,8),z,z+1,Color("cc9560"))
		for x in [1,4,7]: v.dot(x,7,z,GOLD)
	v.rim(Rect2i(0,0,9,8),7,8,PAPER)
	v.band(Rect2i(1,1,6,6),8,10,BLUE)
	v.band(Rect2i(2,1,3,5),10,11,IVORY)
	v.b(5,4,3,4,5,10,RUST)

	_piece("curtain","扎起的细格窗帘",22,3,22,"wall","织物","卧室 窗户 布料 裁缝")
	v.b(0,0,22,2,20,21,OAK)
	for i in [0,21]:
		v.b(i,0,1,2,20,22,GOLD)
		for z in 20:
			var w:=3+absi(8-z)/3
			for j in w:
				var c:Color=PAPER if z in [2,16] else [TEAL,MINT,TEAL,BLUE][j%4]
				var x:int=j if i==0 else i-j
				v.b(x,0,1,2+j%2,z,z+1,GOLD if z==8 else c)

	_piece("dried_stems","搪瓷瓶与干花",6,5,10,"fixture","陶瓷","玄关 小花瓶 窗台 植物 花草")
	v.band(Rect2i(1,1,4,3),0,4,TEAL)
	v.b(2,1,2,2,4,6,PAPER)
	for j in 4:
		v.dot(2+j/2,2,6+j,SAGE)
		v.dot(3-j/2,1,6+j,SAGE)
	for p in [Vector3i(0,1,9),Vector3i(3,2,9),Vector3i(4,2,7)]:
		v.b(p.x,p.y,2,2,p.z-1,p.z+1,GOLD)
		v.dot(p.x,p.y,p.z,RUST)


# Cut independently removable paper away from the objects beneath it.
# The complete source illustrations remain available for other rooms.
func _cut(source:String,key:String,label:String,area:Rect2i,n:int,material:String,tags:String) -> void:
	var part:Dictionary=stock[source]
	var src:Image=strips[part.row]
	_piece(key,label,area.size.x,area.size.y,n,part.mount,material,tags)
	for i in n:
		var region:=Rect2i(area.position+Vector2i(i*int(part.size[0]),0),area.size)
		v.img.blit_rect(src,region,Vector2i(i*area.size.x,0))


func _ephemera() -> void:
	_cut("key_tray","key_dish","玄关钥匙碟",Rect2i(0,0,5,5),3,"陶瓷","门厅 钥匙")
	_cut("key_tray","letter","泛黄留言条",Rect2i(6,0,6,4),2,"纸张","玄关 便笺 信封")
	_cut("novels","booklet","旧蓝皮小册",Rect2i(0,0,4,7),3,"纸张","客厅 旧书")
	_cut("novels","reading","摊开的书与眼镜",Rect2i(4,2,8,6),3,"纸张","客厅 阅读 眼镜")
	# Keep the measuring tool separate from the paper and cloth offcuts.
	var sewing:Image=strips[stock.pattern.row]
	_piece("paper_pattern","纸样和布头",15,10,2,"floor","纸张","次卧 裁缝 布料 纸样")
	v.img.blit_rect(sewing,Rect2i(0,0,15,10),Vector2i.ZERO)
	v.img.blit_rect(sewing,Rect2i(23,2,7,4),Vector2i(23,2))
	_piece("sewing_tool","裁衣软尺",6,3,1,"floor","织物","裁缝 工具 软尺")
	v.img.blit_rect(sewing,Rect2i(17,8,6,3),Vector2i.ZERO)
	_piece("receipt","卷边的购货单",5,6,2,"fixture","纸张","收据 账单 厨房")
	v.b(0,0,5,6,0,1,PAPER)
	v.b(0,0,5,1,1,2,IVORY)
	v.b(1,1,2,1,0,1,TEAL)
	v.b(1,3,3,1,0,1,TIN)
	v.dot(3,4,0,WINE)
	_piece("tickets","两枚旧车票",7,5,2,"floor","纸张","车票 卧室 票根")
	v.b(0,0,6,3,0,1,Color("db9c83"))
	v.b(1,0,1,3,0,1,WINE)
	v.b(1,2,6,3,1,2,Color("b2cbc1"))
	v.b(5,2,1,3,1,2,TEAL)
	v.b(2,3,2,1,1,2,NAVY)


# Split the five attached sets offline. The regular city continues to use the
# original full sheets. Never read a live frame to reconstruct an empty top.
func _sheet(file:String) -> Image:
	var img:=Image.new()
	var err:=img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/sprites/lane_"+file+".png"))
	assert(err==OK and not img.is_empty(),file)
	img.convert(Image.FORMAT_RGBA8)
	return img


func _copy_strip(img:Image,stride:int,at:Vector2i) -> void:
	for i in v.levels:
		v.img.blit_rect(img,Rect2i(at+Vector2i(i*stride,0),Vector2i(v.w,v.h)),Vector2i(i*v.w,0))


func _detachable() -> void:
	var home:=_sheet("households")
	# Moving-out household, native crop. The first two slices of the tea
	# table belong to the floor. Keep them just as in the furniture atlas.
	v=V.new(14,9,8)
	_copy_strip(home,36,Vector2i(3,7*36+3))
	v.save("tea_bare")
	_piece("parcel","打包清单与包裹",12,7,5,"fixture","纸张","客厅 茶几 纸箱 行李 搬家")
	_copy_strip(home,36,Vector2i(8*36+4,7*36+4))
	_piece("suitcase","敞开的行李箱与衣物",14,12,6,"fixture","织物","主卧 床上 行李 旅行箱 换洗")
	_copy_strip(home,36,Vector2i(12*36+7,10*36+14))
	_piece("machine","缝纫机与布料",18,9,10,"fixture","金属","书桌 次卧 裁缝 衣料 手作")
	_copy_strip(_sheet("desk"),18,Vector2i(0,9))
	_piece("lounge_rug","客厅大地毯",34,24,1,"floor","织物","客厅 茶几 地毯")
	_copy_strip(_sheet("rug"),34,Vector2i(0,26*8))

	# Restore the oak hidden by the linen. Keep the two tucked chairs and
	# the runner together as one take, separate from both table and supper.
	var dining:=_sheet("dining")
	var base:=V.new(12,16,9)
	var flats:=preload("res://tools/lane_flats.gd")
	for x in [1,9]:
		for y in [1,13]:
			base.b(x,y,2,2,0,7,flats.OAK[1])
	base.band(Rect2i(0,0,12,16),6,9,flats.OAK[0])
	base.rim(Rect2i(0,0,12,16),8,9,flats.OAK[1])
	base.save("dining_bare")
	_piece("table_set","餐桌桌旗、餐垫和一对餐椅",18,16,9,"fixture","木作","客厅 餐桌 椅子 桌布")
	_copy_strip(dining,20,Vector2i(1,2))
	for z in 9:
		for y in 16:
			for x in 12:
				var loc:=Vector2i(z*18+3+x,y)
				if v.img.get_pixelv(loc)==base.img.get_pixel(z*12+x,y):
					v.img.set_pixelv(loc,Color.TRANSPARENT)


func _initialize() -> void:
	_living()
	_service()
	_sewing()
	_ephemera()
	_detachable()
	var image:=Image.create(WIDTH*N,DEPTH*strips.size(),false,Image.FORMAT_RGBA8)
	for key in stock:
		var part:Dictionary=stock[key]
		var strip:=strips[part.row]
		var w:int=part.size[0]
		var h:int=part.size[1]
		var n:int=part.size[2]
		assert(strip.get_used_rect().end.x>(n-1)*w,key)
		for i in n:
			image.blit_rect(strip,Rect2i(i*w,0,w,h),Vector2i(i*WIDTH,part.row*DEPTH))
	var err:=image.save_png("res://assets/sprites/lane_keepsakes.png")
	assert(err==OK)
	var out:=FileAccess.open("res://assets/flat_stock.json",FileAccess.WRITE)
	out.store_line(JSON.stringify({"slices":N,"pieces":stock},"  ",false))
	out.close()
	print("PASS room stock ",strips.size()," pieces")
	quit()
