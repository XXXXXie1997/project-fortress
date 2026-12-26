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
	var unmet:bool=not ui.missing_materials(recipe.cost).is_empty() or state.base.energy_store.energy<recipe.energy
	for tech in recipe.get("requires",[]):
		if not state.base.get("technology",{}).has(tech):unmet=true
	assert(view.submit.disabled==unmet,key)

func check_calendar():
	var plan=preload("res://scripts/relay/production_time.gd")
	var day:={"day":7,"phase":"morning"}
	assert(plan.order(day,2,2)=="最快今天黄昏做完")
	assert(plan.order(day,3,2)=="最快明早做完")
	assert(plan.order(day,7,2)=="最快第9天清晨做完")
	day.phase="dusk"
	assert(plan.order(day,2,2)=="最快明早做完")
	assert(plan.order(day,4,2)=="最快明天黄昏做完")
	assert(plan.order(day,5,2)=="最快第9天清晨做完")
	assert(plan.order(day,99,1)=="最快第57天清晨做完")
	print("CALENDAR_PASS")

func run():
	check_calendar()
	await start()
	ui.inspect(Station)
	await frames(10)
	await choose("制作与订单")
	await review("idle")
	var all:Dictionary=page().choices
	assert(all.size()==41 and all.has_all(["arc","pulse","lance","rattle","focus_ring","quick_sight","light_stick","glue_flask"]) and all.medical.text!=all.medical_needle.text)
	for key:String in all:await pick(key)
	assert(scrap()==90 and state.base.energy_store.energy==200)
	await review("last")
	await pick("rifle_advanced")
	await choose("＋")
	assert(page().quantity.value==2 and page().submit.disabled)
	assert(visible_text("缺 2") and visible_text("仓储技术"))
	await review("locked")
	await pick("medical")
	page().quantity.value=99
	await review("large")
	assert(page().submit.disabled and page().duration.text.contains("最快第50天黄昏做完"))
	page().quantity.value=1
	await choose("＋")
	await choose("＋")
	assert(page().quantity.value==3 and page().price.text.ends_with("15"))
	assert(page().duration.text.contains("最快明天黄昏做完"))
	await choose("制作 医疗针")
	assert(state.base.buildings[Station].order.remaining==3 and scrap()==84 and state.base.energy_store.energy==185)
	assert(page().submit.disabled)
	await review("paid")
	assert(visible_text("最快明天黄昏做完"))
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	assert(state.base.buildings[Station].order.remaining==3 and scrap()==84 and state.base.energy_store.energy==185)
	ui.inspect(Station)
	await review("facility")
	assert(visible_text("最快明天黄昏做完"))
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
	assert(visible_text("仓库放不下，腾出空间才能继续") and action("取消订单").disabled)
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
	assert(not visible_text("最快"))
	assert(visible_text("工作站坏了，修好后继续做") and state.base.buildings[Station].order.produced==1)
	await choose("返回设施")
	await choose("维修 / 原位重建")
	assert(scrap()==74 and visible_text("最快明天黄昏做完"))
	assert(c.services.production.settle(state,"preview:rebuilt"))
	await choose("制作与订单")
	await review("resume")
	assert(visible_text("最快明早做完"))
	assert(state.base.buildings[Station].order.remaining==1 and inv.count(state,"medical_needle","warehouse")==2)
	await choose("取消订单")
	assert(not state.base.buildings[Station].has("order") and scrap()==76 and state.base.energy_store.energy==220)
	await choose("查看仓库成品")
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
	print("RELAY_ORDERS_PASS 41 recipes, payment, save, capacity, ruin, rebuild, refund, pickup ",root.size)
	shell.request_exit()
