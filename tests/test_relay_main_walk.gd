extends "res://tests/test_relay_first_sortie.gd"
## 只读地图实际显示的路线点，用按键移动。保留敌人和碰撞。
func pick(host:Node,caption:String):
	var button:Button=find_button(host,caption)
	if not button or button.disabled:await stop_route("找不到可用按钮 "+caption)
	await press(button)
	await frames(8)

func kiosk():
	var arena=shell.arena
	var player=arena.player
	var desk=arena.fixtures.filter(func(f):return f.kind=="quest")[0]
	print("BASE ",player.position," -> ",desk.position)
	for tick in 360:
		if player.progression_panel.terminal_in_range()=="quest":break
		steer(player.position.direction_to(desk.position))
		await physics_frame
	steer(Vector2.ZERO)
	await frames(8)
	if player.progression_panel.terminal_in_range()!="quest":await stop_route("到不了终端 "+str(player.position))
	await key(KEY_F)
	var panel=player.progression_panel
	if not panel.visible or not panel.terminal:await stop_route("终端未打开")
	return panel

func follow_route(returning:bool,leave_early:=false):
	var arena=shell.arena
	var chart=arena.hud.navigator
	var route=chart.home_path
	await key(KEY_J)
	var action:="查看撤离路线" if returning else "地图指路"
	await pick(arena.player.progression_panel.rows,"先撤离" if leave_early else action)
	if not chart.expanded or route.points.is_empty():await stop_route("地图无路线")
	print("PATH ",route.title," ",route.points)
	await snapshot("escape" if returning else "outbound")
	await key(KEY_M)
	await walk_line()

func walk_line():
	var arena=shell.arena
	var route=arena.hud.navigator.home_path
	for tick in 1800:
		if not state.expedition.get("active",false):await stop_route("探索中断")
		var pos:Vector2=arena.player.position
		if engage():
			steer(Vector2.ZERO)
			if arena.player.item().energy<2:
				Input.action_release("fire")
				Input.action_release("aim")
				await refill()
		elif pos.distance_to(route.target)<26.:
			steer(Vector2.ZERO)
			await frames(6)
			return
		elif route.points.is_empty():await stop_route("路线丢失 "+str(pos))
		else:steer(pos.direction_to(route.points[0]))
		await physics_frame
	await stop_route("沿线卡住 "+str(arena.player.position)+" -> "+str(route.points))

func refill():
	await stop_route("步枪没电")

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	game.size=Vector2i(root.get_visible_rect().size)
	game.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(game)
	game.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://main-walk-%d"%Time.get_ticks_usec())
	assert(c.create_world(11).ok)
	await mounted()
	inv=c.services.inventory
	state=c.state
	game.size=Vector2i(root.get_visible_rect().size)
	await frames(6)
	seed(11)
	start_frame=Engine.get_physics_frames()
	var panel=await kiosk()
	await pick(panel.rows,"接取任务")
	assert(state.quests.active.has("main_1"))
	await key(KEY_ESCAPE)
	await key(KEY_F1)
	await key(KEY_R)
	await frames(122)
	await pick(shell.rows,"城郊")
	await mounted()
	log_stage("start")
	await follow_route(false)
	log_stage("relay")
	await snapshot("relay")
	await key(KEY_F)
	if state.quests.active.main_1.progress!=1:await stop_route("未能调查")
	await follow_route(true)
	await key(KEY_F)
	await mounted()
	if state.session.location!="base":await stop_route("未能撤回")
	log_stage("home")
	panel=await kiosk()
	await pick(panel.rows,"确认交付")
	assert(state.quests.completed.has("main_1"))
	await snapshot("paid")
	var later:bool="later" in OS.get_cmdline_user_args()
	await pick(panel.rows,"查看下一条主线")
	assert(not state.quests.active.has("main_2"))
	assert(panel.presentation.journal.current=="main_2")
	if not later:
		await pick(panel.rows,"接取任务")
		assert(state.quests.active.has("main_2"))
	await snapshot("next")
	await key(KEY_ESCAPE)
	await key(KEY_F3)
	assert(not find_button(shell.rows,"废弃城区"))
	assert(shell.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains("城区明早开放")))
	await snapshot("night")
	await key(KEY_ESCAPE)
	await key(KEY_F2)
	await pick(shell.rows,"确认行动")
	await mounted()
	log_stage("morning")
	assert(state.day==2 and "city" in state.world.exploration.unlocked)
	verify_arrival(later)
	await snapshot("morning")
	var sample:=state.duplicate(true)
	sample.day+=1
	assert(shell.city_opening(sample).is_empty())
	sample.day-=1
	sample.quests.active.erase("main_2")
	for b in sample.base.buildings.values():
		if b.type=="quest":b.durability=0
	assert(shell.city_opening(sample).contains("按 B 修好"))
	await key(KEY_F1)
	await snapshot("depart")
	var city:Button=find_button(shell.rows,"废弃城区")
	if not city or city.disabled:await stop_route("城区不可选")
	assert(city.text.contains("恢复通信")!=later)
	assert(shell.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains("接下一条主线"))==later)
	await second_day()

func verify_arrival(later:bool):
	assert(shell.phase_note.text.contains("废弃城区已开放") and shell.phase_note.visible)
	assert(shell.phase_note.text.contains("接下一条主线" if later else "按 F1"))

func second_day():
	print("MAIN_WALK_PASS ",encounters)
	shell.request_exit()
