extends "res://tests/test_relay_workbench.gd"
const Quote=preload("res://scripts/relay/work_quote.gd")
const Legacy=preload("res://scripts/art/fortress_art.gd")

func gun_order(key:String,materials:int,energy:int,compare:String):
	var shop:WorkstationService=c.services.workstation
	var definition:Dictionary=inv.definitions[key]
	for stock in c.services.trade.config.stock:assert(stock.item!=key and stock.item!=key+"_plan")
	var blueprint:String=inv.spawn(state,key+"_plan","warehouse").id
	assert(not c.services.trade.transact(state,[blueprint],[],"warehouse",true).ok)
	var before:=WorldState.encode(state)
	assert(not shop.craft(state,Station,key,1) and not c.services.production.order(state,Station,key,1))
	assert(WorldState.encode(state)==before)
	ui.inspect(Station)
	await frames(10)
	await choose("制作与订单")
	await pick(key)
	assert(page().submit.disabled and visible_text(definition.source) and visible_text(definition.benefit))
	await review(key+"-locked")
	await choose("返回设施")
	await choose("装备工坊")
	await inspect_item("研究图纸",blueprint)
	assert(page().quote.ok and page().quote.output==key)
	await review(key+"-paper")
	await choose("确认研究")
	assert(state.base.technology.has(key) and not state.items.has(blueprint))
	var trial:=state.duplicate(true)
	var copy:String=inv.spawn(trial,key+"_plan","warehouse").id
	assert(not shop.modify(trial,Station,copy,"study") and trial.items.has(copy))
	await choose("返回设施")
	await choose("制作与订单")
	await pick(key)
	assert(not page().submit.disabled and visible_text("已学会制作"))
	var old:int=scrap()
	var charge:float=state.base.energy_store.energy
	await review(key+"-ready")
	await choose("制作 "+definition.name)
	assert(scrap()==old-materials and state.base.energy_store.energy==charge-energy)
	assert(state.base.buildings[Station].order.recipe==key)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	shop=c.services.workstation
	assert(state.base.technology.has(key) and c.services.production.settle(state,"guns_"+key))
	assert(inv.count(state,key,"warehouse")==1 and not c.services.production.settle(state,"guns_"+key))
	var weapon:Dictionary
	for entry in inv.items_in(state,"warehouse"):
		if entry.definition_id==key:weapon=entry
	assert(weapon.capacity==60 and weapon.durability==100 and Quote.performance(weapon)==compare,str(weapon))
	var quick:String=inv.spawn(state,"quick_sight","warehouse").id
	ui.inspect(Station)
	await frames(10)
	await choose("装备工坊")
	await choose("装入插件")
	await choose_id(weapon.id)
	await choose_id(quick)
	assert(page().quote.ok and visible_text(compare))
	await review(key+"-fit")
	await choose("确认装入")
	assert(state.items[weapon.id].plugins.scope==quick)
	for code in ["tactical_launcher","focus_ring","capacitor_advanced"]:
		var part:String=inv.spawn(state,code,"warehouse").id
		assert(shop.modify(state,Station,weapon.id,"install",part))
	var restored:=WorldState.decode(WorldState.encode(state))
	assert(restored.items[weapon.id].capacity==80 and restored.items[weapon.id].plugins.size()==4)
	assert(restored.items[weapon.id].plugins.scope==quick)
	await choose("返回设施")
	await dismiss()
	await frames(6)
	print("LOCKED_STUDY_RELOAD_FOUR_SLOTS_PASS ",key," ",compare," ",scrap()," ",state.base.energy_store.energy)

func run():
	await start()
	assert(not inv.spawn(state,"catalyst","warehouse").is_empty())
	var images:=[]
	for key in ["arc","pulse","lance","arc_plan","pulse_plan","lance_plan"]:
		var pic=Art.icon(key).get_image()
		assert(pic.get_size()==Vector2i(40,40) and pic.get_used_rect().get_area()>=256)
		assert(Legacy.item_icon(key).get_image().get_data()==pic.get_data())
		assert(not images.has(pic.get_data()))
		images.append(pic.get_data())
	await gun_order("arc",14,24,"快敌 2 发　满电 6 发")
	assert(inv.count(state,"catalyst","warehouse")==0)
	await gun_order("pulse",12,22,"快敌 3 束　满电 10 组")
	assert(scrap()==64 and state.base.energy_store.energy==154)
	print("GUN_ORDERS_PASS ",root.get_visible_rect().size)
	shell.request_exit()
