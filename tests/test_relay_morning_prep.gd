extends "res://tests/test_playtest.gd"
const Repairs=preload("res://scripts/relay/maintenance.gd")

func run():
	for code in ["P05A","P05B"]:
		shell=Runner.TrialSession.new()
		shell.tutorial_enabled=false
		root.add_child(shell)
		c=shell.coordinator
		assert(await Runner.launch(shell,code))
		state=c.state
		inv=c.services.inventory
		await frames(15)
		print(code," ",Repairs.quote(state).price," loot=",state.cycle.pending_loot)
		await snapshot(code)
		await inspect_report(code)
		if code=="P05A":
			assert(c.shutdown().ok)
			shell.audio_manager.shutdown_audio()
			shell.queue_free()
			await frames(9)
	print("MORNING_PREP_PASS ",root.size)
	shell.request_exit()

func inspect_report(code:String):
	var original:=Morning.current(state).duplicate(true)
	await check_layout(code)
	var after:=160 if code=="P05A" else 148
	assert(note("ShieldNote").contains("储电 %d　补满护盾用 100　补完剩 %d"%[after+100,after]))
	assert(note("ShieldNote").contains("F4"))
	var ui=shell.arena.management
	if code=="P05A":
		assert(note("RepairNote").contains("修完剩 11"))
		state.base.energy_store.energy-=41.
		await frames()
		assert(note("ShieldNote").contains("储电 219　补满护盾用 100　补完剩 119"))
		assert(Morning.current(state)==original)
		state.base.energy_store.energy+=41.
		await frames()
		await repair_one(original)
		var before:=Repairs.quote(state)
		var available:=stock()
		# 旧日战报的按钮不能在错误的时段执行，保存中也不切换页面。
		var view=preload("res://scripts/relay/morning_view.gd")
		view.open_repairs(shell,"night:old")
		assert(shell.panel.visible and not ui.root_panel.visible)
		shell.writing=true
		view.open_repairs(shell,original.id)
		shell.writing=false
		assert(shell.panel.visible and not ui.root_panel.visible)
		state.phase="dusk"
		view.open_loot(shell,original.id)
		state.phase="morning"
		assert(shell.rows.has_node("MorningSummary"))
		await press(find_button(shell.rows,"去维修"))
		await frames(10)
		assert(not shell.panel.visible and ui.root_panel.visible)
		assert(Repairs.quote(state)==before and stock()==available)
		await snapshot("repair")
		await press(find_button(ui.content,"一键修复"))
		await frames(10)
		assert(stock()==11 and Repairs.quote(state).damaged.is_empty())
		await hotkey(KEY_ESCAPE)
		assert(not ui.root_panel.visible)
		await reread("fixed")
		assert(find_button(shell.rows,"任务终端").text.contains("已修复"))
	assert(note("RepairNote")=="设施完好" and not find_button(shell.rows,"去维修"))
	assert(Morning.current(state)==original)
	var receipts:Dictionary=state.cycle.pending_loot.duplicate(true)
	var count:=stock()
	assert(find_button(shell.rows,"待领战利品").text.contains("含 2 废料"))
	await press(find_button(shell.rows,"待领战利品"))
	assert(shell.panel.visible and state.cycle.pending_loot==receipts and stock()==count)
	preload("res://scripts/relay/morning_view.gd").open_repairs(shell,original.id)
	assert(not ui.root_panel.visible)
	var receive:=find_button(shell.rows,"领取入库") as Button
	assert(receive!=null)
	await press(receive)
	await frames(9)
	assert(state.cycle.pending_loot.is_empty() and stock()==count+int(receipts[original.id].get("scrap",0)))
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_F4)
	assert(state.base.energy_store.energy==after and state.base.shield.energy==100)
	await reread(code+"-done")
	assert(not find_button(shell.rows,"待领战利品") and note("ShieldNote")=="护盾已满　基地还剩 %d 电"%after)
	assert(Morning.current(state)==original)
	if code=="P05A":
		await hotkey(KEY_ESCAPE)
		assert(c.shutdown().ok and c.restore().ok)
		await mounted()
		state=c.state
		assert(state.base.energy_store.energy==after and stock()==count+int(receipts[original.id].get("scrap",0)))
		assert(state.cycle.pending_loot.is_empty() and Morning.current(state)==original)
		await reread("restore")
		await check_rebuild(original)
		await cover_shortfall(original)
	else:
		await shortage()
	print("PREP_CASE_PASS ",code," after=",after," recorded=",original.morning_energy)

