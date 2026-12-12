class_name EquipmentSystem
extends RefCounted

## Single source of truth for the 8-slot wearable clothing & accessory system.
## Currently purely cosmetic, with `get_combined_effects()` reserved for future gameplay stats.

const SLOTS := [
	"hat",       # 1. 帽子
	"head_acc",  # 2. 头部装饰
	"top",       # 3. 上衣
	"gloves",    # 4. 手套
	"backpack",  # 5. 背包 (替代原戒指槽位)
	"pants",     # 6. 裤子
	"shoes",     # 7. 鞋子
	"underwear", # 8. 内衣
]

const SLOT_LABELS := {
	"hat": "帽子",
	"head_acc": "头饰",
	"top": "上衣",
	"gloves": "手套",
	"backpack": "背包",
	"pants": "裤子",
	"shoes": "鞋子",
	"underwear": "内衣",
}

const LEFT_SLOTS := ["hat", "head_acc", "top", "underwear"]
const RIGHT_SLOTS := ["gloves", "backpack", "pants", "shoes"]

const SKIN_TONE := Color(0.84, 0.65, 0.52)

var worn: Dictionary = {}  # slot_id -> item Dictionary (or absent when empty)
var _cached_tex: Texture2D = null
var _cached_base: Texture2D = null
var _tex_cache: Dictionary = {}  # "base_id|hat|top|pants|shoes" -> ImageTexture
var _dirty: bool = true


func _init() -> void:
	for s: String in SLOTS:
		worn[s] = {}


func load_defaults() -> void:
	worn["hat"] = _make_worn_item("cap_black")
	worn["top"] = _make_worn_item("shirt_red")
	worn["pants"] = _make_worn_item("pants_denim")
	worn["shoes"] = _make_worn_item("shoes_sneaker")
	worn["backpack"] = _make_worn_item("backpack_olive")


static func _make_worn_item(item_id: String) -> Dictionary:
	var sp := ItemCatalog.spec(item_id)
	if sp.is_empty():
		return {}
	return {
		"id": item_id,
		"name": String(sp.get("name", item_id)),
		"tex": ItemCatalog.world_tex(item_id),
		"slices": ItemCatalog.world_slices(item_id),
		"hd_tex": ItemCatalog.hd_tex(item_id),
		"hd_slices": ItemCatalog.hd_slices(item_id, 9),
		"count": 1,
		"rot": 0.0,
		"vrot": 0.0,
		"vel": Vector2.ZERO,
		"pos": Vector2.ZERO,
		"sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0,
		"lift_z": 0.0,
	}


static func slot_for_item(item_id: String) -> String:
	return String(ItemCatalog.spec(item_id).get("equip_slot", ""))


static func is_wearable(item_id: String) -> bool:
	return slot_for_item(item_id) in SLOTS


func get_item(slot: String) -> Dictionary:
	var it = worn.get(slot, {})
	return it if (it is Dictionary and not it.is_empty()) else {}


func has_item(slot: String) -> bool:
	return not get_item(slot).is_empty()


## Equips `new_item` into `slot` and returns any previously worn item (or `{}`).
func equip(slot: String, new_item: Dictionary) -> Dictionary:
	if not (slot in SLOTS):
		return {}
	var prev := get_item(slot)
	worn[slot] = new_item.duplicate(true)
	_dirty = true
	return prev


## Removes and returns the item in `slot` (or `{}` if already empty).
func unequip(slot: String) -> Dictionary:
	var prev := get_item(slot)
	if slot in SLOTS:
		worn[slot] = {}
		_dirty = true
	return prev


