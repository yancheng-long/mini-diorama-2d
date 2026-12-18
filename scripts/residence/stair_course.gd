extends RefCounted

## Every edge is a flight between two landings. The same endpoints drive
## walking elevation, tread direction and the cut plane over the stairs.
const WIDTH:=18.
const RUN:=32.


static func _edge(a:Vector2,b:Vector2) -> Dictionary:
	var direction:=(b-a).normalized()
	var mid:=(a+b)*.5
	var size:=direction.abs()*RUN+direction.orthogonal().abs()*WIDTH
	return {"a":a,"b":b,"axis":direction,"area":Rect2(mid-size*.5,size)}


static func make(kind:String,x:int,y:int) -> Dictionary:
	assert(kind in ["return","corner"])
	var corner:=kind=="corner"
	var half:=35 if corner else 23
	var base:=Vector2(x,y)
	var west:=-24 if corner else -11
	var left:=base+Vector2(west,51)
	var head:=base+Vector2(west,19)
	var landing:=[Rect2(base+Vector2(-half+2,0),Vector2(20 if corner else 42,19))]
	var bottom:=[Rect2(base+Vector2(-half+2,51),Vector2(20 if corner else 42,17))]
	var even:=bottom.duplicate()
	var out:=_edge(base+Vector2(11,19),base+Vector2(11,51))
	if corner:
		out=_edge(base+Vector2(-16,10),base+Vector2(16,10))
		even=[Rect2(base+Vector2(16,1),Vector2(17,67)),Rect2(base+Vector2(-33,51),Vector2(66,17))]
		landing.append(Rect2(base+Vector2(-17,1),Vector2(1,18)))
	var entry:=base+Vector2(west,70)
	var roof:=base+Vector2(west,0)
	return {"corner":corner,"base":base,"box":Rect2(base-Vector2(half,0),Vector2(half*2,70)),
		"entry":entry,"roof":roof,"edges":[_edge(left,head),out],"upper":landing,
		"lower":even,"bottom":bottom,"street":Rect2(entry-Vector2(9,4),Vector2(18,10))}


static func edge_at(course:Dictionary,p:Vector2,stage:int,top:int) -> int:
	for index in [stage,stage-1]:
		if index<0 or index>=top: continue
		if course.edges[index%2].area.has_point(p): return index
	return -1


static func next_stage(course:Dictionary,p:Vector2,stage:int,top:int) -> int:
	# A two-unit band on the landing side of each seam catches movement in
	# either direction. A player never crosses a floor by moving sideways.
	for i in [stage,stage-1]:
		if i<0 or i>=top: continue
		var e:Dictionary=course.edges[i%2]
		var d:Vector2=p-e.a
		if absf(d.dot(e.axis.orthogonal()))>WIDTH*.5: continue
		var s:=d.dot(e.axis)
		if i==stage and s>=RUN and s<RUN+7.: return stage+1
		if i<stage and s<=0. and s> -7.: return stage-1
	return stage


static func elevation(course:Dictionary,p:Vector2,stage:int,top:int) -> float:
	var i:=edge_at(course,p,stage,top)
	if i<0: return stage
	var e:Dictionary=course.edges[i%2]
	return i+clampf((p-Vector2(e.a)).dot(e.axis)/RUN,0.,1.)


static func walkable(course:Dictionary,p:Vector2,stage:int,top:int) -> bool:
	if stage==0 and course.street.has_point(p): return true
	var pads:Array=course.upper if stage%2 else (course.bottom if not stage else course.lower)
	for pad:Rect2 in pads:
		if pad.has_point(p): return true
	var i:=edge_at(course,p,stage,top)
	if i<0: return false
	var edge:Dictionary=course.edges[i%2]
	return absf((p-Vector2(edge.a)).dot(edge.axis.orthogonal()))<=7.
