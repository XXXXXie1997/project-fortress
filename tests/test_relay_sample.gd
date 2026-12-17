extends "res://tests/test_relay_pack.gd"
const Sample=preload("res://scripts/game/session/freight_sample.gd")
var a

func choose(title:String):
	var b:Button=find_button(shell.rows,title)
	assert(b!=null and not b.disabled and root.get_visible_rect().has_point(center(b)),title)
	await press(b)
	await frames(10)

func key(code:Key):
	for down in [true,false]:
		var k:=InputEventKey.new()
		k.keycode=code
		k.physical_keycode=code
		k.pressed=down
		root.push_input(k,true)
		await process_frame
	await frames(10)

func text_has(part:String)->bool:
	for label in shell.rows.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and part in label.text:return true
	return false

func inspect_sample(tag:String,can_take:bool)->Rect2i:
	var stock:Dictionary=state.items.duplicate(true)
	var before:Dictionary=state.unique_items.duplicate()
	await key(KEY_F)
	assert(shell.panel.visible and root.get_visible_rect().encloses(shell.panel.get_global_rect()),tag)
	assert(state.items==stock and state.unique_items==before and Sample.entry(state).is_empty())
	var take:Button=find_button(shell.rows,"带走样机")
	assert(take and take.disabled!=can_take,tag)
	assert((find_button(shell.rows,"整理背包")==null)==can_take)
	await snapshot(tag)
	return shell.rows.find_child("SampleSpace",true,false).preview

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-sample-%d"%Time.get_ticks_usec())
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
	assert(a.nearby().id==Sample.POINT)
	assert(a.geometry.scenery.indicators.prompt()=="查看报站钟")
	var initial:=state.duplicate(true)
	await inspect_sample("standard",true)
	await choose("暂时离开")
	assert(Sample.entry(state).is_empty())
	# 测试夹具模拟只有 3×2 格的小背包，中间一节电池把四个空格隔开。
	for it in inv.items_in(state,"bag"):assert(inv.move(state,it.id,"ground").ok)
	state.containers.bag=inv.container(3,2,4.9)
	var battery:=inv.spawn(state,"battery_basic","bag")
	state.items[battery.id].cell=[1,0]
	var gap:=await inspect_sample("both",false)
	assert(not gap.has_area() and text_has("0.10 kg") and text_has("腾出"))
	await choose("暂时离开")
	state.containers.bag.maximum_weight=5.
	await inspect_sample("split",false)
	assert(not text_has("减重") and text_has("腾出"))
	await choose("整理背包")
	p=a.hud.inventory_panel
	assert(p.visible and not p.at_base and p.remote_location().is_empty() and not shell.panel.visible)
	assert(p.presentation.packing.shortage.is_empty() and not p.presentation.packing.area.has_area())
	await snapshot("repack-split")
	await drag_between(item(battery.id),tile(0,0,Vector2(32,64)))
	await frames(8)
	assert(state.items[battery.id].cell==[0,0] and Sample.entry(state).is_empty())
	assert(p.presentation.packing.area==Rect2i(1,0,2,2))
	await snapshot("moved")
	await key(KEY_ESCAPE)
	assert(not p.visible and p.presentation.packing.is_empty())
	state.containers.bag.maximum_weight=4.9
	var free:=await inspect_sample("weight",false)
	assert(free==Rect2i(1,0,2,2) and text_has("0.10 kg") and not text_has("腾出"))
	await choose("暂时离开")
	state.containers.bag.maximum_weight=5.
	var exact:=await inspect_sample("exact",true)
	assert(exact==free and text_has("70%") and text_has("50%"))
	# 点确认前负重发生变动，应重新试算且不生成实物。
	state.containers.bag.maximum_weight=4.9
	await choose("带走样机")
	assert(Sample.entry(state).is_empty() and find_button(shell.rows,"带走样机").disabled)
	await choose("暂时离开")
	InventoryService.commit(state,initial)
	var shown:=await inspect_sample("restored",true)
	await choose("带走样机")
	assert(text_has("站务簿") and text_has("原件在背包"))
	var clock:=Sample.specimen(state)
	assert(clock.container_id=="bag" and shown.position==Vector2i(clock.cell[0],clock.cell[1]))
	await choose("离开")
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	assert(Sample.specimen(c.state).id==clock.id and inv.count(c.state,Sample.ITEM,"bag")==1)
	a=shell.arena
	state=c.state
	for e in a.targets:e.set_physics_process(false)
	assert(a.geometry.scenery.indicators.prompt()=="重读报站钟铭文")
	await key(KEY_F)
	assert(text_has("原件在背包") and find_button(shell.rows,"带走样机")==null)
	await choose("离开")
	# 还原到本轮选择之前，验证另一条分支全程不占用格子。
	InventoryService.commit(state,initial)
	var stock:Dictionary=state.items.duplicate(true)
	await inspect_sample("before-rub",true)
	await choose("只拓印铭牌")
	assert(state.items==stock and Sample.specimen(state).is_empty() and text_has("只留下了一份拓印"))
	await snapshot("rubbing")
	await choose("离开")
	assert(a.geometry.scenery.indicators.prompt()=="重读报站钟铭文")
	await key(KEY_J)
	var panel=a.player.progression_panel
	assert(panel.visible and panel.mode=="quests")
	await press(find_button(panel,"站务簿"))
	await frames(12)
	var found:=false
	for label in panel.rows.find_children("*","Label",true,false):
		if Sample.INSCRIPTION in label.text and "拓印" in label.text:found=true
	assert(found)
	await snapshot("journal")
	await key(KEY_ESCAPE)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	assert(Sample.entry(c.state).choice=="rub" and Sample.specimen(c.state).is_empty())
	print("RELAY_SAMPLE_PASS 4.4/4.5, layout, drag, stale quote, actual cells, unique restore, rubbing and journal ",root.size)
	shell.request_exit()
