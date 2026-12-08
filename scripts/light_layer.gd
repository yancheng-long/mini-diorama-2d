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
		draw_set_transform(pos, l.rot, l.scale)
		draw_texture_rect(GLOW_TEX, Rect2(-r, -r, r * 2.0, r * 2.0), false, col)
