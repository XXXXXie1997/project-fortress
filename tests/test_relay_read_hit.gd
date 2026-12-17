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
	assert(labels.any(func(l):return l.text.contains("按 M 查看撤离点")))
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
	steer(Vector2.LEFT)
	await frames(10)
	steer(Vector2.ZERO)
	assert(a.player.position.x<origin.x-10.)
	Input.action_press("fire")
	await frames(2)
	Input.action_release("fire")
	assert(a.player.item().energy<charge)
	print("READ_HIT_PASS ",root.size," charge=",charge," -> ",a.player.item().energy)
	shell.request_exit()
