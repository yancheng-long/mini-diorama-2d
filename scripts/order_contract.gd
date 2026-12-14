extends RefCounted

# The ticket SKU survives the same ID-only transfers as other inventory items.
# One issuer, one ticket type, one settlement per world.
enum Phase { OFFER, DELIVERY, REWARD, DONE }

var ticket: String
var issuer: String
var vendor_name: String
var needs: Dictionary
var gold: int
var reward: String
var phase := Phase.OFFER


func _init(slip: String) -> void:
	ticket = slip
	var spec: Dictionary = ItemCatalog.spec(ticket)
	issuer = String(spec["issuer"])
	vendor_name = String(spec["issuer_name"])
	needs = spec["order_needs"].duplicate()
	gold = int(spec.get("order_gold", 0))
	reward = String(spec.get("order_reward", ""))
	assert(not issuer.is_empty() and not needs.is_empty())
	assert((gold > 0) != (not reward.is_empty()))
	for id in needs:
		assert(int(needs[id]) > 0 and not ItemCatalog.spec(id).is_empty())


func is_pickup() -> bool:
	return phase == Phase.OFFER or phase == Phase.REWARD


func is_complete() -> bool:
	return phase == Phase.DONE


func action_label() -> String:
	match phase:
		Phase.OFFER: return "领取订单"
		Phase.DELIVERY: return "交付订单"
		Phase.REWARD: return "领取奖励"
		_: return "已完成"


func pickup_id() -> String:
	if phase == Phase.OFFER:
		return ticket
	return reward if phase == Phase.REWARD else ""


static func quantities(items: Array) -> Dictionary:
	var counts := {}
	for it in items:
		var id := String(it.get("id", ""))
		var count := int(it.get("count", 1))
		if id.is_empty() or count <= 0:
			return {"invalid": 1}
		counts[id] = int(counts.get(id, 0)) + count
	return counts


func evaluate(vendor_id: String, basket: Array, taken: Array) -> Dictionary:
	var message := ""
	var counts := quantities(basket)
	if vendor_id != issuer or is_complete():
		message = "订单不属于这位商人或已经完成"
	elif is_pickup():
		var received := quantities(taken)
		if not basket.is_empty() or received.size() != 1 or received.get(pickup_id(), 0) != 1:
			message = "将订单拖入背包即可接单" if phase == Phase.OFFER else "将奖励拖入背包即可领取"
	elif not taken.is_empty():
		message = "请放回不属于本单的物品"
	elif counts.get(ticket, 0) != 1:
		message = "请放入这位商人签发的订单原件"
	else:
		for id in counts:
			if id != ticket and not needs.has(id):
				message = "请取回清单外的物品"
				break
		if message.is_empty():
			for id in needs:
				if counts.get(id, 0) != needs[id]:
					message = "请按清单放入准确数量"
					break
	var ready: bool = message.is_empty()
	var payout: int = gold if ready and phase == Phase.DELIVERY else 0
	return {"rule_met": ready, "rule_text": action_label() if ready else message,
		"raw_total": payout, "payout": payout, "cost": 0, "discount": 0,
		"bonus_delta": 0, "counts": counts}


func confirm(vendor_id: String, basket: Array, taken: Array) -> bool:
	if not evaluate(vendor_id, basket, taken).rule_met:
		return false
	match phase:
		Phase.OFFER: phase = Phase.DELIVERY
		Phase.DELIVERY: phase = Phase.DONE if reward.is_empty() else Phase.REWARD
		Phase.REWARD: phase = Phase.DONE
		_: return false
	return true
