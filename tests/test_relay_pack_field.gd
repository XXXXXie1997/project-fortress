extends "res://tests/test_relay_pack.gd"
## Covers charging through the scrolled list, timed searches under attack and
## a day-to-night expedition recovering the same instances from a death bag.
func wait_for_reveal():
	for frame in 300:
		if not p.visible_items(p.remote_location()).is_empty():return
		await process_frame
	assert(false,"Search did not reveal any item")

func trigger(title):
	var b=find_button(p.listing,title)
	assert(b!=null,title)
	p.detail_scroll.ensure_control_visible(b)
	await frames(4)
	await press(b)

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://energy-pack-%d"%Time.get_ticks_usec())
	assert(c.create_world(424).ok)
	await mounted()
	state=c.state
	inv=c.services.inventory
	var weapon=state.player.equipment.weapon_1
	var station=""
	for b in state.base.buildings.values():
		if b.type=="workstation":station=b.id
	inv.spawn(state,"scrap","warehouse",40)
	var installed=[]
	for kind in ["scope_basic","muzzle_basic","capacitor_basic","tactical_light"]:
		var id=inv.spawn(state,kind,"warehouse").id
		assert(c.services.workstation.modify(state,station,weapon,"install",id))
		installed.append(id)
	var plugin=installed[3]
	assert(c.depart("armory","entrance").ok)
	shell.queue_mount()
	await mounted()
	var a=shell.arena
	for actor in a.targets:actor.set_physics_process(false)
	a.hud.open_inventory()
	p=a.hud.inventory_panel
	await frames(14)
	state=c.state
	assert(not p.at_base and p.visible)
	var batteries=inv.items_in(state,"bag").filter(func(i):return i.is_battery)
	var battery=batteries[1].id
	await snapshot("modules")
	for j in 4:
		var t=p.slot_buttons.weapon_1.get_node("Module%d/Icon"%j)
		assert(t.texture==p.item_icon(state.items[installed[j]].definition_id))
	await click_at(item(battery))
	await frames()
	await trigger("选择此电池供电")
	assert(p.battery_id==battery)
	await click_at(slot("weapon_1"))
	await frames(8)
	assert(p.selected==weapon and p.detail_id==weapon)
	await snapshot("details")
	var total=state.items[battery].energy+state.items[weapon].energy+state.items[plugin].energy
	await trigger("为已装")
	await frames(12)
	await snapshot("powered")
	assert(a.player.selected_charge_target==plugin and a.player.selected_charge_battery==battery and state.items[plugin].energy>0.)
	await trigger("使用")
	await frames(12)
	assert(a.player.selected_charge_target==weapon and a.player.selected_charge_battery==battery and state.items[weapon].energy>0.)
	assert(is_equal_approx(total,state.items[battery].energy+state.items[weapon].energy+state.items[plugin].energy))
	await dismiss()
	await snapshot("hud")
	print("PACK_REAL_CHARGE_PASS")
	a.player.position=a.projection.logical_to_world(Vector2(920,1060))
	await frames(10)
	a.hud.open_inventory("workbench")
	await frames(9)
	assert(p.visible and not paused and a.player.inventory_movement_locked)
	assert(p.visible_items(p.remote_location()).is_empty())
	await snapshot("concealed")
	var start=a.player.position
	var health=state.player.vitals.hp
	Input.action_press("move_right")
	a.player.receive_attack({"damage":12,"penetration":100})
	await wait_for_reveal()
	Input.action_release("move_right")
	assert(p.visible and a.player.position.is_equal_approx(start) and state.player.vitals.hp<health)
	assert(p.visible_items(p.remote_location()).size()==1)
	await snapshot("hit")
	await press(p.loot_take)
	assert(p.displayed_items(p.remote_location()).size()==1)
	await dismiss()
	assert(not a.player.inventory_movement_locked and state.expedition.search.is_empty())
	a.hud.open_inventory("workbench")
	await wait_for_reveal()
	await snapshot("reopen")
	assert(p.visible_items(p.remote_location()).size()==1)
	await press(p.loot_take)
	await frames()
	assert(p.displayed_items(p.remote_location()).is_empty())
	await dismiss()
	print("PACK_REAL_SEARCH_DAMAGE_PASS")
	var before:={}
	for entry in inv.items_in(state,"bag"):before[entry.id]=entry.quantity
	assert(before.size()>1)
	var location:Vector2=a.player.position+Vector2(170,0)
	assert(c.finish_exploration(true,[location.x,location.y]).ok)
	shell.queue_mount()
	await mounted()
	assert(c.state.phase=="dusk" and c.state.player.equipment.weapon_1==weapon)
	assert(c.begin_night("explore",true,"armory","entrance").ok)
	shell.queue_mount()
	await mounted()
	state=c.state
	a=shell.arena
	for actor in a.targets:actor.set_physics_process(false)
	var bag=state.world.exploration.death_bags.keys()[0]
	assert(inv.items_in(state,"bag").is_empty())
	a.player.position=location
	assert(a.nearby().get("id","")==bag)
	a.interact()
	p=a.hud.inventory_panel
	await frames(10)
	assert(p.visible and p.box_id==bag and p.visible_items(bag).size()==before.size())
	await snapshot("recovery")
	await press(p.loot_take)
	assert(inv.items_in(state,bag).is_empty())
	for id in before:
		assert(state.items[id].container_id=="bag" and state.items[id].quantity==before[id])
	var count:int=state.items.size()
	await press(p.loot_take)
	assert(state.items.size()==count and inv.items_in(state,"bag").size()==before.size())
	await dismiss()
	print("RELAY_DEATH_BAG_PASS")
	shell.request_exit()
