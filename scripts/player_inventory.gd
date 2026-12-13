extends RefCounted

# One item list, shared with the physical pouch. Belt and equipment remain
# owned by their existing slot systems. Held items retain their carry weight.
var items: Array[Dictionary] = []
var next_uid := 1


func restore_bag_contents(contents: Array) -> void:
	items.clear()
	for raw in contents:
		if raw is Dictionary:
			var it: Dictionary = raw.duplicate(true)
			next_uid += 1
			it["uid"] = next_uid
			items.append(it)


func used_capacity() -> int:
	var total := 0
	for it in items:
		total += ItemCatalog.effective_volume(String(it.id))
	return total


func total_weight_g(_hotbar: StackedHotbar, _dragging: Dictionary, equipment: EquipmentSystem) -> int:
	var total := 0
	for it in items:
		total += int(ItemCatalog.spec(String(it.id)).get("weight_g", 0))
	if not _dragging.is_empty() and String(_dragging.source) == "pouch":
		total += int(ItemCatalog.spec(String(_dragging.item.id)).get("weight_g", 0))
	if _hotbar != null:
		for sl in _hotbar.slots:
			var sid := String(sl.get("id", ""))
			if not sid.is_empty():
				total += int(ItemCatalog.spec(sid).get("weight_g", 0)) * maxi(1, int(sl.get("count", 1)))
	if not _dragging.is_empty() and String(_dragging.source) == "belt":
		var bid := String(_dragging.item.id)
		total += int(ItemCatalog.spec(bid).get("weight_g", 0)) * maxi(1, int(_dragging.get("orig_count", 1)))
	if equipment != null:
		for slot_id: String in EquipmentSystem.SLOTS:
			var wit: Dictionary = equipment.get_item(slot_id)
			if not wit.is_empty():
				total += int(ItemCatalog.spec(String(wit.id)).get("weight_g", 0))
	return total


func count_item_total(item_id: String, _hotbar: StackedHotbar) -> int:
	var total := 0
	if _hotbar != null:
		for sl in _hotbar.slots:
			if String(sl.id) == item_id:
				total += int(sl.count)
	for it in items:
		if String(it.id) == item_id:
			total += 1
	return total