## Zero-per-frame-cost dynamic outfit compositor!
## Rebuilds a single 24-slice ImageTexture ONLY when worn clothes actually change.
## Updates BOTH the top-down world player AND the bottom-left full-body portrait in lockstep!
func get_composite_tex(base_tex: Texture2D) -> Texture2D:
	if base_tex == null:
		return null
	if not _dirty and _cached_tex != null and _cached_base == base_tex:
		return _cached_tex
	var has_hat := has_item("hat")
	var has_top := has_item("top")
	var has_pants := has_item("pants")
	var has_shoes := has_item("shoes")
	var cache_key := "%d|%s|%s|%s|%s" % [
		base_tex.get_instance_id(),
		String(get_item("hat").get("id", "")),
		String(get_item("top").get("id", "")),
		String(get_item("pants").get("id", "")),
		String(get_item("shoes").get("id", "")),
	]
	if _tex_cache.has(cache_key):
		_cached_base = base_tex
		_cached_tex = _tex_cache[cache_key]
		_dirty = false
		return _cached_tex
	var src := base_tex.get_image()
	if src == null or src.is_empty():
		return base_tex
	var img := src.duplicate() as Image
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var tw := img.get_width()
	var th := img.get_height()
	var slices := 24
	var rows := 15
	var sw := int(tw / slices)
	var sh := int(th / rows)
	var hat_c := wear_color("hat", Color("241c18"))
	var top_c := wear_color("top", SKIN_TONE)
	var pants_c := wear_color("pants", SKIN_TONE)
	var shoe_c := wear_color("shoes", SKIN_TONE)
	var hair_c := Color("241c18")

	# Direct PackedByteArray mutation (much faster than 51,840 get_pixel/set_pixel calls!)
	var data := img.get_data()
	var row_stride := tw * 4
	for r in rows:
		var ry0 := r * sh
		for s in slices:
			var is_shoe := (s <= 2)
			var is_pants := (s > 2 and s <= 10)
			var is_top := (s > 10 and s <= 18)
			var is_hat := (s >= 21)
			if not (is_shoe or is_pants or is_top or is_hat):
				continue
			var sx0 := s * sw
			for y in sh:
				var base_off := (ry0 + y) * row_stride + sx0 * 4
				for x in sw:
					var o := base_off + x * 4
					var a := data[o + 3]
					if a < 13:
						continue
					var pr := float(data[o]) / 255.0
					var pg := float(data[o + 1]) / 255.0
					var pb := float(data[o + 2]) / 255.0
					var is_skin := (pr > 0.62 and pg > 0.42 and pg < 0.78 and pb < 0.66 and (pr - pb) > 0.14)
					if not is_shoe and is_skin:
						continue
					var lum := clampf((pr * 0.299 + pg * 0.587 + pb * 0.114) / 0.42, 0.55, 1.38)
					var tc: Color
					if is_shoe:
						tc = shoe_c if has_shoes else SKIN_TONE
						lum *= 0.92 if not has_shoes else 1.0
					elif is_pants:
						tc = pants_c if has_pants else SKIN_TONE
					elif is_top:
						tc = top_c if has_top else SKIN_TONE
					else:
						tc = hat_c if has_hat else hair_c
					data[o] = clampi(int(tc.r * lum * 255.0), 0, 255)
					data[o + 1] = clampi(int(tc.g * lum * 255.0), 0, 255)
					data[o + 2] = clampi(int(tc.b * lum * 255.0), 0, 255)
	var out_img := Image.create_from_data(tw, th, false, Image.FORMAT_RGBA8, data)
	_cached_base = base_tex
	_cached_tex = ImageTexture.create_from_image(out_img)
	_tex_cache[cache_key] = _cached_tex
	_dirty = false
	return _cached_tex


static func _is_skin_px(c: Color) -> bool:
	return c.r > 0.62 and c.g > 0.42 and c.g < 0.78 and c.b < 0.66 and (c.r - c.b) > 0.14


## Returns the color of the garment in `slot`, or plain skin tone if bare!
func wear_color(slot: String, fallback: Color = SKIN_TONE) -> Color:
	var it := get_item(slot)
	if it.is_empty():
		return fallback
	var sp := ItemCatalog.spec(String(it.id))
	return sp.get("wear_color", fallback)


## Reserved gameplay effect hook — returns `{}` until clothing stats are enabled.
func get_combined_effects() -> Dictionary:
	var totals: Dictionary = {}
	for s: String in SLOTS:
		var it := get_item(s)
		if it.is_empty():
			continue
		var fx: Dictionary = ItemCatalog.spec(String(it.id)).get("equip_effects", {})
		for k: String in fx.keys():
			totals[k] = float(totals.get(k, 0.0)) + float(fx[k])
	return totals
