extends "res://tests/test_relay_pack.gd"
## Test unbounded lists without converting them to fixed storage in the save.
func open_storage(prefix:String):
	shell.show_base_containers()
	await frames(12)
	await press(find_button(shell.rows,prefix))
	await frames(12)
	assert(p.visible and p.grid_surfaces[1].size.y>0 and not p.presentation.loose_cells.is_empty())
	var seen:=[]
	for entry in p.visible_items(p.remote_location()):
		var rect:=p.item_rect(entry,p.remote_location(),true)
		for other in seen:assert(not rect.intersects(other))
		seen.append(rect)

func equipment():
	var extras:=[]
	for code in ["nightvision","exoskeleton","aim_assist"]:
		extras.append(inv.spawn(state,code,"warehouse").id)
	await open()
	for i in extras.size():
		var key="extra_%d"%(i+1)
		await drag_between(item(extras[i]),slot(key))
		assert(state.player.equipment[key]==extras[i])
	await drag_between(slot("extra_1"),tile(4,3))
	await drag_between(item(extras[0]),slot("extra_4"))
	assert(state.player.equipment.extra_4==extras[0])
	await snapshot("extras")
	var armor=state.player.equipment.armor
	await drag_between(slot("armor"),tile(4,2,Vector2(64,64)))
	assert(state.items[armor].container_id=="bag")
	await drag_between(item(armor),slot("armor"))
	assert(state.player.equipment.armor==armor)
	for n in [1,2]:
		var key="weapon_"+str(n)
		var id=state.player.equipment[key]
		await drag_between(slot(key),tile(1,2,Vector2(inv.dimensions(state.items[id]))*32))
		assert(state.items[id].container_id=="bag")
		await drag_between(item(id),slot(key))
		assert(state.player.equipment[key]==id)
	await press(p.sort_bag_button)
	await press(p.sort_warehouse_button)
	assert(state.player.equipment.armor==armor)
	await dismiss()
	print("RELAY_PACK_SLOTS_PASS")

func overflow():
	var small=state.player.equipment.backpack
	var large=inv.spawn(state,"backpack_large","warehouse").id
	assert(inv.equip(state,large,"backpack").ok)
	var cargo=inv.spawn(state,"knife_basic","bag").id
	assert(inv.relocate(state,cargo,Vector2i(7,3),false))
	# All warehouse cells are taken. The out-of-bounds item must go to ground.
	for i in 96:
		if inv.spawn(state,"muzzle_basic","warehouse").is_empty():break
	assert(inv.spawn(state,"muzzle_basic","warehouse").is_empty())
	await open()
	p.grid_hscroll[0].value=128
	await frames()
	await snapshot("overflow")
	p.grid_hscroll[0].value=0
	await frames()
	var old=state.items.duplicate(true)
	await drag_between(item(small),slot("backpack"))
	assert(p.dialog.visible and p.dialog.dialog_text.contains("地面箱"))
	await frames()
	await click_at(Vector2(p.dialog.position)+center(p.dialog.get_cancel_button()))
	await frames()
	assert(state.items==old and not p.dialog.visible and not p.pending.is_valid())
	await drag_between(item(small),slot("backpack"))
	assert(p.dialog.visible)
	await frames()
	await click_at(Vector2(p.dialog.position)+center(p.dialog.get_ok_button()))
	await frames()
	assert(state.items[cargo].container_id=="ground" and state.player.equipment.backpack==small)
	await dismiss()
	for i in 29:assert(not inv.spawn(state,"knife_basic","ground").is_empty())
	var before=state.items.duplicate(true)
	await open_storage("基地地面箱")
	assert(state.items==before and p.grid_vscroll[1].visible)
	p.grid_vscroll[1].value=p.grid_vscroll[1].max_value
	await frames()
	var last=inv.items_in(state,"ground")[-1].id
	await snapshot("ground")
	await click_at(item(last),true)
	await frames()
	assert(state.items[last].container_id=="bag" and state.items.size()==before.size())
	assert(state.containers.ground.width==0 and state.containers.ground.height==0)
	await dismiss()
	print("RELAY_PACK_GROUND_OVERFLOW_PASS")

func run():
	root.gui_embed_subwindows=true
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-storage-%d"%Time.get_ticks_usec())
	assert(c.create_world(22).ok)
	await mounted()
	p=shell.arena.management.inventory_panel
	state=c.state
	inv=c.services.inventory
	await equipment()
	await overflow()
	var id:String=state.player.equipment.weapon_1
	state.items[id].energy=19.
	for b in state.base.buildings.values():b.durability=0
	assert(c.to_dusk().ok and c.begin_night("rest",true).ok)
	assert(c.finish_night().ok and c.state.run_failed)
	assert(c.failure_choice("plus",33).ok)
	shell.queue_mount()
	await mounted()
	state=c.state
	p=shell.arena.management.inventory_panel
	var location:String=state.items[id].container_id
	assert(location.begins_with("relics_"))
	var before=state.items.duplicate(true)
	await open_storage("前代幸存者遗物")
	assert(state.items==before)
	await snapshot("relics")
	await drag_between(item(id),tile(0,0,Vector2(96,32)))
	assert(state.items[id].container_id=="bag" and state.items[id].energy==19.)
	await drag_between(item(id),slot("weapon_1"))
	assert(state.player.equipment.weapon_1==id and state.items[id].energy==19.)
	await dismiss()
	await open_storage("前代幸存者遗物")
	assert(not p.presentation.loose_cells.has(id) and before.size()==state.items.size())
	await dismiss()
	print("RELAY_PACK_RELICS_PASS")
	shell.request_exit()
