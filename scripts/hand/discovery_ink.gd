extends CanvasGroup
## One shared alpha mask for the whole room, below the existing rarity hover.
## Empty when the map changes or all envelopes finish. No viewport readback.
var brush:=Node2D.new()
var marks:Array[Dictionary]=[]


func _init() -> void:
	z_index=2
	fit_margin=4.
	clear_margin=4.
	material=ShaderMaterial.new()
	material.shader=preload("res://shaders/discovery_edge.gdshader")
	brush.material=ShaderMaterial.new()
	brush.material.shader=preload("res://shaders/discovery_mask.gdshader")
	brush.draw.connect(_paint)
	add_child(brush)
	hide()


func submit(items:Array[Dictionary]) -> void:
	if items.is_empty() and marks.is_empty(): return
	marks=items
	visible=not marks.is_empty()
	brush.queue_redraw()


func _paint() -> void:
	var renderer:StackRenderer2D=get_parent()
	var up:=Vector2.UP.rotated(renderer.camera_rotation)
	# A note on a cabinet needs its own contour even when its entire
	# projection lies inside the cabinet. Paint supports first, then loose goods.
	for rank in 3:
		for mark in marks:
			var layer:=2 if mark.kind=="loot" else (1 if mark.kind=="ambient" else 0)
			if layer!=rank: continue
			var tint:Color=mark.color
			tint.a=(64.*rank+roundf(tint.a*63.))/255.
			StackRenderer2D.draw_silhouette(brush,mark.stack,up,renderer.layer_spacing,tint)
