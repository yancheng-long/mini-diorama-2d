class_name LightLayer2D
extends Node2D

# Ultra-low-cost additive 2D lighting layer (zero shadow-map overhead).

const GLOW_TEX := preload("res://assets/sprites/glow_soft.png")

var lights: Array[Dictionary] = []
var camera_rotation: float = 0.0


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _draw() -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	for l in lights:
		var col: Color = l.color
		var r: float = l.radius
		if col.a <= 0.005 or r <= 0.5:
			continue
		var pos: Vector2 = l.pos + up_dir * float(l.z)
		if bool(l.get("cone", false)):
			var length: float = float(l.get("length", 130.0))
			var near_w: float = float(l.get("near_w", 2.2))
			var far_w: float = float(l.get("far_w", 36.0))
			draw_set_transform(pos, l.rot, Vector2.ONE)
			# Outer soft volumetric beam cone
			var c_near := col
			var c_mid := Color(col.r, col.g, col.b, col.a * 0.35)
			var c_far := Color(col.r, col.g, col.b, 0.0)
			var mid_x := length * 0.48
			var mid_w := lerpf(near_w, far_w, 0.48)
			draw_polygon(
				PackedVector2Array([Vector2(0.0, -near_w), Vector2(mid_x, -mid_w), Vector2(mid_x, mid_w), Vector2(0.0, near_w)]),
				PackedColorArray([c_near, c_mid, c_mid, c_near])
			)
			draw_polygon(
				PackedVector2Array([Vector2(mid_x, -mid_w), Vector2(length, -far_w), Vector2(length, far_w), Vector2(mid_x, mid_w)]),
				PackedColorArray([c_mid, c_far, c_far, c_mid])
			)
			# Inner crisp bright core beam
			var core_near := Color(col.r, col.g, col.b, col.a * 0.85)
			var core_far := Color(col.r, col.g, col.b, 0.0)
			draw_polygon(
				PackedVector2Array([Vector2(0.0, -near_w * 0.55), Vector2(length * 0.72, -far_w * 0.44), Vector2(length * 0.72, far_w * 0.44), Vector2(0.0, near_w * 0.55)]),
				PackedColorArray([core_near, core_far, core_far, core_near])
			)
			continue
		draw_set_transform(pos, l.rot, l.scale)
		draw_texture_rect(GLOW_TEX, Rect2(-r, -r, r * 2.0, r * 2.0), false, col)
