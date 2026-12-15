extends SceneTree

const Bundle = preload("res://scripts/game/session/service_bundle.gd")
var services := Bundle.create()
var inv: InventoryService = services.inventory
var trade: TradeService = services.trade

func fresh() -> Dictionary:
	return Bundle.fresh(services, 1234).state

func _initialize() -> void:
	separate_receipts()
	large_lots()
	legacy_merges()
	legacy_split()
	print("PASS trade lots, original prices, legacy merged and split receipts")
	quit()

func separate_receipts() -> void:
	var s := fresh()
	var start: float = s.base.energy_store.energy
	var a: String = inv.spawn(s, "scrap", "bag", 2).id
	var b: String = inv.spawn(s, "scrap", "warehouse", 3).id
	assert(trade.transact(s, [a, b], [], "warehouse").ok)
	s = WorldState.decode(WorldState.encode(s))
	assert(s.items[a].quantity == 2 and s.items[b].quantity == 3)
	assert(s.base.energy_store.energy == start + 50)
	var ratio: float = trade.config.sell_ratio
	trade.config.sell_ratio = 0.75
	assert(trade.purchase_price(s, b) == 30 and trade.purchase_price(s, a) == 20)
	assert(trade.transact(s, [], [b], "warehouse").ok)
	assert(s.base.energy_store.energy == start + 20 and s.trade.buyback_prices.size() == 1)
	var before := WorldState.encode(s)
	assert(not trade.transact(s, [], [b], "bag").ok and WorldState.encode(s) == before)
	assert(trade.transact(s, [], [a], "warehouse").ok)
	assert(inv.count(s, "scrap", "warehouse") == 5 and s.items[b].quantity == 5)
	assert(s.base.energy_store.energy == start and s.trade.buyback_prices.is_empty())
	trade.config.sell_ratio = ratio

func large_lots() -> void:
	var s := fresh()
	var id: String = inv.spawn(s, "scrap", "warehouse", 90).id
	var before := WorldState.encode(s)
	var preview := trade.transact(s, [id], [], "warehouse")
	assert(preview.confirmation_required and preview.lost_energy == 100 and preview.actual_net == 800)
	assert(before == WorldState.encode(s))
	assert(trade.transact(s, [id], [], "warehouse", true).ok)
	s = WorldState.decode(WorldState.encode(s))
	assert(inv.items_in(s, "buyback").size() == 1 and s.items[id].quantity == 90)
	assert(trade.purchase_price(s, id) == 900)
	assert(trade.transact(s, [], [id], "warehouse").storage_delta == -900)
	assert(s.base.energy_store.energy == 100 and inv.count(s, "scrap", "warehouse") == 90)
	var meds: String = inv.spawn(s, "medical_needle", "warehouse", 25).id
	s.items[meds].quality = 2
	var initial := inv.count(s, "medical_needle", "bag")
	assert(trade.transact(s, [meds], [], "bag").ok and s.items[meds].quantity == 25)
	assert(trade.transact(s, [], [meds], "bag").ok)
	assert(inv.count(s, "medical_needle", "bag") == initial + 25)
	var returned := 0
	for lot: Dictionary in inv.items_in(s, "bag"):
		if lot.definition_id == "medical_needle" and lot.quality == 2:
			assert(lot.quantity <= 5)
			returned += lot.quantity
	assert(returned == 25)

func legacy_merges() -> void:
	for count in [3, 15]:
		var s := fresh()
		var a: String = inv.spawn(s, "scrap", "bag", count).id
		var b: String = inv.spawn(s, "scrap", "warehouse", count).id
		assert(trade.transact(s, [a, b], [], "warehouse").ok)
		# Reproduce the two ways old bag packing changed already-priced buyback items.
		if count == 3:
			s.items[a].quantity = 6
			s.items.erase(b)
		else:
			s.items[a].quantity = 20
			s.items[b].quantity = 10
		s = WorldState.decode(WorldState.encode(s))
		var before := WorldState.encode(s)
		var cost := trade.purchase_price(s, a)
		assert(cost == int(s.items[a].quantity) * 10)
		assert(not trade.transact(s, [], [a, a], "warehouse").ok and before == WorldState.encode(s))
		assert(trade.transact(s, [], [a], "warehouse").storage_delta == -cost)
		if count == 15:
			assert(s.trade.buyback_prices[b] == 100)
			assert(trade.transact(s, [], [b], "warehouse").storage_delta == -100)
		assert(s.trade.buyback_prices.is_empty() and s.base.energy_store.energy == 200)
		assert(inv.count(s, "scrap", "warehouse") == count * 2)

func legacy_split() -> void:
	var s := fresh()
	var a: String = inv.spawn(s, "scrap", "warehouse", 90).id
	assert(trade.transact(s, [a], [], "warehouse", true).ok)
	s.items[a].quantity = 10
	var extra := []
	for i in 4: extra.append(inv.spawn(s, "scrap", "buyback", 20).id)
	s = WorldState.decode(WorldState.encode(s))
	var before := WorldState.encode(s)
	assert(trade.purchase_price(s, a) == 100)
	for id in extra: assert(trade.purchase_price(s, id) == 200)
	assert(before == WorldState.encode(s))
	assert(trade.transact(s, [], extra, "warehouse").storage_delta == -800)
	assert(trade.transact(s, [], [a], "warehouse").storage_delta == -100)
	assert(inv.count(s, "scrap", "warehouse") == 90 and s.trade.buyback_prices.is_empty())
