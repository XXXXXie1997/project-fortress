extends "res://tests/test_relay_workbench.gd"
## Exercise locked previews, successful extraction and the same physical part
## through the selector, the fitted weapon, the warehouse and a new order.
func run():
	await start()
	ui.inspect(Station)
	await frames(10)
	await choose("制作与订单")
	for id in ["focus_ring","quick_sight","light_stick","glue_flask"]:
		await pick(id)
		var def:Dictionary=inv.definitions[id]
		assert(visible_text(def.benefit),id)
		if def.has("source"):
			assert(page().submit.disabled and visible_text(def.source))
		await review(id)
	await choose("返回设施")
	await dismiss()
	await frames(8)
	assert(c.depart("armory","entrance").ok)
	shell.queue_mount()
	await mounted()
	state=c.state
	var trip:ExplorationService=c.services.exploration
	var id:="calibration_case"
	var box:Dictionary=trip.box(state,id)
	var ring:String=inv.items_in(state,box.container_id)[0].id
	assert(trip.open_search(state,id))
	trip.tick_search(state,1.)
	assert(trip.pickup(state,id,ring))
	assert(not state.base.get("technology",{}).has("focus_ring"))
	assert(c.finish_exploration(false,[],"escape").ok)
	shell.queue_mount()
	await mounted()
	bind()
	assert(state.phase=="dusk" and state.base.technology.focus_ring and state.items[ring].container_id=="bag")
	assert(shell.phase_note.text.contains("聚束环"),shell.phase_note.text)
	await snapshot("return")
	var active:String=state.player.equipment.weapon_1
	ui.inspect(Station)
	await frames(10)
	await choose("装备工坊")
	await choose("装入插件")
	await choose_id(active)
	await choose_id(ring)
	assert(page().quote.ok and visible_text(inv.definitions.focus_ring.benefit))
	await review("bench")
	await choose("确认装入")
	assert(state.items[active].plugins.muzzle==ring and state.items[ring].container_id=="plugin")
	await choose("卸下插件")
	await choose_id(active)
	await choose("选择 聚束环")
	await choose("确认卸下")
	assert(state.items[ring].container_id=="warehouse")
	await choose("返回设施")
	await choose("制作与订单")
	var view=page()
	var button:Button=view.choices.focus_ring
	view.list.ensure_control_visible(button)
	await frames(4)
	await press(button)
	assert(not view.submit.disabled and button.text.contains("刚学会"))
	await review("learned")
	var balance:float=state.base.energy_store.energy
	var materials:int=scrap()
	await choose("制作 聚束环")
	assert(state.base.buildings[Station].order.recipe=="focus_ring" and scrap()==materials-8 and state.base.energy_store.energy==balance-16.)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	assert(state.base.technology.focus_ring and state.items[ring].container_id=="warehouse")
	assert(c.services.production.settle(state,"kit_order") and inv.count(state,"focus_ring","warehouse")==2)
	print("KIT_SHOP_EXTRACT_PREVIEW_INSTALL_UNLOAD_ORDER_RELOAD_PASS")
	shell.request_exit()
