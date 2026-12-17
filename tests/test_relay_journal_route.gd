extends "res://tests/test_relay_journal.gd"
## 从基地接任务，进野外后用 J 点选指路。定位到目标旁边后用 F 调查。
func run():
	await start()
	panel=shell.arena.player.progression_panel
	ledger=panel.presentation.journal
	await kiosk()
	await select_task("main_1")
	await use("接取任务")
	assert(shows_detail("按 F1 选城郊") and not shows_detail("目标尚未完成"))
	await audit("accepted")
	await use("关闭")
	var wrong:bool="wrong" in OS.get_cmdline_user_args()
	assert(c.depart("armory" if wrong else "suburbs","entrance" if wrong else "south").ok)
	shell.queue_mount()
	await mounted()
	var arena=shell.arena
	for enemy in arena.targets:enemy.set_physics_process(false)
	state=c.state
	panel=arena.player.progression_panel
	ledger=panel.presentation.journal
	var chart=arena.hud.navigator
	var path=chart.home_path
	await tracked()
	await select_task("main_1")
	await audit("field")
	if wrong:
		assert(shows_detail("去城郊才能调查") and find_button(panel.rows,"地图指路")==null)
		await use("关闭")
	else:
		var origin:Vector2=arena.player.position
		var energy:float=arena.player.item().energy
		var task:Dictionary=state.quests.active.main_1
		assert(not chart.show_job_route("main_1",task.instance+1,false))
		for i in 2:
			if i==1:await tracked()
			await use("地图指路")
			assert(not panel.visible and chart.expanded and not path.points.is_empty())
			assert(path.order==task.instance and path.objective.quest_target=="map_1_relay")
			await snapshot("route")
			await hotkey(KEY_M)
			assert(not chart.expanded and not path.points.is_empty())
		assert(arena.player.position.is_equal_approx(origin) and arena.player.item().energy==energy and task.progress==0)
		arena.player.position=path.target+Vector2(0,15)
		await frames(8)
		await hotkey(KEY_F)
		assert(state.quests.active.main_1.progress==1 and path.region.is_empty())
		await tracked()
		await audit("done")
		assert(find_button(panel.rows,"地图指路")==null)
		await use("查看撤离路线")
		assert(chart.expanded and not path.points.is_empty() and path.objective.is_empty())
		await snapshot("exit")
		await hotkey(KEY_M)
	print("JOURNAL_ROUTE_PASS wrong=",wrong," ",root.size)
	shell.request_exit()
