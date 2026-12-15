extends SceneTree

const V := preload("res://tools/lane_voxels.gd")
const M := preload("res://scripts/market_plan.gd")
const Art := preload("res://scripts/market_art.gd")
const INK := Color("242b2e")
const IVORY := Color("ffe8b4")
const BRASS := Color("ce9651")
const FRAME := [Color("59342b"), Color("255454"), Color("394759")]
const FACE := [Color("77392b"), Color("dfd3ae"), Color("cd582b")]
const STOCK := [Color("87453a"),Color("c39b58"),Color("4a736f"),Color("657488"),Color("e0ce9e")]
const BLOOM := [Color("ff9b79"),Color("edc054"),Color("eecec2"),Color("ce5260")]

func _initialize() -> void:
	var badges := V.new(12,12,1,M.TRADES.size())
	var shell := V.new(112,110,35,12)
	var floorboard := V.new(112,110,1,9)
	var crown := V.new(112,110,22,3)
	var roof := V.new(112,110,6,9)
	var narrow := [V.new(56,110,35,3),V.new(56,110,1,3),V.new(56,110,6,3)]
	for t in M.TRADES.size():
		var icon := Image.new()
		var file := "res://tools/market_art/%s.svg" % M.ICONS[t]
		var err := icon.load_svg_from_string(FileAccess.get_file_as_string(file).replace("currentColor","#ffffff").replace('stroke-width="2"','stroke-width="3"'),.5)
		assert(err==OK)
		badges.img.blit_rect(icon,Rect2i(0,0,12,12),Vector2i(0,t*12))
		_door(t)
		if t>=3:
			continue
		for flip in [false,true]:
			var p := M.layout(t,flip)
			shell.row = p.row
			Art._interior(shell,p,t)
			Art._front(shell,p,t,icon)
		floorboard.row=t
		roof.row=t
		crown.row=t
		_finish(floorboard,crown,roof,t)
		for shape in [M.Form.ELBOW,M.Form.BEVEL,M.Form.BAY]:
			var p := M.layout(t,shape==M.Form.ELBOW,shape)
			var bay:bool = shape==M.Form.BAY
			var wall:V = narrow[0] if bay else shell
			var f:V = narrow[1] if bay else floorboard
			var r:V = narrow[2] if bay else roof
			wall.row=p.row
			f.row=t if bay else p.row-3
			r.row=f.row
			Art._interior(wall,p,t)
			Art._front(wall,p,t,icon)
			for part:Rect2i in p.outline:
				f.img.blit_rect(floorboard.img,Rect2i(part.position+Vector2i(0,110*t),part.size),part.position+Vector2i(0,110*f.row))
				for z in 6:
					r.img.blit_rect(roof.img,Rect2i(part.position+Vector2i(112*z,110*t),part.size),part.position+Vector2i(r.w*z,110*r.row))
			for edge:Rect2i in p.walls:
				r.box(edge,4,6,FRAME[t])
				f.box(edge,0,1,INK)
			if bay:
				r.b(4,4,48,96,3,5,FRAME[t])
				for y in range(8,99,9):
					r.b(4,y,48,1,5,6,BRASS)
			elif shape==M.Form.BEVEL:
				for i in range(0,32,2):
					var x := 106-i
					wall.b(x,72+i,6,2,6,23,Color("55839399"))
					if i%8==0:
						wall.b(x,72+i,6,2,6,23,FRAME[t])
					wall.b(x,72+i,6,2,25,34,FACE[t])
	narrow[0].save("market_bay")
	narrow[1].save("market_bay_floor")
	narrow[2].save("market_bay_roof")
	badges.save("market_badges")
	shell.save("market")
	floorboard.save("market_floor")
	crown.save("market_crown")
	var bay_crown := V.new(56,110,22,3)
	for z in 22:
		bay_crown.img.blit_rect(crown.img,Rect2i(z*112,0,56,330),Vector2i(z*56,0))
	bay_crown.save("market_bay_crown")
	roof.save("market_roof")
	var mask := V.new(30,10,14)
	mask.box(Rect2i(0,0,30,10),0,14,Color.WHITE)
	mask.save("market_cash")
	print("PASS market art")
	quit()

func _door(t:int) -> void:
	var d := V.new(18,3,25)
	var trim: Color = Art.FRAME[t]
	d.b(0,0,18,3,0,25,trim)
	d.b(2,0,14,3,6,23,Color.TRANSPARENT)
	d.b(2,1,14,1,6,23,Color("83b3be92"))
	d.b(2,2,14,1,1,5,Art.FACE[t])
	d.b(2,2,14,1,5,6,BRASS)
	d.b(14,2,2,1,9,15,IVORY)
	if t==0:
		d.b(8,1,1,2,6,23,trim)
		d.b(2,1,14,2,17,18,trim)
	elif t==M.Shop.DINER:
		for x in range(3,16,3):
			d.b(x,2,1,1,6,23,trim)
	elif t==M.Shop.FASHION:
		d.b(1,2,16,1,20,21,BRASS)
	elif t==M.Shop.CHEMIST:
		d.b(3,2,12,1,10,13,trim)
	elif t==1:
		d.b(6,2,6,1,13,17,IVORY)
		d.b(7,2,4,1,14,15,trim)
	else:
		d.b(2,2,14,1,9,11,Art.FACE[t])
	d.save("market_entry_"+str(t))

func _finish(f:V,c:V,r:V,t:int) -> void:
	var area := Rect2i(0,1,112,103)
	f.paving(area,0,[Vector2i(21,4),Vector2i(10,10),Vector2i(22,22)][t],[Color("976944"),Color("c3b998"),Color("8c9090")][t],t==0)
	for y in range(7,100,10):
		if t==1:
			for x in range(6,110,10):
				f.b(x,y,2,2,0,1,FRAME[t])
	f.rim(area.grow(-4),0,1,FRAME[t],2)
	f.rim(Rect2i(41,13,30,10).grow(2),0,1,INK)
	c.b(0,1,112,103,0,22,FRAME[t])
	c.b(0,101,112,4,1,21,FACE[t])
	for x in range(3,108,18):
		c.b(x,104,16,1,3,18,INK)
		c.b(x+1,104,14,1,4,17,Color("57777b") if t!=2 else FRAME[t])
		for z in range(5,17,3 if t==2 else 9):
			c.b(x,104,16,1,z,z+1,BRASS if t==0 else Color("99aaa5"))
	c.b(0,101,112,6,19,22,IVORY)
	r.band(area,0,3,INK)
	r.rim(area,3,6,FRAME[t],3)
	if t==0:
		for y in range(4,100,6):
			r.b(3,y,106,6,3,4,Color("814537"))
			for x in range(4,108,4):
				r.b(x,y,2,6,4,5,Color("ac6246")*r.rng.randf_range(.84,1.07))
	elif t==1:
		for x in [9,42,75]:
			var pane := Rect2i(x,10,28,83)
			r.box(pane,3,4,Color("73979a"))
			r.rim(pane,4,6,IVORY)
			for y in range(20,91,12):
				r.b(x,y,28,1,4,5,FRAME[t])
			r.b(x+3,11,2,81,3,4,Color("a5c6bf"))
	else:
		for x in range(4,109,5):
			r.b(x,4,4,97,3,4,Color("73777b"))
		for y in [16,42]:
			r.band(Rect2i(14,y,29,21),3,6,Color("b9afa0"))
			for i in range(2,20,2):
				r.b(16,y+i,25,1,5,6,INK)
