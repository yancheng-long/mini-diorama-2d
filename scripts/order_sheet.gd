extends RefCounted

# Only inspect the loose contents of the backpack. Never use hotbar/equipment totals.
static func select_goods(needs: Dictionary, pouch: Array) -> Array[Dictionary]:
	var remaining := needs.duplicate()
	var selected: Array[Dictionary] = []
	for index in pouch.size():
		var it: Dictionary = pouch[index]
		var id := String(it.get("id", ""))
		if not remaining.has(id):
			continue
		var amount := mini(int(remaining[id]), int(it.get("count", 1)))
		if amount <= 0:
			continue
		selected.append({"item": it, "amount": amount, "index": index})
		remaining[id] -= amount
		if remaining[id] == 0:
			remaining.erase(id)
		if remaining.is_empty():
			return selected
	selected.clear()
	return selected
