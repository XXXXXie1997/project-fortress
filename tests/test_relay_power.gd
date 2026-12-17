extends "res://tests/test_relay_works.gd"
## 单独存档，建设页与场景放置用鼠标。失败分支用状态副本逐项核对。
const Board=preload("res://scripts/relay/blueprints.gd")
const Power=preload("res://scripts/relay/power_plan.gd")

func reject(sample:Dictionary,batch:Dictionary,reason:String):
	var before:=WorldState.encode(sample)
	assert(Board.deposit(sample,c.services,batch).contains(reason))
	assert(before==WorldState.encode(sample))

func boundaries():
	var sample:Dictionary=state.duplicate(true)
	assert(not inv.spawn(sample,"scrap","bag",25).is_empty())
	var batch:=Board.scrap_batch(sample,inv)
	assert(batch.size()==2)
	sample.phase="night"
	reject(sample,batch,"清晨")
	sample.phase="morning"
	sample.session.location="exploration"
	reject(sample,batch,"基地")
	sample.session.location="base"
	var full:=sample.duplicate(true)
	full.containers.warehouse.width=1
	full.containers.warehouse.height=1
	assert(not inv.spawn(full,"scrap","warehouse",180).is_empty())
	reject(full,batch,"放不下")
	assert(Board.deposit(sample,c.services,batch).is_empty())
	assert(inv.count(sample,"scrap","warehouse")==25 and inv.count(sample,"scrap","bag")==0)
	reject(sample,batch,"变了")
	print("BATCH_ATOMIC_PASS")

func paid_night():
	state=c.state
	# 只补一条已发现的记录，让加建存档可以选择收录。
	state.world.get_or_add("story",{})["clinic"]={"day":1,"period":"day"}
	var before:float=state.base.energy_store.energy
	shell.confirm_night("rest")
	await frames(10)
	var preview=shell.rows.get_child(1)
	assert(preview.plan.generation==60 and preview.plan.remaining==before)
	await snapshot("free")
	await press(find_button(shell.rows,"收录"))
	await frames(10)
	preview=shell.rows.get_child(1)
	assert(preview.order.fee==12 and preview.plan.remaining==before-12 and state.base.energy_store.energy==before)
	await snapshot("paid")
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	state=c.state
	assert(state.phase=="morning" and state.day==2)
	var report:Dictionary=state.cycle.last_report
	assert(report.before==before-12 and report.after==report.before and report.bulletin.fee==12)
	assert(report.morning_energy==report.after+60 and state.base.energy_store.energy==report.morning_energy)
	await press(find_button(shell.phase_row,"昨夜战报"))
	await frames(10)
	assert(shell.rows.find_children("*","Label",true,false).any(func(l):return l.text=="+60"))
	await snapshot("dawn")
	print("POWER_PAID_PASS ",before," -> ",report.after," -> ",report.morning_energy)

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-power-%d"%Time.get_ticks_usec())
	assert(c.create_world(71).ok)
	await mounted()
	ui=shell.arena.management
	state=c.state
	inv=c.services.inventory
	boundaries()
	var config:Dictionary=c.services.building.config
	var rate:=Power.output(state,config)
	assert(rate==30 and scrap()==0 and Power.departure(state,c.services).contains("10"))
	assert(not inv.spawn(state,"scrap","bag",6).is_empty())
	assert(Power.pickup(state,c.services).contains("再找 4"))
	assert(not inv.spawn(state,"scrap","bag",8).is_empty())
	assert(Power.pickup(state,c.services).contains("废料够了"))
	var energy:float=state.base.energy_store.energy
	var batteries:=inv.count(state,"battery_basic")
	ui.show_buildings()
	await check_panel("held")
	assert(action("存入背包废料").text.contains("14"))
	await choose("预览发电厂")
	var arena=shell.arena
	var at:Vector2=arena.get_canvas_transform()*arena.grid.cell_to_world(Vector2i(14,7))
	await click_at(at)
	await frames(8)
	assert(arena.placing_type=="generator" and scrap()==0 and state.base.buildings.size()==6)
	var esc:=InputEventKey.new()
	esc.pressed=true
	esc.keycode=KEY_ESCAPE
	esc.physical_keycode=KEY_ESCAPE
	root.push_input(esc,true)
	await frames()
	assert(arena.placing_type.is_empty() and inv.count(state,"scrap")==14)
	ui.show_buildings()
	await frames(12)
	await choose("存入背包废料")
	assert(scrap()==14 and inv.count(state,"scrap")==0 and inv.count(state,"battery_basic")==batteries)
	await check_panel("stored")
	assert(find_button(ui.content,"存入背包废料")==null)
	await choose("建造发电厂")
	await click_at(at)
	await frames(12)
	assert(arena.placing_type.is_empty() and state.base.buildings.size()==7 and scrap()==4)
	assert(ui.message.text.contains("60") and ui.message.text.contains("黄昏"))
	assert(state.base.energy_store.energy==energy and Power.output(state,config)==60)
	assert(Power.departure(state,c.services).is_empty() and Power.pickup(state,c.services).is_empty())
	assert(c.to_dusk().ok)
	assert(state.base.energy_store.energy==energy+60.)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	assert(Power.output(c.state,config)==60 and inv.count(c.state,"scrap","warehouse")==4)
	assert(c.state.base.energy_store.energy==energy+60.)
	await paid_night()
	print("POWER_BUILD_RELOAD_PASS ",root.size)
	shell.request_exit()
