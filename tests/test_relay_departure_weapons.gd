extends "res://tests/test_relay_departure_supplies.gd"

func option(key:String)->Button:
	return shell.rows.find_child("Swap"+key,true,false)

func check(slot:int):
	var actor=shell.arena.player
	assert(actor.slot==slot)
	assert(actor.item().id==c.state.player.equipment["weapon_%d"%slot])

func layout():
	assert(shell.panel.visible and root.get_visible_rect().grow(1).encloses(shell.panel.get_global_rect()))
	for b in shell.rows.find_children("*","Button",true,false):
		assert(shell.panel.get_global_rect().grow(1).encloses(b.get_global_rect()),b.text)
	assert(shell.rows.find_children("*","ScrollContainer",true,false)[0].get_v_scroll_bar().visible==false)

func run():
	await setup_orders()
	unlock_starts()
	var actor=shell.arena.player
	var rifle:String=state.player.equipment.weapon_1
	var knife:String=state.player.equipment.weapon_2
	var inv_before:Dictionary=state.player.equipment.duplicate(true)
	await hotkey(KEY_Q)
	assert(actor.slot==3 and actor.item().is_empty())
	await hotkey(KEY_F1)
	layout()
	assert(option("Q").get_meta("weapon")==knife and option("E").get_meta("weapon")==rifle)
	await snapshot("empty")
	await hotkey(KEY_ESCAPE)
	var hp:float=state.items[knife].durability
	state.items[knife].durability=0.
	await hotkey(KEY_F1)
	assert(option("Q")==null and option("E")!=null)
	assert(shell.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains("换上能量步枪再充电")))
	await snapshot("low")
	await hotkey(KEY_ESCAPE)
	state.items[knife].durability=hp
	await hotkey(KEY_F1)
	await press(option("Q"))
	check(2)
	await hotkey(KEY_E)
	check(2)
	await hotkey(KEY_Q)
	check(1)
	await hotkey(KEY_R)
	assert(state.player.combat.charging)
	await press(option("E"))
	check(2)
	assert(not state.player.combat.charging)
	var partial:float=state.items[rifle].energy
	await frames(8)
	assert(partial==state.items[rifle].energy)
	assert(inv_before==state.player.equipment)
	await hotkey(KEY_ESCAPE)
	state.items[rifle].durability=0.
	await hotkey(KEY_Q)
	await hotkey(KEY_F1)
	layout()
	await snapshot("broken")
	await hotkey(KEY_E)
	check(2)
	assert(option("Q")==null)
	await hotkey(KEY_ESCAPE)
	state.items[rifle].durability=100.
	var spare:Dictionary=inv.spawn(state,"sniper_basic","ground")
	assert(inv.equip(state,spare.id,"weapon_3").ok)
	state.items[spare.id].energy=0.
	var battery:Dictionary=inv.items_in(state,"bag").filter(func(b):return b.is_battery)[0]
	actor.request_inventory_charge(rifle,battery.id)
	await hotkey(KEY_F1)
	assert(option("E").disabled and option("Q").disabled)
	await hotkey(KEY_E)
	assert(actor.selected_charge_target==rifle and actor.slot==2)
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_R)
	assert(not state.player.combat.charging)
	await hotkey(KEY_F1)
	var old:Button=option("E")
	var saved_id:String=state.player.equipment.weapon_3
	state.player.equipment.weapon_3=""
	old.pressed.emit()
	check(2)
	state.player.equipment.weapon_3=saved_id
	await frames(5)
	await hotkey(KEY_E)
	check(3)
	layout()
	await snapshot("three")
	await hotkey(KEY_R)
	assert(state.player.combat.charging and state.items[spare.id].energy>0.)
	assert(c.request_save().ok)
	var initial:=state.duplicate(true)
	await press(find_button(shell.rows,"南侧公路"))
	await mounted()
	check(3)
	assert(c.state.expedition.period=="day" and shell.arena.player.item().energy>initial.items[spare.id].energy)
	assert(c.state.expedition.departure_gear.slot==3)
	await hotkey(KEY_Q)
	check(2)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	check(2)
	print("DAY landed=",spare.id," reload=",shell.arena.player.item().id)
	InventoryService.commit(c.state,initial)
	c.state.player.combat.charging=false
	shell.queue_mount()
	await mounted()
	bind()
	await hotkey(KEY_F2)
	await mounted()
	bind()
	assert(state.phase=="dusk")
	await hotkey(KEY_F3)
	check(3)
	await press(option("Q"))
	check(2)
	layout()
	await snapshot("night")
	await press(find_button(shell.rows,"北侧营地"))
	await frames(10)
	await hotkey(KEY_E)
	check(2)
	await press(find_button(shell.rows,"取消"))
	await frames(10)
	check(2)
	if shell.panel.visible:await hotkey(KEY_ESCAPE)
	# 带着指定电池的手动充电任务切图，不能把电量转到手中拿着的另一件装备。
	state.items[rifle].energy=0.
	var chosen:Dictionary=inv.items_in(state,"bag").filter(func(b):return b.is_battery and b.energy>=60)[0]
	shell.arena.player.request_inventory_charge(rifle,chosen.id)
	await hotkey(KEY_F3)
	await press(find_button(shell.rows,"北侧营地"))
	await frames(10)
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	check(2)
	assert(c.state.expedition.period=="night" and c.state.expedition.point_id=="north_camp")
	assert(shell.arena.player.selected_charge_target==rifle and shell.arena.player.selected_charge_battery==chosen.id)
	var arrival:float=c.state.items[rifle].energy
	await frames(5)
	assert(c.state.items[rifle].energy>arrival)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	check(2)
	print("DEPARTURE_WEAPONS_PASS day=3 reload=2 night=2 knife=",knife," ",root.size)
	shell.request_exit()
