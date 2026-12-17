extends "res://tests/test_relay_journal.gd"

func setup_orders():
	await start()
	panel=shell.arena.player.progression_panel
	ledger=panel.presentation.journal
	jobs=c.services.quests
	state.quests.offers.clear()
	state.quests.posted.clear()
	if "city" not in state.world.exploration.unlocked: state.world.exploration.unlocked.append("city")
	for key in ["daily_scrap","daily_window","daily_medicine","daily_greenhouse","daily_substrate"]:
		var d:Dictionary=jobs.config.definitions[key]
		var id:="daily:1:%d"%state.quests.posted.size()
		state.quests.offers[id]=key
		state.quests.posted.append(jobs.board.key(d))
		assert(jobs.accept(state,id,true).ok,key)
		var stored:=inv.count(state,d.target,"warehouse")
		if stored>0: assert(inv.consume(state,d.target,stored,"warehouse"))
		if inv.count(state,d.target,"bag")<d.count:
			assert(not inv.spawn(state,d.target,"bag",d.count).is_empty())

func check_origins():
	await kiosk()
	await hotkey(KEY_ESCAPE)
	await tracked()
	await select_task(Fetch)
	await use("打开背包")
	await press(p.presentation.close)
	await frames(12)
	assert(panel.visible and not panel.terminal and ledger.current==Fetch)
	assert(not find_button(panel.rows,"确认交付"))
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_TAB)
	assert(p.visible and p.presentation.delivery.is_empty() and p.presentation.close.text.begins_with("关闭"))
	await hotkey(KEY_TAB)
	assert(not panel.visible)
	await kiosk()
	await select_task(Fetch)
	await use("打开背包")
	var building:Dictionary=panel.presentation.facility("quest")
	var hp:float=building.durability
	building.durability=0
	await hotkey(KEY_ESCAPE)
	assert(panel.visible and not panel.terminal and not find_button(panel.rows,"确认交付"))
	building.durability=hp
	await hotkey(KEY_ESCAPE)
	await kiosk()
	await select_task(Fetch)
	await use("打开背包")
	shell.arena.player.position+=Vector2(240,0)
	await hotkey(KEY_ESCAPE)
	assert(panel.visible and not panel.terminal and ledger.current==Fetch)
	await hotkey(KEY_ESCAPE)
	await kiosk()
	await select_task(Fetch)
	await use("打开背包")
	var deadline:int=state.quests.active[Fetch].deadline
	state.quests.active[Fetch].deadline=state.day
	var expired:=WorldState.encode(state)
	await press(p.presentation.deposit)
	assert(WorldState.encode(state)==expired and p.feedback.text.contains("任务已变化"))
	await hotkey(KEY_ESCAPE)
	assert(not panel.visible)
	state.quests.active[Fetch].deadline=deadline
	await kiosk()
	await select_task(Fetch)
	await use("打开背包")
	p.close_panel()
	p.open_panel()
	await frames(14)
	assert(p.visible and p.presentation.delivery.is_empty() and not panel.visible)
	await hotkey(KEY_ESCAPE)
	assert(not panel.visible)
	await kiosk()
	await select_task(Fetch)
	await use("打开背包")
	var instance:int=state.quests.active[Fetch].instance
	state.quests.active[Fetch].instance+=100
	await hotkey(KEY_ESCAPE)
	assert(not panel.visible)
	state.quests.active[Fetch].instance=instance
	print("RETURN_GUARDS_PASS")

func test_batches():
	var trial:=state.duplicate(true)
	var key:="medical_needle"
	assert(not inv.spawn(trial,key,"bag",1).is_empty())
	var stacks:=inv.items_in(trial,"bag").filter(func(i):return i.definition_id==key)
	assert(stacks.size()==2)
	var first:Dictionary=stacks.filter(func(i):return i.quantity==5)[0]
	first.quality=2
	var before:=WorldState.encode(trial)
	trial.containers.warehouse=InventoryService.container(1,1,-1)
	var full:=WorldState.encode(trial)
	assert(not inv.store_amount(trial,key,2) and WorldState.encode(trial)==full)
	trial=WorldState.decode(before)
	assert(inv.store_amount(trial,key,2))
	assert(trial.items[first.id].quantity==4 and trial.items[first.id].quality==2)
	assert(inv.items_in(trial,"warehouse").filter(func(i):return i.definition_id==key and i.quality==2).size()==1)
	assert(inv.count(trial,key,"warehouse")==2 and inv.quick_count(trial,0)==4)
	before=WorldState.encode(trial)
	assert(not inv.store_amount(trial,key,5) and not inv.store_amount(trial,key,0))
	assert(not inv.store_amount(trial,"battery_basic",1) and WorldState.encode(trial)==before)
	trial.session.location="field"
	assert(not inv.store_amount(trial,key,1))
	trial.session.location="base"
	trial.base.combat=true
	assert(not inv.store_amount(trial,key,1))
	print("STORE_BATCH_PASS")

