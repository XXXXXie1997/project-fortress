extends "res://tests/test_relay_clinic_walk.gd"

func run():
	shell = Runner.TrialSession.new()
	shell.tutorial_enabled = false
	root.add_child(shell)
	c = shell.coordinator
	assert(await Runner.launch(shell,"P02A-day"))
	await mounted()
	route = chart.home_path
	await follow("survey_clinic","day")
	check_record("day")
	var panel = a.player.progression_panel
	var view = panel.presentation
	var charge:float = a.player.item().energy
	await tap("quests")
	assert(panel.visible and not panel.terminal)
	var book:Button = find_button(panel.rows,"站务簿")
	await click_at(book.get_global_rect().get_center())
	await frames(8)
	assert(view.journal.reading and view.journal.section=="field")
	var close:Button = find_button(panel.rows,"关闭")
	var bounds := close.get_global_rect()
	var hp:float = state.player.vitals.hp
	for i in 200:
		if hp>state.player.vitals.hp: break
		await physics_frame
	await frames(5)
	assert(state.player.vitals.hp<hp and view.hit_panel.is_visible_in_tree())
	assert(view.hit_label.text=="受击  %d / %d"%[ceili(state.player.vitals.hp),state.player.vitals.max_hp])
	assert(close.get_global_rect()==bounds and panel.box.get_global_rect().encloses(view.hit_panel.get_global_rect()))
	print("READ_HIT ",hp," -> ",state.player.vitals.hp," ",view.hit_label.text)
	await snapshot("read")
	await tap("talents")
	assert(panel.mode=="talents" and view.hit_panel.is_visible_in_tree())
	await snapshot("skills")
	await tap("quests")
	assert(panel.mode=="quests" and view.hit_panel.is_visible_in_tree())
	var labels:Array = panel.rows.find_children("*","Label",true,false)
	assert(labels.any(func(l):return l.text.contains("到撤离点按 F 回基地")))
	var home:Button=find_button(panel.rows,"查看撤离路线")
	assert(home!=null and not home.disabled and not find_button(panel.rows,"地图指路"))
	assert(not labels.any(func(l):return l.text.contains("去这里") or l.text.contains("去城区诊所")))
	await snapshot("tasks")
	# Closing while holding fire must not fire until a fresh press.
	Input.action_press("fire")
	await frames(4)
	await tap("cancel")
	assert(not panel.visible and view.hit_left==0. and a.player.item().energy==charge)
	Input.action_release("fire")
	await frames(3)
	var origin:Vector2 = a.player.position
	var accepted := 0
	var unfocused := 0
	var contacts := {}
	steer(Vector2.LEFT)
	for i in 10:
		await process_frame
		if a.player.handling.focus_lost: unfocused+=1
		if a.player.movement_input()==Vector2.LEFT: accepted+=1
		for k in a.player.get_slide_collision_count():
			var body = a.player.get_slide_collision(k).get_collider()
			if is_instance_valid(body):
				var key:String = body.enemy_id if body in a.targets else str(body.name)
				contacts[key] = contacts.get(key,0)+1
	steer(Vector2.ZERO)
	var distance:float = origin.x-a.player.position.x
	print("AFTER_CLOSE left=",accepted," lost_focus=",unfocused," contacts=",contacts," distance=",distance)
	assert(accepted==10 and distance>10.)
	await check_refocus(charge)
	Input.action_press("fire")
	await frames(2)
	Input.action_release("fire")
	assert(a.player.item().energy<charge)
	print("READ_HIT_PASS ",root.size," charge=",charge," -> ",a.player.item().energy)
	shell.request_exit()

# A direction held across a focus change must not resume by itself.
func check_refocus(charge:float):
	root.focus_exited.emit()
	Input.action_press("move_left")
	Input.action_press("fire")
	await frames(2)
	assert(a.player.movement_input()==Vector2.ZERO)
	root.focus_entered.emit()
	await frames(2)
	assert(a.player.movement_input()==Vector2.ZERO)
	Input.action_press("move_down")
	await frames(2)
	assert(a.player.movement_input()==Vector2.DOWN)
	assert(a.player.item().energy==charge)
	Input.action_release("move_down")
	Input.action_release("move_left")
	Input.action_release("fire")
	await frames(2)
	Input.action_press("move_left")
	await frames(2)
	assert(a.player.movement_input()==Vector2.LEFT)
	Input.action_release("move_left")
