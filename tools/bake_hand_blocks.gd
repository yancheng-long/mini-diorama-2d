extends SceneTree
## One-time extraction of complete editable floor drawings from the original
## apartment kit. Only this offline converter knows the source preset numbers.
## Do not run when editing a site. The game reads the checked-in drawings.
const P:=preload("res://scripts/slab_plan.gd")
const Book:=preload("res://scripts/hand/floor_book.gd")
const LIBRARY:="res://assets/plans/residential.tres"
const FORMS:={
	"walk":[{2:0,1:0},0,0,784],
	"court":[{2:2,1:1},1,1,391],
	"gallery":[{2:3},2,0,343],
	"gate":[{2:2},0,0,261],
	"step":[{2:0,1:1},2,1,733]
}

func _initialize() -> void:
	var book:=Book.new()
	var count:=0
	for key in FORMS:
		var a:Array=FORMS[key]
		var p:=P._assemble(a[3],key,Vector2.ZERO,7,a[0],7,true,false,a[1],a[2])
		var outline:=Rect2i(-28,-70,56,152)
		for side in a[0]: outline=outline.merge(P.wing_box(a[0][side],side))
		for uid:int in p.homes:
			var h:Dictionary=p.homes[uid]
			count+=1
			h.layout=P.Layout.new().make(p.wings[uid%100],h.seed,h.style,uid/100-1)
			h.table=h.layout.table
			h.erase("seed")
			# Restore loose furnishings before the resident condition layer.
			# A bare dwelling can always be refurnished from the source drawing.
		p.erase("seed")
		p.footprint=outline
		p.court=false
		book.plans[key]=p
	var status:=ResourceSaver.save(book,LIBRARY)
	assert(status==OK)
	print("PASS offline floor book ",book.plans.size()," stair sections, ",count," stable flats")
	quit()