func check_rebuild(original:Dictionary):
	# 在测试存档读回后模拟再次损毁和材料耗尽。
	var id:String=original.damage[0].id
	var map=shell.arena.hud.navigator
	var ui=shell.arena.management
	await hotkey(KEY_ESCAPE)
	assert(inv.consume(state,"scrap",stock(),"warehouse"))
	state.base.buildings[id].durability=0
	await reread("empty")
	await press(find_button(shell.rows,"工作站"))
	await frames(8)
	assert(map.pinned_facility().durability==0)
	await snapshot("rebuild")
	await click_at(map.get_global_transform_with_canvas()*map.Inspect.get_center())
	await frames(9)
	assert(ui.selected_building==id and find_button(ui.content,"维修 / 原位重建").disabled)
	assert(stock()==0 and state.base.buildings[id].durability==0 and Morning.current(state)==original)
	await snapshot("blocked")
	print("REBUILD_BLOCKED_PASS")

func cover_shortfall(original:Dictionary):
	await hotkey(KEY_ESCAPE)
	var pending:Dictionary={"legacy:1:night:1":{"scrap":2},"night:1":{"scrap":4,"muzzle_basic":1}}
	state.cycle.pending_loot=pending.duplicate(true)
	shell.refresh_phase_controls()
	state.cycle.pending_loot["night:3"]={"scrap":4}
	await reread("covered")
	assert(find_button(shell.rows,"待领战利品").text.contains("可补齐") and stock()==0)
	await hotkey(KEY_ESCAPE)
	state.cycle.pending_loot.erase("night:3")
	await reread("partial")
	assert(find_button(shell.rows,"待领战利品").text.contains("领后还缺 4"))
	await hotkey(KEY_ESCAPE)
	assert(not inv.spawn(state,"scrap","bag",4).is_empty())
	for i in 96:
		if inv.spawn(state,"muzzle_basic","warehouse").is_empty():break
	var full:=state.duplicate(true)
	assert(not inv.spawn(full,"scrap","bag",6).is_empty())
	var view=preload("res://scripts/relay/morning_view.gd")
	assert(view.repair_note(full,c.services,Repairs.quote(full)).contains("先腾出仓库空间"))
	assert(inv.count(full,"scrap","bag")==10 and inv.count(full,"scrap","warehouse")==0)
	assert(inv.consume(state,"muzzle_basic",1,"warehouse"))
	var before:Dictionary=state.items.duplicate(true)
	await reread("tight")
	assert(find_button(shell.rows,"待领战利品").text.contains("仓库放不下"))
	assert(state.items==before and state.cycle.pending_loot==pending)
	await press(find_button(shell.rows,"待领战利品"))
	await frames(8)
	var page=shell.rows.get_child(1)
	var warnings:Array=page.list.find_children("*","Label",true,false).filter(func(label):return label.text.contains("仓库放不下"))
	assert(warnings.size()==1 and warnings[0].text.contains("废料 × 4"))
	await snapshot("mixed")
	await press(find_button(page.list.get_child(1),"领取入库"))
	await frames(6)
	assert(shell.status.text.contains("空间不足") and state.items==before and state.cycle.pending_loot==pending)
	await hotkey(KEY_ESCAPE)
	assert(inv.consume(state,"muzzle_basic",1,"warehouse"))
	await reread("enough")
	assert(find_button(shell.rows,"待领战利品").text.contains("加上背包够修"))
	assert(stock()==0 and state.cycle.pending_loot==pending)
	await press(find_button(shell.rows,"待领战利品"))
	await frames(8)
	await press(find_button(shell.rows,"领取入库"))
	await frames(8)
	assert(stock()==2 and state.cycle.pending_loot.size()==1)
	await press(find_button(shell.rows,"返回战报"))
	await check_layout("part-paid")
	assert(find_button(shell.rows,"待领战利品").text.contains("加上背包够修"))
	await press(find_button(shell.rows,"待领战利品"))
	await frames(8)
	await press(find_button(shell.rows,"领取入库"))
	await frames(8)
	await snapshot("return")
	await press(find_button(shell.rows,"返回战报"))
	await check_layout("paid")
	assert(stock()==6 and note("RepairNote").contains("先存入") and state.cycle.pending_loot.is_empty())
	await press(find_button(shell.rows,"去维修"))
	await frames(8)
	var ui=shell.arena.management
	await press(find_button(ui.content,"存入背包废料"))
	await frames(8)
	assert(stock()==10)
	await press(find_button(ui.content,"一键修复"))
	await frames(8)
	assert(stock()==0 and Repairs.quote(state).damaged.is_empty() and Morning.current(state)==original)
	print("LOOT_SHORTFALL_PASS")

