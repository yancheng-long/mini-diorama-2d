extends SceneTree

# Objects stay inside the existing furniture footprints. Each row replaces
# one object, including everything resting on it, in a single draw item.
const V := preload("res://tools/lane_voxels.gd")
const Flats := preload("res://tools/lane_flats.gd")
const Plan := preload("res://scripts/slab_plan.gd")
const PAPER := Color("e2d8b7")
const TAPE := Color("d1b779")
const LEATHER := Color("86513b")
const INK := Color("374344")
const SAGE := Color("77826a")
const RUST := Color("a05739")
const BLUE := Color("527780")
var v := V.new(36,36,32,12)


func _box(x: int, y: int, z: int, w: int, h: int, height: int) -> void:
	v.band(Rect2i(x,y,w,h),z,z+height,Color("a67d50"))
	v.b(x+w/2,y,1,h,z+height-1,z+height,TAPE)
	v.b(x+1,y+1,2,2,z+height-1,z+height,PAPER)


func _stack(x: int, y: int, z: int, count: int) -> void:
	for i in count:
		v.b(x+i%2,y,5,6,z+i*2,z+i*2+1,PAPER)
		v.b(x+i%2,y,5,6,z+i*2+1,z+i*2+2,[RUST,BLUE,SAGE,LEATHER][i%4])


func _studio(family: int) -> void:
	v.row = family
	var wood: Color = Flats.OAK[[1,2,2,0,1,0][family]]
	if family == 3:
		Flats._furnish(v,{"furniture":{"cot":Rect2i(3,3,15,27)}},0)
		# Patchwork quilt, a soft toy against the pillow.
		for j in 3:
			for i in 3:
				v.b(5+4*i,16+4*j,3,3,11,12,[RUST,BLUE,TAPE][(i+j)%3])
		v.band(Rect2i(11,10,4,4),11,15,LEATHER)
		for x in [11,14]:
			v.dot(x,10,15,TAPE)
			v.dot(x,12,15,INK)
		return
	if family == 5:
		v.band(Rect2i(3,3,15,27),2,3,Color("716352"))
		_box(4,4,3,12,10,10)
		_box(5,16,3,11,12,8)
		_box(6,5,13,8,7,6)
		return
	# Long work surface with open lower storage.
	for x in [3,16]:
		for y in [3,28]:
			v.b(x,y,2,2,2,12,wood.darkened(.25))
	v.band(Rect2i(3,3,15,27),4,6,wood)
	v.band(Rect2i(3,3,15,27),11,13,wood)
	match family:
		0:
			v.b(4,4,13,25,13,14,INK)
			for x in [7,13]:
				for y in [7,15,23]:
					v.band(Rect2i(x-2,y-2,5,5),14,18,RUST)
					v.b(x-1,y-1,3,3,18,19,LEATHER)
					v.foliage(x,y,20+(y+x)%3,3,SAGE)
		1:
			for i in 4:
				v.band(Rect2i(4,4+3*i,13,3),13,16,[BLUE,RUST,SAGE,TAPE][i])
				v.b(9,4+3*i,2,3,15,16,PAPER)
			v.b(4,17,13,11,13,14,BLUE)
			for i in 6:
				v.b(5+i,18+i,7,1,14,15,PAPER)
			v.b(5,26,10,1,14,15,TAPE)
		2:
			v.b(4,4,13,15,13,14,PAPER)
			v.b(5,5,11,8,14,15,BLUE)
			v.b(5,12,11,5,14,15,SAGE)
			v.b(8,11,5,4,15,16,PAPER)
			v.b(7,10,7,2,16,17,RUST)
			for i in 4:
				v.band(Rect2i(5+i*3,21,2,3),13,16,[RUST,BLUE,SAGE,TAPE][i])
			v.b(5,26,10,1,13,14,INK)
		4:
			for i in 3:
				for j in 2:
					_stack(4+j*7,4+i*8,13,2+(i+j*2)%4)
			v.band(Rect2i(4,4,13,23),6,10,SAGE)


func _traces(state: int) -> void:
	v.row = 6+state
	var box := Rect2i(3,3,14,9)
	Flats._furnish(v,{"furniture":{"tea":box}},state)
	v.box(box,8,20,Color.TRANSPARENT)
	match state:
		0: # A folded street map and a chipped mug.
			v.b(4,4,8,6,8,9,PAPER)
			v.b(7,4,1,6,9,10,SAGE)
			v.b(5,7,6,1,9,10,RUST)
			v.band(Rect2i(13,5,3,3),8,12,BLUE)
			v.dot(14,6,11,INK)
		1: # An abandoned packing list beside a tied parcel.
			_box(4,4,8,7,7,5)
			v.b(12,5,4,5,8,9,PAPER)
			v.b(13,6,2,1,9,10,INK)
		2: # Broken frame with the picture torn out.
			v.rim(Rect2i(4,4,7,6),8,9,INK)
			v.b(10,7,4,3,8,9,PAPER)
			for i in 4:
				v.dot(11+i,5+i%2,8,Color("abc3ba"))
	v.row = 9+state
	var bed := Rect2i(3,3,22,28)
	Flats._furnish(v,{"furniture":{"bed":bed}},state)
	if state == 0:
		v.band(Rect2i(5,23,18,5),11,13,SAGE)
		v.b(6,24,16,1,13,14,TAPE)
	elif state == 1:
		# Half-packed suitcase with folded clothes.
		v.band(Rect2i(7,14,14,11),12,15,LEATHER)
		v.b(8,15,12,9,15,16,INK)
		v.b(9,16,5,7,16,18,SAGE)
		v.b(15,16,4,7,16,18,PAPER)
		v.b(11,25,6,1,13,14,TAPE)
	else:
		v.box(bed.grow(-1),9,13,Color.TRANSPARENT)
		v.b(4,5,8,5,9,11,PAPER)
		for i in 5:
			v.band(Rect2i(4+2*i,16+i*2,11,3),9,11+i%3,BLUE.lightened(i*.04))


func _initialize() -> void:
	for family in Plan.FAMILIES.size():
		_studio(family)
	for state in 3:
		_traces(state)
	v.save("households")
	print("PASS household furniture")
	quit()
