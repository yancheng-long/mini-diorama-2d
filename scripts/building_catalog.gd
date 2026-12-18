extends RefCounted

const Finishes := preload("res://scripts/street_finishes.gd")


# Keep the approved envelopes and door anchors. Cycle through distinct
# finishes for neighbouring sites, including the original local stock.
static func frontage(kind:String, store:WorldChunkStore, slot:int, mid_floors:=2, finish:="") -> Dictionary:
	var spec:Dictionary = FRONTAGES[kind]
	if spec.glass or finish==kind:
		return spec
	var options:Array = Finishes.FRONTS[kind]
	var index := 0
	if finish!="":
		index=options.find_custom(func(s): return s.style==finish)
		assert(index>=0,"未登记立面 "+finish)
	else:
		var first := store.building_seed(Vector2i.ZERO, "street/frontage/"+kind)
		index=(first+slot) % (options.size()+1)
	if index == options.size():
		return spec
	var result := spec.duplicate()
	result.merge(options[index], true)
	# Same loading convention as shell_texture. Only the chosen strips
	# live with the building. No resource I/O during drawing or turning.
	if mid_floors<2:
		result.erase("upper")
	for layer in ["base","mid","upper","roof"]:
		if result.has(layer):
			result[layer] = load(result[layer])
	return result


## Stable indices are shared by the voxel baker, plan, renderer and lens.
## Side 0 allows both wings. Year and grade rank eligible forms.
const SHELL_NAMES := ["shell%d","module%d","inset_shift%d","inset%d"]


static func shell_texture(profile: int, variant: int) -> Texture2D:
	if variant == 0:
		return PARTS[profile].shell
	var name: String = SHELL_NAMES[variant] % profile
	return load("res://assets/sprites/lane_" + name + ".png")


const PARTS := [
	{"side":0, "roof":0, "year":1985, "grade":0, "size":Vector2i(112,110),
		"shell":preload("res://assets/sprites/lane_shell0.png"),
		"base":preload("res://assets/sprites/lane_base0.png")},
	{"side":1, "roof":1, "year":1995, "grade":1, "size":Vector2i(102,138),
		"shell":preload("res://assets/sprites/lane_shell1.png"),
		"base":preload("res://assets/sprites/lane_base1.png")},
	{"side":2, "roof":1, "year":1995, "grade":1, "size":Vector2i(106,122),
		"shell":preload("res://assets/sprites/lane_shell2.png"),
		"base":preload("res://assets/sprites/lane_base2.png")},
	{"side":2, "roof":2, "year":2010, "grade":2, "size":Vector2i(200,114),
		"shell":preload("res://assets/sprites/lane_shell3.png"),
		"base":preload("res://assets/sprites/lane_base3.png")},
]

const ROOFS := [
	{"box":Rect2i(-140,-70,280,140), "tex":preload("res://assets/sprites/lane_roof.png")},
	{"box":Rect2i(-146,-70,292,144), "tex":preload("res://assets/sprites/lane_garden_roof.png")},
	{"box":Rect2i(-28,-70,256,144), "tex":preload("res://assets/sprites/lane_loft_roof.png")},
]

## Locked street buildings share the same assembly and prop registration.
const FRONTAGES := {
	"villa": {
		"base":preload("res://assets/sprites/bldg_yj_villa_1f.png"),
		"mid":preload("res://assets/sprites/bldg_yj_villa_mid.png"),
		"roof":preload("res://assets/sprites/bldg_yj_villa_roof.png"),
		"slices":28, "size":Vector2(106,86), "offset":Vector2(0,-5),
		"door":Vector2(0,38), "glass":false,
	},
	"shophouse": {
		"base":preload("res://assets/sprites/bldg_yj_shop_1f.png"),
		"mid":preload("res://assets/sprites/bldg_yj_shop_mid.png"),
		"roof":preload("res://assets/sprites/bldg_yj_shop_roof_gable.png"),
		"slices":26, "size":Vector2(112,82), "offset":Vector2(0,-5),
		"door":Vector2(-1,36), "glass":false,
	},
	"lobby_glass": {
		"base":preload("res://assets/sprites/bldg_yj_lobby_1f.png"),
		"mid":preload("res://assets/sprites/bldg_yj_lobby_mid.png"),
		"roof":preload("res://assets/sprites/bldg_yj_lobby_roof.png"),
		"slices":18, "size":Vector2(116,92), "offset":Vector2(0,-3),
		"door":Vector2(0,42), "glass":true,
	},
}
