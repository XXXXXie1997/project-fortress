extends RefCounted
## One catalogue for the two lists. Preserve the selected instance, its source,
## contents and price so a stale click cannot sign off on a different offer.
const Location = {"warehouse":"仓库", "bag":"背包", "equipment":"已装备", "shop":"商店", "buyback":"当日回购", "ground":"地面箱"}
const Owned = ["warehouse", "equipment", "bag"]
const Stock = ["buyback", "shop"]

static func offers(ui:BaseManagementUI) -> Dictionary:
	var trade:TradeService = ui.services.trade
	var world := ui.state
	var prices := trade.buyback_quotes(world)
	var results := {}
	for item:Dictionary in world.items.values():
		if ui.services.inventory.definitions[item.definition_id].get("no_trade",false):continue
		var selling:bool = item.container_id in Owned
		if not selling and item.container_id not in Stock: continue
		var cost:int = prices[item.id] if prices.has(item.id) else trade.price(world, item.id, selling)
		var plugins := []
		for child in item.plugins.values(): plugins.append(world.items[child].duplicate(true))
		results[item.id] = {"item":item.duplicate(true), "selling":selling, "cost":cost, "plugins":plugins}
	return results

static func valid(ui:BaseManagementUI, catalogue:Dictionary) -> bool:
	if ui.sell_basket.is_empty() and ui.buy_basket.is_empty(): return true
	var latest := offers(ui)
	for id in ui.sell_basket + ui.buy_basket:
		if not latest.has(id) or latest[id] != catalogue.get(id): return false
		if latest[id].selling != (id in ui.sell_basket): return false
	return true

static func amount(value:float) -> String:
	return String.num(value, 2).trim_suffix(".0")

static func signed(value:float) -> String:
	return ("+" if value > 0 else "") + amount(value)

static func describe(ui:BaseManagementUI, station:String, catalogue:Dictionary) -> Dictionary:
	var world := ui.state
	var energy:Dictionary = world.base.energy_store
	var quote := {"ok":false, "income":0, "expense":0, "lost":0.0, "net":0.0,
		"before":energy.energy, "after":energy.energy, "limit":energy.capacity,
		"target":ui.target, "moves":{}, "risk":false, "fallback":false, "notice":""}
	for id in ui.sell_basket: quote.income += catalogue[id].cost
	for id in ui.buy_basket: quote.expense += catalogue[id].cost
	quote.net = quote.income - quote.expense
	if world.phase == "night" or world.base.get("combat", false):
		quote.notice = "夜间或战斗中暂停交易"
	elif world.base.buildings.get(station, {}).get("durability", 0) <= 0:
		quote.notice = "贸易站已损毁，请先维修"
	elif ui.sell_basket.is_empty() and ui.buy_basket.is_empty():
		quote.notice = "点击物品选入，再点一次撤回"
	elif energy.energy + quote.net < 0:
		quote.notice = "储能还差 " + amount(-energy.energy - quote.net)
	else:
		# Use the service on a disposable world, including battery transfer,
		# backpack removal and repacking. Never reserve goods in the live state.
		var trial := world.duplicate(true)
		var result:Dictionary = ui.services.trade.transact(trial, ui.sell_basket, ui.buy_basket, ui.target, true)
		if not result.ok:
			quote.notice = "商品或库存有变化，请重新选择"
			return quote
		quote.ok = true
		quote.net = result.actual_net
		quote.after = trial.base.energy_store.energy
		quote.lost = result.lost_energy
		quote.risk = result.lost_energy > 0 or not result.overflow.is_empty()
		for id in result.destinations:
			var move:Dictionary = result.destinations[id]
			quote.moves[id] = move.destination
			quote.fallback = quote.fallback or move.fallback
		for id in result.overflow:
			# A stack fully merged on deposit will no longer have its own ID.
			quote.moves[id] = trial.items.get(id, {}).get("container_id", "warehouse")
		var lines := PackedStringArray()
		if quote.lost > 0: lines.append("超出上限，将损失 " + amount(quote.lost) + " 储能")
		if not result.overflow.is_empty(): lines.append("卸下背包，需移出 %d 组" % result.overflow.size())
		var transfer:float = result.storage_delta - result.actual_net
		if not is_zero_approx(transfer): lines.append("电池入库另存入 " + amount(transfer))
		if not quote.moves.is_empty(): lines.append(delivery(quote))
		quote.notice = "\n".join(lines)
	return quote

static func delivery(quote:Dictionary) -> String:
	var totals := {}
	for destination in quote.moves.values(): totals[destination] = totals.get(destination, 0) + 1
	var parts := PackedStringArray()
	for key in ["bag", "warehouse", "ground"]:
		if totals.has(key): parts.append("%s %d" % [Location[key], totals[key]])
	return ("转送至  " if quote.fallback else "送至  ") + "  ·  ".join(parts)