func check_stale():
	await kiosk()
	await select_task(Fetch)
	await use("打开背包")
	var deposit:Button=p.presentation.deposit
	assert(deposit.visible and deposit.text=="存入 2 份")
	var original:=state.duplicate(true)
	assert(inv.items_in(state,"warehouse").is_empty())
	state.containers.warehouse=InventoryService.container(1,1,-1)
	assert(not inv.spawn(state,"medical_needle","warehouse").is_empty())
	await frames(4)
	var full:=WorldState.encode(state)
	await press(deposit)
	assert(p.feedback.text.contains("仓库放不下") and WorldState.encode(state)==full)
	await snapshot("blocked")
	InventoryService.commit(state,original)
	p.refresh()
	await frames(6)
	var down:=InputEventMouseButton.new()
	down.position=center(deposit)
	down.button_index=MOUSE_BUTTON_LEFT
	down.pressed=true
	root.push_input(down,true)
	await frames(3)
	assert(deposit.is_pressed())
	assert(not inv.spawn(state,"scrap","warehouse",1).is_empty())
	await frames(4)
	var snapshot_before:=WorldState.encode(state)
	var up:=down.duplicate()
	up.pressed=false
	root.push_input(up,true)
	await frames(6)
	assert(WorldState.encode(state)==snapshot_before and deposit.text=="只存 1 份")
	assert(inv.consume(state,"scrap",1,"warehouse"))
	await frames(4)
	root.push_input(down.duplicate(),true)
	await frames(3)
	assert(deposit.is_pressed())
	assert(inv.consume(state,"scrap",2,"bag"))
	assert(not inv.spawn(state,"scrap","bag",2).is_empty())
	snapshot_before=WorldState.encode(state)
	root.push_input(up.duplicate(),true)
	await frames(6)
	assert(WorldState.encode(state)==snapshot_before and p.feedback.text.contains("背包物资已变化"))
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_ESCAPE)
	print("STORE_STALE_PASS")

func deliver_all():
	var xp:int=state.player.growth.xp
	var energy:float=state.base.energy_store.energy
	for n in [4,3,2,1,0]:
		var id:="daily:1:%d"%n
		await kiosk()
		await select_task(id)
		var q:Dictionary=ledger.selected
		var before:int=inv.count(state,q.target,"bag")+inv.count(state,q.target,"warehouse")
		print("ORDER ",q.key," total=",before," amount=",q.total)
		var goods:Dictionary=inv.items_in(state,"bag").filter(func(i):return i.definition_id==q.target)[0]
		await use("打开背包")
		assert(p.visible and p.presentation.delivery.target==q.target)
		await snapshot(q.key)
		var partial:bool=before>q.total
		var deposit:Button=p.presentation.deposit
		assert(deposit.visible and deposit.text.contains(str(q.stock.deposit)))
		var original:Dictionary=goods.duplicate(true)
		await press(deposit)
		await frames(6)
		assert(not deposit.visible and p.presentation.delivery.stored==q.total)
		if partial:
			original.quantity=before-q.total
			assert(state.items[goods.id]==original)
			if q.target=="medical_needle":assert(inv.quick_count(state,0)==3)
			await snapshot(q.key+"-kept")
		await press(p.presentation.close)
		await frames(12)
		assert(panel.visible and panel.terminal and ledger.current==id and ledger.selected.ready)
		assert(ledger.list.get_global_rect().has_point(center(ledger.cards[id])))
		assert(state.quests.active.has(id) and inv.count(state,q.target,"warehouse")==q.total)
		await audit(q.key+"-returned")
		await use("确认交付")
		xp+=int(q.reward.xp)
		energy+=q.reward.energy
		assert(not state.quests.active.has(id) and inv.count(state,q.target,"warehouse")==0)
		assert(inv.count(state,q.target,"bag")==before-q.total)
		assert(state.player.growth.xp==xp and state.base.energy_store.energy==energy)
		await hotkey(KEY_ESCAPE)
	print("RETURN_ALL_PASS xp=",xp," energy=",energy)

func run():
	await setup_orders()
	test_batches()
	await check_origins()
	await check_stale()
	await deliver_all()
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	assert(inv.quick_count(state,0)==3 and inv.count(state,"medical_needle","warehouse")==0)
	await hotkey(KEY_1)
	assert(inv.quick_count(state,0)==2)
	print("RELOAD_QUICK_PASS 3->2")
	print("RELAY_RESUPPLY_PASS ",root.size)
	shell.request_exit()
