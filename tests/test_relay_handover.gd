extends "res://tests/test_relay_journal.gd"
const Letters=preload("res://scripts/game/session/letters.gd")
const Sample=preload("res://scripts/game/session/freight_sample.gd")

func successor():
	if state.phase=="morning":assert(c.to_dusk().ok)
	assert(c.begin_night("manual").ok)
	for building in state.base.buildings.values():building.durability=0
	assert(not c.finish_night({"enemy_power":0},true).held)
	assert(c.failure_choice("plus").ok)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	panel=shell.arena.player.progression_panel
	ledger=panel.presentation.journal

func inspect_box(n:int):
	await frames(12)
	var pick:Button=find_button(shell.rows,"前代幸存者遗物　·　第 %d 任"%n)
	assert(pick!=null and pick.get_meta("container_id")=="relics_%d"%n)
	await press(pick)
	await frames(12)
	assert(p.visible and p.remote_location()=="relics_%d"%n)

func shows(fragment:String)->bool:
	return panel.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains(fragment))

func compare_mail(clock:String):
	assert(Sample.specimen(state).id==clock and Sample.location(state).contains("第 1 任遗物箱"))
	assert(Letters.inbox(state).is_empty() and Letters.answer(state,"freight").is_empty())
	var archives:Dictionary=state.world.archives.duplicate(true)
	state.quests.ending="contact_restored"
	state.session.ending_seen=true
	Letters.receive(state)
	await hotkey(KEY_J)
	await use("站务簿")
	await use("货运站")
	assert(shows("第 3 任　/　收件箱") and shows("箱里留下的铭牌"))
	assert(shows("本任待回信 3") and not find_button(panel,"按记录回信"))
	await screen("current")
	await use("尚不清楚")
	await use("交接与旧档")
	await use("第 1 任")
	assert(shows("旧信不用回") and not find_button(panel,"确认寄出"))
	await screen("readonly")
	await use("第 2 任")
	assert(shows(Sample.INSCRIPTION) and Letters.answer(state,"freight").is_empty())
	await use("来信")
	assert(ledger.topic=="freight" and not find_button(panel,"确认寄出"))
	assert(state.world.archives==archives and not Letters.inbox(state).freight.has("answer"))
	await hotkey(KEY_ESCAPE)

func investigate_plate(clock:String):
	var a=shell.arena
	for entry in a.catalog.armory.events:
		if entry.id==Sample.POINT:a.player.position=Vector2(entry.position[0],entry.position[1])+Vector2(45,22)
	await frames(10)
	assert(a.nearby().id==Sample.POINT and a.geometry.scenery.indicators.prompt()=="查看留下的铭牌")
	await hotkey(KEY_F)
	assert(not find_button(shell.rows,"带走样机"))
	assert(shell.rows.get_child(0).text.contains("报站钟铭牌"))
	assert(shell.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains("第 1 任遗物箱")))
	await snapshot("plate")
	await press(find_button(shell.rows,"只拓印铭牌"))
	await frames(10)
	assert(Sample.note(state).contains("第 1 任遗物箱"))
	await press(find_button(shell.rows,"离开"))
	assert(c.finish_exploration(false,[0,0],"escape").ok)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	panel=shell.arena.player.progression_panel
	await hotkey(KEY_J)
	await use("站务簿")
	assert(panel.presentation.journal.topic=="freight" and shows("有线索 1"))
	assert(Sample.specimen(state).id==clock and state.items[clock].container_id=="relics_1")
	assert(find_button(panel,"按记录回信") and not Letters.inbox(state).freight.has("answer"))
	await screen("evidence")
	await hotkey(KEY_ESCAPE)
	print("SUCCESSOR_MAIL_PASS run=3 box=1 archived=2 ready=1")

func check_preparation(gun:String):
	const LoadView=preload("res://scripts/relay/departure_load.gd")
	var a=shell.arena
	var saved:Dictionary=state.player.equipment.duplicate()
	var original:Dictionary=state.items
	var store:Dictionary=state.base.energy_store
	var energy:float=store.energy
	var depot:Dictionary=state.base.buildings.values().filter(func(b):return b.type=="warehouse")[0]
	var hp:float=depot.durability
	var rifle:Dictionary=original[gun].duplicate(true)
	rifle.energy=19
	state.items={gun:rifle}
	for i in [1,2,3]:state.player.equipment["weapon_%d"%i]=""
	for id in ["ground","warehouse","bag"]:
		rifle.container_id=id
		assert(LoadView.preparation(a,0).location==id)
	rifle.container_id="equipment"
	assert(LoadView.preparation(a,0).tip.contains("没找到"))
	for i in [2,3]:
		state.player.equipment["weapon_%d"%i]=gun
		assert(LoadView.preparation(a,0).tip.contains("按 E" if i==2 else "按 Q"))
		state.player.equipment["weapon_%d"%i]=""
	state.player.equipment.weapon_1=gun
	assert(LoadView.preparation(a,0).is_empty())
	rifle.energy=a.weapons[rifle.definition_id].energy_cost-0.25
	assert(LoadView.preparation(a,0.25).tip.contains("按 R"))
	store.energy=20
	assert(LoadView.preparation(a,0.1).tip.contains("仓库旁"))
	store.energy=0
	assert(LoadView.preparation(a,0).tip.contains("基地也没电"))
	depot.durability=0
	assert(LoadView.preparation(a,0).tip.contains("修好仓库"))
	rifle.durability=0
	assert(LoadView.preparation(a,20).tip.contains("损坏"))
	state.items=original
	state.player.equipment=saved
	store.energy=energy
	depot.durability=hp
	print("PREPARATION_PASS")

