extends "res://tests/test_relay_guidance.gd"
const Road=preload("res://scripts/game/session/road_story.gd")
var a

func reload_scene():
	await mounted()
	state=c.state
	a=shell.arena
	if state.expedition.get("active",false):
		for e in a.targets:e.set_physics_process(false)
	await frames(9)

func click_option(prefix:String):
	var button:Button=find_button(shell.rows,prefix)
	assert(button and not button.disabled and root.get_visible_rect().has_point(center(button)),prefix)
	await press(button)
	await frames(12)

func listen():
	assert(c.create_world(43).ok)
	await reload_scene()
	assert(Road.waiting(state).is_empty())
	await hotkey(KEY_F1)
	assert(not find_button(shell.rows,"支线").text.contains("林秋"))
	await click_option("城郊")
	await reload_scene()
	for event in a.catalog.suburbs.events:
		if event.id==Road.STOP:
			a.player.position=Vector2(event.position[0],event.position[1])+Vector2(49,23)
	await frames(8)
	await hotkey(KEY_F)
	assert(contains_line("只听很安全") and not Road.locked(state))
	await snapshot("listen")

func exit_field():
	var pos:Array=a.catalog[state.expedition.map_id].points.escape.position
	a.player.position=Vector2(pos[0],pos[1])
	await frames(6)
	await hotkey(KEY_F)
	await reload_scene()
	assert(state.session.location=="base")

func recruit():
	var person:=Road.waiting(state)
	var pos:Vector2=GridProjection.new().logical_to_world(Vector2(person.logical_position[0],person.logical_position[1]))
	a.player.position=pos+Vector2(34,15)
	await frames(9)
	assert(shell.near_candidate()==Road.DRIVER)
	await hotkey(KEY_F)
	await click_option("邀请加入基地")
	await reload_scene()
	assert(Road.has_driver(state) and Road.waiting(state).is_empty())

func visit_depot():
	await listen()
	await click_option("记下位置")
	assert(state.threat.events.is_empty() and Road.waiting(state).map_id=="armory")
	await click_option("离开")
	await hotkey(KEY_M)
	assert(a.hud.map_view.labels.any(func(x):return x.id=="armory_road" and x.tag=="找林秋"))
	await snapshot("exit")
	await hotkey(KEY_M)
	state.quests.offers["daily:1:0"]="daily_freight"
	assert(c.services.quests.accept(state,"daily:1:0",true).ok)
	await hotkey(KEY_M)
	assert(a.hud.map_view.labels.any(func(x):return x.id=="armory_road" and x.tag=="任务·林秋"))
	await snapshot("combined")
	await hotkey(KEY_M)
	await exit_field()
	assert(c.shutdown().ok and c.restore().ok)
	await reload_scene()
	await hotkey(KEY_F3)
	assert(find_button(shell.rows,"支线").text.contains("林秋在东侧维修坪"))
	assert(not find_button(shell.rows,"城郊").text.contains("林秋"))
	assert(find_button(shell.rows,"支线").text.contains("查签收单"))
	await snapshot("night")
	await click_option("支线")
	assert(contains_line("查签收单"))
	assert(contains_line("林秋在东侧维修坪") and root.get_visible_rect().grow(1).encloses(shell.panel.get_global_rect()))
	await snapshot("confirmation")
	await click_option("取消")
	assert(c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).held)
	shell.queue_mount()
	await reload_scene()
	await hotkey(KEY_F1)
	assert(find_button(shell.rows,"支线").text.contains("林秋在东侧维修坪"))
	await snapshot("day")
	await click_option("支线")
	await reload_scene()
	await hotkey(KEY_M)
	assert(a.hud.map_view.labels.any(func(x):return x.id==Road.DRIVER and x.active))
	await snapshot("depot")
	await hotkey(KEY_M)
	await recruit()
	await hotkey(KEY_M)
	assert(not a.hud.map_view.labels.any(func(x):return x.id==Road.DRIVER))
	await hotkey(KEY_M)
	await exit_field()
	await hotkey(KEY_F3)
	assert(not find_button(shell.rows,"支线").text.contains("林秋"))
	await click_option("取消")
	print("DRIVER_DEPOT_PASS")

func broadcast(full:bool):
	await listen()
	await click_option("打开公路广播")
	assert(state.threat.events.is_empty() and contains_line("今晚不受影响"))
	await snapshot("warning")
	await click_option("返回收听")
	assert(not Road.locked(state))
	await click_option("打开公路广播")
	await click_option("发出广播")
	assert(state.threat.events.distress.day==3 and Road.waiting(state).is_empty())
	await click_option("离开")
	await exit_field()
	if full:
		for i in 3:assert(ResidentService.new(inv).recruit(state,"test%d"%i).ok)
	assert(c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).held)
	c.services.recruitment.create_candidate(state,"guest","base",[1090,470],"来访者")
	assert(c.shutdown().ok and c.restore().ok)
	await reload_scene()
	await hotkey(KEY_M)
	var map=a.hud.navigator
	assert(map.visible and map.visitor_at.is_finite()!=full)
	if not full:
		var pos:Array=Road.waiting(state).logical_position
		assert(map.visitor_at.is_equal_approx(map.project(Vector2(pos[0],pos[1]))))
	else:assert(Road.bus(state).outcome=="letter")
	await snapshot("full" if full else "arrival")
	await hotkey(KEY_M)
	if not full:
		await recruit()
		assert(not state.world.recruitment.candidates.guest.accepted)
		await hotkey(KEY_M)
		assert(not a.hud.navigator.visitor_at.is_finite())
		await snapshot("joined")
		await hotkey(KEY_M)
	print("DRIVER_BASE_PASS full=",full)

func run():
	await start()
	await visit_depot()
	await broadcast(false)
	await broadcast(true)
	print("RELAY_DRIVER_PASS ",root.size)
	shell.request_exit()
