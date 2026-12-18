extends Control
## One set of original slices for thumbnails and the large turntable.
## Local slice origins are independent of upper-strip crops.
var model:Dictionary
var variant:=0
var textures:={}
var cells:=[]
var contacts:Array=[]
var contact_angles:Dictionary={}
var height:=0.
var rotation_angle:=.36
var growth:=1.
var pitch:=.85
var detail:=false
var flat:=false
var collision:=false
var ruler:=false
var mark_split:=-1.
var factor:=1.
var pivot:=Vector2.ZERO
var weather:=0
var panel:=Vector4.ZERO
const SCENE_SHADER:=preload("res://shaders/hand_preview.gdshader")


func _init() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_NEAREST
	clip_contents=true
	material=ShaderMaterial.new()
	material.shader=SCENE_SHADER


func bind(entry:Dictionary,v:=0) -> void:
	model=entry
	variant=v
	contacts=model.floor_contacts[v] if model.has("floor_contacts") else model.contacts
	contact_angles=model.floor_angles[v] if model.has("floor_angles") else model.get("angles",{})
	textures.clear()
	cells.clear()
	height=0.
	for layer in model.sets[variant]:
		if not textures.has(layer[0]): textures[layer[0]]=layer[0] if layer[0] is Texture2D else load(layer[0])
		var tex:Texture2D=textures[layer[0]]
		var cell:=tex.get_size()/Vector2(layer[1],layer[2])
		var cut:=Rect2(Vector2.ZERO,cell)
		var turn:=0.
		var step:=.85
		if layer.size()>6:
			turn=layer[6]
			if layer[7].has_area(): cut=layer[7]
			step=layer[8]
		var active:Vector2i=model.active_slices[variant] if model.has("active_slices") else Vector2i(0,layer[1])
		for i in range(active.x,active.y):
			var z:=float(layer[5])+i*step
			height=maxf(height,z)
			cells.append([z,tex,layer[4],turn,Rect2(-cut.size*.5,cut.size),Rect2(cell*Vector2(i,layer[3])+cut.position,cut.size),cells.size()])
			if layer.size()>9 and z>5. and layer[9]!=Vector2.ZERO:
				cells.back().append(layer[9])
	cells.sort_custom(func(a,b):return a[0]<b[0] if a[0]!=b[0] else a[6]<b[6])
	queue_redraw()


func refresh() -> void:
	if model.is_empty(): return
	var kind:float=float({"金属":1,"木作":2,"叶片":3,"地表":4}.get(model.material,0))
	material.set_shader_parameter("kind",kind)
	material.set_shader_parameter("hand_finish",panel)
	material.set_shader_parameter("wet",float(weather==2))
	material.set_shader_parameter("night",[0.,.93,.50,.24][weather])
	material.set_shader_parameter("split",mark_split)
	material.set_shader_parameter("hand_treated",panel!=Vector4.ZERO or weather==2)
	queue_redraw()


func layout() -> void:
	var extent:Vector3=model.size
	var span:=Vector2(extent.x,extent.y)
	var a:=Vector2.RIGHT.rotated(rotation_angle).abs()
	var h:=height*pitch/.85
	var rect:=Vector2(span.dot(a),span.dot(Vector2(a.y,a.x))+h)
	var area:=size*Vector2(.92,.88)
	factor=minf(area.x/maxf(1.,rect.x),area.y/maxf(1.,rect.y))*growth
	if ruler: factor=minf(factor,size.y/28.)
	pivot=(size*.5+Vector2(0,h*factor*.5)).round()


func _draw() -> void:
	if model.is_empty(): return
	layout()
	if flat:
		var layers:Array=model.sets[variant]
		for i in layers.size():
			var tex:Texture2D=textures[layers[i][0]]
			var area:=Vector2(size.x,size.y/layers.size())
			var dims:=tex.get_size()*minf(area.x/tex.get_width(),area.y/tex.get_height())
			draw_texture_rect(tex,Rect2((area-dims)*.5+Vector2(0,area.y*i),dims),false,Color(0,0,0,.3))
		return
	var facing:=Vector2.DOWN.rotated(-rotation_angle)
	for cmd in cells:
		if cmd.size()>7 and pitch>.1 and facing.dot(cmd[7])<-.08: continue
		var bottom:=pivot+Vector2(cmd[2]).rotated(rotation_angle)*factor
		var z:float=cmd[0]
		var offset:=Vector2(0,-z*factor*pitch/.85)
		draw_set_transform(bottom+offset,rotation_angle+cmd[3],Vector2.ONE*factor)
		var col:=Color(z/320.,model.code*.5,z/maxf(height,1.),1.)
		draw_texture_rect_region(cmd[1],cmd[4],cmd[5],col)
	if ruler:
		var person:Texture2D=WorldData.TEX_OUTFITS[0]
		var x:=minf(size.x-7.*factor,pivot.x+model.size.x*factor*.52+factor*8.)
		var foot:=minf(size.y-6.*factor,maxf(27.*factor,pivot.y+model.size.y*factor*.36))
		for i in 24:
			draw_set_transform(Vector2(x,foot-i*.85*factor),rotation_angle,Vector2.ONE*factor)
			draw_texture_rect_region(person,Rect2(-6,-6,12,12),Rect2(12*i,0,12,12),Color(0,0,0,.3))
	draw_set_transform(Vector2.ZERO)
