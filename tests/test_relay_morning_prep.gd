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
		var before:=Repairs.quote(state)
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
		assert(Repairs.quote(state)==before and stock()==60)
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
	else:
		await shortage()
	print("PREP_CASE_PASS ",code," after=",after," recorded=",original.morning_energy)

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
