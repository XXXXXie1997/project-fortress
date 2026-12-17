extends "res://tests/test_relay_journal.gd"
## 真实出发按钮与实景提示。任务池固定以覆盖多图、跨图和不限区域的委托。
const Guide=preload("res://scripts/relay/objective_guide.gd")

func contains_line(fragment:String)->bool:
	for label in shell.rows.find_children("*","Label",true,false):
		if label.text.contains(fragment):return true
	return false

func choices(night:bool):
	await hotkey(KEY_F3 if night else KEY_F1)
	var district:Button=find_button(shell.rows,"城郊")
	var armory:Button=find_button(shell.rows,"支线")
	assert(district.text.contains("主线 调查中继记录") and district.text.contains("抄电表"))
	assert(not district.text.contains("签收单") and armory.text.contains("查签收单"))
	assert(not armory.text.contains("抄电表") and contains_line("任意地图"))
	assert(contains_line("早晚各多发") and contains_line("有任务已做完"))
	assert(root.get_visible_rect().grow(1).encloses(shell.panel.get_global_rect()))
	await snapshot("night" if night else "day")
	if night:
		await press(armory)
		await frames(12)
		assert(contains_line("查签收单"))
		assert(root.get_visible_rect().grow(1).encloses(shell.panel.get_global_rect()))
		await snapshot("confirm")
	else:
		await press(find_button(shell.rows,"取消"))
		await frames(12)

func check_capacity():
	var load_view=preload("res://scripts/relay/departure_load.gd")
	var config:Dictionary=shell.arena.config
	var original:=state.duplicate(true)
	var baseline:=WorldState.encode(state)
	var normal:Dictionary=load_view.measure(state,inv,config)
	assert(normal.space=="空 17 格   ·   余 28 kg" and normal.speed==0 and not normal.full)
	assert(WorldState.encode(state)==baseline)
	# 负重用尽与没有空格是两种不同情况。堆叠物只按占地计格。
	assert(not inv.spawn(state,"scrap","bag",140).is_empty())
	var heavy:Dictionary=load_view.measure(state,inv,config)
	assert(heavy.full and heavy.space.contains("空 10 格") and heavy.space.contains("已满载"))
	assert(heavy.speed==roundi((1.-shell.arena.player.encumbrance().speed_factor)*100))
	await hotkey(KEY_F1)
	assert(contains_line("已满载") and contains_line("移速 -"))
	await snapshot("limit")
	await hotkey(KEY_ESCAPE)
	InventoryService.commit(state,original.duplicate(true))
	assert(inv.unequip(state,"backpack",true).ok)
	assert(state.player.equipment.backpack.is_empty())
	assert(load_view.measure(state,inv,config).space=="没有空格   ·   余 8.5 kg")
	shell.arena.player.slot=2
	await hotkey(KEY_F1)
	assert(contains_line("没带背包") and contains_line("没有空格"))
	assert(root.get_visible_rect().grow(1).encloses(shell.panel.get_global_rect()))
	await snapshot("without")
	await hotkey(KEY_ESCAPE)
	shell.arena.player.slot=1
	InventoryService.commit(state,original)
	await frames(5)

func run():
	await start()
	await check_capacity()
	jobs=c.services.quests
	assert(jobs.accept(state,"main_1",true).ok)
	var defs:=["daily_meter","daily_freight","daily_water","daily_kill","daily_scrap"]
	state.quests.offers.clear()
	for n in defs.size():
		var key:="daily:1:%d"%n
		state.quests.offers[key]=defs[n]
		assert(jobs.accept(state,key,true).ok)
	var baseline:=WorldState.encode(state)
	var plan:=Guide.collect(state,jobs.config.definitions)
	assert(plan.size()==6 and not Guide.summary(plan,"suburbs").contains("废料"))
	assert(Guide.summary(plan,"").contains("感染者"))
	assert(WorldState.encode(state)==baseline)
	var sample:Dictionary=state.duplicate(true)
	assert(not c.services.building.build(sample,"generator",[6,6],Rect2i(0,0,24,18)).is_empty())
	assert(shell.power_tip(sample).is_empty())
	sample.day+=3
	assert(Guide.collect(sample,jobs.config.definitions).size()==1)
	await choices(false)
	await hotkey(KEY_F2)
	await frames(30)
	assert(c.state.phase=="dusk")
	await choices(true)
	print("RELAY_GUIDANCE_PASS ",root.size)
	shell.request_exit()
