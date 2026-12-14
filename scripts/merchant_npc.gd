class_name MerchantNpc
extends NpcBase

## Reusable single-rule Merchant NPC subclass extending NpcBase.
## - Lives inside the Convenience Store.
## - Enforces ONE single trade rule (bonus OR penalty) + hard Deep-Space-Pawnshop max_budget cap!
## - One-time trade per merchant (`has_traded` flips true only on confirmed Deal; Cancel allows retrying).

enum TradeMode {
	BUY,   # Existing buyer: player puts items in suitcase, merchant pays gold
	SELL,  # New seller: merchant stocks same-tag items, player pays gold to buy
}

enum TradeRule {
	NONE,
	MIN_ITEMS_BONUS,     # e.g. >= 5 items -> +20% total
	ALL_UNIQUE_TAGS,     # all staged items have distinct primary tags -> +pct
	ALL_SAME_TAG,        # all staged items share the same primary tag -> +pct
	FORBID_TAG_PENALTY,  # containing `forbid_tag` -> -pct penalty
}

var mode: TradeMode = TradeMode.BUY
var trade_rule: TradeRule = TradeRule.MIN_ITEMS_BONUS
var rule_param: int = 5
var rule_pct: float = 0.20
var want_tag: String = "材料"
var forbid_tag: String = ""
var max_budget: int = 7
var stock_items: Array[String] = []
var price_mul: float = 1.0
var discount_pct: float = 0.20
var has_traded: bool = false
# Authoritative until claimed. The visible basket borrows this array after landing.
var rewards: Array[Dictionary] = []
var is_trading: bool = false
var is_waving_player: bool = false
const OrderContract = preload("res://scripts/order_contract.gd")
var order: OrderContract = null


func _init() -> void:
	id = "shop_merchant"
	display_name = "商人"
	outfit_idx = 4
	tex = WorldData.TEX_OUTFITS[outfit_idx]
	height_scale = 0.98
	body_scale = 1.0
	radius = 4.5
	max_hp = 8
	hp = 8
	courage = 0.72
	walk_speed = 24.0
	run_speed = 50.0
	immune_to_player = true

	# Steady shopkeeper: reacts to zombies & hides, never randomly shoots or runs wild
	can_move = true
	can_run = false
	can_startle = true
	can_hide = true
	can_interact = true
	can_search = false
	can_shoot = false
	can_die = true

	# Anchor safely on verified open walkable floor inside Convenience Store interior
	home_rect = Rect2(WorldData.SHOP_POS + Vector2(-32.0, -15.0), Vector2(64.0, 22.0))
	pos = WorldData.SHOP_POS + Vector2(-12.0, -2.0)
	hide_spot = WorldData.SHOP_POS + Vector2(20.0, -11.0)
	angle = PI * 0.5


static func make_order_vendor(ticket: String, offset: Vector2, outfit: int) -> MerchantNpc:
	var m := MerchantNpc.new()
	m.order = OrderContract.new(ticket)
	m.id = m.order.issuer
	m.display_name = m.order.vendor_name
	m.outfit_idx = outfit
	m.tex = WorldData.TEX_OUTFITS[outfit]
	m.pos = WorldData.SHOP_POS + offset
	m.home_rect = Rect2(m.pos - Vector2(4, 3), Vector2(8, 6))
	m.hide_spot = m.pos
	m.can_die = false
	m.sync_order_stock()
	return m


func prepare_rewards(gold: int) -> void:
	assert(rewards.is_empty())
	var ids: Array[String] = []
	if order != null and order.phase == order.Phase.REWARD:
		ids.append(order.reward)
	for value in [5, 3, 1]:
		while gold >= value:
			ids.append("gold_nugget_%d" % value)
			gold -= value
	for i in ids.size():
		var columns := mini(4, ids.size())
		var offset := Vector2((i % columns - (columns - 1) * 0.5) * 45, (floori(i / 4.0) - floori((ids.size()-1) / 4.0) * 0.5) * 38)
		rewards.append({"id": ids[i], "count": 1, "pos": offset, "vel": Vector2.ZERO,
			"rot": (i % 3 - 1) * 0.16, "vrot": 0.0, "lift": 0.0, "z_order": i + 1})
	if not rewards.is_empty():
		has_traded = false


func finish_collection() -> void:
	if not rewards.is_empty():
		return
	if order != null and order.phase == order.Phase.REWARD:
		order.confirm(id, [], [{"id": order.reward}])
	has_traded = true


func sync_order_stock() -> void:
	if order == null:
		return
	stock_items.clear()
	mode = TradeMode.BUY
	if order.is_pickup():
		mode = TradeMode.SELL
		stock_items.append(order.pickup_id())
	has_traded = order.is_complete() and rewards.is_empty()
	want_tag = order.action_label()


