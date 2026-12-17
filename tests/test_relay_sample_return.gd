extends "res://tests/test_relay_sample.gd"

func walk_home():
	var route=a.hud.map_view.home_path
	route.toggle(a.catalog.armory)
	await frames(12)
	assert(not route.points.is_empty())
	print("RETURN ",a.player.position," -> ",route.points," ",a.player.encumbrance())
	for tick in 1400:
		var delta:Vector2=route.points[0]-a.player.position
		if a.player.position.distance_to(route.target)<12:break
		var dir:=delta.normalized()
		for pair in [["move_right",dir.x],["move_left",-dir.x],["move_down",dir.y],["move_up",-dir.y]]:
			if pair[1]>0:Input.action_press(pair[0],pair[1])
			else:Input.action_release(pair[0])
		await physics_frame
	for action in ["move_right","move_left","move_up","move_down"]:Input.action_release(action)
	await frames()
	print("GATE ",a.player.position," ",a.nearby()," HP ",state.player.vitals.hp)
	assert(not a.nearby_point("extraction").is_empty())
	await key(KEY_F)
	if shell.panel.visible and find_button(shell.rows,"撤离回基地"):await choose("撤离回基地")
	await mounted()
	state=c.state
	print("HOME ",state.phase," ",shell.panel.visible," ",shell.overlay_mode)
	assert(not state.expedition.get("active",false))

func check_home(take:bool):
	assert(Sample.displayed(state)==take)
	assert((shell.arena.find_child("FreightClock",true,false)!=null)==take)
	await key(KEY_J)
	var panel=shell.arena.player.progression_panel
	assert(panel.visible)
	await press(find_button(panel,"站务簿"))
	await frames(12)
	var found:=false
	for label in panel.rows.find_children("*","Label",true,false):
		if Sample.note(state) in label.text and label.is_visible_in_tree():found=true
	assert(found)
	await snapshot("exhibit" if take else "rub")
	await key(KEY_ESCAPE)

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	inv=c.services.inventory
	for take in [true,false]:
		# 读档后查看站务簿期间仍可能触发自动保存，换测试目录前先等写盘结束。
		if not take:
			assert(c.saver.flush().ok and c.saver.worker==null and c.saver.pending.is_empty())
		c.saver=SaveService.new("user://sample-home-%d"%Time.get_ticks_usec())
		assert(c.create_world(67).ok)
		await mounted()
		assert(c.depart("armory","entrance").ok)
		shell.queue_mount()
		await mounted()
		state=c.state
		a=shell.arena
		print("ACTIVE TARGETS ",a.targets.size())
		for entry in a.catalog.armory.events:
			if entry.id==Sample.POINT:a.player.position=Vector2(entry.position[0],entry.position[1])+Vector2(45,22)
		await frames(10)
		var weight:=inv.weight(state,"bag")
		# 夹具让样机刚好填满负重，比较同一路线的两种负重状态。
		state.containers.bag.maximum_weight=weight+4.5
		await key(KEY_F)
		await choose("带走样机" if take else "只拓印铭牌")
		await choose("离开")
		assert(is_equal_approx(inv.weight(state,"bag"),weight+(4.5 if take else 0.)))
		var id:String=Sample.specimen(state).get("id","")
		assert(is_equal_approx(a.player.encumbrance().speed_factor,0.7 if take else 1.0))
		await walk_home()
		if take:
			assert(Sample.specimen(state).id==id and not Sample.displayed(state))
			p=shell.arena.management.inventory_panel
			await key(KEY_TAB)
			assert(p.visible and p.remote_location()=="warehouse")
			for stored in [true,false,true]:
				await click_at(item(id),true)
				await frames(15)
				assert(Sample.displayed(state)==stored)
				assert((shell.arena.find_child("FreightClock",true,false)!=null)==stored)
				await click_at(item(id))
				await frames(8)
				var hint:="仓库门前展出中" if stored else "双击入库展出"
				assert(hint in p.item_attributes(state.items[id]) and hint in p.presentation.details(state.items[id],true))
				print("DETAIL ",p.item_attributes(state.items[id]))
				await snapshot("stored" if stored else "bag")
			await key(KEY_ESCAPE)
			for unit in shell.arena.fixtures:
				if unit.kind=="warehouse":shell.arena.player.position=unit.position+Vector2(115,80)
			await frames(30)
			assert(shell.arena.find_child("FreightClock",true,false).is_visible_in_tree())
			await snapshot("yard")
		assert(c.shutdown().ok and c.restore().ok)
		await mounted()
		state=c.state
		assert(Sample.entry(state).choice==("take" if take else "rub"))
		assert(Sample.specimen(state).get("id","")==id and inv.count(state,Sample.ITEM,"warehouse")==int(take))
		await check_home(take)
	print("RELAY_SAMPLE_RETURN_PASS ",root.size)
	shell.request_exit()
