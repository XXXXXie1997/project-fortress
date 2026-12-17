extends "res://tests/test_relay_resupply.gd"

func supply(target:String) -> Button:
	for b:Button in shell.rows.find_children("*","Button",true,false):
		if b.get_meta("supply","")==target:return b
	return null

func inspect_page(n:int,tag:String):
	await frames(10)
	assert(shell.panel.visible and not panel.visible and not p.visible and not paused)
	assert(shell.rows.get_child(0).text==("夜间探索" if state.phase=="dusk" else "白天出发"))
	assert(root.get_visible_rect().grow(1).encloses(shell.panel.get_global_rect()))
	var list:ScrollContainer=shell.rows.find_children("*","ScrollContainer",true,false)[0]
	assert(not list.get_v_scroll_bar().visible and not list.get_h_scroll_bar().visible)
	var starts:=list.find_children("*","Button",true,false)
	assert(starts.size()==6)
	for b in starts:assert(list.get_global_rect().grow(1).encloses(b.get_global_rect()))
	var bar=shell.rows.get_node_or_null("PendingSupplies")
	if n==0:assert(bar==null)
	else:
		assert(bar!=null)
		var count:=0
		for b in bar.get_children():
			if b is Button:
				count+=1
				assert(b.icon and b.accessibility_name.contains("存入"))
				assert(shell.panel.get_global_rect().encloses(b.get_global_rect()))
		assert(count==n)
	await snapshot(tag)

func deposit_one(target:String,left:int):
	var b:=supply(target)
	assert(b!=null)
	var carried:=inv.count(state,target,"bag")
	var stock:=inv.count(state,target,"warehouse")
	await press(b)
	await frames(10)
	assert(p.visible and not shell.panel.visible and not panel.visible and p.presentation.delivery.target==target)
	var amount:int=p.presentation.delivery.required-stock
	assert(inv.count(state,target,"bag")==carried)
	if target=="medical_needle":
		assert(p.presentation.deposit.text=="只存 2 支")
		await snapshot("needles")
	await press(p.presentation.deposit)
	await frames(8)
	assert(inv.count(state,target,"bag")==carried-amount and inv.count(state,target,"warehouse")==stock+amount)
	if target=="medical_needle":await hotkey(KEY_TAB)
	else:await press(p.presentation.close)
	await inspect_page(left,"after-"+target)
	assert(supply(target)==null and state.quests.active.size()==5 and not state.expedition.get("active",false))

func unlock_starts():
	for area in state.world.exploration.unlocked:
		var map:Dictionary=c.services.exploration.maps[area]
		var starts:Array=state.world.exploration.spawns[area]
		for point in map.points:
			if map.points[point].kind=="spawn" and point not in starts:starts.append(point)

func run():
	await setup_orders()
	unlock_starts()
	var original:=state.duplicate(true)
	for slot in ["weapon_1","weapon_2","weapon_3"]:
		var id:String=state.player.equipment[slot]
		if not id.is_empty():assert(inv.move(state,id,"warehouse").ok)
	await hotkey(KEY_F1)
	await inspect_page(5,"crowded")
	assert(root.get_visible_rect().grow(-5).encloses(shell.panel.get_global_rect()))
	await hotkey(KEY_ESCAPE)
	state.quests.ending="contact_restored"
	state.session.ending_seen=true
	preload("res://scripts/game/session/letters.gd").receive(state)
	await hotkey(KEY_F1)
	await inspect_page(5,"mail")
	assert(shell.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains("查诊所值班表")))
	await hotkey(KEY_ESCAPE)
	InventoryService.commit(state,original)
	await hotkey(KEY_F1)
	await inspect_page(5,"all")
	var initial:=state.duplicate(true)
	await press(supply("seed_catalyst"))
	await frames(10)
	assert(p.presentation.delivery.target=="seed_catalyst")
	await hotkey(KEY_ESCAPE)
	await inspect_page(5,"cancel")
	# Closing inventory requests a save and captures current session data.
	for key in initial:
		if key!="session":assert(initial[key]==state[key],key)
	var old:int=state.quests.active[Fetch].instance
	state.quests.active[Fetch].instance=old+100
	var stale:=WorldState.encode(state)
	await press(supply("scrap"))
	await inspect_page(5,"stale")
	assert(stale==WorldState.encode(state))
	state.quests.active[Fetch].instance=old
	var deadline:int=state.quests.active[Fetch].deadline
	state.quests.active[Fetch].deadline=state.day
	await press(supply("scrap"))
	await inspect_page(4,"expired")
	assert(supply("scrap")==null and scrap()==0)
	state.quests.active[Fetch].deadline=deadline
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_F1)
	await deposit_one("medical_needle",4)
	assert(inv.quick_count(state,0)==3)
	await deposit_one("seed_catalyst",3)
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_F2)
	await frames(28)
	assert(c.state.phase=="dusk")
	bind()
	panel=shell.arena.player.progression_panel
	await hotkey(KEY_F3)
	await inspect_page(3,"night")
	assert(not inv.spawn(state,"scrap","warehouse",1).is_empty())
	await press(supply("scrap"))
	await inspect_page(3,"changed")
	assert(supply("scrap").text.contains("× 1"))
	await deposit_one("scrap",2)
	assert(inv.count(state,"scrap","bag")==1)
	await deposit_one("catalyst",1)
	await deposit_one("seed_material",0)
	assert(inv.quick_count(state,0)==3 and state.player.growth.xp==0)
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_TAB)
	assert(p.visible and p.presentation.delivery.is_empty() and not p.presentation.deposit.visible)
	await hotkey(KEY_ESCAPE)
	assert(not panel.visible and not shell.interface_open())
	print("DEPARTURE_SUPPLIES_PASS phases=2 active=5 needles=3 stale=3 ",root.size)
	shell.request_exit()
