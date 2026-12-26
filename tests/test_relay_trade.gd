extends "res://tests/test_relay_orders.gd"

const Market := "building_5"

func lot(id:String):
	var view = page()
	var button:Button = view.rows[id].button
	var list:ScrollContainer = view.lists[view.catalogue[id].selling]
	list.ensure_control_visible(button)
	await frames(3)
	assert(list.get_global_rect().has_point(center(button)))
	await press(button)

func audit(key:String):
	await review(key)
	for offer:Dictionary in page().rows.values():
		var button:Button = offer.button
		if not button.visible: continue
		var inner:Control = button.get_child(0)
		assert(inner.size.x <= button.size.x + 1 and inner.size.y <= button.size.y + 1, button.accessibility_name + str([inner.size, button.size]))
		assert(inner.find_children("*","TextureRect",true,false)[0].texture.atlas == Art.Sheet)

func run():
	await start()
	var trade:TradeService = c.services.trade
	state.trade.day = 0
	assert(trade.refresh(state, 3))
	var stack:String = inv.items_in(state, "warehouse")[0].id
	var stock:String = inv.items_in(state, "shop")[0].id
	var mine:String = state.player.equipment.weapon_1
	state.items[mine].energy = 23
	state.items[mine].durability = 69
	ui.inspect(Market)
	await frames(9)
	await choose("进入双篮交易")
	assert(page().submit.disabled)
	await audit("empty")
	await lot(mine)
	await lot(stock)
	assert(ui.sell_basket == [mine] and ui.buy_basket == [stock])
	await audit("swap")
	await choose("清空两篮")
	assert(page().submit.disabled)
	await lot(stack)
	assert(page().quote.lost == 100 and page().quote.net == 800 and page().quote.after == 1000)
	await choose("核对风险")
	await audit("loss")
	await choose("取消确认")
	assert(not page().confirming and scrap() == 90)
	await choose("核对风险")
	state.base.energy_store.energy = 210
	await choose("确认成交")
	assert(scrap() == 90 and state.base.energy_store.energy == 210 and not page().confirming)
	state.base.energy_store.energy = 200
	await visit()
	await lot(stack)
	await choose("核对风险")
	await choose("确认成交")
	assert(scrap() == 0 and state.base.energy_store.energy == 1000)
	await audit("buyback")
	await lot(stack)
	assert(page().quote.expense == 900)
	await choose("统一成交")
	assert(scrap() == 90 and state.base.energy_store.energy == 100)
	await stale_and_gear(mine)
	await storage_and_refresh(stock)
	await overfull()
	print("RELAY_TRADE_PASS loss cancel stale save gear mixed battery unique fallback ground shrink ruin ", root.size)
	shell.request_exit()

func visit():
	ui.show_trade()
	await frames(10)
	assert(ui.content.get_meta("relay_activity") == "trade")

func stale_and_gear(mine:String):
	var trade:TradeService = c.services.trade
	var mod_ids := {}
	for key in ["scope_advanced", "muzzle_advanced", "capacitor_advanced", "tactical_launcher_advanced"]:
		var part:String = inv.spawn(state, key, "warehouse").id
		assert(c.services.workstation.modify(state, Station, mine, "install", part))
		mod_ids[inv.definitions[key].slot] = part
	state.items[mine].quality = 2
	await visit()
	var high:String = inv.items_in(state, "shop").filter(func(i):return i.definition_id == "trade_blade")[0].id
	var passive:String=inv.definitions.trade_blade.benefit
	assert(visible_text(passive) and page().rows[high].button.accessibility_name.contains(passive))
	await lot(high)
	await audit("blade")
	assert(page().submit.disabled and visible_text("储能还差"))
	await lot(high)
	assert(ui.buy_basket.is_empty())
	await lot(mine)
	await press(page().filters[true])
	assert(page().filters[true].button_pressed and not page().rows[state.player.equipment.backpack].button.visible)
	await audit("gear")
	assert(not ui.message.visible)
	var offer:int = trade.price(state, mine, true)
	assert(page().quote.income == offer and visible_text("下挂发射器Ⅱ"))
	state.items[mine].energy = 22
	await choose("统一成交")
	assert(state.items[mine].container_id == "equipment" and state.base.energy_store.energy == 100 and ui.sell_basket.is_empty())
	assert(ui.message.text.contains("重新核对"))
	await lot(mine)
	await choose("统一成交")
	assert(state.items[mine].container_id == "buyback" and state.base.energy_store.energy == 100 + offer)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	await visit()
	await lot(mine)
	assert(page().quote.expense == offer and ui.target == "warehouse")
	await audit("receipt")
	await choose("统一成交")
	var returned:Dictionary = state.items[mine]
	assert(returned.container_id == "warehouse" and returned.plugins == mod_ids)
	assert(returned.energy == 22 and returned.durability == 69 and returned.quality == 2)
	assert(state.base.energy_store.energy == 100 and state.player.equipment.weapon_1 == "")

