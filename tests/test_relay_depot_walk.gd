extends "res://tests/test_relay_radio_walk.gd"

func refill():
	await key(KEY_R)
	await frames(110)
	if shell.arena.player.item().energy<2:await stop_route("无法补电")

func second_day():
	assert(find_button(shell.rows,"支线").text.contains("林秋"))
	await refill()
	await pick(shell.rows,"支线")
	await mounted()
	log_stage("depot")
	await key(KEY_M)
	var chart=shell.arena.hud.navigator
	var route=chart.home_path
	chart.read_markers()
	chart.place_badges()
	var pin:Dictionary=chart.labels.filter(func(e):return e.id==Road.DRIVER)[0]
	var canvas:Transform2D=chart.get_global_transform_with_canvas()
	var at:Vector2=canvas*pin.badge.get_center()
	for point in [at,canvas*chart.ReturnButton.get_center(),at]:
		await click_at(point)
		await frames(9)
		assert(not route.points.is_empty())
		assert(route.objective.get("id")==Road.DRIVER if point==at else route.objective.is_empty())
	print("DEPOT ",route.title," ",route.points)
	await snapshot("depot")
	await key(KEY_M)
	await walk_line()
	var person:Array=shell.arena.projection.project_array(Road.waiting(state).logical_position)
	var gap:Vector2=Vector2(person[0],person[1])-shell.arena.player.position
	print("TALK offset=",gap," distance=",gap.length())
	assert(absf(gap.x)>=36. and gap.length()<70.)
	await snapshot("meet")
	assert(shell.near_candidate()==Road.DRIVER)
	await key(KEY_F)
	await snapshot("invite")
	await pick(shell.rows,"邀请加入基地")
	await mounted()
	assert(Road.has_driver(state) and Road.waiting(state).is_empty())
	await key(KEY_M)
	chart=shell.arena.hud.navigator
	assert(chart.home_path.region.is_empty() and not chart.labels.any(func(e):return e.id==Road.DRIVER))
	await snapshot("joined")
	print("DEPOT_WALK_PASS")
	shell.request_exit()
