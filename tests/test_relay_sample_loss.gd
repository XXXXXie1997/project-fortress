extends "res://tests/test_relay_sample_return.gd"
const Slots=preload("res://scripts/relay/screen.gd")
const Meters=preload("res://scripts/relay/yard_meters.gd")

func journal(tag:String):
	await key(KEY_J)
	var panel=shell.arena.player.progression_panel
	assert(panel.visible)
	await press(find_button(panel,"站务簿"))
	await frames(12)
	var found:=false
	for label in panel.rows.find_children("*","Label",true,false):
		if Sample.note(c.state) in label.text and label.is_visible_in_tree():found=true
	assert(found)
	await snapshot(tag)
	await key(KEY_ESCAPE)

func bag_label(id:String)->String:
	for entry in a.hud.map_view.labels:
		if entry.id==id:return entry.title
	return ""

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	inv=c.services.inventory
	for route in ["recover","expire","overlap"]:
		c.saver=SaveService.new("user://lost-clock-%d"%Time.get_ticks_usec())
		assert(c.create_world(67).ok)
		await mounted()
		assert(c.depart("armory","entrance").ok)
		shell.queue_mount()
		await mounted()
		a=shell.arena
		state=c.state
		for e in a.targets:e.set_physics_process(false)
		for entry in a.catalog.armory.events:
			if entry.id==Sample.POINT:a.player.position=Vector2(entry.position[0],entry.position[1])+Vector2(45,22)
		await frames(10)
		await key(KEY_F)
		await choose("带走样机")
		await choose("离开")
		var id:String=Sample.specimen(state).id
		assert(c.shutdown().ok)
		var slot:String=Slots.slot_info(c.saver,c.slot,c.services.exploration.maps).text
		print("SLOT ",slot)
		assert("武器库" in slot and "支线" not in slot)
		assert(c.restore().ok)
		await mounted()
		c.state.player.vitals.hp=0
		await frames(10)
		await mounted()
		state=c.state
		var bag:String=Sample.specimen(state).container_id
		var drop:Dictionary=state.world.exploration.death_bags[bag]
		var notice:=Meters.return_notice(shell.arena)
		print("HOME ",bag," ",notice," ",Sample.location(state))
		assert("武器库" in notice and "第 4 天清晨" in notice)
		assert("武器库" in Sample.location(state) and "第 4 天清晨" in Sample.location(state))
		assert(not Sample.in_drop(state,"death_99"))
		await snapshot("home")
		assert(c.shutdown().ok and c.restore().ok)
		await mounted()
		state=c.state
		assert(Sample.specimen(state).id==id and Meters.return_notice(shell.arena)==notice)
		await journal("lost")
		if route!="expire":
			assert(c.begin_night("explore",true,"armory","entrance").ok)
			shell.queue_mount()
			await mounted()
			a=shell.arena
			for e in a.targets:e.set_physics_process(false)
			a.player.position=Vector2(drop.position[0],drop.position[1])
			await frames(10)
			await key(KEY_M)
			print("MAP ",bag_label(bag)," ",a.geometry.scenery.indicators.box_prompt(bag))
			assert("报站钟" in bag_label(bag) and "报站钟" in a.geometry.scenery.indicators.box_prompt(bag))
			await snapshot("map")
			await key(KEY_M)
			await key(KEY_F)
			p=a.hud.inventory_panel
			assert(p.visible and p.box_id==bag)
			await snapshot("loot")
			await click_at(item(id),true)
			await frames(10)
			print("PICKUP ",Sample.location(state))
			assert(Sample.specimen(state).id==id and Sample.specimen(state).container_id=="bag")
			await key(KEY_ESCAPE)
			await key(KEY_M)
			assert(bag_label(bag)=="遗物袋" and "报站钟" not in a.geometry.scenery.indicators.box_prompt(bag))
			await key(KEY_M)
			if route=="overlap":
				await second_drop(id,bag,drop)
				continue
			await walk_home()
			assert(c.shutdown().ok and c.restore().ok)
			await mounted()
			assert(Sample.specimen(c.state).id==id and inv.count(c.state,Sample.ITEM,"bag")==1)
			await journal("recovered")
		else:
			while state.day<drop.expires_day:
				assert(state.world.exploration.death_bags.has(bag) and Sample.specimen(state).id==id)
				if state.phase=="morning":assert(c.to_dusk().ok)
				assert(c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).held)
			assert(c.shutdown().ok and c.restore().ok)
			await mounted()
			state=c.state
			print("EXPIRED ",state.day," ",Sample.location(state))
			assert(not state.world.exploration.death_bags.has(bag) and not state.items.has(id))
			assert(Sample.specimen(state).is_empty() and state.world.clock_taken and "遗失" in Sample.location(state))
			await journal("expired")
			assert(c.depart("armory","entrance").ok and not Sample.decision(state,inv,"take").ok)
	print("SAMPLE_LOSS_PASS")
	shell.request_exit()

func second_drop(id:String,bag:String,drop:Dictionary):
	a.finish(true)
	await mounted()
	state=c.state
	var second:String=Sample.specimen(state).container_id
	print("MOVED ",bag," -> ",second," ",Sample.location(state))
	assert(second!=bag and not Sample.in_drop(state,bag) and Sample.in_drop(state,second))
	assert(state.world.exploration.death_bags.size()==2)
	assert(c.depart("armory","entrance").ok)
	shell.queue_mount()
	await mounted()
	a=shell.arena
	await key(KEY_M)
	print("MAP2 ",bag_label(bag)," | ",bag_label(second))
	assert(bag_label(bag)=="遗物袋" and "报站钟" in bag_label(second))
	await snapshot("pair")
	a.player.position=Vector2(drop.position[0],drop.position[1])
	await key(KEY_M)
	await frames()
	var origin:Vector2=a.player.position
	assert(a.nearby_boxes().size()==2)
	assert("2 处" in a.geometry.scenery.indicators.prompt())
	await key(KEY_F)
	await snapshot("choices")
	assert(shell.panel.visible and not paused)
	a.player.position=origin+Vector2(100,0)
	await frames()
	await choose("搜刮遗物袋 · 报站钟")
	assert("靠近" in shell.status.text and state.expedition.search.is_empty())
	await key(KEY_ESCAPE)
	a.player.position=origin
	await frames()
	await key(KEY_F)
	await choose("搜刮遗物袋")
	p=a.hud.inventory_panel
	assert(p.visible and p.box_id==bag and Sample.in_drop(state,second))
	assert(not a.exploration.take_all(state,bag).is_empty())
	await key(KEY_ESCAPE)
	await key(KEY_F)
	assert(find_button(shell.rows,"遗物袋已空"))
	await snapshot("empty")
	await choose("搜刮遗物袋 · 报站钟")
	assert(p.visible and p.box_id==second and state.expedition.search.box_id==second)
	await click_at(item(id),true)
	await frames(10)
	assert(Sample.specimen(state).id==id and Sample.specimen(state).container_id=="bag")
	await key(KEY_ESCAPE)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	assert(inv.count(c.state,Sample.ITEM,"bag")==1 and Sample.specimen(c.state).id==id)
	print("BAG_CHOICE_PASS")