func storage_and_refresh(stock:String):
	var trade:TradeService = c.services.trade
	var cell:String = inv.items_in(state, "bag").filter(func(i):return i.definition_id == "battery_basic")[0].id
	var charge:float = state.items[cell].energy
	var cost:int = trade.purchase_price(state, stock)
	var payment:int = trade.price(state, cell, true)
	var start_energy:float = state.base.energy_store.energy
	await lot(cell)
	await lot(stock)
	await choose("优先送至")
	assert(ui.target == "bag" and page().quote.moves[stock] == "bag")
	await audit("mixed")
	await choose("统一成交")
	assert(state.items[cell].container_id == "buyback" and state.items[cell].energy == charge)
	assert(state.items[stock].container_id == "bag" and state.base.energy_store.energy == start_energy + payment - cost)
	await lot(cell)
	await choose("优先送至")
	assert(page().quote.net == -payment and page().quote.after == start_energy - cost + charge)
	assert(visible_text("电池入库另存入"))
	await choose("统一成交")
	assert(state.items[cell].energy == 0 and state.base.energy_store.energy == start_energy - cost + charge)
	var unique:String = state.unique_items.nightvision
	assert(inv.spawn(state, "nightvision", "bag").is_empty())
	await lot(unique)
	await choose("统一成交")
	assert(state.items[unique].container_id == "warehouse" and state.unique_items.nightvision == unique)
	await lot(unique)
	await choose("统一成交")
	assert(state.items[unique].container_id == "buyback" and inv.spawn(state, "nightvision", "bag").is_empty())
	assert(not trade.refresh(state, 3))
	state.day += 1
	assert(trade.refresh(state, 3) and not state.items.has(unique))
	assert(state.unique_items.nightvision != unique and state.trade.buyback_prices.is_empty())
	assert(inv.count(state, "nightvision", "shop") == 1)

func overfull():
	var pack:String = state.player.equipment.backpack
	var cargo:String = inv.spawn(state, "muzzle_basic", "bag").id
	assert(inv.relocate(state, cargo, Vector2i(5, 2), false))
	var stock:String = state.unique_items.nightvision
	var old_energy:float = state.base.energy_store.energy
	fill()
	await visit()
	await lot(stock)
	assert(page().quote.moves[stock] == "bag" and page().quote.fallback)
	await audit("fallback")
	for i in 32:
		if inv.spawn(state, "muzzle_basic", "bag").is_empty(): break
	await visit()
	await lot(stock)
	assert(page().quote.moves[stock] == "ground")
	await lot(pack)
	assert(page().quote.risk and page().quote.moves[cargo] == "ground")
	assert(page().quote.moves[stock] == "ground" and visible_text("地面箱"))
	await choose("核对风险")
	await audit("overflow")
	root.focus_exited.emit()
	await frames(4)
	root.focus_entered.emit()
	assert(not page().confirming and state.player.equipment.backpack == pack)
	await choose("核对风险")
	await choose("取消确认")
	assert(state.items[cargo].container_id == "bag" and state.base.energy_store.energy == old_energy)
	await choose("核对风险")
	var expected:float = page().quote.after
	await choose("确认成交")
	assert(state.player.equipment.backpack == "" and state.containers.bag.width == 3)
	assert(state.items[stock].container_id == "ground" and state.items[cargo].container_id == "ground")
	assert(state.unique_items.nightvision == stock and state.base.energy_store.energy == expected)
	assert(ui.message.text.contains("地面箱"))
	await choose("关闭")
	shell.show_base_containers()
	await frames(12)
	await press(find_button(shell.rows, "基地地面箱"))
	await frames(12)
	assert(p.visible and p.remote_location() == "ground" and p.presentation.loose_cells.has(stock))
	await snapshot("ground")
	await dismiss()
	damage("trade", 100)
	await visit()
	await lot(pack)
	assert(page().submit.disabled and visible_text("贸易站已损毁"))
	await choose("返回设施")
	assert(ui.content.has_meta("relay_detail"))
