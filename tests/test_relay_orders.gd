extends "res://tests/test_relay_works.gd"
## Exercise the alternate layout with the real project recipes and order services.
const Station:="building_4"

func start():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-production-%d"%Time.get_ticks_usec())
	assert(c.create_world(131).ok)
	await mounted()
	bind()
	assert(not inv.spawn(state,"scrap","warehouse",90).is_empty())

func bind():
	ui=shell.arena.management
	p=ui.inventory_panel
	state=c.state
	inv=c.services.inventory

func page():
	return ui.content.get_child(-1)

func visible_text(fragment:String)->bool:
	for label in ui.content.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text.contains(fragment):return true
	return false

func review(key:String):
	await frames(10)
	assert(ui.root_panel.visible and root.get_visible_rect().encloses(ui.root_panel.get_global_rect()))
	assert(not ui.scroll.get_h_scroll_bar().visible and not ui.scroll.get_v_scroll_bar().visible,key)
	await snapshot(key)

func fill():
	for i in 96:
		if inv.spawn(state,"muzzle_basic","warehouse").is_empty():break
	assert(inv.spawn(state,"muzzle_basic","warehouse").is_empty())

func pick(key:String):
	var view=page()
	var button:Button=view.choices[key]
	view.list.ensure_control_visible(button)
	await frames(3)
	assert(view.list.get_global_rect().has_point(center(button)),key)
	await press(button)
	assert(ui.selected_recipe==key,key)
	var recipe:Dictionary=view.recipes[key]
	assert(button.icon==Art.icon(recipe.output.keys()[0]))
	assert(view.submit.text=="制作 "+ui.definition_name(recipe.output.keys()[0]))
	assert(view.price.text.ends_with("储能 %d"%recipe.energy))
	assert(view.quantity.value==1)
	for code in recipe.cost:
		assert(view.inputs[code].text.begins_with("需 %d "%recipe.cost[code]))
	var unmet:bool=not recipe.get("requires",[]).is_empty() or not ui.missing_materials(recipe.cost).is_empty()
	assert(view.submit.disabled==unmet,key)

func run():
	await start()
	ui.inspect(Station)
	await frames(10)
	await choose("制作与订单")
	await review("idle")
	var all:Dictionary=page().choices
	assert(all.size()==33 and all.medical.text!=all.medical_needle.text)
	for key:String in all:await pick(key)
	assert(scrap()==90 and state.base.energy_store.energy==200)
	await review("last")
	await pick("rifle_advanced")
	await choose("＋")
	assert(page().quantity.value==2 and page().submit.disabled)
	assert(visible_text("缺 2") and visible_text("仓储技术"))
	await review("locked")
	await pick("medical")
	await choose("＋")
	await choose("＋")
	assert(page().quantity.value==3 and page().price.text.ends_with("15"))
	await choose("制作 医疗针")
	assert(state.base.buildings[Station].order.remaining==3 and scrap()==84 and state.base.energy_store.energy==185)
	assert(page().submit.disabled)
	await review("paid")
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	assert(state.base.buildings[Station].order.remaining==3 and scrap()==84 and state.base.energy_store.energy==185)
	var saved:=state.duplicate(true)
	state.base.energy_store.energy=state.base.energy_store.capacity
	ui.show_production(Station)
	await frames(10)
	assert(action("取消订单").disabled and visible_text("储能空间不足"))
	state.base.energy_store.energy=185.
	assert(inv.consume(state,"scrap",scrap(),"warehouse"))
	fill()
	assert(c.services.production.settle(state,"preview:packed"))
	assert(state.base.buildings[Station].order.produced==0)
	ui.show_production(Station)
	await review("packed")
	assert(visible_text("满仓暂停") and action("取消订单").disabled)
	await press(action("取消订单"))
	assert(state.base.buildings[Station].order.remaining==3 and state.base.energy_store.energy==185)
	InventoryService.commit(state,saved)
	assert(c.to_dusk().ok)
	assert(state.base.buildings[Station].order.produced==1 and state.base.energy_store.energy==215)
	assert(inv.count(state,"medical_needle","warehouse")==1)
	damage("workstation",100)
	assert(c.services.production.settle(state,"preview:ruins"))
	ui.show_production(Station)
	await review("ruin")
	assert(visible_text("废墟暂停") and state.base.buildings[Station].order.produced==1)
	await choose("返回设施")
	await choose("维修 / 原位重建")
	assert(scrap()==74)
	assert(c.services.production.settle(state,"preview:rebuilt"))
	await choose("制作与订单")
	await review("resume")
	assert(state.base.buildings[Station].order.remaining==1 and inv.count(state,"medical_needle","warehouse")==2)
	await choose("取消订单")
	assert(not state.base.buildings[Station].has("order") and scrap()==76 and state.base.energy_store.energy==220)
	await choose("查看已产成品")
	assert(p.visible and p.external_container=="warehouse")
	var count:=inv.count(state,"medical_needle","bag")
	var needle:Dictionary=p.visible_items("warehouse")[0]
	assert(needle.definition_id=="medical_needle")
	await click_at(item(needle.id),true)
	await frames(6)
	assert(inv.count(state,"medical_needle","bag")==count+2 and inv.count(state,"medical_needle","warehouse")==0)
	await dismiss()
	await frames(8)
	assert(ui.selected_recipe=="medical" and page().submit.disabled==false)
	await pick("medical_needle")
	await choose("制作 医疗针")
	assert(state.base.buildings[Station].order.recipe=="medical_needle" and scrap()==73 and state.base.energy_store.energy==217)
	await choose("取消订单")
	assert(scrap()==76 and state.base.energy_store.energy==220)
	print("RELAY_ORDERS_PASS 33 recipes, payment, save, capacity, ruin, rebuild, refund, pickup ",root.size)
	shell.request_exit()
