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
		await click_at(item(goods.id),true)
		await frames(8)
		assert(p.presentation.delivery.stored==before)
		await press(p.presentation.close)
		await frames(12)
		assert(panel.visible and panel.terminal and ledger.current==id and ledger.selected.ready)
		assert(ledger.list.get_global_rect().has_point(center(ledger.cards[id])))
		assert(state.quests.active.has(id) and inv.count(state,q.target,"warehouse")==before)
		await audit(q.key+"-returned")
		await use("确认交付")
		xp+=int(q.reward.xp)
		energy+=q.reward.energy
		assert(not state.quests.active.has(id) and inv.count(state,q.target,"warehouse")==before-q.total)
		assert(state.player.growth.xp==xp and state.base.energy_store.energy==energy)
		await hotkey(KEY_ESCAPE)
	print("RETURN_ALL_PASS xp=",xp," energy=",energy)

func run():
	await setup_orders()
	await check_origins()
	await deliver_all()
	print("RELAY_RESUPPLY_PASS ",root.size)
	shell.request_exit()
