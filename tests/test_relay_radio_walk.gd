extends "res://tests/test_relay_main_walk.gd"
const Road=preload("res://scripts/game/session/road_story.gd")
var minimum:=INF
var on_screen:=0
var samples:=0
var stop:Vector2

func observe():
	var a=shell.arena
	minimum=minf(minimum,a.player.position.distance_to(stop))
	samples+=1
	if game.get_visible_rect().has_point(a.get_canvas_transform()*stop):on_screen+=1

func follow_route(returning:bool,leave_early:=false):
	var a=shell.arena
	var chart=a.hud.navigator
	if not returning:
		var point:Array=a.catalog.suburbs.events.filter(func(e):return e.id==Road.STOP)[0].position
		stop=Vector2(point[0],point[1])
		chart.read_markers()
		assert(not chart.labels.any(func(e):return e.id==Road.STOP))
		physics_frame.connect(observe)
		await super.follow_route(false)
		physics_frame.disconnect(observe)
		return
	print("RADIO approach=",minimum," frames=",samples," on_screen=",on_screen," note=",a.message)
	assert(a.message.contains("十七路") and not Road.locked(state))
	await snapshot("hint")
	await key(KEY_R)
	await frames(120)
	await key(KEY_M)
	var route=chart.home_path
	assert(route.region.is_empty())
	chart.read_markers()
	chart.place_badges()
	var signal_pin:Dictionary=chart.labels.filter(func(e):return e.id==Road.STOP)[0]
	var at:Vector2=chart.get_global_transform_with_canvas()*signal_pin.badge.get_center()
	await snapshot("clue")
	for i in 3:
		await click_at(at)
		await frames(9)
		assert(route.region.is_empty()==(i==1))
	assert(route.target.is_equal_approx(stop) and not route.points.is_empty())
	await snapshot("tracked")
	await key(KEY_M)
	await walk_line()
	log_stage("bus")
	await snapshot("arrive")
	await key(KEY_F)
	await snapshot("listen")
	await pick(shell.rows,"暂时离开")
	assert(not Road.locked(state) and state.threat.events.is_empty() and not route.region.is_empty())
	await key(KEY_F)
	var send:bool="send" in OS.get_cmdline_user_args()
	if send:
		await pick(shell.rows,"打开公路广播")
		assert(not Road.locked(state) and state.threat.events.is_empty())
		await snapshot("warning")
		await pick(shell.rows,"发出广播")
		assert(state.threat.events.distress.day==3 and Road.waiting(state).is_empty())
	else:
		await pick(shell.rows,"记下位置")
		assert(state.threat.events.is_empty() and Road.waiting(state).map_id=="armory")
	await pick(shell.rows,"离开")
	chart.read_markers()
	assert(route.region.is_empty() and not chart.labels.any(func(e):return e.id==Road.STOP))
	await key(KEY_F)
	assert(not find_button(shell.rows,"记下位置") and not find_button(shell.rows,"打开公路广播"))
	await pick(shell.rows,"离开")
	await super.follow_route(true)

func verify_arrival(later:bool):
	var person:=Road.waiting(state)
	if "send" in OS.get_cmdline_user_args():
		assert(person.map_id=="base" and shell.phase_note.text.contains("林秋"))
	else:
		super.verify_arrival(later)
		assert(person.map_id=="armory" and state.threat.events.is_empty())

func second_day():
	var send:bool="send" in OS.get_cmdline_user_args()
	assert(find_button(shell.rows,"支线").text.contains("林秋")!=send)
	print("RADIO_WALK_PASS send=",send)
	shell.request_exit()
