extends "res://tests/test_relay_sample.gd"

func loot(box:String):
	assert(a.exploration.open_search(state,box))
	a.exploration.tick_search(state,10.)
	assert(not a.exploration.take_all(state,box).is_empty())
	a.exploration.close_search(state)

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://space-%d"%Time.get_ticks_usec())
	inv=c.services.inventory
	assert(c.create_world(67).ok)
	await mounted()
	assert(c.depart("armory","entrance").ok)
	shell.queue_mount()
	await mounted()
	state=c.state
	a=shell.arena
	for e in a.targets:e.set_physics_process(false)
	for entry in a.catalog.armory.events:
		if entry.id==Sample.POINT:a.player.position=Vector2(entry.position[0],entry.position[1])+Vector2(45,22)
	await frames(10)
	await inspect_sample("default",true)
	assert(text_has("带走剩 13 格，拓印剩 17 格") and text_has("移速都不变"))
	await choose("暂时离开")
	# Only the loot layout is under test. Use actual map stocks, bypassing travel and the vault door.
	loot("sealed_rack")
	loot("workbench")
	var original:=state.duplicate(true)
	assert(is_equal_approx(inv.weight(state,"bag"),11.6))
	await inspect_sample("fragmented",false)
	assert(text_has("空格是散的"))
	await choose("整理背包")
	p=a.hud.inventory_panel
	await press(p.sort_bag_button)
	assert(p.presentation.packing.area.has_area() and Sample.entry(state).is_empty())
	assert(state.unique_items==original.unique_items and state.next_id==original.next_id)
	assert(state.items.size()==original.items.size())
	for it in inv.items_in(state,"bag"):
		var before:Dictionary=original.items[it.id].duplicate(true)
		before.cell=it.cell
		before.rotated=it.rotated
		assert(before==it and inv.fits(state,it,"bag",Vector2i(it.cell[0],it.cell[1])))
	await snapshot("reserved")
	await key(KEY_ESCAPE)
	var shown:=await inspect_sample("full",true)
	assert(text_has("带走就装满了，拓印剩 4 格"))
	await choose("带走样机")
	var clock:=Sample.specimen(state)
	assert(shown.position==Vector2i(clock.cell[0],clock.cell[1]) and is_equal_approx(inv.weight(state,"bag"),16.1))
	await choose("离开")
	InventoryService.commit(state,original)
	loot("locker_key")
	await inspect_sample("short",false)
	assert(text_has("还差 1 格"))
	await choose("整理背包")
	var items:Dictionary=state.items.duplicate(true)
	await press(p.sort_bag_button)
	assert(p.presentation.packing.missing==1)
	assert(state.items==items and not p.presentation.packing.area.has_area() and "没动" in p.last_feedback)
	await snapshot("failed")
	await key(KEY_ESCAPE)
	await key(KEY_TAB)
	assert(p.presentation.packing.is_empty())
	var normal:=state.duplicate(true)
	inv.sort_container(normal,"bag")
	await press(p.sort_bag_button)
	assert(state.items==normal.items)
	print("SAMPLE_SPACE_PASS")
	shell.request_exit()
