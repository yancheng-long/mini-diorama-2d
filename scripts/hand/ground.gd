extends RefCounted

const Surface := preload("res://scripts/town_surface.gd")
const A:=preload("res://scripts/hand/assembly.gd")
const SOIL:="res://assets/sprites/terrain/soil.png"
const GRASS:="res://assets/sprites/terrain/grass.png"


static func configure(game,path:String) -> Dictionary:
	var spec:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	game._ground_mat.set_shader_parameter("hand_soil",load(SOIL))
	game._ground_mat.set_shader_parameter("hand_grass",load(GRASS))
	var terrain:TerrainSystem=game.world.terrain
	for grade in spec.get("relief",[]):
		var rect:=A.bounds(grade.rect)
		if grade.z[0]==grade.z[1]: terrain.add_zone(rect,grade.z[0],grade.id)
		else: terrain.add_ramp(rect,grade.axis,grade.z[0],grade.z[1])
	return spec


static func _surface(game,d:Dictionary,texture:Texture2D,sample:Rect2,z:int) -> Sprite2D:
	var tile:=Sprite2D.new()
	tile.texture=texture
	tile.region_enabled=true
	tile.region_rect=sample
	tile.centered=false
	tile.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	tile.material=game._ground_mat
	tile.z_index=z
	d.root.add_child(tile)
	return tile


static func mount(game,d:Dictionary,folder:String,spec:Dictionary) -> void:
	var r:Rect2=d.area
	d.relief=[]
	if not d.spec.has("art"):
		var tile:Image=Surface.tiles[d.spec.get("surface","concrete")]
		var flat:=_surface(game,d,ImageTexture.create_from_image(tile),r,-98)
		flat.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
		flat.position=r.position
		return
	var tex:Texture2D=load(folder.path_join(d.spec.art))
	assert(tex.get_size()==r.size+Vector2(4,4), "请重新烘焙地面 "+d.spec.id)
	var inset:=Vector2(2,2)
	var floor_piece:=_surface(game,d,tex,Rect2(inset,r.size),-98)
	# Track absolute source texels, even when a raised patch is sheared.
	var ink:=Vector3(r.position.x-inset.x,r.position.y-inset.y,1.)
	floor_piece.set_instance_shader_parameter("hand_map",ink)
	floor_piece.position=r.position
	for grade in spec.get("relief",[]):
		var area:=A.bounds(grade.rect)
		var hit:=r.intersection(area)
		if not hit.has_area(): continue
		var piece:=_surface(game,d,tex,Rect2(inset+hit.position-r.position,hit.size),-96)
		piece.set_instance_shader_parameter("hand_map",ink)
		var axis:=Vector2.RIGHT if grade.get("axis","y")=="x" else Vector2.DOWN
		var slope:Vector2=axis*((grade.z[1]-grade.z[0])/area.size.dot(axis))
		var base:float=float(grade.z[0])+slope.dot(hit.position-area.position)
		d.relief.append({"sprite":piece,"rect":hit,"base":base,"slope":slope})
	for barrier in spec.get("barriers",[]):
		var clip:=r.intersection(A.bounds(barrier))
		if clip.has_area(): d.part.colliders.append(clip)
	project(d,game._cam_angle)


static func project(d:Dictionary,angle:float) -> void:
	# Affine z(x,y) gives an exact plane for each grade. Identical endpoints
	# meet at any camera angle and share the terrain used by the RV/player.
	var up:=Vector2.UP.rotated(angle)
	for p in d.relief:
		p.sprite.transform=Transform2D(Vector2.RIGHT+up*p.slope.x,
			Vector2.DOWN+up*p.slope.y,p.rect.position+up*p.base)
