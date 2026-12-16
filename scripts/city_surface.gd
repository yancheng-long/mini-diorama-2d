extends RefCounted

const Rules := preload("res://scripts/city_rules.gd")
static var _main:ImageTexture

# Widen just the authored asphalt strips. The parcel and sidewalk outer
# edges remain in world space and no other street texture is resampled.
static func main_texture() -> Texture2D:
	if _main: return _main
	var im:=WorldData.TEX_GROUND.get_image()
	if im.is_compressed(): im.decompress()
	for vertical in [false,true]:
		var mid:=im.get_size()/2
		var r:=Rect2i(0,mid.y-56,im.get_width(),112)
		if vertical: r=Rect2i(mid.x-56,0,112,im.get_height())
		var strip:=im.get_region(r)
		var dest:=r.grow_individual(0,Rules.MAIN_HALF-56,0,Rules.MAIN_HALF-56)
		if vertical: dest=r.grow_individual(Rules.MAIN_HALF-56,0,Rules.MAIN_HALF-56,0)
		strip.resize(dest.size.x,dest.size.y,Image.INTERPOLATE_NEAREST)
		im.blit_rect(strip,Rect2i(Vector2i.ZERO,dest.size),dest.position)
	_main=ImageTexture.create_from_image(im)
	return _main

static func _arrow(im:Image,p:Vector2i,axis:Vector2i) -> void:
	var side:=Vector2i(-axis.y,axis.x)
	for i in range(-10,11):
		var w:=10-i if i>=4 else 1
		for j in range(-w,w+1):
			im.set_pixelv(p+axis*i+side*j,Color("d3d0bd"))

# Paint the three new legs, leaving the authored main road intact.
static func extent(block:Dictionary) -> Rect2i:
	var road:Dictionary = block.roads[2]
	var half:int = block.roads[0].half
	return Rect2i(road.bounds.position.x-3,half-2,road.bounds.size.x+6,road.bounds.end.y-half+5)


static func loop_texture(block:Dictionary) -> ImageTexture:
	var box := extent(block)
	var img := Image.create(box.size.x,box.size.y,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed=3892
	var asphalt := Image.create(32,32,false,Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var gray := rng.randf_range(-.023,.023)
			asphalt.set_pixel(x,y,Color(.22+gray,.235+gray,.26+gray))
	var legs := []
	for road in block.roads.slice(1):
		var r:Rect2i = road.bounds.intersection(box)
		r.position -= box.position
		legs.append(r)
		img.fill_rect(r.grow(3).intersection(Rect2i(Vector2i.ZERO,box.size)),Color("aea99b"))
		img.fill_rect(r.grow(1).intersection(Rect2i(Vector2i.ZERO,box.size)),Color("605f59"))
	for r:Rect2i in legs:
		for y in range(r.position.y,r.end.y,32):
			for x in range(r.position.x,r.end.x,32):
				img.blit_rect(asphalt,Rect2i(0,0,mini(32,r.end.x-x),mini(32,r.end.y-y)),Vector2i(x,y))
	for index in [0,2]:
		var r:Rect2i = legs[index]
		var cx := r.get_center().x
		img.fill_rect(Rect2i(r.position.x+3,9,r.size.x-6,2),Color("c9c2a8"))
		var axis:=Vector2i.DOWN if index==2 else Vector2i.UP
		for y in range(46,legs[1].position.y-14,78):
			_arrow(img,Vector2i(cx,y),axis)
		for y in [19,legs[1].position.y-14]:
			for x in [r.position.x+1,r.end.x-5]:
				img.fill_rect(Rect2i(x,y,4,10),Color("272a2a"))
				for i in range(1,10,2):
					img.fill_rect(Rect2i(x,y+i,4,1),Color("777976"))
	_arrow(img,legs[1].get_center(),Vector2i.RIGHT)
	return ImageTexture.create_from_image(img)