func run():
	await start()
	var gun:String=state.player.equipment.weapon_1
	check_preparation(gun)
	state.items[gun].energy=19
	state.quests.ending="contact_restored"
	Letters.receive(state)
	assert(Letters.send(state,"bus",Letters.UNKNOWN).ok)
	assert(c.depart("armory","entrance").ok)
	assert(Sample.decision(state,inv,"take").ok)
	var clock:String=Sample.specimen(state).id
	assert(c.finish_exploration(false,[0,0],"escape").ok)
	await successor()
	assert(state.run_number==2 and state.items[gun].container_id=="relics_1")
	var view=preload("res://scripts/relay/recovery.gd")
	assert(view.relic_preview(state).contains("没留下"))
	assert(inv.equip(state,gun,"weapon_1").ok)
	assert(view.relic_preview(state).contains("第 2 任遗物箱有 1 组"))
	state.world["story"]={"freight":{"choice":"rub","day":1}}
	await successor()
	assert(state.run_number==3 and state.items[gun].container_id=="relics_2")
	var snapshot_items:Dictionary=state.items.duplicate(true)
	var note:String=state.world.handover
	await snapshot("start")
	await hotkey(KEY_F1)
	assert(shell.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains("任务终端坏了")))
	await snapshot("prepare")
	await press(find_button(shell.rows,"没拿武器　·　打开第 2 任遗物箱"))
	await frames(12)
	assert(p.visible and p.remote_location()=="relics_2" and p.accessible_item(gun))
	await dismiss()
	assert(shell.panel.visible and shell.rows.get_child(0).text=="白天出发")
	await hotkey(KEY_ESCAPE)
	assert(state.items==snapshot_items)
	await hotkey(KEY_J)
	await use("站务簿")
	assert(ledger.section=="past" and ledger.archive=="current")
	await screen("handover")
	await use("第 1 任")
	assert(ledger.archive=="1" and find_button(panel,"确认寄出")==null)
	assert(not str(state.world.archives).contains(Letters.UNKNOWN))
	await screen("letters")
	await use("第 2 任")
	assert(ledger.archive=="2" and find_button(panel,"查看遗物")==null)
	assert(panel.rows.find_children("*","Label",true,false).any(func(l):return l.text==Sample.INSCRIPTION))
	await screen("rubbing")
	await use("本任交接条")
	assert(state.items==snapshot_items)
	await use("查看遗物与地面箱")
	assert(shell.panel.visible and not panel.visible)
	assert(shell.rows.get_child(1).get_meta("container_id")=="relics_2")
	await snapshot("boxes")
	await inspect_box(1)
	assert(not p.accessible_item(gun))
	await dismiss()
	await hotkey(KEY_F3)
	await inspect_box(2)
	assert(p.accessible_item(gun))
	await snapshot("second")
	await drag_between(item(gun),tile(0,0,Vector2(96,32)))
	assert(state.items[gun].container_id=="bag" and state.items[gun].energy==19)
	await dismiss()
	await hotkey(KEY_J)
	await use("站务簿")
	assert(state.world.handover==note and state.items==snapshot_items.merged({gun:state.items[gun]},true))
	await use("查看遗物与地面箱")
	assert(find_button(shell.rows,"前代幸存者遗物　·　第 2 任")==null)
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_F1)
	await press(find_button(shell.rows,"没拿武器　·　打开背包"))
	await frames(12)
	assert(p.visible and p.remote_location()=="warehouse" and p.accessible_item(gun))
	await dismiss()
	assert(shell.panel.visible and shell.rows.get_child(0).text=="白天出发")
	await hotkey(KEY_ESCAPE)
	await compare_mail(clock)
	await hotkey(KEY_F1)
	var target:Button=find_button(shell.rows,"支线")
	assert(target.text.contains("拓印装卸区的铭牌"))
	await snapshot("directions")
	await press(target)
	await mounted()
	for enemy in shell.arena.targets:enemy.set_physics_process(false)
	panel=shell.arena.player.progression_panel
	await hotkey(KEY_J)
	await use("站务簿")
	await use("交接与旧档")
	assert(find_button(panel,"查看遗物与地面箱")==null)
	await screen("away")
	await hotkey(KEY_ESCAPE)
	await investigate_plate(clock)
	print("RELAY_HANDOVER_PASS ",root.size)
	shell.request_exit()