func repair_one(original:Dictionary):
	var map=shell.arena.hud.navigator
	var ui=shell.arena.management
	var hit:Dictionary=original.damage[0]
	assert(hit.type=="workstation")
	var id:String=hit.id
	var bill:int=BuildingService.repair_cost(state.base.buildings[id]).scrap
	var initial:=stock()
	var others:Dictionary=state.base.buildings.duplicate(true)
	others.erase(id)
	assert(c.services.building.move(state,id,[8,10],Rect2i(0,0,24,18)))
	await frames(6)
	await press(find_button(shell.rows,"工作站"))
	await frames(10)
	assert(map.visible and map.pinned==id and map.pinned_facility().cell==[8,10])
	assert(map.groups.workstation.any(func(unit):return unit.id==id and unit.logical_rect.position==Vector2(384,480)))
	await snapshot("pin")
	var target:Vector2=map.get_global_transform_with_canvas()*map.Inspect.get_center()
	await drag_between(target,target+Vector2(0,100))
	assert(map.visible and not ui.root_panel.visible)
	var report_id:String=map.report_id
	map.report_id="obsolete"
	await click_at(target)
	assert(map.visible and not ui.root_panel.visible)
	map.report_id=report_id
	var removed:Dictionary=state.base.buildings[id]
	state.base.buildings.erase(id)
	assert(map.pinned_facility().is_empty())
	state.base.buildings[id]=removed
	await click_at(target)
	await frames(12)
	assert(not map.visible and ui.root_panel.visible and ui.selected_building==id)
	assert(stock()==initial and Morning.current(state)==original)
	var number:=String.num(hit.after,1).trim_suffix(".0")
	assert(ui.content.find_children("*","Label",true,false).any(func(l):return l.text.contains("耐久  "+number+" /")))
	await snapshot("single")
	await press(find_button(ui.content,"维修 / 原位重建"))
	await frames(12)
	var fixed:Dictionary=state.base.buildings[id]
	assert(fixed.durability==fixed.maximum and stock()==initial-bill)
	for other in others:assert(state.base.buildings[other]==others[other])
	assert(Morning.current(state)==original)
	await hotkey(KEY_ESCAPE)
	await reread("one-fixed")
	assert(find_button(shell.rows,"工作站").text.contains("已修复"))
	await press(find_button(shell.rows,"工作站"))
	await frames(8)
	await click_at(target)
	await frames(9)
	assert(ui.selected_building==id and find_button(ui.content,"维修 / 原位重建").disabled)
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_M)
	assert(map.visible and map.pinned.is_empty())
	await click_at(target)
	assert(map.visible and not ui.root_panel.visible)
	await hotkey(KEY_ESCAPE)
	await reread("after-pin")
	print("PIN_PASS ",number," bill=",bill," left=",stock())

func stock()->int:
	return inv.count(state,"scrap","warehouse")

func note(key:String)->String:
	return shell.rows.find_child(key,true,false).text

func reread(key:String):
	await press(find_button(shell.phase_row,"昨夜战报"))
	await check_layout(key)
	await snapshot(key)

func check_layout(key:String):
	await frames(8)
	assert(shell.panel.visible and root.get_visible_rect().encloses(shell.panel.get_global_rect()),key)
	var summary:Control=shell.rows.get_node("MorningSummary")
	for label in summary.find_children("*","Label",true,false):
		assert(summary.get_global_rect().grow(1).encloses(label.get_global_rect()),label.text)
		assert(label.size.x>=label.get_minimum_size().x-1 and not label.text.is_empty())
	print(key," ",note("RepairNote")," ",note("ShieldNote"))

func shortage():
	# 在无损夜后模拟新损伤和背包库存，历史不动。
	var original:=Morning.current(state).duplicate(true)
	await hotkey(KEY_ESCAPE)
	assert(inv.consume(state,"scrap",stock(),"warehouse"))
	state.base.buildings.building_6.durability=0
	assert(not inv.spawn(state,"scrap","bag",4).is_empty())
	state.base.shield.energy=10.
	state.base.energy_store.energy=3.75
	await reread("shortage")
	assert(note("RepairNote").contains("还缺 6"))
	assert(note("ShieldNote").contains("只能补 3.75") and note("ShieldNote").contains("剩 0"))
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_F4)
	assert(state.base.shield.energy==13.75 and state.base.energy_store.energy==0)
	assert(not inv.spawn(state,"scrap","bag",6).is_empty())
	await reread("deposit")
	assert(note("RepairNote").contains("先存入") and note("ShieldNote").contains("没电"))
	await press(find_button(shell.rows,"去维修"))
	await frames(8)
	var ui=shell.arena.management
	assert(find_button(ui.content,"一键修复").disabled)
	await press(find_button(ui.content,"存入背包废料"))
	await frames(10)
	assert(stock()==10 and not find_button(ui.content,"一键修复").disabled)
	assert(Morning.current(state)==original)