static func make_seller() -> MerchantNpc:
	var s := MerchantNpc.new()
	s.id = "shop_seller"
	s.display_name = "杂货商"
	s.mode = TradeMode.SELL
	s.outfit_idx = 2
	s.tex = WorldData.TEX_OUTFITS[s.outfit_idx]
	s.want_tag = "材料"
	s.stock_items = ["scrap", "sponge", "pcb"]
	s.price_mul = 1.0
	s.discount_pct = 0.20
	s.pos = WorldData.SHOP_POS + Vector2(20.0, -11.0)
	s.hide_spot = WorldData.SHOP_POS + Vector2(-12.0, -2.0)
	s.home_rect = Rect2(WorldData.SHOP_POS + Vector2(4.0, -17.0), Vector2(30.0, 12.0))
	s.angle = PI
	return s


func evaluate_cart(taken_items: Array, remaining_count: int) -> Dictionary:
	var raw_total := 0
	for raw in taken_items:
		if not (raw is Dictionary):
			continue
		var iid := String(raw.get("id", ""))
		raw_total += maxi(1, int(round(float(ItemCatalog.spec(iid).get("base_value", 0)) * price_mul)))
	var buy_all := (not taken_items.is_empty()) and (remaining_count <= 0)
	var disc := int(round(float(raw_total) * discount_pct)) if buy_all else 0
	var cost := maxi(0, raw_total - disc)
	return {
		"raw_total": raw_total,
		"rule_met": buy_all,
		"bonus_delta": -disc,
		"discount": disc,
		"payout": -cost,
		"cost": cost,
		"rule_text": "全买给你便宜点",
	}


func get_rule_label() -> String:
	if mode == TradeMode.SELL:
		return "全买给你便宜点"
	match trade_rule:
		TradeRule.MIN_ITEMS_BONUS:
			return "最好是 %d 件以上" % rule_param
		TradeRule.ALL_UNIQUE_TAGS:
			return "最好每件标签各不相同"
		TradeRule.ALL_SAME_TAG:
			return "最好属于同一品类"
		TradeRule.FORBID_TAG_PENALTY:
			return "最好不含【%s】" % forbid_tag
		_:
			return "无附加要求"


func evaluate_offer(items: Array) -> Dictionary:
	var raw_total := 0
	var primary_tags: Array[String] = []
	var has_forbidden := false
	for raw in items:
		if not (raw is Dictionary):
			continue
		var iid := String(raw.get("id", ""))
		var sp := ItemCatalog.spec(iid)
		raw_total += int(sp.get("base_value", 0))
		var tgs: Array = sp.get("tags", [])
		if not tgs.is_empty():
			primary_tags.append(String(tgs[0]))
		if not forbid_tag.is_empty():
			for tg in tgs:
				if String(tg) == forbid_tag:
					has_forbidden = true

	var rule_met := false
	var is_penalty := (trade_rule == TradeRule.FORBID_TAG_PENALTY)
	var bonus_potential := int(round(float(raw_total) * rule_pct))
	var delta := 0

	if not items.is_empty():
		match trade_rule:
			TradeRule.MIN_ITEMS_BONUS:
				rule_met = (items.size() >= rule_param)
				delta = bonus_potential if rule_met else 0
			TradeRule.ALL_UNIQUE_TAGS:
				var uniq := {}
				for tg in primary_tags:
					uniq[tg] = true
				rule_met = (primary_tags.size() == items.size() and uniq.size() == items.size())
				delta = bonus_potential if rule_met else 0
			TradeRule.ALL_SAME_TAG:
				if primary_tags.size() == items.size() and not primary_tags.is_empty():
					var first := primary_tags[0]
					rule_met = true
					for tg in primary_tags:
						if tg != first:
							rule_met = false
							break
				delta = bonus_potential if rule_met else 0
			TradeRule.FORBID_TAG_PENALTY:
				rule_met = not has_forbidden
				delta = 0 if rule_met else -bonus_potential
			_:
				rule_met = true
				delta = 0

	var uncapped := maxi(0, raw_total + delta)
	var payout := mini(max_budget, uncapped)
	var capped := (uncapped > max_budget)
	# Amount lost due to NOT meeting the bonus (or triggering the penalty)
	var missed_bonus := 0
	if not items.is_empty() and not rule_met and trade_rule != TradeRule.NONE:
		missed_bonus = bonus_potential

	return {
		"raw_total": raw_total,
		"rule_met": rule_met,
		"is_penalty": is_penalty,
		"bonus_delta": delta,
		"uncapped_total": uncapped,
		"payout": payout,
		"capped": capped,
		"missed_bonus": missed_bonus,
		"rule_text": get_rule_label(),
	}


func to_draw_item() -> Dictionary:
	var d := super.to_draw_item()
	if alive and is_waving_player:
		d["row"] = 0
		d["upper_row"] = 13
	return d
